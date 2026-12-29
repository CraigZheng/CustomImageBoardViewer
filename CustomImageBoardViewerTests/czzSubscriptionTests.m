//
//  czzSubscriptionTests.m
//  CustomImageBoardViewerTests
//

#import <XCTest/XCTest.h>
#import "czzSubscriptionManager.h"
#import "czzSubscriptionViewController.h"
#import "czzThread.h"
#import "czzAPIClient.h"
#import "czzSettingsCentre.h"
#import "czzLocalDataBackup.h"
#import "czzThreadViewController.h"
#import "czzThreadViewManager.h"
#import "czzHomeViewManager.h"

@interface czzSubscriptionManager (TestingReload)
- (void)loadState;
- (NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *)activeRecords;
- (void)saveState;
@end

@interface czzSubscriptionViewController (CZTesting)
- (void)cancelActiveRefresh;
- (void)reloadFromCache;
- (void)applyFilterAndSort;
- (IBAction)profilesAction:(id)sender;
- (IBAction)importAction:(id)sender;
- (IBAction)closeAction:(id)sender;
@end

@interface czzThreadViewController (CZProgressTesting)
- (void)homeViewManager:(czzHomeViewManager *)threadViewManager
  threadContentProcessed:(BOOL)wasSuccessul
             newThreads:(NSArray *)newThreads
             allThreads:(NSArray *)allThreads;
@end

@interface CZSubscriptionMockURLProtocol : NSURLProtocol
+ (void)setHandler:(NSData *(^)(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay))handler;
+ (NSArray<NSURLRequest *> *)recordedRequests;
+ (NSInteger)maxConcurrentProbes;
+ (void)resetRecordedRequests;
+ (void)reset;
@end

@interface CZSubscriptionMemorySecretStore : NSObject <czzSubscriptionSecretStoring>
@property (nonatomic, copy) NSDictionary<NSString *, NSString *> *secrets;
@property (nonatomic, assign) BOOL failWrites;
@property (nonatomic, assign) BOOL failReads;
@end

@implementation CZSubscriptionMemorySecretStore
- (NSDictionary<NSString *, NSString *> *)loadSecretsWithError:(NSError **)error {
    if (self.failReads) {
        if (error) {
            *error = [NSError errorWithDomain:@"CZTestSecretStore" code:1 userInfo:@{NSLocalizedDescriptionKey: @"read failed"}];
        }
        return nil;
    }
    return self.secrets ?: @{};
}
- (BOOL)saveSecrets:(NSDictionary<NSString *, NSString *> *)secrets error:(NSError **)error {
    if (self.failWrites) {
        if (error) {
            *error = [NSError errorWithDomain:@"CZTestSecretStore" code:2 userInfo:@{NSLocalizedDescriptionKey: @"write failed"}];
        }
        return NO;
    }
    self.secrets = [secrets copy] ?: @{};
    return YES;
}
@end

static NSData *(^sSubscriptionHandler)(NSURLRequest *, NSInteger *, NSError **, NSTimeInterval *);
static NSMutableArray<NSURLRequest *> *sSubscriptionRequests;
static NSInteger sSubscriptionActiveProbes = 0;
static NSInteger sSubscriptionMaxConcurrentProbes = 0;

@interface CZSubscriptionMockURLProtocol ()
@property (atomic, assign) BOOL stopped;
@end

@implementation CZSubscriptionMockURLProtocol

+ (void)initialize {
    if (self == [CZSubscriptionMockURLProtocol class]) {
        sSubscriptionRequests = [NSMutableArray new];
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
        sSubscriptionHandler = [handler copy];
    }
}

+ (NSArray<NSURLRequest *> *)recordedRequests {
    @synchronized(self) {
        return [sSubscriptionRequests copy];
    }
}

+ (NSInteger)maxConcurrentProbes {
    @synchronized(self) {
        return sSubscriptionMaxConcurrentProbes;
    }
}

+ (void)reset {
    @synchronized(self) {
        sSubscriptionHandler = nil;
        [sSubscriptionRequests removeAllObjects];
        sSubscriptionActiveProbes = 0;
        sSubscriptionMaxConcurrentProbes = 0;
    }
}

+ (void)resetRecordedRequests {
    @synchronized(self) {
        [sSubscriptionRequests removeAllObjects];
        sSubscriptionMaxConcurrentProbes = 0;
    }
}

- (BOOL)isProbeRequest:(NSURLRequest *)request {
    return [request.URL.path.lowercaseString hasSuffix:@"/api/thread"];
}

- (void)startLoading {
    NSURLRequest *request = self.request;
    BOOL isProbe = [self isProbeRequest:request];
    NSData *(^handler)(NSURLRequest *, NSInteger *, NSError **, NSTimeInterval *) = nil;
    @synchronized([CZSubscriptionMockURLProtocol class]) {
        [sSubscriptionRequests addObject:request];
        if (isProbe) {
            sSubscriptionActiveProbes += 1;
            if (sSubscriptionActiveProbes > sSubscriptionMaxConcurrentProbes) {
                sSubscriptionMaxConcurrentProbes = sSubscriptionActiveProbes;
            }
        }
        handler = sSubscriptionHandler;
    }
    NSInteger status = 200;
    NSError *error = nil;
    NSTimeInterval delay = 0;
    NSData *data = handler ? handler(request, &status, &error, &delay) : [NSData data];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MAX(0, delay) * NSEC_PER_SEC)),
                   dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        if (self.stopped) {
            if (isProbe) {
                @synchronized([CZSubscriptionMockURLProtocol class]) {
                    sSubscriptionActiveProbes = MAX(0, sSubscriptionActiveProbes - 1);
                }
            }
            return;
        }
        if (error) {
            [self.client URLProtocol:self didFailWithError:error];
        } else {
            NSHTTPURLResponse *response = [[NSHTTPURLResponse alloc] initWithURL:request.URL
                                                                      statusCode:status
                                                                     HTTPVersion:@"HTTP/1.1"
                                                                    headerFields:nil];
            [self.client URLProtocol:self didReceiveResponse:response cacheStoragePolicy:NSURLCacheStorageNotAllowed];
            [self.client URLProtocol:self didLoadData:data ?: [NSData data]];
            [self.client URLProtocolDidFinishLoading:self];
        }
        if (isProbe) {
            @synchronized([CZSubscriptionMockURLProtocol class]) {
                sSubscriptionActiveProbes = MAX(0, sSubscriptionActiveProbes - 1);
            }
        }
    });
}

- (void)stopLoading {
    self.stopped = YES;
}

@end

static NSDictionary<NSString *, NSString *> *CZSubscriptionQueryItems(NSURL *URL) {
    NSMutableDictionary<NSString *, NSString *> *items = [NSMutableDictionary new];
    NSURLComponents *components = [NSURLComponents componentsWithURL:URL resolvingAgainstBaseURL:NO];
    for (NSURLQueryItem *item in components.queryItems) {
        if (item.name.length) {
            items[item.name] = item.value ?: @"";
        }
    }
    return items;
}

