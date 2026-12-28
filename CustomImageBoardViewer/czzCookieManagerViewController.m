//
//  czzCookieManagerViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 25/01/2015.
//  Copyright (c) 2015 Craig. All rights reserved.
//

#import "czzCookieManagerViewController.h"
#import "czzCookieManager.h"
#import "czzSettingsCentre.h"
#import "czzAppDelegate.h"
#import "czzBannerNotificationUtil.h"
#import "UIApplication+Util.h"
#import "czzMyPostsManager.h"
#import "czzAccountLoginViewController.h"
#import "CustomImageBoardViewer-Swift.h"

static NSString * const kCookieInfoCellIdentifier = @"CIVCookieInfoCell";

@interface CIVCookieInfoCell : UITableViewCell
@property (strong, nonatomic) UILabel *nameLabel;
@property (strong, nonatomic) CIVBadgeLabel *statusBadge;
@property (strong, nonatomic) UIButton *duplicateButton;
@property (strong, nonatomic) UILabel *valueLabel;
@property (strong, nonatomic) UILabel *domainLabel;
@property (copy, nonatomic) void (^copyActionHandler)(void);
- (void)configureWithCookie:(NSHTTPCookie *)cookie inUse:(BOOL)inUse archived:(BOOL)archived;
@end

@implementation CIVCookieInfoCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.backgroundColor = [CIVPalette surface];
        self.contentView.backgroundColor = [CIVPalette surface];
        self.selectionStyle = UITableViewCellSelectionStyleDefault;

        _nameLabel = [[UILabel alloc] init];
        _nameLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _nameLabel.font = [CIVTypography secondaryEmphasis];
        _nameLabel.adjustsFontForContentSizeCategory = YES;
        _nameLabel.textColor = [CIVPalette ink];
        [self.contentView addSubview:_nameLabel];

        _statusBadge = [CIVBadgeLabel successBadgeWithText:@"使用中"];
        [self.contentView addSubview:_statusBadge];

        _duplicateButton = [UIButton buttonWithType:UIButtonTypeSystem];
        _duplicateButton.translatesAutoresizingMaskIntoConstraints = NO;
        [_duplicateButton setImage:[CIVIcon imageWithSystemName:@"doc.on.doc" pointSize:15 weight:UIImageSymbolWeightMedium] forState:UIControlStateNormal];
        _duplicateButton.tintColor = [CIVPalette secondaryInk];
        _duplicateButton.accessibilityLabel = @"复制饼干数值";
        _duplicateButton.accessibilityTraits = UIAccessibilityTraitButton;
        [_duplicateButton addTarget:self action:@selector(copyTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.contentView addSubview:_duplicateButton];

        _valueLabel = [[UILabel alloc] init];
        _valueLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _valueLabel.font = [CIVTypography monoSmall];
        _valueLabel.adjustsFontForContentSizeCategory = YES;
        _valueLabel.textColor = [CIVPalette ink];
        _valueLabel.numberOfLines = 1;
        _valueLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
        [self.contentView addSubview:_valueLabel];

        _domainLabel = [[UILabel alloc] init];
        _domainLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _domainLabel.font = [CIVTypography caption];
        _domainLabel.adjustsFontForContentSizeCategory = YES;
        _domainLabel.textColor = [CIVPalette secondaryInk];
        _domainLabel.numberOfLines = 1;
        [self.contentView addSubview:_domainLabel];

        [NSLayoutConstraint activateConstraints:@[
            [_nameLabel.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:14],
            [_nameLabel.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:12],
            [_statusBadge.leadingAnchor constraintEqualToAnchor:_nameLabel.trailingAnchor constant:8],
            [_statusBadge.centerYAnchor constraintEqualToAnchor:_nameLabel.centerYAnchor],
            [_statusBadge.trailingAnchor constraintLessThanOrEqualToAnchor:_duplicateButton.leadingAnchor constant:-8],
            [_duplicateButton.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-8],
            [_duplicateButton.centerYAnchor constraintEqualToAnchor:_nameLabel.centerYAnchor],
            [_duplicateButton.widthAnchor constraintEqualToConstant:44],
            [_duplicateButton.heightAnchor constraintEqualToConstant:44],
            [_valueLabel.leadingAnchor constraintEqualToAnchor:_nameLabel.leadingAnchor],
            [_valueLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.contentView.trailingAnchor constant:-14],
            [_valueLabel.topAnchor constraintEqualToAnchor:_nameLabel.bottomAnchor constant:7],
            [_domainLabel.leadingAnchor constraintEqualToAnchor:_nameLabel.leadingAnchor],
            [_domainLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.contentView.trailingAnchor constant:-14],
            [_domainLabel.topAnchor constraintEqualToAnchor:_valueLabel.bottomAnchor constant:6],
            [_domainLabel.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-12]
        ]];
    }
    return self;
}

