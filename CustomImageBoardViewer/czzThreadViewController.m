    //
//  czzThreadViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig on 27/09/13.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import "czzThreadViewController.h"
#import "UIViewController+ChildContainer.h"
#import "czzThread.h"
#import "czzForum.h"
#import "czzForumManager.h"
#import "czzBannerNotificationUtil.h"
#import "SMXMLDocument.h"
#import "czzImageCacheManager.h"
#import "czzImageViewerUtil.h"
#import "czzAppDelegate.h"
#import "czzHomeViewController.h"
#import "czzMenuEnabledTableViewCell.h"
#import "PartialTransparentView.h"
#import "czzSettingsCentre.h"
#import "czzTextViewHeightCalculator.h"
#import "czzMiniThreadViewController.h"
#import "czzNavigationController.h"
#import "czzOnScreenImageManagerViewController.h"
#import "czzThreadTableViewManager.h"
#import "czzFavouriteManager.h"
#import "czzPostSenderManagerViewController.h"
#import "czzReplyUtil.h"
#import "czzAutoEndingRefreshControl.h"
#import "czzThreadViewManager.h"
#import "czzSubscriptionManager.h"
#import "UIBarButtonItem+CIVLayout.h"

#import "UIImage+animatedGIF.h"

#import "CustomImageBoardViewer-Swift.h"


@interface czzThreadViewController ()<czzThreadViewManagerDelegate, czzMiniThreadViewControllerDelegate>
@property (strong, nonatomic) NSIndexPath *selectedIndex;
@property (strong, nonatomic) czzImageViewerUtil *imageViewerUtil;
@property CGPoint threadsTableViewContentOffSet; //record the content offset of the threads tableview
@property (assign, nonatomic) BOOL shouldDisplayQuickScrollCommand;
@property (strong, nonatomic) NSString *thumbnailFolder;
@property (strong, nonatomic) UIViewController *rightViewController;
@property (strong, nonatomic) UIViewController *topViewController;
@property (strong, nonatomic) czzMiniThreadViewController *miniThreadView;
@property (strong, nonatomic) czzAutoEndingRefreshControl *refreshControl;
@property (strong, nonatomic) czzThreadTableViewManager *threadTableViewManager;
@property (strong, nonatomic) czzOnScreenImageManagerViewController *onScreenImageManagerViewController;
@property (weak, nonatomic) IBOutlet UIView *postSenderViewContainer;
@property (weak, nonatomic) IBOutlet UIImageView *massiveDownloadIndicatorImageView;
@property (weak, nonatomic) IBOutlet UISwitch *poOnlySwitch;
@property (weak, nonatomic) IBOutlet UIButton *massiveDownloadButton;
@property (strong, nonatomic) CIVToolbarButton *downloadControl;
@property (strong, nonatomic) UIBarButtonItem *downloadBarButtonItem;
@property (strong, nonatomic) UIBarButtonItem *replyBarButtonItem;
@property (strong, nonatomic) UIBarButtonItem *shareBarButtonItem;
@property (strong, nonatomic) CIVToolbarButton *replyControl;
@property (strong, nonatomic) CIVToolbarButton *starControl;
@property (strong, nonatomic) CIVToolbarButton *shareControl;
@property (strong, nonatomic) UIBarButtonItem *starBarButtonItem;
@property (strong, nonatomic) CIVToolbarButton *subscribeControl;
@property (strong, nonatomic) UIBarButtonItem *subscribeBarButtonItem;
@property (assign, nonatomic) BOOL downloadBarButtonItemShown;
@property (strong, nonatomic) CIVPageButton *pageNumberButton;
@property (strong, nonatomic) UIBarButtonItem *toolbarGroupItem;
@property (strong, nonatomic) UIStackView *toolbarStackView;
@property (strong, nonatomic) NSLayoutConstraint *toolbarStackWidthConstraint;
@property (strong, nonatomic) NSLayoutConstraint *replyMinWidthConstraint;
@property (assign, nonatomic) BOOL toolbarCompactLayout;
@property (strong, nonatomic) UIStackView *navTitleStack;
@property (strong, nonatomic) UILabel *navTitleLabel;
@property (strong, nonatomic) UILabel *navSubtitleLabel;
@property (strong, nonatomic) czzThreadViewManager *threadViewManager;
@property (strong, nonatomic) NSObject *observation;
@end

@implementation czzThreadViewController
@synthesize selectedIndex;
@synthesize threadsTableViewContentOffSet;
@synthesize shouldDisplayQuickScrollCommand;
@synthesize thumbnailFolder;
@synthesize rightViewController;
@synthesize topViewController;
@synthesize miniThreadView;
@synthesize imageViewerUtil;
@synthesize onScreenImageManagerViewContainer;
@synthesize shouldRestoreContentOffset;

/// Layout constants carried over from the retired thread view scene.
static CGFloat const kThreadContainerSize = 60;
static CGFloat const kThreadContainerInset = 8;
static CGFloat const kThreadContainerTrailingInset = 8;