static NSDictionary *CZSubscriptionFeedEntry(NSInteger threadID) {
    return @{
        @"id": @(threadID),
        @"fid": @4,
        @"now": @"2026-12-25(五)10:00:00",
        @"user_hash": @"abc1234",
        @"name": @"无名氏",
        @"title": [NSString stringWithFormat:@"串 %ld", (long)threadID],
        @"content": @"订阅测试内容"
    };
}

static NSData *CZSubscriptionJSON(id object) {
    return [NSJSONSerialization dataWithJSONObject:object options:0 error:nil];
}

@interface czzSubscriptionTests : XCTestCase
@property (nonatomic, strong) CZSubscriptionMemorySecretStore *secretStore;
@property (nonatomic, strong) NSURLSession *mockSession;
@end

@implementation czzSubscriptionTests

- (void)setUp {
    [super setUp];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults removeObjectForKey:@"czzSubscriptionState.v1"];
    [defaults removeObjectForKey:@"czzSubscriptionState.v2"];
    [defaults synchronize];
    self.secretStore = [CZSubscriptionMemorySecretStore new];
    [czzSubscriptionManager sharedManager].secretStore = self.secretStore;
    [[czzSubscriptionManager sharedManager] reload];
    [CZSubscriptionMockURLProtocol reset];
    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    configuration.protocolClasses = @[[CZSubscriptionMockURLProtocol class]];
    self.mockSession = [NSURLSession sessionWithConfiguration:configuration];
    [[czzAPIClient sharedClient] setValue:self.mockSession forKey:@"session"];
}

- (void)tearDown {
    [[czzSubscriptionManager sharedManager] cancelSubscriptionRefresh];
    [[czzAPIClient sharedClient] setValue:nil forKey:@"session"];
    [self.mockSession invalidateAndCancel];
    self.mockSession = nil;
    [CZSubscriptionMockURLProtocol reset];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults removeObjectForKey:@"czzSubscriptionState.v1"];
    [defaults removeObjectForKey:@"czzSubscriptionState.v2"];
    [defaults synchronize];
    [czzSubscriptionManager sharedManager].secretStore = [CZSubscriptionMemorySecretStore new];
    [[czzSubscriptionManager sharedManager] reload];
    [super tearDown];
}

- (czzSubscriptionManager *)managerWithFreshUUID:(NSString *)uuid {
    czzSubscriptionManager *manager = [czzSubscriptionManager sharedManager];
    [[czzSubscriptionManager sharedManager] cancelSubscriptionRefresh];
    XCTAssertTrue([manager importUUIDString:uuid]);
    [[manager activeRecords] removeAllObjects];
    [manager saveState];
    [CZSubscriptionMockURLProtocol reset];
    return manager;
}

- (NSArray<NSURLRequest *> *)recordedRequestsForPath:(NSString *)path {
    NSMutableArray<NSURLRequest *> *matching = [NSMutableArray new];
    for (NSURLRequest *request in [CZSubscriptionMockURLProtocol recordedRequests]) {
        if ([request.URL.path.lowercaseString isEqualToString:path.lowercaseString]) {
            [matching addObject:request];
        }
    }
    return matching;
}

- (void)waitUntilProbeRequestContainsThreadID:(NSInteger)threadID timeout:(NSTimeInterval)timeout {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:timeout];
    while ([deadline timeIntervalSinceNow] > 0) {
        for (NSURLRequest *request in [self recordedRequestsForPath:@"/api/thread"]) {
            if ([CZSubscriptionQueryItems(request.URL)[@"id"] integerValue] == threadID) {
                return;
            }
        }
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
    }
    XCTFail(@"Timed out waiting for probe for thread %ld", (long)threadID);
}

- (void)stubEmptySubscriptionFeed {
    [CZSubscriptionMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        return CZSubscriptionJSON(@[]);
    }];
}

- (UIBarButtonItem *)barItemInItems:(NSArray<UIBarButtonItem *> *)items action:(SEL)action {
    for (UIBarButtonItem *item in items) {
        if (item.action == action) {
            return item;
        }
    }
    return nil;
}

- (void)testUnreadCount {
    XCTAssertEqual([czzSubscriptionManager unreadCountForReplyCount:45 lastSeen:42], 3);
    XCTAssertEqual([czzSubscriptionManager unreadCountForReplyCount:10 lastSeen:12], 0);
    XCTAssertEqual([czzSubscriptionManager unreadCountForReplyCount:12 lastSeen:0], 12);
}

- (void)testFeedSampleParsesAndMergesUnread {
    NSString *path = [[NSBundle bundleForClass:self.class] pathForResource:@"nmbxd1-feed-sample"
                                                                    ofType:@"json"
                                                               inDirectory:@"api-fixtures/samples"];
    XCTAssertNotNil(path);
    NSData *data = [NSData dataWithContentsOfFile:path];
    NSError *error = nil;
    NSArray<czzThread *> *feed = [czzSubscriptionManager threadsFromFeedData:data error:&error];
    XCTAssertNil(error);
    XCTAssertEqual(feed.count, 3u);
    XCTAssertEqual(feed.firstObject.ID, 69979737);
    XCTAssertEqual(feed.firstObject.fid, 4);
    XCTAssertTrue(feed.firstObject.content.string.length > 0);

    czzSubscriptionRecord *existing = [czzSubscriptionRecord new];
    existing.threadID = 69979737;
    existing.lastSeenReplyCount = 42;
    existing.knownReplyCount = 42;
    czzSubscriptionRecord *offline = [czzSubscriptionRecord new];
    offline.threadID = 123456;
    offline.title = @"离线保留";
    offline.lastSeenReplyCount = 5;
    offline.knownReplyCount = 5;

    NSDictionary<NSNumber *, czzSubscriptionRecord *> *updated = nil;
    NSArray<czzThread *> *threads = [czzSubscriptionManager mergeFeedThreads:feed
                                                                  replyCounts:@{@69979737: @45, @69566029: @2}
                                                                      records:@{@69979737: existing, @123456: offline}
                                                               updatedRecords:&updated];
    XCTAssertEqual(threads.count, 3u);
    XCTAssertEqual(threads.firstObject.unreadCount, 3);
    XCTAssertEqual(threads.firstObject.responseCount, 45);
    XCTAssertEqual([updated[@69979737] unreadCount], 3);
    XCTAssertEqual([updated[@69979737] lastSeenReplyCount], 42);
    XCTAssertEqual([updated[@69566029] unreadCount], 0,
                   @"a newly imported thread seeds its read baseline from the first probe");
    XCTAssertEqual([updated[@69566029] lastSeenReplyCount], 2);
    XCTAssertFalse([updated[@69566029] baselinePending]);
    XCTAssertEqualObjects([updated[@123456] title], @"离线保留");
    XCTAssertNotNil(updated[@123456], @"offline records must survive a feed merge");
}

