//
//  czzTimelineTests.m
//  CustomImageBoardViewerTests
//

#import <XCTest/XCTest.h>
#import "czzTimeline.h"
#import "czzTimelineManager.h"
#import "czzTimelinePicker.h"
#import "czzSettingsCentre.h"
#import "czzHomeViewManager.h"
#import "czzForumsViewController.h"
#import "czzTimelineSettingsViewController.h"
#import "czzSettingsViewController.h"
#import "czzThread.h"
#import "czzAPIClient.h"

@interface CZAPIMockURLProtocol : NSURLProtocol
+ (void)setHandler:(NSData *(^)(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay))handler;
+ (void)reset;
@end

@interface czzTimelineTests : XCTestCase
@property (nonatomic, strong) NSArray<czzTimeline *> *savedTimelines;
@property (nonatomic, assign) NSInteger savedSelectedTimelineID;
@property (nonatomic, assign) NSTimeInterval savedCachedTimelinesTimestamp;
@property (nonatomic, copy) id savedDefaultsSelectedTimelineID;
@property (nonatomic, copy) id savedDefaultsCachedTimelines;
@property (nonatomic, copy) id savedDefaultsCachedTimelinesTimestamp;
@property (nonatomic, copy) NSString *savedTimelineURL;
@property (nonatomic, strong) UIWindow *testWindow;
@end

@implementation czzTimelineTests

- (void)setUp {
    [super setUp];
    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    self.savedTimelines = [manager valueForKey:@"mutableTimelines"];
    self.savedSelectedTimelineID = manager.selectedTimelineID;
    self.savedCachedTimelinesTimestamp = [(NSNumber *)[manager valueForKey:@"cachedTimelinesTimestamp"] doubleValue];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    self.savedDefaultsSelectedTimelineID = [defaults objectForKey:@"czzSelectedTimelineID"];
    self.savedDefaultsCachedTimelines = [defaults objectForKey:@"czzCachedTimelines.v1"];
    self.savedDefaultsCachedTimelinesTimestamp = [defaults objectForKey:@"czzCachedTimelinesTimestamp"];
    self.savedTimelineURL = settingCentre.timeline_url;
}

- (void)tearDown {
    if (self.testWindow) {
        self.testWindow.hidden = YES;
        self.testWindow.rootViewController = nil;
        self.testWindow = nil;
    }
    settingCentre.timeline_url = self.savedTimelineURL;
    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    [manager setValue:self.savedTimelines forKey:@"mutableTimelines"];
    [manager setValue:@(self.savedCachedTimelinesTimestamp) forKey:@"cachedTimelinesTimestamp"];
    [manager setValue:@(self.savedSelectedTimelineID) forKey:@"mutableSelectedTimelineID"];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    void (^restore)(NSString *, id) = ^(NSString *key, id value) {
        if (value) {
            [defaults setObject:value forKey:key];
        } else {
            [defaults removeObjectForKey:key];
        }
    };
    restore(@"czzSelectedTimelineID", self.savedDefaultsSelectedTimelineID);
    restore(@"czzCachedTimelines.v1", self.savedDefaultsCachedTimelines);
    restore(@"czzCachedTimelinesTimestamp", self.savedDefaultsCachedTimelinesTimestamp);
    if (!self.savedDefaultsSelectedTimelineID) {
        [defaults removeObjectForKey:@"czzSelectedTimelineID"];
    }
    [defaults synchronize];
    [super tearDown];
}

- (NSData *)fixtureNamed:(NSString *)name {
    NSString *path = [[NSBundle bundleForClass:self.class] pathForResource:name
                                                                    ofType:@"json"
                                                               inDirectory:@"api-fixtures/responses"];
    XCTAssertNotNil(path, @"missing fixture %@", name);
    return [NSData dataWithContentsOfFile:path];
}

- (void)testParsesTimelineListFixture {
    NSError *error = nil;
    NSArray<czzTimeline *> *timelines = [czzTimelineManager timelinesFromData:[self fixtureNamed:@"nmbxd1-getTimelineList"]
                                                                         error:&error];
    XCTAssertNil(error);
    XCTAssertEqual(timelines.count, 7u);
    XCTAssertEqual(timelines.firstObject.timelineID, 1);
    XCTAssertEqualObjects(timelines.firstObject.displayName, @"综合线");
    XCTAssertEqualObjects(timelines.firstObject.notice, @"不包含部分特殊版块");
    XCTAssertEqual(timelines.firstObject.maxPage, 20);

    czzTimeline *creative = timelines[1];
    XCTAssertEqual(creative.timelineID, 2);
    XCTAssertEqualObjects(creative.name, @"创作线");
    XCTAssertEqualObjects(creative.displayName, @"创作线");
    XCTAssertEqual(creative.maxPage, 30);
    XCTAssertEqualObjects(creative.notice, @"");
}