- (void)loadView {
  UIView *rootView = [[UIView alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
  rootView.backgroundColor = [CIVPalette canvas];
  self.view = rootView;

  czzThreadTableView *tableView = [[czzThreadTableView alloc] initWithFrame:CGRectZero];
  tableView.translatesAutoresizingMaskIntoConstraints = NO;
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

  [self buildToolbarItems];
  [self buildFloatingContainers];
}

- (void)buildToolbarItems {
  UIBarButtonItem *(^flex)(void) = ^UIBarButtonItem *(void) {
    return [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
  };

  CIVToolbarButton *replyControl = [[CIVToolbarButton alloc] initWithTitle:@"回复" systemImageName:@"arrowshape.turn.up.left" target:self action:@selector(replyAction:)];
  [replyControl setAccentStyle:YES];
  self.replyControl = replyControl;
  self.replyMinWidthConstraint = [replyControl.widthAnchor constraintGreaterThanOrEqualToConstant:72];
  self.replyMinWidthConstraint.active = YES;
  UIBarButtonItem *reply = [[CIVComponentBarButtonItem alloc] initWithCustomView:replyControl];
  reply.accessibilityLabel = @"回复";
  self.replyBarButtonItem = reply;

  CIVToolbarButton *starControl = [[CIVToolbarButton alloc] initWithTitle:@"收藏" systemImageName:@"star" target:self action:@selector(starAction:)];
  [starControl setImage:[UIImage imageNamed:@"star.png"] forState:UIControlStateNormal];
  self.starControl = starControl;
  UIBarButtonItem *star = [[CIVComponentBarButtonItem alloc] initWithCustomView:starControl];
  star.accessibilityLabel = @"收藏";
  self.starBarButtonItem = star;

  CIVToolbarButton *uploadControl = [[CIVToolbarButton alloc] initWithTitle:@"分享" systemImageName:@"square.and.arrow.up" target:self action:@selector(shareAction:)];
  self.shareControl = uploadControl;
  UIBarButtonItem *upload = [[CIVComponentBarButtonItem alloc] initWithCustomView:uploadControl];
  upload.accessibilityLabel = @"分享";
  self.shareBarButtonItem = upload;

  CIVToolbarButton *subscribeControl = [[CIVToolbarButton alloc] initWithTitle:@"订阅" systemImageName:@"bell" target:self action:@selector(subscribeAction:)];
  UIBarButtonItem *subscribe = [[CIVComponentBarButtonItem alloc] initWithCustomView:subscribeControl];
  subscribe.accessibilityLabel = @"订阅";
  self.subscribeControl = subscribeControl;
  self.subscribeBarButtonItem = subscribe;

  // The advance button doubles as the page counter, so there is one control for
  // both: it shows the current page and jumps when tapped.
  CIVPageButton *pageButton = [[CIVPageButton alloc] initWithTitle:@"1"];
  [pageButton addTarget:self action:@selector(jumpAction:) forControlEvents:UIControlEventTouchUpInside];
  self.pageNumberButton = pageButton;
  // Keep a strong reference before building the array: a weak property would read
  // back nil here because nothing else retains the item yet.
  UIBarButtonItem *advance = [[CIVComponentBarButtonItem alloc] initWithCustomView:pageButton];
  self.jumpBarButtonItem = advance;
  self.starButton = star;

  // The one-tap download action lives in the toolbar instead of floating over
  // the replies. Only shown when the thread is far enough from the end.
  CIVToolbarButton *downloadControl = [[CIVToolbarButton alloc] initWithTitle:@"下载" systemImageName:@"arrow.down.to.line" target:self action:@selector(massiveDownloadAction:)];
  downloadControl.accessibilityLabel = @"一键到底";
  self.downloadControl = downloadControl;
  self.massiveDownloadButton = downloadControl;
  UIBarButtonItem *download = [[CIVComponentBarButtonItem alloc] initWithCustomView:downloadControl];
  download.accessibilityLabel = @"一键到底";
  self.downloadBarButtonItem = download;

  // iOS 26 gives every custom-view bar item wrapper ~22pt of horizontal
  // spacing. Six items therefore overflow a 393pt toolbar and clip the page
  // button. Host all controls inside one stack view bar item so the group gets
  // one wrapper and the controls share the available width.
  UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[
    replyControl,
    starControl,
    subscribeControl,
    uploadControl,
    pageButton
  ]];
  stack.axis = UILayoutConstraintAxisHorizontal;
  stack.alignment = UIStackViewAlignmentCenter;
  stack.distribution = UIStackViewDistributionEqualSpacing;
  stack.spacing = 2;
  stack.translatesAutoresizingMaskIntoConstraints = NO;
  self.toolbarStackView = stack;
  self.toolbarStackWidthConstraint = [stack.widthAnchor constraintEqualToConstant:MAX(0, CGRectGetWidth([[UIScreen mainScreen] bounds]) - 22)];
  self.toolbarStackWidthConstraint.active = YES;
  [stack.heightAnchor constraintEqualToConstant:44].active = YES;
  self.toolbarGroupItem = [[UIBarButtonItem alloc] initWithCustomView:stack];

  [self applyDownloadItemVisibility:NO];

  UISwitch *poSwitch = [[UISwitch alloc] init];
  [poSwitch addTarget:self action:@selector(togglePOOnlyModeAction:) forControlEvents:UIControlEventValueChanged];
  poSwitch.onTintColor = [CIVPalette accent];
  poSwitch.accessibilityLabel = @"只看 PO";
  self.poOnlySwitch = poSwitch;

  UILabel *poLabel = [[UILabel alloc] init];
  poLabel.text = @"只看PO";
  poLabel.font = [CIVTypography secondaryEmphasis];
  poLabel.adjustsFontForContentSizeCategory = YES;
  poLabel.textColor = [CIVPalette ink];

  UIStackView *switchContainer = [[UIStackView alloc] initWithArrangedSubviews:@[poLabel, poSwitch]];
  switchContainer.axis = UILayoutConstraintAxisHorizontal;
  switchContainer.alignment = UIStackViewAlignmentCenter;
  switchContainer.spacing = 6;
  switchContainer.translatesAutoresizingMaskIntoConstraints = NO;
  [switchContainer.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
  switchContainer.accessibilityLabel = @"只看 PO";
  self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:switchContainer];

  self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
  [self buildNavigationTitleView];
}

- (void)buildNavigationTitleView {
  UILabel *titleLabel = [[UILabel alloc] init];
  titleLabel.font = [CIVTypography navTitle];
  titleLabel.adjustsFontForContentSizeCategory = YES;
  titleLabel.textColor = [CIVPalette ink];
  titleLabel.textAlignment = NSTextAlignmentCenter;
  titleLabel.numberOfLines = 1;
  self.navTitleLabel = titleLabel;

  UILabel *subtitleLabel = [[UILabel alloc] init];
  subtitleLabel.font = [CIVTypography caption];
  subtitleLabel.adjustsFontForContentSizeCategory = YES;
  subtitleLabel.textColor = [CIVPalette secondaryInk];
  subtitleLabel.textAlignment = NSTextAlignmentCenter;
  subtitleLabel.numberOfLines = 1;
  self.navSubtitleLabel = subtitleLabel;

  UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[titleLabel, subtitleLabel]];
  stack.axis = UILayoutConstraintAxisVertical;
  stack.alignment = UIStackViewAlignmentCenter;
  stack.spacing = 0;
  self.navTitleStack = stack;
  self.navigationItem.titleView = stack;
}

- (void)buildFloatingContainers {
  // The image-queue FAB mirrors Home: it stacks above the post-sender container
  // in the bottom-right corner, above the navigation toolbar.
  UIImageView *indicator = [[UIImageView alloc] init];
  indicator.translatesAutoresizingMaskIntoConstraints = NO;
  indicator.contentMode = UIViewContentModeScaleAspectFit;
  [self.downloadControl addSubview:indicator];
  [NSLayoutConstraint activateConstraints:@[
    [indicator.centerXAnchor constraintEqualToAnchor:self.downloadControl.centerXAnchor],
    [indicator.centerYAnchor constraintEqualToAnchor:self.downloadControl.centerYAnchor],
    [indicator.widthAnchor constraintEqualToConstant:22],
    [indicator.heightAnchor constraintEqualToConstant:22]
  ]];
  self.massiveDownloadIndicatorImageView = indicator;

  UIView *imageContainer = [[UIView alloc] init];
  imageContainer.translatesAutoresizingMaskIntoConstraints = NO;
  imageContainer.hidden = YES;
  [self.view addSubview:imageContainer];
  self.onScreenImageManagerViewContainer = imageContainer;

  UIView *postContainer = [[UIView alloc] init];
  postContainer.translatesAutoresizingMaskIntoConstraints = NO;
  [self.view addSubview:postContainer];
  self.postSenderViewContainer = postContainer;

  UILayoutGuide *safeArea = self.view.safeAreaLayoutGuide;
  [NSLayoutConstraint activateConstraints:@[
    [postContainer.trailingAnchor constraintEqualToAnchor:safeArea.trailingAnchor constant:-kThreadContainerTrailingInset],
    [postContainer.bottomAnchor constraintEqualToAnchor:safeArea.bottomAnchor constant:-kThreadContainerInset],
    [postContainer.widthAnchor constraintEqualToConstant:kThreadContainerSize],
    [postContainer.heightAnchor constraintEqualToConstant:kThreadContainerSize],

    [imageContainer.trailingAnchor constraintEqualToAnchor:postContainer.trailingAnchor],
    [imageContainer.bottomAnchor constraintEqualToAnchor:postContainer.topAnchor constant:-kThreadContainerInset],
    [imageContainer.widthAnchor constraintEqualToConstant:kThreadContainerSize],
    [imageContainer.heightAnchor constraintEqualToConstant:kThreadContainerSize]
  ]];
}

- (void)applyDownloadItemVisibility:(BOOL)visible {
  if (!self.replyBarButtonItem || !self.jumpBarButtonItem) {
    return;
  }
  if (self.downloadBarButtonItemShown == visible && self.toolbarItems.count) {
    return;
  }
  self.downloadBarButtonItemShown = visible;
  if (visible) {
    if (self.downloadControl.superview != self.toolbarStackView) {
      [self.toolbarStackView insertArrangedSubview:self.downloadControl atIndex:4];
    }
  } else if (self.downloadControl.superview == self.toolbarStackView) {
    [self.toolbarStackView removeArrangedSubview:self.downloadControl];
    [self.downloadControl removeFromSuperview];
  }
  self.toolbarItems = @[self.toolbarGroupItem];
  if (self.navigationController && self.isViewLoaded) {
    self.navigationController.toolbarItems = self.toolbarItems;
  }
  [self updateToolbarGroupLayout];
}

- (void)updateToolbarGroupLayout {
  if (!self.toolbarStackView || !self.toolbarStackWidthConstraint) {
    return;
  }
  CGFloat toolbarWidth = self.navigationController.toolbar.bounds.size.width;
  if (toolbarWidth <= 0 && self.view.window) {
    toolbarWidth = self.view.window.bounds.size.width;
  }
  if (toolbarWidth <= 0) {
    toolbarWidth = self.view.bounds.size.width;
  }
  if (toolbarWidth <= 0) {
    return;
  }
  // One custom view bar item receives ~11pt of wrapper inset on each side.
  CGFloat available = MAX(44, toolbarWidth - 22);
  CGSize unconstrained = CGSizeMake(CGFLOAT_MAX, 44);
  CGFloat replyWidth = MAX(72, [self.replyControl sizeThatFits:unconstrained].width);
  CGFloat starWidth = MAX(44, [self.starControl sizeThatFits:unconstrained].width);
  CGFloat subscribeWidth = MAX(44, [self.subscribeControl sizeThatFits:unconstrained].width);
  CGFloat shareWidth = MAX(44, [self.shareControl sizeThatFits:unconstrained].width);
  CGFloat downloadWidth = self.downloadBarButtonItemShown
      ? MAX(44, [self.downloadControl sizeThatFits:unconstrained].width)
      : 0;
  CGFloat pageWidth = [self.pageNumberButton normalLayoutWidth];
  NSInteger itemCount = self.downloadBarButtonItemShown ? 6 : 5;
  CGFloat required = replyWidth + starWidth + subscribeWidth + shareWidth + downloadWidth + pageWidth;
  CGFloat minimumSpacing = 2 * (itemCount - 1);
  BOOL compact = required + minimumSpacing > available + 0.5;
  if (compact != self.toolbarCompactLayout) {
    self.toolbarCompactLayout = compact;
    for (CIVToolbarButton *control in @[self.replyControl, self.starControl, self.subscribeControl, self.shareControl, self.downloadControl]) {
      [control setCompactIconOnly:compact];
    }
    self.replyMinWidthConstraint.constant = compact ? 44 : 72;
    [self.pageNumberButton setCompactLayout:compact];
  }
  self.toolbarStackView.spacing = compact ? 0 : 2;
  if (fabs(self.toolbarStackWidthConstraint.constant - available) > 0.5) {
    self.toolbarStackWidthConstraint.constant = available;
  }
}

#pragma mark - view controller life cycle.
- (void)viewDidLoad
{
    [super viewDidLoad];
    [self civ_sanitizeBarButtonLayout];
    // If self.thread is not ready, the whole view controller is not ready.
    if (self.thread) {
        [self commonInit];
    }
    if (!self.onScreenImageManagerViewController) {
        self.onScreenImageManagerViewController = [czzOnScreenImageManagerViewController new];
        [self civ_addChildViewController:self.onScreenImageManagerViewController
                             toContainer:self.onScreenImageManagerViewContainer];
    }
    __weak typeof(self) weakSelf = self;
    self.observation = [NSNotificationCenter.defaultCenter addObserverForName:settingsChangedNotification object:nil queue:nil usingBlock:^(NSNotification * _Nonnull note) {
        [weakSelf.threadTableView reloadData];
        [weakSelf updateImageManagerVisibility];
    }];
}

-(void)viewWillAppear:(BOOL)animated{
    [super viewWillAppear:animated];
    [self civ_sanitizeBarButtonLayout];
    self.navigationController.navigationBar.prefersLargeTitles = NO;
    self.navigationController.navigationBar.prefersLargeTitles = NO;
    // The navigation controller owns the toolbar it displays; a view controller's
    // own toolbarItems are only honoured when it hands them over.
    self.navigationController.toolbarItems = self.toolbarItems;
    // UI appearance.
    self.threadTableView.backgroundColor = [CIVPalette surface];
    self.view.backgroundColor = [CIVPalette canvas];
    [self updateImageManagerVisibility];
    [self updateNavigationTitle];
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
    [self updateToolbarGroupLayout];
}

- (void)updateImageManagerVisibility {
    self.onScreenImageManagerViewContainer.hidden = !settingCentre.shouldShowImageManagerButton;
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self.progressView viewDidAppear];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    [self.progressView viewDidDisapper];
}

