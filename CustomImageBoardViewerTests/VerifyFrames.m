#import <XCTest/XCTest.h>
#import "czzThreadViewController.h"
#import "czzThread.h"
#import "czzThreadViewCellHeaderView.h"
#import "czzSettingsCentre.h"

@interface VerifyFrames : XCTestCase
@end

@implementation VerifyFrames

- (void)collectLabelsInView:(UIView *)view into:(NSMutableArray<UILabel *> *)labels {
    if ([view isKindOfClass:[UILabel class]]) {
        [labels addObject:(UILabel *)view];
    }
    for (UIView *subview in view.subviews) {
        [self collectLabelsInView:subview into:labels];
    }
}

- (void)testPOHeaderAlignmentIsConsistentAcrossCells {
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:1700000000];
    NSDateFormatter *formatter = [NSDateFormatter new];
    formatter.dateFormat = @"dd/MM/yyyy, HH:mm";
    NSString *dateText = [formatter stringFromDate:date];

    for (NSString *number in @[@"69983741", @"69983768", @"69983822"]) {
        czzThreadViewCellHeaderView *header = [[czzThreadViewCellHeaderView alloc] initWithFrame:CGRectZero];
        czzThread *thread = [czzThread new];
        thread.ID = number.integerValue;
        thread.UID = @"xNKf5nS";
        thread.postDateTime = date;
        header.parentUID = thread.UID;
        header.thread = thread;

        CGSize fitting = [header systemLayoutSizeFittingSize:CGSizeMake(394, 0)
                              withHorizontalFittingPriority:UILayoutPriorityRequired
                                    verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
        header.frame = CGRectMake(0, 0, 394, ceil(fitting.height));
        [header setNeedsLayout];
        [header layoutIfNeeded];

        NSMutableArray<UILabel *> *labels = [NSMutableArray new];
        [self collectLabelsInView:header into:labels];
        UILabel *idLabel = nil, *poBadge = nil, *posterLabel = nil, *dateLabel = nil;
        for (UILabel *label in labels) {
            if ([label.text isEqualToString:number]) idLabel = label;
            else if ([label.text isEqualToString:@"PO"]) poBadge = label;
            else if ([label.text isEqualToString:thread.UID]) posterLabel = label;
            else if ([label.text isEqualToString:dateText]) dateLabel = label;
        }
        XCTAssertNotNil(idLabel);
        XCTAssertNotNil(poBadge);
        XCTAssertNotNil(posterLabel);
        XCTAssertNotNil(dateLabel);
        XCTAssertFalse(poBadge.hidden, @"PO badge should be visible for the OP's cells");

        CGRect idRect = [idLabel convertRect:idLabel.bounds toView:header];
        CGRect poRect = [poBadge convertRect:poBadge.bounds toView:header];
        CGRect posterRect = [posterLabel convertRect:posterLabel.bounds toView:header];
        CGRect dateRect = [dateLabel convertRect:dateLabel.bounds toView:header];
        CGFloat poGap = CGRectGetMinX(poRect) - CGRectGetMaxX(idRect);
        XCTAssertLessThan(poGap, 20.0, @"PO badge drifts away from the post number on cell %@", number);
        XCTAssertGreaterThanOrEqual(CGRectGetMinX(dateRect) - CGRectGetMaxX(posterRect), 7.5);
        XCTAssertEqualWithAccuracy(CGRectGetMaxX(dateRect), CGRectGetWidth(header.bounds) - 16, 1.0);
    }
}

