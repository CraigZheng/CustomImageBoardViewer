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
#import "SlideNavigationController.h"
#import "CustomImageBoardViewer-Swift.h"

@interface CZAPIMockURLProtocol : NSURLProtocol
+ (void)setHandler:(NSData *(^)(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay))handler;
+ (NSArray<NSURLRequest *> *)recordedRequests;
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
@property (nonatomic, strong) NSDictionary<NSString *, id> *savedSharedHomeState;
@property (nonatomic, strong) NSURLSession *mockSession;
@property (nonatomic, strong) id savedAPISession;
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
    [self snapshotSharedHomeState];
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
    [self restoreMockSession];
    [self restoreSharedHomeState];
    [super tearDown];
}

- (void)snapshotSharedHomeState {
    czzHomeViewManager *homeManager = [czzHomeViewManager sharedManager];
    NSMutableArray *threads = [homeManager valueForKey:@"_threads"];
    NSMutableDictionary *timelineForumIDsByPage = [homeManager valueForKey:@"timelineForumIDsByPage"];
    self.savedSharedHomeState = @{
        @"delegate": homeManager.delegate ?: NSNull.null,
        @"forum": homeManager.forum ?: NSNull.null,
        @"isShowingLatestResponse": @(homeManager.isShowingLatestResponse),
        @"timelineSourceForumFilterID": @(homeManager.timelineSourceForumFilterID),
        @"pageNumber": @(homeManager.pageNumber),
        @"totalPages": @(homeManager.totalPages),
        @"latestResponses": homeManager.latestResponses ?: NSNull.null,
        @"threads": threads ? [threads mutableCopy] : NSNull.null,
        @"isLoadingTimeline": @(homeManager.isLoadingTimeline),
        @"timelineLoadError": homeManager.timelineLoadError ?: NSNull.null,
        @"currentTimelineID": @([[homeManager valueForKey:@"currentTimelineID"] integerValue]),
        @"timelineDataTimelineID": @([[homeManager valueForKey:@"timelineDataTimelineID"] integerValue]),
        @"timelineForumIDsByPage": timelineForumIDsByPage ? [timelineForumIDsByPage mutableCopy] : [NSMutableDictionary new],
        @"inFlightTimelineID": @([[homeManager valueForKey:@"inFlightTimelineID"] integerValue]),
        @"inFlightTimelinePageNumber": @([[homeManager valueForKey:@"inFlightTimelinePageNumber"] integerValue]),
        @"hasFailedTimelinePage": @([[homeManager valueForKey:@"hasFailedTimelinePage"] boolValue]),
        @"failedTimelinePageNumber": @([[homeManager valueForKey:@"failedTimelinePageNumber"] integerValue]),
        @"lastActivatedSelectionTimelineID": @([[homeManager valueForKey:@"lastActivatedSelectionTimelineID"] integerValue])
    };
}

- (void)restoreSharedHomeState {
    NSDictionary<NSString *, id> *state = self.savedSharedHomeState;
    if (!state) {
        return;
    }
    czzHomeViewManager *homeManager = [czzHomeViewManager sharedManager];
    id forum = state[@"forum"];
    homeManager.forum = forum == NSNull.null ? nil : forum;
    homeManager.isShowingLatestResponse = [state[@"isShowingLatestResponse"] boolValue];
    homeManager.timelineSourceForumFilterID = [state[@"timelineSourceForumFilterID"] integerValue];
    homeManager.pageNumber = [state[@"pageNumber"] integerValue];
    homeManager.totalPages = [state[@"totalPages"] integerValue];
    id latestResponses = state[@"latestResponses"];
    homeManager.latestResponses = latestResponses == NSNull.null ? nil : latestResponses;
    id threads = state[@"threads"];
    [homeManager setValue:threads == NSNull.null ? nil : threads forKey:@"threads"];
    [homeManager setValue:state[@"isLoadingTimeline"] forKey:@"isLoadingTimeline"];
    id timelineLoadError = state[@"timelineLoadError"];
    [homeManager setValue:timelineLoadError == NSNull.null ? nil : timelineLoadError forKey:@"timelineLoadError"];
    [homeManager setValue:state[@"currentTimelineID"] forKey:@"currentTimelineID"];
    [homeManager setValue:state[@"timelineDataTimelineID"] forKey:@"timelineDataTimelineID"];
    [homeManager setValue:state[@"timelineForumIDsByPage"] forKey:@"timelineForumIDsByPage"];
    [homeManager setValue:state[@"inFlightTimelineID"] forKey:@"inFlightTimelineID"];
    [homeManager setValue:state[@"inFlightTimelinePageNumber"] forKey:@"inFlightTimelinePageNumber"];
    [homeManager setValue:state[@"hasFailedTimelinePage"] forKey:@"hasFailedTimelinePage"];
    [homeManager setValue:state[@"failedTimelinePageNumber"] forKey:@"failedTimelinePageNumber"];
    [homeManager setValue:state[@"lastActivatedSelectionTimelineID"] forKey:@"lastActivatedSelectionTimelineID"];
    id delegate = state[@"delegate"];
    homeManager.delegate = delegate == NSNull.null ? nil : delegate;
    self.savedSharedHomeState = nil;
}