- (void)configureWithCookie:(NSHTTPCookie *)cookie inUse:(BOOL)inUse archived:(BOOL)archived {
    NSString *displayName = cookie.comment;
    if (!displayName.length) {
        for (NSHTTPCookie *archivedCookie in [czzCookieManager sharedInstance].archivedCookies) {
            if ([archivedCookie.value isEqualToString:cookie.value] && archivedCookie.comment.length) {
                displayName = archivedCookie.comment;
                break;
            }
        }
    }
    if (!displayName.length) {
        displayName = cookie.name.length ? cookie.name : @"cookie";
    }
    self.nameLabel.text = displayName;
    self.statusBadge.hidden = !(inUse && !archived);
    self.valueLabel.text = cookie.value;
    NSDateFormatter *formatter = [NSDateFormatter new];
    formatter.dateFormat = @"dd/MMM/yyyy";
    NSString *expiry = cookie.expiresDate ? [formatter stringFromDate:cookie.expiresDate] : @"会话饼干";
    self.domainLabel.text = [NSString stringWithFormat:@"%@ · 有效至 %@", cookie.domain ?: @"www.nmbxd1.com", expiry];
    self.accessibilityLabel = [NSString stringWithFormat:@"%@，%@，%@", displayName, archived ? @"保鲜区" : @"当前使用", self.valueLabel.text];
}

- (void)copyTapped {
    if (self.copyActionHandler) {
        self.copyActionHandler();
    }
}

@end

@interface czzCookieManagerViewController () <UITableViewDataSource, UITableViewDelegate>
@property czzCookieManager *cookieManager;
@property (nonatomic, strong) NSHTTPCookie *selectedCookie;
@property NSArray *cookiesDataSource;
@property (strong, nonatomic) UIView *headerView;
@property (strong, nonatomic) UIView *footerView;
@property (strong, nonatomic) UIView *archiveRow;
@property (strong, nonatomic) NSLayoutConstraint *archiveRowHeightConstraint;
@property (strong, nonatomic) UILabel *archiveCountLabel;
@property (strong, nonatomic) UILabel *countLabel;
- (void)presentPasteCookieAlert;
@end

@implementation czzCookieManagerViewController
@synthesize cookieManagerTableView;
@synthesize cookieManager;
@synthesize cookiesDataSource;
@synthesize cookieManagerSegmentControl;
@synthesize saveCookieBarButtonItem;

- (void)viewDidLoad {
    [super viewDidLoad];
    cookieManager = CookieManager;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;

    UISegmentedControl *segmentControl = [[UISegmentedControl alloc] initWithItems:@[@"新鲜", @"保鲜"]];
    segmentControl.selectedSegmentIndex = 0;
    [segmentControl addTarget:self action:@selector(cookieManagerSegmentControlAction:) forControlEvents:UIControlEventValueChanged];
    [CIVStyle styleSegmentedControl:segmentControl];
    self.navigationItem.titleView = segmentControl;
    self.cookieManagerSegmentControl = segmentControl;

    UIButton *addControl = [UIButton buttonWithType:UIButtonTypeSystem];
    addControl.frame = CGRectMake(0, 0, 36, 36);
    [addControl setImage:[CIVIcon imageWithSystemName:@"plus" pointSize:17 weight:UIImageSymbolWeightSemibold] forState:UIControlStateNormal];
    addControl.tintColor = [CIVPalette accent];
    addControl.accessibilityLabel = @"扫描或导入饼干";
    addControl.accessibilityTraits = UIAccessibilityTraitButton;
    [addControl addTarget:self action:@selector(addCookieAction:) forControlEvents:UIControlEventTouchUpInside];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:addControl];

    [self buildHeaderAndFooter];
    [self refreshData];
}

