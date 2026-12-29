//
//  czzTimelineSettingsViewController.m
//  CustomImageBoardViewer
//

#import "czzTimelineSettingsViewController.h"
#import "czzForum.h"
#import "czzForumManager.h"
#import "czzForumsViewController.h"
#import "czzHomeViewManager.h"
#import "czzThread.h"
#import "czzTimeline.h"
#import "czzTimelineManager.h"
#import "SlideNavigationController.h"
#import "CustomImageBoardViewer-Swift.h"

static NSString * const kTimelineNoticeCellIdentifier = @"CIVTimelineNoticeCell";
static NSString * const kTimelineFilterCellIdentifier = @"CIVTimelineFilterCell";
static NSString * const kTimelineSectionHeaderIdentifier = @"CIVTimelineSettingsHeader";
static NSString * const kTimelineSectionFooterIdentifier = @"CIVTimelineSettingsFooter";

static CGFloat const kTimelineSettingsLeadingInset = 16;
static CGFloat const kTimelineSettingsMinimumTrailingInset = 16;

static CGFloat CIVTimelineSettingsTrailingInset(void) {
    SlideNavigationController *slideNavigationController = [SlideNavigationController sharedInstance];
    if (!slideNavigationController) {
        return kTimelineSettingsMinimumTrailingInset;
    }
    CGFloat slideOffset = MAX(slideNavigationController.portraitSlideOffset,
                              slideNavigationController.landscapeSlideOffset);
    return slideOffset > 0 ? slideOffset + 12 : kTimelineSettingsMinimumTrailingInset;
}

typedef NS_ENUM(NSInteger, CIVTimelineSettingsSection) {
    CIVTimelineSettingsSectionNotice = 0,
    CIVTimelineSettingsSectionSourceForums = 1,
    CIVTimelineSettingsSectionCount = 2
};

@interface CIVTimelineNoticeCell : UITableViewCell
@property (strong, nonatomic) UILabel *bodyLabel;
- (void)configureWithText:(NSString *)text isEmptyState:(BOOL)isEmptyState;
@end

@implementation CIVTimelineNoticeCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.backgroundColor = [CIVPalette surface];
        self.contentView.backgroundColor = [CIVPalette surface];

        _bodyLabel = [[UILabel alloc] init];
        _bodyLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _bodyLabel.font = [CIVTypography body];
        _bodyLabel.adjustsFontForContentSizeCategory = YES;
        _bodyLabel.textColor = [CIVPalette ink];
        _bodyLabel.numberOfLines = 0;
        [self.contentView addSubview:_bodyLabel];

        [NSLayoutConstraint activateConstraints:@[
            [_bodyLabel.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:8],
            [_bodyLabel.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:kTimelineSettingsLeadingInset],
            [_bodyLabel.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-CIVTimelineSettingsTrailingInset()],
            [_bodyLabel.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-12]
        ]];
        self.contentView.layoutMargins = UIEdgeInsetsZero;
    }
    return self;
}

- (void)configureWithText:(NSString *)text isEmptyState:(BOOL)isEmptyState {
    self.bodyLabel.text = text;
    self.bodyLabel.textColor = isEmptyState ? [CIVPalette secondaryInk] : [CIVPalette ink];
    self.accessibilityLabel = text;
}

@end

@interface CIVTimelineFilterCell : UITableViewCell
@property (strong, nonatomic) UIView *pillView;
@property (strong, nonatomic) UILabel *titleLabel;
@property (strong, nonatomic) UIImageView *checkView;
- (void)configureWithTitle:(NSString *)title selected:(BOOL)selected;
@end

