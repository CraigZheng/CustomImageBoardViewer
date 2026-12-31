//
//  czzMassiveThreadDownloaderTest.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 25/03/2016.
//  Copyright © 2016 Craig. All rights reserved.
//

#import <XCTest/XCTest.h>

#import "czzMassiveThreadDownloader.h"
#import "czzThread.h"
#import "czzThreadViewManager.h"
#import "czzForum.h"
#import "czzAPIClient.h"
#import "czzSettingsCentre.h"

@interface CZMassiveURLProtocol : NSURLProtocol
+ (void)setDelay:(NSTimeInterval)delay;
+ (void)setResponseBuilder:(NSData *(^)(NSURLRequest *request))builder;
+ (void)reset;
@end

@interface CZMassiveURLProtocol ()
@property (atomic, assign) BOOL stopped;
@end

static NSTimeInterval sMassiveDelay = 0;
static NSData *(^sMassiveResponseBuilder)(NSURLRequest *request) = nil;

@implementation CZMassiveURLProtocol
+ (BOOL)canInitWithRequest:(NSURLRequest *)request { return request.URL.scheme.length > 0; }
+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request { return request; }
+ (void)setDelay:(NSTimeInterval)delay { sMassiveDelay = delay; }
+ (void)setResponseBuilder:(NSData *(^)(NSURLRequest *))builder {
    sMassiveResponseBuilder = [builder copy];
}
+ (void)reset {
    sMassiveDelay = 0;
    sMassiveResponseBuilder = nil;
}
- (void)startLoading {
    NSURLRequest *request = self.request;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(sMassiveDelay * NSEC_PER_SEC)),
                   dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        if (self.stopped) {
            return;
        }
        NSData *data = sMassiveResponseBuilder
            ? sMassiveResponseBuilder(request)
            : [@"{\"id\":52752005,\"ReplyCount\":100,\"Replies\":[]}" dataUsingEncoding:NSUTF8StringEncoding];
        NSHTTPURLResponse *response = [[NSHTTPURLResponse alloc] initWithURL:request.URL
                                                                  statusCode:200
                                                                 HTTPVersion:@"HTTP/1.1"
                                                                headerFields:nil];
        [self.client URLProtocol:self didReceiveResponse:response cacheStoragePolicy:NSURLCacheStorageNotAllowed];
        [self.client URLProtocol:self didLoadData:data];
        [self.client URLProtocolDidFinishLoading:self];
    });
}
- (void)stopLoading {
    self.stopped = YES;
}
@end

@interface czzMassiveThreadDownloader (CZTesting)
- (void)subThreadProcessedForThread:(czzJSONProcessor *)processor :(czzThread *)parentThread :(NSArray *)newThread :(BOOL)success;
@end

@interface czzThreadViewManager (CZTesting)
- (czzMassiveThreadDownloader *)massiveDownloaderForForum:(czzForum *)forum thread:(czzThread *)thread;
@end

@interface CZTestMassiveThreadDownloader : czzMassiveThreadDownloader
@property (nonatomic, assign) NSInteger startCount;
@end

@implementation CZTestMassiveThreadDownloader
- (void)start {
    self.startCount += 1;
}
@end

@interface CZMassiveTestDelegate : NSObject <czzMassiveThreadDownloaderDelegate>
@property (nonatomic, assign) BOOL completed;
@property (nonatomic, assign) BOOL success;
@property (nonatomic, strong) NSArray *threads;
@end

@implementation CZMassiveTestDelegate
- (void)threadDownloaderStateChanged:(czzThreadDownloader *)downloader {
}
- (void)threadDownloaderCompleted:(czzThreadDownloader *)downloader success:(BOOL)success downloadedThreads:(NSArray *)threads error:(NSError *)error {
}
- (void)massiveDownloader:(czzMassiveThreadDownloader *)downloader success:(BOOL)success downloadedThreads:(NSArray *)threads errors:(NSArray *)errors {
    self.completed = YES;
    self.success = success;
    self.threads = threads;
}
@end

