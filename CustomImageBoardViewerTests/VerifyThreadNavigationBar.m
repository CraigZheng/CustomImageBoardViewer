//
//  VerifyThreadNavigationBar.m
//  A pushed thread view must keep the system back button; assigning a leading bar
//  button item would replace it.
//

#import <XCTest/XCTest.h>
#import <objc/message.h>
#import "czzThreadViewController.h"
#import "czzHomeViewController.h"
#import "czzThread.h"
#import "CustomImageBoardViewer-Swift.h"

@interface VerifyThreadNavigationBar : XCTestCase
@end

@implementation VerifyThreadNavigationBar

- (czzThreadViewController *)pushedThreadController {
    czzHomeViewController *home = [czzHomeViewController new];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:home];
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    window.rootViewController = nav;
    [window makeKeyAndVisible];
    [nav.view layoutIfNeeded];

    czzThread *thread = [czzThread new];
    thread.ID = 1;
    thread.content = [[NSAttributedString alloc] initWithString:@"x"];
    czzThreadViewController *threadVC = [czzThreadViewController new];
    threadVC.thread = thread;
    [nav pushViewController:threadVC animated:NO];
    [nav.view layoutIfNeeded];
    return threadVC;
}

- (void)testThreadViewKeepsItsBackButton {
    czzThreadViewController *controller = [self pushedThreadController];

    XCTAssertNil(controller.navigationItem.leftBarButtonItem,
                 @"a leading bar button item replaces the system back button");
    XCTAssertNil(controller.navigationItem.leftBarButtonItems,
                 @"leading bar button items replace the system back button");
    XCTAssertFalse(controller.navigationItem.hidesBackButton,
                   @"the back button must not be hidden");
    XCTAssertGreaterThan(controller.navigationController.viewControllers.count, 1,
                         @"the thread view should be pushed, not presented");
    NSLog(@"NAVBAR left=%@ right=%@ items=%lu",
          controller.navigationItem.leftBarButtonItem,
          controller.navigationItem.rightBarButtonItem,
          (unsigned long)controller.navigationController.viewControllers.count);
}

- (void)testAdvanceButtonCarriesThePageNumber {
    czzThreadViewController *controller = [self pushedThreadController];
    UIBarButtonItem *advance = controller.jumpBarButtonItem;
    XCTAssertNotNil(advance, @"the advance button exists");
    XCTAssertNotNil(advance.customView, @"advance shows the page number in a round button");
    XCTAssertTrue([advance.customView isKindOfClass:[UIButton class]],
                  @"advance button hosts a UIButton so it can show a number");
    XCTAssertEqual(controller.toolbarItems.count, 1u,
                   @"all toolbar controls share one grouped bar item so none can be clipped");
    UIBarButtonItem *group = controller.toolbarItems.firstObject;
    XCTAssertTrue([group.customView isKindOfClass:[UIStackView class]],
                  @"the grouped item hosts a horizontal stack of controls");
    UIStackView *stack = (UIStackView *)group.customView;
    XCTAssertTrue([stack.arrangedSubviews containsObject:advance.customView],
                  @"advance with the page number belongs in the toolbar group");
}

- (void)assertDownloadToolbarFitsWidth:(CGFloat)width {
    czzThread *thread = [czzThread new];
    thread.ID = 1;
    thread.content = [[NSAttributedString alloc] initWithString:@"x"];
    czzThreadViewController *controller = [czzThreadViewController new];
    controller.thread = thread;

    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:[UIViewController new]];
    nav.toolbarHidden = NO;
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, width, 852)];
    window.rootViewController = nav;
    [window makeKeyAndVisible];
    [nav pushViewController:controller animated:NO];
    [controller loadViewIfNeeded];
    ((void (*)(id, SEL, BOOL))objc_msgSend)(controller,
                                           NSSelectorFromString(@"applyDownloadItemVisibility:"),
                                           YES);
    CIVPageButton *pageButton = (CIVPageButton *)[controller valueForKey:@"pageNumberButton"];
    [pageButton setTitleText:@"12 / 50"];
    [controller beginAppearanceTransition:YES animated:NO];
    [controller endAppearanceTransition];
    nav.toolbarHidden = NO;
    [controller.view setNeedsLayout];
    [controller.view layoutIfNeeded];
    [nav.view setNeedsLayout];
    [nav.view layoutIfNeeded];
    [nav.toolbar layoutIfNeeded];
    [window layoutIfNeeded];
    [controller.view layoutIfNeeded];

    XCTAssertEqual(nav.toolbarItems.count, 1u, @"toolbar should host one grouped item");
    UIBarButtonItem *group = nav.toolbarItems.firstObject;
    XCTAssertTrue([group.customView isKindOfClass:[UIStackView class]]);
    UIStackView *stack = (UIStackView *)group.customView;
    XCTAssertEqual(stack.arrangedSubviews.count, 6u,
                   @"reply, star, subscribe, share, download and page jump should all be present");
    CGFloat previousMaxX = -1;
    for (UIView *view in stack.arrangedSubviews) {
        CGRect rect = [view convertRect:view.bounds toView:window];
        NSLog(@"TOOLBAR_GROUP width=%.1f frame=%@ item=%@", width, NSStringFromCGRect(rect), view.accessibilityLabel);
        XCTAssertFalse(view.hidden, @"%@ must stay visible", view.accessibilityLabel);
        XCTAssertGreaterThanOrEqual(rect.size.width, 43.99, @"%@ is compressed", view.accessibilityLabel);
        XCTAssertGreaterThanOrEqual(rect.size.height, 43.99, @"%@ is too short to tap", view.accessibilityLabel);
        XCTAssertGreaterThanOrEqual(rect.origin.x, -0.5, @"%@ is clipped on the left", view.accessibilityLabel);
        XCTAssertLessThanOrEqual(CGRectGetMaxX(rect), width + 0.5,
                                 @"%@ is clipped on the right", view.accessibilityLabel);
        XCTAssertGreaterThanOrEqual(rect.origin.x, previousMaxX - 0.5,
                                    @"%@ overlaps the previous toolbar button", view.accessibilityLabel);
        previousMaxX = CGRectGetMaxX(rect);
    }
}

- (void)testToolbarKeepsEveryButtonVisibleWhenDownloadActionIsShown {
    [self assertDownloadToolbarFitsWidth:393];
    [self assertDownloadToolbarFitsWidth:375];
    [self assertDownloadToolbarFitsWidth:320];
}

@end
