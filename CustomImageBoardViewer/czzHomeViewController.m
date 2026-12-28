//
//  czzViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig on 26/09/13.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import "czzHomeViewController.h"
#import "UIViewController+ChildContainer.h"
#import "SMXMLDocument.h"
#import "czzThread.h"
#import "czzThreadViewController.h"
#import "czzPostViewController.h"
#import "czzBlacklist.h"
#import "czzMoreInfoViewController.h"
#import "czzAppDelegate.h"
#import "czzSettingsCentre.h"
#import "czzImageViewerUtil.h"
#import "czzNavigationController.h"
#import "czzOnScreenImageManagerViewController.h"
#import "UIBarButtonItem+Badge.h"
#import "UIBarButtonItem+CIVLayout.h"
#import "czzHomeViewManager.h"
#import "czzForumManager.h"
#import "czzHomeTableViewManager.h"
#import "czzThreadViewManager.h"
#import "czzForumsViewController.h"
#import "czzThreadTableView.h"
#import "czzSettingsViewController.h"
#import "czzFavouriteManagerViewController.h"
#import "czzReplyUtil.h"
#import "czzPostSenderManagerViewController.h"
#import "czzMiniThreadViewController.h"
#import "czzBannerNotificationUtil.h"
#import "czzAutoEndingRefreshControl.h"
#import "czzTimelineManager.h"
#import "czzTimeline.h"

#import <CoreText/CoreText.h>

#import "CustomImageBoardViewer-Swift.h"

@interface czzHomeViewController() <SlideNavigationControllerDelegate>
@property (strong, nonatomic) NSString *thumbnailFolder;
@property (assign, nonatomic) BOOL shouldHideImageForThisForum;
@property (strong, nonatomic) czzImageViewerUtil *imageViewerUtil;
@property (strong, nonatomic) czzAutoEndingRefreshControl* refreshControl;
@property (strong, nonatomic) UIBarButtonItem *numberBarButton;
@property (strong, nonatomic) CIVPageButton *pageButton;
@property (strong, nonatomic) UILabel *hostSubtitleLabel;
@property (strong, nonatomic) UILabel *timelineNoticeLabel;
@property (strong, nonatomic) UIButton *timelineFilterButton;
@property (strong, nonatomic) UIView *homeTableHeaderView;
@property (weak, nonatomic) UIView *postManagerViewContainer;
@property (strong, nonatomic) czzForum *selectedForum;
@property (strong, nonatomic) czzFavouriteManagerViewController *favouriteManagerViewController;
@property (strong, nonatomic) czzHomeTableViewManager *homeTableViewManager;
@property (strong, nonatomic) czzOnScreenImageManagerViewController *onScreenImageManagerViewController;
@property (strong, nonatomic) czzMiniThreadViewController *miniThreadView;
- (NSDictionary<NSNumber *, NSString *> *)timelineSourceForumNames;
- (void)updateHomeHeaderContent;
- (void)timelineFilterAction:(id)sender;
@end

@implementation czzHomeViewController

/// Layout constants carried over from the retired home scene.
static CGFloat const kHomeContainerSize = 60;
static CGFloat const kHomeContainerInset = 8;