- (void)testThreadDownloadStaysInToolbarNotFloatingOverContent {
    czzThreadViewController *controller = [czzThreadViewController new];
    czzThread *t = [czzThread new];
    t.ID = 1;
    t.content = [[NSAttributedString alloc] initWithString:@"x"];
    controller.thread = t;

    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    window.rootViewController = controller;
    [window makeKeyAndVisible];
    [controller.view layoutIfNeeded];

    XCTAssertNotNil(controller.onScreenImageManagerViewContainer,
                    @"the image-queue FAB container should exist on thread detail");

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

- (void)testThreadImageManagerFloatsAboveToolbarAndRespectsToggle {
    czzSettingsCentre *settings = [czzSettingsCentre sharedInstance];
    BOOL originalValue = settings.shouldShowImageManagerButton;
    settings.shouldShowImageManagerButton = YES;

    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:[UIViewController new]];
    nav.toolbarHidden = NO;
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    window.rootViewController = nav;
    [window makeKeyAndVisible];
    [nav.view layoutIfNeeded];

    czzThread *t = [czzThread new];
    t.ID = 1;
    t.content = [[NSAttributedString alloc] initWithString:@"x"];
    czzThreadViewController *controller = [czzThreadViewController new];
    controller.thread = t;
    [nav pushViewController:controller animated:NO];
    [controller beginAppearanceTransition:YES animated:NO];
    [controller endAppearanceTransition];
    nav.toolbarHidden = NO;
    [nav.view setNeedsLayout];
    [nav.view layoutIfNeeded];
    [controller.view layoutIfNeeded];

    BOOL hasImageManagerToolbarItem = NO;
    for (UIBarButtonItem *item in controller.toolbarItems) {
        if ([NSStringFromSelector(item.action) isEqualToString:@"imageManagerAction:"] ||
            [item.customView.accessibilityLabel isEqualToString:@"图片下载管理器"]) {
            hasImageManagerToolbarItem = YES;
        }
    }
    XCTAssertFalse(hasImageManagerToolbarItem, @"the image manager should no longer be a toolbar item");

    UIView *container = controller.onScreenImageManagerViewContainer;
    XCTAssertNotNil(container, @"the image download manager FAB container should exist");
    XCTAssertFalse(container.hidden, @"the FAB should show when the setting is on");
    BOOL hasOnScreenController = NO;
    for (UIViewController *child in controller.childViewControllers) {
        if ([NSStringFromClass(child.class) containsString:@"OnScreenImageManager"]) {
            hasOnScreenController = YES;
        }
    }
    XCTAssertTrue(hasOnScreenController, @"the Home-style on-screen image manager should be embedded");

    CGRect containerRect = [container convertRect:container.bounds toView:controller.view];
    CGRect safeArea = controller.view.safeAreaLayoutGuide.layoutFrame;
    XCTAssertLessThanOrEqual(CGRectGetMaxY(containerRect), CGRectGetMaxY(safeArea) + 0.5,
                             @"the FAB should sit above the toolbar/safe-area bottom, not overlap it");
    XCTAssertEqualWithAccuracy(CGRectGetWidth(containerRect), 60, 0.5);
    XCTAssertEqualWithAccuracy(CGRectGetHeight(containerRect), 60, 0.5);
    XCTAssertEqualWithAccuracy(CGRectGetMaxX(containerRect), CGRectGetMaxX(safeArea) - 8, 0.5,
                               @"the FAB container should be inset 8pt from the trailing edge like Home");
    BOOL foundFAB = NO;
    for (UIView *subview in container.subviews) {
        for (UIView *nested in subview.subviews) {
            if (fabs(CGRectGetWidth(nested.bounds) - 52) < 0.5 &&
                fabs(CGRectGetHeight(nested.bounds) - 52) < 0.5) {
                foundFAB = YES;
                CGRect buttonRect = [nested convertRect:nested.bounds toView:controller.view];
                XCTAssertLessThanOrEqual(CGRectGetMaxX(buttonRect), CGRectGetMaxX(safeArea) - 12,
                                         @"the circular FAB must not be clipped at the right edge");
            }
        }
    }
    XCTAssertTrue(foundFAB, @"the 52pt circular FAB should be laid out inside its container");

    settings.shouldShowImageManagerButton = NO;
    [[NSNotificationCenter defaultCenter] postNotificationName:settingsChangedNotification object:nil];
    XCTAssertTrue(container.hidden, @"turning the setting off should hide the FAB");
    settings.shouldShowImageManagerButton = YES;
    [[NSNotificationCenter defaultCenter] postNotificationName:settingsChangedNotification object:nil];
    XCTAssertFalse(container.hidden, @"turning the setting back on should show the FAB");

    settings.shouldShowImageManagerButton = originalValue;
}

- (void)testThreadToolbarDoesNotContainImageManager {
    czzThreadViewController *controller = [czzThreadViewController new];
    czzThread *t = [czzThread new];
    t.ID = 1;
    t.content = [[NSAttributedString alloc] initWithString:@"x"];
    controller.thread = t;

    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    window.rootViewController = controller;
    [window makeKeyAndVisible];
    [controller.view layoutIfNeeded];

    BOOL hasImageManagerToolbarItem = NO;
    for (UIBarButtonItem *item in controller.toolbarItems) {
        if ([NSStringFromSelector(item.action) isEqualToString:@"imageManagerAction:"] ||
            [item.customView.accessibilityLabel isEqualToString:@"图片下载管理器"]) {
            hasImageManagerToolbarItem = YES;
        }
    }
    XCTAssertFalse(hasImageManagerToolbarItem,
                   @"the image manager lives in the floating container, not the toolbar");
}

@end
