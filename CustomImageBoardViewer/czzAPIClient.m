//
//  czzAPIClient.m
//  CustomImageBoardViewer
//

#import "czzAPIClient.h"
#import "czzSettingsCentre.h"
#import "UIApplication+Util.h"

NSString * const czzAPIErrorDomain = @"czzAPIErrorDomain";
static NSString * const kCachedBackupHostsKey = @"czzCachedBackupHosts";
static NSString * const kDefaultBackupHost = @"https://api.nmb.best";

@interface czzAPIClient ()
@property (nonatomic, strong) NSURLSession *session;
@end

@implementation czzAPIClient
@synthesize session = _session;

+ (instancetype)sharedClient {
    static czzAPIClient *sharedClient;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedClient = [self new];
    });
    return sharedClient;
}

#pragma mark - JSON validation

+ (NSDictionary *)errorEnvelopeFromJSONObject:(id)jsonObject {
    if (![jsonObject isKindOfClass:[NSDictionary class]]) {
        return nil;
    }
    NSDictionary *dictionary = (NSDictionary *)jsonObject;
    id success = dictionary[@"success"];
    if (success && ![success isKindOfClass:[NSNull class]] && ![success boolValue]) {
        return dictionary;
    }
    return nil;
}

+ (BOOL)isErrorEnvelope:(id)jsonObject {
    return [self errorEnvelopeFromJSONObject:jsonObject] != nil;
}

+ (NSString *)serverErrorMessageFromJSONObject:(id)jsonObject {
    NSDictionary *envelope = [self errorEnvelopeFromJSONObject:jsonObject];
    if (!envelope) {
        return nil;
    }
    id message = envelope[@"error"];
    if ([message isKindOfClass:[NSString class]] && [(NSString *)message length]) {
        return (NSString *)message;
    }
    return @"服务器返回错误";
}