@implementation CIVTimelineFilterCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.backgroundColor = [CIVPalette surface];
        self.contentView.backgroundColor = [CIVPalette surface];

        _pillView = [[UIView alloc] init];
        _pillView.translatesAutoresizingMaskIntoConstraints = NO;
        _pillView.layer.cornerRadius = 12;
        _pillView.layer.cornerCurve = kCACornerCurveContinuous;
        [self.contentView addSubview:_pillView];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _titleLabel.font = [CIVTypography body];
        _titleLabel.adjustsFontForContentSizeCategory = YES;
        _titleLabel.textColor = [CIVPalette ink];
        _titleLabel.numberOfLines = 0;
        [_pillView addSubview:_titleLabel];

        _checkView = [[UIImageView alloc] initWithImage:[CIVIcon imageWithSystemName:@"checkmark" pointSize:14 weight:UIImageSymbolWeightSemibold]];
        _checkView.translatesAutoresizingMaskIntoConstraints = NO;
        _checkView.tintColor = [CIVPalette accentInk];
        _checkView.contentMode = UIViewContentModeScaleAspectFit;
        [_pillView addSubview:_checkView];

        [NSLayoutConstraint activateConstraints:@[
            [_pillView.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:2],
            [_pillView.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-2],
            [_pillView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:8],
            [_pillView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-CIVTimelineSettingsTrailingInset()],

            [_titleLabel.leadingAnchor constraintEqualToAnchor:_pillView.leadingAnchor constant:12],
            [_titleLabel.topAnchor constraintEqualToAnchor:_pillView.topAnchor constant:10],
            [_titleLabel.bottomAnchor constraintEqualToAnchor:_pillView.bottomAnchor constant:-10],
            [_titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_checkView.leadingAnchor constant:-8],

            [_checkView.trailingAnchor constraintEqualToAnchor:_pillView.trailingAnchor constant:-12],
            [_checkView.centerYAnchor constraintEqualToAnchor:_pillView.centerYAnchor],
            [_checkView.widthAnchor constraintEqualToConstant:18],
            [_checkView.heightAnchor constraintEqualToConstant:18],

            [self.contentView.heightAnchor constraintGreaterThanOrEqualToConstant:46]
        ]];
    }
    return self;
}

- (void)configureWithTitle:(NSString *)title selected:(BOOL)selected {
    self.titleLabel.text = title;
    if (selected) {
        self.pillView.backgroundColor = [CIVPalette accentSoft];
        self.titleLabel.textColor = [CIVPalette accentInk];
        self.checkView.hidden = NO;
        self.accessibilityLabel = [NSString stringWithFormat:@"%@，已选中", title];
        self.accessibilityTraits = UIAccessibilityTraitButton | UIAccessibilityTraitSelected;
    } else {
        self.pillView.backgroundColor = [UIColor clearColor];
        self.titleLabel.textColor = [CIVPalette ink];
        self.checkView.hidden = YES;
        self.accessibilityLabel = title;
        self.accessibilityTraits = UIAccessibilityTraitButton;
    }
}

@end

@interface CIVTimelineSettingsSectionView : UITableViewHeaderFooterView
@property (strong, nonatomic) UILabel *sectionLabel;
- (void)configureWithText:(NSString *)text color:(UIColor *)color;
@end

@implementation CIVTimelineSettingsSectionView

- (instancetype)initWithReuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithReuseIdentifier:reuseIdentifier];
    if (self) {
        self.contentView.backgroundColor = [CIVPalette surface];
        self.backgroundView = [[UIView alloc] init];
        self.backgroundView.backgroundColor = [CIVPalette surface];

        _sectionLabel = [[UILabel alloc] init];
        _sectionLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _sectionLabel.font = [CIVTypography caption];
        _sectionLabel.adjustsFontForContentSizeCategory = YES;
        _sectionLabel.textColor = [CIVPalette secondaryInk];
        _sectionLabel.numberOfLines = 0;
        [self.contentView addSubview:_sectionLabel];

        [NSLayoutConstraint activateConstraints:@[
            [_sectionLabel.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:8],
            [_sectionLabel.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:kTimelineSettingsLeadingInset],
            [_sectionLabel.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-CIVTimelineSettingsTrailingInset()],
            [_sectionLabel.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-4]
        ]];
    }
    return self;
}

- (void)configureWithText:(NSString *)text color:(UIColor *)color {
    self.sectionLabel.text = text;
    self.sectionLabel.textColor = color;
}

@end

