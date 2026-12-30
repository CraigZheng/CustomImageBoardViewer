//
//  VerifyUIConversion.m
//  Smoke tests over the view controllers that were rebuilt in code.
//

#import <XCTest/XCTest.h>
#import "czzMarkerManager.h"
#import "czzHomeViewController.h"
#import "czzThreadViewController.h"
#import "czzSettingsViewController.h"
#import "czzMoreInfoViewController.h"
#import "czzThread.h"
#import "czzForumsViewController.h"

// A table that always returns a cell of an unexpected type, to check that the
// Swift controllers fall back without crashing.
@interface CIVUnexpectedCellTableView : UITableView
@end
@implementation CIVUnexpectedCellTableView
- (__kindof UITableViewCell *)dequeueReusableCellWithIdentifier:(NSString *)identifier forIndexPath:(NSIndexPath *)indexPath {
    return [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];
}
- (__kindof UITableViewCell *)dequeueReusableCellWithIdentifier:(NSString *)identifier {
    return [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];
}
@end

@interface VerifyUIConversion : XCTestCase
@end

@implementation VerifyUIConversion

/// Lays the controller out at phone size and returns its root view.
- (UIView *)layout:(UIViewController *)controller {
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:controller];
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    window.rootViewController = nav;
    [window makeKeyAndVisible];
    [nav.view layoutIfNeeded];
    [controller.view setNeedsLayout];
    [controller.view layoutIfNeeded];
    return controller.view;
}

/// Any view with a zero width or height that is not intentionally collapsed.
- (void)assertNoDegenerateFrames:(UIView *)root labelled:(NSString *)label
                       allowZero:(BOOL)allowZero {
    for (UIView *sub in root.subviews) {
        if (sub.isHidden) { [self assertNoDegenerateFrames:sub labelled:label allowZero:allowZero]; continue; }
        if (allowZero) { continue; }
        if (CGRectGetWidth(sub.frame) == 0 && CGRectGetHeight(sub.frame) == 0) {
            XCTFail(@"%@: %@ has a zero frame", label, NSStringFromClass([sub class]));
        }
        [self assertNoDegenerateFrames:sub labelled:label allowZero:allowZero];
    }
}


- (void)testSettingsControllerRowsBuild {
    czzSettingsViewController *controller = [czzSettingsViewController new];
    [self layout:controller];
    UITableView *table = controller.settingsTableView;
    XCTAssertNotNil(table);
    XCTAssertEqual(table.numberOfSections, 5);
    // Build every row to prove the cell factories never return a blank cell.
    for (NSInteger section = 0; section < table.numberOfSections; section++) {
        for (NSInteger row = 0; row < [table numberOfRowsInSection:section]; row++) {
            NSIndexPath *indexPath = [NSIndexPath indexPathForRow:row inSection:section];
            UITableViewCell *cell = [controller tableView:table cellForRowAtIndexPath:indexPath];
            XCTAssertNotNil(cell, @"row %ld-%ld built no cell", (long)section, (long)row);
            XCTAssertGreaterThan(cell.contentView.subviews.count, 0,
                                 @"row %ld-%ld has no content", (long)section, (long)row);
        }
    }
}

- (void)testMoreInfoControllerLayout {
    czzMoreInfoViewController *controller = [czzMoreInfoViewController new];
    [self layout:controller];
    XCTAssertNotNil(controller.containerScrollView);
    XCTAssertNotNil(controller.coverImageView);
    XCTAssertNotNil(controller.rulesTextView);
    XCTAssertGreaterThan(CGRectGetHeight(controller.containerScrollView.frame), 100);
    XCTAssertNotNil(controller.moreInfoNavItem, @"navigation item must survive");
}

