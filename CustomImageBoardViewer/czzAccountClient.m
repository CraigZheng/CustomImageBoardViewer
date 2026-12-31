//
//  czzAccountClient.m
//  CustomImageBoardViewer
//

#import "czzAccountClient.h"
#import "czzSettingsCentre.h"

static NSString * const kLoginSessionCookieName = @"memberUserspapapa";

static NSString * CZTrimmedString(id value) {
    if (![value isKindOfClass:[NSString class]]) {
        return nil;
    }
    return [(NSString *)value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

static NSString * CZDecodedHTMLAttribute(NSString *value) {
    if (![value isKindOfClass:[NSString class]]) {
        return nil;
    }
    NSString *decoded = value;
    decoded = [decoded stringByReplacingOccurrencesOfString:@"&quot;" withString:@"\""];
    decoded = [decoded stringByReplacingOccurrencesOfString:@"&#39;" withString:@"'"];
    decoded = [decoded stringByReplacingOccurrencesOfString:@"&lt;" withString:@"<"];
    decoded = [decoded stringByReplacingOccurrencesOfString:@"&gt;" withString:@">"];
    decoded = [decoded stringByReplacingOccurrencesOfString:@"&amp;" withString:@"&"];
    return decoded;
}

static NSString * CZValidatedUserhashCandidate(NSString *candidate) {
    NSString *value = CZTrimmedString(candidate);
    if (value.length < 4 || value.length > 128) {
        return nil;
    }
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-"];
    if ([value rangeOfCharacterFromSet:[allowed invertedSet]].location != NSNotFound) {
        return nil;
    }
    static NSSet<NSString *> *errorWords;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        errorWords = [NSSet setWithArray:@[
            @"error", @"errors", @"failed", @"failure", @"false", @"invalid",
            @"denied", @"forbidden", @"unauthorized", @"notfound", @"not_found",
            @"exception", @"null", @"none", @"undefined"
        ]];
    });
    if ([errorWords containsObject:value.lowercaseString]) {
        return nil;
    }
    return value;
}

@implementation czzAccountCookieInfo
@end

@interface czzAccountClient ()
@property (nonatomic, strong) NSURLSession *session;
@property (atomic, copy) NSDictionary<NSString *, NSString *> *loginHiddenFields;
@property (atomic, copy) NSDictionary<NSString *, NSString *> *cookieFormHiddenFields;
+ (BOOL)isSecureLoginURL:(NSURL *)url;
@end

@implementation czzAccountClient
@synthesize session = _session;

+ (instancetype)sharedClient {
    static czzAccountClient *client;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        client = [self new];
    });
    return client;
}

#pragma mark - HTML parsing helpers

+ (NSArray<czzAccountCookieInfo *> *)cookieInfosFromListHTML:(NSString *)html {
    if (![html isKindOfClass:[NSString class]] || !html.length) {
        return @[];
    }
    NSRegularExpression *regex = [NSRegularExpression regularExpressionWithPattern:@"(?:export|switchTo)/id/(\\d+)\\.html"
                                                                           options:NSRegularExpressionCaseInsensitive
                                                                             error:nil];
    NSMutableOrderedSet<NSString *> *ids = [NSMutableOrderedSet new];
    [regex enumerateMatchesInString:html options:0 range:NSMakeRange(0, html.length) usingBlock:^(NSTextCheckingResult * _Nullable result, NSMatchingFlags flags, BOOL * _Nonnull stop) {
        if (result.numberOfRanges >= 2) {
            NSString *identifier = [html substringWithRange:[result rangeAtIndex:1]];
            if (identifier.length) {
                [ids addObject:identifier];
            }
        }
    }];
    NSMutableArray<czzAccountCookieInfo *> *infos = [NSMutableArray new];
    for (NSString *identifier in ids) {
        czzAccountCookieInfo *info = [czzAccountCookieInfo new];
        info.cookieID = identifier;
        info.label = [NSString stringWithFormat:@"饼干 #%@", identifier];
        // Look in a small window around the id for a status/label.
        NSRange idRange = [html rangeOfString:identifier];
        NSRange windowRange = NSMakeRange(idRange.location > 80 ? idRange.location - 80 : 0,
                                          MIN(html.length - (idRange.location > 80 ? idRange.location - 80 : 0), 240));
        NSString *window = [html substringWithRange:windowRange];
        if ([window containsString:@"使用中"] || [window containsString:@"当前"]) {
            info.statusText = @"使用中";
            info.active = YES;
        } else {
            info.statusText = @"可用";
        }
        NSRegularExpression *labelRegex = [NSRegularExpression regularExpressionWithPattern:@"(?:title|data-label|alt)=[\"']([^\"']{1,30})[\"']"
                                                                                    options:NSRegularExpressionCaseInsensitive
                                                                                      error:nil];
        NSTextCheckingResult *labelMatch = [labelRegex firstMatchInString:window options:0 range:NSMakeRange(0, window.length)];
        if (labelMatch.numberOfRanges >= 2) {
            NSString *label = [window substringWithRange:[labelMatch rangeAtIndex:1]];
            if (label.length) {
                info.label = label;
            }
        }
        [infos addObject:info];
    }
    return infos;
}