@interface czzTimelineSettingsViewController ()
@property (strong, nonatomic) UIView *headerView;
@property (strong, nonatomic) UILabel *timelineNameLabel;
@property (strong, nonatomic) UILabel *timelineSubtitleLabel;
@property (strong, nonatomic) CIVButton *openTimelineButton;
@property (copy, nonatomic) NSDictionary<NSNumber *, NSString *> *currentSourceForumNames;
@property (copy, nonatomic) NSArray<NSNumber *> *currentSortedSourceForumIDs;
@property (assign, nonatomic) BOOL isFetchingTimelineList;
@property (strong, nonatomic) NSError *timelineListError;
@end

@implementation czzTimelineSettingsViewController

- (instancetype)init {
    return [self initWithStyle:UITableViewStylePlain];
}

- (instancetype)initWithStyle:(UITableViewStyle)style {
    self = [super initWithStyle:style];
    if (self) {
        _homeViewManager = [czzHomeViewManager sharedManager];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"时间线公告与筛选";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;

    self.tableView.backgroundColor = [CIVPalette surface];
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 52;
    self.tableView.sectionHeaderHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedSectionHeaderHeight = 34;
    self.tableView.sectionFooterHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedSectionFooterHeight = 34;

    [self.tableView registerClass:[CIVTimelineNoticeCell class] forCellReuseIdentifier:kTimelineNoticeCellIdentifier];
    [self.tableView registerClass:[CIVTimelineFilterCell class] forCellReuseIdentifier:kTimelineFilterCellIdentifier];
    [self buildHeaderView];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleTimelineChangeNotification:)
                                                 name:kForumPickedNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleTimelineChangeNotification:)
                                                 name:kSelectedTimelineDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleTimelineChangeNotification:)
                                                 name:kHomeViewManagerContentDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleSlideNavigationControllerDidReveal:)
                                                 name:SlideNavigationControllerDidReveal
                                               object:nil];
    [self reloadContent];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationController.navigationBarHidden = NO;
    [self reloadContent];
    if ([self shouldAutomaticallyLoadMissingData]) {
        [self loadMissingTimelineDataIfNeeded];
    }
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (!self.headerView || CGRectGetWidth(self.tableView.bounds) <= 0) {
        return;
    }
    CGFloat width = CGRectGetWidth(self.tableView.bounds);
    CGSize fitted = [self.headerView systemLayoutSizeFittingSize:CGSizeMake(width, 0)
                                  withHorizontalFittingPriority:UILayoutPriorityRequired
                                        verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    CGRect frame = self.headerView.frame;
    if (fabs(CGRectGetWidth(frame) - width) > 0.5 || fabs(CGRectGetHeight(frame) - fitted.height) > 0.5) {
        frame.size = CGSizeMake(width, fitted.height);
        self.headerView.frame = frame;
        [self.headerView layoutIfNeeded];
        self.tableView.tableHeaderView = self.headerView;
    }
}

- (void)buildHeaderView {
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
    header.backgroundColor = [CIVPalette surface];
    self.headerView = header;

    UILabel *nameLabel = [[UILabel alloc] init];
    nameLabel.translatesAutoresizingMaskIntoConstraints = NO;
    nameLabel.font = [CIVTypography sheetTitle];
    nameLabel.adjustsFontForContentSizeCategory = YES;
    nameLabel.textColor = [CIVPalette ink];
    nameLabel.numberOfLines = 0;
    self.timelineNameLabel = nameLabel;
    [header addSubview:nameLabel];

    UILabel *subtitleLabel = [[UILabel alloc] init];
    subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    subtitleLabel.font = [CIVTypography caption];
    subtitleLabel.adjustsFontForContentSizeCategory = YES;
    subtitleLabel.textColor = [CIVPalette secondaryInk];
    subtitleLabel.numberOfLines = 0;
    subtitleLabel.text = @"来源板块来自当前时间线已加载的所有页面。";
    self.timelineSubtitleLabel = subtitleLabel;
    [header addSubview:subtitleLabel];

    CIVButton *button = [CIVButton primaryButtonWithTitle:@"打开时间线" systemImageName:@"clock"];
    button.accessibilityIdentifier = @"timeline_open_button";
    [button addTarget:self action:@selector(openTimelineAction:) forControlEvents:UIControlEventTouchUpInside];
    self.openTimelineButton = button;
    [header addSubview:button];

    [NSLayoutConstraint activateConstraints:@[
        [nameLabel.topAnchor constraintEqualToAnchor:header.topAnchor constant:12],
        [nameLabel.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:kTimelineSettingsLeadingInset],
        [nameLabel.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-CIVTimelineSettingsTrailingInset()],

        [subtitleLabel.topAnchor constraintEqualToAnchor:nameLabel.bottomAnchor constant:4],
        [subtitleLabel.leadingAnchor constraintEqualToAnchor:nameLabel.leadingAnchor],
        [subtitleLabel.trailingAnchor constraintEqualToAnchor:nameLabel.trailingAnchor],

        [button.topAnchor constraintEqualToAnchor:subtitleLabel.bottomAnchor constant:10],
        [button.leadingAnchor constraintEqualToAnchor:nameLabel.leadingAnchor],
        [button.trailingAnchor constraintEqualToAnchor:nameLabel.trailingAnchor],
        [button.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-12]
    ]];
    self.tableView.tableHeaderView = header;
}