+ (NSString *)bareStringErrorFromJSONObject:(id)jsonObject {
    if (![jsonObject isKindOfClass:[NSString class]]) {
        return nil;
    }
    NSString *message = [(NSString *)jsonObject stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    return message.length ? message : nil;
}

+ (id)JSONObjectFromData:(NSData *)data
              HTTPStatus:(NSInteger)statusCode
                  isNull:(BOOL *)isNull
                   error:(NSError **)error {
    if (isNull) {
        *isNull = NO;
    }
    if (statusCode < 200 || statusCode >= 300) {
        if (error) {
            *error = [NSError errorWithDomain:czzAPIErrorDomain
                                         code:czzAPIErrorCodeHTTPStatus
                                     userInfo:@{NSLocalizedDescriptionKey:
                                                    [NSString stringWithFormat:@"HTTP %ld", (long)statusCode]}];
        }
        return nil;
    }
    if (!data.length) {
        if (error) {
            *error = [NSError errorWithDomain:czzAPIErrorDomain
                                         code:czzAPIErrorCodeInvalidJSON
                                     userInfo:@{NSLocalizedDescriptionKey: @"空响应"}];
        }
        return nil;
    }
    NSError *parseError = nil;
    id parsed = [NSJSONSerialization JSONObjectWithData:data
                                                options:NSJSONReadingAllowFragments
                                                  error:&parseError];
    if (parseError) {
        if (error) {
            *error = [NSError errorWithDomain:czzAPIErrorDomain
                                         code:czzAPIErrorCodeInvalidJSON
                                     userInfo:@{NSLocalizedDescriptionKey: parseError.localizedDescription ?: @"JSON 解析失败",
                                                NSUnderlyingErrorKey: parseError}];
        }
        return nil;
    }
    if ([parsed isKindOfClass:[NSNull class]]) {
        if (isNull) {
            *isNull = YES;
        }
        return nil;
    }
    NSString *serverMessage = [self serverErrorMessageFromJSONObject:parsed];
    if (serverMessage) {
        if (error) {
            *error = [NSError errorWithDomain:czzAPIErrorDomain
                                         code:czzAPIErrorCodeServerEnvelope
                                     userInfo:@{NSLocalizedDescriptionKey: serverMessage}];
        }
        return nil;
    }
    return parsed;
}

#pragma mark - Hosts and URLs

+ (NSString *)normalizedHost:(NSString *)host {
    if (![host isKindOfClass:[NSString class]]) {
        return nil;
    }
    NSString *trimmed = [host stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!trimmed.length) {
        return nil;
    }
    NSURLComponents *components = [NSURLComponents componentsWithString:trimmed];
    if (!components.scheme.length) {
        trimmed = [@"https://" stringByAppendingString:trimmed];
        components = [NSURLComponents componentsWithString:trimmed];
    }
    NSString *scheme = components.scheme.lowercaseString;
    if (!components.host.length ||
        (![scheme isEqualToString:@"http"] && ![scheme isEqualToString:@"https"])) {
        return nil;
    }
    components.scheme = scheme;
    components.host = components.host.lowercaseString;
    components.path = @"";
    components.query = nil;
    components.fragment = nil;
    return components.URL.absoluteString;
}

+ (NSArray<NSString *> *)validBackupHostsFromJSONObject:(id)jsonObject {
    if (![jsonObject isKindOfClass:[NSArray class]]) {
        return @[];
    }
    NSMutableOrderedSet<NSString *> *hosts = [NSMutableOrderedSet new];
    for (id entry in (NSArray *)jsonObject) {
        if (![entry isKindOfClass:[NSString class]]) {
            continue;
        }
        NSString *normalized = [self normalizedHost:entry];
        if (!normalized) {
            continue;
        }
        NSURL *url = [NSURL URLWithString:normalized];
        // Discovered backup API hosts must be TLS-only. A plain HTTP host could
        // be injected by a network attacker and would receive API traffic.
        if ([url.scheme.lowercaseString isEqualToString:@"https"]) {
            [hosts addObject:normalized];
        }
    }
    return hosts.array;
}

+ (NSString *)defaultBackupHost {
    return kDefaultBackupHost;
}

+ (BOOL)isXIslandHost:(NSString *)host {
    if (![host isKindOfClass:[NSString class]]) {
        return NO;
    }
    NSString *lowercaseHost = [host lowercaseString];
    for (NSString *suffix in @[@"nmbxd1.com", @"nmbxd.com", @"nmb.best"]) {
        if ([lowercaseHost isEqualToString:suffix] ||
            [lowercaseHost hasSuffix:[@"." stringByAppendingString:suffix]]) {
            return YES;
        }
    }
    return NO;
}

+ (NSURL *)URLForAPIPath:(NSString *)path
                   query:(NSDictionary<NSString *, id> *)query
                 baseURL:(NSString *)baseURL
                  backup:(BOOL)isBackup {
    NSString *host = [self normalizedHost:baseURL];
    if (!host.length) {
        return nil;
    }
    NSString *normalizedPath = path ?: @"";
    if (![normalizedPath hasPrefix:@"/"]) {
        normalizedPath = [@"/" stringByAppendingString:normalizedPath];
    }
    if (isBackup && [normalizedPath hasPrefix:@"/Api/"]) {
        normalizedPath = [@"/api/" stringByAppendingString:[normalizedPath substringFromIndex:5]];
    }
    NSURLComponents *components = [NSURLComponents componentsWithString:[host stringByAppendingString:normalizedPath]];
    if (!components) {
        return nil;
    }
    NSMutableArray<NSURLQueryItem *> *items = [NSMutableArray new];
    for (NSString *key in query) {
        id value = query[key];
        if ([value isKindOfClass:[NSString class]] || [value isKindOfClass:[NSNumber class]]) {
            [items addObject:[NSURLQueryItem queryItemWithName:key
                                                         value:[value description]]];
        }
    }
    // Match the legacy URL downloader's app identity parameters.
    NSString *appID = [UIApplication appId];
    NSString *version = [UIApplication bundleVersion];
    if (appID.length) {
        [items addObject:[NSURLQueryItem queryItemWithName:@"appID" value:appID]];
    }
    if (version.length) {
        [items addObject:[NSURLQueryItem queryItemWithName:@"version" value:version]];
    }
    if (items.count) {
        components.queryItems = items;
    }
    return components.URL;
}

+ (NSURL *)backupURLForPrimaryURL:(NSURL *)primaryURL {
    if (!primaryURL) {
        return nil;
    }
    // Never rewrite non-X岛 origins (for example tnmb.org) to the X岛 mirror.
    if (![self isXIslandHost:primaryURL.host]) {
        return nil;
    }
    NSString *backupHost = [[self sharedClient].cachedBackupHosts.firstObject
                            ?: [self defaultBackupHost] copy];
    NSURLComponents *components = [NSURLComponents componentsWithURL:primaryURL resolvingAgainstBaseURL:NO];
    NSURLComponents *backupComponents = [NSURLComponents componentsWithString:backupHost];
    if (!components || !backupComponents) {
        return nil;
    }
    backupComponents.path = components.path;
    backupComponents.queryItems = components.queryItems;
    backupComponents.fragment = components.fragment;
    if ([backupComponents.path hasPrefix:@"/Api/"]) {
        backupComponents.path = [@"/api/" stringByAppendingString:[backupComponents.path substringFromIndex:5]];
    }
    return backupComponents.URL;
}

#pragma mark - Session

- (NSURLSession *)session {
    if (!_session) {
        _session = [NSURLSession sharedSession];
    }
    return _session;
}

#pragma mark - Cache

- (NSArray<NSString *> *)cachedBackupHosts {
    NSArray *stored = [[NSUserDefaults standardUserDefaults] arrayForKey:kCachedBackupHostsKey];
    NSArray<NSString *> *valid = [czzAPIClient validBackupHostsFromJSONObject:stored ?: @[]];
    if (valid.count) {
        return valid;
    }
    return @[[czzAPIClient defaultBackupHost]];
}

- (void)setCachedBackupHosts:(NSArray<NSString *> *)hosts {
    NSArray<NSString *> *valid = [czzAPIClient validBackupHostsFromJSONObject:hosts ?: @[]];
    if (valid.count) {
        [[NSUserDefaults standardUserDefaults] setObject:valid forKey:kCachedBackupHostsKey];
    } else {
        [[NSUserDefaults standardUserDefaults] removeObjectForKey:kCachedBackupHostsKey];
    }
    [[NSUserDefaults standardUserDefaults] synchronize];
}

#pragma mark - Network

- (NSString *)primaryBaseURL {
    NSString *host = settingCentre.activeHost;
    if (!host.length) {
        host = settingCentre.ac_isle_host;
    }
    if (!host.length) {
        host = @"https://www.nmbxd1.com";
    }
    return [czzAPIClient normalizedHost:host] ?: @"https://www.nmbxd1.com";
}

- (void)refreshBackupHostsWithCompletion:(void (^)(NSArray<NSString *> *))completion {
    NSURL *url = [czzAPIClient URLForAPIPath:@"/Api/backupUrl"
                                       query:nil
                                     baseURL:[self primaryBaseURL]
                                      backup:NO];
    __weak typeof(self) weakSelf = self;
    NSURLSessionDataTask *task = [[self session] dataTaskWithURL:url
                                                             completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        NSError *validationError = nil;
        id json = error ? nil : [czzAPIClient JSONObjectFromData:data HTTPStatus:status isNull:NULL error:&validationError];
        NSArray<NSString *> *hosts = validationError ? @[] : [czzAPIClient validBackupHostsFromJSONObject:json];
        if (hosts.count) {
            [weakSelf setCachedBackupHosts:hosts];
        }
        NSArray<NSString *> *result = hosts.count ? hosts : [weakSelf cachedBackupHosts];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) {
                completion(result);
            }
        });
    }];
    [task resume];
}