- (void)collectLabelsInView:(UIView *)view into:(NSMutableArray<NSString *> *)strings {
    if ([view isKindOfClass:[UILabel class]]) {
        UILabel *label = (UILabel *)view;
        if (label.text.length) {
            [strings addObject:label.text];
        }
    }
    for (UIView *subview in view.subviews) {
        [self collectLabelsInView:subview into:strings];
    }
}

- (void)testSettingsOmitsRetiredFeedbackRow {
    czzSettingsViewController *controller = [czzSettingsViewController new];
    [self layout:controller];
    UITableView *table = controller.settingsTableView;
    for (NSInteger section = 0; section < table.numberOfSections; section++) {
        for (NSInteger row = 0; row < [table numberOfRowsInSection:section]; row++) {
            NSIndexPath *indexPath = [NSIndexPath indexPathForRow:row inSection:section];
            UITableViewCell *cell = [controller tableView:table cellForRowAtIndexPath:indexPath];
            NSMutableArray<NSString *> *labels = [NSMutableArray new];
            [self collectLabelsInView:cell.contentView into:labels];
            for (NSString *text in labels) {
                XCTAssertFalse([text containsString:@"意见反馈"],
                               @"retired feedback row must not appear in settings");
            }
        }
    }
}

- (void)testCookieDetailOmitsRetiredSpareIsland {
    // Swift classes are registered under their module-qualified runtime name.
    Class detailClass = NSClassFromString(@"CustomImageBoardViewer.CookieDetailTableViewController");
    XCTAssertNotNil(detailClass, @"cookie detail controller must exist");
    UITableViewController *controller = [(UITableViewController *)[detailClass alloc] initWithStyle:UITableViewStylePlain];
    [self layout:controller];
    UITableView *table = controller.tableView;
    XCTAssertGreaterThan(table.numberOfSections, 0);
    for (NSInteger section = 0; section < table.numberOfSections; section++) {
        for (NSInteger row = 0; row < [table numberOfRowsInSection:section]; row++) {
            NSIndexPath *indexPath = [NSIndexPath indexPathForRow:row inSection:section];
            UITableViewCell *cell = [controller tableView:table cellForRowAtIndexPath:indexPath];
            NSMutableArray<NSString *> *labels = [NSMutableArray new];
            [self collectLabelsInView:cell.contentView into:labels];
            for (NSString *text in labels) {
                XCTAssertFalse([text containsString:@"备胎岛"],
                               @"retired spare-island host choice must not appear");
            }
        }
    }
}

- (void)testHomeAndThreadControllersLayout {
    czzHomeViewController *home = [czzHomeViewController new];
    UIView *homeView = [self layout:home];
    XCTAssertNotNil(home.threadTableView);
    XCTAssertGreaterThan(CGRectGetHeight(home.threadTableView.frame), 100);
    XCTAssertLessThanOrEqual(CGRectGetMaxY(home.threadTableView.frame),
                             CGRectGetHeight(homeView.bounds) + 1);

    czzThread *thread = [czzThread new];
    thread.ID = 1;
    thread.content = [[NSAttributedString alloc] initWithString:@"x"];
    czzThreadViewController *threadVC = [czzThreadViewController new];
    threadVC.thread = thread;
    [self layout:threadVC];
    XCTAssertNotNil(threadVC.threadTableView);
    XCTAssertGreaterThan(CGRectGetHeight(threadVC.threadTableView.frame), 100);
}


- (void)testTablesStayInsideTheSafeArea {
    // Every list screen must keep its table clear of the navigation bar and the
    // toolbar; anchoring to rootView.top lets the bar cover the first rows.
    czzSettingsViewController *settings = [czzSettingsViewController new];
    UIView *settingsRoot = [self layout:settings];
    XCTAssertGreaterThanOrEqual(CGRectGetMinY(settings.settingsTableView.frame),
                                settingsRoot.safeAreaInsets.top - 0.5,
                                @"settings table must start below the navigation bar");

    czzHomeViewController *home = [czzHomeViewController new];
    UIView *homeRoot = [self layout:home];
    XCTAssertGreaterThanOrEqual(CGRectGetMinY(home.threadTableView.frame),
                                homeRoot.safeAreaInsets.top - 0.5,
                                @"home table must start below the navigation bar");
}


