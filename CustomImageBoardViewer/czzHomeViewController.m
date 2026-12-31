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
@property (strong, nonatomic) UIView *homeTableHeaderView;
@property (strong, nonatomic) UIView *timelineChromeView;
@property (strong, nonatomic) UIView *timelineNoticeBanner;
@property (strong, nonatomic) UILabel *timelineNoticeLabel;
@property (strong, nonatomic) UIScrollView *timelineChipScrollView;
@property (strong, nonatomic) UIStackView *timelineChipStack;
@property (strong, nonatomic) NSLayoutConstraint *threadTableTopConstraint;
@property (strong, nonatomic) NSLayoutConstraint *timelineNoticeHeightConstraint;
@property (strong, nonatomic) NSLayoutConstraint *timelineChipHeightConstraint;
@property (assign, nonatomic) BOOL timelineNoticeFetchStarted;
@property (weak, nonatomic) UIView *postManagerViewContainer;
@property (strong, nonatomic) czzForum *selectedForum;
@property (strong, nonatomic) czzFavouriteManagerViewController *favouriteManagerViewController;
@property (strong, nonatomic) czzHomeTableViewManager *homeTableViewManager;
@property (strong, nonatomic) czzOnScreenImageManagerViewController *onScreenImageManagerViewController;
@property (strong, nonatomic) czzMiniThreadViewController *miniThreadView;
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
  self.threadTableTopConstraint = [tableView.topAnchor constraintEqualToAnchor:safeArea.topAnchor];
  [NSLayoutConstraint activateConstraints:@[
    self.threadTableTopConstraint,
    [tableView.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor],
    [tableView.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor],
    [tableView.bottomAnchor constraintEqualToAnchor:safeArea.bottomAnchor]
  ]];

  [self buildNavigationItems];
  [self buildHomeHeaderView];
  [self buildTimelineChrome];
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

  UIImageView *globeView = [[UIImageView alloc] initWithImage:[CIVIcon imageWithSystemName:@"globe" pointSize:13 weight:UIImageSymbolWeightMedium]];
  globeView.translatesAutoresizingMaskIntoConstraints = NO;
  globeView.tintColor = [CIVPalette tertiaryInk];
  globeView.contentMode = UIViewContentModeScaleAspectFit;
  [header addSubview:globeView];

  UILabel *hostLabel = [[UILabel alloc] init];
  hostLabel.translatesAutoresizingMaskIntoConstraints = NO;
  hostLabel.font = [CIVTypography secondary];
  hostLabel.adjustsFontForContentSizeCategory = YES;
  hostLabel.textColor = [CIVPalette secondaryInk];
  hostLabel.numberOfLines = 1;
  hostLabel.text = @"X岛 · www.nmbxd1.com";
  self.hostSubtitleLabel = hostLabel;
  [header addSubview:hostLabel];

  [NSLayoutConstraint activateConstraints:@[
    [globeView.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:16],
    [globeView.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],
    [globeView.widthAnchor constraintEqualToConstant:16],
    [globeView.heightAnchor constraintEqualToConstant:16],
    [hostLabel.leadingAnchor constraintEqualToAnchor:globeView.trailingAnchor constant:6],
    [hostLabel.trailingAnchor constraintLessThanOrEqualToAnchor:header.trailingAnchor constant:-16],
    [hostLabel.centerYAnchor constraintEqualToAnchor:header.centerYAnchor]
  ]];
  self.threadTableView.tableHeaderView = header;
}


- (NSString *)timelineFilterForumName:(NSInteger)forumID {
    for (czzForum *forum in [czzForumManager sharedManager].forums) {
        if (forum.forumID == forumID && forum.name.length) {
            return forum.name;
        }
    }
    return [NSString stringWithFormat:@"板块 %ld", (long)forumID];
}