- (void)testImportedFeedPendingBaselinePersistsUntilProbe {
    NSString *uuid = [czzSubscriptionManager generatedUUIDString];
    czzSubscriptionManager *manager = [self managerWithFreshUUID:uuid];
    czzThread *feedThread = [[czzThread alloc] initWithJSONDictionary:CZSubscriptionFeedEntry(9901)];
    feedThread.fid = 4;
    NSDictionary<NSNumber *, czzSubscriptionRecord *> *updated = nil;
    NSArray *threads = [czzSubscriptionManager mergeFeedThreads:@[feedThread]
                                                   replyCounts:@{}
                                                       records:@{}
                                                updatedRecords:&updated];
    XCTAssertEqual(threads.count, 1u);
    XCTAssertTrue(updated[@9901].baselinePending);
    [manager activeRecords][@9901] = updated[@9901];
    [manager saveState];
    [manager reload];
    XCTAssertTrue([manager recordForThreadID:9901].baselinePending,
                  @"pending baseline must survive a restart before the first probe");

    NSDictionary<NSNumber *, czzSubscriptionRecord *> *afterProbe = nil;
    [czzSubscriptionManager mergeFeedThreads:@[feedThread]
                                  replyCounts:@{@9901: @50}
                                      records:manager.records
                               updatedRecords:&afterProbe];
    XCTAssertFalse(afterProbe[@9901].baselinePending);
    XCTAssertEqual(afterProbe[@9901].lastSeenReplyCount, 50);
    XCTAssertEqual(afterProbe[@9901].unreadCount, 0);
}

- (void)testIncrementalReadProgressAdvancesByPageAndOnlyMarksAllOnLatest {
    czzSubscriptionManager *manager = [self managerWithFreshUUID:[czzSubscriptionManager generatedUUIDString]];
    czzSubscriptionRecord *record = [czzSubscriptionRecord new];
    record.threadID = 778900;
    record.fid = 4;
    record.title = @"progress";
    record.knownReplyCount = 45;
    record.lastSeenReplyCount = 0;
    record.unreadCount = 45;
    [manager activeRecords][@778900] = record;
    [manager saveState];

    czzThread *thread = [czzThread new];
    thread.ID = 778900;
    [manager recordReadProgressForThread:thread replyCount:45 seenThrough:19 markAllRead:NO];
    XCTAssertEqual([manager recordForThreadID:778900].lastSeenReplyCount, 19);
    XCTAssertEqual([manager recordForThreadID:778900].unreadCount, 26);

    [manager recordReadProgressForThread:thread replyCount:45 seenThrough:38 markAllRead:NO];
    XCTAssertEqual([manager recordForThreadID:778900].lastSeenReplyCount, 38);
    XCTAssertEqual([manager recordForThreadID:778900].unreadCount, 7);

    [manager recordReadProgressForThread:thread replyCount:45 seenThrough:10 markAllRead:NO];
    XCTAssertEqual([manager recordForThreadID:778900].lastSeenReplyCount, 38,
                   @"an earlier page must not move the read position backwards");

    [manager recordReadProgressForThread:thread replyCount:45 seenThrough:45 markAllRead:YES];
    XCTAssertEqual([manager recordForThreadID:778900].lastSeenReplyCount, 45);
    XCTAssertEqual([manager recordForThreadID:778900].unreadCount, 0);
}

- (void)testSubscriptionSecretsMigrateToKeychainAndFallbackOnFailure {
    NSString *suiteName = [NSString stringWithFormat:@"czz.subscription.migration.%@", NSUUID.UUID.UUIDString];
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suiteName];
    [defaults removePersistentDomainForName:suiteName];
    NSDictionary *legacy = @{
        @"activeUUID": @"migrateuuid123",
        @"profiles": @[@{@"uuid": @"migrateuuid123", @"name": @"Legacy", @"createdAt": @1700000000.0}],
        @"recordsByUUID": @{
            @"migrateuuid123": @{
                @"444555": @{
                    @"threadID": @444555, @"fid": @4, @"title": @"kept",
                    @"knownReplyCount": @9, @"lastSeenReplyCount": @3, @"unreadCount": @6
                }
            }
        }
    };
    [defaults setObject:legacy forKey:@"czzSubscriptionState.v1"];
    [defaults synchronize];

    CZSubscriptionMemorySecretStore *failing = [CZSubscriptionMemorySecretStore new];
    failing.failWrites = YES;
    czzSubscriptionManager *blocked = [[czzSubscriptionManager alloc] initWithSecretStore:failing userDefaults:defaults];
    XCTAssertEqualObjects(blocked.activeUUID, @"migrateuuid123");
    XCTAssertEqual([blocked recordForThreadID:444555].knownReplyCount, 9);
    XCTAssertNotNil([defaults dictionaryForKey:@"czzSubscriptionState.v1"],
                    @"plaintext state must stay until the Keychain write is verified");
    XCTAssertNil([defaults dictionaryForKey:@"czzSubscriptionState.v2"]);

    CZSubscriptionMemorySecretStore *working = [CZSubscriptionMemorySecretStore new];
    czzSubscriptionManager *migrated = [[czzSubscriptionManager alloc] initWithSecretStore:working userDefaults:defaults];
    XCTAssertEqualObjects(migrated.activeUUID, @"migrateuuid123");
    XCTAssertEqual(working.secrets.allValues.firstObject, @"migrateuuid123");
    XCTAssertNil([defaults dictionaryForKey:@"czzSubscriptionState.v1"],
                 @"plaintext UUID state is removed only after Keychain verification");
    NSDictionary *v2 = [defaults dictionaryForKey:@"czzSubscriptionState.v2"];
    XCTAssertNotNil(v2);
    XCTAssertFalse([[v2 description] containsString:@"migrateuuid123"],
                   @"v2 defaults must not contain subscription UUIDs");
    XCTAssertEqual([migrated recordForThreadID:444555].knownReplyCount, 9);

    // Simulate a later Keychain failure during save: data falls back to v1.
    working.failWrites = YES;
    [migrated recordReadProgressForThread:[czzThread new] replyCount:10 seenThrough:4 markAllRead:NO];
    czzSubscriptionRecord *updatedRecord = [migrated activeRecords][@444555];
    updatedRecord.knownReplyCount = 10;
    [migrated saveState];
    XCTAssertNotNil([defaults dictionaryForKey:@"czzSubscriptionState.v1"],
                    @"failed Keychain writes preserve a complete plaintext fallback");
    XCTAssertNil([defaults dictionaryForKey:@"czzSubscriptionState.v2"]);

    working.failWrites = NO;
    [migrated saveState];
    XCTAssertNil([defaults dictionaryForKey:@"czzSubscriptionState.v1"]);
    XCTAssertNotNil([defaults dictionaryForKey:@"czzSubscriptionState.v2"]);
    XCTAssertEqualObjects(working.secrets.allValues.firstObject, @"migrateuuid123");
    [defaults removePersistentDomainForName:suiteName];
}

