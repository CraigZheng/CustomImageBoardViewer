//
//  czzMyPostsTests.m
//  CustomImageBoardViewerTests
//

#import <XCTest/XCTest.h>
#import "czzMyPostsManager.h"
#import "czzPostSender.h"
#import "czzAPIClient.h"
#import "czzSettingsCentre.h"

@interface czzMyPostsManager (Testing)
- (void)load;
+ (void)fetchLastPostWithCompletion:(void (^)(id jsonObject, BOOL isNull, BOOL validCookie, NSError *error))completion
                            session:(NSURLSession *)session;
@end

@interface CZLastPostMockURLProtocol : NSURLProtocol
+ (void)setHandler:(NSData *(^)(NSURLRequest *request))handler;
+ (NSInteger)requestCount;
+ (void)reset;
@end

static NSData *(^sLastPostHandler)(NSURLRequest *);
static NSInteger sLastPostRequestCount = 0;

@implementation CZLastPostMockURLProtocol

+ (BOOL)canInitWithRequest:(NSURLRequest *)request {
    return [request.URL.host isEqualToString:@"fixture.invalid"];
}

+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request {
    return request;
}

+ (void)setHandler:(NSData *(^)(NSURLRequest *))handler {
    @synchronized(self) {
        sLastPostHandler = [handler copy];
    }
}

+ (NSInteger)requestCount {
    @synchronized(self) {
        return sLastPostRequestCount;
    }
}

+ (void)reset {
    @synchronized(self) {
        sLastPostHandler = nil;
        sLastPostRequestCount = 0;
    }
}

- (void)startLoading {
    NSURLRequest *request = self.request;
    @synchronized([CZLastPostMockURLProtocol class]) {
        sLastPostRequestCount += 1;
    }
    NSData *(^handler)(NSURLRequest *) = nil;
    @synchronized([CZLastPostMockURLProtocol class]) {
        handler = sLastPostHandler;
    }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSData *data = handler ? handler(request) : [NSData data];
        NSHTTPURLResponse *response = [[NSHTTPURLResponse alloc] initWithURL:request.URL
                                                                  statusCode:200
                                                                 HTTPVersion:@"HTTP/1.1"
                                                                headerFields:nil];
        [self.client URLProtocol:self didReceiveResponse:response cacheStoragePolicy:NSURLCacheStorageNotAllowed];
        [self.client URLProtocol:self didLoadData:data ?: [NSData data]];
        [self.client URLProtocolDidFinishLoading:self];
    });
}

- (void)stopLoading {
}

@end

@interface czzMyPostsTests : XCTestCase
@property (nonatomic, strong) id savedPosts;
@property (nonatomic, copy) NSString *savedActiveHost;
@end

@implementation czzMyPostsTests

- (void)setUp {
    [super setUp];
    self.savedPosts = [[NSUserDefaults standardUserDefaults] objectForKey:@"czzMyPosts.v1"];
    self.savedActiveHost = settingCentre.activeHost;
}

- (void)tearDown {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (self.savedPosts) {
        [defaults setObject:self.savedPosts forKey:@"czzMyPosts.v1"];
    } else {
        [defaults removeObjectForKey:@"czzMyPosts.v1"];
    }
    [defaults synchronize];
    [[czzMyPostsManager sharedManager] load];
    settingCentre.activeHost = self.savedActiveHost;
    [CZLastPostMockURLProtocol reset];
    [super tearDown];
}

- (void)testLastPostValidationFixturesAndShapes {
    NSData *nullData = [NSData dataWithContentsOfFile:[[NSBundle bundleForClass:self.class] pathForResource:@"nmbxd1-getLastPost-anonymous"
                                                                                                    ofType:@"json"
                                                                                               inDirectory:@"api-fixtures/responses"]];
    XCTAssertNotNil(nullData);
    BOOL isNull = NO;
    NSError *error = nil;
    id json = [czzAPIClient JSONObjectFromData:nullData HTTPStatus:200 isNull:&isNull error:&error];
    XCTAssertNil(error);
    XCTAssertTrue(isNull);
    XCTAssertNil(json);
    BOOL hasPost = YES;
    XCTAssertFalse([czzMyPostsManager isValidLastPostResponse:json isNull:isNull hasPost:&hasPost]);
    XCTAssertFalse(hasPost);

    XCTAssertTrue([czzMyPostsManager isValidLastPostResponse:@[] isNull:NO hasPost:&hasPost]);
    XCTAssertFalse(hasPost, @"an empty array means valid cookie with no posts");
    XCTAssertTrue([czzMyPostsManager isValidLastPostResponse:@{@"id": @123} isNull:NO hasPost:&hasPost]);
    XCTAssertTrue(hasPost);
    XCTAssertFalse([czzMyPostsManager isValidLastPostResponse:@"error" isNull:NO hasPost:&hasPost]);
}