- (NSDictionary<NSNumber *, NSString *> *)timelineSourceForumNames {
    NSMutableDictionary<NSNumber *, NSString *> *forumNames = [NSMutableDictionary new];
    for (czzForum *forum in [czzForumManager sharedManager].forums) {
        if (forum.name.length) {
            forumNames[@(forum.forumID)] = forum.name;
        }
    }
    NSMutableDictionary<NSNumber *, NSString *> *sources = [NSMutableDictionary new];
    for (NSNumber *key in self.homeViewManager.timelineLoadedSourceForumIDs) {
        if (key.integerValue <= 0) {
            continue;
        }
        sources[key] = forumNames[key] ?: [NSString stringWithFormat:@"板块 %ld", (long)key.integerValue];
    }
    NSInteger selectedFID = self.homeViewManager.timelineSourceForumFilterID;
    if (selectedFID > 0 && !sources[@(selectedFID)]) {
        sources[@(selectedFID)] = forumNames[@(selectedFID)] ?: [NSString stringWithFormat:@"板块 %ld", (long)selectedFID];
    }
    return sources.copy;
}

- (NSArray<NSNumber *> *)sortedTimelineSourceForumIDs {
    NSDictionary<NSNumber *, NSString *> *sources = [self timelineSourceForumNames];
    return [sources.allKeys sortedArrayUsingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) {
        return [sources[a] compare:sources[b]];
    }];
}