- (void)testTimelineErrorEnvelope {
    NSError *error = nil;
    NSArray *timelines = [czzTimelineManager timelinesFromData:[self fixtureNamed:@"nmbxd1-timeline-line7-login-gate"]
                                                         error:&error];
    XCTAssertNil(timelines);
    XCTAssertNotNil(error);
    XCTAssertEqualObjects(error.localizedDescription, @"必须登入领取饼干后才可以访问");
}

- (void)testLoginGatingAndDisplayTitles {
    XCTAssertFalse([czzTimelineManager requiresLoginForTimelineID:1]);
    XCTAssertFalse([czzTimelineManager requiresLoginForTimelineID:3]);
    for (NSNumber *timelineID in @[@2, @4, @5, @6, @7]) {
        XCTAssertTrue([czzTimelineManager requiresLoginForTimelineID:timelineID.integerValue]);
    }
    czzTimeline *timeline = [[czzTimeline alloc] initWithJSONDictionary:@{@"id": @7, @"name": @"生活线", @"display_name": @"生活线", @"max_page": @20}];
    XCTAssertTrue([[czzTimelineManager displayTitleForTimeline:timeline] containsString:@"需登录"]);
    XCTAssertTrue([[czzTimelinePicker titleForTimeline:timeline] containsString:@"最多 20 页"]);
}

- (void)testTimelineURLUsesQueryIDAndPage {
    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    NSString *urlString = [manager timelineURLStringForID:2 page:3];
    NSURLComponents *components = [NSURLComponents componentsWithString:urlString];
    XCTAssertEqualObjects(components.host, @"www.nmbxd1.com");
    XCTAssertEqualObjects(components.path, @"/Api/timeline");
    NSDictionary *items = [NSDictionary dictionaryWithObjects:[components.queryItems valueForKey:@"value"]
                                                     forKeys:[components.queryItems valueForKey:@"name"]];
    XCTAssertEqualObjects(items[@"id"], @"2");
    XCTAssertEqualObjects(items[@"page"], @"3");
}

- (void)testSelectedTimelinePersistsAndFallsBack {
    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    NSInteger original = manager.selectedTimelineID;
    [manager selectTimelineID:3];
    XCTAssertEqual(manager.selectedTimelineID, 3);
    XCTAssertNotNil(manager.selectedTimeline);
    [manager selectTimelineID:original];
    XCTAssertEqual(manager.selectedTimelineID, original);
    XCTAssertNotNil(manager.selectedTimeline);
}

- (void)testTimelineCacheHasTTLAndExpires {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    id savedTimelines = [defaults objectForKey:@"czzCachedTimelines.v1"];
    id savedTimestamp = [defaults objectForKey:@"czzCachedTimelinesTimestamp"];
    [defaults setObject:@[@{
        @"id": @1, @"name": @"综合线", @"display_name": @"综合线",
        @"notice": @"测试公告", @"max_page": @20
    }] forKey:@"czzCachedTimelines.v1"];
    [defaults setDouble:[[NSDate date] timeIntervalSince1970] forKey:@"czzCachedTimelinesTimestamp"];
    [defaults synchronize];

    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    [manager reload];
    XCTAssertTrue([manager hasFreshCachedTimelines]);
    [defaults setDouble:[[NSDate date] timeIntervalSince1970] - [czzTimelineManager timelineListCacheTTL] - 1
                 forKey:@"czzCachedTimelinesTimestamp"];
    [defaults synchronize];
    [manager reload];
    XCTAssertFalse([manager hasFreshCachedTimelines],
                   @"stale timeline cache must trigger a refresh");

    if (savedTimelines) {
        [defaults setObject:savedTimelines forKey:@"czzCachedTimelines.v1"];
    } else {
        [defaults removeObjectForKey:@"czzCachedTimelines.v1"];
    }
    if (savedTimestamp) {
        [defaults setObject:savedTimestamp forKey:@"czzCachedTimelinesTimestamp"];
    } else {
        [defaults removeObjectForKey:@"czzCachedTimelinesTimestamp"];
    }
    [defaults synchronize];
    [manager reload];
}