- (void)loadView {
    UIView *rootView = [[UIView alloc] init];
    rootView.backgroundColor = [CIVPalette canvas];
    self.view = rootView;

    UITableView *tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    tableView.translatesAutoresizingMaskIntoConstraints = NO;
    tableView.backgroundColor = [CIVPalette canvas];
    tableView.separatorColor = [CIVPalette line];
    tableView.rowHeight = UITableViewAutomaticDimension;
    tableView.estimatedRowHeight = 92;
    tableView.dataSource = self;
    tableView.delegate = self;
    [tableView registerClass:[CIVCookieInfoCell class] forCellReuseIdentifier:kCookieInfoCellIdentifier];
    [rootView addSubview:tableView];
    self.cookieManagerTableView = tableView;

    UILayoutGuide *safeArea = rootView.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [tableView.topAnchor constraintEqualToAnchor:safeArea.topAnchor],
        [tableView.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor],
        [tableView.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor],
        [tableView.bottomAnchor constraintEqualToAnchor:safeArea.bottomAnchor]
    ]];
}

- (void)buildHeaderAndFooter {
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 92)];
    header.backgroundColor = [CIVPalette canvas];
    CIVCalloutView *callout = [CIVCalloutView infoCalloutWithText:@"饼干用于识别发帖身份，相当于登录凭证。请勿把饼干或二维码分享给陌生人。"];
    [header addSubview:callout];
    [NSLayoutConstraint activateConstraints:@[
        [callout.topAnchor constraintEqualToAnchor:header.topAnchor constant:8],
        [callout.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:16],
        [callout.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-16],
        [callout.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-4]
    ]];
    self.headerView = header;
    self.cookieManagerTableView.tableHeaderView = header;

    UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 118)];
    footer.backgroundColor = [CIVPalette canvas];

    UIView *archiveRow = [[UIView alloc] init];
    archiveRow.translatesAutoresizingMaskIntoConstraints = NO;
    archiveRow.backgroundColor = [CIVPalette surface];
    archiveRow.layer.cornerRadius = 16;
    archiveRow.layer.cornerCurve = kCACornerCurveContinuous;
    archiveRow.layer.borderWidth = 0.75;
    archiveRow.layer.borderColor = [CIVPalette line].CGColor;
    archiveRow.clipsToBounds = YES;
    archiveRow.hidden = YES;
    [footer addSubview:archiveRow];
    self.archiveRow = archiveRow;

    UIView *archiveIconContainer = [[UIView alloc] init];
    archiveIconContainer.translatesAutoresizingMaskIntoConstraints = NO;
    archiveIconContainer.backgroundColor = [CIVPalette surface2];
    archiveIconContainer.layer.cornerRadius = 10;
    archiveIconContainer.layer.cornerCurve = kCACornerCurveContinuous;
    [archiveRow addSubview:archiveIconContainer];
    UIImageView *archiveIcon = [[UIImageView alloc] initWithImage:[CIVIcon imageWithSystemName:@"archivebox" pointSize:17 weight:UIImageSymbolWeightMedium]];
    archiveIcon.translatesAutoresizingMaskIntoConstraints = NO;
    archiveIcon.tintColor = [CIVPalette secondaryInk];
    archiveIcon.contentMode = UIViewContentModeScaleAspectFit;
    [archiveIconContainer addSubview:archiveIcon];

    UILabel *archiveTitle = [[UILabel alloc] init];
    archiveTitle.translatesAutoresizingMaskIntoConstraints = NO;
    archiveTitle.font = [CIVTypography secondaryEmphasis];
    archiveTitle.adjustsFontForContentSizeCategory = YES;
    archiveTitle.textColor = [CIVPalette ink];
    archiveTitle.text = @"保鲜区";
    [archiveRow addSubview:archiveTitle];

    UILabel *archiveCount = [[UILabel alloc] init];
    archiveCount.translatesAutoresizingMaskIntoConstraints = NO;
    archiveCount.font = [CIVTypography caption];
    archiveCount.adjustsFontForContentSizeCategory = YES;
    archiveCount.textColor = [CIVPalette secondaryInk];
    [archiveRow addSubview:archiveCount];
    self.archiveCountLabel = archiveCount;

    UIImageView *archiveChevron = [[UIImageView alloc] initWithImage:[CIVIcon imageWithSystemName:@"chevron.right" pointSize:13 weight:UIImageSymbolWeightSemibold]];
    archiveChevron.translatesAutoresizingMaskIntoConstraints = NO;
    archiveChevron.tintColor = [CIVPalette tertiaryInk];
    archiveChevron.contentMode = UIViewContentModeScaleAspectFit;
    [archiveRow addSubview:archiveChevron];

    UIButton *archiveButton = [UIButton buttonWithType:UIButtonTypeCustom];
    archiveButton.translatesAutoresizingMaskIntoConstraints = NO;
    archiveButton.accessibilityLabel = @"查看保鲜区";
    [archiveButton addTarget:self action:@selector(showArchiveSegmentAction:) forControlEvents:UIControlEventTouchUpInside];
    [archiveRow addSubview:archiveButton];

    self.archiveRowHeightConstraint = [archiveRow.heightAnchor constraintEqualToConstant:0];
    [NSLayoutConstraint activateConstraints:@[
        [archiveRow.topAnchor constraintEqualToAnchor:footer.topAnchor],
        [archiveRow.leadingAnchor constraintEqualToAnchor:footer.leadingAnchor constant:16],
        [archiveRow.trailingAnchor constraintEqualToAnchor:footer.trailingAnchor constant:-16],
        self.archiveRowHeightConstraint,

        [archiveIconContainer.leadingAnchor constraintEqualToAnchor:archiveRow.leadingAnchor constant:12],
        [archiveIconContainer.centerYAnchor constraintEqualToAnchor:archiveRow.centerYAnchor],
        [archiveIconContainer.widthAnchor constraintEqualToConstant:38],
        [archiveIconContainer.heightAnchor constraintEqualToConstant:38],
        [archiveIcon.centerXAnchor constraintEqualToAnchor:archiveIconContainer.centerXAnchor],
        [archiveIcon.centerYAnchor constraintEqualToAnchor:archiveIconContainer.centerYAnchor],
        [archiveIcon.widthAnchor constraintEqualToConstant:20],
        [archiveIcon.heightAnchor constraintEqualToConstant:20],

        [archiveTitle.leadingAnchor constraintEqualToAnchor:archiveIconContainer.trailingAnchor constant:10],
        [archiveTitle.topAnchor constraintEqualToAnchor:archiveRow.topAnchor constant:11],
        [archiveCount.leadingAnchor constraintEqualToAnchor:archiveTitle.leadingAnchor],
        [archiveCount.topAnchor constraintEqualToAnchor:archiveTitle.bottomAnchor constant:2],
        [archiveChevron.trailingAnchor constraintEqualToAnchor:archiveRow.trailingAnchor constant:-14],
        [archiveChevron.centerYAnchor constraintEqualToAnchor:archiveRow.centerYAnchor],
        [archiveChevron.widthAnchor constraintEqualToConstant:12],
        [archiveButton.topAnchor constraintEqualToAnchor:archiveRow.topAnchor],
        [archiveButton.bottomAnchor constraintEqualToAnchor:archiveRow.bottomAnchor],
        [archiveButton.leadingAnchor constraintEqualToAnchor:archiveRow.leadingAnchor],
        [archiveButton.trailingAnchor constraintEqualToAnchor:archiveRow.trailingAnchor]
    ]];

    CIVButton *scanButton = [CIVButton primaryButtonWithTitle:@"扫描 / 导入饼干" systemImageName:@"qrcode.viewfinder"];
    [scanButton addTarget:self action:@selector(addCookieAction:) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:scanButton];
    CIVButton *verifyButton = [CIVButton secondaryButtonWithTitle:@"验证当前饼干" systemImageName:@"checkmark.shield"];
    [verifyButton addTarget:self action:@selector(verifyCookieAction:) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:verifyButton];
    UILabel *footnote = [[UILabel alloc] init];
    footnote.translatesAutoresizingMaskIntoConstraints = NO;
    footnote.font = [CIVTypography caption];
    footnote.adjustsFontForContentSizeCategory = YES;
    footnote.textColor = [CIVPalette tertiaryInk];
    footnote.textAlignment = NSTextAlignmentCenter;
    footnote.text = @"没有饼干也可以只看帖；发帖前需要先导入。";
    [footer addSubview:footnote];
    [NSLayoutConstraint activateConstraints:@[
        [scanButton.topAnchor constraintEqualToAnchor:archiveRow.bottomAnchor constant:8],
        [scanButton.leadingAnchor constraintEqualToAnchor:footer.leadingAnchor constant:16],
        [scanButton.trailingAnchor constraintEqualToAnchor:footer.trailingAnchor constant:-16],
        [verifyButton.topAnchor constraintEqualToAnchor:scanButton.bottomAnchor constant:8],
        [verifyButton.leadingAnchor constraintEqualToAnchor:footer.leadingAnchor constant:16],
        [verifyButton.trailingAnchor constraintEqualToAnchor:footer.trailingAnchor constant:-16],
        [footnote.topAnchor constraintEqualToAnchor:verifyButton.bottomAnchor constant:8],
        [footnote.leadingAnchor constraintEqualToAnchor:footer.leadingAnchor constant:16],
        [footnote.trailingAnchor constraintEqualToAnchor:footer.trailingAnchor constant:-16],
        [footnote.bottomAnchor constraintLessThanOrEqualToAnchor:footer.bottomAnchor constant:-4]
    ]];
    self.footerView = footer;
    self.cookieManagerTableView.tableFooterView = footer;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self resizeHeaderView:self.headerView];
    [self resizeFooterView:self.footerView];
}