- (void)commonInit {
  self.threadViewManager = [[czzThreadViewManager alloc] initWithParentThread:self.thread andForum:[self resolvedForum]];
  self.threadViewManager.delegate = self;
  // Run the one-time key migration whether or not recording is on, so old defaults
  // entries are converted rather than left behind forever.
  [czzThreadViewManager migrateLegacyRecordedPageNumbersIfNeeded];
  if (settingCentre.userDefRecordPageNumber) {
    [self.threadViewManager restorePreviousState];
  }
  if (self.initialPage > 0) {
    self.threadViewManager.pageNumber = MAX(1, self.initialPage);
  }
  // The manager for the table view.
  self.threadTableView.dataSource = self.threadTableViewManager;
  self.threadTableView.delegate = self.threadTableViewManager;
  
  // Thumbnail folder
  thumbnailFolder = [czzAppDelegate thumbnailFolder];
  imageViewerUtil = [czzImageViewerUtil new];
  // Post sender manager view controller.
  czzPostSenderManagerViewController *postSenderManagerViewController = [czzPostSenderManagerViewController new];
  [self civ_addChildViewController:postSenderManagerViewController
                       toContainer:self.postSenderViewContainer];
  
  //add the UIRefreshControl to uitableview
  self.refreshControl = [[czzAutoEndingRefreshControl alloc] init];
  [self.refreshControl addTarget:self action:@selector(dragOnRefreshControlAction:) forControlEvents:UIControlEventValueChanged];
  [self.threadTableView addSubview: self.refreshControl];
    
  if (NavigationManager.isInTransition) {
    NavigationManager.pushAnimationCompletionHandler = ^{
      [self.threadViewManager loadMoreThreads:self.threadViewManager.pageNumber];
    };
  } else {
    [self.threadViewManager loadMoreThreads:self.threadViewManager.pageNumber];
  }
}

