//
//  CustomImageBoardViewerTests.m
//  CustomImageBoardViewerTests
//
//  Created by Craig on 26/09/13.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import <XCTest/XCTest.h>
#import "czzNotification.h"
#import "czzNotificationDownloader.h"
#import "SMXMLDocument.h"
#import "czzSettingsCentre.h"
#import "czzPost.h"
#import "czzPostSender.h"
#import "czzHomeViewManager.h"
#import "czzThreadViewManager.h"
#import "czzThreadViewController.h"
#import "czzHistoryManager.h"
#import "PropertyUtil.h"

@interface czzThreadViewManager (CZTesting)
- (NSString *)pageNumberKey;
@end

@interface czzThreadViewController (CZTesting)
- (void)applyPOOnlyModeEnabled:(BOOL)enabled;
@end

@interface czzNotificationDownloader (CZTesting)
- (void)downloadOf:(NSURL *)url successed:(BOOL)successed result:(NSData *)downloadedData;
@end

@interface CZPOFilterTestThreadViewManager : czzThreadViewManager
@property (nonatomic, assign) NSInteger lastJumpedPage;
@end

@implementation CZPOFilterTestThreadViewManager
- (void)jumpToPage:(NSInteger)page {
    self.lastJumpedPage = page;
}
- (NSMutableArray<ContentPage *> *)threads {
    return [NSMutableArray new];
}
@end


@interface CustomImageBoardViewerTests : XCTestCase<czzNotificationDownloaderDelegate, czzPostSenderDelegate, czzHomeViewManagerDelegate>
@property (assign, nonatomic) BOOL done;
@end

@implementation CustomImageBoardViewerTests
@synthesize done;

- (void)tearDown
{
    // Put teardown code here. This method is called after the invocation of each test method in the class.
    [super tearDown];
}

-(void)testHistoryManager {
    czzThread *thread = [czzThread new];
    thread.ID = 5361014;
    thread.content = [[NSAttributedString alloc] initWithString:NSStringFromSelector(_cmd) attributes:@{NSFontAttributeName : [UIFont systemFontOfSize:12]}];
    [historyManager clearRecord];
    [historyManager recordThread:thread];
    XCTAssert([historyManager browserHistory].count > 0);
    
    //adding same thread
    czzThread *thread2 = [czzThread new];
    thread2.ID = 5361014;
    thread2.content = [[NSAttributedString alloc] initWithString:NSStringFromSelector(_cmd) attributes:@{NSFontAttributeName : [UIFont systemFontOfSize:12]}];
    [historyManager recordThread:thread2];

    XCTAssert([historyManager browserHistory].count == 1);

    //adding different thread
    czzThread* thread3 = [czzThread new];
    thread3.ID = 239857019;
    thread3.content = [[NSAttributedString alloc] initWithString:@"dfgajnlgakml" attributes:@{NSFontAttributeName : [UIFont systemFontOfSize:12]}];

    [historyManager recordThread:thread3];
    XCTAssert([historyManager browserHistory].count == 2);
    
    //test saving and restoring sate
    [historyManager saveCurrentState];
    NSMutableOrderedSet *set = [[czzHistoryManager new] browserHistory];
    XCTAssert(set.count != 0);
    
    //test clearing state
    [historyManager clearRecord];
    set = [[czzHistoryManager new] browserHistory];
    XCTAssert(set.count == 0);

}

-(void)testRecordedPageNumber {
    czzThread *thread = [czzThread new];
    thread.ID = 424242;
    czzThreadViewManager *viewManager = [[czzThreadViewManager alloc] initWithParentThread:thread andForum:nil];

    // A never-visited thread starts on page 1 rather than page 0.
    [viewManager restorePreviousState];
    XCTAssertEqual(viewManager.pageNumber, 1);

    // The saved page is the one being read, which is not always the furthest loaded.
    viewManager.pageNumber = 7;
    [viewManager saveCurrentState];
    czzThreadViewManager *reopened = [[czzThreadViewManager alloc] initWithParentThread:thread andForum:nil];
    [reopened restorePreviousState];
    XCTAssertEqual(reopened.pageNumber, 7);

    // Recording is bounded: exceeding the cap drops the oldest entries.
    for (NSInteger threadID = 0; threadID < 250; threadID++) {
        czzThread *extraThread = [czzThread new];
        extraThread.ID = 500000 + threadID;
        czzThreadViewManager *extraManager = [[czzThreadViewManager alloc] initWithParentThread:extraThread andForum:nil];
        extraManager.pageNumber = 2;
        [extraManager saveCurrentState];
    }
    NSInteger recordedCount = 0;
    for (NSString *key in [NSUserDefaults standardUserDefaults].dictionaryRepresentation.allKeys) {
        if ([key hasPrefix:@"czzRecordedPageNumber."]) {
            recordedCount++;
        }
    }
    XCTAssertLessThanOrEqual(recordedCount, 200);
}

