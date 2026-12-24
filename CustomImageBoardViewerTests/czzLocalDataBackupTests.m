//
//  czzLocalDataBackupTests.m
//  CustomImageBoardViewerTests
//

#import <XCTest/XCTest.h>
#import "czzLocalDataBackup.h"

@interface czzLocalDataBackupTests : XCTestCase
@property (nonatomic, strong) NSMutableDictionary<NSString *, id> *savedDefaults;
@end

@implementation czzLocalDataBackupTests

- (void)setUp {
    [super setUp];
    self.savedDefaults = [NSMutableDictionary new];
    NSArray<NSString *> *keys = @[@"czzMyPosts.v1", @"czzSubscriptionState.v1", @"CIVFavoriteForumIDs",
                                  @"Key.drafts", @"Key.dates", @"czzRecordedPageNumber.test|1"];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    for (NSString *key in keys) {
        id value = [defaults objectForKey:key];
        if (value) self.savedDefaults[key] = value;
    }
}

- (void)tearDown {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSArray<NSString *> *keys = @[@"czzMyPosts.v1", @"czzSubscriptionState.v1", @"CIVFavoriteForumIDs",
                                  @"Key.drafts", @"Key.dates", @"czzRecordedPageNumber.test|1"];
    for (NSString *key in keys) {
        if (self.savedDefaults[key]) {
            [defaults setObject:self.savedDefaults[key] forKey:key];
        } else {
            [defaults removeObjectForKey:key];
        }
    }
    [defaults synchronize];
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

@end