- (void)dealloc {
    // Avoid calling deacllocated data source and delegate.
    self.threadTableView.dataSource = nil;
    self.threadTableView.delegate = nil;
    [self.threadViewManager stopAllOperation];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    if (self.observation) {
        [[NSNotificationCenter defaultCenter] removeObserver:self.observation];
        self.observation = nil;
    }
    // Remember the page the reader was on, but only when they asked us to. The
    // restore in commonInit is gated on the same setting, so the switch now
    // governs both reading and writing rather than silently recording forever.
    if (settingCentre.userDefRecordPageNumber) {
        [self.threadViewManager saveCurrentState];
    }
}


/*
 This method would update the contents related to the table view
 */
-(void)updateTableView {
  // Update bar buttons. The advance button shows the current page number.
  NSInteger currentPage = MAX(1, self.threadViewManager.pageNumber);
  NSInteger totalPages = MAX(1, self.threadViewManager.totalPages);
  BOOL poMode = self.poOnlySwitch.isOn || self.threadViewManager.shouldUseServerSidePOFilter;
  if (poMode) {
    // /Api/po's ReplyCount counts PO-authored replies, so the PO page count is
    // known. A thread whose OP has never replied has zero PO pages.
    NSInteger poTotalPages = MAX(0, self.threadViewManager.totalPages);
    if (poTotalPages <= 0) {
      [self.pageNumberButton setTitleText:@"PO 无回复"];
    } else {
      [self.pageNumberButton setTitleText:[NSString stringWithFormat:@"PO %ld / %ld", (long)currentPage, (long)poTotalPages]];
    }
  } else {
    [self.pageNumberButton setTitleText:totalPages > 1
        ? [NSString stringWithFormat:@"%ld / %ld", (long)currentPage, (long)totalPages]
        : [NSString stringWithFormat:@"%ld", (long)currentPage]];
  }
  
  // Star button image - on or off. civ_sanitizeBarButtonLayout replaces the bar
  // item's image with a custom view and nils the item's image, so the glyph has
  // to be set on the button inside the custom view.
  BOOL favourited = [favouriteManager isThreadFavourited:self.threadViewManager.parentThread];
  UIImage *starImage = favourited ? [UIImage imageNamed:@"solid_star.png"] : [UIImage imageNamed:@"star.png"];
  if ([self.starButton.customView isKindOfClass:[UIButton class]]) {
    [(UIButton *)self.starButton.customView setImage:starImage forState:UIControlStateNormal];
    [(UIButton *)self.starButton.customView setAccessibilityLabel:favourited ? @"已收藏" : @"收藏"];
  } else {
    self.starButton.image = starImage;
  }
  NSString *userID;
  if ([self.poOnlySwitch isOn]) {
    userID = self.threadViewManager.parentThread.UID;
  } else {
    userID = NULL;
  }
  [self.threadViewManager setOnlyShowUserID:userID];
  [self updateNavigationTitle];
  [self updateSubscribeButton];
  [self.threadTableViewManager reloadData];
  [self updateToolbarGroupLayout];
}