- (void)testSubscriptionFilterSortAndFirstUnreadPage {
    XCTAssertEqual([czzSubscriptionViewController firstUnreadPageForLastSeenReplyCount:0], 1);
    XCTAssertEqual([czzSubscriptionViewController firstUnreadPageForLastSeenReplyCount:18], 1);
    XCTAssertEqual([czzSubscriptionViewController firstUnreadPageForLastSeenReplyCount:19], 2);
    XCTAssertEqual([czzSubscriptionViewController firstUnreadPageForLastSeenReplyCount:42], 3);

    czzThread *a = [czzThread new];
    a.ID = 101;
    a.unreadCount = 5;
    a.updateDateTime = [NSDate dateWithTimeIntervalSince1970:100];
    czzThread *b = [czzThread new];
    b.ID = 102;
    b.unreadCount = 1;
    b.updateDateTime = [NSDate dateWithTimeIntervalSince1970:200];
    czzThread *c = [czzThread new];
    c.ID = 103;
    c.unreadCount = 0;
    c.updateDateTime = [NSDate dateWithTimeIntervalSince1970:300];

    [CZSubscriptionMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        return CZSubscriptionJSON(@[]);
    }];
    czzSubscriptionViewController *controller = [czzSubscriptionViewController new];
    [controller loadViewIfNeeded];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    [controller cancelActiveRefresh];
    [controller setValue:@[a, b, c] forKey:@"threads"];
    [controller applyFilterAndSort];
    NSArray<czzThread *> *displayed = [controller valueForKey:@"displayedThreads"];
    XCTAssertEqualObjects([displayed valueForKey:@"ID"], (@[@101, @102, @103]),
                          @"unread sort orders by unread count first");

    UISegmentedControl *filter = [controller valueForKey:@"filterControl"];
    filter.selectedSegmentIndex = 1;
    [controller performSelector:@selector(filterChanged:) withObject:filter];
    displayed = [controller valueForKey:@"displayedThreads"];
    XCTAssertEqual(displayed.count, 2u);
    XCTAssertFalse([[displayed valueForKey:@"ID"] containsObject:@103]);

    [controller performSelector:@selector(sortChanged:) withObject:nil];
    displayed = [controller valueForKey:@"displayedThreads"];
    XCTAssertEqualObjects([displayed valueForKey:@"ID"], (@[@102, @101]),
                          @"recent sort orders by update time");
}

- (void)testThreadViewControllerUpdatesProgressOnlyForNormalPages {
    czzSubscriptionManager *manager = [self managerWithFreshUUID:[czzSubscriptionManager generatedUUIDString]];
    for (NSNumber *threadIDNumber in @[@888, @889]) {
        NSInteger threadID = threadIDNumber.integerValue;
        czzSubscriptionRecord *record = [czzSubscriptionRecord new];
        record.threadID = threadID;
        record.fid = 4;
        record.knownReplyCount = 45;
        record.lastSeenReplyCount = 0;
        record.unreadCount = 45;
        [manager activeRecords][@(threadID)] = record;
    }
    [manager saveState];

    czzThread *normalThread = [czzThread new];
    normalThread.ID = 888;
    normalThread.responseCount = 45;
    czzThreadViewManager *normalManager = [[czzThreadViewManager alloc] initWithParentThread:normalThread andForum:nil];
    normalManager.pageNumber = 1;
    czzThreadViewController *controller = [czzThreadViewController new];
    [controller setValue:normalManager forKey:@"threadViewManager"];
    [controller homeViewManager:normalManager threadContentProcessed:YES newThreads:@[] allThreads:@[]];
    XCTAssertEqual([manager recordForThreadID:888].lastSeenReplyCount, 19);
    XCTAssertEqual([manager recordForThreadID:888].unreadCount, 26);

    normalManager.pageNumber = 3;
    [controller homeViewManager:normalManager threadContentProcessed:YES newThreads:@[] allThreads:@[]];
    XCTAssertEqual([manager recordForThreadID:888].lastSeenReplyCount, 45);
    XCTAssertEqual([manager recordForThreadID:888].unreadCount, 0);

    czzThread *poThread = [czzThread new];
    poThread.ID = 889;
    poThread.responseCount = 45;
    czzThreadViewManager *poManager = [[czzThreadViewManager alloc] initWithParentThread:poThread andForum:nil];
    poManager.pageNumber = 1;
    poManager.shouldUseServerSidePOFilter = YES;
    [controller setValue:poManager forKey:@"threadViewManager"];
    [controller homeViewManager:poManager threadContentProcessed:YES newThreads:@[] allThreads:@[]];
    XCTAssertEqual([manager recordForThreadID:889].lastSeenReplyCount, 0,
                   @"PO-only pages must not mark the thread read");
    XCTAssertEqual([manager recordForThreadID:889].unreadCount, 45);
}

- (void)testFeedErrorEnvelopeFails {
    NSData *gate = [@"{\"success\":false,\"error\":\"必须登入领取饼干后才可以访问\"}" dataUsingEncoding:NSUTF8StringEncoding];
    NSError *error = nil;
    NSArray *threads = [czzSubscriptionManager threadsFromFeedData:gate error:&error];
    XCTAssertNil(threads);
    XCTAssertNotNil(error);
    XCTAssertEqualObjects(error.localizedDescription, @"必须登入领取饼干后才可以访问");
}

- (void)testUUIDImportExportProfilesAndQR {
    XCTAssertEqualObjects([czzSubscriptionManager normalizedUUIDString:@"  abcdef123456  "], @"abcdef123456");
    XCTAssertNil([czzSubscriptionManager normalizedUUIDString:@"bad value!"]);
    XCTAssertNil([czzSubscriptionManager normalizedUUIDString:@"short"]);
    NSString *generated = [czzSubscriptionManager generatedUUIDString];
    XCTAssertNotNil([czzSubscriptionManager normalizedUUIDString:generated]);

    czzSubscriptionManager *manager = [czzSubscriptionManager sharedManager];
    NSString *original = [manager exportUUIDString];
    XCTAssertTrue([manager importUUIDString:@"testuuid123456"]);
    XCTAssertEqualObjects([manager exportUUIDString], @"testuuid123456");
    XCTAssertNotEqual([manager.profiles indexOfObjectPassingTest:^BOOL(czzSubscriptionProfile *profile, NSUInteger idx, BOOL *stop) {
        return [profile.uuid isEqualToString:@"testuuid123456"];
    }], NSNotFound);

    czzSubscriptionProfile *second = [manager addProfileWithUUIDString:@"seconduuid654321" name:@"小号"];
    XCTAssertNotNil(second);
    XCTAssertEqualObjects(manager.activeUUID, @"seconduuid654321");
    XCTAssertTrue([manager selectProfileWithUUID:@"testuuid123456"]);
    XCTAssertEqualObjects(manager.activeUUID, @"testuuid123456");
    [manager removeProfileWithUUID:@"testuuid123456"];
    XCTAssertNotEqualObjects(manager.activeUUID, @"testuuid123456");

    XCTAssertFalse([manager importUUIDString:@"invalid value"]);
    XCTAssertNotNil([czzSubscriptionViewController QRCodeImageForString:manager.activeUUID]);
    XCTAssertNil([czzSubscriptionViewController QRCodeImageForString:@""]);

    [manager importUUIDString:original];
}