-(void)testLegacyRecordedPageNumberMigration {
    NSUserDefaults *userDefault = [NSUserDefaults standardUserDefaults];
    NSString *host = [czzSettingsCentre sharedInstance].activeHost;
    XCTAssertTrue(host.length > 0, @"need an active host to build a legacy key");

    // Reproduce the pre-namespace format: "<host><threadID>" holding a bare integer.
    czzThread *thread = [czzThread new];
    thread.ID = 313131;
    NSString *legacyKey = [host stringByAppendingFormat:@"%ld", (long)thread.ID];
    NSString *migratedKey = [NSString stringWithFormat:@"czzRecordedPageNumber.%@|%ld", host, (long)thread.ID];
    [userDefault setInteger:9 forKey:legacyKey];
    [userDefault removeObjectForKey:@"czzRecordedPageNumberMigrated"];

    czzThreadViewManager *viewManager = [[czzThreadViewManager alloc] initWithParentThread:thread andForum:nil];
    [viewManager restorePreviousState];

    XCTAssertEqual(viewManager.pageNumber, 9, @"legacy page number should survive the migration");
    XCTAssertNil([userDefault objectForKey:legacyKey], @"legacy key should be dropped");
    XCTAssertNotNil([userDefault objectForKey:migratedKey]);
}

- (void)testRecordedPageNumberSeparatedBetweenNormalAndPOMode {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    czzThread *thread = [czzThread new];
    thread.ID = 818181;
    czzThreadViewManager *manager = [[czzThreadViewManager alloc] initWithParentThread:thread andForum:nil];
    manager.pageNumber = 6;
    [manager saveCurrentState];
    NSString *normalKey = [manager pageNumberKey];
    XCTAssertNotNil(normalKey);

    manager.shouldUseServerSidePOFilter = YES;
    manager.pageNumber = 2;
    [manager saveCurrentState];
    NSString *poKey = [manager pageNumberKey];
    XCTAssertNotNil(poKey);
    XCTAssertNotEqualObjects(normalKey, poKey, @"PO mode must use a separate page key");
    NSDictionary *normalRecord = [defaults dictionaryForKey:normalKey];
    NSDictionary *poRecord = [defaults dictionaryForKey:poKey];
    XCTAssertEqual([normalRecord[@"page"] integerValue], 6);
    XCTAssertEqual([poRecord[@"page"] integerValue], 2);

    czzThreadViewManager *reopened = [[czzThreadViewManager alloc] initWithParentThread:thread andForum:nil];
    [reopened restorePreviousState];
    XCTAssertEqual(reopened.pageNumber, 6, @"PO browsing must not overwrite the normal reading position");

    [defaults removeObjectForKey:normalKey];
    [defaults removeObjectForKey:poKey];
}

- (void)testTogglePOOnlyModeResetsToFirstPage {
    czzThread *thread = [czzThread new];
    thread.ID = 737373;
    CZPOFilterTestThreadViewManager *manager = [[CZPOFilterTestThreadViewManager alloc] initWithParentThread:thread andForum:nil];
    manager.pageNumber = 5;
    czzThreadViewController *controller = [czzThreadViewController new];
    [controller setValue:manager forKey:@"threadViewManager"];

    [controller applyPOOnlyModeEnabled:YES];
    XCTAssertTrue(manager.shouldUseServerSidePOFilter);
    XCTAssertEqual(manager.lastJumpedPage, 1);

    manager.pageNumber = 4;
    [controller applyPOOnlyModeEnabled:NO];
    XCTAssertFalse(manager.shouldUseServerSidePOFilter);
    XCTAssertEqual(manager.lastJumpedPage, 1, @"switching back must also restart cleanly at page 1");
}

