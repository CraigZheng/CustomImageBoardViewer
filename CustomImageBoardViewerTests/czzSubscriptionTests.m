//
//  czzSubscriptionTests.m
//  CustomImageBoardViewerTests
//

#import <XCTest/XCTest.h>
#import "czzSubscriptionManager.h"
#import "czzSubscriptionViewController.h"
#import "czzThread.h"

@interface czzSubscriptionManager (TestingReload)
- (void)loadState;
- (NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *)activeRecords;
- (void)saveState;
@end

@interface czzSubscriptionTests : XCTestCase
@property (nonatomic, strong) id savedState;
@end

@implementation czzSubscriptionTests

- (void)setUp {
    [super setUp];
    self.savedState = [[NSUserDefaults standardUserDefaults] objectForKey:@"czzSubscriptionState.v1"];
}

- (void)tearDown {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (self.savedState) {
        [defaults setObject:self.savedState forKey:@"czzSubscriptionState.v1"];
    } else {
        [defaults removeObjectForKey:@"czzSubscriptionState.v1"];
    }
    [defaults synchronize];
    [[czzSubscriptionManager sharedManager] loadState];
    [super tearDown];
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
    XCTAssertEqual([updated[@69566029] unreadCount], 2);
    XCTAssertEqualObjects([updated[@123456] title], @"离线保留");
    XCTAssertNotNil(updated[@123456], @"offline records must survive a feed merge");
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

@end
