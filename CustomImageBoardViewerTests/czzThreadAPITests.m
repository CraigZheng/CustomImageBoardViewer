//
//  czzThreadAPITests.m
//  CustomImageBoardViewerTests
//

#import <XCTest/XCTest.h>
#import "czzThread.h"
#import "czzJSONProcessor.h"
#import "czzThreadDownloader.h"
#import "czzThreadViewManager.h"
#import "czzAPIClient.h"
#import "czzThreadViewCellFooterView.h"
#import "czzThreadViewCellHeaderView.h"
#import "czzForum.h"
#import "czzMoreInfoViewController.h"
#import "czzMiniThreadViewController.h"
#import "czzSettingsCentre.h"

@interface CZThreadAPIURLProtocol : NSURLProtocol
+ (void)setHandler:(NSData *(^)(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay))handler;
+ (NSArray<NSURLRequest *> *)recordedRequests;
+ (void)reset;
@end

static NSData *(^sThreadAPIHandler)(NSURLRequest *, NSInteger *, NSError **, NSTimeInterval *);
static NSMutableArray<NSURLRequest *> *sThreadAPIRequests;

@interface CZThreadAPIURLProtocol ()
@property (atomic, assign) BOOL stopped;
@end

@implementation CZThreadAPIURLProtocol

+ (void)initialize {
    if (self == [CZThreadAPIURLProtocol class]) {
        sThreadAPIRequests = [NSMutableArray new];
    }
}

+ (BOOL)canInitWithRequest:(NSURLRequest *)request {
    return request.URL.scheme.length > 0;
}

+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request {
    return request;
}

+ (void)setHandler:(NSData *(^)(NSURLRequest *, NSInteger *, NSError **, NSTimeInterval *))handler {
    @synchronized(self) {
        sThreadAPIHandler = [handler copy];
    }
}

+ (NSArray<NSURLRequest *> *)recordedRequests {
    @synchronized(self) {
        return [sThreadAPIRequests copy];
    }
}

+ (void)reset {
    @synchronized(self) {
        sThreadAPIHandler = nil;
        [sThreadAPIRequests removeAllObjects];
    }
}

- (void)startLoading {
    NSURLRequest *request = self.request;
    NSData *(^handler)(NSURLRequest *, NSInteger *, NSError **, NSTimeInterval *) = nil;
    @synchronized([CZThreadAPIURLProtocol class]) {
        [sThreadAPIRequests addObject:request];
        handler = sThreadAPIHandler;
    }
    NSInteger status = 200;
    NSError *error = nil;
    NSTimeInterval delay = 0;
    NSData *data = handler ? handler(request, &status, &error, &delay) : [NSData data];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MAX(0, delay) * NSEC_PER_SEC)),
                   dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        if (self.stopped) {
            return;
        }
        if (error) {
            [self.client URLProtocol:self didFailWithError:error];
            return;
        }
        NSHTTPURLResponse *response = [[NSHTTPURLResponse alloc] initWithURL:request.URL
                                                                  statusCode:status
                                                                 HTTPVersion:@"HTTP/1.1"
                                                                headerFields:nil];
        [self.client URLProtocol:self didReceiveResponse:response cacheStoragePolicy:NSURLCacheStorageNotAllowed];
        [self.client URLProtocol:self didLoadData:data ?: [NSData data]];
        [self.client URLProtocolDidFinishLoading:self];
    });
}

- (void)stopLoading {
    self.stopped = YES;
}

@end

@interface CZJSONProcessorRecorder : NSObject <czzJSONProcessorDelegate>
@property (nonatomic, assign) BOOL called;
@property (nonatomic, assign) BOOL success;
@property (nonatomic, strong) NSArray *threads;
@property (nonatomic, strong) czzThread *parentThread;
@end

@implementation CZJSONProcessorRecorder
- (void)subThreadProcessedForThread:(czzJSONProcessor *)processor :(czzThread *)parentThread :(NSArray *)newThread :(BOOL)success {
    self.called = YES;
    self.success = success;
    self.parentThread = parentThread;
    self.threads = newThread;
}
- (void)threadListProcessed:(czzJSONProcessor *)processor :(NSArray *)newThread :(BOOL)success {
    self.called = YES;
    self.success = success;
    self.threads = newThread;
}
@end

