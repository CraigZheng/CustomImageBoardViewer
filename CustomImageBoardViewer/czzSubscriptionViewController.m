//
//  czzSubscriptionViewController.m
//  CustomImageBoardViewer
//

#import "czzSubscriptionViewController.h"
#import "czzSubscriptionManager.h"
#import "czzAPIClient.h"
#import "czzThread.h"
#import "czzBannerNotificationUtil.h"
#import "czzURLHandler.h"
#import "czzSettingsCentre.h"
#import "czzReplyUtil.h"
#import "czzThreadViewController.h"
#import "czzNavigationManager.h"
#import "CustomImageBoardViewer-Swift.h"
#import <CoreImage/CoreImage.h>

@interface czzSubscriptionViewController ()
@property (nonatomic, strong) NSArray<czzThread *> *threads;
@property (nonatomic, strong) NSArray<czzThread *> *displayedThreads;
@property (nonatomic, strong) UIView *headerView;
@property (nonatomic, strong) UIImageView *qrImageView;
@property (nonatomic, strong) UILabel *uuidLabel;
@property (nonatomic, strong) UILabel *summaryLabel;
@property (nonatomic, strong) CIVButton *revealCredentialsButton;
@property (nonatomic, strong) UISegmentedControl *filterControl;
@property (nonatomic, strong) CIVButton *sortButton;
@property (nonatomic, assign) BOOL unreadOnly;
@property (nonatomic, assign) NSInteger sortMode;
@property (nonatomic, assign) NSInteger loadingThreadID;
@property (nonatomic, assign) BOOL credentialsVisible;
@property (nonatomic, assign) BOOL loading;
@property (nonatomic, assign) NSUInteger refreshGeneration;
- (void)applyFilterAndSort;
- (void)filterChanged:(UISegmentedControl *)sender;
- (void)sortChanged:(id)sender;
- (void)configureNavigationItems;
- (void)updateLeftBarButtonItem;
- (BOOL)isPresentedAsModalRoot;
@end

@implementation czzSubscriptionViewController

+ (UIImage *)QRCodeImageForString:(NSString *)string {
    if (!string.length) {
        return nil;
    }
    CIFilter *filter = [CIFilter filterWithName:@"CIQRCodeGenerator"];
    [filter setValue:[string dataUsingEncoding:NSUTF8StringEncoding] forKey:@"inputMessage"];
    [filter setValue:@"M" forKey:@"inputCorrectionLevel"];
    CIImage *output = filter.outputImage;
    if (!output) {
        return nil;
    }
    CIImage *scaled = [output imageByApplyingTransform:CGAffineTransformMakeScale(10, 10)];
    CIContext *context = [CIContext contextWithOptions:nil];
    CGImageRef cgImage = [context createCGImage:scaled fromRect:scaled.extent];
    if (!cgImage) {
        return nil;
    }
    UIImage *image = [UIImage imageWithCGImage:cgImage];
    CGImageRelease(cgImage);
    return image;
}

+ (NSInteger)firstUnreadPageForLastSeenReplyCount:(NSInteger)lastSeenReplyCount {
    NSInteger perPage = settingCentre.response_per_page > 0 ? settingCentre.response_per_page : 19;
    return MAX(0, lastSeenReplyCount) / perPage + 1;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"订阅";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.tableView.backgroundColor = [CIVPalette canvas];
    self.tableView.separatorColor = [CIVPalette line];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 64;
    [self.tableView registerClass:[UITableViewCell class] forCellReuseIdentifier:@"subscription_cell"];
    self.refreshControl = [[UIRefreshControl alloc] init];
    [self.refreshControl addTarget:self action:@selector(refreshAction:) forControlEvents:UIControlEventValueChanged];
    [self configureNavigationItems];
    [self buildHeader];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(stateDidChange:)
                                                 name:kSubscriptionStateDidChangeNotification
                                               object:nil];
    [self reloadFromCache];
    [self refreshAction:nil];
}