@interface CZTestingThreadViewManager : czzThreadViewManager
@property (nonatomic, strong) CZTestMassiveThreadDownloader *createdDownloader;
@end

@implementation CZTestingThreadViewManager
- (czzMassiveThreadDownloader *)massiveDownloaderForForum:(czzForum *)forum thread:(czzThread *)thread {
    self.createdDownloader = [[CZTestMassiveThreadDownloader alloc] initWithForum:forum andThread:thread];
    return self.createdDownloader;
}
@end

@interface czzMassiveThreadDownloaderTest : XCTestCase <czzMassiveThreadDownloaderDelegate>
@property (nonatomic, strong) czzMassiveThreadDownloader *massiveDownloader;
@property (nonatomic, strong) XCTestExpectation *expectation;
@property (nonatomic, assign) NSInteger expectedReplyCount;
@property (nonatomic, assign) NSInteger expectedPageCount;
@end

@implementation czzMassiveThreadDownloaderTest

- (void)setUp {
    [super setUp];
    // Put setup code here. This method is called before the invocation of each test method in the class.
}

- (void)tearDown {
    // Put teardown code here. This method is called after the invocation of each test method in the class.
    [super tearDown];
}

- (void)testMassiveDownloader {
    [CZMassiveURLProtocol reset];
    NSInteger pageSize = MAX(1, settingCentre.response_per_page);
    self.expectedReplyCount = pageSize * 3 + 9;
    self.expectedPageCount = 4;
    NSInteger totalReplies = self.expectedReplyCount;
    [CZMassiveURLProtocol setResponseBuilder:^NSData *(NSURLRequest *request) {
        NSInteger page = 1;
        NSString *path = request.URL.path;
        NSRange pageRange = [path rangeOfString:@"/page/"];
        if (pageRange.location != NSNotFound) {
            page = MAX(1, [[path substringFromIndex:NSMaxRange(pageRange)] integerValue]);
        } else {
            NSURLComponents *components = [NSURLComponents componentsWithURL:request.URL resolvingAgainstBaseURL:NO];
            for (NSURLQueryItem *item in components.queryItems) {
                if ([item.name isEqualToString:@"page"]) {
                    page = MAX(1, item.value.integerValue);
                    break;
                }
            }
        }
        NSInteger start = (page - 1) * pageSize;
        NSInteger count = MIN(pageSize, MAX(0, totalReplies - start));
        NSMutableArray *replies = [NSMutableArray new];
        for (NSInteger index = 0; index < count; index++) {
            NSInteger replyID = 700000 + start + index;
            [replies addObject:@{
                @"id": @(replyID),
                @"fid": @4,
                @"ReplyCount": @0,
                @"content": [NSString stringWithFormat:@"reply-%ld", (long)replyID],
                @"user_hash": @"abc1234",
                @"name": @"无名氏",
                @"title": @"无标题"
            }];
        }
        NSDictionary *parent = @{
            @"id": @4214593,
            @"fid": @4,
            @"ReplyCount": @(totalReplies),
            @"content": @"parent",
            @"user_hash": @"abc1234",
            @"name": @"无名氏",
            @"title": @"无标题",
            @"Replies": replies
        };
        return [NSJSONSerialization dataWithJSONObject:parent options:0 error:nil];
    }];

    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    configuration.protocolClasses = @[[CZMassiveURLProtocol class]];
    NSURLSession *session = [NSURLSession sessionWithConfiguration:configuration];

    czzThread *parent = [czzThread new];
    parent.ID = 4214593;
    parent.responseCount = totalReplies;
    self.massiveDownloader = [[czzMassiveThreadDownloader alloc] initWithForum:nil andThread:parent];
    self.massiveDownloader.delegate = self;
    [self.massiveDownloader setValue:session forKey:@"session"];
    self.expectation = [self expectationWithDescription:@"massive downloader pages"];
    [self.massiveDownloader start];
    [self waitForExpectations:@[self.expectation] timeout:5.0];
    [session invalidateAndCancel];
    [CZMassiveURLProtocol reset];
}