- (NSURLSession *)installMockSessionWithHandler:(NSData *(^)(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay))handler {
    [self restoreMockSession];
    [CZAPIMockURLProtocol reset];
    [CZAPIMockURLProtocol setHandler:handler];
    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    configuration.protocolClasses = @[[CZAPIMockURLProtocol class]];
    NSURLSession *session = [NSURLSession sessionWithConfiguration:configuration];
    self.mockSession = session;
    self.savedAPISession = [[czzAPIClient sharedClient] valueForKey:@"session"];
    [[czzAPIClient sharedClient] setValue:session forKey:@"session"];
    return session;
}

- (void)restoreMockSession {
    if (!self.mockSession) {
        return;
    }
    [self.mockSession invalidateAndCancel];
    self.mockSession = nil;
    id previousSession = self.savedAPISession;
    if (previousSession == [NSURLSession sharedSession]) {
        previousSession = nil;
    }
    [[czzAPIClient sharedClient] setValue:previousSession forKey:@"session"];
    self.savedAPISession = nil;
    [CZAPIMockURLProtocol reset];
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

- (NSArray<czzThread *> *)threadsWithFIDs:(NSArray<NSNumber *> *)fids {
    NSMutableArray<czzThread *> *threads = [NSMutableArray new];
    for (NSNumber *fidNumber in fids) {
        czzThread *thread = [czzThread new];
        thread.ID = 3000 + threads.count;
        thread.fid = fidNumber.integerValue;
        [threads addObject:thread];
    }
    return threads;
}

- (void)deliverTimelinePageNumber:(NSInteger)pageNumber
                             fids:(NSArray<NSNumber *> *)fids
                  toHomeViewManager:(czzHomeViewManager *)homeManager {
    czzThreadDownloader *downloader = [homeManager valueForKey:@"latestResponseDownloader"];
    downloader.pageNumber = pageNumber;
    [homeManager threadDownloaderCompleted:downloader
                                   success:YES
                         downloadedThreads:[self threadsWithFIDs:fids]
                                     error:nil];
}

- (void)waitUntil:(BOOL (^)(void))condition timeout:(NSTimeInterval)timeout {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:timeout];
    while (!condition() && [deadline timeIntervalSinceNow] > 0) {
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
    }
    XCTAssertTrue(condition(), @"condition not met before timeout");
}

- (NSUInteger)recordedRequestCountContainingPath:(NSString *)path {
    NSUInteger count = 0;
    for (NSURLRequest *request in [CZAPIMockURLProtocol recordedRequests]) {
        if ([request.URL.path containsString:path]) {
            count++;
        }
    }
    return count;
}