- (void)updateSubscribeButton {
  czzThread *parentThread = self.threadViewManager.parentThread ?: self.thread;
  BOOL subscribed = parentThread.ID > 0 && [[czzSubscriptionManager sharedManager] isSubscribedToThreadID:parentThread.ID];
  [self.subscribeControl setTitleText:subscribed ? @"已订阅" : @"订阅"];
  [self.subscribeControl setIcon:[CIVIcon imageWithSystemName:subscribed ? @"bell.fill" : @"bell" pointSize:18 weight:UIImageSymbolWeightMedium]];
  self.subscribeBarButtonItem.accessibilityLabel = subscribed ? @"取消订阅" : @"订阅";
  self.subscribeControl.accessibilityLabel = self.subscribeBarButtonItem.accessibilityLabel;
  [self updateToolbarGroupLayout];
}

- (void)subscribeAction:(id)sender {
  czzThread *parentThread = self.threadViewManager.parentThread ?: self.thread;
  if (parentThread.ID <= 0) {
    return;
  }
  czzSubscriptionManager *manager = [czzSubscriptionManager sharedManager];
  __weak typeof(self) weakSelf = self;
  if ([manager isSubscribedToThreadID:parentThread.ID]) {
    [manager unsubscribeThreadID:parentThread.ID completion:^(BOOL success, NSString *message) {
      if (success) {
        [czzBannerNotificationUtil displayMessage:@"已取消订阅" position:BannerNotificationPositionTop];
      } else {
        [czzBannerNotificationUtil displayMessage:message ?: @"取消订阅失败" position:BannerNotificationPositionTop];
      }
      [weakSelf updateSubscribeButton];
    }];
  } else {
    [manager subscribeToThread:parentThread completion:^(BOOL success, NSString *message) {
      if (success) {
        [czzBannerNotificationUtil displayMessage:@"已订阅本串" position:BannerNotificationPositionTop];
      } else {
        [czzBannerNotificationUtil displayMessage:message ?: @"订阅失败" position:BannerNotificationPositionTop];
      }
      [weakSelf updateSubscribeButton];
    }];
  }
}