@interface czzMiniThreadViewController (CZTesting)
- (void)renderThread;
@end

@interface czzThreadAPITests : XCTestCase
@property (nonatomic, copy) NSString *savedQuoteThreadHost;
@property (nonatomic, copy) NSString *savedThreadContentHost;
@end

@implementation czzThreadAPITests

- (void)setUp {
    [super setUp];
    self.savedQuoteThreadHost = settingCentre.quote_thread_host;
    self.savedThreadContentHost = settingCentre.thread_content_host;
    settingCentre.thread_content_host = @"https://www.nmbxd1.com/Api/thread/id/<kParentID>/page/<kPageNumber>";
    [CZThreadAPIURLProtocol reset];
}

- (void)tearDown {
    settingCentre.quote_thread_host = self.savedQuoteThreadHost;
    settingCentre.thread_content_host = self.savedThreadContentHost;
    [CZThreadAPIURLProtocol reset];
    [super tearDown];
}

- (NSData *)fixtureNamed:(NSString *)name {
    NSString *path = [[NSBundle bundleForClass:self.class] pathForResource:name
                                                                    ofType:@"json"
                                                               inDirectory:@"api-fixtures/responses"];
    XCTAssertNotNil(path, @"missing fixture %@", name);
    return [NSData dataWithContentsOfFile:path];
}

- (void)testShowfParsesHiddenAndReplyCount {
    NSData *data = [self fixtureNamed:@"nmbxd1-showf-4-page1"];
    NSArray *array = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    XCTAssertGreaterThan(array.count, 1);
    czzThread *first = [[czzThread alloc] initWithJSONDictionary:array[0]];
    czzThread *second = [[czzThread alloc] initWithJSONDictionary:array[1]];
    XCTAssertFalse(first.hidden);
    XCTAssertFalse(second.hidden);
    XCTAssertFalse(first.isTips);
    XCTAssertEqual(first.responseCount, 7);
}

- (void)testRefParsesStatusAndSageAdmin {
    NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:[self fixtureNamed:@"nmbxd1-ref-52752005"]
                                                         options:0
                                                           error:nil];
    czzThread *thread = [[czzThread alloc] initWithJSONDictionary:dict];
    XCTAssertEqualObjects(thread.status, @"n");
    XCTAssertTrue(thread.sage);
    XCTAssertTrue(thread.admin);
    XCTAssertFalse(thread.isTips);
}

- (void)testTipsPseudoReplyIsIdentifiedAndExcluded {
    NSData *threadData = [self fixtureNamed:@"nmbxd1-thread-52752005-page1"];
    NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:threadData options:0 error:nil];
    XCTAssertEqual([dict[@"Replies"] count], 8);
    czzThread *tips = [[czzThread alloc] initWithJSONDictionary:dict[@"Replies"][0]];
    XCTAssertTrue(tips.isTips);
    XCTAssertEqual(tips.ID, 9999999);
    czzThread *real = [[czzThread alloc] initWithJSONDictionary:dict[@"Replies"][1]];
    XCTAssertFalse(real.isTips);

    CZJSONProcessorRecorder *recorder = [CZJSONProcessorRecorder new];
    czzJSONProcessor *processor = [czzJSONProcessor new];
    processor.delegate = recorder;
    [processor processSubThreadFromData:threadData forForum:nil];
    XCTAssertTrue(recorder.called);
    XCTAssertTrue(recorder.success);
    XCTAssertEqualObjects(recorder.parentThread.status, nil);
    XCTAssertEqual(recorder.parentThread.responseCount, 7);
    XCTAssertEqual(recorder.threads.count, 7, @"Tips pseudo-reply must not be counted");
    for (czzThread *thread in recorder.threads) {
        XCTAssertFalse(thread.isTips);
    }
}

- (void)testPOTipsExcludedAsWell {
    NSData *poData = [self fixtureNamed:@"nmbxd1-po-52752005-page1"];
    CZJSONProcessorRecorder *recorder = [CZJSONProcessorRecorder new];
    czzJSONProcessor *processor = [czzJSONProcessor new];
    processor.delegate = recorder;
    [processor processSubThreadFromData:poData forForum:nil];
    XCTAssertTrue(recorder.success);
    XCTAssertEqual(recorder.threads.count, 7);
    XCTAssertEqual(recorder.parentThread.responseCount, 7);
}