+ (NSString *)cookieValueFromExportHTML:(NSString *)html {
    if (![html isKindOfClass:[NSString class]] || !html.length) {
        return nil;
    }
    NSArray<NSString *> *patterns = @[
        @"(?<![A-Za-z0-9_])userhash=([A-Za-z0-9_\\-]{4,128})",
        @"name=[\"']userhash[\"'][^>]*value=[\"']([^\"']+)[\"']",
        @"value=[\"']([^\"']+)[\"'][^>]*name=[\"']userhash[\"']",
        @"<textarea[^>]*>\\s*([A-Za-z0-9_\\-]{4,128})\\s*</textarea>",
        @"<code[^>]*>\\s*([A-Za-z0-9_\\-]{4,128})\\s*</code>",
        @"<pre[^>]*>\\s*([A-Za-z0-9_\\-]{4,128})\\s*</pre>"
    ];
    for (NSString *pattern in patterns) {
        NSRegularExpression *regex = [NSRegularExpression regularExpressionWithPattern:pattern
                                                                               options:NSRegularExpressionCaseInsensitive
                                                                                 error:nil];
        NSTextCheckingResult *match = [regex firstMatchInString:html options:0 range:NSMakeRange(0, html.length)];
        if (match.numberOfRanges >= 2) {
            NSString *value = [html substringWithRange:[match rangeAtIndex:1]];
            NSString *validated = CZValidatedUserhashCandidate(value);
            if (validated.length) {
                return validated;
            }
        }
    }
    // Fallback: a page containing only the cookie value (possibly inside whitespace).
    NSString *text = [html stringByReplacingOccurrencesOfString:@"<[^>]+>" withString:@" " options:NSRegularExpressionSearch range:NSMakeRange(0, html.length)];
    text = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (text.length && [text rangeOfCharacterFromSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].location == NSNotFound) {
        return CZValidatedUserhashCandidate(text);
    }
    return nil;
}

+ (NSDictionary<NSString *, NSString *> *)hiddenFormFieldsFromHTML:(NSString *)html {
    if (![html isKindOfClass:[NSString class]] || !html.length) {
        return @{};
    }
    NSRegularExpression *tagRegex = [NSRegularExpression regularExpressionWithPattern:@"<input\\b[^>]*>"
                                                                             options:NSRegularExpressionCaseInsensitive
                                                                               error:nil];
    NSRegularExpression *attributeRegex = [NSRegularExpression regularExpressionWithPattern:@"([A-Za-z_:][-A-Za-z0-9_:.]*)\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s\"'>]+))"
                                                                                    options:0
                                                                                      error:nil];
    NSMutableDictionary<NSString *, NSString *> *fields = [NSMutableDictionary new];
    [tagRegex enumerateMatchesInString:html options:0 range:NSMakeRange(0, html.length) usingBlock:^(NSTextCheckingResult * _Nullable tagResult, NSMatchingFlags flags, BOOL * _Nonnull stop) {
        if (!tagResult) {
            return;
        }
        NSString *tag = [html substringWithRange:tagResult.range];
        __block NSString *type = nil;
        __block NSString *name = nil;
        __block NSString *value = nil;
        [attributeRegex enumerateMatchesInString:tag options:0 range:NSMakeRange(0, tag.length) usingBlock:^(NSTextCheckingResult * _Nullable attrResult, NSMatchingFlags flags, BOOL * _Nonnull stopAttributes) {
            if (!attrResult || attrResult.numberOfRanges < 5) {
                return;
            }
            NSString *attributeName = [[tag substringWithRange:[attrResult rangeAtIndex:1]] lowercaseString];
            NSString *attributeValue = nil;
            for (NSInteger index = 2; index <= 4; index++) {
                if ([attrResult rangeAtIndex:index].location != NSNotFound) {
                    attributeValue = [tag substringWithRange:[attrResult rangeAtIndex:index]];
                    break;
                }
            }
            attributeValue = CZDecodedHTMLAttribute(attributeValue);
            if ([attributeName isEqualToString:@"type"]) {
                type = attributeValue.lowercaseString;
            } else if ([attributeName isEqualToString:@"name"]) {
                name = attributeValue;
            } else if ([attributeName isEqualToString:@"value"]) {
                value = attributeValue;
            }
        }];
        if ([type isEqualToString:@"hidden"] && name.length) {
            fields[name] = value ?: @"";
        }
    }];
    return fields.copy;
}