- (void)testHomeViewManagerFiltersTimelineThreadsBySourceForum {
    Class pageClass = NSClassFromString(@"CustomImageBoardViewer.ContentPage")
        ?: NSClassFromString(@"ContentPage");
    XCTAssertNotNil(pageClass);
    id page = [[pageClass alloc] init];
    NSMutableArray<czzThread *> *threads = [NSMutableArray new];
    for (NSNumber *fidNumber in @[@4, @17, @4]) {
        czzThread *thread = [czzThread new];
        thread.ID = 1000 + threads.count;
        thread.fid = fidNumber.integerValue;
        [threads addObject:thread];
    }
    [page setValue:threads forKey:@"threads"];
    [page setValue:@1 forKey:@"pageNumber"];
    czzHomeViewManager *manager = [[czzHomeViewManager alloc] init];
    manager.isShowingLatestResponse = YES;
    [manager setValue:page forKey:@"latestResponses"];
    XCTAssertEqual(manager.threads.count, 1u);
    id firstPage = manager.threads.firstObject;
    NSArray<czzThread *> *pageThreads = [firstPage valueForKey:@"threads"];
    XCTAssertEqual(pageThreads.count, 3u);

    manager.timelineSourceForumFilterID = 4;
    firstPage = manager.threads.firstObject;
    pageThreads = [firstPage valueForKey:@"threads"];
    XCTAssertEqual(pageThreads.count, 2u);
    for (czzThread *thread in pageThreads) {
        XCTAssertEqual(thread.fid, 4);
    }
    manager.timelineSourceForumFilterID = 17;
    firstPage = manager.threads.firstObject;
    pageThreads = [firstPage valueForKey:@"threads"];
    XCTAssertEqual(pageThreads.count, 1u);
    XCTAssertEqual(pageThreads.firstObject.fid, 17);
    manager.timelineSourceForumFilterID = 0;
    firstPage = manager.threads.firstObject;
    pageThreads = [firstPage valueForKey:@"threads"];
    XCTAssertEqual(pageThreads.count, 3u);
}

- (id)pageWithFIDs:(NSArray<NSNumber *> *)fids {
    Class pageClass = NSClassFromString(@"CustomImageBoardViewer.ContentPage")
        ?: NSClassFromString(@"ContentPage");
    XCTAssertNotNil(pageClass);
    id page = [[pageClass alloc] init];
    NSMutableArray<czzThread *> *threads = [NSMutableArray new];
    for (NSNumber *fidNumber in fids) {
        czzThread *thread = [czzThread new];
        thread.ID = 1000 + threads.count;
        thread.fid = fidNumber.integerValue;
        [threads addObject:thread];
    }
    [page setValue:threads forKey:@"threads"];
    [page setValue:@1 forKey:@"pageNumber"];
    return page;
}

- (void)collectVisibleLabelTexts:(UIView *)view into:(NSMutableArray<NSString *> *)texts {
    if (view.isHidden) {
        return;
    }
    if ([view isKindOfClass:[UILabel class]] && ((UILabel *)view).text.length) {
        [texts addObject:((UILabel *)view).text];
    }
    for (UIView *subview in view.subviews) {
        [self collectVisibleLabelTexts:subview into:texts];
    }
}

- (NSIndexPath *)indexPathOfRowTitled:(NSString *)title
                              inTable:(UITableView *)tableView
                            dataSource:(id<UITableViewDataSource>)dataSource {
    for (NSInteger section = 0; section < [dataSource numberOfSectionsInTableView:tableView]; section++) {
        for (NSInteger row = 0; row < [dataSource tableView:tableView numberOfRowsInSection:section]; row++) {
            NSIndexPath *indexPath = [NSIndexPath indexPathForRow:row inSection:section];
            UITableViewCell *cell = [dataSource tableView:tableView cellForRowAtIndexPath:indexPath];
            NSMutableArray<NSString *> *texts = [NSMutableArray new];
            [self collectVisibleLabelTexts:cell.contentView into:texts];
            if ([texts containsObject:title]) {
                return indexPath;
            }
        }
    }
    return nil;
}

- (void)testMenuEntryPushesTimelineSettingsPage {
    NSString *savedTimelineURL = settingCentre.timeline_url;
    settingCentre.timeline_url = @"https://www.nmbxd1.com/Api/timeline";

    czzForumsViewController *forums = [[czzForumsViewController alloc] initWithStyle:UITableViewStylePlain];
    // Avoid starting a forum-list download while exercising the menu.
    [forums setValue:[NSDate date] forKey:@"lastUpdateTime"];
    [forums loadViewIfNeeded];
    UINavigationController *navigationController = [[UINavigationController alloc] initWithRootViewController:forums];

    NSIndexPath *settingsPath = [self indexPathOfRowTitled:@"时间线公告与筛选"
                                                  inTable:forums.tableView
                                                dataSource:forums];
    XCTAssertNotNil(settingsPath, @"menu must expose the timeline notice/filter entry");
    XCTAssertGreaterThan(settingsPath.row, 0, @"entry should sit directly below the timeline row");
    NSIndexPath *previousPath = [NSIndexPath indexPathForRow:settingsPath.row - 1 inSection:settingsPath.section];
    UITableViewCell *previousCell = [forums tableView:forums.tableView cellForRowAtIndexPath:previousPath];
    NSMutableArray<NSString *> *previousTexts = [NSMutableArray new];
    [self collectVisibleLabelTexts:previousCell.contentView into:previousTexts];
    XCTAssertTrue([[previousTexts componentsJoinedByString:@"|"] containsString:@"时间线"]);

    XCTAssertNotNil(forums.navigationItem.backBarButtonItem);
    XCTAssertEqualObjects(forums.navigationItem.backBarButtonItem.title, @"返回");

    [forums tableView:forums.tableView didSelectRowAtIndexPath:settingsPath];
    XCTAssertTrue([navigationController.topViewController isKindOfClass:[czzTimelineSettingsViewController class]]);
    czzTimelineSettingsViewController *settings = (czzTimelineSettingsViewController *)navigationController.topViewController;
    [settings loadViewIfNeeded];
    [settings viewWillAppear:NO];
    XCTAssertFalse(navigationController.navigationBarHidden, @"pushed page must show its navigation bar and back button");

    [navigationController popViewControllerAnimated:NO];
    XCTAssertEqual(navigationController.topViewController, forums);
    settingCentre.timeline_url = savedTimelineURL;
}