- (void)handleTimelineChangeNotification:(NSNotification *)notification {
    if (!self.isViewLoaded) {
        return;
    }
    [self reloadContent];
    BOOL timelineSelectionChanged =
        [notification.name isEqualToString:kSelectedTimelineDidChangeNotification] &&
        ![notification.userInfo[kTimelineChangeReasonKey] isEqualToString:kTimelineChangeReasonMetadata];
    if (timelineSelectionChanged && [self shouldAutomaticallyLoadMissingData]) {
        [self loadMissingTimelineDataIfNeeded];
    }
}

- (void)handleSlideNavigationControllerDidReveal:(NSNotification *)notification {
    if (!self.isViewLoaded) {
        return;
    }
    [self reloadContent];
    if ([self shouldAutomaticallyLoadMissingData]) {
        [self loadMissingTimelineDataIfNeeded];
    }
}

#pragma mark - Data

- (czzHomeViewManager *)resolvedHomeViewManager {
    return self.homeViewManager ?: [czzHomeViewManager sharedManager];
}

- (BOOL)shouldAutomaticallyLoadMissingData {
    // Unit tests and UNITTEST builds opt in explicitly through
    // loadMissingTimelineDataIfNeeded so opening the page never starts an
    // unexpected network request.
    if (NSClassFromString(@"XCTestCase") != nil) {
        return NO;
    }
#ifdef UNITTEST
    return NO;
#else
    return YES;
#endif
}

- (BOOL)hasCachedTimelineList {
    return [czzTimelineManager sharedManager].cachedTimelines.count > 0;
}

- (NSError *)timelinePageLoadError {
    return [self resolvedHomeViewManager].timelineLoadError;
}

- (BOOL)hasLoadError {
    return self.timelineListError != nil || [self timelinePageLoadError] != nil;
}

- (NSString *)loadErrorMessage {
    NSMutableArray<NSString *> *messages = [NSMutableArray new];
    if (self.timelineListError) {
        NSString *description = self.timelineListError.localizedDescription.length
            ? self.timelineListError.localizedDescription
            : @"未知错误";
        [messages addObject:[NSString stringWithFormat:@"时间线列表加载失败：%@", description]];
    }
    NSError *timelineError = [self timelinePageLoadError];
    if (timelineError) {
        NSString *description = timelineError.localizedDescription.length
            ? timelineError.localizedDescription
            : @"未知错误";
        [messages addObject:[NSString stringWithFormat:@"时间线内容加载失败：%@", description]];
    }
    if (!messages.count) {
        return nil;
    }
    return [[messages componentsJoinedByString:@"\n"] stringByAppendingString:@"\n点击重试"];
}

- (void)beginTimelineListFetch {
    self.isFetchingTimelineList = YES;
    self.timelineListError = nil;
    __weak typeof(self) weakSelf = self;
    [[czzTimelineManager sharedManager] fetchTimelineListWithCompletion:^(NSArray<czzTimeline *> *timelines, NSError *error) {
        czzTimelineSettingsViewController *strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        strongSelf.isFetchingTimelineList = NO;
        strongSelf.timelineListError = error;
        [strongSelf reloadContent];
    }];
}