- (void)updateNavigationTitle {
    if (!self.navTitleLabel) {
        return;
    }
    NSString *forumName = [self resolvedForum].name;
    if (!forumName.length) {
        forumName = @"串详情";
    }
    self.navTitleLabel.text = forumName;
    self.title = forumName;
    if (self.threadViewManager.parentThread) {
        self.navSubtitleLabel.text = [NSString stringWithFormat:@"No.%ld · %ld 条回复",
                                      (long)self.threadViewManager.parentThread.ID,
                                      (long)self.threadViewManager.parentThread.responseCount];
    } else {
        self.navSubtitleLabel.text = @"";
    }
}

- (czzForum *)resolvedForum {
    czzForum *forum = self.threadViewManager.forum;
    if (forum.name.length) {
        return forum;
    }
    czzThread *parentThread = self.threadViewManager.parentThread ?: self.thread;
    if (parentThread.fid > 0) {
        for (czzForum *candidate in [czzForumManager sharedManager].forums) {
            if (candidate.forumID == parentThread.fid) {
                return candidate;
            }
        }
    }
    return forum;
}

#pragma mark - Getters
- (czzThreadTableViewManager *)threadTableViewManager {
    if (!_threadTableViewManager) {
        _threadTableViewManager = [czzThreadTableViewManager new];
        _threadTableViewManager.threadViewManager = self.threadViewManager;
        _threadTableViewManager.threadTableView = self.threadTableView;
    }
    return _threadTableViewManager;
}

#pragma mark - setter
-(void)setThreadViewManager:(czzThreadViewManager *)viewManager {
    _threadViewManager = viewManager;
    if (viewManager) {
        // Update bar buttons. The advance button shows the loaded thread count until
        // a page number is known, and is hidden when there is nothing to show.
        NSInteger loadedCount = self.threadViewManager.threads.count;
        NSString *title = loadedCount > 0 ? [NSString stringWithFormat:@"%ld", (long)loadedCount] : nil;
        if (title.length) {
            [self.pageNumberButton setTitleText:title];
        }
        self.jumpBarButtonItem.enabled = loadedCount > 0;
        [self updateNavigationTitle];
        // Show the toolbar download action only when the thread is still at
        // least 3 pages from the end. lastObject is nil until the first page
        // arrives; treat that as no button.
        NSInteger currentPage = viewManager.threads.lastObject.pageNumber;
        NSInteger remainingPages = currentPage > 0 ? viewManager.totalPages - currentPage : 0;
        [self applyDownloadItemVisibility:currentPage > 0 && remainingPages >= 3];
    }
}

-(void)dragOnRefreshControlAction:(id)sender{
  [self refreshThread:self];
  [self updateTableView];
}

#pragma mark - jump to and download controls
-(void)PromptForJumpToPage{
    BOOL poMode = self.poOnlySwitch.isOn || self.threadViewManager.shouldUseServerSidePOFilter;
    NSInteger currentPage = MAX(1, self.threadViewManager.pageNumber);
    NSInteger poTotalPages = MAX(0, self.threadViewManager.totalPages);
    NSString *title = poMode
        ? (poTotalPages > 0
           ? [NSString stringWithFormat:@"PO 跳页: %ld / %ld", (long)currentPage, (long)poTotalPages]
           : @"PO 跳页")
        : [NSString stringWithFormat:@"跳页: %ld/%ld", (long)currentPage, (long)self.threadViewManager.totalPages];
    NSString *message = poMode
        ? (poTotalPages > 0 ? @"只看 PO 模式按 PO 页序跳转。" : @"当前没有 PO 回复。")
        : nil;
    UIAlertController *alertController = [UIAlertController alertControllerWithTitle:title
                                                                            message:message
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
            [weakSelf.threadViewManager jumpToPage:newPageNumber];
            [weakSelf updateTableView];
            [czzBannerNotificationUtil displayMessage:poMode
                ? [NSString stringWithFormat:@"跳到 PO 第 %ld 页...", (long)newPageNumber]
                : [NSString stringWithFormat:@"跳到第 %ld 页...", (long)newPageNumber]
                                             position:BannerNotificationPositionTop];
        } else {
            [czzBannerNotificationUtil displayMessage:@"页码无效..."
                                             position:BannerNotificationPositionTop];
        }
    }]];
    [self presentViewController:alertController animated:YES completion:nil];
}