- (void)loadView {
  UIView *rootView = [[UIView alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
  rootView.backgroundColor = [CIVPalette canvas];
  self.view = rootView;

  czzThreadTableView *tableView = [[czzThreadTableView alloc] initWithFrame:CGRectZero];
  tableView.translatesAutoresizingMaskIntoConstraints = NO;
  tableView.showsHorizontalScrollIndicator = NO;
  tableView.showsVerticalScrollIndicator = NO;
  tableView.alwaysBounceVertical = YES;
  tableView.backgroundColor = [CIVPalette surface];
  tableView.separatorColor = [CIVPalette line];
  tableView.separatorInset = UIEdgeInsetsMake(0, 16, 0, 16);
  [rootView addSubview:tableView];
  self.threadTableView = tableView;

  UILayoutGuide *safeArea = rootView.safeAreaLayoutGuide;
  [NSLayoutConstraint activateConstraints:@[
    [tableView.topAnchor constraintEqualToAnchor:safeArea.topAnchor],
    [tableView.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor],
    [tableView.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor],
    [tableView.bottomAnchor constraintEqualToAnchor:safeArea.bottomAnchor]
  ]];

  [self buildNavigationItems];
  [self buildHomeHeaderView];
  [self buildFloatingContainers];
}

- (void)buildNavigationItems {
  self.navigationItem.title = @"综合版1";
  self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;

  UIBarButtonItem *menuButton = [[UIBarButtonItem alloc] initWithImage:[CIVIcon imageWithSystemName:@"line.3.horizontal" fallbackAsset:@"menu.png"]
                                                                style:UIBarButtonItemStylePlain
                                                               target:self
                                                               action:@selector(sideButtonAction:)];
  menuButton.accessibilityLabel = @"板块菜单";
  UIBarButtonItem *infoButton = [[UIBarButtonItem alloc] initWithImage:[CIVIcon imageWithSystemName:@"info.circle" fallbackAsset:@"info.png"]
                                                                style:UIBarButtonItemStylePlain
                                                               target:self
                                                               action:@selector(moreInfoAction:)];
  infoButton.accessibilityLabel = @"更多信息";
  self.navigationItem.leftBarButtonItems = @[menuButton, infoButton];
  self.forumListButton = menuButton;
  self.infoBarButton = infoButton;

  if (!self.numberBarButton) {
    CIVPageButton *pageButton = [[CIVPageButton alloc] initWithTitle:@"第 1 页"];
    // Current page is a status readout on Home; the toolbar 跳页 tab is the
    // single place that opens the jump-to-page dialog.
    [pageButton setShowsChevron:NO];
    pageButton.userInteractionEnabled = NO;
    self.pageButton = pageButton;
    self.numberBarButton = [[UIBarButtonItem alloc] initWithCustomView:pageButton];
  }
  self.navigationItem.rightBarButtonItem = self.numberBarButton;

  // The bottom toolbar carries one labeled action per primary task.
  UIBarButtonItem *(^flex)(void) = ^UIBarButtonItem *(void) {
    return [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
  };
  CIVToolbarButton *bookmarkControl = [[CIVToolbarButton alloc] initWithTitle:@"收藏" systemImageName:@"bookmark" target:self action:@selector(bookmarkAction:)];
  UIBarButtonItem *bookmarkButton = [[UIBarButtonItem alloc] initWithCustomView:bookmarkControl];
  bookmarkButton.accessibilityLabel = @"收藏";

  CIVToolbarButton *jumpControl = [[CIVToolbarButton alloc] initWithTitle:@"跳页" systemImageName:@"arrow.up.to.line" target:self action:@selector(jumpAction:)];
  UIBarButtonItem *jumpButton = [[UIBarButtonItem alloc] initWithCustomView:jumpControl];
  jumpButton.target = self;
  jumpButton.action = @selector(jumpAction:);
  jumpButton.accessibilityLabel = @"跳页";
  self.jumpBarButtonItem = jumpButton;

  CIVToolbarButton *postControl = [[CIVToolbarButton alloc] initWithTitle:@"发帖" systemImageName:@"square.and.pencil" target:self action:@selector(postAction:)];
  [postControl setAccentStyle:YES];
  [postControl.widthAnchor constraintGreaterThanOrEqualToConstant:76].active = YES;
  UIBarButtonItem *postButton = [[UIBarButtonItem alloc] initWithCustomView:postControl];
  postButton.accessibilityLabel = @"发帖";

  CIVToolbarButton *settingsControl = [[CIVToolbarButton alloc] initWithTitle:@"设置" systemImageName:@"gearshape" target:self action:@selector(settingsAction:)];
  UIBarButtonItem *settingsButton = [[UIBarButtonItem alloc] initWithCustomView:settingsControl];
  settingsButton.target = self;
  settingsButton.action = @selector(settingsAction:);
  settingsButton.accessibilityLabel = @"设置";

  self.toolbarItems = @[
    bookmarkButton,
    flex(),
    jumpButton,
    flex(),
    postButton,
    flex(),
    settingsButton
  ];
}

- (void)buildHomeHeaderView {
  UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 38)];
  header.backgroundColor = [CIVPalette canvas];
  self.homeTableHeaderView = header;

  UIStackView *stack = [[UIStackView alloc] init];
  stack.translatesAutoresizingMaskIntoConstraints = NO;
  stack.axis = UILayoutConstraintAxisVertical;
  stack.alignment = UIStackViewAlignmentFill;
  stack.spacing = 6;
  [header addSubview:stack];

  UIImageView *globeView = [[UIImageView alloc] initWithImage:[CIVIcon imageWithSystemName:@"globe" pointSize:13 weight:UIImageSymbolWeightMedium]];
  globeView.translatesAutoresizingMaskIntoConstraints = NO;
  globeView.tintColor = [CIVPalette tertiaryInk];
  globeView.contentMode = UIViewContentModeScaleAspectFit;

  UILabel *hostLabel = [[UILabel alloc] init];
  hostLabel.translatesAutoresizingMaskIntoConstraints = NO;
  hostLabel.font = [CIVTypography secondary];
  hostLabel.adjustsFontForContentSizeCategory = YES;
  hostLabel.textColor = [CIVPalette secondaryInk];
  hostLabel.numberOfLines = 1;
  hostLabel.text = @"X岛 · www.nmbxd1.com";
  self.hostSubtitleLabel = hostLabel;

  UIStackView *hostRow = [[UIStackView alloc] initWithArrangedSubviews:@[globeView, hostLabel]];
  hostRow.axis = UILayoutConstraintAxisHorizontal;
  hostRow.alignment = UIStackViewAlignmentCenter;
  hostRow.spacing = 6;
  [stack addArrangedSubview:hostRow];

  UILabel *noticeLabel = [[UILabel alloc] init];
  noticeLabel.translatesAutoresizingMaskIntoConstraints = NO;
  noticeLabel.font = [CIVTypography caption];
  noticeLabel.adjustsFontForContentSizeCategory = YES;
  noticeLabel.textColor = [CIVPalette secondaryInk];
  noticeLabel.numberOfLines = 0;
  noticeLabel.hidden = YES;
  self.timelineNoticeLabel = noticeLabel;
  [stack addArrangedSubview:noticeLabel];

  UIButton *filterButton = [UIButton buttonWithType:UIButtonTypeSystem];
  filterButton.translatesAutoresizingMaskIntoConstraints = NO;
  filterButton.titleLabel.font = [CIVTypography caption];
  filterButton.titleLabel.adjustsFontForContentSizeCategory = YES;
  [filterButton setTitleColor:[CIVPalette accentInk] forState:UIControlStateNormal];
  [filterButton setImage:[CIVIcon imageWithSystemName:@"line.3.horizontal.decrease.circle" pointSize:13 weight:UIImageSymbolWeightMedium] forState:UIControlStateNormal];
  filterButton.tintColor = [CIVPalette accentInk];
  filterButton.contentEdgeInsets = UIEdgeInsetsMake(6, 10, 6, 10);
  filterButton.imageEdgeInsets = UIEdgeInsetsMake(0, 0, 0, 5);
  filterButton.backgroundColor = [CIVPalette surface2];
  filterButton.layer.cornerRadius = 12;
  filterButton.layer.cornerCurve = kCACornerCurveContinuous;
  filterButton.hidden = YES;
  filterButton.accessibilityLabel = @"筛选时间线来源板块";
  [filterButton addTarget:self action:@selector(timelineFilterAction:) forControlEvents:UIControlEventTouchUpInside];
  self.timelineFilterButton = filterButton;

  UIView *spacer = [[UIView alloc] init];
  [spacer setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
  UIStackView *filterRow = [[UIStackView alloc] initWithArrangedSubviews:@[filterButton, spacer]];
  filterRow.axis = UILayoutConstraintAxisHorizontal;
  filterRow.alignment = UIStackViewAlignmentCenter;
  [stack addArrangedSubview:filterRow];

  [NSLayoutConstraint activateConstraints:@[
    [stack.topAnchor constraintEqualToAnchor:header.topAnchor constant:8],
    [stack.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:16],
    [stack.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-16],
    [stack.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-6],
    [globeView.widthAnchor constraintEqualToConstant:16],
    [globeView.heightAnchor constraintEqualToConstant:16]
  ]];
  self.threadTableView.tableHeaderView = header;
}

- (void)buildFloatingContainers {
  UIView *imageContainer = [[UIView alloc] init];
  imageContainer.translatesAutoresizingMaskIntoConstraints = NO;
  imageContainer.hidden = YES;
  [self.view addSubview:imageContainer];
  self.onScreenImageManagerViewContainer = imageContainer;

  UIView *postContainer = [[UIView alloc] init];
  postContainer.translatesAutoresizingMaskIntoConstraints = NO;
  [self.view addSubview:postContainer];
  self.postManagerViewContainer = postContainer;

  UILayoutGuide *safeArea = self.view.safeAreaLayoutGuide;
  [NSLayoutConstraint activateConstraints:@[
    [postContainer.trailingAnchor constraintEqualToAnchor:safeArea.trailingAnchor constant:-kHomeContainerInset],
    [postContainer.bottomAnchor constraintEqualToAnchor:safeArea.bottomAnchor constant:-kHomeContainerInset],
    [postContainer.widthAnchor constraintEqualToConstant:kHomeContainerSize],
    [postContainer.heightAnchor constraintEqualToConstant:kHomeContainerSize],

    [imageContainer.trailingAnchor constraintEqualToAnchor:postContainer.trailingAnchor],
    [imageContainer.bottomAnchor constraintEqualToAnchor:postContainer.topAnchor constant:-kHomeContainerInset],
    [imageContainer.widthAnchor constraintEqualToConstant:kHomeContainerSize],
    [imageContainer.heightAnchor constraintEqualToConstant:kHomeContainerSize]
  ]];
}

#pragma mark - life cycle
- (void)viewDidLoad
{
    [super viewDidLoad];
    [self civ_sanitizeBarButtonLayout];
    
    // Assign the data sources and delegates.
    self.threadTableView.dataSource = self.homeTableViewManager;
    self.threadTableView.delegate = self.homeTableViewManager;
    
    // Load data into tableview
    [self updateTableView];
    if (!CGPointEqualToPoint(CGPointZero, self.homeViewManager.currentOffSet)) {
        [self.threadTableView setContentOffset:self.homeViewManager.currentOffSet animated:NO];
    }
    // Set the currentOffSet back to zero
    self.homeViewManager.currentOffSet = CGPointZero;
    // On screen image manager view controller
    if (!self.onScreenImageManagerViewController) {
        self.onScreenImageManagerViewController = [czzOnScreenImageManagerViewController new];
        [self civ_addChildViewController:self.onScreenImageManagerViewController
                             toContainer:self.onScreenImageManagerViewContainer];
    }
    // Post sender manager view controller.
    czzPostSenderManagerViewController *postSenderManagerViewController = [czzPostSenderManagerViewController new];
    [self civ_addChildViewController:postSenderManagerViewController
                         toContainer:self.postManagerViewContainer];
    // Register a notification observer
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(forumPicked:)
                                                 name:kForumPickedNotification
                                               object:nil];
    
    [self.threadTableView addSubview:self.refreshControl];
    
    // Always reload
    [self updateTableView];

    __weak typeof(self) weakSelf = self;
    [[czzForumManager sharedManager] updateForums:^(BOOL success, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || strongSelf.selectedForum) {
            return;
        }
        czzForum *firstForum = [czzForumManager sharedManager].forums.firstObject;
        if (!firstForum) {
            return;
        }
        [[NSNotificationCenter defaultCenter] postNotificationName:kForumPickedNotification
                                                            object:strongSelf
                                                          userInfo:@{kPickedForum: firstForum}];
    }];
}