- (void)loadMissingTimelineDataIfNeeded {
    if (!self.isViewLoaded) {
        return;
    }
    czzTimelineManager *timelineManager = [czzTimelineManager sharedManager];
    BOOL startedListFetch = NO;
    if (![timelineManager hasFreshCachedTimelines] && !self.isFetchingTimelineList) {
        [self beginTimelineListFetch];
        startedListFetch = YES;
    }
    BOOL startedPageLoad = [[self resolvedHomeViewManager] loadTimelineFirstPageIfNeeded];
    if (startedListFetch || startedPageLoad || self.isFetchingTimelineList) {
        [self reloadContent];
    }
}

- (void)retryTimelineLoading {
    if (!self.isViewLoaded) {
        return;
    }
    czzTimelineManager *timelineManager = [czzTimelineManager sharedManager];
    czzHomeViewManager *homeManager = [self resolvedHomeViewManager];
    BOOL startedListFetch = NO;
    if ((self.timelineListError || ![timelineManager hasFreshCachedTimelines]) && !self.isFetchingTimelineList) {
        [self beginTimelineListFetch];
        startedListFetch = YES;
    }
    BOOL startedPageLoad = NO;
    if (homeManager.timelineLoadError ||
        (![homeManager hasLoadedTimelineDataForTimelineID:timelineManager.selectedTimelineID] && !homeManager.isLoadingTimeline)) {
        startedPageLoad = [homeManager retryTimelineLoad];
    }
    if (startedListFetch || startedPageLoad) {
        [self reloadContent];
    }
}

- (NSDictionary<NSNumber *, NSString *> *)sourceForumNames {
    NSMutableDictionary<NSNumber *, NSString *> *forumNames = [NSMutableDictionary new];
    for (czzForum *forum in [czzForumManager sharedManager].forums) {
        if (forum.name.length) {
            forumNames[@(forum.forumID)] = forum.name;
        }
    }
    czzHomeViewManager *homeManager = [self resolvedHomeViewManager];
    NSMutableDictionary<NSNumber *, NSString *> *sources = [NSMutableDictionary new];
    for (NSNumber *key in homeManager.timelineLoadedSourceForumIDs) {
        if (key.integerValue <= 0) {
            continue;
        }
        if (!sources[key]) {
            sources[key] = forumNames[key] ?: [NSString stringWithFormat:@"板块 %ld", (long)key.integerValue];
        }
    }
    NSInteger selectedFID = homeManager.timelineSourceForumFilterID;
    if (selectedFID > 0) {
        NSNumber *selectedKey = @(selectedFID);
        if (!sources[selectedKey]) {
            sources[selectedKey] = forumNames[selectedKey] ?: [NSString stringWithFormat:@"板块 %ld", (long)selectedFID];
        }
    }
    return sources.copy;
}

- (NSArray<NSNumber *> *)sortedSourceForumIDsFromDictionary:(NSDictionary<NSNumber *, NSString *> *)sources {
    return [sources.allKeys sortedArrayUsingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) {
        return [sources[a] compare:sources[b]];
    }];
}

- (NSArray<NSNumber *> *)sortedSourceForumIDs {
    NSDictionary<NSNumber *, NSString *> *sources = [self sourceForumNames];
    return [self sortedSourceForumIDsFromDictionary:sources];
}

- (void)reloadContent {
    if (!self.isViewLoaded) {
        return;
    }
    czzHomeViewManager *homeManager = [self resolvedHomeViewManager];
    [homeManager syncTimelineSelectionIfNeeded];
    NSDictionary<NSNumber *, NSString *> *sources = [self sourceForumNames];
    self.currentSourceForumNames = sources;
    self.currentSortedSourceForumIDs = [self sortedSourceForumIDsFromDictionary:sources];

    czzTimeline *timeline = [czzTimelineManager sharedManager].selectedTimeline;
    self.timelineNameLabel.text = [czzTimelineManager displayTitleForTimeline:timeline] ?: @"时间线";
    if (self.isFetchingTimelineList && [self hasCachedTimelineList]) {
        self.timelineSubtitleLabel.text = @"正在刷新时间线公告和来源板块…";
    } else if (homeManager.isLoadingTimeline) {
        self.timelineSubtitleLabel.text = @"正在加载当前时间线…";
    } else {
        self.timelineSubtitleLabel.text = @"来源板块来自当前时间线已加载的所有页面。";
    }
    BOOL timelineMode = homeManager.isShowingLatestResponse;
    [self.openTimelineButton setTitleText:timelineMode ? @"返回时间线" : @"打开时间线"];
    [self.openTimelineButton setSymbolName:timelineMode ? @"arrow.right.circle" : @"clock"];

    [self.tableView reloadData];
    [self.view setNeedsLayout];
}