- (void)testTimelineSettingsDisplaysFullNoticeAndEmptyState {
    czzTimelineManager *timelineManager = [czzTimelineManager sharedManager];
    czzTimeline *timeline = [[czzTimeline alloc] initWithJSONDictionary:@{
        @"id": @1, @"name": @"综合线", @"display_name": @"综合线",
        @"notice": @"第一行公告\n第二行公告", @"max_page": @20
    }];
    [timelineManager setValue:@[timeline] forKey:@"mutableTimelines"];
    [timelineManager selectTimelineID:1];

    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    homeManager.isShowingLatestResponse = YES;
    homeManager.latestResponses = [self pageWithFIDs:@[@4]];
    czzTimelineSettingsViewController *controller = [czzTimelineSettingsViewController new];
    controller.homeViewManager = homeManager;
    [controller loadViewIfNeeded];

    NSIndexPath *noticePath = [NSIndexPath indexPathForRow:0 inSection:0];
    UITableViewCell *noticeCell = [controller tableView:controller.tableView cellForRowAtIndexPath:noticePath];
    NSMutableArray<NSString *> *noticeTexts = [NSMutableArray new];
    [self collectVisibleLabelTexts:noticeCell.contentView into:noticeTexts];
    XCTAssertTrue([noticeTexts containsObject:@"第一行公告\n第二行公告"], @"full notice must be shown");

    timeline.notice = @"";
    [controller reloadContent];
    noticeCell = [controller tableView:controller.tableView cellForRowAtIndexPath:noticePath];
    noticeTexts = [NSMutableArray new];
    [self collectVisibleLabelTexts:noticeCell.contentView into:noticeTexts];
    XCTAssertTrue([noticeTexts containsObject:@"当前时间线暂无公告。"], @"empty state must be explicit");
}

- (void)testTimelineSettingsFiltersLoadedTimelineBySourceForum {
    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    homeManager.isShowingLatestResponse = YES;
    homeManager.latestResponses = [self pageWithFIDs:@[@4, @17, @4]];
    czzTimelineSettingsViewController *controller = [czzTimelineSettingsViewController new];
    controller.homeViewManager = homeManager;
    [controller loadViewIfNeeded];

    NSDictionary<NSNumber *, NSString *> *sources = [controller sourceForumNames];
    XCTAssertEqual(sources.count, 2u);
    XCTAssertNotNil(sources[@4]);
    XCTAssertNotNil(sources[@17]);
    XCTAssertEqual([controller sortedSourceForumIDs].count, 2u);

    NSIndexPath *forumPath = [self indexPathOfRowTitled:sources[@4]
                                                inTable:controller.tableView
                                              dataSource:controller];
    XCTAssertNotNil(forumPath);
    [controller tableView:controller.tableView didSelectRowAtIndexPath:forumPath];
    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 4);
    id firstPage = homeManager.threads.firstObject;
    NSArray<czzThread *> *filteredThreads = [[firstPage valueForKey:@"threads"] copy];
    XCTAssertEqual(filteredThreads.count, 2u);
    for (czzThread *thread in filteredThreads) {
        XCTAssertEqual(thread.fid, 4);
    }
    XCTAssertEqual([controller sourceForumNames].count, 2u,
                   @"source choices must come from the unfiltered loaded timeline");

    NSIndexPath *selectedPath = [self indexPathOfRowTitled:sources[@4]
                                                  inTable:controller.tableView
                                                dataSource:controller];
    XCTAssertNotNil(selectedPath);
    UITableViewCell *selectedCell = [controller tableView:controller.tableView cellForRowAtIndexPath:selectedPath];
    XCTAssertTrue((selectedCell.accessibilityTraits & UIAccessibilityTraitSelected) != 0);
    XCTAssertTrue([selectedCell.accessibilityLabel containsString:@"已选中"]);

    NSIndexPath *allPath = [self indexPathOfRowTitled:@"全部"
                                              inTable:controller.tableView
                                            dataSource:controller];
    XCTAssertNotNil(allPath);
    [controller tableView:controller.tableView didSelectRowAtIndexPath:allPath];
    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 0);
    firstPage = homeManager.threads.firstObject;
    NSArray *unfilteredThreads = [firstPage valueForKey:@"threads"];
    XCTAssertEqual(unfilteredThreads.count, 3u);
}

