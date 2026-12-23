#import <XCTest/XCTest.h>
#import "czzThreadViewController.h"
#import "czzThread.h"

@interface VerifyFrames : XCTestCase
@end

@implementation VerifyFrames

- (void)testThreadDetailHasNoFloatingFabOverContent {
    czzThreadViewController *controller = [czzThreadViewController new];
    czzThread *t = [czzThread new];
    t.ID = 1;
    t.content = [[NSAttributedString alloc] initWithString:@"x"];
    controller.thread = t;

    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    window.rootViewController = controller;
    [window makeKeyAndVisible];
    [controller.view layoutIfNeeded];

    XCTAssertNil(controller.onScreenImageManagerViewContainer,
                 @"the image-queue FAB belongs to Home, not thread detail");

    UIButton *download = [controller valueForKey:@"downloadControl"];
    XCTAssertNotNil(download, @"download control should still be available from the toolbar");
    XCTAssertNil(download.superview,
                 @"download control must not float over replies or the load-more footer");

    // Nothing in the thread's own view should be the floating download/image FABs.
    for (UIView *sub in controller.view.subviews) {
        if (![sub isKindOfClass:[UIButton class]]) continue;
        XCTAssertFalse(CGRectGetWidth(sub.frame) == 40 && CGRectGetHeight(sub.frame) == 40,
                       @"the old floating download FAB must not be added to the content view");
    }
}

@end