- (void)applySourceForumFilterID:(NSInteger)filterID {
    czzHomeViewManager *homeManager = [self resolvedHomeViewManager];
    homeManager.timelineSourceForumFilterID = MAX(0, filterID);
    if (!homeManager.isShowingLatestResponse) {
        [homeManager showTimelinePreservingSourceForumFilter];
    }
    [self reloadContent];
}

- (void)selectSourceForumFilterID:(NSInteger)filterID {
    [self applySourceForumFilterID:filterID];
}

#pragma mark - Actions

- (IBAction)openTimelineAction:(id)sender {
    czzHomeViewManager *homeManager = [self resolvedHomeViewManager];
    if (!homeManager.isShowingLatestResponse) {
        [homeManager showTimelinePreservingSourceForumFilter];
    }
    UINavigationController *navigationController = self.navigationController;
    if (navigationController) {
        [navigationController popToRootViewControllerAnimated:NO];
    }
    SlideNavigationController *slideNavigationController = [SlideNavigationController sharedInstance];
    if (slideNavigationController && [slideNavigationController isMenuOpen]) {
        [slideNavigationController closeMenuWithCompletion:nil];
    }
}

#pragma mark - Table view

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return CIVTimelineSettingsSectionCount;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == CIVTimelineSettingsSectionNotice) {
        return [self hasLoadError] ? 2 : 1;
    }
    return 1 + self.currentSortedSourceForumIDs.count;
}