- (void)testErrorEnvelopeFailsThreadProcessor {
    NSData *gate = [self fixtureNamed:@"nmbxd1-timeline-line7-login-gate"];
    CZJSONProcessorRecorder *recorder = [CZJSONProcessorRecorder new];
    czzJSONProcessor *processor = [czzJSONProcessor new];
    processor.delegate = recorder;
    [processor processThreadListFromData:gate forForum:nil];
    XCTAssertTrue(recorder.called);
    XCTAssertFalse(recorder.success);

    CZJSONProcessorRecorder *subRecorder = [CZJSONProcessorRecorder new];
    processor.delegate = subRecorder;
    [processor processSubThreadFromData:gate forForum:nil];
    XCTAssertTrue(subRecorder.called);
    XCTAssertFalse(subRecorder.success);
}

- (void)testPOEndpointURL {
    czzThread *thread = [czzThread new];
    thread.ID = 52752005;
    czzThreadDownloader *downloader = [[czzThreadDownloader alloc] initWithForum:nil andThread:thread];
    downloader.pageNumber = 2;
    downloader.usePOEndpoint = YES;
    NSURLComponents *components = [NSURLComponents componentsWithString:downloader.targetURLString];
    XCTAssertEqualObjects(components.path, @"/Api/po");
    NSDictionary *items = [NSDictionary dictionaryWithObjects:[components.queryItems valueForKey:@"value"]
                                                     forKeys:[components.queryItems valueForKey:@"name"]];
    XCTAssertEqualObjects(items[@"id"], @"52752005");
    XCTAssertEqualObjects(items[@"page"], @"2");

    NSURL *backup = [czzAPIClient backupURLForPrimaryURL:components.URL];
    XCTAssertEqualObjects(backup.host, @"api.nmb.best");
    XCTAssertEqualObjects(backup.path, @"/api/po");
    XCTAssertTrue([backup.query containsString:@"id=52752005"]);
}

- (void)testViewManagerForwardsServerPOFlag {
    czzThread *thread = [czzThread new];
    thread.ID = 52752005;
    NSInteger pageSize = MAX(1, settingCentre.response_per_page);
    thread.responseCount = pageSize * 3;
    czzThreadViewManager *manager = [[czzThreadViewManager alloc] initWithParentThread:thread andForum:nil];
    manager.shouldUseServerSidePOFilter = YES;
    manager.downloader.pageNumber = 3;
    XCTAssertTrue(manager.downloader.usePOEndpoint);
    XCTAssertEqual(manager.maximumPageNumberForLoading, 3,
                   @"/Api/po ReplyCount is the PO reply count, so the normal page math applies");
    XCTAssertTrue([manager.downloader.targetURLString containsString:@"/Api/po"]);
    XCTAssertTrue([manager.downloader.targetURLString containsString:@"page=3"]);
    manager.shouldUseServerSidePOFilter = NO;
    XCTAssertFalse(manager.downloader.usePOEndpoint);
    XCTAssertTrue([manager.downloader.targetURLString containsString:@"/Api/thread"]);
}

- (NSArray<czzThread *> *)generatedRepliesWithCount:(NSInteger)count startingID:(NSInteger)startingID {
    NSMutableArray<czzThread *> *replies = [NSMutableArray new];
    for (NSInteger index = 0; index < count; index++) {
        czzThread *thread = [czzThread new];
        thread.ID = startingID + index;
        thread.content = [[NSAttributedString alloc] initWithString:@"reply"];
        [replies addObject:thread];
    }
    return replies;
}