- (NSArray<NSString *> *)footerTextsForController:(czzTimelineSettingsViewController *)controller {
    UIView *footer = [controller tableView:controller.tableView viewForFooterInSection:1];
    NSMutableArray<NSString *> *texts = [NSMutableArray new];
    if (footer) {
        [self collectVisibleLabelTexts:footer into:texts];
    }
    return texts;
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

#pragma mark - Timeline settings loading, accumulation and filtering

- (void)testTimelineSettingsAccumulatesSourceForumsAcrossLoadedPages {
    [self installTimelineListFixture];
    [[czzTimelineManager sharedManager] selectTimelineID:1];
    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    homeManager.isShowingLatestResponse = YES;
    czzTimelineSettingsViewController *controller = [czzTimelineSettingsViewController new];
    controller.homeViewManager = homeManager;
    [controller loadViewIfNeeded];

    [self deliverTimelinePageNumber:1 fids:@[@4, @17] toHomeViewManager:homeManager];
    [self deliverTimelinePageNumber:2 fids:@[@32] toHomeViewManager:homeManager];

    XCTAssertEqual(homeManager.pageNumber, 2);
    XCTAssertEqual(homeManager.latestResponses.pageNumber, 2);
    NSArray<czzThread *> *visibleThreads = [[homeManager.threads.firstObject valueForKey:@"threads"] copy];
    XCTAssertEqual(visibleThreads.count, 1u, @"Home must keep showing only the current timeline page");
    XCTAssertEqual(visibleThreads.firstObject.fid, 32);
    XCTAssertEqualObjects([NSSet setWithArray:[controller sortedSourceForumIDs]], ([NSSet setWithArray:@[@4, @17, @32]]),
                          @"source forums must accumulate across every loaded page");

    [controller selectSourceForumFilterID:17];
    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 17);
    NSArray<czzThread *> *filteredThreads = [[homeManager.threads.firstObject valueForKey:@"threads"] copy];
    XCTAssertEqual(filteredThreads.count, 0u,
                   @"a page without the selected forum filters to an empty page, not clears the filter");
    XCTAssertEqualObjects([NSSet setWithArray:[controller sortedSourceForumIDs]], ([NSSet setWithArray:@[@4, @17, @32]]),
                          @"filtering must not change the accumulated source forum options");
    NSIndexPath *selectedPath = [self indexPathOfRowTitled:controller.sourceForumNames[@17]
                                                  inTable:controller.tableView
                                                dataSource:controller];
    XCTAssertNotNil(selectedPath, @"filter from an earlier page stays visible");
    UITableViewCell *selectedCell = [controller tableView:controller.tableView cellForRowAtIndexPath:selectedPath];
    XCTAssertTrue((selectedCell.accessibilityTraits & UIAccessibilityTraitSelected) != 0);
    XCTAssertTrue([selectedCell.accessibilityLabel containsString:@"已选中"]);
}

- (void)testTimelineSettingsPreservesFilterAcrossPaginationRefreshAndReload {
    [self installTimelineListFixture];
    [[czzTimelineManager sharedManager] selectTimelineID:1];
    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    homeManager.isShowingLatestResponse = YES;
    czzTimelineSettingsViewController *controller = [czzTimelineSettingsViewController new];
    controller.homeViewManager = homeManager;
    [controller loadViewIfNeeded];

    [self deliverTimelinePageNumber:1 fids:@[@4, @17, @4] toHomeViewManager:homeManager];
    [self deliverTimelinePageNumber:2 fids:@[@32] toHomeViewManager:homeManager];
    [controller selectSourceForumFilterID:4];

    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 4);
    XCTAssertEqual([[[homeManager.threads.firstObject valueForKey:@"threads"] copy] count], 0u);

    // Re-opening/reloading the page must preserve the selected filter.
    czzTimelineSettingsViewController *reopened = [czzTimelineSettingsViewController new];
    reopened.homeViewManager = homeManager;
    [reopened loadViewIfNeeded];
    [reopened reloadContent];
    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 4);
    XCTAssertEqualObjects([NSSet setWithArray:[reopened sortedSourceForumIDs]], ([NSSet setWithArray:@[@4, @17, @32]]));
    NSIndexPath *selectedPath = [self indexPathOfRowTitled:reopened.sourceForumNames[@4]
                                                  inTable:reopened.tableView
                                                dataSource:reopened];
    XCTAssertNotNil(selectedPath);
    XCTAssertTrue(([reopened tableView:reopened.tableView cellForRowAtIndexPath:selectedPath].accessibilityTraits
                   & UIAccessibilityTraitSelected) != 0);

    // Pagination continues to accumulate source forums without clearing the filter.
    [self deliverTimelinePageNumber:3 fids:@[@4, @99] toHomeViewManager:homeManager];
    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 4);
    XCTAssertEqualObjects([NSSet setWithArray:[reopened sortedSourceForumIDs]], ([NSSet setWithArray:@[@4, @17, @32, @99]]));
    XCTAssertEqual([[[homeManager.threads.firstObject valueForKey:@"threads"] copy] count], 1u);

    // Refresh resets accumulated source forums and keeps the selected forum
    // visible even when the new first page no longer contains it.
    [self installMockSessionWithHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        *delay = 1.0;
        return [NSData data];
    }];
    czzThreadDownloader *downloader = [homeManager valueForKey:@"latestResponseDownloader"];
    [downloader setValue:self.mockSession forKey:@"session"];
    [homeManager refresh];
    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 4);
    XCTAssertNil(homeManager.latestResponses);
    XCTAssertTrue(homeManager.isLoadingTimeline);
    [reopened reloadContent];
    XCTAssertTrue([[[self footerTextsForController:reopened] componentsJoinedByString:@"|"] containsString:@"正在加载"]);

    [downloader stop];
    [self deliverTimelinePageNumber:1 fids:@[@32] toHomeViewManager:homeManager];
    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 4,
                   @"refresh must not clear the selected source-forum filter");
    XCTAssertEqualObjects([NSSet setWithArray:[reopened sortedSourceForumIDs]], ([NSSet setWithArray:@[@4, @32]]),
                          @"refresh resets old pages, but keeps the selected forum visible");
    XCTAssertEqual([[[homeManager.threads.firstObject valueForKey:@"threads"] copy] count], 0u);

    // A selected forum that is not present on any loaded page still gets a
    // checked row so it can be changed back via 全部.
    [reopened selectSourceForumFilterID:999];
    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 999);
    NSString *missingForumName = reopened.sourceForumNames[@999];
    XCTAssertNotNil(missingForumName);
    NSIndexPath *missingPath = [self indexPathOfRowTitled:missingForumName
                                                inTable:reopened.tableView
                                              dataSource:reopened];
    XCTAssertNotNil(missingPath);
    XCTAssertTrue(([reopened tableView:reopened.tableView cellForRowAtIndexPath:missingPath].accessibilityTraits
                   & UIAccessibilityTraitSelected) != 0);
    [reopened reloadContent];
    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 999,
                   @"reloading the page must not silently clear a missing selected forum");

    NSIndexPath *allPath = [self indexPathOfRowTitled:@"全部"
                                              inTable:reopened.tableView
                                            dataSource:reopened];
    XCTAssertNotNil(allPath);
    [reopened tableView:reopened.tableView didSelectRowAtIndexPath:allPath];
    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 0);
    XCTAssertEqual([[[homeManager.threads.firstObject valueForKey:@"threads"] copy] count], 1u);
}

