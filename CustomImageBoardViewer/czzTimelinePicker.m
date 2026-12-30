//
//  czzTimelinePicker.m
//  CustomImageBoardViewer
//

#import "czzTimelinePicker.h"
#import "czzTimelineManager.h"
#import "czzTimeline.h"
#import "czzBannerNotificationUtil.h"

@implementation czzTimelinePicker

+ (NSString *)titleForTimeline:(czzTimeline *)timeline {
    if (!timeline) {
        return @"时间线";
    }
    NSString *base = [czzTimelineManager displayTitleForTimeline:timeline];
    if (timeline.maxPage > 1) {
        return [NSString stringWithFormat:@"%@ · 最多 %ld 页", base, (long)timeline.maxPage];
    }
    return base;
}

+ (void)presentFromViewController:(UIViewController *)viewController
                 selectionHandler:(void (^)(czzTimeline *))selectionHandler {
    if (!viewController) {
        return;
    }
    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    NSArray<czzTimeline *> *timelines = [manager cachedTimelines];
    if (timelines.count && [manager hasFreshCachedTimelines]) {
        [self showTimelines:timelines fromViewController:viewController selectionHandler:selectionHandler];
        return;
    }
    [czzBannerNotificationUtil displayMessage:@"正在获取时间线列表…" position:BannerNotificationPositionTop];
    [manager fetchTimelineListWithCompletion:^(NSArray<czzTimeline *> *fetched, NSError *error) {
        if (!fetched.count) {
            [czzBannerNotificationUtil displayMessage:error.localizedDescription ?: @"时间线列表获取失败"
                                             position:BannerNotificationPositionTop];
            return;
        }
        [self showTimelines:fetched fromViewController:viewController selectionHandler:selectionHandler];
    }];
}

+ (void)showTimelines:(NSArray<czzTimeline *> *)timelines
   fromViewController:(UIViewController *)viewController
     selectionHandler:(void (^)(czzTimeline *))selectionHandler {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"选择时间线"
                                                                   message:@"部分时间线需要登录并领取饼干后访问。"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    for (czzTimeline *timeline in timelines) {
        NSString *title = [self titleForTimeline:timeline];
        if (timeline.timelineID == manager.selectedTimelineID) {
            title = [NSString stringWithFormat:@"✓ %@", title];
        }
        [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            [manager selectTimelineID:timeline.timelineID];
            if (selectionHandler) {
                selectionHandler(timeline);
            }
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = viewController.view;
    sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(viewController.view.bounds),
                                                                CGRectGetMidY(viewController.view.bounds), 1, 1);
    [viewController presentViewController:sheet animated:YES completion:nil];
}

@end