- (void)testForumPickedNotificationIgnoresEmptyPayload {
    // The handler used to raise when the payload had neither a forum nor a timeline.
    czzHomeViewController *home = [czzHomeViewController new];
    [self layout:home];
    XCTAssertNoThrow([[NSNotificationCenter defaultCenter]
                      postNotificationName:kForumPickedNotification
                      object:nil
                      userInfo:nil],
                     @"an empty payload must be ignored, not raise");
}



- (void)testCookieAndMarkerCellsFallBackWhenDequeuedCellHasWrongType {
    CIVUnexpectedCellTableView *unexpected = [[CIVUnexpectedCellTableView alloc] initWithFrame:CGRectMake(0, 0, 393, 852) style:UITableViewStylePlain];

    Class cookieClass = NSClassFromString(@"CustomImageBoardViewer.CookieDetailTableViewController");
    UITableViewController *cookie = [(UITableViewController *)[cookieClass alloc] initWithStyle:UITableViewStylePlain];
    [cookie loadViewIfNeeded];
    for (NSInteger section = 0; section < 2; section++) {
        NSInteger rows = [cookie tableView:cookie.tableView numberOfRowsInSection:section];
        for (NSInteger row = 0; row < rows; row++) {
            NSIndexPath *ip = [NSIndexPath indexPathForRow:row inSection:section];
            UITableViewCell *normal = [cookie tableView:cookie.tableView cellForRowAtIndexPath:ip];
            UITableViewCell *fallback = [cookie tableView:unexpected cellForRowAtIndexPath:ip];
            XCTAssertNotNil(fallback);
            XCTAssertEqual(fallback.class, normal.class);
            XCTAssertTrue([NSStringFromClass(fallback.class) containsString:@"CIVCookie"]);
        }
    }

    Class markerClass = NSClassFromString(@"CustomImageBoardViewer.AddMarkerViewController");
    XCTAssertNotNil(markerClass);
    UITableViewController *marker = [(UITableViewController *)[markerClass alloc] initWithStyle:UITableViewStylePlain];
    [marker loadViewIfNeeded];
    czzMarkerManager *manager = [czzMarkerManager sharedInstance];
    NSMutableOrderedSet<NSString *> *pending = manager.pendingHighlightUIDs;
    NSMutableOrderedSet<NSString *> *saved = [pending mutableCopy];
    @try {
        [pending insertObject:@"civ-test-fallback" atIndex:0];
        NSIndexPath *ip = [NSIndexPath indexPathForRow:0 inSection:0];
        UITableViewCell *normal = [marker tableView:marker.tableView cellForRowAtIndexPath:ip];
        UITableViewCell *fallback = [marker tableView:unexpected cellForRowAtIndexPath:ip];
        XCTAssertTrue([NSStringFromClass(fallback.class) containsString:@"MarkerRowCell"]);
        XCTAssertEqual(fallback.class, normal.class);
    } @finally {
        [pending removeAllObjects];
        [pending addObjectsFromArray:saved.array];
    }
}



- (void)testBackupAndClearCachePresentVisibleCancelActions {
    czzSettingsViewController *settings = [czzSettingsViewController new];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:settings];
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    window.rootViewController = nav;
    [window makeKeyAndVisible];
    for (NSString *selector in @[@"presentLocalBackupSheet", @"presentClearCacheSheet"]) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        [settings performSelector:NSSelectorFromString(selector)];