- (void)testSubscribeStateLocalMutations {
    czzSubscriptionManager *manager = [czzSubscriptionManager sharedManager];
    NSString *original = [manager exportUUIDString];
    XCTAssertTrue([manager importUUIDString:@"subtest123456"]);
    czzSubscriptionRecord *record = [czzSubscriptionRecord new];
    record.threadID = 778899;
    record.fid = 4;
    record.title = @"测试串";
    record.lastSeenReplyCount = 1;
    record.knownReplyCount = 3;
    record.unreadCount = 2;
    [manager activeRecords][@778899] = record;
    [manager saveState];
    XCTAssertTrue([manager isSubscribedToThreadID:778899]);
    XCTAssertEqual([manager cachedSubscribedThreads].firstObject.ID, 778899);
    XCTAssertEqual([manager cachedSubscribedThreads].firstObject.unreadCount, 2);
    czzThread *readThread = [czzThread new];
    readThread.ID = 778899;
    [manager markThreadSeen:readThread replyCount:3];
    XCTAssertEqual([manager recordForThreadID:778899].unreadCount, 0);

    NSURL *url = [czzSubscriptionManager feedURLForUUID:@"abc12345678" page:2 backup:YES];
    XCTAssertEqualObjects(url.host, @"api.nmb.best");
    XCTAssertEqualObjects(url.path, @"/api/feed");
    XCTAssertTrue([url.query containsString:@"uuid=abc12345678"]);
    XCTAssertTrue([url.query containsString:@"page=2"]);
    [manager importUUIDString:original];
}

- (void)testRefreshPaginatesThrottlesProbesAndUsesTTLCache {
    NSString *uuid = [czzSubscriptionManager generatedUUIDString];
    czzSubscriptionManager *manager = [self managerWithFreshUUID:uuid];
    [CZSubscriptionMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        NSString *path = request.URL.path.lowercaseString;
        NSDictionary<NSString *, NSString *> *query = CZSubscriptionQueryItems(request.URL);
        if ([path isEqualToString:@"/api/feed"]) {
            NSInteger page = [query[@"page"] integerValue];
            if (page == 1) {
                return CZSubscriptionJSON(@[CZSubscriptionFeedEntry(101), CZSubscriptionFeedEntry(102),
                                            CZSubscriptionFeedEntry(103), CZSubscriptionFeedEntry(104),
                                            CZSubscriptionFeedEntry(105)]);
            }
            if (page == 2) {
                return CZSubscriptionJSON(@[CZSubscriptionFeedEntry(106), CZSubscriptionFeedEntry(107)]);
            }
            return CZSubscriptionJSON(@[]);
        }
        if ([path isEqualToString:@"/api/thread"]) {
            *delay = 0.05;
            NSInteger threadID = [query[@"id"] integerValue];
            return CZSubscriptionJSON(@{@"id": @(threadID), @"ReplyCount": @(threadID + 100)});
        }
        return [NSData data];
    }];

    XCTestExpectation *first = [self expectationWithDescription:@"first refresh"];
    __block NSArray<czzThread *> *firstThreads = nil;
    __block NSError *firstError = nil;
    [manager refreshSubscriptionsWithCompletion:^(NSArray<czzThread *> *threads, NSError *error) {
        firstThreads = threads;
        firstError = error;
        [first fulfill];
    }];
    [self waitForExpectations:@[first] timeout:5.0];
    XCTAssertNil(firstError);
    XCTAssertEqual(firstThreads.count, 7u);

    NSArray<NSURLRequest *> *feedRequests = [self recordedRequestsForPath:@"/api/feed"];
    XCTAssertEqual(feedRequests.count, 3u, @"feed must paginate until an empty page");
    NSMutableArray<NSNumber *> *pages = [NSMutableArray new];
    for (NSURLRequest *request in feedRequests) {
        [pages addObject:@([CZSubscriptionQueryItems(request.URL)[@"page"] integerValue])];
    }
    XCTAssertEqualObjects(pages, (@[@1, @2, @3]));
    NSArray<NSURLRequest *> *probeRequests = [self recordedRequestsForPath:@"/api/thread"];
    XCTAssertEqual(probeRequests.count, 7u);
    NSInteger maxProbes = [CZSubscriptionMockURLProtocol maxConcurrentProbes];
    XCTAssertLessThanOrEqual(maxProbes, 3, @"probes must be concurrency limited");
    XCTAssertGreaterThanOrEqual(maxProbes, 2, @"probes should still run concurrently");
    XCTAssertEqual([manager recordForThreadID:101].knownReplyCount, 201);

    // A second non-forced refresh inside the TTL must be served from cache.
    XCTestExpectation *cached = [self expectationWithDescription:@"cached refresh"];
    __block NSArray<czzThread *> *cachedThreads = nil;
    [manager refreshSubscriptionsWithCompletion:^(NSArray<czzThread *> *threads, NSError *error) {
        cachedThreads = threads;
        XCTAssertNil(error);
        [cached fulfill];
    }];
    [self waitForExpectations:@[cached] timeout:2.0];
    XCTAssertEqual(cachedThreads.count, 7u);
    XCTAssertEqual([self recordedRequestsForPath:@"/api/feed"].count, feedRequests.count,
                   @"TTL cache should avoid another feed request");
    XCTAssertEqual([self recordedRequestsForPath:@"/api/thread"].count, probeRequests.count,
                   @"TTL cache should avoid another round of probes");

    // A forced refresh bypasses the TTL cache.
    XCTestExpectation *forced = [self expectationWithDescription:@"forced refresh"];
    [manager refreshSubscriptionsWithCompletion:^(NSArray<czzThread *> *threads, NSError *error) {
        XCTAssertNil(error);
        [forced fulfill];
    } forceRefresh:YES];
    [self waitForExpectations:@[forced] timeout:5.0];
    XCTAssertGreaterThan([self recordedRequestsForPath:@"/api/feed"].count, feedRequests.count);
}