#pragma mark - czzMassiveThreadDownloaderDelegate
- (void)threadDownloaderDownloadUpdated:(czzThreadDownloader *)downloader progress:(CGFloat)progress {
    XCTAssertEqual(downloader.parentThread.responseCount, self.expectedReplyCount);
}

- (void)pageNumberUpdated:(NSInteger)currentPage allPage:(NSInteger)allPage {
    DLog(@"%ld - %ld - %ld", (long)currentPage, (long)allPage, (long)self.massiveDownloader.pageNumber);
    XCTAssert(currentPage == self.massiveDownloader.pageNumber);
    XCTAssertEqual(allPage, self.expectedPageCount);
}

- (void)massiveDownloader:(czzMassiveThreadDownloader *)downloader success:(BOOL)success downloadedThreads:(NSArray *)threads errors:(NSArray *)errors {
    XCTAssert(success);
    XCTAssertEqual(threads.count, (NSUInteger)self.expectedReplyCount);
    XCTAssertEqual(errors.count, 0u);
    [self.expectation fulfill];
}

- (void)massiveDownloaderUpdated:(czzMassiveThreadDownloader *)downloader {
    XCTAssert(downloader == self.massiveDownloader);
}

- (NSArray<czzThread *> *)repliesWithCount:(NSInteger)count {
    NSMutableArray<czzThread *> *replies = [NSMutableArray new];
    for (NSInteger index = 0; index < count; index++) {
        czzThread *thread = [czzThread new];
        thread.ID = 700000 + index;
        thread.content = [[NSAttributedString alloc] initWithString:@"reply"];
        [replies addObject:thread];
    }
    return replies;
}

- (void)testPOPaginationStopsOnShortOrEmptyPage {
    czzThread *parent = [czzThread new];
    parent.ID = 52752005;
    parent.responseCount = 10000;
    for (NSNumber *replyCount in @[@18, @0]) {
        CZTestMassiveThreadDownloader *downloader = [[CZTestMassiveThreadDownloader alloc] initWithForum:nil andThread:parent];
        downloader.usePOEndpoint = YES;
        downloader.pageNumber = 1;
        CZMassiveTestDelegate *delegate = [CZMassiveTestDelegate new];
        downloader.delegate = delegate;
        [downloader subThreadProcessedForThread:nil
                                                :parent
                                                :[self repliesWithCount:replyCount.integerValue]
                                                :YES];
        XCTAssertEqual(downloader.startCount, 0, @"a short/empty PO page is the last page");
        XCTAssertTrue(delegate.completed);
        XCTAssertTrue(delegate.success);
        XCTAssertFalse(downloader.isDownloading);
    }
}

- (void)testPOPaginationContinuesOnFullPage {
    czzThread *parent = [czzThread new];
    parent.ID = 52752005;
    parent.responseCount = 10000;
    CZTestMassiveThreadDownloader *downloader = [[CZTestMassiveThreadDownloader alloc] initWithForum:nil andThread:parent];
    downloader.usePOEndpoint = YES;
    downloader.pageNumber = 1;
    CZMassiveTestDelegate *delegate = [CZMassiveTestDelegate new];
    downloader.delegate = delegate;
    [downloader subThreadProcessedForThread:nil
                                            :parent
                                            :[self repliesWithCount:19]
                                            :YES];
    XCTAssertEqual(downloader.startCount, 1);
    XCTAssertEqual(downloader.pageNumber, 2);
    XCTAssertFalse(delegate.completed);
}

- (void)testMassiveDownloaderDeduplicatesRepeatedPages {
    NSInteger pageSize = MAX(1, settingCentre.response_per_page);
    czzThread *parent = [czzThread new];
    parent.ID = 900001;
    parent.responseCount = pageSize * 50;
    CZTestMassiveThreadDownloader *downloader = [[CZTestMassiveThreadDownloader alloc] initWithForum:nil andThread:parent];
    downloader.pageNumber = 1;
    CZMassiveTestDelegate *delegate = [CZMassiveTestDelegate new];
    downloader.delegate = delegate;
    NSArray<czzThread *> *page = [self repliesWithCount:pageSize];

    [downloader subThreadProcessedForThread:nil :parent :page :YES];
    XCTAssertEqual(downloader.startCount, 1);
    XCTAssertFalse(delegate.completed);

    // Anonymous 100-page clamp repeats the same replies on the next page.
    [downloader subThreadProcessedForThread:nil :parent :page :YES];
    XCTAssertTrue(delegate.completed);
    XCTAssertTrue(delegate.success);
    XCTAssertEqual(delegate.threads.count, (NSUInteger)pageSize,
                   @"repeated replies must be included only once");
    XCTAssertEqual(downloader.startCount, 1, @"must stop instead of requesting another duplicate page");
}