- (void)testSwitchingTimelineResetsFilterAndDiscardsStaleSourceForums {
    [self installTimelineListFixture];
    [[czzTimelineManager sharedManager] selectTimelineID:1];
    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    homeManager.isShowingLatestResponse = YES;
    czzTimelineSettingsViewController *controller = [czzTimelineSettingsViewController new];
    controller.homeViewManager = homeManager;
    [controller loadViewIfNeeded];

    [self deliverTimelinePageNumber:1 fids:@[@4, @17] toHomeViewManager:homeManager];
    [controller selectSourceForumFilterID:17];
    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 17);
    XCTAssertEqualObjects([NSSet setWithArray:[controller sortedSourceForumIDs]], ([NSSet setWithArray:@[@4, @17]]));

    [[czzTimelineManager sharedManager] selectTimelineID:3];
    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 0,
                   @"switching timelines resets the source-forum filter to 全部");
    XCTAssertNil(homeManager.latestResponses, @"stale data from the previous timeline must be discarded");
    XCTAssertEqualObjects([controller sortedSourceForumIDs], @[]);
    XCTAssertTrue([[self childHeaderTexts:controller] containsObject:@"非创作线"]);
    XCTAssertTrue([[self childNoticeTexts:controller] containsObject:@"当前时间线暂无公告。"]);

    [self deliverTimelinePageNumber:1 fids:@[@32] toHomeViewManager:homeManager];
    XCTAssertEqualObjects([controller sortedSourceForumIDs], @[@32]);
    [controller selectSourceForumFilterID:32];
    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 32);

    // Re-selecting the same timeline preserves the active filter.
    [[czzTimelineManager sharedManager] selectTimelineID:3];
    [homeManager activateTimelineForSelection:NO];
    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 32);
    XCTAssertEqualObjects([controller sortedSourceForumIDs], @[@32]);
    XCTAssertEqual(homeManager.latestResponses.pageNumber, 1);

    // Switching again discards the stale page and resets the filter.
    [[czzTimelineManager sharedManager] selectTimelineID:1];
    XCTAssertEqual(homeManager.timelineSourceForumFilterID, 0);
    XCTAssertNil(homeManager.latestResponses);
    XCTAssertEqualObjects([controller sortedSourceForumIDs], @[]);
    XCTAssertTrue([[self childHeaderTexts:controller] containsObject:@"综合线"]);
}