- (void)configureNavigationItems {
    UIBarButtonItem *importItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                                target:self
                                                                                action:@selector(importAction:)];
    importItem.accessibilityLabel = @"导入订阅 UUID";
    UIBarButtonItem *profilesItem = [[UIBarButtonItem alloc] initWithTitle:@"配置"
                                                                     style:UIBarButtonItemStylePlain
                                                                    target:self
                                                                    action:@selector(profilesAction:)];
    profilesItem.accessibilityLabel = @"切换订阅配置";
    // First item is rightmost: keep + import at the trailing edge and put 配置 beside it.
    self.navigationItem.rightBarButtonItems = @[importItem, profilesItem];
    [self updateLeftBarButtonItem];
}

- (BOOL)isPresentedAsModalRoot {
    UINavigationController *navigationController = self.navigationController;
    if (navigationController && navigationController.viewControllers.firstObject != self) {
        return NO;
    }
    return self.presentingViewController != nil || navigationController.presentingViewController != nil;
}

- (void)updateLeftBarButtonItem {
    // A pushed screen must leave the leading slot to UIKit's back button.
    // A modal root has no back stack, so it gets a close button instead.
    if ([self isPresentedAsModalRoot]) {
        UIBarButtonItem *close = [[UIBarButtonItem alloc] initWithImage:[CIVIcon imageWithSystemName:@"xmark" fallbackAsset:@"delete.png"]
                                                                  style:UIBarButtonItemStylePlain
                                                                 target:self
                                                                 action:@selector(closeAction:)];
        close.accessibilityLabel = @"关闭";
        self.navigationItem.leftBarButtonItem = close;
    } else {
        self.navigationItem.leftBarButtonItem = nil;
        self.navigationItem.leftBarButtonItems = nil;
    }
    self.navigationItem.hidesBackButton = NO;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationController.navigationBarHidden = NO;
    if (self.navigationController.viewControllers.count > 1) {
        self.navigationController.interactivePopGestureRecognizer.enabled = YES;
    }
    [self updateLeftBarButtonItem];
}

