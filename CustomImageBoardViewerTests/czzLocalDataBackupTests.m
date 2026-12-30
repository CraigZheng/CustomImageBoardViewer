//
//  czzLocalDataBackupTests.m
//  CustomImageBoardViewerTests
//

#import <XCTest/XCTest.h>
#import "czzLocalDataBackup.h"
#import "czzSubscriptionManager.h"
#import "czzMyPostsManager.h"
#import "czzTimelineManager.h"
#import "czzTimeline.h"
#import "czzThread.h"
#import "czzSubscriptionSecretStore.h"

@interface czzSubscriptionManager (CZBackupTesting)
- (NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *)activeRecords;
- (void)saveState;
@end

@interface czzLocalDataBackupTests : XCTestCase
@property (nonatomic, strong) NSMutableDictionary<NSString *, id> *savedDefaults;
@property (nonatomic, strong) id<czzSubscriptionSecretStoring> secretStore;
@end

@interface CZBackupMemorySecretStore : NSObject <czzSubscriptionSecretStoring>
@property (nonatomic, copy) NSDictionary<NSString *, NSString *> *secrets;
@end

@implementation CZBackupMemorySecretStore
- (NSDictionary<NSString *, NSString *> *)loadSecretsWithError:(NSError **)error {
    return self.secrets ?: @{};
}
- (BOOL)saveSecrets:(NSDictionary<NSString *, NSString *> *)secrets error:(NSError **)error {
    self.secrets = [secrets copy] ?: @{};
    return YES;
}
@end

@implementation czzLocalDataBackupTests

- (void)setUp {
    [super setUp];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults removeObjectForKey:@"czzSubscriptionState.v1"];
    [defaults removeObjectForKey:@"czzSubscriptionState.v2"];
    [defaults synchronize];
    self.secretStore = [CZBackupMemorySecretStore new];
    [czzSubscriptionManager sharedManager].secretStore = self.secretStore;
    [[czzSubscriptionManager sharedManager] reload];
    self.savedDefaults = [NSMutableDictionary new];
    NSArray<NSString *> *keys = @[@"czzMyPosts.v1", @"czzSubscriptionState.v1", @"czzSubscriptionState.v2", @"CIVFavoriteForumIDs",
                                  @"Key.drafts", @"Key.dates", @"czzRecordedPageNumber.test|1",
                                  @"czzSelectedTimelineID", @"czzCachedTimelines.v1", @"czzCachedTimelinesTimestamp"];
    for (NSString *key in keys) {
        id value = [defaults objectForKey:key];
        if (value) self.savedDefaults[key] = value;
    }
}

- (void)tearDown {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSArray<NSString *> *keys = @[@"czzMyPosts.v1", @"czzSubscriptionState.v1", @"czzSubscriptionState.v2", @"CIVFavoriteForumIDs",
                                  @"Key.drafts", @"Key.dates", @"czzRecordedPageNumber.test|1",
                                  @"czzSelectedTimelineID", @"czzCachedTimelines.v1", @"czzCachedTimelinesTimestamp"];
    for (NSString *key in keys) {
        if (self.savedDefaults[key]) {
            [defaults setObject:self.savedDefaults[key] forKey:key];
        } else {
            [defaults removeObjectForKey:key];
        }
    }
    [defaults removeObjectForKey:@"czzSubscriptionState.v1"];
    [defaults removeObjectForKey:@"czzSubscriptionState.v2"];
    [defaults synchronize];
    [czzSubscriptionManager sharedManager].secretStore = [CZBackupMemorySecretStore new];
    [[czzSubscriptionManager sharedManager] reload];
    [[czzMyPostsManager sharedManager] reload];
    [[czzTimelineManager sharedManager] reload];
    [super tearDown];
}