-(void)viewWillAppear:(BOOL)animated{
    [super viewWillAppear:animated];
    [self civ_sanitizeBarButtonLayout];
    self.navigationController.navigationBar.prefersLargeTitles = YES;
    // The navigation controller owns the toolbar it displays; a view controller's
    // own toolbarItems are only honoured when it hands them over.
    self.navigationController.toolbarItems = self.toolbarItems;
    
    self.threadTableView.backgroundColor = [CIVPalette surface];
    self.view.backgroundColor = [CIVPalette canvas];
    self.onScreenImageManagerViewContainer.hidden = !settingCentre.shouldShowImageManagerButton;
}

-(void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    self.navigationController.navigationBar.prefersLargeTitles = NO;
}

-(void)viewDidAppear:(BOOL)animated{
    [super viewDidAppear:animated];
    [self.progressView viewDidAppear];

    // Load latest responses when user has no forum selected.
    if (!self.homeViewManager.forum && self.homeViewManager.latestResponses.displayableThreadCount == 0 && [UIApplication sharedApplication].applicationState == UIApplicationStateActive) {
        self.homeViewManager.isShowingLatestResponse = YES;
        [self.homeViewManager loadLatestResponse];
    }
}


-(void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    [self.progressView viewDidDisapper];
}

/*
 This method would update the contents related to the table view
 */
