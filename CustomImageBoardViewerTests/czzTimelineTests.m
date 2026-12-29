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
#import "czzThread.h"

@interface czzTimelineTests : XCTestCase
@property (nonatomic, strong) NSArray<czzTimeline *> *savedTimelines;
@property (nonatomic, assign) NSInteger savedSelectedTimelineID;
@end

@implementation czzTimelineTests

- (void)setUp {
    [super setUp];
    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    self.savedTimelines = [manager valueForKey:@"mutableTimelines"];
    self.savedSelectedTimelineID = manager.selectedTimelineID;
}

- (void)tearDown {
    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    [manager setValue:self.savedTimelines forKey:@"mutableTimelines"];
    if (self.savedSelectedTimelineID > 0) {
        [manager selectTimelineID:self.savedSelectedTimelineID];
    }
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

@end
