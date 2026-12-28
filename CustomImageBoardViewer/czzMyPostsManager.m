//
//  czzMyPostsManager.m
//  CustomImageBoardViewer
//

#import "czzMyPostsManager.h"
#import "czzAPIClient.h"
#import "czzPostSender.h"
#import "czzSettingsCentre.h"

NSString * const kMyPostsDidChangeNotification = @"czzMyPostsDidChangeNotification";
static NSString * const kMyPostsKey = @"czzMyPosts.v1";
static NSUInteger const kMaxMyPosts = 200;

@implementation czzMyPost

- (NSDictionary *)dictionaryRepresentation {
    return @{
        @"postID": @(self.postID),
        @"threadID": @(self.threadID),
        @"isReply": @(self.isReply),
        @"title": self.title ?: @"",
        @"contentSummary": self.contentSummary ?: @"",
        @"authorUID": self.authorUID ?: @"",
        @"dateString": self.dateString ?: @"",
        @"recordedAt": @(self.recordedAt.timeIntervalSince1970)
    };
}

- (instancetype)initWithDictionary:(NSDictionary *)dictionary {
    self = [super init];
    if (self) {
        _postID = [dictionary[@"postID"] integerValue];
        _threadID = [dictionary[@"threadID"] integerValue];
        _isReply = [dictionary[@"isReply"] boolValue];
        _title = [dictionary[@"title"] copy] ?: @"";
        _contentSummary = [dictionary[@"contentSummary"] copy] ?: @"";
        _authorUID = [dictionary[@"authorUID"] copy] ?: @"";
        _dateString = [dictionary[@"dateString"] copy] ?: @"";
        NSTimeInterval recorded = [dictionary[@"recordedAt"] doubleValue];
        _recordedAt = recorded > 0 ? [NSDate dateWithTimeIntervalSince1970:recorded] : [NSDate date];
    }
    return self;
}

@end

@interface czzMyPostsManager ()
@property (nonatomic, strong) NSMutableArray<czzMyPost *> *mutablePosts;
@end

@implementation czzMyPostsManager

+ (instancetype)sharedManager {
    static czzMyPostsManager *manager;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        manager = [self new];
    });
    return manager;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [self load];
    }
    return self;
}

- (void)load {
    self.mutablePosts = [NSMutableArray new];
    NSArray *stored = [[NSUserDefaults standardUserDefaults] arrayForKey:kMyPostsKey];
    for (NSDictionary *dict in stored) {
        if ([dict isKindOfClass:[NSDictionary class]]) {
            czzMyPost *post = [[czzMyPost alloc] initWithDictionary:dict];
            if (post.postID > 0 || post.threadID > 0) {
                [self.mutablePosts addObject:post];
            }
        }
    }
}

- (void)save {
    NSMutableArray *stored = [NSMutableArray new];
    for (czzMyPost *post in self.mutablePosts) {
        [stored addObject:[post dictionaryRepresentation]];
    }
    [[NSUserDefaults standardUserDefaults] setObject:stored forKey:kMyPostsKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:kMyPostsDidChangeNotification object:self];
}

- (NSArray<czzMyPost *> *)posts {
    return [self.mutablePosts copy] ?: @[];
}

- (void)addPost:(czzMyPost *)post {
    if (!post || (post.postID <= 0 && post.threadID <= 0)) {
        return;
    }
    NSUInteger existingIndex = [self.mutablePosts indexOfObjectPassingTest:^BOOL(czzMyPost *candidate, NSUInteger idx, BOOL *stop) {
        return candidate.postID > 0 && candidate.postID == post.postID;
    }];
    if (existingIndex != NSNotFound) {
        [self.mutablePosts removeObjectAtIndex:existingIndex];
    }
    [self.mutablePosts insertObject:post atIndex:0];
    while (self.mutablePosts.count > kMaxMyPosts) {
        [self.mutablePosts removeLastObject];
    }
    [self save];
}