- (void)testTimelineSettingsLoadsMissingTimelineListAndFirstPage {
    settingCentre.timeline_url = @"https://www.nmbxd1.com/Api/timeline";
    czzTimelineManager *timelineManager = [czzTimelineManager sharedManager];
    [timelineManager setValue:@[] forKey:@"mutableTimelines"];
    [timelineManager setValue:@0 forKey:@"cachedTimelinesTimestamp"];
    [timelineManager setValue:@1 forKey:@"mutableSelectedTimelineID"];

    NSData *listData = [self fixtureNamed:@"nmbxd1-getTimelineList"];
    NSData *pageData = [self fixtureNamed:@"nmbxd1-timeline-line1-page1"];
    NSURLSession *session = [self installMockSessionWithHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        *delay = 0.15;
        if ([request.URL.path containsString:@"getTimelineList"]) {
            return listData;
        }
        if ([request.URL.path containsString:@"/Api/timeline"]) {
            return pageData;
        }
        return [NSData data];
    }];
    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    czzThreadDownloader *downloader = [homeManager valueForKey:@"latestResponseDownloader"];
    [downloader setValue:session forKey:@"session"];
    czzTimelineSettingsViewController *controller = [czzTimelineSettingsViewController new];
    controller.homeViewManager = homeManager;
    [controller loadViewIfNeeded];

    [controller loadMissingTimelineDataIfNeeded];
    XCTAssertTrue(homeManager.isLoadingTimeline);
    XCTAssertTrue([[controller valueForKey:@"isFetchingTimelineList"] boolValue]);
    XCTAssertTrue([[self childNoticeTexts:controller] containsObject:@"正在加载时间线公告…"]);
    XCTAssertTrue([[[self footerTextsForController:controller] componentsJoinedByString:@"|"] containsString:@"正在加载时间线…"]);

    [self waitUntil:^BOOL{
        return !homeManager.isLoadingTimeline &&
            ![[controller valueForKey:@"isFetchingTimelineList"] boolValue];
    } timeout:5.0];

    XCTAssertNotNil(homeManager.latestResponses);
    XCTAssertTrue([[self childNoticeTexts:controller] containsObject:@"不包含部分特殊版块"]);
    NSArray<NSDictionary *> *rawThreads = [NSJSONSerialization JSONObjectWithData:pageData options:0 error:nil];
    NSMutableSet<NSNumber *> *expectedFIDs = [NSMutableSet new];
    for (NSDictionary *rawThread in rawThreads) {
        if ([rawThread[@"fid"] integerValue] > 0) {
            [expectedFIDs addObject:@([rawThread[@"fid"] integerValue])];
        }
    }
    XCTAssertEqualObjects([NSSet setWithArray:homeManager.timelineLoadedSourceForumIDs], expectedFIDs);
    XCTAssertEqualObjects([NSSet setWithArray:[controller sortedSourceForumIDs]], expectedFIDs);
    XCTAssertEqual([self recordedRequestCountContainingPath:@"getTimelineList"], 1u);
    XCTAssertEqual([self recordedRequestCountContainingPath:@"/Api/timeline"], 1u);

    // Repeating the call must not start redundant requests.
    [controller loadMissingTimelineDataIfNeeded];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
    XCTAssertEqual([self recordedRequestCountContainingPath:@"getTimelineList"], 1u);
    XCTAssertEqual([self recordedRequestCountContainingPath:@"/Api/timeline"], 1u);

    // A stale list cache refreshes only the timeline list; the already-loaded
    // timeline page must not be fetched again.
    [timelineManager setValue:@([[NSDate date] timeIntervalSince1970] - [czzTimelineManager timelineListCacheTTL] - 1)
                       forKey:@"cachedTimelinesTimestamp"];
    [controller loadMissingTimelineDataIfNeeded];
    [self waitUntil:^BOOL{
        return ![[controller valueForKey:@"isFetchingTimelineList"] boolValue];
    } timeout:5.0];
    XCTAssertEqual([self recordedRequestCountContainingPath:@"getTimelineList"], 2u);
    XCTAssertEqual([self recordedRequestCountContainingPath:@"/Api/timeline"], 1u);
}

- (void)testTimelineSettingsDoesNotAutoLoadDuringUnitTests {
    settingCentre.timeline_url = @"https://www.nmbxd1.com/Api/timeline";
    czzTimelineManager *timelineManager = [czzTimelineManager sharedManager];
    [timelineManager setValue:@[] forKey:@"mutableTimelines"];
    [timelineManager setValue:@0 forKey:@"cachedTimelinesTimestamp"];
    [timelineManager setValue:@1 forKey:@"mutableSelectedTimelineID"];

    NSURLSession *session = [self installMockSessionWithHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        return [NSData data];
    }];
    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    czzThreadDownloader *downloader = [homeManager valueForKey:@"latestResponseDownloader"];
    [downloader setValue:session forKey:@"session"];
    czzTimelineSettingsViewController *controller = [czzTimelineSettingsViewController new];
    controller.homeViewManager = homeManager;
    [controller loadViewIfNeeded];
    [controller viewWillAppear:NO];
    [[NSNotificationCenter defaultCenter] postNotificationName:SlideNavigationControllerDidReveal
                                                        object:nil];
    [[czzTimelineManager sharedManager] selectTimelineID:3];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];

    XCTAssertFalse(homeManager.isLoadingTimeline);
    XCTAssertNil(homeManager.latestResponses);
    XCTAssertEqual([CZAPIMockURLProtocol recordedRequests].count, 0u,
                   @"opening the page in unit tests must not start automatic network requests");
}