+ (BOOL)loginResponseIndicatesSuccess:(NSString *)html statusCode:(NSInteger)statusCode location:(NSString *)location {
    if (statusCode < 200 || statusCode >= 400) {
        return NO;
    }
    if ([self isPermissionDeniedHTML:html]) {
        return NO;
    }
    NSString *lowerLocation = location.lowercaseString ?: @"";
    if ([lowerLocation containsString:@"login.html"]) {
        return NO;
    }
    NSString *text = html ?: @"";
    for (NSString *failure in @[@"验证码错误", @"验证码不正确", @"密码错误", @"账号不存在", @"用户不存在", @"请填写", @"登录失败"]) {
        if ([text containsString:failure]) {
            return NO;
        }
    }
    if ([text containsString:@"退出"] || [text containsString:@"登录成功"] ||
        [text containsString:@"Cookie/index"] ||
        [lowerLocation containsString:@"/member/user/cookie"] ||
        [lowerLocation containsString:@"/member/user/index/index"]) {
        return YES;
    }
    return statusCode == 302 || statusCode == 303;
}

+ (BOOL)isPermissionDeniedHTML:(NSString *)html {
    if (![html isKindOfClass:[NSString class]] || !html.length) {
        return NO;
    }
    if ([html containsString:@"并没有权限访问"]) {
        return YES;
    }
    // The jump page links to the login form; require the jump-page marker too
    // so normal pages that merely link to login are not misclassified.
    if ([html containsString:@"请等待自动跳转"] &&
        [html containsString:@"/Member/User/Index/login.html"]) {
        return YES;
    }
    return NO;
}

+ (BOOL)formResponseIndicatesSuccess:(NSString *)html statusCode:(NSInteger)statusCode {
    if (statusCode < 200 || statusCode >= 400) {
        return NO;
    }
    NSString *text = html ?: @"";
    for (NSString *failure in @[@"验证码错误", @"验证码不正确", @"失败", @"错误", @"error"]) {
        if ([text rangeOfString:failure options:NSCaseInsensitiveSearch].location != NSNotFound) {
            return NO;
        }
    }
    return [text containsString:@"成功"] || statusCode == 302 || statusCode == 303;
}

+ (NSString *)formEncodedStringForParameters:(NSDictionary<NSString *, NSString *> *)parameters {
    NSMutableArray<NSString *> *pairs = [NSMutableArray new];
    for (NSString *key in parameters) {
        NSString *value = parameters[key] ?: @"";
        NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~"];
        NSString *encodedKey = [key stringByAddingPercentEncodingWithAllowedCharacters:allowed] ?: key;
        NSString *encodedValue = [value stringByAddingPercentEncodingWithAllowedCharacters:allowed] ?: value;
        [pairs addObject:[NSString stringWithFormat:@"%@=%@", encodedKey, encodedValue]];
    }
    return [pairs componentsJoinedByString:@"&"];
}

+ (NSURL *)URLForPath:(NSString *)path query:(NSDictionary<NSString *, NSString *> *)query {
    // Account/cookie HTML flows only exist on the main X岛 site; ignore
    // alternate/BT or test-mutated hosts.
    NSString *host = settingCentre.ac_isle_host;
    if ([host rangeOfString:@"nmbxd" options:NSCaseInsensitiveSearch].location == NSNotFound) {
        host = @"https://www.nmbxd1.com/";
    }
    NSURL *base = [NSURL URLWithString:host];
    NSURLComponents *components = [NSURLComponents componentsWithURL:base resolvingAgainstBaseURL:NO];
    components.path = path;
    if (query.count) {
        NSMutableArray<NSURLQueryItem *> *items = [NSMutableArray new];
        for (NSString *key in query) {
            [items addObject:[NSURLQueryItem queryItemWithName:key value:query[key]]];
        }
        components.queryItems = items;
    }
    return components.URL;
}