- (void)resizeHeaderView:(UIView *)view {
    CGFloat width = CGRectGetWidth(self.cookieManagerTableView.bounds);
    if (!view || width <= 0) return;
    CGSize size = [view systemLayoutSizeFittingSize:CGSizeMake(width, 0)
                         withHorizontalFittingPriority:UILayoutPriorityRequired
                               verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    if (CGRectGetWidth(view.frame) != width || fabs(CGRectGetHeight(view.frame) - size.height) > 0.5) {
        view.frame = CGRectMake(0, 0, width, size.height);
        self.cookieManagerTableView.tableHeaderView = view;
    }
}

- (void)resizeFooterView:(UIView *)view {
    CGFloat width = CGRectGetWidth(self.cookieManagerTableView.bounds);
    if (!view || width <= 0 || self.cookieManagerTableView.tableFooterView != view) return;
    CGSize size = [view systemLayoutSizeFittingSize:CGSizeMake(width, 0)
                         withHorizontalFittingPriority:UILayoutPriorityRequired
                               verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    if (CGRectGetWidth(view.frame) != width || fabs(CGRectGetHeight(view.frame) - size.height) > 0.5) {
        view.frame = CGRectMake(0, 0, width, size.height);
        self.cookieManagerTableView.tableFooterView = view;
    }
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.selectedCookie = nil;
    [self refreshData];
}

#pragma mark - Navigation

- (void)showCookieDetailForCookie:(NSHTTPCookie *)cookie {
    CookieDetailTableViewController *detail = [[CookieDetailTableViewController alloc] initWithStyle:UITableViewStylePlain];
    if (cookie) {
        detail.cookieValue = cookie.value;
        detail.originalCookie = cookie;
        detail.isOriginalCookieFromArchive = self.cookieManagerSegmentControl.selectedSegmentIndex == 1;
    }
    detail.isEditable = true;
    detail.activeHost = SettingsHostAC; // The uplift exposes only the main island.
    [self.navigationController pushViewController:detail animated:YES];
}

#pragma mark - Table view

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.cookiesDataSource.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return self.cookieManagerSegmentControl.selectedSegmentIndex == 0 ? @"当前使用" : @"保鲜区";
}

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
    if (![view isKindOfClass:[UITableViewHeaderFooterView class]]) {
        return;
    }
    UITableViewHeaderFooterView *header = (UITableViewHeaderFooterView *)view;
    UILabel *count = [header.contentView viewWithTag:0xC1A0];
    if (!count) {
        count = [[UILabel alloc] init];
        count.tag = 0xC1A0;
        count.translatesAutoresizingMaskIntoConstraints = NO;
        count.font = [CIVTypography caption];
        count.adjustsFontForContentSizeCategory = YES;
        count.textColor = [CIVPalette secondaryInk];
        [header.contentView addSubview:count];
        [NSLayoutConstraint activateConstraints:@[
            [count.trailingAnchor constraintEqualToAnchor:header.contentView.trailingAnchor constant:-20],
            [count.centerYAnchor constraintEqualToAnchor:header.contentView.centerYAnchor]
        ]];
    }
    count.text = [NSString stringWithFormat:@"%lu 个", (unsigned long)self.cookiesDataSource.count];
    count.hidden = self.cookiesDataSource.count == 0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    CIVCookieInfoCell *cell = [tableView dequeueReusableCellWithIdentifier:kCookieInfoCellIdentifier forIndexPath:indexPath];
    NSHTTPCookie *cookie = self.cookiesDataSource[indexPath.row];
    NSHTTPCookie *inUseCookie = [cookieManager currentInUseCookie];
    BOOL inUse = inUseCookie &&
        [cookie.domain isEqual:inUseCookie.domain] &&
        [cookie.value isEqualToString:inUseCookie.value];
    BOOL archived = self.cookieManagerSegmentControl.selectedSegmentIndex == 1;
    [cell configureWithCookie:cookie inUse:inUse archived:archived];
    __weak typeof(self) weakSelf = self;
    cell.copyActionHandler = ^{
        [[UIPasteboard generalPasteboard] setString:cookie.value ?: @""];
        [czzBannerNotificationUtil displayMessage:@"饼干数值已复制" position:BannerNotificationPositionTop];
        (void)weakSelf;
    };
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    self.selectedCookie = self.cookiesDataSource[indexPath.row];
    [self showCookieDetailForCookie:self.selectedCookie];
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    __weak typeof(self) weakSelf = self;
    UIContextualAction *deleteAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
                                                                               title:@"删除"
                                                                             handler:^(UIContextualAction * _Nonnull action, UIView * _Nonnull sourceView, void (^ _Nonnull completionHandler)(BOOL)) {
        weakSelf.selectedCookie = weakSelf.cookiesDataSource[indexPath.row];
        [weakSelf showConfirmDeleteAlertView];
        completionHandler(YES);
    }];
    return [UISwipeActionsConfiguration configurationWithActions:@[deleteAction]];
}