-(void)testSettingsCentre {
    czzSettingsCentre *settingsCentre = [czzSettingsCentre sharedInstance];
    BOOL originalAutoOpen = settingsCentre.userDefShouldAutoOpenImage;
    BOOL originalHighlightPO = settingsCentre.userDefShouldHighlightPO;
    BOOL originalThumbnail = settingsCentre.userDefShouldDisplayThumbnail;
    BOOL originalShowOnScreenCommand = settingsCentre.userDefShouldShowOnScreenCommand;
    @try {
        settingsCentre.userDefShouldAutoOpenImage = !originalAutoOpen;
        settingsCentre.userDefShouldHighlightPO = !originalHighlightPO;
        settingsCentre.userDefShouldDisplayThumbnail = !originalThumbnail;
        settingsCentre.userDefShouldShowOnScreenCommand = !originalShowOnScreenCommand;
        [settingsCentre saveSettings];

        czzSettingsCentre *newSettings = [czzSettingsCentre new];
        [newSettings restoreSettings];
        XCTAssertEqual(newSettings.userDefShouldAutoOpenImage, settingsCentre.userDefShouldAutoOpenImage);
        XCTAssertEqual(newSettings.userDefShouldHighlightPO, settingsCentre.userDefShouldHighlightPO);
        XCTAssertEqual(newSettings.userDefShouldDisplayThumbnail, settingsCentre.userDefShouldDisplayThumbnail);
        XCTAssertEqual(newSettings.userDefShouldShowOnScreenCommand, settingsCentre.userDefShouldShowOnScreenCommand);
        XCTAssertGreaterThan(newSettings.configuration_refresh_interval, 0);
    } @finally {
        settingsCentre.userDefShouldAutoOpenImage = originalAutoOpen;
        settingsCentre.userDefShouldHighlightPO = originalHighlightPO;
        settingsCentre.userDefShouldDisplayThumbnail = originalThumbnail;
        settingsCentre.userDefShouldShowOnScreenCommand = originalShowOnScreenCommand;
        [settingsCentre saveSettings];
    }
}

- (void)testNotification
{
    NSString *xmlString = @"<notifications><message><sender>tester</sender><topic>topic</topic><title>title</title><description>description</description><content>content</content><date>2026-12-31 12:00:00</date><notificationID>1</notificationID></message></notifications>";
    NSError *error = nil;
    SMXMLDocument *xmlDoc = [SMXMLDocument documentWithData:[xmlString dataUsingEncoding:NSUTF8StringEncoding] error:&error];
    XCTAssertNil(error);
    czzNotification *notification;
    for (SMXMLElement *element in xmlDoc.root.children) {
        if ([element.name isEqualToString:@"message"]) {
            notification = [[czzNotification alloc] initWithXMLElement:element];
        }
    }

    XCTAssertNotNil(notification, @"notification not initialised");
    XCTAssertEqualObjects(notification.sender, @"tester");
    XCTAssertEqualObjects(notification.notificationID, @"1");
}

- (void)testNotificationDownloader {
    done = NO;
    NSString *xmlString = @"<notifications><message><sender>tester</sender><title>title</title><content>content</content><notificationID>1</notificationID></message></notifications>";
    czzNotificationDownloader *downloader = [czzNotificationDownloader new];
    downloader.delegate = self;
    [downloader downloadOf:nil
                 successed:YES
                    result:[xmlString dataUsingEncoding:NSUTF8StringEncoding]];
    XCTAssertTrue(done);
}

-(NSString*)generateRandomTextWithLength:(NSInteger)length {
    NSString *candidates = @"abcdefghijklmnoprrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789";
    NSMutableString *string = [NSMutableString new];
    for (NSInteger i = 0; i < length; i++) {
        NSInteger index = arc4random() % candidates.length;
        [string appendString:[candidates substringWithRange:NSMakeRange(index, 1)]];
    }
    return string;
}

#pragma mark - czzNotificationDownloaderDelegate 
-(void)notificationDownloaded:(NSArray *)notifications {
    done = YES;
    XCTAssertTrue(notifications.count > 0, @"downloaded notification list empty!");
}

#pragma mark - czzPostSenderDelegate
-(void)statusReceived:(BOOL)status message:(NSString *)message {
    NSLog(@"message: %@", message);
    XCTAssertTrue(status, @"status not YES");
    done = YES;
}

#pragma mark - czzThreadListProtocol 
-(void)homeViewManager:(czzHomeViewManager *)threadList downloadSuccessful:(BOOL)wasSuccessful {
    NSLog(@"thread list downloaded: %@", wasSuccessful ? @"successed" : @"failed");
    XCTAssertTrue(wasSuccessful);
}

-(void)homeViewManager:(czzHomeViewManager *)threadList threadListProcessed:(BOOL)wasSuccessul newThreads:(NSArray *)newThreads allThreads:(NSArray *)allThreads {
    NSLog(@"thread list processed");
    done = YES;
}

-(void)homeViewManager:(czzHomeViewManager *)threadList threadContentProcessed:(BOOL)wasSuccessul newThreads:(NSArray *)newThreads allThreads:(NSArray *)allThreads {
    DLog(@"%@", NSStringFromSelector(_cmd));
    XCTAssertTrue(wasSuccessul);
    done = YES;
}

- (BOOL)waitForCompletion:(NSTimeInterval)timeoutSecs {
    NSDate *timeoutDate = [NSDate dateWithTimeIntervalSinceNow:timeoutSecs];
    
    do {
        [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:timeoutDate];
        if([timeoutDate timeIntervalSinceNow] < 0.0)
            break;
    } while (!done);
    
    return done;
}
@end