- (NSString *)currentTimelineNotice {
    czzTimeline *timeline = [czzTimelineManager sharedManager].selectedTimeline;
    return [timeline.notice stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
}

- (BOOL)timelineNoticeIsDismissed:(NSString *)notice {
    if (!notice.length) {
        return YES;
    }
    NSArray *dismissed = [[NSUserDefaults standardUserDefaults] arrayForKey:@"czzDismissedTimelineNotices"];
    return [dismissed containsObject:notice];
}

- (void)buildTimelineChrome {
    UIView *chrome = [[UIView alloc] init];
    chrome.translatesAutoresizingMaskIntoConstraints = NO;
    chrome.backgroundColor = [CIVPalette canvas];
    chrome.hidden = YES;
    chrome.accessibilityIdentifier = @"home_timeline_chrome";
    [self.view addSubview:chrome];
    self.timelineChromeView = chrome;

    UIView *notice = [[UIView alloc] init];
    notice.translatesAutoresizingMaskIntoConstraints = NO;
    notice.backgroundColor = [CIVPalette amberSoft];
    notice.layer.cornerRadius = 12;
    notice.layer.cornerCurve = kCACornerCurveContinuous;
    notice.clipsToBounds = YES;
    notice.accessibilityIdentifier = @"home_timeline_notice_banner";
    [chrome addSubview:notice];
    self.timelineNoticeBanner = notice;

    UIImageView *icon = [[UIImageView alloc] initWithImage:[CIVIcon imageWithSystemName:@"megaphone" pointSize:14 weight:UIImageSymbolWeightSemibold]];
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    icon.tintColor = [CIVPalette amber];
    icon.contentMode = UIViewContentModeScaleAspectFit;
    [notice addSubview:icon];

    UILabel *noticeLabel = [[UILabel alloc] init];
    noticeLabel.translatesAutoresizingMaskIntoConstraints = NO;
    noticeLabel.font = [CIVTypography secondary];
    noticeLabel.adjustsFontForContentSizeCategory = YES;
    noticeLabel.textColor = [CIVPalette ink];
    noticeLabel.numberOfLines = 1;
    noticeLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [notice addSubview:noticeLabel];
    self.timelineNoticeLabel = noticeLabel;

    UIButton *dismiss = [UIButton buttonWithType:UIButtonTypeSystem];
    dismiss.translatesAutoresizingMaskIntoConstraints = NO;
    [dismiss setImage:[CIVIcon imageWithSystemName:@"xmark" pointSize:13 weight:UIImageSymbolWeightSemibold] forState:UIControlStateNormal];
    dismiss.tintColor = [CIVPalette secondaryInk];
    dismiss.accessibilityLabel = @"关闭公告";
    dismiss.accessibilityIdentifier = @"home_timeline_notice_dismiss";
    [dismiss addTarget:self action:@selector(dismissTimelineNoticeAction:) forControlEvents:UIControlEventTouchUpInside];
    [notice addSubview:dismiss];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(timelineNoticeTapped:)];
    tap.cancelsTouchesInView = NO;
    [notice addGestureRecognizer:tap];

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.showsHorizontalScrollIndicator = NO;
    scroll.alwaysBounceHorizontal = YES;
    scroll.accessibilityIdentifier = @"home_timeline_chip_scroll";
    [chrome addSubview:scroll];
    self.timelineChipScrollView = scroll;

    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisHorizontal;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 8;
    [scroll addSubview:stack];
    self.timelineChipStack = stack;

    UILayoutGuide *safeArea = self.view.safeAreaLayoutGuide;
    self.timelineNoticeHeightConstraint = [notice.heightAnchor constraintEqualToConstant:0];
    self.timelineChipHeightConstraint = [scroll.heightAnchor constraintEqualToConstant:44];
    [NSLayoutConstraint activateConstraints:@[
        [chrome.topAnchor constraintEqualToAnchor:safeArea.topAnchor],
        [chrome.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [chrome.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],

        [notice.topAnchor constraintEqualToAnchor:chrome.topAnchor constant:6],
        [notice.leadingAnchor constraintEqualToAnchor:chrome.leadingAnchor constant:16],
        [notice.trailingAnchor constraintEqualToAnchor:chrome.trailingAnchor constant:-16],
        self.timelineNoticeHeightConstraint,

        [icon.leadingAnchor constraintEqualToAnchor:notice.leadingAnchor constant:12],
        [icon.centerYAnchor constraintEqualToAnchor:notice.centerYAnchor],
        [icon.widthAnchor constraintEqualToConstant:16],
        [icon.heightAnchor constraintEqualToConstant:16],

        [noticeLabel.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:8],
        [noticeLabel.centerYAnchor constraintEqualToAnchor:notice.centerYAnchor],
        [noticeLabel.trailingAnchor constraintLessThanOrEqualToAnchor:dismiss.leadingAnchor constant:-4],

        [dismiss.trailingAnchor constraintEqualToAnchor:notice.trailingAnchor constant:-2],
        [dismiss.centerYAnchor constraintEqualToAnchor:notice.centerYAnchor],
        [dismiss.widthAnchor constraintEqualToConstant:44],
        [dismiss.heightAnchor constraintEqualToConstant:44],

        [scroll.topAnchor constraintEqualToAnchor:notice.bottomAnchor constant:4],
        [scroll.leadingAnchor constraintEqualToAnchor:chrome.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:chrome.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:chrome.bottomAnchor constant:-4],
        self.timelineChipHeightConstraint,

        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-16],
        [stack.heightAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.heightAnchor]
    ]];
}

- (UIButton *)timelineChipWithTitle:(NSString *)title forumID:(NSInteger)forumID selected:(BOOL)selected {
    UIButton *chip = [UIButton buttonWithType:UIButtonTypeSystem];
    chip.translatesAutoresizingMaskIntoConstraints = NO;
    [chip setTitle:title forState:UIControlStateNormal];
    chip.titleLabel.font = selected ? [CIVTypography secondaryEmphasis] : [CIVTypography secondary];
    chip.titleLabel.adjustsFontForContentSizeCategory = YES;
    chip.contentEdgeInsets = UIEdgeInsetsMake(6, 14, 6, 14);
    chip.layer.cornerRadius = 16;
    chip.layer.cornerCurve = kCACornerCurveContinuous;
    chip.tag = forumID;
    chip.accessibilityIdentifier = [NSString stringWithFormat:@"home_timeline_chip_%ld", (long)forumID];
    if (selected) {
        chip.backgroundColor = [CIVPalette accent];
        [chip setTitleColor:[CIVPalette accentOn] forState:UIControlStateNormal];
        chip.accessibilityTraits = UIAccessibilityTraitButton | UIAccessibilityTraitSelected;
        chip.accessibilityLabel = [NSString stringWithFormat:@"%@，已选中", title];
    } else {
        chip.backgroundColor = [CIVPalette chip];
        [chip setTitleColor:[CIVPalette ink] forState:UIControlStateNormal];
        chip.accessibilityTraits = UIAccessibilityTraitButton;
        chip.accessibilityLabel = title;
    }
    [chip addTarget:self action:@selector(timelineChipTapped:) forControlEvents:UIControlEventTouchUpInside];
    [chip.heightAnchor constraintGreaterThanOrEqualToConstant:32].active = YES;
    return chip;
}