- (void)clearPosts {
    [self.mutablePosts removeAllObjects];
    [self save];
}

- (void)reload {
    [self load];
    [[NSNotificationCenter defaultCenter] postNotificationName:kMyPostsDidChangeNotification object:self];
}

+ (NSString *)plainSummaryFromHTML:(NSString *)html {
    if (![html isKindOfClass:[NSString class]] || !html.length) {
        return @"";
    }
    NSString *text = [html stringByReplacingOccurrencesOfString:@"<br\\s*/?>" withString:@"\n" options:NSRegularExpressionSearch range:NSMakeRange(0, html.length)];
    text = [text stringByReplacingOccurrencesOfString:@"<[^>]+>" withString:@"" options:NSRegularExpressionSearch range:NSMakeRange(0, text.length)];
    text = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (text.length > 120) {
        text = [[text substringToIndex:117] stringByAppendingString:@"..."];
    }
    return text;
}

+ (czzMyPost *)postFromJSONDictionary:(NSDictionary *)dictionary parentThreadID:(NSInteger)parentThreadID {
    if (![dictionary isKindOfClass:[NSDictionary class]]) {
        return nil;
    }
    czzMyPost *post = [czzMyPost new];
    post.postID = [dictionary[@"id"] integerValue];
    id parent = dictionary[@"parent"] ?: dictionary[@"resto"];
    NSInteger parentID = [parent respondsToSelector:@selector(integerValue)] ? [parent integerValue] : 0;
    post.threadID = parentThreadID > 0 ? parentThreadID : (parentID > 0 ? parentID : post.postID);
    post.isReply = parentThreadID > 0 || parentID > 0;
    post.title = [dictionary[@"title"] isKindOfClass:[NSString class]] ? dictionary[@"title"] : @"";
    post.contentSummary = [self plainSummaryFromHTML:[dictionary[@"content"] isKindOfClass:[NSString class]] ? dictionary[@"content"] : @""];
    post.authorUID = [dictionary[@"user_hash"] isKindOfClass:[NSString class]] ? dictionary[@"user_hash"] : @"";
    post.dateString = [dictionary[@"now"] isKindOfClass:[NSString class]] ? dictionary[@"now"] : @"";
    post.recordedAt = [NSDate date];
    if (post.postID <= 0 && post.threadID <= 0) {
        return nil;
    }
    return post;
}

+ (NSString *)trimmedComparisonText:(NSString *)text {
    if (![text isKindOfClass:[NSString class]]) {
        return @"";
    }
    NSString *plain = [self plainSummaryFromHTML:text];
    plain = [plain stringByReplacingOccurrencesOfString:@"\\s+" withString:@"" options:NSRegularExpressionSearch range:NSMakeRange(0, plain.length)];
    return plain;
}

+ (BOOL)lastPostJSON:(NSDictionary *)dictionary matchesPostSender:(czzPostSender *)postSender {
    if (![dictionary isKindOfClass:[NSDictionary class]] || !postSender) {
        return NO;
    }
    NSString *lastContent = [self trimmedComparisonText:dictionary[@"content"]];
    NSString *sentContent = [self trimmedComparisonText:postSender.content];
    if (lastContent.length && sentContent.length) {
        // Replies may include a leading >>No.xxx quote; match on the body too.
        if ([lastContent isEqualToString:sentContent] ||
            [lastContent containsString:sentContent] ||
            [sentContent containsString:lastContent]) {
            return YES;
        }
    }
    NSString *lastTitle = [dictionary[@"title"] isKindOfClass:[NSString class]] ? dictionary[@"title"] : @"";
    if (postSender.title.length && [lastTitle isEqualToString:postSender.title]) {
        return YES;
    }
    return postSender.imgData != nil;
}