- (void)testBareStringServerErrorsAreSurfaced {
    NSData *listData = [@"\"该板块不存在\"" dataUsingEncoding:NSUTF8StringEncoding];
    CZJSONProcessorRecorder *listRecorder = [CZJSONProcessorRecorder new];
    czzJSONProcessor *processor = [czzJSONProcessor new];
    processor.delegate = listRecorder;
    [processor processThreadListFromData:listData forForum:nil];
    XCTAssertTrue(listRecorder.called);
    XCTAssertFalse(listRecorder.success);
    XCTAssertEqualObjects(processor.lastErrorMessage, @"该板块不存在");

    NSData *threadData = [@"\"该串不存在\"" dataUsingEncoding:NSUTF8StringEncoding];
    CZJSONProcessorRecorder *threadRecorder = [CZJSONProcessorRecorder new];
    processor.delegate = threadRecorder;
    [processor processSubThreadFromData:threadData forForum:nil];
    XCTAssertTrue(threadRecorder.called);
    XCTAssertFalse(threadRecorder.success);
    XCTAssertEqualObjects(processor.lastErrorMessage, @"该串不存在");

    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    configuration.protocolClasses = @[[CZThreadAPIURLProtocol class]];
    NSURLSession *session = [NSURLSession sessionWithConfiguration:configuration];
    [CZThreadAPIURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        return [@"\"该串不存在\"" dataUsingEncoding:NSUTF8StringEncoding];
    }];
    XCTestExpectation *expectation = [self expectationWithDescription:@"ref bare string error"];
    [czzThread fetchThreadWithID:12345 session:session completion:^(czzThread *thread, NSError *error) {
        XCTAssertNil(thread);
        XCTAssertEqualObjects(error.localizedDescription, @"该串不存在");
        [expectation fulfill];
    }];
    [self waitForExpectations:@[expectation] timeout:3.0];
    [session invalidateAndCancel];
}

- (void)testRepeatedServerPagesAreNotAppendedTwice {
    NSInteger pageSize = MAX(1, settingCentre.response_per_page);
    NSArray<czzThread *> *page = [self generatedRepliesWithCount:pageSize startingID:810000];

    czzThread *parent = [czzThread new];
    parent.ID = 810001;
    parent.responseCount = pageSize * 5;
    czzThreadViewManager *manager = [[czzThreadViewManager alloc] initWithParentThread:parent andForum:nil];
    czzThreadDownloader *downloader = [[czzThreadDownloader alloc] initWithForum:nil andThread:parent];
    downloader.pageNumber = 1;
    [(id<czzThreadDownloaderDelegate>)manager threadDownloaderCompleted:downloader
                                                                  success:YES
                                                        downloadedThreads:page
                                                                    error:nil];
    XCTAssertEqual(manager.threads.count, 2u);
    id lastPage = manager.threads.lastObject;
    XCTAssertEqual([[lastPage valueForKey:@"realThreadCount"] integerValue], pageSize);
    XCTAssertFalse(manager.hasReachedEndOfAvailablePages);

    // Anonymous page-100 clamp: page 101 repeats page 100's replies.
    downloader.pageNumber = 2;
    [(id<czzThreadDownloaderDelegate>)manager threadDownloaderCompleted:downloader
                                                                  success:YES
                                                        downloadedThreads:page
                                                                    error:nil];
    XCTAssertEqual(manager.threads.count, 2u, @"a repeated page must not be appended");
    XCTAssertTrue(manager.hasReachedEndOfAvailablePages);
    XCTAssertEqual(manager.pageNumber, 1);

    // Same guard for forum thread lists (showf repeats page 100 anonymously).
    NSArray<czzThread *> *forumPage = [self generatedRepliesWithCount:20 startingID:820000];
    czzForum *forum = [czzForum new];
    forum.forumID = 4;
    czzHomeViewManager *home = [czzHomeViewManager new];
    home.forum = forum;
    czzThreadDownloader *forumDownloader = [[czzThreadDownloader alloc] initWithForum:forum];
    forumDownloader.pageNumber = 1;
    [(id<czzThreadDownloaderDelegate>)home threadDownloaderCompleted:forumDownloader
                                                               success:YES
                                                     downloadedThreads:forumPage
                                                                 error:nil];
    XCTAssertEqual(home.threads.count, 1u);
    forumDownloader.pageNumber = 101;
    [(id<czzThreadDownloaderDelegate>)home threadDownloaderCompleted:forumDownloader
                                                               success:YES
                                                     downloadedThreads:forumPage
                                                                 error:nil];
    XCTAssertEqual(home.threads.count, 1u, @"repeated forum pages must not duplicate threads");
    XCTAssertTrue(home.hasReachedEndOfAvailablePages);
}