- (void)testTimelineSettingsLoadsNewlySelectedTimelineAfterSelectionChanges {
    settingCentre.timeline_url = @"https://www.nmbxd1.com/Api/timeline";
    [self installTimelineListFixture];
    czzTimelineManager *timelineManager = [czzTimelineManager sharedManager];
    [timelineManager selectTimelineID:1];

    NSData *pageData = [self fixtureNamed:@"nmbxd1-timeline-line1-page1"];
    NSURLSession *session = [self installMockSessionWithHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        *delay = 0.05;
        return pageData;
    }];
    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    czzThreadDownloader *latestDownloader = [homeManager valueForKey:@"latestResponseDownloader"];
    [latestDownloader setValue:session forKey:@"session"];
    homeManager.isShowingLatestResponse = YES;
    czzTimelineSettingsViewController *controller = [czzTimelineSettingsViewController new];
    controller.homeViewManager = homeManager;
    [controller loadViewIfNeeded];

    [controller loadMissingTimelineDataIfNeeded];
    [self waitUntil:^BOOL{
        return homeManager.latestResponses != nil && !homeManager.isLoadingTimeline;
    } timeout:5.0];
    XCTAssertEqual([self recordedRequestCountContainingPath:@"/Api/timeline"], 1u);
    XCTAssertTrue([[self childHeaderTexts:controller] containsObject:@"综合线"]);

    [timelineManager selectTimelineID:3];
    XCTAssertNil(homeManager.latestResponses,
                 @"changing timeline selection must discard the previous timeline page");
    XCTAssertEqualObjects([controller sortedSourceForumIDs], @[]);
    XCTAssertTrue([[self childHeaderTexts:controller] containsObject:@"非创作线"]);

    [controller loadMissingTimelineDataIfNeeded];
    XCTAssertTrue(homeManager.isLoadingTimeline);
    [self waitUntil:^BOOL{
        return homeManager.latestResponses != nil && !homeManager.isLoadingTimeline;
    } timeout:5.0];
    XCTAssertEqual([self recordedRequestCountContainingPath:@"/Api/timeline"], 2u);
    NSURLRequest *lastTimelineRequest = nil;
    for (NSURLRequest *request in [CZAPIMockURLProtocol recordedRequests]) {
        if ([request.URL.path containsString:@"/Api/timeline"]) {
            lastTimelineRequest = request;
        }
    }
    NSURLComponents *components = [NSURLComponents componentsWithURL:lastTimelineRequest.URL
                                            resolvingAgainstBaseURL:NO];
    NSDictionary *queryItems = [NSDictionary dictionaryWithObjects:[components.queryItems valueForKey:@"value"]
                                                           forKeys:[components.queryItems valueForKey:@"name"]];
    XCTAssertEqualObjects(queryItems[@"id"], @"3");
    XCTAssertGreaterThan(homeManager.timelineLoadedSourceForumIDs.count, 0u);
}