+ (BOOL)hasActiveSession {
    return [self hasActiveSessionInCookieStorage:[NSHTTPCookieStorage sharedHTTPCookieStorage]];
}

+ (BOOL)hasActiveSessionInCookieStorage:(NSHTTPCookieStorage *)cookieStorage {
    if (!cookieStorage) {
        return NO;
    }
    NSDate *now = [NSDate date];
    for (NSHTTPCookie *cookie in [cookieStorage cookies]) {
        if (![cookie.name isEqualToString:kLoginSessionCookieName]) {
            continue;
        }
        if (!cookie.value.length || [cookie.value isEqualToString:@"deleted"]) {
            continue;
        }
        if (cookie.expiresDate && [cookie.expiresDate compare:now] != NSOrderedDescending) {
            continue;
        }
        return YES;
    }
    return NO;
}

+ (void)clearSessionCookiesInCookieStorage:(NSHTTPCookieStorage *)cookieStorage {
    if (!cookieStorage) {
        return;
    }
    NSSet<NSString *> *sessionNames = [NSSet setWithArray:@[kLoginSessionCookieName, @"PHPSESSID"]];
    for (NSHTTPCookie *cookie in [[cookieStorage cookies] copy]) {
        if ([sessionNames containsObject:cookie.name]) {
            [cookieStorage deleteCookie:cookie];
        }
    }
}

#pragma mark - Network

- (NSURLSession *)session {
    [NSHTTPCookieStorage sharedHTTPCookieStorage].cookieAcceptPolicy = NSHTTPCookieAcceptPolicyAlways;
    if (!_session) {
        _session = [NSURLSession sharedSession];
    }
    return _session;
}

+ (BOOL)isSecureLoginURL:(NSURL *)url {
    return [url.scheme.lowercaseString isEqualToString:@"https"] && url.host.length > 0;
}

- (NSMutableURLRequest *)requestForPath:(NSString *)path
                                  query:(NSDictionary<NSString *, NSString *> *)query
                                 method:(NSString *)method {
    NSURL *url = [czzAccountClient URLForPath:path query:query];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url
                                                           cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                       timeoutInterval:20];
    request.HTTPMethod = method;
    request.HTTPShouldHandleCookies = YES;
    [request setValue:@"zh-CN,zh;q=0.9" forHTTPHeaderField:@"Accept-Language"];
    if (url.scheme.length && url.host.length) {
        [request setValue:[NSString stringWithFormat:@"%@://%@/Member/User/Index/login.html", url.scheme, url.host]
       forHTTPHeaderField:@"Referer"];
    }
    return request;
}

- (void)fetchCaptchaWithCompletion:(void (^)(NSData *, NSError *))completion {
    NSMutableURLRequest *request = [self requestForPath:@"/Member/User/Index/verify.html" query:@{@"t": [NSString stringWithFormat:@"%ld", (long)[NSDate date].timeIntervalSince1970]} method:@"GET"];
    [[self.session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        BOOL ok = !error && status >= 200 && status < 300 && data.length > 0;
        NSError *resultError = error;
        if (!ok && !resultError) {
            resultError = [NSError errorWithDomain:@"czzAccountClient" code:status ?: 1 userInfo:@{NSLocalizedDescriptionKey: @"验证码获取失败"}];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(ok ? data : nil, resultError);
        });
    }] resume];
}

- (void)fetchLoginFormWithCompletion:(void (^)(NSDictionary<NSString *, NSString *> *, NSError *))completion {
    NSMutableURLRequest *request = [self requestForPath:@"/Member/User/Index/login.html" query:nil method:@"GET"];
    [[self.session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        NSString *html = data.length ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
        BOOL ok = !error && status >= 200 && status < 300;
        NSDictionary<NSString *, NSString *> *fields = ok ? [czzAccountClient hiddenFormFieldsFromHTML:html] : @{};
        if (ok) {
            self.loginHiddenFields = fields;
        } else {
            self.loginHiddenFields = nil;
        }
        NSError *resultError = error;
        if (!ok && !resultError) {
            resultError = [NSError errorWithDomain:@"czzAccountClient" code:status ?: 1 userInfo:@{NSLocalizedDescriptionKey: @"登录表单获取失败"}];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(fields, resultError);
        });
    }] resume];
}