- (void)testPostFromJSONAndSummary {
    NSDictionary *dict = @{
        @"id": @69990001,
        @"parent": @52752005,
        @"user_hash": @"abc1234",
        @"title": @"无标题",
        @"now": @"2026-12-25(五)10:00:00",
        @"content": @"<font color=\"#789922\">&gt;&gt;No.52752005</font><br />测试 <b>内容</b>"
    };
    czzMyPost *post = [czzMyPostsManager postFromJSONDictionary:dict parentThreadID:52752005];
    XCTAssertNotNil(post);
    XCTAssertEqual(post.postID, 69990001);
    XCTAssertEqual(post.threadID, 52752005);
    XCTAssertTrue(post.isReply);
    XCTAssertEqualObjects(post.authorUID, @"abc1234");
    XCTAssertEqualObjects(post.dateString, @"2026-12-25(五)10:00:00");
    XCTAssertTrue([post.contentSummary containsString:@"测试 内容"]);
    XCTAssertFalse([post.contentSummary containsString:@"<b>"]);

    czzMyPost *newThread = [czzMyPostsManager postFromJSONDictionary:@{@"id": @777, @"title": @"t", @"content": @"c"} parentThreadID:0];
    XCTAssertEqual(newThread.threadID, 777);
    XCTAssertFalse(newThread.isReply);
}

- (void)testLastPostMatching {
    czzPostSender *sender = [czzPostSender new];
    sender.content = @"hello world";
    sender.title = @"title";
    NSDictionary *match = @{@"content": @"<b>hello</b> world", @"title": @"无标题"};
    XCTAssertTrue([czzMyPostsManager lastPostJSON:match matchesPostSender:sender]);
    NSDictionary *quoted = @{@"content": @">>No.123<br>hello world"};
    XCTAssertTrue([czzMyPostsManager lastPostJSON:quoted matchesPostSender:sender]);
    NSDictionary *other = @{@"content": @"something else", @"title": @"other"};
    XCTAssertFalse([czzMyPostsManager lastPostJSON:other matchesPostSender:sender]);
    [sender setImgData:[NSData dataWithBytes:"x" length:1] format:@"png"];
    XCTAssertTrue([czzMyPostsManager lastPostJSON:other matchesPostSender:sender]);
}

- (void)testAddPostsDeduplicatesAndPersists {
    czzMyPostsManager *manager = [czzMyPostsManager sharedManager];
    [manager clearPosts];
    czzMyPost *post = [czzMyPost new];
    post.postID = 111;
    post.threadID = 111;
    post.title = @"first";
    post.recordedAt = [NSDate date];
    [manager addPost:post];
    czzMyPost *duplicate = [czzMyPost new];
    duplicate.postID = 111;
    duplicate.title = @"updated";
    [manager addPost:duplicate];
    XCTAssertEqual(manager.posts.count, 1u);
    XCTAssertEqualObjects(manager.posts.firstObject.title, @"updated");

    [manager load];
    XCTAssertEqual(manager.posts.count, 1u);
    XCTAssertEqual(manager.posts.firstObject.postID, 111);
    [manager clearPosts];
    XCTAssertEqual(manager.posts.count, 0u);
}

- (void)testFetchLastPostResumesTaskAndFiresCompletion {
    settingCentre.activeHost = @"https://fixture.invalid";
    [CZLastPostMockURLProtocol reset];
    [CZLastPostMockURLProtocol setHandler:^NSData *(NSURLRequest *request) {
        XCTAssertEqualObjects(request.URL.path, @"/Api/getLastPost");
        return [@"{\"id\":69990001,\"content\":\"hello\"}" dataUsingEncoding:NSUTF8StringEncoding];
    }];
    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    configuration.protocolClasses = @[[CZLastPostMockURLProtocol class]];
    NSURLSession *session = [NSURLSession sessionWithConfiguration:configuration];

    XCTestExpectation *expectation = [self expectationWithDescription:@"getLastPost completion"];
    [czzMyPostsManager fetchLastPostWithCompletion:^(id jsonObject, BOOL isNull, BOOL validCookie, NSError *error) {
        XCTAssertNil(error);
        XCTAssertFalse(isNull);
        XCTAssertTrue(validCookie);
        XCTAssertTrue([jsonObject isKindOfClass:[NSDictionary class]]);
        XCTAssertEqual([jsonObject[@"id"] integerValue], 69990001);
        [expectation fulfill];
    } session:session];

    [self waitForExpectations:@[expectation] timeout:3.0];
    XCTAssertEqual([CZLastPostMockURLProtocol requestCount], 1,
                   @"the data task must be resumed so the mock protocol sees it");
    [session invalidateAndCancel];
}

@end