- (void)testTimelineSettingsShowsFailureAndRetries {
    settingCentre.timeline_url = @"https://www.nmbxd1.com/Api/timeline";
    czzTimelineManager *timelineManager = [czzTimelineManager sharedManager];
    [timelineManager setValue:@[] forKey:@"mutableTimelines"];
    [timelineManager setValue:@0 forKey:@"cachedTimelinesTimestamp"];
    [timelineManager setValue:@1 forKey:@"mutableSelectedTimelineID"];

    NSData *errorData = [@"{\"success\":false,\"error\":\"测试时间线失败\"}" dataUsingEncoding:NSUTF8StringEncoding];
    NSURLSession *session = [self installMockSessionWithHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        *delay = 0.05;
        return errorData;
    }];
    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    czzThreadDownloader *downloader = [homeManager valueForKey:@"latestResponseDownloader"];
    [downloader setValue:session forKey:@"session"];
    czzTimelineSettingsViewController *controller = [czzTimelineSettingsViewController new];
    controller.homeViewManager = homeManager;
    [controller loadViewIfNeeded];
    [controller loadMissingTimelineDataIfNeeded];

    [self waitUntil:^BOOL{
        return !homeManager.isLoadingTimeline &&
            ![[controller valueForKey:@"isFetchingTimelineList"] boolValue] &&
            homeManager.timelineLoadError != nil;
    } timeout:5.0];

    XCTAssertEqual([controller tableView:controller.tableView numberOfRowsInSection:0], 2u);
    NSIndexPath *errorPath = [NSIndexPath indexPathForRow:1 inSection:0];
    UITableViewCell *errorCell = [controller tableView:controller.tableView cellForRowAtIndexPath:errorPath];
    NSString *errorText = [[self visibleTextsInCell:errorCell] componentsJoinedByString:@"|"];
    XCTAssertTrue([errorText containsString:@"测试时间线失败"]);
    XCTAssertTrue([errorText containsString:@"点击重试"]);
    XCTAssertTrue([[self childNoticeTexts:controller] containsObject:@"时间线公告加载失败。"]);

    NSData *listData = [self fixtureNamed:@"nmbxd1-getTimelineList"];
    NSData *pageData = [self fixtureNamed:@"nmbxd1-timeline-line1-page1"];
    [CZAPIMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        if ([request.URL.path containsString:@"getTimelineList"]) {
            return listData;
        }
        if ([request.URL.path containsString:@"/Api/timeline"]) {
            return pageData;
        }
        return [NSData data];
    }];

    [controller tableView:controller.tableView didSelectRowAtIndexPath:errorPath];
    [self waitUntil:^BOOL{
        return homeManager.latestResponses != nil &&
            !homeManager.isLoadingTimeline &&
            ![[controller valueForKey:@"isFetchingTimelineList"] boolValue];
    } timeout:5.0];

    XCTAssertEqual([controller tableView:controller.tableView numberOfRowsInSection:0], 1u);
    XCTAssertTrue([[self childNoticeTexts:controller] containsObject:@"不包含部分特殊版块"]);
    XCTAssertGreaterThan([controller sortedSourceForumIDs].count, 0u);
}

#pragma mark - Normal forum responses and timeline prefetch races

- (void)testNormalForumCompletionPreservesPrefetchedTimelineData {
    [self installTimelineListFixture];
    [[czzTimelineManager sharedManager] selectTimelineID:1];
    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    homeManager.isShowingLatestResponse = NO;
    [self deliverTimelinePageNumber:1 fids:@[@4, @17] toHomeViewManager:homeManager];
    XCTAssertNotNil(homeManager.latestResponses);

    czzThreadDownloader *forumDownloader = [czzThreadDownloader new];
    forumDownloader.pageNumber = 2;
    [homeManager threadDownloaderCompleted:forumDownloader
                                   success:YES
                         downloadedThreads:[self threadsWithFIDs:@[@32]]
                                     error:nil];

    XCTAssertNotNil(homeManager.latestResponses,
                    @"a normal forum response must not wipe prefetched timeline data");
    XCTAssertEqual(homeManager.latestResponses.pageNumber, 1);
    XCTAssertEqualObjects([NSSet setWithArray:homeManager.timelineLoadedSourceForumIDs],
                          ([NSSet setWithArray:@[@4, @17]]));
    XCTAssertEqual(homeManager.pageNumber, 2,
                   @"normal forum pagination still updates while a timeline is prefetched");
    NSArray<czzThread *> *visibleThreads = [[homeManager.threads.firstObject valueForKey:@"threads"] copy];
    XCTAssertEqual(visibleThreads.count, 1u);
    XCTAssertEqual(visibleThreads.firstObject.fid, 32);
}

- (void)testNormalForumCompletionPreservesInFlightTimelinePrefetch {
    [self installTimelineListFixture];
    [[czzTimelineManager sharedManager] selectTimelineID:1];
    NSURLSession *session = [self installMockSessionWithHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        *delay = 5.0;
        return [NSData data];
    }];
    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    homeManager.isShowingLatestResponse = NO;
    czzThreadDownloader *latestDownloader = [homeManager valueForKey:@"latestResponseDownloader"];
    [latestDownloader setValue:session forKey:@"session"];
    XCTAssertTrue([homeManager loadTimelineFirstPageIfNeeded]);
    XCTAssertTrue(homeManager.isLoadingTimeline);

    czzThreadDownloader *forumDownloader = [czzThreadDownloader new];
    forumDownloader.pageNumber = 1;
    [homeManager threadDownloaderCompleted:forumDownloader
                                   success:YES
                         downloadedThreads:[self threadsWithFIDs:@[@32]]
                                     error:nil];

    XCTAssertTrue(homeManager.isLoadingTimeline,
                  @"a normal forum response must not cancel the in-flight timeline load");
    XCTAssertEqual([[homeManager valueForKey:@"inFlightTimelineID"] integerValue], 1);
    XCTAssertEqual([[homeManager valueForKey:@"inFlightTimelinePageNumber"] integerValue], 1);
    XCTAssertNil(homeManager.timelineLoadError);

    [latestDownloader stop];
    [self deliverTimelinePageNumber:1 fids:@[@4, @17] toHomeViewManager:homeManager];
    XCTAssertNotNil(homeManager.latestResponses);
    XCTAssertEqualObjects([NSSet setWithArray:homeManager.timelineLoadedSourceForumIDs],
                          ([NSSet setWithArray:@[@4, @17]]));
}