-(void)refreshThread:(id)sender{
    [self.threadViewManager refresh];
    [self updateTableView];
}

#pragma mark - czzThreadViewManagerDelegate
- (void)homeViewManager:(czzHomeViewManager *)homeViewManager wantsToShowContentForThread:(czzThread *)thread {
    self.miniThreadView = [czzMiniThreadViewController new];
    self.miniThreadView.myThread = thread;
    self.miniThreadView.delegate = self;
    [self.miniThreadView modalShow];
}

- (void)homeViewManager:(czzHomeViewManager *)threadViewManager wantsToScrollToContentOffset:(CGPoint)offset {
    // If not CGPointZero
    if (!CGPointEqualToPoint(CGPointZero, offset) && self.threadTableView) {
        self.threadTableView.contentOffset = offset;
    }
}

- (void)homeViewManagerWantsToReload:(czzHomeViewManager *)manager {
    if (manager.threads.count) {
        [self updateTableView];
    }
}

-(void)viewManagerDownloadStateChanged:(czzHomeViewManager *)homeViewManager {
    if (homeViewManager.isDownloading) {
        [self startLoading];
    } else {
        [self stopLoading];
    }
    // Massive downloading - set images for the massive download indicator.
    if (self.threadViewManager.isMassiveDownloading) {
        if (!self.massiveDownloadIndicatorImageView.image)
            self.massiveDownloadIndicatorImageView.image = [UIImage animatedImageWithAnimatedGIFURL:[[NSBundle mainBundle] URLForResource:@"loading_bar_dot"
                                                                                                                        withExtension:@"gif"]];
    } else {
        self.massiveDownloadIndicatorImageView.image = nil;
    }
}

-(void)homeViewManager:(czzHomeViewManager *)threadViewManager downloadSuccessful:(BOOL)wasSuccessful {
    if (!wasSuccessful) {
        [self showWarning];
        NSString *message = threadViewManager.lastDownloadError.localizedDescription;
        if (message.length && ![message isEqualToString:@"下载失败"]) {
            [czzBannerNotificationUtil displayMessage:message position:BannerNotificationPositionTop];
        }
    }
}

-(void)homeViewManager:(czzHomeViewManager *)threadViewManager threadContentProcessed:(BOOL)wasSuccessul newThreads:(NSArray *)newThreads allThreads:(NSArray *)allThreads {
    if (wasSuccessul) {
        czzThreadViewManager *threadManager = (czzThreadViewManager *)threadViewManager;
        czzThread *parentThread = threadManager.parentThread ?: self.threadViewManager.parentThread;
        if (parentThread) {
            NSInteger perPage = MAX(1, settingCentre.response_per_page);
            if (threadManager.shouldUseServerSidePOFilter) {
                // parentThread is now the /Api/po root, whose responseCount is
                // the PO reply count. Subscription counts are whole-thread
                // counts, so keep using the preserved total. PO pages cannot be
                // mapped to a whole-thread ordinal; mark read at the last PO
                // page, and otherwise only refresh the known total.
                NSInteger totalReplies = MAX(0, threadManager.totalThreadReplyCount);
                if (totalReplies > 0) {
                    NSInteger poReplies = MAX(0, parentThread.responseCount);
                    NSInteger poTotalPages = poReplies > 0
                        ? (NSInteger)ceil((double)poReplies / (double)perPage)
                        : 0;
                    NSInteger loadedPage = MAX(1, threadManager.pageNumber);
                    BOOL isLastPOPage = poTotalPages > 0 && loadedPage >= poTotalPages;
                    NSInteger lastSeen = MAX(0, [[czzSubscriptionManager sharedManager] recordForThreadID:parentThread.ID].lastSeenReplyCount);
                    NSInteger seenThrough = isLastPOPage ? totalReplies : MIN(totalReplies, lastSeen);
                    [[czzSubscriptionManager sharedManager] recordReadProgressForThread:parentThread
                                                                              replyCount:totalReplies
                                                                             seenThrough:seenThrough
                                                                              markAllRead:isLastPOPage];
                }
            } else {
                NSInteger totalReplies = MAX(0, parentThread.responseCount);
                NSInteger totalPages = MAX(1, (NSInteger)ceil((double)totalReplies / (double)perPage));
                NSInteger loadedPage = MAX(1, threadManager.pageNumber);
                BOOL isLatestPage = loadedPage >= totalPages;
                NSInteger seenThrough = isLatestPage ? totalReplies : MIN(totalReplies, loadedPage * perPage);
                [[czzSubscriptionManager sharedManager] recordReadProgressForThread:parentThread
                                                                          replyCount:totalReplies
                                                                         seenThrough:seenThrough
                                                                          markAllRead:isLatestPage];
            }
        }
        if (newThreads.count) {
            self.threadViewManager = (czzThreadViewManager*)threadViewManager;
        }
    } else {
        [self showWarning];
    }
    [self updateTableView];
    // Reset the lastCellType back to default.
    self.threadTableView.lastCellType = czzThreadViewCommandStatusCellViewTypeLoadMore;
}

- (void)viewManagerContinousDownloadUpdated:(czzThreadViewManager *)viewManager {
    // A download of a page is completed, display it on screen.
    self.threadViewManager = viewManager;
    [self updateTableView];
}