- (void)buildHeader {
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 340)];
    header.backgroundColor = [CIVPalette canvas];
    self.headerView = header;

    UIImageView *qrView = [[UIImageView alloc] init];
    qrView.translatesAutoresizingMaskIntoConstraints = NO;
    qrView.contentMode = UIViewContentModeScaleAspectFit;
    qrView.backgroundColor = [UIColor whiteColor];
    qrView.layer.cornerRadius = 12;
    qrView.layer.cornerCurve = kCACornerCurveContinuous;
    qrView.clipsToBounds = YES;
    qrView.accessibilityLabel = @"订阅二维码";
    qrView.hidden = YES;
    self.qrImageView = qrView;
    [header addSubview:qrView];

    UILabel *uuidLabel = [[UILabel alloc] init];
    uuidLabel.translatesAutoresizingMaskIntoConstraints = NO;
    uuidLabel.font = [CIVTypography monoSmall];
    uuidLabel.adjustsFontForContentSizeCategory = YES;
    uuidLabel.textColor = [CIVPalette ink];
    uuidLabel.textAlignment = NSTextAlignmentCenter;
    uuidLabel.numberOfLines = 0;
    uuidLabel.lineBreakMode = NSLineBreakByCharWrapping;
    self.uuidLabel = uuidLabel;
    [header addSubview:uuidLabel];

    UILabel *summary = [[UILabel alloc] init];
    summary.translatesAutoresizingMaskIntoConstraints = NO;
    summary.font = [CIVTypography caption];
    summary.adjustsFontForContentSizeCategory = YES;
    summary.textColor = [CIVPalette secondaryInk];
    summary.textAlignment = NSTextAlignmentCenter;
    summary.numberOfLines = 0;
    summary.text = @"订阅列表只由这串 UUID 标识，不需要登录；请像密码一样保存，不要公开分享。";
    self.summaryLabel = summary;
    [header addSubview:summary];

    UISegmentedControl *filter = [[UISegmentedControl alloc] initWithItems:@[@"全部", @"未读"]];
    filter.translatesAutoresizingMaskIntoConstraints = NO;
    filter.selectedSegmentIndex = 0;
    [filter addTarget:self action:@selector(filterChanged:) forControlEvents:UIControlEventValueChanged];
    [CIVStyle styleSegmentedControl:filter];
    filter.accessibilityLabel = @"筛选订阅";
    self.filterControl = filter;

    CIVButton *sortButton = [CIVButton secondaryButtonWithTitle:@"按未读" systemImageName:@"arrow.up.arrow.down"];
    sortButton.accessibilityLabel = @"切换订阅排序";
    [sortButton addTarget:self action:@selector(sortChanged:) forControlEvents:UIControlEventTouchUpInside];
    self.sortButton = sortButton;

    UIStackView *controls = [[UIStackView alloc] initWithArrangedSubviews:@[filter, sortButton]];
    controls.translatesAutoresizingMaskIntoConstraints = NO;
    controls.axis = UILayoutConstraintAxisHorizontal;
    controls.spacing = 8;
    controls.alignment = UIStackViewAlignmentFill;
    controls.distribution = UIStackViewDistributionFillEqually;
    [header addSubview:controls];

    CIVButton *revealButton = [CIVButton secondaryButtonWithTitle:@"导出 / 显示 UUID 与二维码" systemImageName:@"qrcode"];
    revealButton.accessibilityIdentifier = @"subscription_reveal_credentials";
    [revealButton addTarget:self action:@selector(toggleCredentialsVisibility:) forControlEvents:UIControlEventTouchUpInside];
    self.revealCredentialsButton = revealButton;
    [header addSubview:revealButton];

    CIVButton *shareButton = [CIVButton secondaryButtonWithTitle:@"分享" systemImageName:@"square.and.arrow.up"];
    [shareButton addTarget:self action:@selector(shareAction:) forControlEvents:UIControlEventTouchUpInside];
    CIVButton *copyButton = [CIVButton secondaryButtonWithTitle:@"复制" systemImageName:@"doc.on.doc"];
    [copyButton addTarget:self action:@selector(copyAction:) forControlEvents:UIControlEventTouchUpInside];
    CIVButton *importButton = [CIVButton secondaryButtonWithTitle:@"导入" systemImageName:@"square.and.arrow.down"];
    [importButton addTarget:self action:@selector(importAction:) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *buttons = [[UIStackView alloc] initWithArrangedSubviews:@[shareButton, copyButton, importButton]];
    buttons.translatesAutoresizingMaskIntoConstraints = NO;
    buttons.axis = UILayoutConstraintAxisHorizontal;
    buttons.spacing = 8;
    buttons.distribution = UIStackViewDistributionFillEqually;
    [header addSubview:buttons];

    [NSLayoutConstraint activateConstraints:@[
        [qrView.topAnchor constraintEqualToAnchor:header.topAnchor constant:16],
        [qrView.centerXAnchor constraintEqualToAnchor:header.centerXAnchor],
        [qrView.widthAnchor constraintEqualToConstant:176],
        [qrView.heightAnchor constraintEqualToConstant:176],
        [uuidLabel.topAnchor constraintEqualToAnchor:qrView.bottomAnchor constant:10],
        [uuidLabel.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:20],
        [uuidLabel.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-20],
        [summary.topAnchor constraintEqualToAnchor:uuidLabel.bottomAnchor constant:6],
        [summary.leadingAnchor constraintEqualToAnchor:uuidLabel.leadingAnchor],
        [summary.trailingAnchor constraintEqualToAnchor:uuidLabel.trailingAnchor],
        [controls.topAnchor constraintEqualToAnchor:summary.bottomAnchor constant:10],
        [controls.leadingAnchor constraintEqualToAnchor:uuidLabel.leadingAnchor],
        [controls.trailingAnchor constraintEqualToAnchor:uuidLabel.trailingAnchor],
        [controls.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        [revealButton.topAnchor constraintEqualToAnchor:controls.bottomAnchor constant:8],
        [revealButton.leadingAnchor constraintEqualToAnchor:uuidLabel.leadingAnchor],
        [revealButton.trailingAnchor constraintEqualToAnchor:uuidLabel.trailingAnchor],
        [revealButton.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        [buttons.topAnchor constraintEqualToAnchor:revealButton.bottomAnchor constant:8],
        [buttons.leadingAnchor constraintEqualToAnchor:uuidLabel.leadingAnchor],
        [buttons.trailingAnchor constraintEqualToAnchor:uuidLabel.trailingAnchor],
        [buttons.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        [buttons.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-12]
    ]];
    self.tableView.tableHeaderView = header;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.headerView && CGRectGetWidth(self.tableView.bounds) > 0) {
        CGFloat width = CGRectGetWidth(self.tableView.bounds);
        CGSize fitted = [self.headerView systemLayoutSizeFittingSize:CGSizeMake(width, 0)
                                      withHorizontalFittingPriority:UILayoutPriorityRequired
                                            verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
        CGRect frame = self.headerView.frame;
        if (CGRectGetWidth(frame) != width || fabs(CGRectGetHeight(frame) - fitted.height) > 0.5) {
            frame.size = CGSizeMake(width, fitted.height);
            self.headerView.frame = frame;
            [self.headerView layoutIfNeeded];
            self.tableView.tableHeaderView = self.headerView;
        }
    }
}

- (void)stateDidChange:(NSNotification *)notification {
    [self reloadFromCache];
}

- (NSString *)displayedUUIDText {
    if (self.credentialsVisible) {
        return [czzSubscriptionManager sharedManager].activeUUID ?: @"";
    }
    return @"UUID 已隐藏";
}

- (void)updateCredentialVisibility {
    NSString *uuid = [czzSubscriptionManager sharedManager].activeUUID ?: @"";
    if (self.credentialsVisible) {
        self.qrImageView.hidden = NO;
        self.qrImageView.image = [czzSubscriptionViewController QRCodeImageForString:uuid];
        self.uuidLabel.text = uuid;
        [self.revealCredentialsButton setTitleText:@"隐藏 UUID 与二维码"];
    } else {
        self.qrImageView.hidden = YES;
        self.qrImageView.image = nil;
        self.uuidLabel.text = [self displayedUUIDText];
        [self.revealCredentialsButton setTitleText:@"导出 / 显示 UUID 与二维码"];
    }
}

- (IBAction)toggleCredentialsVisibility:(id)sender {
    self.credentialsVisible = !self.credentialsVisible;
    [self updateCredentialVisibility];
}

- (void)reloadFromCache {
    czzSubscriptionManager *manager = [czzSubscriptionManager sharedManager];
    [self updateCredentialVisibility];
    NSString *activeName = @"默认";
    for (czzSubscriptionProfile *profile in manager.profiles) {
        if ([profile.uuid isEqualToString:manager.activeUUID]) {
            activeName = profile.name.length ? profile.name : @"默认";
            break;
        }
    }
    self.summaryLabel.text = [NSString stringWithFormat:@"当前订阅配置：%@（%lu 个配置）· 本地 %lu 个订阅。UUID 不需要登录，请勿公开分享。",
                              activeName, (unsigned long)manager.profiles.count, (unsigned long)manager.records.count];
    self.threads = [manager cachedSubscribedThreads];
    [self applyFilterAndSort];
}

- (void)applyFilterAndSort {
    NSArray<czzThread *> *filtered = self.threads ?: @[];
    if (self.unreadOnly) {
        filtered = [filtered filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(czzThread *thread, NSDictionary *bindings) {
            return thread.unreadCount > 0;
        }]];
    }
    self.displayedThreads = [filtered sortedArrayUsingComparator:^NSComparisonResult(czzThread *a, czzThread *b) {
        if (self.sortMode == 0 && a.unreadCount != b.unreadCount) {
            return a.unreadCount > b.unreadCount ? NSOrderedAscending : NSOrderedDescending;
        }
        NSDate *aDate = a.updateDateTime ?: [NSDate dateWithTimeIntervalSince1970:0];
        NSDate *bDate = b.updateDateTime ?: [NSDate dateWithTimeIntervalSince1970:0];
        NSComparisonResult dateOrder = [bDate compare:aDate];
        if (dateOrder != NSOrderedSame) {
            return dateOrder;
        }
        return a.ID > b.ID ? NSOrderedAscending : (a.ID < b.ID ? NSOrderedDescending : NSOrderedSame);
    }];
    [self.sortButton setTitleText:self.sortMode == 0 ? @"按未读" : @"按最近"];
    [self.tableView reloadData];
}

- (void)filterChanged:(UISegmentedControl *)sender {
    self.unreadOnly = sender.selectedSegmentIndex == 1;
    [self applyFilterAndSort];
}

- (void)sortChanged:(id)sender {
    self.sortMode = self.sortMode == 0 ? 1 : 0;
    [self applyFilterAndSort];
}

- (void)refreshAction:(UIRefreshControl *)control {
    self.refreshGeneration += 1;
    NSUInteger generation = self.refreshGeneration;
    self.loading = YES;
    BOOL forceRefresh = (control != nil);
    __weak typeof(self) weakSelf = self;
    [[czzSubscriptionManager sharedManager] refreshSubscriptionsWithCompletion:^(NSArray<czzThread *> *threads, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        if (generation != strongSelf.refreshGeneration) return;
        strongSelf.loading = NO;
        [strongSelf.refreshControl endRefreshing];
        if (error) {
            if (error.code == czzAPIErrorCodeCancelled) {
                [strongSelf reloadFromCache];
                return;
            }
            [czzBannerNotificationUtil displayMessage:error.localizedDescription ?: @"订阅刷新失败"
                                             position:BannerNotificationPositionTop];
            [strongSelf reloadFromCache];
            return;
        }
        strongSelf.threads = threads ?: @[];
        [strongSelf reloadFromCache];
    } forceRefresh:forceRefresh];
}

- (void)cancelActiveRefresh {
    self.refreshGeneration += 1;
    self.loading = NO;
    [self.refreshControl endRefreshing];
    [[czzSubscriptionManager sharedManager] cancelSubscriptionRefresh];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if (self.isMovingFromParentViewController || self.isBeingDismissed) {
        [self cancelActiveRefresh];
    }
}

- (IBAction)shareAction:(id)sender {
    NSMutableArray *items = [NSMutableArray new];
    UIImage *qr = [czzSubscriptionViewController QRCodeImageForString:[czzSubscriptionManager sharedManager].activeUUID];
    if (qr) [items addObject:qr];
    if ([czzSubscriptionManager sharedManager].activeUUID.length) {
        [items addObject:[czzSubscriptionManager sharedManager].activeUUID];
    }
    if (!items.count) return;
    UIActivityViewController *activity = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
    activity.popoverPresentationController.sourceView = self.view;
    activity.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
    [self presentViewController:activity animated:YES completion:nil];
}

- (IBAction)copyAction:(id)sender {
    NSString *uuid = [czzSubscriptionManager sharedManager].activeUUID;
    if (!uuid.length) return;
    [[UIPasteboard generalPasteboard] setString:uuid];
    [czzBannerNotificationUtil displayMessage:@"订阅 UUID 已复制" position:BannerNotificationPositionTop];
}

- (IBAction)importAction:(id)sender {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"导入订阅 UUID"
                                                                   message:@"粘贴另一台设备上的订阅 UUID，即可恢复那里的订阅列表。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull textField) {
        textField.autocapitalizationType = UITextAutocapitalizationTypeNone;
        textField.autocorrectionType = UITextAutocorrectionTypeNo;
        textField.placeholder = @"订阅 UUID";
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"导入" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *value = alert.textFields.firstObject.text;
        if ([[czzSubscriptionManager sharedManager] importUUIDString:value]) {
            weakSelf.credentialsVisible = NO;
            [czzBannerNotificationUtil displayMessage:@"已切换订阅 UUID" position:BannerNotificationPositionTop];
            [weakSelf reloadFromCache];
            [weakSelf refreshAction:nil];
        } else {
            [czzBannerNotificationUtil displayMessage:@"UUID 格式无效（8-64 位字母数字/-/_）" position:BannerNotificationPositionTop];
        }
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (IBAction)profilesAction:(id)sender {
    czzSubscriptionManager *manager = [czzSubscriptionManager sharedManager];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"订阅配置"
                                                                   message:@"每个配置对应一个独立的订阅 UUID。"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    for (czzSubscriptionProfile *profile in manager.profiles) {
        NSString *title = profile.name.length ? profile.name : @"未命名配置";
        if ([profile.uuid isEqualToString:manager.activeUUID]) {
            title = [NSString stringWithFormat:@"✓ %@", title];
        }
        [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            if ([manager selectProfileWithUUID:profile.uuid]) {
                weakSelf.credentialsVisible = NO;
                [weakSelf reloadFromCache];
                [weakSelf refreshAction:nil];
            }
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"新建订阅配置" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *uuid = [czzSubscriptionManager generatedUUIDString];
        [manager addProfileWithUUIDString:uuid name:nil];
        weakSelf.credentialsVisible = NO;
        [czzBannerNotificationUtil displayMessage:@"已新建订阅配置" position:BannerNotificationPositionTop];
        [weakSelf reloadFromCache];
        [weakSelf refreshAction:nil];
    }]];
    if (manager.profiles.count > 1) {
        [sheet addAction:[UIAlertAction actionWithTitle:@"删除当前配置" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
            [manager removeProfileWithUUID:manager.activeUUID];
            weakSelf.credentialsVisible = NO;
            [weakSelf reloadFromCache];
            [weakSelf refreshAction:nil];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.view;
    sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
    [self presentViewController:sheet animated:YES completion:nil];
}

- (IBAction)closeAction:(id)sender {
    if (self.navigationController.viewControllers.count > 1) {
        [self.navigationController popViewControllerAnimated:YES];
    } else {
        [self dismissViewControllerAnimated:YES completion:nil];
    }
}

#pragma mark - Table

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.displayedThreads.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (!self.displayedThreads.count) {
        return self.unreadOnly ? @"没有未读订阅" : nil;
    }
    if (self.unreadOnly || self.displayedThreads.count != self.threads.count) {
        return [NSString stringWithFormat:@"已订阅串 · %lu / %lu 个",
                (unsigned long)self.displayedThreads.count,
                (unsigned long)self.threads.count];
    }
    return [NSString stringWithFormat:@"已订阅串 · %lu 个", (unsigned long)self.displayedThreads.count];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"subscription_cell" forIndexPath:indexPath];
    czzThread *thread = self.displayedThreads[indexPath.row];
    cell.backgroundColor = [CIVPalette surface];
    cell.textLabel.font = [CIVTypography body];
    cell.textLabel.textColor = [CIVPalette ink];
    cell.textLabel.numberOfLines = 1;
    cell.detailTextLabel.font = [CIVTypography caption];
    cell.detailTextLabel.textColor = [CIVPalette secondaryInk];
    cell.detailTextLabel.numberOfLines = 1;
    NSString *title = thread.title.length && ![thread.title isEqualToString:@"无标题"] ? thread.title : (thread.content.string.length ? thread.content.string : @"无标题");
    cell.textLabel.text = [NSString stringWithFormat:@"No.%ld  %@", (long)thread.ID, title];
    NSMutableArray<NSString *> *parts = [NSMutableArray new];
    if (thread.UID.length) [parts addObject:thread.UID];
    [parts addObject:[NSString stringWithFormat:@"%ld 条回复", (long)thread.responseCount]];
    if (thread.unreadCount > 0) {
        [parts addObject:[NSString stringWithFormat:@"%ld 条新回复", (long)thread.unreadCount]];
        cell.detailTextLabel.textColor = [CIVPalette accentInk];
    }
    cell.detailTextLabel.text = [parts componentsJoinedByString:@" · "];
    if (self.loadingThreadID == thread.ID) {
        UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
        [spinner startAnimating];
        cell.accessoryView = spinner;
        cell.accessoryType = UITableViewCellAccessoryNone;
        cell.detailTextLabel.text = @"正在加载串内容…";
    } else {
        cell.accessoryView = nil;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    cell.accessibilityLabel = [parts componentsJoinedByString:@"，"];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row >= (NSInteger)self.displayedThreads.count) {
        return;
    }
    czzThread *thread = self.displayedThreads[indexPath.row];
    if (self.loadingThreadID != 0) {
        return;
    }
    self.loadingThreadID = thread.ID;
    [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
    czzSubscriptionRecord *record = [[czzSubscriptionManager sharedManager] recordForThreadID:thread.ID];
    NSInteger lastSeen = record ? record.lastSeenReplyCount : 0;
    NSInteger targetPage = thread.unreadCount > 0
        ? [czzSubscriptionViewController firstUnreadPageForLastSeenReplyCount:lastSeen]
        : 0;
    __weak typeof(self) weakSelf = self;
    [czzThread fetchThreadWithID:thread.ID completion:^(czzThread *full, NSError *error) {
        czzSubscriptionViewController *strongSelf = weakSelf;
        if (!strongSelf || strongSelf.loadingThreadID != thread.ID) {
            return;
        }
        strongSelf.loadingThreadID = 0;
        [strongSelf.tableView reloadData];
        if (full) {
            if (full.responseCount <= 0 && thread.responseCount > 0) {
                full.responseCount = thread.responseCount;
            }
            czzThreadViewController *threadVC = [czzThreadViewController new];
            threadVC.thread = full;
            threadVC.initialPage = targetPage;
            [[czzNavigationManager sharedManager] pushViewController:threadVC animated:YES];
        } else {
            [czzBannerNotificationUtil displayMessage:error.localizedDescription ?: @"串内容加载失败"
                                             position:BannerNotificationPositionTop];
            NSString *share = [[settingCentre share_post_url] stringByReplacingOccurrencesOfString:kThreadID
                                                                                         withString:[NSString stringWithFormat:@"%ld", (long)thread.ID]];
            [czzURLHandler handleURL:[NSURL URLWithString:share]];
        }
    }];
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.row >= (NSInteger)self.displayedThreads.count) {
        return nil;
    }
    czzThread *thread = self.displayedThreads[indexPath.row];
    __weak typeof(self) weakSelf = self;
    UIContextualAction *delete = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
                                                                         title:@"取消订阅"
                                                                       handler:^(UIContextualAction *action, UIView *source, void (^done)(BOOL)) {
        [[czzSubscriptionManager sharedManager] unsubscribeThreadID:thread.ID completion:^(BOOL success, NSString *message) {
            if (success) {
                [czzBannerNotificationUtil displayMessage:@"已取消订阅" position:BannerNotificationPositionTop];
                [weakSelf reloadFromCache];
            } else {
                [czzBannerNotificationUtil displayMessage:message ?: @"取消订阅失败" position:BannerNotificationPositionTop];
            }
            done(success);
        }];
    }];
    return [UISwipeActionsConfiguration configurationWithActions:@[delete]];
}

@end
