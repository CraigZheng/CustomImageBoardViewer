#import <XCTest/XCTest.h>
#import <objc/message.h>
#import "czzThreadViewController.h"
#import "czzThread.h"

@interface VerifyDownloadButton : XCTestCase
@end

@implementation VerifyDownloadButton

// The one-tap download action lives in the thread toolbar (not floating over
// replies), and must still carry an icon and target when the toolbar shows it.
- (void)testMassiveDownloadButtonIsReachable {
    czzThread *thread = [czzThread new];
    thread.ID = 1;
    thread.content = [[NSAttributedString alloc] initWithString:@"x"];

    czzThreadViewController *controller = [czzThreadViewController new];
    controller.thread = thread;
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    window.rootViewController = controller;
    [window makeKeyAndVisible];
    [controller.view layoutIfNeeded];

    UIButton *downloadButton = [controller valueForKey:@"downloadControl"];
    UIBarButtonItem *downloadItem = [controller valueForKey:@"downloadBarButtonItem"];

    XCTAssertNotNil(downloadButton, @"massive download button should be in the view hierarchy");
    XCTAssertNotNil(downloadItem, @"download toolbar item should exist");
    XCTAssertNil(downloadButton.superview,
                 @"download control must not float over thread content before it is shown in the toolbar");
    XCTAssertFalse(downloadButton.isHidden, @"button must not be permanently hidden");
    XCTAssertNotNil(downloadButton.imageView.image, @"download icon must be set");
    XCTAssertTrue([downloadButton.allTargets containsObject:controller],
                  @"button must target the controller's massiveDownloadAction:");

    ((void (*)(id, SEL, BOOL))objc_msgSend)(controller,
                                           NSSelectorFromString(@"applyDownloadItemVisibility:"),
                                           YES);
    XCTAssertTrue([controller.toolbarItems containsObject:downloadItem],
                  @"showing the download action should add it to the toolbar");

    ((void (*)(id, SEL, BOOL))objc_msgSend)(controller,
                                           NSSelectorFromString(@"applyDownloadItemVisibility:"),
                                           NO);
    XCTAssertFalse([controller.toolbarItems containsObject:downloadItem],
                   @"hiding the download action should remove it from the toolbar");
}

@end