- (void)viewManager:(czzThreadViewManager *)viewManager continousDownloadCompleted:(BOOL)success {
    // All threads downloaded, the handling of this event would be the same as a single page downloader event.
    [self homeViewManager:viewManager
   threadContentProcessed:success
               newThreads:viewManager.lastBatchOfThreads
               allThreads:viewManager.threads];
}

#pragma mark - UI button actions
- (IBAction)tappedOnLoadPreviousPage:(UIButton *)sender {
  if (self.threadViewManager.threads.count >= 2 && self.threadViewManager.threads[1].pageNumber > 1) {
    [self.threadViewManager loadPreviousPage];
  } else {
    [self refreshThread:self];
  }
  [self updateTableView];
}

- (IBAction)massiveDownloadAction:(id)sender {
    __weak typeof(self) weakSelf = self;
    if (self.threadViewManager.isMassiveDownloading) {
        // Stop massive download.
        UIAlertController *alertController = [UIAlertController alertControllerWithTitle:@"取消一键到底!"
                                                                                message:@"是否取消一键到底?"
                                                                         preferredStyle:UIAlertControllerStyleAlert];
        [alertController addAction:[UIAlertAction actionWithTitle:@"算了" style:UIAlertActionStyleCancel handler:nil]];
        [alertController addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
            [weakSelf.threadViewManager stopAllOperation];
        }]];
        [self presentViewController:alertController animated:YES completion:nil];
    } else if (self.threadViewManager.totalPages - self.threadViewManager.threads.lastObject.pageNumber >= 1){
        // Start massive download.
        UIAlertController *alertController = [UIAlertController alertControllerWithTitle:@"一键到底!"
                                                                                message:[NSString stringWithFormat:@"将加载%ld页内容,请确认!",
                                                                                         (long)(self.threadViewManager.totalPages - self.threadViewManager.threads.lastObject.pageNumber)]
                                                                         preferredStyle:UIAlertControllerStyleAlert];
        [alertController addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [alertController addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            [weakSelf.threadViewManager loadAll];
        }]];
        [self presentViewController:alertController animated:YES completion:nil];
    }
}

- (IBAction)replyAction:(id)sender {
    [czzReplyUtil replyMainThread:self.threadViewManager.parentThread];
}

- (IBAction)starAction:(id)sender {
    if (self.threadViewManager.parentThread) {
        if ([favouriteManager isThreadFavourited:self.threadViewManager.parentThread]) {
            // Already contained, remove instead.
            [favouriteManager removeFavourite:self.threadViewManager.parentThread];
            [AppDelegate showToast:@"已移除收藏"];
        } else {
            [favouriteManager addFavourite:self.threadViewManager.parentThread];
            [AppDelegate showToast:@"已加入收藏"];
        }
        [self updateTableView];
    }
}



- (IBAction)jumpAction:(id)sender {
    [self PromptForJumpToPage];
}


- (IBAction)shareAction:(id)sender {
    // Create the thread link - at the moment I am hardcoding it.
    czzThread *sharingThread = self.threadViewManager.parentThread;
    if (sharingThread) {
        NSString *sharingContent = sharingThread.content.string;
        // If the sharing content is longer than 40 characters, chuncate it.
        NSString *contentSummary = sharingContent.length > 100 ? [NSString stringWithFormat:@"%@...", [sharingContent substringToIndex:95]] : sharingContent;
        NSString *threadLink = [[settingCentre share_post_url] stringByReplacingOccurrencesOfString:kThreadID withString:[NSString stringWithFormat:@"%ld", (long)sharingThread.ID]];
        // If not nil, put a breakpoint at the end.
        if (contentSummary.length) {
            contentSummary = [contentSummary stringByAppendingString:@"\n"];
            contentSummary = [contentSummary stringByAppendingString:threadLink];
        } else {
            contentSummary = @"";
        }
        UIActivityViewController *activityViewController = [[UIActivityViewController alloc] initWithActivityItems:@[contentSummary]
                                                                                             applicationActivities:nil];
        if ([activityViewController respondsToSelector:@selector(popoverPresentationController)])
            activityViewController.popoverPresentationController.sourceView = self.view;
        [self presentViewController:activityViewController animated:YES completion:nil];
    }
}

- (void)applyPOOnlyModeEnabled:(BOOL)enabled {
    self.threadViewManager.shouldUseServerSidePOFilter = enabled;
    if (self.threadViewManager.parentThread.ID > 0) {
        // PO pages have different contents from normal pages, so always
        // restart from page 1 when toggling either way.
        [self.threadViewManager jumpToPage:1];
    }
}

- (IBAction)togglePOOnlyModeAction:(id)sender {
    [self applyPOOnlyModeEnabled:self.poOnlySwitch.isOn];
    [self updateTableView];
}

#pragma mark - Size change.
- (void)viewWillTransitionToSize:(CGSize)size withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)coordinator {
    [self.threadTableViewManager viewWillTransitionToSize];
    [super viewWillTransitionToSize:size withTransitionCoordinator:coordinator];
}

#pragma mark - czzMiniThreadViewControllerDelegate

- (void)miniThreadViewController:(czzMiniThreadViewController *)viewController didSelectedQuotedThread:(NSString *)threadID {
    [self.threadTableViewManager userTapInQuotedText:threadID];
}
@end