- (NSURLSessionDataTask *)GETJSONPath:(NSString *)path
                                query:(NSDictionary<NSString *, id> *)query
                    allowBackupRetry:(BOOL)allowBackup
                           completion:(void (^)(id, NSError *))completion {
    NSString *primaryBase = [self primaryBaseURL];
    NSMutableArray<NSString *> *bases = [NSMutableArray new];
    [bases addObject:primaryBase];
    if (allowBackup && [czzAPIClient isXIslandHost:[NSURL URLWithString:primaryBase].host]) {
        for (NSString *host in [self cachedBackupHosts]) {
            if (![bases containsObject:host]) {
                [bases addObject:host];
            }
        }
    }
    NSURLSession *session = self.session;
    __block NSURLSessionDataTask *currentTask = nil;
    __block void (^attempt)(NSUInteger) = nil;
    attempt = ^(NSUInteger index) {
        if (index >= bases.count) {
            // Break the self-retaining recursive block cycle.
            void (^completionBlock)(id, NSError *) = completion;
            NSError *finalError = [NSError errorWithDomain:czzAPIErrorDomain
                                                       code:czzAPIErrorCodeNetwork
                                                   userInfo:@{NSLocalizedDescriptionKey: @"无法连接服务器"}];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completionBlock) {
                    completionBlock(nil, finalError);
                }
            });
            attempt = nil;
            return;
        }
        NSString *base = bases[index];
        BOOL isBackup = index > 0;
        NSURL *url = [czzAPIClient URLForAPIPath:path query:query baseURL:base backup:isBackup];
        if (!url) {
            attempt(index + 1);
            return;
        }
        NSURLSessionDataTask *task = [session dataTaskWithURL:url
                                      completionHandler:^(NSData *data, NSURLResponse *response, NSError *networkError) {
            if (networkError) {
                if ([networkError.domain isEqualToString:NSURLErrorDomain] &&
                    networkError.code == NSURLErrorCancelled) {
                    // A cancelled request must not be replayed on the mirror.
                    void (^completionBlock)(id, NSError *) = completion;
                    NSError *finalError = networkError;
                    dispatch_async(dispatch_get_main_queue(), ^{
                        if (completionBlock) {
                            completionBlock(nil, finalError);
                        }
                    });
                    attempt = nil;
                    return;
                }
                attempt(index + 1);
                return;
            }
            NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)response statusCode] : 0;
            NSError *validationError = nil;
            id json = [czzAPIClient JSONObjectFromData:data HTTPStatus:status isNull:NULL error:&validationError];
            BOOL retryable = status >= 500 || status == 0;
            if (retryable && validationError && index + 1 < bases.count) {
                attempt(index + 1);
                return;
            }
            // A login gate or other server envelope is a definitive answer,
            // never retry it on the mirror.
            void (^completionBlock)(id, NSError *) = completion;
            id finalResult = json;
            NSError *finalError = validationError;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completionBlock) {
                    completionBlock(finalResult, finalError);
                }
            });
            attempt = nil;
        }];
        currentTask = task;
        [task resume];
    };
    attempt(0);
    return currentTask;
}

@end
