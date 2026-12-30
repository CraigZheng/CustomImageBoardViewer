//
//  VerifyObserverLifecycle.m
//  Block based observers must be removed, otherwise the centre keeps the block
//  and the controller it captures.
//

#import <XCTest/XCTest.h>
#import "czzPostViewController.h"
#import "czzImageDownloaderManager.h"
#import "czzPostSenderManager.h"
#import "czzNotificationBannerViewController.h"

@interface CIVTestImageDelegate : NSObject <czzImageDownloaderManagerDelegate>
@end
@implementation CIVTestImageDelegate
@end

@interface CIVTestPostSenderDelegate : NSObject <czzPostSenderManagerDelegate>
@end
@implementation CIVTestPostSenderDelegate
- (void)postSenderManager:(czzPostSenderManager *)manager startPostingForSender:(czzPostSender *)postSender {}
- (void)postSenderManager:(czzPostSenderManager *)manager postingCompletedForSender:(czzPostSender *)postSender success:(BOOL)success message:(NSString *)message {}
- (void)postSenderManager:(czzPostSenderManager *)manager severeWarningReceivedForPostSender:(czzPostSender*)postSender message:(NSString *)message {}
- (void)postSenderManager:(czzPostSenderManager *)manager postSender:(czzPostSender *)postSender progressUpdated:(CGFloat)percentage {}
@end

@interface VerifyObserverLifecycle : XCTestCase
@end

@implementation VerifyObserverLifecycle

- (void)testPostControllerReleasesItsObserver {
    __weak czzPostViewController *weakController = nil;
    @autoreleasepool {
        czzPostViewController *controller = [czzPostViewController new];
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:controller];
        UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
        window.rootViewController = nav;
        [window makeKeyAndVisible];
        [controller.view layoutIfNeeded];
        weakController = controller;
        // Window is torn down at the end of this autorelease pool.
        window.rootViewController = nil;
    }

    // Give the run loop a moment to release the view controller.
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.3]];
    XCTAssertNil(weakController, @"post controller should be deallocated once its observers are removed");
}


- (void)testImageDownloaderManagerRemovesDelegatesAndHoldsThemWeakly {
    czzImageDownloaderManager *manager = [czzImageDownloaderManager new];
    CIVTestImageDelegate *first = [CIVTestImageDelegate new];
    CIVTestImageDelegate *second = [CIVTestImageDelegate new];
    [manager addDelegate:first];
    [manager addDelegate:second];
    XCTAssertTrue([manager hasDelegate:first]);
    XCTAssertTrue([manager hasDelegate:second]);

    [manager removeDelegate:first];
    [manager removeDelegate:nil];
    XCTAssertFalse([manager hasDelegate:first]);
    XCTAssertTrue([manager hasDelegate:second]);
    XCTAssertEqual([[manager valueForKey:@"delegates"] count], 1);

    [manager removeDelegate:second];
    __weak CIVTestImageDelegate *weakDelegate = nil;
    @autoreleasepool {
        CIVTestImageDelegate *temporary = [CIVTestImageDelegate new];
        weakDelegate = temporary;
        [manager addDelegate:temporary];
        XCTAssertTrue([manager hasDelegate:temporary]);
    }
    XCTAssertNil(weakDelegate);
    XCTAssertEqual([[manager valueForKey:@"delegates"] count], 0);
}


- (void)testNotificationBannerTimersReleaseAndInvalidateWithController {
    __weak czzNotificationBannerViewController *weakController = nil;
    __block NSTimer *textTimer = nil;
    __block NSTimer *downloadTimer = nil;
    @autoreleasepool {
        czzNotificationBannerViewController *controller = [czzNotificationBannerViewController new];
        [controller loadViewIfNeeded];
        textTimer = [controller valueForKey:@"updateTextTimer"];
        downloadTimer = [controller valueForKey:@"downloadNotificationTimer"];
        XCTAssertTrue(textTimer.isValid);
        XCTAssertTrue(downloadTimer.isValid);
        weakController = controller;
    }
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.3]];
    XCTAssertNil(weakController);
    XCTAssertFalse(textTimer.isValid);
    XCTAssertFalse(downloadTimer.isValid);
}


- (void)testPostSenderManagerRemovesDelegatesAndHoldsThemWeakly {
    czzPostSenderManager *manager = [czzPostSenderManager new];
    CIVTestPostSenderDelegate *first = [CIVTestPostSenderDelegate new];
    CIVTestPostSenderDelegate *second = [CIVTestPostSenderDelegate new];
    [manager addDelegate:first];
    [manager addDelegate:second];
    XCTAssertTrue([manager hasDelegate:first]);
    XCTAssertTrue([manager hasDelegate:second]);

    [manager removeDelegate:first];
    [manager removeDelegate:nil];
    XCTAssertFalse([manager hasDelegate:first]);
    XCTAssertTrue([manager hasDelegate:second]);
    XCTAssertEqual([[manager valueForKey:@"delegates"] count], 1);

    [manager removeDelegate:second];
    __weak CIVTestPostSenderDelegate *weakDelegate = nil;
    @autoreleasepool {
        CIVTestPostSenderDelegate *temporary = [CIVTestPostSenderDelegate new];
        weakDelegate = temporary;
        [manager addDelegate:temporary];
        XCTAssertTrue([manager hasDelegate:temporary]);
    }
    XCTAssertNil(weakDelegate);
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    XCTAssertEqual([[manager valueForKey:@"delegates"] count], 0);
}

@end