- (void)testFeedPaginationStopsOnRepeatedPages {
    NSString *uuid = [czzSubscriptionManager generatedUUIDString];
    czzSubscriptionManager *manager = [self managerWithFreshUUID:uuid];
    [CZSubscriptionMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        NSString *path = request.URL.path.lowercaseString;
        if ([path isEqualToString:@"/api/feed"]) {
            return CZSubscriptionJSON(@[CZSubscriptionFeedEntry(222)]);
        }
        if ([path isEqualToString:@"/api/thread"]) {
            return CZSubscriptionJSON(@{@"id": @222, @"ReplyCount": @1});
        }
        return [NSData data];
    }];
    XCTestExpectation *expectation = [self expectationWithDescription:@"repeated feed page"];
    __block NSArray<czzThread *> *threads = nil;
    [manager refreshSubscriptionsWithCompletion:^(NSArray<czzThread *> *result, NSError *error) {
        threads = result;
        XCTAssertNil(error);
        [expectation fulfill];
    }];
    [self waitForExpectations:@[expectation] timeout:3.0];
    XCTAssertEqual(threads.count, 1u);
    XCTAssertEqual([self recordedRequestsForPath:@"/api/feed"].count, 2u,
                   @"an identical second page must stop pagination before the cap");
    XCTAssertEqual([self recordedRequestsForPath:@"/api/thread"].count, 1u);
}

- (void)testFeedPaginationStopsAtPageCap {
    NSString *uuid = [czzSubscriptionManager generatedUUIDString];
    czzSubscriptionManager *manager = [self managerWithFreshUUID:uuid];
    [CZSubscriptionMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        NSString *path = request.URL.path.lowercaseString;
        NSDictionary<NSString *, NSString *> *query = CZSubscriptionQueryItems(request.URL);
        if ([path isEqualToString:@"/api/feed"]) {
            NSInteger page = [query[@"page"] integerValue];
            return CZSubscriptionJSON(@[CZSubscriptionFeedEntry(1000 + page)]);
        }
        if ([path isEqualToString:@"/api/thread"]) {
            NSInteger threadID = [query[@"id"] integerValue];
            return CZSubscriptionJSON(@{@"id": @(threadID), @"ReplyCount": @(threadID)});
        }
        return [NSData data];
    }];
    XCTestExpectation *expectation = [self expectationWithDescription:@"capped feed pagination"];
    __block NSArray<czzThread *> *threads = nil;
    [manager refreshSubscriptionsWithCompletion:^(NSArray<czzThread *> *result, NSError *error) {
        threads = result;
        XCTAssertNil(error);
        [expectation fulfill];
    }];
    [self waitForExpectations:@[expectation] timeout:10.0];
    XCTAssertEqual([self recordedRequestsForPath:@"/api/feed"].count, 20u,
                   @"pagination must stop at the page cap");
    XCTAssertEqual(threads.count, 20u);
}

- (void)testUnsubscribeDuringRefreshIsNotResurrected {
    NSString *uuid = [czzSubscriptionManager generatedUUIDString];
    czzSubscriptionManager *manager = [self managerWithFreshUUID:uuid];
    for (NSNumber *threadID in @[@300, @301]) {
        czzSubscriptionRecord *record = [czzSubscriptionRecord new];
        record.threadID = threadID.integerValue;
        record.fid = 4;
        record.title = @"original";
        record.lastSeenReplyCount = 1;
        record.knownReplyCount = 1;
        [manager activeRecords][threadID] = record;
    }
    [manager saveState];
    [CZSubscriptionMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        NSString *path = request.URL.path.lowercaseString;
        NSDictionary<NSString *, NSString *> *query = CZSubscriptionQueryItems(request.URL);
        if ([path isEqualToString:@"/api/feed"]) {
            if ([query[@"page"] integerValue] == 1) {
                return CZSubscriptionJSON(@[CZSubscriptionFeedEntry(300), CZSubscriptionFeedEntry(301)]);
            }
            return CZSubscriptionJSON(@[]);
        }
        if ([path isEqualToString:@"/api/thread"]) {
            NSInteger threadID = [query[@"id"] integerValue];
            if (threadID == 301) {
                *delay = 0.25;
            }
            return CZSubscriptionJSON(@{@"id": @(threadID), @"ReplyCount": @5});
        }
        if ([path isEqualToString:@"/api/delfeed"]) {
            return [NSJSONSerialization dataWithJSONObject:@"取消订阅成功!" options:NSJSONWritingFragmentsAllowed error:nil];
        }
        return [NSData data];
    }];

    XCTestExpectation *refresh = [self expectationWithDescription:@"refresh with mid-flight unsubscribe"];
    __block NSArray<czzThread *> *threads = nil;
    [manager refreshSubscriptionsWithCompletion:^(NSArray<czzThread *> *result, NSError *error) {
        threads = result;
        [refresh fulfill];
    }];
    [self waitUntilProbeRequestContainsThreadID:301 timeout:2.0];

    XCTestExpectation *unsubscribe = [self expectationWithDescription:@"unsubscribe"];
    [manager unsubscribeThreadID:301 completion:^(BOOL success, NSString *message) {
        XCTAssertTrue(success);
        [unsubscribe fulfill];
    }];
    [self waitForExpectations:@[unsubscribe] timeout:2.0];
    [self waitForExpectations:@[refresh] timeout:3.0];

    XCTAssertEqual(threads.count, 1u);
    XCTAssertEqual(threads.firstObject.ID, 300);
    XCTAssertFalse([manager isSubscribedToThreadID:301]);
    XCTAssertNil([manager recordForThreadID:301], @"unsubscribed thread must not be re-added by merge");
    XCTAssertNotNil([manager recordForThreadID:300]);
}

- (void)testCancelRefreshCompletesAndIgnoresStaleCallbacks {
    NSString *uuid = [czzSubscriptionManager generatedUUIDString];
    czzSubscriptionManager *manager = [self managerWithFreshUUID:uuid];
    [CZSubscriptionMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        NSString *path = request.URL.path.lowercaseString;
        if ([path isEqualToString:@"/api/feed"]) {
            return CZSubscriptionJSON(@[CZSubscriptionFeedEntry(401), CZSubscriptionFeedEntry(402)]);
        }
        if ([path isEqualToString:@"/api/thread"]) {
            *delay = 0.3;
            NSInteger threadID = [CZSubscriptionQueryItems(request.URL)[@"id"] integerValue];
            return CZSubscriptionJSON(@{@"id": @(threadID), @"ReplyCount": @999});
        }
        return [NSData data];
    }];

    XCTestExpectation *cancelled = [self expectationWithDescription:@"cancelled refresh completes"];
    __block NSError *cancelError = nil;
    [manager refreshSubscriptionsWithCompletion:^(NSArray<czzThread *> *threads, NSError *error) {
        cancelError = error;
        [cancelled fulfill];
    }];
    [self waitUntilProbeRequestContainsThreadID:401 timeout:2.0];
    [manager cancelSubscriptionRefresh];
    [self waitForExpectations:@[cancelled] timeout:2.0];
    XCTAssertNotNil(cancelError);
    XCTAssertEqual(cancelError.code, czzAPIErrorCodeCancelled);
    XCTAssertNil([manager recordForThreadID:401]);

    [CZSubscriptionMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        NSString *path = request.URL.path.lowercaseString;
        if ([path isEqualToString:@"/api/feed"]) {
            return CZSubscriptionJSON(@[CZSubscriptionFeedEntry(501)]);
        }
        if ([path isEqualToString:@"/api/thread"]) {
            return CZSubscriptionJSON(@{@"id": @501, @"ReplyCount": @5});
        }
        return [NSData data];
    }];
    XCTestExpectation *fresh = [self expectationWithDescription:@"fresh refresh after cancel"];
    [manager refreshSubscriptionsWithCompletion:^(NSArray<czzThread *> *threads, NSError *error) {
        XCTAssertNil(error);
        XCTAssertEqual(threads.count, 1u);
        [fresh fulfill];
    }];
    [self waitForExpectations:@[fresh] timeout:3.0];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.4]];
    XCTAssertNil([manager recordForThreadID:401], @"stale cancelled probes must not mutate newer state");
    XCTAssertNotNil([manager recordForThreadID:501]);
}