- (void)rebuildTimelineChips {
    for (UIView *view in self.timelineChipStack.arrangedSubviews) {
        [self.timelineChipStack removeArrangedSubview:view];
        [view removeFromSuperview];
    }
    NSInteger selectedFID = self.homeViewManager.timelineSourceForumFilterID;
    [self.timelineChipStack addArrangedSubview:[self timelineChipWithTitle:@"全部" forumID:0 selected:selectedFID == 0]];
    NSDictionary<NSNumber *, NSString *> *names = [self timelineSourceForumNames];
    for (NSNumber *fid in [self sortedTimelineSourceForumIDs]) {
        [self.timelineChipStack addArrangedSubview:[self timelineChipWithTitle:names[fid]
                                                                     forumID:fid.integerValue
                                                                    selected:selectedFID == fid.integerValue]];
    }
}


- (void)timelineSelectionChanged:(NSNotification *)notification {
    (void)notification;
    if (self.isViewLoaded) {
        [self updateTableView];
    }
}

- (void)updateTimelineChrome {
    if (!self.timelineChromeView) {
        return;
    }
    BOOL timelineMode = self.homeViewManager.isShowingLatestResponse;
    self.timelineChromeView.hidden = !timelineMode;

    NSString *notice = [self currentTimelineNotice];
    BOOL showNotice = timelineMode && notice.length > 0 && ![self timelineNoticeIsDismissed:notice];
    self.timelineNoticeBanner.hidden = !showNotice;
    self.timelineNoticeHeightConstraint.constant = showNotice ? 44 : 0;
    if (showNotice) {
        self.timelineNoticeLabel.text = [NSString stringWithFormat:@"公告  %@", notice];
        self.timelineNoticeLabel.accessibilityLabel = [NSString stringWithFormat:@"公告，%@", notice];
    }

    if (timelineMode) {
        [self rebuildTimelineChips];
        [self fetchTimelineNoticeIfNeeded];
    }

    self.threadTableTopConstraint.active = NO;
    if (timelineMode) {
        self.threadTableTopConstraint = [self.threadTableView.topAnchor constraintEqualToAnchor:self.timelineChromeView.bottomAnchor];
    } else {
        self.threadTableTopConstraint = [self.threadTableView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor];
    }
    self.threadTableTopConstraint.active = YES;
}

- (void)fetchTimelineNoticeIfNeeded {
    if (self.timelineNoticeFetchStarted) {
        return;
    }
    if (NSClassFromString(@"XCTestCase") != nil) {
        return;
    }
    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    if ([manager hasFreshCachedTimelines]) {
        return;
    }
    self.timelineNoticeFetchStarted = YES;
    __weak typeof(self) weakSelf = self;
    [manager fetchTimelineListWithCompletion:^(NSArray<czzTimeline *> *timelines, NSError *error) {
        (void)timelines;
        (void)error;
        [weakSelf updateTimelineChrome];
    }];
}

- (void)timelineChipTapped:(UIButton *)sender {
    self.homeViewManager.timelineSourceForumFilterID = sender.tag;
    [self updateTableView];
}

- (void)dismissTimelineNoticeAction:(id)sender {
    NSString *notice = [self currentTimelineNotice];
    if (!notice.length) {
        return;
    }
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSMutableArray *dismissed = [[defaults arrayForKey:@"czzDismissedTimelineNotices"] mutableCopy] ?: [NSMutableArray new];
    if (![dismissed containsObject:notice]) {
        [dismissed addObject:notice];
        [defaults setObject:dismissed forKey:@"czzDismissedTimelineNotices"];
    }
    [self updateTimelineChrome];
}