- (void)loginWithEmail:(NSString *)email password:(NSString *)password verify:(NSString *)verify completion:(void (^)(BOOL, NSString *))completion {
    NSURL *loginURL = [czzAccountClient URLForPath:@"/Member/User/Index/login.html" query:nil];
    if (![czzAccountClient isSecureLoginURL:loginURL]) {
        if (completion) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(NO, @"登录必须使用 HTTPS，已阻止不安全的密码提交");
            });
        }
        return;
    }
    NSMutableDictionary<NSString *, NSString *> *parameters = [NSMutableDictionary dictionaryWithDictionary:self.loginHiddenFields ?: @{}];
    parameters[@"email"] = email ?: @"";
    parameters[@"password"] = password ?: @"";
    parameters[@"verify"] = verify ?: @"";
    NSString *body = [czzAccountClient formEncodedStringForParameters:parameters];
    NSMutableURLRequest *request = [self requestForPath:@"/Member/User/Index/login.html" query:nil method:@"POST"];
    [request setValue:@"application/x-www-form-urlencoded" forHTTPHeaderField:@"Content-Type"];
    request.HTTPBody = [body dataUsingEncoding:NSUTF8StringEncoding];
    [[self.session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        NSString *html = data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
        NSString *location = response.URL.path;
        BOOL success = error == nil && [czzAccountClient loginResponseIndicatesSuccess:html statusCode:status location:location];
        NSString *message = success ? @"登录成功" : (error.localizedDescription ?: @"登录失败，请检查邮箱、密码与验证码");
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(success, message);
        });
    }] resume];
}

- (void)fetchCookieListWithCompletion:(void (^)(NSArray<czzAccountCookieInfo *> *, NSError *))completion {
    NSMutableURLRequest *request = [self requestForPath:@"/Member/User/Cookie/index.html" query:nil method:@"GET"];
    [[self.session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        NSString *html = data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
        NSArray<czzAccountCookieInfo *> *cookies = nil;
        NSError *resultError = error;
        if (!resultError && status >= 200 && status < 300) {
            BOOL permissionDenied = [czzAccountClient isPermissionDeniedHTML:html];
            if (permissionDenied) {
                self.cookieFormHiddenFields = nil;
                resultError = [NSError errorWithDomain:@"czzAccountClient" code:status userInfo:@{NSLocalizedDescriptionKey: @"需要先登录账号"}];
            } else {
                cookies = [czzAccountClient cookieInfosFromListHTML:html];
                self.cookieFormHiddenFields = [czzAccountClient hiddenFormFieldsFromHTML:html ?: @""];
                if (!cookies.count && [self.class loginResponseIndicatesSuccess:html statusCode:status location:response.URL.path] == NO) {
                    resultError = [NSError errorWithDomain:@"czzAccountClient" code:status userInfo:@{NSLocalizedDescriptionKey: @"需要先登录账号"}];
                }
            }
        } else if (!resultError) {
            self.cookieFormHiddenFields = nil;
            resultError = [NSError errorWithDomain:@"czzAccountClient" code:status userInfo:@{NSLocalizedDescriptionKey: @"饼干列表获取失败"}];
        }
        if (resultError) {
            self.cookieFormHiddenFields = nil;
            cookies = nil;
        }
        self.cachedCookies = cookies ?: self.cachedCookies;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(cookies, resultError);
        });
    }] resume];
}

- (void)exportCookieWithID:(NSString *)cookieID completion:(void (^)(NSString *, NSError *))completion {
    NSString *path = [NSString stringWithFormat:@"/Member/User/Cookie/export/id/%@.html", cookieID ?: @""];
    NSMutableURLRequest *request = [self requestForPath:path query:nil method:@"GET"];
    [[self.session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        NSString *html = data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
        NSString *value = [czzAccountClient cookieValueFromExportHTML:html];
        NSError *resultError = error;
        if (!resultError && [czzAccountClient isPermissionDeniedHTML:html]) {
            resultError = [NSError errorWithDomain:@"czzAccountClient" code:status userInfo:@{NSLocalizedDescriptionKey: @"需要先登录账号"}];
        } else if (!resultError && (status < 200 || status >= 300)) {
            resultError = [NSError errorWithDomain:@"czzAccountClient" code:status userInfo:@{NSLocalizedDescriptionKey: @"饼干导出失败"}];
        } else if (!resultError && !value.length) {
            resultError = [NSError errorWithDomain:@"czzAccountClient" code:1 userInfo:@{NSLocalizedDescriptionKey: @"饼干数值解析失败"}];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(value, resultError);
        });
    }] resume];
}