-(void)updateTableView {
    NSString *title;
    if (self.homeViewManager.isShowingLatestResponse) {
        czzTimeline *timeline = [czzTimelineManager sharedManager].selectedTimeline;
        title = timeline.displayName.length ? timeline.displayName : @"时间线";
    } else {
        title = self.homeViewManager.forum.name.length ? self.homeViewManager.forum.name : @"A岛";
    }
    self.navigationItem.title = title;
    [self.pageButton setTitleText:[NSString stringWithFormat:@"第 %ld 页", (long)self.homeViewManager.pageNumber]];
    NSString *host = [[NSURL URLWithString:czzSettingsCentre.sharedInstance.activeHost] host];
    self.hostSubtitleLabel.text = [NSString stringWithFormat:@"X岛 · %@", host.length ? host : @"本机"];
    [self updateHomeHeaderContent];
    self.navigationItem.backBarButtonItem.title = @"主页";
    [self.homeTableViewManager reloadData];
    [self.view setNeedsLayout];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.homeTableHeaderView) {
        CGFloat width = CGRectGetWidth(self.threadTableView.bounds);
        if (width > 0) {
            CGSize fitted = [self.homeTableHeaderView systemLayoutSizeFittingSize:CGSizeMake(width, 0)
                                               withHorizontalFittingPriority:UILayoutPriorityRequired
                                                     verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
            CGRect frame = self.homeTableHeaderView.frame;
            CGFloat height = MAX(38, fitted.height);
            if (fabs(CGRectGetWidth(frame) - width) > 0.5 || fabs(CGRectGetHeight(frame) - height) > 0.5) {
                frame.size = CGSizeMake(width, height);
                self.homeTableHeaderView.frame = frame;
                [self.homeTableHeaderView layoutIfNeeded];
                self.threadTableView.tableHeaderView = self.homeTableHeaderView;
            }
        }
    }
}