- (void)timelineNoticeTapped:(UITapGestureRecognizer *)gesture {
    UIView *hit = [gesture.view hitTest:[gesture locationInView:gesture.view] withEvent:nil];
    if ([hit isKindOfClass:[UIControl class]]) {
        return;
    }
    NSString *notice = [self currentTimelineNotice];
    if (!notice.length) {
        return;
    }
    CGFloat available = CGRectGetWidth(self.timelineNoticeLabel.bounds);
    CGSize full = [self.timelineNoticeLabel.text boundingRectWithSize:CGSizeMake(CGFLOAT_MAX, 40)
                                                             options:NSStringDrawingUsesLineFragmentOrigin
                                                          attributes:@{NSFontAttributeName: self.timelineNoticeLabel.font}
                                                             context:nil].size;
    if (available > 0 && full.width <= available + 1) {
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"公告"
                                                                   message:notice
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)clearTimelineFilterAction:(id)sender {
    (void)sender;
    self.homeViewManager.timelineSourceForumFilterID = 0;
    [self updateTableView];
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
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(timelineSelectionChanged:)
                                                 name:kSelectedTimelineDidChangeNotification
                                               object:nil];
    
    [self.threadTableView addSubview:self.refreshControl];
    
    // Always reload
    [self updateTableView];

    // Opening a test-hosted window must not start live forum downloads and
    // mutate shared managers while other tests are running.
    if (NSClassFromString(@"XCTestCase") == nil) {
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

    if (NSClassFromString(@"XCTestCase") != nil) {
        return;
    }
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
    self.navigationItem.backBarButtonItem.title = @"主页";
    [self.homeTableViewManager reloadData];
    [self updateTimelineChrome];
    [self.view setNeedsLayout];
}

- (void)updateThreadTableBottomInsets {
    UITableView *tableView = self.threadTableView;
    if (!tableView) {
        return;
    }
    // The bottom safe area begins at the top of the toolbar. Add any overlap
    // that automatic adjustment has not already covered, plus a small gap so
    // the last row and the scroll indicator stay clear of the toolbar.
    CGRect tableFrame = [tableView convertRect:tableView.bounds toView:self.view];
    CGFloat safeBottom = CGRectGetMaxY(self.view.bounds) - self.view.safeAreaInsets.bottom;
    CGFloat overlap = MAX(0, CGRectGetMaxY(tableFrame) - safeBottom);

    UIEdgeInsets content = tableView.contentInset;
    CGFloat automaticContent = tableView.adjustedContentInset.bottom - content.bottom;
    CGFloat contentBottom = MAX(0, overlap - automaticContent) + 16.0;
    if (fabs(content.bottom - contentBottom) > 0.5) {
        content.bottom = contentBottom;
        tableView.contentInset = content;
    }

    UIEdgeInsets indicator = tableView.verticalScrollIndicatorInsets;
    if (fabs(indicator.bottom - contentBottom) > 0.5) {
        indicator.bottom = contentBottom;
        tableView.verticalScrollIndicatorInsets = indicator;
    }
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self updateThreadTableBottomInsets];
    if (self.homeTableHeaderView) {
        CGFloat width = CGRectGetWidth(self.threadTableView.bounds);
        CGRect frame = self.homeTableHeaderView.frame;
        if (CGRectGetWidth(frame) != width) {
            frame.size.width = width;
            self.homeTableHeaderView.frame = frame;
            self.threadTableView.tableHeaderView = self.homeTableHeaderView;
        }
    }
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
    czzMoreInfoViewController *moreInfoViewController = [czzMoreInfoViewController new];
    moreInfoViewController.forum = self.homeViewManager.isShowingLatestResponse ? nil : self.homeViewManager.forum;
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
    if (self.isViewLoaded) {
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