- (void)showConfirmDeleteAlertView {
    UIAlertController *alertController = [UIAlertController alertControllerWithTitle:@"删除饼干"
                                                                            message:@"这个饼干将会被删除"
                                                                     preferredStyle:UIAlertControllerStyleAlert];
    [alertController addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alertController addAction:[UIAlertAction actionWithTitle:@"确认" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [weakSelf deleteSelectedCookie];
    }]];
    [self presentViewController:alertController animated:YES completion:nil];
}

- (void)deleteSelectedCookie {
    if (self.cookieManagerSegmentControl.selectedSegmentIndex == 0) {
        [cookieManager deleteCookie:self.selectedCookie];
    } else {
        [cookieManager deleteArchiveCookie:self.selectedCookie];
    }
    [czzBannerNotificationUtil displayMessage:@"饼干已删除" position:BannerNotificationPositionTop];
    [self refreshData];
}

#pragma mark - Actions

- (IBAction)editAction:(id)sender {
    [self refreshData];
}

- (IBAction)cookieManagerSegmentControlAction:(id)sender {
    self.selectedCookie = nil;
    [self refreshData];
}

- (void)showArchiveSegmentAction:(id)sender {
    self.cookieManagerSegmentControl.selectedSegmentIndex = 1;
    [self cookieManagerSegmentControlAction:self.cookieManagerSegmentControl];
}