- (void)testMassiveDownloaderStopsWhenSeededRepliesRepeat {
    NSInteger pageSize = MAX(1, settingCentre.response_per_page);
    czzThread *parent = [czzThread new];
    parent.ID = 900002;
    parent.responseCount = pageSize * 50;
    CZTestMassiveThreadDownloader *downloader = [[CZTestMassiveThreadDownloader alloc] initWithForum:nil andThread:parent];
    downloader.pageNumber = 2;
    CZMassiveTestDelegate *delegate = [CZMassiveTestDelegate new];
    downloader.delegate = delegate;
    NSArray<czzThread *> *page = [self repliesWithCount:pageSize];
    NSMutableSet<NSNumber *> *loadedIDs = [NSMutableSet new];
    for (czzThread *thread in page) {
        [loadedIDs addObject:@(thread.ID)];
    }
    [downloader setPreviouslyLoadedReplyIDs:loadedIDs];

    [downloader subThreadProcessedForThread:nil :parent :page :YES];
    XCTAssertEqual(downloader.startCount, 0);
    XCTAssertTrue(delegate.completed);
    XCTAssertTrue(delegate.success);
    XCTAssertEqual(delegate.threads.count, 0u);
}

- (void)testThreadViewManagerLoadAllCopiesPOEndpointFlag {
    czzThread *thread = [czzThread new];
    thread.ID = 52752005;
    thread.responseCount = 100;
    CZTestingThreadViewManager *manager = [[CZTestingThreadViewManager alloc] initWithParentThread:thread andForum:nil];
    manager.shouldUseServerSidePOFilter = YES;
    [manager loadAll];
    XCTAssertNotNil(manager.createdDownloader);
    XCTAssertTrue(manager.createdDownloader.usePOEndpoint);
    XCTAssertEqual(manager.createdDownloader.pageNumber, 1);
}

- (void)testBackupFailoverDoesNotEmitPrematureTerminalFailure {
    [CZMassiveURLProtocol reset];
    [CZMassiveURLProtocol setDelay:0.5];
    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    configuration.protocolClasses = @[[CZMassiveURLProtocol class]];
    NSURLSession *session = [NSURLSession sessionWithConfiguration:configuration];
    [[czzAPIClient sharedClient] setCachedBackupHosts:@[@"https://api.nmb.best"]];

    czzThread *parent = [czzThread new];
    parent.ID = 52752005;
    parent.responseCount = 100;
    czzMassiveThreadDownloader *downloader = [[czzMassiveThreadDownloader alloc] initWithForum:nil andThread:parent];
    downloader.usePOEndpoint = YES;
    downloader.pageNumber = 1;
    [downloader setValue:session forKey:@"session"];
    CZMassiveTestDelegate *delegate = [CZMassiveTestDelegate new];
    downloader.delegate = delegate;

    NSURL *primaryURL = [NSURL URLWithString:@"https://www.nmbxd1.com/Api/po?id=52752005&page=1"];
    [downloader downloadOf:primaryURL successed:NO result:nil];
    XCTAssertTrue(downloader.isBackupRetryInProgress,
                  @"failure must start the backup retry instead of terminating");
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
    XCTAssertFalse(delegate.completed,
                   @"terminal failure must not be emitted while the backup retry is in flight");
    XCTAssertTrue(downloader.isDownloading,
                  @"progress should remain active during backup retry");
    [downloader stop];
    [session invalidateAndCancel];
    [CZMassiveURLProtocol reset];
}

@end