- (void)testStaleNormalForumResponseIgnoredWhileTimelineIsShown {
    [self installTimelineListFixture];
    [[czzTimelineManager sharedManager] selectTimelineID:1];
    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    homeManager.isShowingLatestResponse = YES;
    [self deliverTimelinePageNumber:1 fids:@[@4, @17] toHomeViewManager:homeManager];
    XCTAssertEqual(homeManager.pageNumber, 1);

    czzThreadDownloader *forumDownloader = [czzThreadDownloader new];
    forumDownloader.pageNumber = 3;
    [homeManager threadDownloaderCompleted:forumDownloader
                                   success:YES
                         downloadedThreads:[self threadsWithFIDs:@[@32, @99]]
                                     error:nil];

    XCTAssertNotNil(homeManager.latestResponses);
    XCTAssertEqual(homeManager.latestResponses.pageNumber, 1);
    XCTAssertEqual(homeManager.pageNumber, 1);
    XCTAssertEqualObjects([NSSet setWithArray:homeManager.timelineLoadedSourceForumIDs],
                          ([NSSet setWithArray:@[@4, @17]]));
    NSArray<czzThread *> *visibleThreads = [[homeManager.threads.firstObject valueForKey:@"threads"] copy];
    XCTAssertEqual(visibleThreads.count, 2u);
    XCTAssertEqual(visibleThreads.firstObject.fid, 4);
    XCTAssertEqual(((NSArray *)[homeManager valueForKey:@"_threads"]).count, 0u,
                   @"stale forum pages must not be appended while timeline is shown");
}

#pragma mark - Timeline page jumps and refresh

- (void)testTimelinePageJumpPreservesSourceForumsWhileRefreshResetsThem {
    [self installTimelineListFixture];
    [[czzTimelineManager sharedManager] selectTimelineID:1];
    czzHomeViewManager *homeManager = [czzHomeViewManager new];
    homeManager.isShowingLatestResponse = YES;
    [self deliverTimelinePageNumber:1 fids:@[@4, @17] toHomeViewManager:homeManager];
    [self deliverTimelinePageNumber:2 fids:@[@32] toHomeViewManager:homeManager];
    NSSet<NSNumber *> *expectedAccumulated = [NSSet setWithArray:@[@4, @17, @32]];
    XCTAssertEqualObjects([NSSet setWithArray:homeManager.timelineLoadedSourceForumIDs], expectedAccumulated);

    // Home's jump action calls removeAll before loading another page of the
    // same timeline.
    [homeManager removeAll];
    XCTAssertNil(homeManager.latestResponses);
    XCTAssertEqualObjects([NSSet setWithArray:homeManager.timelineLoadedSourceForumIDs], expectedAccumulated,
                          @"jumping within a timeline must keep accumulated source forums");
    [self deliverTimelinePageNumber:3 fids:@[@4, @99] toHomeViewManager:homeManager];
    XCTAssertEqualObjects([NSSet setWithArray:homeManager.timelineLoadedSourceForumIDs],
                          ([NSSet setWithArray:@[@4, @17, @32, @99]]));

    [self installMockSessionWithHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        *delay = 5.0;
        return [NSData data];
    }];
    czzThreadDownloader *latestDownloader = [homeManager valueForKey:@"latestResponseDownloader"];
    [latestDownloader setValue:self.mockSession forKey:@"session"];
    [homeManager refresh];
    XCTAssertTrue(homeManager.isLoadingTimeline);
    XCTAssertNil(homeManager.latestResponses);
    XCTAssertEqualObjects(homeManager.timelineLoadedSourceForumIDs, @[],
                          @"refresh must reset accumulated source forums");
    [latestDownloader stop];

    [self deliverTimelinePageNumber:1 fids:@[@4] toHomeViewManager:homeManager];
    XCTAssertEqualObjects(homeManager.timelineLoadedSourceForumIDs, @[@4]);

    // Switching to a normal forum also resets accumulated timeline source forums.
    homeManager.isShowingLatestResponse = NO;
    [homeManager refresh];
    XCTAssertNil(homeManager.latestResponses);
    XCTAssertEqualObjects(homeManager.timelineLoadedSourceForumIDs, @[],
                          @"switching to a normal forum must reset accumulated source forums");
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