- (NSString *)noticeText {
    if (self.isFetchingTimelineList && ![self hasCachedTimelineList]) {
        return @"正在加载时间线公告…";
    }
    if (self.timelineListError && ![self hasCachedTimelineList]) {
        return @"时间线公告加载失败。";
    }
    czzTimeline *timeline = [czzTimelineManager sharedManager].selectedTimeline;
    return [timeline.notice stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
}

- (BOOL)noticeIsPlaceholder {
    if (self.isFetchingTimelineList && ![self hasCachedTimelineList]) {
        return YES;
    }
    if (self.timelineListError && ![self hasCachedTimelineList]) {
        return YES;
    }
    return [self noticeText].length == 0;
}

- (NSString *)sectionTitleForSection:(NSInteger)section {
    if (section == CIVTimelineSettingsSectionNotice) {
        return @"公告";
    }
    if (section == CIVTimelineSettingsSectionSourceForums) {
        return @"来源板块";
    }
    return nil;
}

- (NSString *)sourceForumFooterText {
    czzHomeViewManager *homeManager = [self resolvedHomeViewManager];
    NSInteger selectedFID = homeManager.timelineSourceForumFilterID;
    NSInteger selectedTimelineID = [czzTimelineManager sharedManager].selectedTimelineID;
    BOOL hasLoadedPages = homeManager.timelineLoadedSourceForumIDs.count > 0;
    BOOL timelineLoaded = [homeManager hasLoadedTimelineDataForTimelineID:selectedTimelineID];
    if (homeManager.isLoadingTimeline) {
        return hasLoadedPages
            ? @"正在加载更多来源板块…"
            : @"正在加载时间线…";
    }
    if (self.isFetchingTimelineList && ![self hasCachedTimelineList] && self.currentSourceForumNames.count == 0) {
        return @"正在加载时间线…";
    }
    if (timelineLoaded && self.currentSourceForumNames.count > 0) {
        return @"来源板块来自当前时间线已加载的所有页面。";
    }
    if (selectedFID > 0) {
        return [NSString stringWithFormat:@"当前筛选：板块 %ld（等待当前时间线加载）。", (long)selectedFID];
    }
    if (timelineLoaded) {
        return @"当前已加载页面没有可筛选的来源板块。";
    }
    if ([self hasLoadError]) {
        return @"时间线加载失败，点击上方提示重试。";
    }
    return @"当前时间线尚未加载。打开时间线后可按来源板块筛选。";
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    CIVTimelineSettingsSectionView *header = (CIVTimelineSettingsSectionView *)[tableView dequeueReusableHeaderFooterViewWithIdentifier:kTimelineSectionHeaderIdentifier];
    if (!header) {
        header = [[CIVTimelineSettingsSectionView alloc] initWithReuseIdentifier:kTimelineSectionHeaderIdentifier];
    }
    [header configureWithText:[self sectionTitleForSection:section]
                        color:[CIVPalette secondaryInk]];
    return header;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return UITableViewAutomaticDimension;
}

- (UIView *)tableView:(UITableView *)tableView viewForFooterInSection:(NSInteger)section {
    if (section != CIVTimelineSettingsSectionSourceForums) {
        return nil;
    }
    CIVTimelineSettingsSectionView *footer = (CIVTimelineSettingsSectionView *)[tableView dequeueReusableHeaderFooterViewWithIdentifier:kTimelineSectionFooterIdentifier];
    if (!footer) {
        footer = [[CIVTimelineSettingsSectionView alloc] initWithReuseIdentifier:kTimelineSectionFooterIdentifier];
    }
    [footer configureWithText:[self sourceForumFooterText]
                        color:[CIVPalette tertiaryInk]];
    return footer;
}

- (CGFloat)tableView:(UITableView *)tableView heightForFooterInSection:(NSInteger)section {
    return section == CIVTimelineSettingsSectionSourceForums ? UITableViewAutomaticDimension : 0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == CIVTimelineSettingsSectionNotice) {
        CIVTimelineNoticeCell *cell = [tableView dequeueReusableCellWithIdentifier:kTimelineNoticeCellIdentifier forIndexPath:indexPath];
        if (indexPath.row > 0) {
            cell.selectionStyle = UITableViewCellSelectionStyleDefault;
            NSString *errorText = [self loadErrorMessage] ?: @"加载失败，点击重试。";
            [cell configureWithText:errorText isEmptyState:NO];
            cell.accessibilityTraits = UIAccessibilityTraitButton;
            return cell;
        }
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.accessibilityTraits = UIAccessibilityTraitStaticText;
        NSString *notice = [self noticeText];
        BOOL empty = notice.length == 0;
        BOOL placeholder = empty || [self noticeIsPlaceholder];
        [cell configureWithText:empty ? @"当前时间线暂无公告。" : notice isEmptyState:placeholder];
        return cell;
    }

    CIVTimelineFilterCell *cell = [tableView dequeueReusableCellWithIdentifier:kTimelineFilterCellIdentifier forIndexPath:indexPath];
    NSInteger selectedFID = [self resolvedHomeViewManager].timelineSourceForumFilterID;
    if (indexPath.row == 0) {
        [cell configureWithTitle:@"全部" selected:selectedFID == 0];
        return cell;
    }
    NSInteger index = indexPath.row - 1;
    if (index < (NSInteger)self.currentSortedSourceForumIDs.count) {
        NSNumber *fid = self.currentSortedSourceForumIDs[index];
        NSString *name = self.currentSourceForumNames[fid] ?: [NSString stringWithFormat:@"板块 %ld", (long)fid.integerValue];
        [cell configureWithTitle:name selected:selectedFID == fid.integerValue];
    } else {
        [cell configureWithTitle:@"" selected:NO];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == CIVTimelineSettingsSectionNotice) {
        if (indexPath.row > 0 && [self hasLoadError]) {
            [self retryTimelineLoading];
        }
        return;
    }
    if (indexPath.section != CIVTimelineSettingsSectionSourceForums) {
        return;
    }
    if (indexPath.row == 0) {
        [self selectSourceForumFilterID:0];
        return;
    }
    NSInteger index = indexPath.row - 1;
    if (index >= 0 && index < (NSInteger)self.currentSortedSourceForumIDs.count) {
        [self selectSourceForumFilterID:self.currentSortedSourceForumIDs[index].integerValue];
    }
}

@end