- (void)testSpoilerAndDiceMarkupStyling {
    czzThread *thread = [czzThread new];
    NSAttributedString *rendered = [thread renderHTMLToAttributedString:@"<b>4</b><small>[1,6]</small> [h]隐藏内容[/h]"];
    NSString *plain = rendered.string;
    XCTAssertTrue([plain containsString:@"隐藏内容"]);
    XCTAssertFalse([plain containsString:@"[h]"]);
    XCTAssertFalse([plain containsString:@"[/h]"]);
    XCTAssertTrue([plain containsString:@"[1,6]"]);
    NSRange spoilerRange = [plain rangeOfString:@"隐藏内容"];
    XCTAssertNotEqual(spoilerRange.location, NSNotFound);
    NSDictionary *spoilerAttributes = [rendered attributesAtIndex:spoilerRange.location effectiveRange:nil];
    XCTAssertNotNil(spoilerAttributes[NSBackgroundColorAttributeName]);
    NSRange diceRange = [plain rangeOfString:@"[1,6]"];
    XCTAssertNotEqual(diceRange.location, NSNotFound);
    NSDictionary *diceAttributes = [rendered attributesAtIndex:diceRange.location effectiveRange:nil];
    XCTAssertNotNil(diceAttributes[NSFontAttributeName]);
    XCTAssertNotNil(diceAttributes[NSForegroundColorAttributeName]);
}

- (void)collectVisibleLabelTexts:(UIView *)view into:(NSMutableArray<NSString *> *)texts {
    if (view.isHidden) {
        return;
    }
    if ([view isKindOfClass:[UILabel class]] && ((UILabel *)view).text.length) {
        [texts addObject:((UILabel *)view).text];
    }
    for (UIView *subview in view.subviews) {
        [self collectVisibleLabelTexts:subview into:texts];
    }
}

- (void)testSageAdminAndHiddenBadges {
    NSDictionary *dict = @{
        @"id": @123, @"fid": @4, @"ReplyCount": @3, @"sage": @1, @"admin": @1,
        @"Hide": @1, @"now": @"2026-12-25(五)10:00:00", @"user_hash": @"Admin",
        @"name": @"无名氏", @"title": @"无标题", @"content": @"body"
    };
    czzThread *thread = [[czzThread alloc] initWithJSONDictionary:dict];
    XCTAssertTrue(thread.sage);
    XCTAssertTrue(thread.admin);
    XCTAssertTrue(thread.hidden);

    czzThreadViewCellFooterView *footer = [[czzThreadViewCellFooterView alloc] initWithFrame:CGRectMake(0, 0, 320, 40)];
    footer.thread = thread;
    [footer layoutIfNeeded];
    NSMutableArray<NSString *> *footerTexts = [NSMutableArray new];
    [self collectVisibleLabelTexts:footer into:footerTexts];
    XCTAssertTrue([footerTexts containsObject:@"SAGE"]);
    XCTAssertTrue([footerTexts containsObject:@"隐藏"]);
    XCTAssertTrue([footerTexts containsObject:@"3"]);

    czzThreadViewCellHeaderView *header = [[czzThreadViewCellHeaderView alloc] initWithFrame:CGRectMake(0, 0, 320, 120)];
    header.thread = thread;
    header.parentUID = thread.UID;
    [header layoutIfNeeded];
    NSMutableArray<NSString *> *headerTexts = [NSMutableArray new];
    [self collectVisibleLabelTexts:header into:headerTexts];
    XCTAssertTrue([headerTexts containsObject:@"Admin"]);
    XCTAssertTrue([headerTexts containsObject:@"PO"]);
}

- (void)testAsyncThreadFetchUsesRefEndpointAndMainQueue {
    settingCentre.quote_thread_host = @"https://www.nmbxd1.com/Api/ref/id/<kThreadID>";
    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    configuration.protocolClasses = @[[CZThreadAPIURLProtocol class]];
    NSURLSession *session = [NSURLSession sessionWithConfiguration:configuration];
    [CZThreadAPIURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        return [@"{\"id\":12345,\"fid\":4,\"title\":\"ref\",\"content\":\"hello\",\"user_hash\":\"abc1234\"}"
            dataUsingEncoding:NSUTF8StringEncoding];
    }];
    XCTestExpectation *expectation = [self expectationWithDescription:@"async ref fetch"];
    __block BOOL onMain = NO;
    [czzThread fetchThreadWithID:12345 session:session completion:^(czzThread *thread, NSError *error) {
        onMain = [NSThread isMainThread];
        XCTAssertNil(error);
        XCTAssertEqual(thread.ID, 12345);
        XCTAssertEqualObjects(thread.title, @"ref");
        [expectation fulfill];
    }];
    [self waitForExpectations:@[expectation] timeout:3.0];
    XCTAssertTrue(onMain);
    NSURLRequest *request = [CZThreadAPIURLProtocol recordedRequests].firstObject;
    XCTAssertEqualObjects(request.URL.path, @"/Api/ref/id/12345");
    XCTAssertTrue([request.URL.query containsString:@"appID="]);
    [session invalidateAndCancel];
}

