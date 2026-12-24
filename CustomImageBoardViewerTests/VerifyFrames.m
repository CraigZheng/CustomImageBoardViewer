#import <XCTest/XCTest.h>
#import "czzThreadViewController.h"
#import "czzThread.h"
#import "czzThreadViewCellHeaderView.h"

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

- (void)testThreadToolbarIncludesImageDownloadManager {
    czzThreadViewController *controller = [czzThreadViewController new];
    czzThread *t = [czzThread new];
    t.ID = 1;
    t.content = [[NSAttributedString alloc] initWithString:@"x"];
    controller.thread = t;

    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    window.rootViewController = controller;
    [window makeKeyAndVisible];
    [controller.view layoutIfNeeded];

    UIBarButtonItem *item = [controller valueForKey:@"imageManagerBarButtonItem"];
    XCTAssertNotNil(item, @"the image download manager toolbar item should exist");
    XCTAssertTrue([controller.toolbarItems containsObject:item],
                  @"the image download manager should be in the thread toolbar");
    XCTAssertTrue(item.image != nil || [item.customView isKindOfClass:[UIButton class]],
                  @"the item renders the compact image-queue icon");
    BOOL customViewHandlesTaps = [item.customView isKindOfClass:[UIButton class]] &&
        [((UIButton *)item.customView).allTargets containsObject:controller];
    BOOL itemHandlesTaps = item.target == controller &&
        [NSStringFromSelector(item.action) isEqualToString:@"imageManagerAction:"];
    XCTAssertTrue(customViewHandlesTaps || itemHandlesTaps,
                  @"the image manager item should target the thread controller");
}

@end