- (void)testNewRefreshAndProfileSwitchCancelPreviousRefresh {
    NSString *uuidA = [czzSubscriptionManager generatedUUIDString];
    NSString *uuidB = [czzSubscriptionManager generatedUUIDString];
    czzSubscriptionManager *manager = [self managerWithFreshUUID:uuidA];
    [manager addProfileWithUUIDString:uuidB name:@"B"];
    XCTAssertTrue([manager selectProfileWithUUID:uuidA]);

    __block NSInteger phase = 1;
    [CZSubscriptionMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        NSString *path = request.URL.path.lowercaseString;
        if ([path isEqualToString:@"/api/feed"]) {
            return CZSubscriptionJSON(phase == 1 ? @[CZSubscriptionFeedEntry(601)] : @[CZSubscriptionFeedEntry(602)]);
        }
        if ([path isEqualToString:@"/api/thread"]) {
            if (phase == 1) {
                *delay = 0.3;
            }
            NSInteger threadID = [CZSubscriptionQueryItems(request.URL)[@"id"] integerValue];
            return CZSubscriptionJSON(@{@"id": @(threadID), @"ReplyCount": @1});
        }
        return [NSData data];
    }];

    XCTestExpectation *first = [self expectationWithDescription:@"first refresh cancelled by second"];
    __block NSError *firstError = nil;
    [manager refreshSubscriptionsWithCompletion:^(NSArray<czzThread *> *threads, NSError *error) {
        firstError = error;
        [first fulfill];
    }];
    [self waitUntilProbeRequestContainsThreadID:601 timeout:2.0];

    phase = 2;
    XCTestExpectation *second = [self expectationWithDescription:@"second refresh"];
    [manager refreshSubscriptionsWithCompletion:^(NSArray<czzThread *> *threads, NSError *error) {
        XCTAssertNil(error);
        XCTAssertEqual(threads.count, 1u);
        XCTAssertEqual(threads.firstObject.ID, 602);
        [second fulfill];
    }];
    [self waitForExpectations:@[first, second] timeout:3.0];
    XCTAssertNotNil(firstError);
    XCTAssertEqual(firstError.code, czzAPIErrorCodeCancelled);

    // Profile switch must cancel an in-flight refresh as well.
    phase = 1;
    [CZSubscriptionMockURLProtocol resetRecordedRequests];
    XCTestExpectation *profileRefresh = [self expectationWithDescription:@"profile refresh"];
    __block NSError *profileError = nil;
    [manager refreshSubscriptionsWithCompletion:^(NSArray<czzThread *> *threads, NSError *error) {
        profileError = error;
        [profileRefresh fulfill];
    } forceRefresh:YES];
    [self waitUntilProbeRequestContainsThreadID:601 timeout:2.0];
    XCTAssertTrue([manager selectProfileWithUUID:uuidB]);
    [self waitForExpectations:@[profileRefresh] timeout:2.0];
    XCTAssertNotNil(profileError);
    XCTAssertEqual(profileError.code, czzAPIErrorCodeCancelled);
    XCTAssertEqualObjects(manager.activeUUID, uuidB);
    XCTAssertEqual(manager.records.count, 0u);
}

- (void)testSubscriptionViewControllerHidesCredentialsUntilExplicitReveal {
    NSString *uuid = [czzSubscriptionManager generatedUUIDString];
    [self managerWithFreshUUID:uuid];
    [CZSubscriptionMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        return CZSubscriptionJSON(@[]);
    }];
    czzSubscriptionViewController *controller = [czzSubscriptionViewController new];
    [controller loadViewIfNeeded];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];

    UIImageView *qrView = [controller valueForKey:@"qrImageView"];
    UILabel *uuidLabel = [controller valueForKey:@"uuidLabel"];
    UIButton *revealButton = [controller valueForKey:@"revealCredentialsButton"];
    XCTAssertTrue(qrView.hidden);
    XCTAssertNil(qrView.image);
    XCTAssertFalse([uuidLabel.text containsString:uuid]);
    XCTAssertNotNil(revealButton);
    XCTAssertTrue([[revealButton titleForState:UIControlStateNormal] containsString:@"UUID"]);

    [revealButton sendActionsForControlEvents:UIControlEventTouchUpInside];
    XCTAssertFalse(qrView.hidden);
    XCTAssertNotNil(qrView.image);
    XCTAssertEqualObjects(uuidLabel.text, uuid);

    [revealButton sendActionsForControlEvents:UIControlEventTouchUpInside];
    XCTAssertTrue(qrView.hidden);
    XCTAssertNil(qrView.image);
    XCTAssertFalse([uuidLabel.text containsString:uuid]);
}

- (void)testSubscriptionViewControllerCancelActiveRefreshCancelsManager {
    czzSubscriptionManager *manager = [self managerWithFreshUUID:[czzSubscriptionManager generatedUUIDString]];
    [CZSubscriptionMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        if ([request.URL.path.lowercaseString isEqualToString:@"/api/feed"]) {
            return CZSubscriptionJSON(@[CZSubscriptionFeedEntry(777)]);
        }
        if ([request.URL.path.lowercaseString isEqualToString:@"/api/thread"]) {
            *delay = 0.3;
            return CZSubscriptionJSON(@{@"id": @777, @"ReplyCount": @1});
        }
        return [NSData data];
    }];
    XCTestExpectation *expectation = [self expectationWithDescription:@"refresh cancelled by screen helper"];
    __block NSError *resultError = nil;
    [manager refreshSubscriptionsWithCompletion:^(NSArray<czzThread *> *threads, NSError *error) {
        resultError = error;
        [expectation fulfill];
    }];
    [self waitUntilProbeRequestContainsThreadID:777 timeout:2.0];
    czzSubscriptionViewController *controller = [czzSubscriptionViewController new];
    [controller cancelActiveRefresh];
    [self waitForExpectations:@[expectation] timeout:2.0];
    XCTAssertNotNil(resultError);
    XCTAssertEqual(resultError.code, czzAPIErrorCodeCancelled);
}