- (void)testSelectingFilterFromNormalForumEntersTimelineWithoutReset {
    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    homeManager.isShowingLatestResponse = NO;
    homeManager.latestResponses = [self pageWithFIDs:@[@4, @17]];
    czzTimelineSettingsViewController *controller = [czzTimelineSettingsViewController new];
    controller.homeViewManager = homeManager;
    [controller loadViewIfNeeded];

    [controller selectSourceForumFilterID:17];
    czzThreadDownloader *latestDownloader = [homeManager valueForKey:@"latestResponseDownloader"];
    [latestDownloader stop];

    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 17,
                   @"entering timeline mode must not clear the selected source forum");
    XCTAssertTrue(homeManager.isShowingLatestResponse);
    id firstPage = homeManager.threads.firstObject;
    NSArray<czzThread *> *filteredThreads = [firstPage valueForKey:@"threads"];
    XCTAssertEqual(filteredThreads.count, 1u);
    XCTAssertEqual(filteredThreads.firstObject.fid, 17);
}

- (void)testTimelineSettingsSectionHeadersDisplayEachTitleOnce {
    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    homeManager.isShowingLatestResponse = YES;
    homeManager.latestResponses = [self pageWithFIDs:@[@4]];
    czzTimelineSettingsViewController *controller = [czzTimelineSettingsViewController new];
    controller.homeViewManager = homeManager;
    [controller loadViewIfNeeded];

    UINavigationController *navigationController =
        [[UINavigationController alloc] initWithRootViewController:controller];
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    window.rootViewController = navigationController;
    [window makeKeyAndVisible];
    [navigationController.view layoutIfNeeded];
    [controller.view layoutIfNeeded];
    [controller.tableView layoutIfNeeded];

    NSDictionary<NSNumber *, NSString *> *sectionTitles = @{
        @0: @"公告",
        @1: @"来源板块"
    };
    for (NSNumber *sectionNumber in sectionTitles) {
        NSInteger section = sectionNumber.integerValue;
        UITableViewHeaderFooterView *header = [controller.tableView headerViewForSection:section];
        XCTAssertNotNil(header, @"section %ld header must be visible", (long)section);

        NSMutableArray<NSString *> *texts = [NSMutableArray new];
        [self collectVisibleLabelTexts:header into:texts];
        NSUInteger matches = 0;
        for (NSString *text in texts) {
            if ([text isEqualToString:sectionTitles[sectionNumber]]) {
                matches++;
            }
        }
        XCTAssertEqual(matches, 1u,
                       @"section %ld header must display \"%@\" exactly once, got %@",
                       (long)section, sectionTitles[sectionNumber], texts);
    }
    window.hidden = YES;
}

#pragma mark - Timeline selection sync helpers

- (NSArray<czzTimeline *> *)installTimelineListFixture {
    NSError *error = nil;
    NSArray<czzTimeline *> *timelines = [czzTimelineManager timelinesFromData:[self fixtureNamed:@"nmbxd1-getTimelineList"]
                                                                         error:&error];
    XCTAssertNil(error);
    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    [manager setValue:timelines forKey:@"mutableTimelines"];
    [manager setValue:@([[NSDate date] timeIntervalSince1970]) forKey:@"cachedTimelinesTimestamp"];
    return timelines;
}

- (void)hostViewControllerInWindow:(UIViewController *)controller {
    if (self.testWindow) {
        self.testWindow.hidden = YES;
        self.testWindow.rootViewController = nil;
    }
    UINavigationController *navigationController =
        [[UINavigationController alloc] initWithRootViewController:controller];
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    window.rootViewController = navigationController;
    [window makeKeyAndVisible];
    self.testWindow = window;
    [controller loadViewIfNeeded];
    [navigationController.view layoutIfNeeded];
    [controller.view layoutIfNeeded];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
}

- (czzForumsViewController *)loadedForumsViewController {
    czzForumsViewController *forums = [[czzForumsViewController alloc] initWithStyle:UITableViewStylePlain];
    // Prevent viewDidLoad from starting a forum-list download.
    [forums setValue:[NSDate date] forKey:@"lastUpdateTime"];
    [forums loadViewIfNeeded];
    return forums;
}