- (IBAction)addCookieAction:(id)sender {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"添加或管理饼干"
                                                                   message:nil
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    [sheet addAction:[UIAlertAction actionWithTitle:@"扫描 / 导入饼干二维码" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        QRCodeScannerViewController *scanner = [[QRCodeScannerViewController alloc] init];
        [weakSelf.navigationController pushViewController:scanner animated:YES];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"粘贴新饼干" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [weakSelf presentPasteCookieAlert];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"账号登录 / 管理账号饼干" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [weakSelf.navigationController pushViewController:[czzAccountLoginViewController new] animated:YES];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.view;
    sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds),
                                                                CGRectGetMidY(self.view.bounds), 1, 1);
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)presentPasteCookieAlert {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"粘贴新饼干"
                                                                   message:@"输入 userhash 数值（支持直接粘贴完整 userhash=... 文本），可另填一个本机名称。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull textField) {
        textField.placeholder = @"userhash（必填）";
        textField.autocapitalizationType = UITextAutocapitalizationTypeNone;
        textField.autocorrectionType = UITextAutocorrectionTypeNo;
        textField.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull textField) {
        textField.placeholder = @"名称（选填）";
        textField.autocorrectionType = UITextAutocorrectionTypeNo;
        textField.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *rawValue = alert.textFields.firstObject.text;
        NSString *name = alert.textFields.lastObject.text;
        if (![czzCookieManager normalizedUserhashValueFromInput:rawValue].length) {
            [czzBannerNotificationUtil displayMessage:@"请输入有效的饼干数值" position:BannerNotificationPositionTop];
            return;
        }
        if ([[czzCookieManager sharedInstance] addValueAsCookie:rawValue name:name]) {
            [czzBannerNotificationUtil displayMessage:@"饼干已保存并启用" position:BannerNotificationPositionTop];
            weakSelf.cookieManagerSegmentControl.selectedSegmentIndex = 0;
            [weakSelf refreshData];
        } else {
            [czzBannerNotificationUtil displayMessage:@"饼干保存失败" position:BannerNotificationPositionTop];
        }
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)verifyCookieAction:(id)sender {
    if (![cookieManager currentInUseCookie]) {
        [czzBannerNotificationUtil displayMessage:@"还没有可验证的饼干" position:BannerNotificationPositionTop];
        return;
    }
    [czzBannerNotificationUtil displayMessage:@"正在验证饼干…" position:BannerNotificationPositionTop];
    [czzMyPostsManager validateCurrentCookieWithCompletion:^(BOOL valid, BOOL hasPost, NSDictionary *lastPost, NSString *message) {
        [czzBannerNotificationUtil displayMessage:message ?: (valid ? @"饼干有效" : @"饼干无效")
                                         position:BannerNotificationPositionTop];
    }];
}

