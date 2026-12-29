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
    [self reloadContent];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationController.navigationBarHidden = NO;
    [self reloadContent];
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
    subtitleLabel.text = @"来源板块筛选只作用于当前已加载的时间线串。";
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
    if (!self.isViewLoaded || !self.view.window) {
        return;
    }
    [self reloadContent];
}

#pragma mark - Data

- (czzHomeViewManager *)resolvedHomeViewManager {
    return self.homeViewManager ?: [czzHomeViewManager sharedManager];
}

- (NSDictionary<NSNumber *, NSString *> *)sourceForumNames {
    NSMutableDictionary<NSNumber *, NSString *> *forumNames = [NSMutableDictionary new];
    for (czzForum *forum in [czzForumManager sharedManager].forums) {
        if (forum.name.length) {
            forumNames[@(forum.forumID)] = forum.name;
        }
    }
    NSMutableDictionary<NSNumber *, NSString *> *sources = [NSMutableDictionary new];
    for (czzThread *thread in [self resolvedHomeViewManager].latestResponses.threads) {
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
    NSDictionary<NSNumber *, NSString *> *sources = [self sourceForumNames];
    NSInteger selectedFID = homeManager.timelineSourceForumFilterID;
    if (sources.count > 0 && selectedFID > 0 && !sources[@(selectedFID)]) {
        homeManager.timelineSourceForumFilterID = 0;
        selectedFID = 0;
    }
    self.currentSourceForumNames = sources;
    self.currentSortedSourceForumIDs = [self sortedSourceForumIDsFromDictionary:sources];

    czzTimeline *timeline = [czzTimelineManager sharedManager].selectedTimeline;
    self.timelineNameLabel.text = [czzTimelineManager displayTitleForTimeline:timeline] ?: @"时间线";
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
        return 1;
    }
    return 1 + self.currentSortedSourceForumIDs.count;
}

- (NSString *)noticeText {
    czzTimeline *timeline = [czzTimelineManager sharedManager].selectedTimeline;
    return [timeline.notice stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == CIVTimelineSettingsSectionNotice) {
        return @"公告";
    }
    if (section == CIVTimelineSettingsSectionSourceForums) {
        return @"来源板块";
    }
    return nil;
}

- (NSString *)sourceForumFooterText {
    NSInteger selectedFID = [self resolvedHomeViewManager].timelineSourceForumFilterID;
    if (self.currentSourceForumNames.count > 0) {
        return @"仅筛选当前已加载的时间线串。";
    }
    if (selectedFID > 0) {
        return [NSString stringWithFormat:@"当前筛选：板块 %ld（时间线加载后生效）。", (long)selectedFID];
    }
    return @"当前时间线尚未加载。打开时间线后可按来源板块筛选。";
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    CIVTimelineSettingsSectionView *header = (CIVTimelineSettingsSectionView *)[tableView dequeueReusableHeaderFooterViewWithIdentifier:kTimelineSectionHeaderIdentifier];
    if (!header) {
        header = [[CIVTimelineSettingsSectionView alloc] initWithReuseIdentifier:kTimelineSectionHeaderIdentifier];
    }
    [header configureWithText:[self tableView:tableView titleForHeaderInSection:section]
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
        NSString *notice = [self noticeText];
        BOOL empty = notice.length == 0;
        [cell configureWithText:empty ? @"当前时间线暂无公告。" : notice isEmptyState:empty];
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