#pragma clang diagnostic pop
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.3]];
        UIViewController *presented = settings.presentedViewController;
        XCTAssertTrue([presented isKindOfClass:[UIAlertController class]], @"%@", selector);
        if ([presented isKindOfClass:[UIAlertController class]]) {
            UIAlertController *alert = (UIAlertController *)presented;
            UIAlertAction *cancel = alert.actions.lastObject;
            XCTAssertEqualObjects(cancel.title, @"取消");
            XCTAssertEqual(cancel.style, UIAlertActionStyleCancel);
            XCTAssertTrue(cancel.enabled);
            if (@available(iOS 26.0, *)) {
                XCTAssertEqual(alert.preferredStyle, UIAlertControllerStyleAlert);
            }
            __block BOOL dismissed = NO;
            [settings dismissViewControllerAnimated:NO completion:^{ dismissed = YES; }];
            NSDate *limit = [NSDate dateWithTimeIntervalSinceNow:3];
            NSDate *retry = [NSDate dateWithTimeIntervalSinceNow:1];
            BOOL retried = NO;
            while (!dismissed && limit.timeIntervalSinceNow > 0) {
                [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
                if (!dismissed && !retried && retry.timeIntervalSinceNow <= 0) {
                    retried = YES;
                    if (settings.presentedViewController) {
                        [settings.presentedViewController dismissViewControllerAnimated:NO completion:^{ dismissed = YES; }];
                    } else {
                        dismissed = YES;
                    }
                }
            }
            XCTAssertTrue(dismissed);
        }
    }
    window.hidden = YES;
}



- (void)assertBottomInsetsForController:(UIViewController *)controller table:(UITableView *)table {
    [controller.view setNeedsLayout];
    [controller.view layoutIfNeeded];
    [controller viewDidLayoutSubviews];
    XCTAssertGreaterThanOrEqual(table.contentInset.bottom, 16.0);
    XCTAssertEqualWithAccuracy(table.verticalScrollIndicatorInsets.bottom, table.contentInset.bottom, 0.5);

    // A short list padded with a footer still needs to end above the toolbar.
    table.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, table.bounds.size.width, 2000)];
    [table layoutIfNeeded];
    CGFloat bottom = table.contentSize.height - table.bounds.size.height + table.adjustedContentInset.bottom;
    [table setContentOffset:CGPointMake(0, MAX(-table.adjustedContentInset.top, bottom)) animated:NO];
    CGFloat contentEnd = CGRectGetMinY([table convertRect:table.bounds toView:controller.view])
        + table.contentSize.height - table.contentOffset.y;
    CGFloat safeBottom = CGRectGetMaxY(controller.view.bounds) - controller.view.safeAreaInsets.bottom;
    XCTAssertLessThanOrEqual(contentEnd, safeBottom - 16.0 + 1.0);

    UIEdgeInsets before = table.contentInset;
    [controller viewDidLayoutSubviews];
    XCTAssertTrue(UIEdgeInsetsEqualToEdgeInsets(before, table.contentInset), @"repeated layout must not accumulate insets");
}

- (void)testHomeAndThreadListsKeepLastRowsAboveBottomToolbar {
    czzHomeViewController *home = [czzHomeViewController new];
    [self layout:home];
    UINavigationController *homeNav = home.navigationController;
    homeNav.toolbarHidden = NO;
    [homeNav.view layoutIfNeeded];
    home.additionalSafeAreaInsets = UIEdgeInsetsMake(0, 0, 20, 0);
    [self assertBottomInsetsForController:home table:home.threadTableView];

    czzThread *thread = [czzThread new];
    thread.ID = 1;
    thread.content = [[NSAttributedString alloc] initWithString:@"x"];
    czzThreadViewController *threadVC = [czzThreadViewController new];
    threadVC.thread = thread;
    [self layout:threadVC];
    threadVC.navigationController.toolbarHidden = NO;
    [threadVC.navigationController.view layoutIfNeeded];
    threadVC.additionalSafeAreaInsets = UIEdgeInsetsMake(0, 0, 20, 0);
    [self assertBottomInsetsForController:threadVC table:threadVC.threadTableView];
}

@end