- (czzTimelineSettingsViewController *)loadedChildPage {
    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    homeManager.isShowingLatestResponse = YES;
    homeManager.latestResponses = [self pageWithFIDs:@[@4]];
    czzTimelineSettingsViewController *child = [czzTimelineSettingsViewController new];
    child.homeViewManager = homeManager;
    [child loadViewIfNeeded];
    return child;
}

- (NSArray<NSString *> *)visibleTextsInCell:(UITableViewCell *)cell {
    NSMutableArray<NSString *> *texts = [NSMutableArray new];
    [self collectVisibleLabelTexts:cell.contentView into:texts];
    return texts;
}

- (NSIndexPath *)timelineMenuRowIndexPath:(czzForumsViewController *)forums {
    for (NSInteger section = 0; section < [forums numberOfSectionsInTableView:forums.tableView]; section++) {
        NSInteger rows = [forums tableView:forums.tableView numberOfRowsInSection:section];
        for (NSInteger row = 0; row < rows; row++) {
            NSIndexPath *path = [NSIndexPath indexPathForRow:row inSection:section];
            UITableViewCell *cell = [forums tableView:forums.tableView cellForRowAtIndexPath:path];
            for (NSString *text in [self visibleTextsInCell:cell]) {
                if ([text hasPrefix:@"时间线 · "]) {
                    return path;
                }
            }
        }
    }
    return nil;
}

- (NSString *)timelineMenuTitle:(czzForumsViewController *)forums {
    NSIndexPath *path = [self timelineMenuRowIndexPath:forums];
    XCTAssertNotNil(path, @"menu should expose the timeline row");
    if (!path) {
        return nil;
    }
    UITableViewCell *cell = [forums tableView:forums.tableView cellForRowAtIndexPath:path];
    for (NSString *text in [self visibleTextsInCell:cell]) {
        if ([text hasPrefix:@"时间线 · "]) {
            return text;
        }
    }
    return nil;
}

- (NSIndexPath *)settingsTimelineRowIndexPath:(czzSettingsViewController *)settings {
    NSIndexPath *path = [self indexPathOfRowTitled:@"时间线"
                                          inTable:settings.settingsTableView
                                        dataSource:settings];
    XCTAssertNotNil(path, @"settings should expose the timeline row");
    return path;
}

- (NSArray<NSString *> *)settingsTimelineCellTexts:(czzSettingsViewController *)settings {
    NSIndexPath *path = [self settingsTimelineRowIndexPath:settings];
    if (!path) {
        return @[];
    }
    UITableViewCell *cell = [settings tableView:settings.settingsTableView cellForRowAtIndexPath:path];
    return [self visibleTextsInCell:cell];
}

- (NSArray<NSString *> *)childHeaderTexts:(czzTimelineSettingsViewController *)child {
    NSMutableArray<NSString *> *texts = [NSMutableArray new];
    [self collectVisibleLabelTexts:child.tableView.tableHeaderView into:texts];
    return texts;
}

- (NSArray<NSString *> *)childNoticeTexts:(czzTimelineSettingsViewController *)child {
    UITableViewCell *cell = [child tableView:child.tableView
                     cellForRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]];
    return [self visibleTextsInCell:cell];
}

- (UIAlertController *)waitForPickerAlert {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:2.0];
    while ([deadline timeIntervalSinceNow] > 0) {
        UIViewController *root = self.testWindow.rootViewController;
        NSMutableArray<UIViewController *> *starts = [NSMutableArray new];
        if (root) {
            [starts addObject:root];
        }
        if ([root isKindOfClass:[UINavigationController class]] &&
            ((UINavigationController *)root).topViewController) {
            [starts addObject:((UINavigationController *)root).topViewController];
        }
        for (UIViewController *start in starts) {
            UIViewController *candidate = start;
            while (candidate.presentedViewController) {
                candidate = candidate.presentedViewController;
            }
            if ([candidate isKindOfClass:[UIAlertController class]] &&
                [((UIAlertController *)candidate).title isEqualToString:@"选择时间线"]) {
                return (UIAlertController *)candidate;
            }
        }
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
    }
    XCTFail(@"timeline picker should present an alert controller");
    return nil;
}

- (UIAlertAction *)actionInAlert:(UIAlertController *)alert containingTitle:(NSString *)title {
    for (UIAlertAction *action in alert.actions) {
        if ([action.title containsString:title]) {
            return action;
        }
    }
    return nil;
}

- (void)invokeAlertAction:(UIAlertAction *)action {
    id handler = nil;
    @try {
        handler = [action valueForKey:@"handler"];
    } @catch (NSException *exception) {
        (void)exception;
    }
    if (handler) {
        void (^block)(UIAlertAction *) = handler;
        block(action);
        return;
    }
    SEL selector = NSSelectorFromString(@"_performActionWithSender:");
    if ([action respondsToSelector:selector]) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        [action performSelector:selector withObject:nil];
#pragma clang diagnostic pop
        return;
    }
    XCTFail(@"Unable to invoke timeline picker action %@", action.title);
}