- (NSDictionary<NSNumber *, NSString *> *)timelineSourceForumNames {
    NSMutableDictionary<NSNumber *, NSString *> *forumNames = [NSMutableDictionary new];
    for (czzForum *forum in [czzForumManager sharedManager].forums) {
        if (forum.name.length) {
            forumNames[@(forum.forumID)] = forum.name;
        }
    }
    NSMutableDictionary<NSNumber *, NSString *> *sources = [NSMutableDictionary new];
    for (czzThread *thread in self.homeViewManager.latestResponses.threads) {
        if (thread.fid <= 0) {
            continue;
        }
        NSNumber *key = @(thread.fid);
        if (!sources[key]) {
            sources[key] = forumNames[key] ?: [NSString stringWithFormat:@"板块 %ld", (long)thread.fid];
        }
    }
    return sources.copy;
}

- (void)updateHomeHeaderContent {
    BOOL timelineMode = self.homeViewManager.isShowingLatestResponse;
    self.timelineNoticeLabel.hidden = YES;
    self.timelineNoticeLabel.text = nil;
    self.timelineFilterButton.hidden = YES;
    if (!timelineMode) {
        return;
    }
    czzTimeline *timeline = [czzTimelineManager sharedManager].selectedTimeline;
    NSString *notice = [timeline.notice stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (notice.length) {
        self.timelineNoticeLabel.text = [NSString stringWithFormat:@"公告：%@", notice];
        self.timelineNoticeLabel.hidden = NO;
    }
    NSDictionary<NSNumber *, NSString *> *sources = [self timelineSourceForumNames];
    if (!sources.count) {
        return;
    }
    NSInteger selectedFID = self.homeViewManager.timelineSourceForumFilterID;
    if (selectedFID > 0 && !sources[@(selectedFID)]) {
        self.homeViewManager.timelineSourceForumFilterID = 0;
        selectedFID = 0;
    }
    NSString *title = selectedFID > 0
        ? [NSString stringWithFormat:@"来源：%@", sources[@(selectedFID)] ?: [NSString stringWithFormat:@"板块 %ld", (long)selectedFID]]
        : @"全部板块";
    [self.timelineFilterButton setTitle:title forState:UIControlStateNormal];
    self.timelineFilterButton.hidden = NO;
}

- (void)timelineFilterAction:(id)sender {
    NSDictionary<NSNumber *, NSString *> *sources = [self timelineSourceForumNames];
    if (!sources.count) {
        return;
    }
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"筛选来源板块"
                                                                   message:@"仅筛选当前已加载的时间线串"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    NSInteger current = self.homeViewManager.timelineSourceForumFilterID;
    [sheet addAction:[UIAlertAction actionWithTitle:(current == 0 ? @"✓ 全部" : @"全部")
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        weakSelf.homeViewManager.timelineSourceForumFilterID = 0;
        [weakSelf updateTableView];
    }]];
    NSArray<NSNumber *> *keys = [sources.allKeys sortedArrayUsingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) {
        return [sources[a] compare:sources[b]];
    }];
    for (NSNumber *key in keys) {
        NSString *name = sources[key];
        NSString *title = key.integerValue == current ? [NSString stringWithFormat:@"✓ %@", name] : name;
        [sheet addAction:[UIAlertAction actionWithTitle:title
                                                  style:UIAlertActionStyleDefault
                                                handler:^(UIAlertAction *action) {
            weakSelf.homeViewManager.timelineSourceForumFilterID = key.integerValue;
            [weakSelf updateTableView];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.view;
    sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds),
                                                                CGRectGetMidY(self.view.bounds), 1, 1);
    [self presentViewController:sheet animated:YES completion:nil];
}

#pragma mark - ButtonActions
- (IBAction)tappedOnLoadPreviousPage:(UIButton *)sender {
  if (self.homeViewManager.threads.firstObject.pageNumber > 1) {
    [self.homeViewManager loadPreviousPage];
  } else {
    [self.homeViewManager refresh];
  }
  [self updateTableView];
}

- (IBAction)sideButtonAction:(id)sender {
    [[SlideNavigationController sharedInstance] toggleLeftMenu];
}

- (IBAction)postAction:(id)sender {
    [czzReplyUtil postToForum: self.homeViewManager.isShowingLatestResponse ? nil : self.homeViewManager.forum];
}

- (IBAction)jumpAction:(id)sender {
    UIAlertController *alertController = [UIAlertController alertControllerWithTitle:@"跳页"
                                                                            message:nil
                                                                     preferredStyle:UIAlertControllerStyleAlert];
    [alertController addTextFieldWithConfigurationHandler:^(UITextField *textInputField) {
        textInputField.keyboardType = UIKeyboardTypeNumberPad;
        textInputField.keyboardAppearance = UIKeyboardAppearanceDark;
    }];
    [alertController addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    __weak UIAlertController *weakAlertController = alertController;
    [alertController addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSInteger newPageNumber = [weakAlertController.textFields.firstObject.text integerValue];
        if (newPageNumber > 0){
            //clear threads and ready to accept new threads
            [weakSelf.homeViewManager removeAll];
            [weakSelf updateTableView];
            [weakSelf.homeViewManager loadMoreThreads:newPageNumber];

            [czzBannerNotificationUtil displayMessage:[NSString stringWithFormat:@"跳到第 %ld 页...", (long)newPageNumber]
                                             position:BannerNotificationPositionTop];
        } else {
            [czzBannerNotificationUtil displayMessage:@"页码无效..."
                                             position:BannerNotificationPositionTop];
        }
    }]];
    [self presentViewController:alertController animated:YES completion:nil];
}