- (void)testPushedSubscriptionViewControllerKeepsBackButtonAndRightActions {
    [self stubEmptySubscriptionFeed];
    UIViewController *root = [UIViewController new];
    UINavigationController *navigationController = [[UINavigationController alloc] initWithRootViewController:root];
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    window.rootViewController = navigationController;
    [window makeKeyAndVisible];
    [navigationController.view layoutIfNeeded];

    czzSubscriptionViewController *controller = [czzSubscriptionViewController new];
    [navigationController pushViewController:controller animated:NO];
    [controller loadViewIfNeeded];
    navigationController.navigationBarHidden = YES;
    navigationController.interactivePopGestureRecognizer.enabled = NO;
    [controller viewWillAppear:NO];
    [navigationController.view layoutIfNeeded];

    XCTAssertNil(controller.navigationItem.leftBarButtonItem,
                 @"a leading item would replace the system back button");
    XCTAssertNil(controller.navigationItem.leftBarButtonItems);
    XCTAssertFalse(controller.navigationItem.hidesBackButton,
                   @"the standard back button must not be hidden");
    XCTAssertGreaterThan(navigationController.viewControllers.count, 1,
                         @"the subscriptions screen must be pushed, not presented modally");
    XCTAssertFalse(navigationController.navigationBarHidden,
                   @"the pushed subscriptions screen must show its navigation bar");
    XCTAssertTrue(navigationController.interactivePopGestureRecognizer.enabled,
                  @"edge-swipe back must remain enabled on the pushed screen");

    NSArray<UIBarButtonItem *> *rightItems = controller.navigationItem.rightBarButtonItems;
    XCTAssertEqual(rightItems.count, 2u, @"配置 and + import must both live on the right");
    UIBarButtonItem *profilesItem = [self barItemInItems:rightItems action:@selector(profilesAction:)];
    UIBarButtonItem *importItem = [self barItemInItems:rightItems action:@selector(importAction:)];
    XCTAssertNotNil(profilesItem, @"the 配置 action must be preserved");
    XCTAssertEqual(profilesItem.target, controller);
    XCTAssertEqualObjects(profilesItem.title, @"配置");
    XCTAssertNotNil(importItem, @"the + import action must be preserved");
    XCTAssertEqual(importItem.target, controller);

    [controller cancelActiveRefresh];
    window.hidden = YES;
}

- (void)testModalSubscriptionViewControllerRootShowsCloseButton {
    [self stubEmptySubscriptionFeed];
    UIViewController *host = [UIViewController new];
    [host loadViewIfNeeded];
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    window.rootViewController = host;
    [window makeKeyAndVisible];

    czzSubscriptionViewController *controller = [czzSubscriptionViewController new];
    UINavigationController *navigationController = [[UINavigationController alloc] initWithRootViewController:controller];
    [host presentViewController:navigationController animated:NO completion:nil];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    [controller loadViewIfNeeded];
    [controller viewWillAppear:NO];
    [navigationController.view layoutIfNeeded];

    UIBarButtonItem *closeItem = controller.navigationItem.leftBarButtonItem;
    XCTAssertNotNil(closeItem, @"a modal root needs a close button instead of a back button");
    XCTAssertEqual(closeItem.target, controller);
    XCTAssertEqual(closeItem.action, @selector(closeAction:));
    XCTAssertEqualObjects(closeItem.accessibilityLabel, @"关闭");
    XCTAssertFalse(navigationController.navigationBarHidden);
    XCTAssertEqual(controller.navigationItem.rightBarButtonItems.count, 2u,
                   @"the modal root keeps 配置 and + import on the right");

    [host dismissViewControllerAnimated:NO completion:nil];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    [controller cancelActiveRefresh];
    window.hidden = YES;
}

- (void)testBackupRestoreInvalidatesInFlightRefresh {
    czzSubscriptionManager *manager = [self managerWithFreshUUID:[czzSubscriptionManager generatedUUIDString]];
    [CZSubscriptionMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        if ([request.URL.path.lowercaseString isEqualToString:@"/api/feed"]) {
            return CZSubscriptionJSON(@[CZSubscriptionFeedEntry(800)]);
        }
        if ([request.URL.path.lowercaseString isEqualToString:@"/api/thread"]) {
            *delay = 0.3;
            return CZSubscriptionJSON(@{@"id": @800, @"ReplyCount": @99});
        }
        return [NSData data];
    }];
    XCTestExpectation *refresh = [self expectationWithDescription:@"refresh interrupted by restore"];
    __block NSError *refreshError = nil;
    [manager refreshSubscriptionsWithCompletion:^(NSArray<czzThread *> *threads, NSError *error) {
        refreshError = error;
        [refresh fulfill];
    }];
    [self waitUntilProbeRequestContainsThreadID:800 timeout:2.0];

    NSDictionary *payload = @{
        @"version": @"1",
        @"defaults": @{
            @"czzSubscriptionState.v1": @{
                @"activeUUID": @"restoreduuid999",
                @"profiles": @[@{@"uuid": @"restoreduuid999", @"name": @"Restored", @"createdAt": @1700000000.0}],
                @"recordsByUUID": @{
                    @"restoreduuid999": @{
                        @"555666": @{
                            @"threadID": @555666,
                            @"fid": @4,
                            @"title": @"Restored",
                            @"contentSummary": @"body",
                            @"authorUID": @"abc1234",
                            @"lastSeenReplyCount": @1,
                            @"knownReplyCount": @2,
                            @"unreadCount": @1,
                            @"subscribedAt": @1700000000.0,
                            @"lastUpdatedAt": @1700000000.0
                        }
                    }
                }
            }
        },
        @"recordedPages": @{},
        @"markers": @{@"blockedUIDs": @[], @"highlightedUIDs": @[], @"nicknames": @{}, @"colours": @{}},
        @"history": @{}
    };
    NSData *data = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
    NSError *importError = nil;
    XCTAssertTrue([czzLocalDataBackup importData:data error:&importError]);
    XCTAssertNil(importError);
    [self waitForExpectations:@[refresh] timeout:2.0];
    XCTAssertNotNil(refreshError);
    XCTAssertEqual(refreshError.code, czzAPIErrorCodeCancelled);
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.4]];
    XCTAssertEqualObjects(manager.activeUUID, @"restoreduuid999");
    XCTAssertNotNil([manager recordForThreadID:555666]);
    XCTAssertNil([manager recordForThreadID:800], @"stale restore-interrupted probe must not overwrite restored state");
}

@end
