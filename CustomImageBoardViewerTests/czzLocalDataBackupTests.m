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

@interface czzSubscriptionManager (CZBackupTesting)
- (NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *)activeRecords;
- (void)saveState;
@end

@interface czzLocalDataBackupTests : XCTestCase
@property (nonatomic, strong) NSMutableDictionary<NSString *, id> *savedDefaults;
@end

@implementation czzLocalDataBackupTests

- (void)setUp {
    [super setUp];
    self.savedDefaults = [NSMutableDictionary new];
    NSArray<NSString *> *keys = @[@"czzMyPosts.v1", @"czzSubscriptionState.v1", @"CIVFavoriteForumIDs",
                                  @"Key.drafts", @"Key.dates", @"czzRecordedPageNumber.test|1",
                                  @"czzSelectedTimelineID", @"czzCachedTimelines.v1"];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    for (NSString *key in keys) {
        id value = [defaults objectForKey:key];
        if (value) self.savedDefaults[key] = value;
    }
}

- (void)tearDown {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSArray<NSString *> *keys = @[@"czzMyPosts.v1", @"czzSubscriptionState.v1", @"CIVFavoriteForumIDs",
                                  @"Key.drafts", @"Key.dates", @"czzRecordedPageNumber.test|1",
                                  @"czzSelectedTimelineID", @"czzCachedTimelines.v1"];
    for (NSString *key in keys) {
        if (self.savedDefaults[key]) {
            [defaults setObject:self.savedDefaults[key] forKey:key];
        } else {
            [defaults removeObjectForKey:key];
        }
    }
    [defaults synchronize];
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
    NSDictionary *storedSubscriptionState = [defaults dictionaryForKey:@"czzSubscriptionState.v1"];
    XCTAssertEqualObjects(storedSubscriptionState[@"activeUUID"], @"restoreduuid123");
    XCTAssertNotNil(storedSubscriptionState[@"recordsByUUID"][@"restoreduuid123"][@"555666"]);
    XCTAssertEqual([defaults integerForKey:@"czzSelectedTimelineID"], 3);
}

@end