- (IBAction)bookmarkAction:(id)sender {
    // Present favourite manager modally.
    [self.navigationController pushViewController:[czzFavouriteManagerViewController new] animated:YES];
}

- (IBAction)settingsAction:(id)sender {
    [self openSettingsPanel];
}

#pragma mark - UI actions and commands.

-(void)openSettingsPanel{
    czzSettingsViewController *settingsViewController = [czzSettingsViewController new];
    [self.navigationController pushViewController:settingsViewController animated:YES];
}

-(IBAction)moreInfoAction:(id)sender {
    if (self.homeViewManager.isShowingLatestResponse) {
        czzTimeline *timeline = [czzTimelineManager sharedManager].selectedTimeline;
        NSString *notice = [timeline.notice stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (notice.length) {
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:timeline.displayName.length ? timeline.displayName : @"时间线"
                                                                           message:notice
                                                                    preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:alert animated:YES completion:nil];
            return;
        }
    }
    czzMoreInfoViewController *moreInfoViewController = [czzMoreInfoViewController new];
    moreInfoViewController.forum = self.homeViewManager.forum;
    UINavigationController *navigationController = [[CustomAppearanceNavigationController alloc] initWithRootViewController:moreInfoViewController];
    navigationController.restorationIdentifier = NSStringFromClass([UINavigationController class]);
    [NavigationManager.delegate presentViewController:navigationController
                                             animated:YES
                                           completion:nil];
}