- (void)testExportContainsLocalDataSections {
    NSError *error = nil;
    NSString *json = [czzLocalDataBackup exportJSONStringWithError:&error];
    XCTAssertNil(error);
    XCTAssertNotNil(json);
    NSDictionary *payload = [NSJSONSerialization JSONObjectWithData:[json dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
    XCTAssertEqualObjects(payload[@"version"], czzLocalDataBackupVersion);
    XCTAssertNotNil(payload[@"exportedAt"]);
    XCTAssertTrue([payload[@"defaults"] isKindOfClass:[NSDictionary class]]);
    XCTAssertTrue([payload[@"markers"] isKindOfClass:[NSDictionary class]]);
    XCTAssertTrue([payload[@"recordedPages"] isKindOfClass:[NSDictionary class]]);
    XCTAssertTrue([payload[@"history"] isKindOfClass:[NSDictionary class]]);
    XCTAssertNotNil(payload[@"favourites"], @"favourites archive should be included");
}

- (void)testImportRestoresDefaultsAndRecordedPages {
    NSDictionary *payload = @{
        @"version": @"1",
        @"exportedAt": @([[NSDate date] timeIntervalSince1970]),
        @"defaults": @{
            @"CIVFavoriteForumIDs": @[@4, @18],
            @"Key.drafts": @[@"草稿一"],
            @"Key.dates": @[@{@"$date": @1700000000.0}]
        },
        @"recordedPages": @{
            @"czzRecordedPageNumber.test|1": @{@"page": @7, @"updated": @1700000000.0}
        },
        @"markers": @{@"blockedUIDs": @[], @"highlightedUIDs": @[], @"nicknames": @{}, @"colours": @{}},
        @"history": @{}
    };
    NSData *data = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
    NSError *error = nil;
    XCTAssertTrue([czzLocalDataBackup importData:data error:&error]);
    XCTAssertNil(error);
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    XCTAssertEqualObjects([defaults arrayForKey:@"CIVFavoriteForumIDs"], (@[@4, @18]));
    XCTAssertEqualObjects([defaults arrayForKey:@"Key.drafts"], (@[@"草稿一"]));
    NSArray *dates = [defaults arrayForKey:@"Key.dates"];
    XCTAssertEqual(dates.count, 1u);
    XCTAssertTrue([dates.firstObject isKindOfClass:[NSDate class]]);
    NSDictionary *recorded = [defaults dictionaryForKey:@"czzRecordedPageNumber.test|1"];
    XCTAssertEqual([recorded[@"page"] integerValue], 7);

    XCTAssertFalse([czzLocalDataBackup importJSONString:@"{bad json" error:&error]);
    XCTAssertNotNil(error);
}

- (void)testImportRejectsUnsupportedVersion {
    NSData *data = [NSJSONSerialization dataWithJSONObject:@{@"version": @"99"} options:0 error:nil];
    NSError *error = nil;
    XCTAssertFalse([czzLocalDataBackup importData:data error:&error]);
    XCTAssertNotNil(error);
    XCTAssertTrue([error.localizedDescription containsString:@"版本"]);
    XCTAssertFalse([czzLocalDataBackup importJSONString:@"" error:&error]);
}

- (void)testImportReloadsStaleSingletonsAndSubsequentSavesKeepRestoredData {
    // Put every singleton into stale in-memory state first.
    czzSubscriptionManager *subscriptions = [czzSubscriptionManager sharedManager];
    XCTAssertTrue([subscriptions importUUIDString:@"staleuuid12345"]);
    [[subscriptions activeRecords] removeAllObjects];
    [subscriptions saveState];
    czzMyPostsManager *myPosts = [czzMyPostsManager sharedManager];
    [myPosts clearPosts];
    czzMyPost *stalePost = [czzMyPost new];
    stalePost.postID = 1;
    stalePost.threadID = 1;
    stalePost.title = @"stale";
    [myPosts addPost:stalePost];
    [czzTimelineManager sharedManager].selectedTimelineID = 7;

    NSDictionary *payload = @{
        @"version": @"1",
        @"exportedAt": @([[NSDate date] timeIntervalSince1970]),
        @"defaults": @{
            @"czzMyPosts.v1": @[@{
                @"postID": @9001,
                @"threadID": @9001,
                @"isReply": @NO,
                @"title": @"restored post",
                @"contentSummary": @"restored summary",
                @"authorUID": @"uid1234",
                @"dateString": @"2026-12-25",
                @"recordedAt": @1700000000.0
            }],
            @"czzSubscriptionState.v1": @{
                @"activeUUID": @"restoreduuid123",
                @"profiles": @[@{
                    @"uuid": @"restoreduuid123",
                    @"name": @"Restored",
                    @"createdAt": @1700000000.0
                }],
                @"recordsByUUID": @{
                    @"restoreduuid123": @{
                        @"555666": @{
                            @"threadID": @555666,
                            @"fid": @4,
                            @"title": @"Restored thread",
                            @"contentSummary": @"body",
                            @"authorUID": @"abc1234",
                            @"lastSeenReplyCount": @2,
                            @"knownReplyCount": @5,
                            @"unreadCount": @3,
                            @"subscribedAt": @1700000000.0,
                            @"lastUpdatedAt": @1700000000.0
                        }
                    }
                }
            },
            @"czzSelectedTimelineID": @3,
            @"czzCachedTimelines.v1": @[@{
                @"id": @3,
                @"name": @"非创作线",
                @"display_name": @"非创作线",
                @"notice": @"",
                @"max_page": @20
            }]
        },
        @"recordedPages": @{},
        @"markers": @{@"blockedUIDs": @[], @"highlightedUIDs": @[], @"nicknames": @{}, @"colours": @{}},
        @"history": @{}
    };
    NSData *data = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
    NSError *error = nil;
    XCTAssertTrue([czzLocalDataBackup importData:data error:&error]);
    XCTAssertNil(error);

    XCTAssertEqual(myPosts.posts.count, 1u);
    XCTAssertEqualObjects(myPosts.posts.firstObject.title, @"restored post");
    XCTAssertEqualObjects(subscriptions.activeUUID, @"restoreduuid123");
    XCTAssertEqual([subscriptions recordForThreadID:555666].knownReplyCount, 5);
    XCTAssertEqual([subscriptions cachedSubscribedThreads].firstObject.ID, 555666);
    XCTAssertEqual([czzTimelineManager sharedManager].selectedTimelineID, 3);
    XCTAssertEqual([czzTimelineManager sharedManager].cachedTimelines.count, 1u);
    XCTAssertEqual([czzTimelineManager sharedManager].cachedTimelines.firstObject.timelineID, 3);

    // Subsequent saves from the reloaded singletons must keep the restored data.
    czzMyPost *newPost = [czzMyPost new];
    newPost.postID = 9002;
    newPost.threadID = 9002;
    newPost.title = @"new post";
    [myPosts addPost:newPost];
    [[subscriptions activeRecords][@555666] setUnreadCount:0];
    [subscriptions saveState];

    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSArray *storedPosts = [defaults arrayForKey:@"czzMyPosts.v1"];
    XCTAssertEqual(storedPosts.count, 2u);
    XCTAssertTrue([[storedPosts valueForKey:@"title"] containsObject:@"restored post"]);
    XCTAssertNil([defaults dictionaryForKey:@"czzSubscriptionState.v1"],
                 @"restored legacy UUIDs should be migrated out of plaintext defaults");
    NSDictionary *storedSubscriptionState = [defaults dictionaryForKey:@"czzSubscriptionState.v2"];
    XCTAssertNotNil(storedSubscriptionState);
    XCTAssertFalse([[storedSubscriptionState description] containsString:@"restoreduuid123"],
                   @"v2 defaults must not leak subscription UUIDs");
    XCTAssertEqualObjects(subscriptions.activeUUID, @"restoreduuid123");
    XCTAssertNotNil([subscriptions recordForThreadID:555666]);
    XCTAssertEqual([defaults integerForKey:@"czzSelectedTimelineID"], 3);
}

- (void)testBackupRoundTripsSubscriptionUUIDsWithoutLeakingIntoDefaults {
    czzSubscriptionManager *manager = [czzSubscriptionManager sharedManager];
    XCTAssertTrue([manager importUUIDString:@"backupuuid12345"]);
    czzSubscriptionRecord *record = [czzSubscriptionRecord new];
    record.threadID = 246810;
    record.fid = 4;
    record.title = @"backup thread";
    record.knownReplyCount = 50;
    record.lastSeenReplyCount = 45;
    record.unreadCount = 5;
    [manager activeRecords][@246810] = record;
    [manager saveState];

    NSError *exportError = nil;
    NSString *json = [czzLocalDataBackup exportJSONStringWithError:&exportError];
    XCTAssertNil(exportError);
    XCTAssertNotNil(json);
    NSDictionary *payload = [NSJSONSerialization JSONObjectWithData:[json dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
    NSDictionary *secrets = payload[@"subscriptionSecrets"];
    XCTAssertTrue([secrets.allValues containsObject:@"backupuuid12345"]);
    XCTAssertFalse([[payload[@"defaults"] description] containsString:@"backupuuid12345"],
                   @"exported defaults should contain only opaque profile keys");
    XCTAssertTrue([[czzLocalDataBackup backupSecurityWarning] containsString:@"UUID"]);
    XCTAssertTrue([[czzLocalDataBackup backupSecurityWarning] containsString:@"私密"]);

    // Wipe local state, then import the backup on a fresh secret store.
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults removeObjectForKey:@"czzSubscriptionState.v1"];
    [defaults removeObjectForKey:@"czzSubscriptionState.v2"];
    [defaults synchronize];
    CZBackupMemorySecretStore *freshStore = [CZBackupMemorySecretStore new];
    manager.secretStore = freshStore;
    [manager reload];
    XCTAssertNotEqualObjects(manager.activeUUID, @"backupuuid12345");

    NSError *importError = nil;
    XCTAssertTrue([czzLocalDataBackup importData:[json dataUsingEncoding:NSUTF8StringEncoding] error:&importError]);
    XCTAssertNil(importError);
    XCTAssertEqualObjects(manager.activeUUID, @"backupuuid12345");
    XCTAssertEqual([manager recordForThreadID:246810].knownReplyCount, 50);
    XCTAssertEqual([manager recordForThreadID:246810].unreadCount, 5);
    XCTAssertTrue([freshStore.secrets.allValues containsObject:@"backupuuid12345"]);
    XCTAssertNil([defaults dictionaryForKey:@"czzSubscriptionState.v1"]);
    NSDictionary *restoredDefaults = [defaults dictionaryForKey:@"czzSubscriptionState.v2"];
    XCTAssertNotNil(restoredDefaults);
    XCTAssertFalse([[restoredDefaults description] containsString:@"backupuuid12345"]);
}

@end


#import "NSObject+NSCodingCompatibleObject.h"
#import "czzThread.h"

@interface CIVArchiveCompatibilityTests : XCTestCase
@end

@implementation CIVArchiveCompatibilityTests

- (void)testArchivesRemainCompatibleWithPreviousKeyedArchiveAPIs {
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
    czzThread *thread = [czzThread new];
    thread.ID = 12345;
    thread.title = @"中文标题";
    thread.content = [[NSAttributedString alloc] initWithString:@"内容"];
    NSHTTPCookie *cookie = [NSHTTPCookie cookieWithProperties:@{
        NSHTTPCookieName: @"synthetic",
        NSHTTPCookieValue: @"value",
        NSHTTPCookieDomain: @"example.com",
        NSHTTPCookiePath: @"/"
    }];
    NSArray *objects = @[
        [NSMutableOrderedSet orderedSetWithObject:thread],
        [NSMutableArray arrayWithObject:thread],
        [NSMutableArray arrayWithObject:cookie],
        cookie,
        [NSMutableOrderedSet orderedSetWithObject:@"uid"]
    ];
    for (id object in objects) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        XCTAssertTrue([NSKeyedArchiver archiveRootObject:object toFile:path]);
        id restored = CIVUnarchiveFile(path);
        XCTAssertNotNil(restored);
        XCTAssertEqual([restored class], [object class]);
        XCTAssertTrue(CIVArchiveFile(object, path));
        id legacyRead = [NSKeyedUnarchiver unarchiveObjectWithFile:path];
        XCTAssertNotNil(legacyRead);
        XCTAssertEqual([legacyRead class], [object class]);
        NSData *newData = CIVArchiveData(object);
        XCTAssertNotNil([NSKeyedUnarchiver unarchiveObjectWithData:newData]);
        NSData *oldData = [NSKeyedArchiver archivedDataWithRootObject:object];
#pragma clang diagnostic pop
        XCTAssertEqualObjects(newData, oldData);

        id first = restored;
        if ([restored isKindOfClass:[NSOrderedSet class]]) first = [(NSOrderedSet *)restored firstObject];
        if ([restored isKindOfClass:[NSArray class]]) first = [(NSArray *)restored firstObject];
        if ([first isKindOfClass:[czzThread class]]) {
            XCTAssertEqual([(czzThread *)first ID], 12345);
            XCTAssertEqualObjects([(czzThread *)first title], @"中文标题");
            XCTAssertEqualObjects([(czzThread *)first content].string, @"内容");
        } else if ([first isKindOfClass:[NSHTTPCookie class]]) {
            XCTAssertEqualObjects([(NSHTTPCookie *)first value], @"value");
        } else {
            XCTAssertEqualObjects(first, @"uid");
        }
    }
    NSMutableOrderedSet *mutableSet = CIVUnarchiveFile(path);
    XCTAssertTrue([mutableSet isKindOfClass:[NSMutableOrderedSet class]]);
    [mutableSet addObject:@"another"];
    XCTAssertEqual(mutableSet.count, 2);

    [@"corrupt archive" writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    XCTAssertNil(CIVUnarchiveFile(path));
    [[NSFileManager defaultManager] removeItemAtPath:path error:nil];
    XCTAssertNil(CIVUnarchiveFile(path));
}

- (void)testURLEncodingMatchesPreviousPercentEscaping {
    NSMutableString *allASCII = [NSMutableString string];
    for (unichar c = 0; c < 128; c++) {
        [allASCII appendFormat:@"%C", c];
    }
    NSArray<NSString *> *samples = @[
        @"https://example.com/Api/showf?id=综合版 1&page=2#section",
        @"DANGER/U/",
        @"already%20encoded 100%",
        @"表情 😀",
        allASCII
    ];
    for (NSString *sample in samples) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        NSString *legacy = [sample stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
#pragma clang diagnostic pop
        NSString *current = [sample stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]];
        XCTAssertEqualObjects(current, legacy);
    }
}
@end