- (void)refreshData {
    if (!self.cookieManagerSegmentControl) {
        return;
    }
    if (self.cookieManagerSegmentControl.selectedSegmentIndex == 0) {
        self.cookiesDataSource = [cookieManager currentACCookies];
    } else {
        self.cookiesDataSource = [cookieManager archivedCookies];
    }
    NSUInteger archivedCount = cookieManager.archivedCookies.count;
    BOOL showArchiveRow = self.cookieManagerSegmentControl.selectedSegmentIndex == 0 && archivedCount > 0;
    self.archiveRow.hidden = !showArchiveRow;
    self.archiveRowHeightConstraint.constant = showArchiveRow ? 64 : 0;
    self.archiveCountLabel.text = [NSString stringWithFormat:@"已归档 %lu 个旧饼干", (unsigned long)archivedCount];
    [self.cookieManagerTableView reloadData];
    [self updateEmptyState];
    [self resizeFooterView:self.footerView];
}

- (void)updateEmptyState {
    if (self.cookiesDataSource.count > 0) {
        self.cookieManagerTableView.backgroundView = nil;
        if (self.cookieManagerTableView.tableFooterView != self.footerView) {
            self.cookieManagerTableView.tableFooterView = self.footerView;
        }
        [self resizeFooterView:self.footerView];
        return;
    }
    // The empty state carries its own primary CTA; hide the persistent footer
    // action so the screen does not show two identical buttons.
    self.cookieManagerTableView.tableFooterView = nil;
    BOOL archive = self.cookieManagerSegmentControl.selectedSegmentIndex == 1;
    CIVEmptyStateView *empty = [CIVEmptyStateView emptyStateWithSymbol:@"key"
                                                                  title:archive ? @"还没有归档饼干" : @"还没有饼干"
                                                                message:archive ? @"用过的饼干会归档保存在这里。" : @"扫描二维码或从系统图片库导入饼干后即可发帖与回复。"
                                                            actionTitle:archive ? nil : @"扫描 / 导入饼干"
                                                           actionSymbol:archive ? nil : @"qrcode.viewfinder"
                                                                 target:self
                                                                 action:archive ? nil : @selector(addCookieAction:)];
    empty.translatesAutoresizingMaskIntoConstraints = YES;
    empty.frame = self.cookieManagerTableView.bounds;
    empty.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.cookieManagerTableView.backgroundView = empty;
}

+ (instancetype)new {
    return [[self alloc] init];
}

@end