#pragma mark - Getters
-(czzHomeViewManager *)homeViewManager {
    [czzHomeViewManager sharedManager].delegate = self;
    return [czzHomeViewManager sharedManager];
}

-(czzAutoEndingRefreshControl *)refreshControl {
    if (!_refreshControl) {
        _refreshControl = [[czzAutoEndingRefreshControl alloc] init];
        [_refreshControl addTarget:self
                            action:@selector(dragOnRefreshControlAction:)
                  forControlEvents:UIControlEventValueChanged];
    }
    return _refreshControl;
}

-(czzHomeTableViewManager *)homeTableViewManager {
    if (!_homeTableViewManager) {
        _homeTableViewManager = [czzHomeTableViewManager new];
        _homeTableViewManager.homeViewManager = self.homeViewManager;
        _homeTableViewManager.homeTableView = self.threadTableView;
    }
    return _homeTableViewManager;
}

#pragma mark - czzHomeViewManagerDelegate

- (void)homeViewManager:(czzHomeViewManager *)homeViewManager wantsToShowContentForThread:(czzThread *)thread {
    self.miniThreadView = [czzMiniThreadViewController new];
    self.miniThreadView.myThread = thread;
    [self.miniThreadView modalShow];
}

- (void)homeViewManagerWantsToReload:(czzHomeViewManager *)manager {
    if (manager.threads.count) {
        [self updateTableView];
    }
}