- (void)dismissAlert:(UIAlertController *)alert {
    UIViewController *presenting = alert.presentingViewController;
    if (presenting) {
        XCTestExpectation *dismissed = [self expectationWithDescription:@"timeline picker dismissed"];
        [presenting dismissViewControllerAnimated:NO completion:^{
            [dismissed fulfill];
        }];
        [self waitForExpectations:@[dismissed] timeout:3.0];
    }
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
}

#pragma mark - Timeline selection stays in sync across screens

- (void)testSideMenuTimelineSelectionUpdatesSettingsAndChildPage {
    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    [self installTimelineListFixture];
    settingCentre.timeline_url = @"https://www.nmbxd1.com/Api/timeline";
    [manager selectTimelineID:1];

    czzForumsViewController *forums = [self loadedForumsViewController];
    [self hostViewControllerInWindow:forums];
    czzSettingsViewController *settings = [czzSettingsViewController new];
    [settings loadViewIfNeeded];
    czzTimelineSettingsViewController *child = [self loadedChildPage];

    XCTAssertEqualObjects([self timelineMenuTitle:forums], @"时间线 · 综合线");
    XCTAssertTrue([[self settingsTimelineCellTexts:settings] containsObject:@"综合线"]);
    XCTAssertTrue([[self childHeaderTexts:child] containsObject:@"综合线"]);
    XCTAssertTrue([[self childNoticeTexts:child] containsObject:@"不包含部分特殊版块"]);

    NSIndexPath *menuPath = [self timelineMenuRowIndexPath:forums];
    XCTAssertNotNil(menuPath);
    [forums tableView:forums.tableView didSelectRowAtIndexPath:menuPath];
    UIAlertController *picker = [self waitForPickerAlert];
    UIAlertAction *selectedAction = [self actionInAlert:picker containingTitle:@"综合线"];
    XCTAssertNotNil(selectedAction);
    XCTAssertTrue([selectedAction.title hasPrefix:@"✓ "]);
    UIAlertAction *nonCreativeAction = [self actionInAlert:picker containingTitle:@"非创作线"];
    XCTAssertNotNil(nonCreativeAction);
    XCTAssertFalse([nonCreativeAction.title hasPrefix:@"✓ "]);

    [self invokeAlertAction:nonCreativeAction];
    [self dismissAlert:picker];

    XCTAssertEqual(manager.selectedTimelineID, 3);
    XCTAssertEqual([[NSUserDefaults standardUserDefaults] integerForKey:@"czzSelectedTimelineID"], 3);
    XCTAssertEqualObjects([self timelineMenuTitle:forums], @"时间线 · 非创作线");
    NSArray<NSString *> *settingsTexts = [self settingsTimelineCellTexts:settings];
    XCTAssertTrue([settingsTexts containsObject:@"非创作线"]);
    XCTAssertFalse([settingsTexts containsObject:@"综合线"]);
    XCTAssertTrue([[self childHeaderTexts:child] containsObject:@"非创作线"]);
    XCTAssertTrue([[self childNoticeTexts:child] containsObject:@"当前时间线暂无公告。"]);
}

- (void)testSettingsTimelineSelectionUpdatesSideMenuAndChildPage {
    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    [self installTimelineListFixture];
    settingCentre.timeline_url = @"https://www.nmbxd1.com/Api/timeline";
    [manager selectTimelineID:1];

    czzForumsViewController *forums = [self loadedForumsViewController];
    czzSettingsViewController *settings = [czzSettingsViewController new];
    [self hostViewControllerInWindow:settings];
    czzTimelineSettingsViewController *child = [self loadedChildPage];

    XCTAssertEqualObjects([self timelineMenuTitle:forums], @"时间线 · 综合线");
    XCTAssertTrue([[self settingsTimelineCellTexts:settings] containsObject:@"综合线"]);
    XCTAssertTrue([[self childHeaderTexts:child] containsObject:@"综合线"]);

    NSIndexPath *row = [self settingsTimelineRowIndexPath:settings];
    XCTAssertNotNil(row);
    [settings tableView:settings.settingsTableView didSelectRowAtIndexPath:row];
    UIAlertController *picker = [self waitForPickerAlert];
    UIAlertAction *nonCreativeAction = [self actionInAlert:picker containingTitle:@"非创作线"];
    XCTAssertNotNil(nonCreativeAction);
    XCTAssertFalse([nonCreativeAction.title hasPrefix:@"✓ "]);

    [self invokeAlertAction:nonCreativeAction];
    [self dismissAlert:picker];

    XCTAssertEqual(manager.selectedTimelineID, 3);
    XCTAssertEqual([[NSUserDefaults standardUserDefaults] integerForKey:@"czzSelectedTimelineID"], 3);
    XCTAssertEqualObjects([self timelineMenuTitle:forums], @"时间线 · 非创作线");
    XCTAssertTrue([[self settingsTimelineCellTexts:settings] containsObject:@"非创作线"]);
    XCTAssertTrue([[self childHeaderTexts:child] containsObject:@"非创作线"]);

    // Presenting the picker again reflects the newly selected timeline.
    [settings tableView:settings.settingsTableView didSelectRowAtIndexPath:row];
    UIAlertController *pickerAgain = [self waitForPickerAlert];
    UIAlertAction *nowSelected = [self actionInAlert:pickerAgain containingTitle:@"非创作线"];
    XCTAssertNotNil(nowSelected);
    XCTAssertTrue([nowSelected.title hasPrefix:@"✓ "]);
    UIAlertAction *previouslySelected = [self actionInAlert:pickerAgain containingTitle:@"综合线"];
    XCTAssertNotNil(previouslySelected);
    XCTAssertFalse([previouslySelected.title hasPrefix:@"✓ "]);
    [self dismissAlert:pickerAgain];
}

