//
//  VerifyReviewPlan.m
//  In-process coverage for the dead-code-cleanup review plan P0/P1 paths.
//

#import <XCTest/XCTest.h>
#import <objc/message.h>

#import "czzPostSender.h"
#import "czzForum.h"
#import "czzImageDownloader.h"
#import "czzThreadViewController.h"
#import "czzThread.h"
#import "czzPostViewController.h"
#import "czzSettingsViewController.h"
#import "czzCookieManagerViewController.h"
#import "czzFavouriteManagerViewController.h"

@interface VerifyReviewPlan : XCTestCase <czzImageDownloaderDelegate>
@property (nonatomic, strong) UIWindow *hostWindow;
@property (nonatomic, assign) NSInteger downloadFinishedCount;
@end

@implementation VerifyReviewPlan

- (void)tearDown {
    [self dismissPresentedControllers];
    self.hostWindow.hidden = YES;
    self.hostWindow = nil;
    [super tearDown];
}

- (void)dismissPresentedControllers {
    for (UIWindow *window in UIApplication.sharedApplication.windows) {
        UIViewController *root = window.rootViewController;
        while (root.presentedViewController) {
            [root dismissViewControllerAnimated:NO completion:nil];
            // Spin once so dismiss completes before the next iteration.
            [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        }
    }
}

- (UIViewController *)host:(UIViewController *)controller {
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:controller];
    self.hostWindow = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    self.hostWindow.rootViewController = nav;
    [self.hostWindow makeKeyAndVisible];
    [nav.view layoutIfNeeded];
    [controller.view setNeedsLayout];
    [controller.view layoutIfNeeded];
    return controller;
}

- (UIAlertController *)findAlertController {
    for (UIWindow *window in UIApplication.sharedApplication.windows) {
        UIViewController *candidate = window.rootViewController;
        while (candidate.presentedViewController) {
            candidate = candidate.presentedViewController;
        }
        if ([candidate isKindOfClass:[UIAlertController class]]) {
            return (UIAlertController *)candidate;
        }
    }
    return nil;
}

#pragma mark - P0: post retry body

- (void)testSendPostRebuildsRequestBodyAfterTearDown {
    czzForum *forum = [czzForum new];
    forum.name = @"综合版1";
    forum.forumID = 1;

    czzPostSender *sender = [czzPostSender new];
    sender.postMode = postSenderModeNew;
    sender.forum = forum;
    sender.content = @"review-plan retry body";

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [sender performSelector:NSSelectorFromString(@"tearDownSession")];
#pragma clang diagnostic pop
    XCTAssertNil([sender valueForKey:@"requestBody"], @"tearDown must clear the body");

    [sender sendPost];

    NSMutableData *body = [sender valueForKey:@"requestBody"];
    XCTAssertNotNil(body, @"sendPost must recreate requestBody for retry");
    XCTAssertGreaterThan(body.length, 0u, @"retry body must not be empty");

    NSURLSession *session = [sender valueForKey:@"session"];
    [session invalidateAndCancel];
}

#pragma mark - P0: watermark alert after picker

- (void)testWatermarkAlertPresentsAfterImagePick {
    czzForum *forum = [czzForum new];
    forum.name = @"综合版1";
    forum.forumID = 1;

    czzPostViewController *controller = [czzPostViewController new];
    controller.postMode = postViewControllerModeNew;
    controller.forum = forum;
    [self host:controller];
    XCTAssertNotNil(controller.postSender);

    UIImagePickerController *picker = [UIImagePickerController new];
    [controller presentViewController:picker animated:NO completion:nil];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];

    UIImage *image = [self sampleImage];
    NSDictionary *info = @{
        UIImagePickerControllerOriginalImage: image,
        UIImagePickerControllerReferenceURL: [NSURL URLWithString:@"assets-library://asset/asset.JPG"]
    };

    SEL pickSel = @selector(imagePickerController:didFinishPickingMediaWithInfo:);
    XCTAssertTrue([controller respondsToSelector:pickSel]);
    ((void (*)(id, SEL, id, id))objc_msgSend)(controller, pickSel, picker, info);

    XCTestExpectation *alertAppears = [self expectationWithDescription:@"watermark alert"];
    __block UIAlertController *found = nil;
    // Poll: dismiss completion + present are async.
    for (NSInteger attempt = 0; attempt < 20; attempt++) {
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
        UIAlertController *alert = [self findAlertController];
        if ([alert.message containsString:@"水印"]) {
            found = alert;
            [alertAppears fulfill];
            break;
        }
    }
    [self waitForExpectationsWithTimeout:0.1 handler:nil];
    XCTAssertNotNil(found, @"watermark UIAlertController must present after picker dismiss");
    XCTAssertEqual(found.actions.count, 2u);
}

- (UIImage *)sampleImage {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(8, 8), YES, 1.0);
    [[UIColor redColor] setFill];
    UIRectFill(CGRectMake(0, 0, 8, 8));
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

#pragma mark - P0/P1: image downloader restart

- (void)downloadFinished:(czzImageDownloader *)imgDownloader success:(BOOL)success isThumbnail:(BOOL)thumbnail saveTo:(NSString *)path {
    self.downloadFinishedCount += 1;
}

- (void)testImageDownloaderRestartIgnoresStaleSessionFailure {
    self.downloadFinishedCount = 0;
    czzImageDownloader *downloader = [czzImageDownloader new];
    downloader.delegate = self;
    downloader.imageURLString = @"https://example.invalid/does-not-exist.png";

    [downloader start];
    NSURLSession *firstSession = [downloader valueForKey:@"session"];
    XCTAssertNotNil(firstSession);

    [downloader start];
    NSURLSession *secondSession = [downloader valueForKey:@"session"];
    XCTAssertNotNil(secondSession);
    XCTAssertNotEqualObjects(firstSession, secondSession);

    NSError *cancelError = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil];
    SEL sel = @selector(URLSession:task:didCompleteWithError:);
    ((void (*)(id, SEL, id, id, id))objc_msgSend)(downloader, sel, firstSession, nil, cancelError);

    XCTAssertEqual(self.downloadFinishedCount, 0,
                   @"stale session completion must not report downloadFinished");
    [downloader stop];
}

#pragma mark - P1: jump alerts

// Home jump uses the same UIAlertController pattern as thread jump, but
// hosting czzHomeViewController in-process currently tears down the test
// runner (full home stack / managers). Cover the alert path via thread jump.

- (void)testThreadJumpAlertPresents {
    czzThread *thread = [czzThread new];
    thread.ID = 1;
    thread.content = [[NSAttributedString alloc] initWithString:@"x"];
    czzThreadViewController *controller = [czzThreadViewController new];
    controller.thread = thread;
    [self host:controller];

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"jumpAction:") withObject:nil];
#pragma clang diagnostic pop
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];

    UIAlertController *alert = [self findAlertController];
    XCTAssertNotNil(alert);
    XCTAssertTrue([alert.title containsString:@"跳页"]);
}

#pragma mark - P2: settings / remaining screens smoke

- (void)testSettingsAndManagersStillRender {
    czzSettingsViewController *settings = [czzSettingsViewController new];
    [self host:settings];
    XCTAssertNotNil(settings.settingsTableView);
    XCTAssertEqual(settings.settingsTableView.numberOfSections, 2);

    [self host:[czzCookieManagerViewController new]];
    [self host:[czzFavouriteManagerViewController new]];
}

@end