-(void)homeViewManager:(czzHomeViewManager *)homeViewManager downloadSuccessful:(BOOL)wasSuccessful {
    self.threadTableView.lastCellType = czzThreadViewCommandStatusCellViewTypeLoadMore;
    if (!wasSuccessful) {
        [self showWarning];
        NSString *message = homeViewManager.lastDownloadError.localizedDescription;
        if (message.length && ![message isEqualToString:@"下载失败"]) {
            [czzBannerNotificationUtil displayMessage:message position:BannerNotificationPositionTop];
        }
    }
}

-(void)viewManagerDownloadStateChanged:(czzHomeViewManager *)homeViewManager {
    if (homeViewManager.isDownloading) {
        [self startLoading];
    } else {
        [self stopLoading];
    }
}

-(void)homeViewManager:(czzHomeViewManager *)list threadListProcessed:(BOOL)wasSuccessul newThreads:(NSArray *)newThreads allThreads:(NSArray *)allThreads {
    // If pageNumber == 1, then is a forum change, scroll to top.
    [[NSOperationQueue currentQueue] addOperationWithBlock:^{
        if (wasSuccessul && self.homeViewManager.pageNumber == 1) {
            [self.threadTableView scrollToTop:NO];
        }
        [self updateTableView];
        // Show warning.
        if (!wasSuccessul) {
            [self showWarning];
        }
    }];
}

#pragma mark - SlideOutNavigationControllerDelegate

- (BOOL)slideNavigationControllerShouldDisplayLeftMenu {
    return YES;
}

#pragma mark - self.refreshControl and download controls
-(void)dragOnRefreshControlAction:(id)sender{
  [self.homeViewManager refresh];
  [self updateTableView];
}

#pragma Notification handler - forumPicked
-(void)forumPicked:(NSNotification*)notification{
  NSDictionary *userInfo = notification.userInfo;
  czzForum *forum = [userInfo objectForKey:kPickedForum];
  if (forum){
    self.homeViewManager.timelineSourceForumFilterID = 0;
    self.selectedForum = forum;
    self.homeViewManager.isShowingLatestResponse = NO;
    [self.homeViewManager refresh];
    //disallow image downloading if specified by remote settings
    self.shouldHideImageForThisForum = NO;
    for (NSString *specifiedForum in settingCentre.shouldHideImageInForums) {
      if ([specifiedForum isEqualToString:forum.name]) {
        self.shouldHideImageForThisForum = YES;
        break;
      }
    }
  } else if ([userInfo objectForKey:kPickedTimeline]) {
    self.homeViewManager.timelineSourceForumFilterID = 0;
    self.homeViewManager.isShowingLatestResponse = YES;
    [self.homeViewManager refresh];
  } else {
    // Nothing usable in the payload: ignore it rather than raising, and skip the
    // reload because no forum was selected.
    DDLogDebug(@"Ignoring forum picked notification without a forum or timeline payload");
    return;
  }
  [self updateTableView];
}

#pragma mark - Setters
-(void)setSelectedForum:(czzForum *)selectedForum {
    _selectedForum = selectedForum;
    self.homeViewManager.forum = selectedForum;
}

#pragma mark - Transit

- (void)viewWillTransitionToSize:(CGSize)size withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)coordinator {
    [self.homeTableViewManager viewWillTransitionToSize];
    [super viewWillTransitionToSize:size withTransitionCoordinator:coordinator];
}

@end