- (void)testFetchingTimelineListUpdatesViewsWhenSelectedNameOrNoticeChanges {
    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    [self installTimelineListFixture];
    settingCentre.timeline_url = @"https://www.nmbxd1.com/Api/timeline";
    [manager selectTimelineID:1];

    czzForumsViewController *forums = [self loadedForumsViewController];
    czzSettingsViewController *settings = [czzSettingsViewController new];
    [settings loadViewIfNeeded];
    czzTimelineSettingsViewController *child = [self loadedChildPage];
    XCTAssertEqualObjects([self timelineMenuTitle:forums], @"时间线 · 综合线");
    XCTAssertTrue([[self childHeaderTexts:child] containsObject:@"综合线"]);

    NSMutableArray *json = [[NSJSONSerialization JSONObjectWithData:[self fixtureNamed:@"nmbxd1-getTimelineList"]
                                                            options:NSJSONReadingMutableContainers
                                                              error:nil] mutableCopy];
    NSMutableDictionary *firstTimeline = [json[0] mutableCopy];
    firstTimeline[@"display_name"] = @"综合线新版";
    firstTimeline[@"notice"] = @"新版公告";
    json[0] = firstTimeline;
    NSData *responseData = [NSJSONSerialization dataWithJSONObject:json options:0 error:nil];

    id previousSession = [[czzAPIClient sharedClient] valueForKey:@"session"];
    [CZAPIMockURLProtocol reset];
    [CZAPIMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        return responseData;
    }];
    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    configuration.protocolClasses = @[[CZAPIMockURLProtocol class]];
    NSURLSession *session = [NSURLSession sessionWithConfiguration:configuration];
    [[czzAPIClient sharedClient] setValue:session forKey:@"session"];

    __block BOOL metadataNotificationObserved = NO;
    id observer = [[NSNotificationCenter defaultCenter] addObserverForName:kSelectedTimelineDidChangeNotification
                                                                     object:nil
                                                                      queue:[NSOperationQueue mainQueue]
                                                                 usingBlock:^(NSNotification *note) {
        if ([note.userInfo[kTimelineChangeReasonKey] isEqualToString:kTimelineChangeReasonMetadata]) {
            metadataNotificationObserved = YES;
        }
    }];

    XCTestExpectation *fetched = [self expectationWithDescription:@"timeline list fetched"];
    [manager fetchTimelineListWithCompletion:^(NSArray<czzTimeline *> *timelines, NSError *error) {
        XCTAssertNil(error);
        XCTAssertEqual(timelines.count, 7u);
        [fetched fulfill];
    }];
    [self waitForExpectationsWithTimeout:5.0 handler:nil];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    [[NSNotificationCenter defaultCenter] removeObserver:observer];

    XCTAssertTrue(metadataNotificationObserved);
    XCTAssertEqualObjects([self timelineMenuTitle:forums], @"时间线 · 综合线新版");
    XCTAssertTrue([[self settingsTimelineCellTexts:settings] containsObject:@"综合线新版"]);
    XCTAssertTrue([[self childHeaderTexts:child] containsObject:@"综合线新版"]);
    XCTAssertTrue([[self childNoticeTexts:child] containsObject:@"新版公告"]);

    [session invalidateAndCancel];
    if (previousSession == [NSURLSession sharedSession]) {
        [[czzAPIClient sharedClient] setValue:nil forKey:@"session"];
    } else {
        [[czzAPIClient sharedClient] setValue:previousSession forKey:@"session"];
    }
    [CZAPIMockURLProtocol reset];
}

@end