- (void)switchToCookieWithID:(NSString *)cookieID completion:(void (^)(BOOL, NSString *))completion {
    NSString *path = [NSString stringWithFormat:@"/Member/User/Cookie/switchTo/id/%@.html", cookieID ?: @""];
    NSMutableURLRequest *request = [self requestForPath:path query:nil method:@"GET"];
    [[self.session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        NSString *html = data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
        NSString *finalPath = [response.URL.path lowercaseString] ?: @"";
        BOOL permissionDenied = [czzAccountClient isPermissionDeniedHTML:html] ||
            [finalPath containsString:@"/member/user/index/login"];
        BOOL ok = !error && status >= 200 && status < 400 && !permissionDenied;
        NSString *message = ok ? @"已切换服务器端饼干" : (permissionDenied ? @"需要先登录账号" : (error.localizedDescription ?: @"切换饼干失败"));
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(ok, message);
        });
    }] resume];
}

- (void)applyForCookieWithVerify:(NSString *)verify completion:(void (^)(BOOL, NSString *))completion {
    NSMutableDictionary<NSString *, NSString *> *parameters = [NSMutableDictionary dictionaryWithDictionary:self.cookieFormHiddenFields ?: @{}];
    parameters[@"verify"] = verify ?: @"";
    NSString *body = [czzAccountClient formEncodedStringForParameters:parameters];
    NSMutableURLRequest *request = [self requestForPath:@"/Member/User/Cookie/apply.html" query:nil method:@"POST"];
    [request setValue:@"application/x-www-form-urlencoded" forHTTPHeaderField:@"Content-Type"];
    request.HTTPBody = [body dataUsingEncoding:NSUTF8StringEncoding];
    [[self.session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        NSString *html = data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
        BOOL permissionDenied = [czzAccountClient isPermissionDeniedHTML:html];
        BOOL ok = !error && !permissionDenied && [czzAccountClient formResponseIndicatesSuccess:html statusCode:status];
        NSString *message = ok ? @"申请饼干成功" : (permissionDenied ? @"需要先登录账号" : (error.localizedDescription ?: @"申请饼干失败"));
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(ok, message);
        });
    }] resume];
}

- (void)deleteCookieWithID:(NSString *)cookieID verify:(NSString *)verify completion:(void (^)(BOOL, NSString *))completion {
    NSString *path = [NSString stringWithFormat:@"/Member/User/Cookie/delete/id/%@.html", cookieID ?: @""];
    NSMutableDictionary<NSString *, NSString *> *parameters = [NSMutableDictionary dictionaryWithDictionary:self.cookieFormHiddenFields ?: @{}];
    parameters[@"verify"] = verify ?: @"";
    NSString *body = [czzAccountClient formEncodedStringForParameters:parameters];
    NSMutableURLRequest *request = [self requestForPath:path query:nil method:@"POST"];
    [request setValue:@"application/x-www-form-urlencoded" forHTTPHeaderField:@"Content-Type"];
    request.HTTPBody = [body dataUsingEncoding:NSUTF8StringEncoding];
    [[self.session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        NSString *html = data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
        BOOL permissionDenied = [czzAccountClient isPermissionDeniedHTML:html];
        BOOL ok = !error && !permissionDenied && [czzAccountClient formResponseIndicatesSuccess:html statusCode:status];
        NSString *message = ok ? @"饼干已删除" : (permissionDenied ? @"需要先登录账号" : (error.localizedDescription ?: @"删除饼干失败"));
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(ok, message);
        });
    }] resume];
}

- (void)logoutWithCompletion:(void (^)(BOOL, NSString *))completion {
    [czzAccountClient clearSessionCookiesInCookieStorage:[NSHTTPCookieStorage sharedHTTPCookieStorage]];
    self.cachedCookies = nil;
    self.loginHiddenFields = nil;
    self.cookieFormHiddenFields = nil;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (completion) {
            completion(YES, @"已退出账号");
        }
    });
}

@end