- (void)testThreadDownloaderStopDetachesQueuedCompletion {
    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    configuration.protocolClasses = @[[CZThreadAPIURLProtocol class]];
    NSURLSession *session = [NSURLSession sessionWithConfiguration:configuration];
    [CZThreadAPIURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        *delay = 0.3;
        return [@"{\"id\":1,\"Replies\":[]}" dataUsingEncoding:NSUTF8StringEncoding];
    }];
    czzThread *parent = [czzThread new];
    parent.ID = 1;
    czzThreadDownloader *downloader = [[czzThreadDownloader alloc] initWithForum:nil andThread:parent];
    [downloader setValue:session forKey:@"session"];
    __block BOOL called = NO;
    downloader.completionHandler = ^(BOOL success, NSArray *threads, NSError *error) {
        called = YES;
    };
    [downloader start];
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:1.0];
    while ([CZThreadAPIURLProtocol recordedRequests].count == 0 && [deadline timeIntervalSinceNow] > 0) {
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    }
    [downloader stop];
    XCTAssertNil(downloader.completionHandler, @"stop must detach the pending completion");
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.5]];
    XCTAssertFalse(called, @"a cancelled request must not deliver a stale completion");
    [session invalidateAndCancel];
}

- (void)testForumMetadataParsingAndMoreInfoSummary {
    NSData *data = [self fixtureNamed:@"nmbxd1-getForumList"];
    NSArray *groups = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    NSDictionary *forumJSON = nil;
    for (NSDictionary *group in groups) {
        for (NSDictionary *forum in group[@"forums"]) {
            if ([forum[@"id"] isEqual:@"121"]) {
                forumJSON = forum;
                break;
            }
        }
        if (forumJSON) break;
    }
    XCTAssertNotNil(forumJSON);
    czzForum *forum = [[czzForum alloc] initWithJSONDictionary:forumJSON];
    XCTAssertEqual(forum.threadCount, 41944);
    XCTAssertEqual(forum.cooldown, 120);
    XCTAssertEqual(forum.permissionLevel, 2);
    XCTAssertFalse(forum.safeMode);
    XCTAssertEqual(forum.autoDelete, 36);

    czzMoreInfoViewController *info = [czzMoreInfoViewController new];
    info.forum = forum;
    [info loadViewIfNeeded];
    [info viewWillAppear:NO];
    UILabel *stats = [info valueForKey:@"forumStatsLabel"];
    XCTAssertTrue([stats.text containsString:@"主题 41,944"]);
    XCTAssertTrue([stats.text containsString:@"发帖间隔 120 秒"]);
    XCTAssertTrue([stats.text containsString:@"权限等级 2"]);
    XCTAssertTrue([stats.text containsString:@"自动删除 36"]);
}

- (void)testMiniThreadShowsNonNormalReferenceStatus {
    czzThread *thread = [[czzThread alloc] initWithJSONDictionary:@{
        @"id": @69979737, @"fid": @4, @"status": @"d", @"now": @"2026-12-25(五)10:00:00",
        @"user_hash": @"abc1234", @"name": @"无名氏", @"title": @"引用", @"content": @"内容"
    }];
    czzMiniThreadViewController *mini = [czzMiniThreadViewController new];
    mini.myThread = thread;
    [mini loadViewIfNeeded];
    UILabel *badge = [mini valueForKey:@"statusBadge"];
    XCTAssertFalse(badge.hidden);
    XCTAssertEqualObjects(badge.text, @"状态：d");

    thread.status = @"n";
    [mini renderThread];
    XCTAssertTrue(badge.hidden);
}

@end