+ (BOOL)isValidLastPostResponse:(id)jsonObject isNull:(BOOL)isNull hasPost:(BOOL *)hasPost {
    if (hasPost) *hasPost = NO;
    if (isNull || jsonObject == nil) {
        return NO;
    }
    if ([jsonObject isKindOfClass:[NSDictionary class]]) {
        if (hasPost) *hasPost = YES;
        return YES;
    }
    if ([jsonObject isKindOfClass:[NSArray class]]) {
        // Some clients treat [] as a valid cookie that has no posts yet.
        return YES;
    }
    return NO;
}

+ (void)fetchLastPostWithCompletion:(void (^)(id, BOOL, BOOL, NSError *))completion {
    [self fetchLastPostWithCompletion:completion session:[NSURLSession sharedSession]];
}

+ (void)fetchLastPostWithCompletion:(void (^)(id, BOOL, BOOL, NSError *))completion session:(NSURLSession *)session {
    NSString *base = settingCentre.activeHost.length ? settingCentre.activeHost : settingCentre.ac_isle_host;
    if (!base.length) base = @"https://www.nmbxd1.com";
    NSURL *url = [czzAPIClient URLForAPIPath:@"/Api/getLastPost" query:nil baseURL:base backup:NO];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url
                                                           cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                       timeoutInterval:20];
    request.HTTPMethod = @"GET";
    request.HTTPShouldHandleCookies = YES;
    NSURLSession *activeSession = session ?: [NSURLSession sharedSession];
    NSURLSessionDataTask *task = [activeSession dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        if (error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) completion(nil, NO, NO, error);
            });
            return;
        }
        BOOL isNull = NO;
        NSError *validationError = nil;
        id json = [czzAPIClient JSONObjectFromData:data HTTPStatus:status isNull:&isNull error:&validationError];
        BOOL valid = !validationError && [self isValidLastPostResponse:json isNull:isNull hasPost:NULL];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) {
                completion(json, isNull, valid, validationError);
            }
        });
    }];
    [task resume];
}

+ (void)validateCurrentCookieWithCompletion:(void (^)(BOOL, BOOL, NSDictionary *, NSString *))completion {
    [self fetchLastPostWithCompletion:^(id jsonObject, BOOL isNull, BOOL validCookie, NSError *error) {
        BOOL hasPost = NO;
        [self isValidLastPostResponse:jsonObject isNull:isNull hasPost:&hasPost];
        NSDictionary *post = [jsonObject isKindOfClass:[NSDictionary class]] ? jsonObject : nil;
        NSString *message;
        if (error) {
            message = error.localizedDescription ?: @"验证失败";
        } else if (!validCookie) {
            message = @"当前饼干无效或已过期";
        } else if (hasPost) {
            message = [NSString stringWithFormat:@"饼干有效，最近发言 No.%ld", (long)[jsonObject[@"id"] integerValue]];
        } else {
            message = @"饼干有效（暂无发言记录）";
        }
        if (completion) {
            completion(validCookie, hasPost, post, message);
        }
    }];
}

+ (void)confirmPostSender:(czzPostSender *)postSender completion:(void (^)(BOOL, czzMyPost *))completion {
    if (!postSender) {
        if (completion) completion(NO, nil);
        return;
    }
    [self fetchLastPostWithCompletion:^(id jsonObject, BOOL isNull, BOOL validCookie, NSError *error) {
        NSDictionary *lastPost = [jsonObject isKindOfClass:[NSDictionary class]] ? jsonObject : nil;
        if (!validCookie || !lastPost) {
            if (completion) completion(NO, nil);
            return;
        }
        NSInteger parentID = postSender.parentThread.ID;
        BOOL matches = [self lastPostJSON:lastPost matchesPostSender:postSender];
        czzMyPost *post = [self postFromJSONDictionary:lastPost parentThreadID:parentID];
        if (post && matches) {
            [[self sharedManager] addPost:post];
        }
        if (completion) completion(matches, matches ? post : nil);
    }];
}

@end
