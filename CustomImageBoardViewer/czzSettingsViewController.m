//
//  czzSettingsViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig on 14/12/2013.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import "czzSettingsViewController.h"
#import "czzBannerNotificationUtil.h"
#import "czzImageCacheManager.h"
#import "czzAppDelegate.h"
#import "czzHomeViewController.h"
#import "czzSettingsCentre.h"
#import "czzCookieManager.h"
#import "czzCookieManagerViewController.h"
#import "ProgressOverlay.h"
#import "czzHomeViewManager.h"
#import "czzTextSizeSelectorViewController.h"
#import "czzDebugSettingsTableViewController.h"
#import "czzImageManagerViewController.h"
#import "czzMarkerManager.h"
#import "czzURLHandler.h"
#import "czzAddForumTableViewController.h"
#import "czzSubscriptionManager.h"
#import "czzSubscriptionViewController.h"
#import "czzMyPostsManager.h"
#import "czzMyPostsViewController.h"
#import "czzTimelineManager.h"
#import "czzTimeline.h"
#import "czzTimelinePicker.h"
#import "czzForumsViewController.h"
#import "czzLocalDataBackup.h"
#import "CustomImageBoardViewer-Swift.h"

static NSString * const kSettingsRowCellIdentifier = @"CIVSettingsRowCell";
static NSString * const kSwitchCommandImage = @"显示图片";
static NSString * const kQuickScrollCommand = @"显示快速滑动按钮";
static NSString * const kCollapseCommand = @"收起超长的内容";
static NSString * const kTextSizeCommand = @"字体偏好";
static NSString * const kThemeCommand = @"黑夜模式";
static NSString * const kBigImageCommand = @"大图模式";
static NSString * const kAutoDownloadCommand = @"自动下载大图";
static NSString * const kAutoOpenCommand = @"图片下载完毕自动打开";
static NSString * const kImageManagerButtonCommand = @"显示图片下载管理器";
static NSString * const kDraftCommand = @"启用草稿";
static NSString * const kRecordPageCommand = @"记录页码";
static NSString * const kTimelineCommand = @"时间线";
static NSString * const kImageManagerCommand = @"图片管理器";
static NSString * const kCookieManagerCommand = @"饼干管理器";
static NSString * const kSubscriptionsCommand = @"订阅";
static NSString * const kMyPostsCommand = @"我的发言";
static NSString * const kMarkerManagerCommand = @"标记管理器";
static NSString * const kClearCacheCommand = @"清空缓存";
static NSString * const kLocalBackupCommand = @"备份与恢复";
static NSString * const kAuthorPageCommand = @"作者主页";
static NSString * const kDonationCommand = @"捐款给App的作者";
static NSString * const kVersionCommand = @"版本";
static NSString * const kPrivacyCommand = @"隐私与数据";

@interface CIVSettingsRowCell : UITableViewCell
@property (strong, nonatomic) UIView *iconTile;
@property (strong, nonatomic) UIImageView *iconView;
@property (strong, nonatomic) UILabel *titleLabel;
@property (strong, nonatomic) UILabel *subtitleLabel;
@property (strong, nonatomic) UILabel *detailLabel;
@property (strong, nonatomic) UISwitch *toggle;
@property (strong, nonatomic) UIImageView *chevronView;
@property (strong, nonatomic) UIStackView *textStack;
@property (strong, nonatomic) UIStackView *accessoryStack;
@property (strong, nonatomic) NSLayoutConstraint *textTrailingToAccessory;
@property (strong, nonatomic) NSLayoutConstraint *textTrailingToToggle;

- (void)configureWithTitle:(NSString *)title
                  subtitle:(NSString *)subtitle
                    detail:(NSString *)detail
                    symbol:(NSString *)symbol
                accentIcon:(BOOL)accentIcon
                dangerIcon:(BOOL)dangerIcon
                showSwitch:(BOOL)showSwitch
                  switchOn:(BOOL)switchOn
                showChevron:(BOOL)showChevron;
@end

@implementation CIVSettingsRowCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.backgroundColor = [CIVPalette surface];
        self.contentView.backgroundColor = [CIVPalette surface];
        self.selectionStyle = UITableViewCellSelectionStyleDefault;

        _iconTile = [[UIView alloc] init];
        _iconTile.translatesAutoresizingMaskIntoConstraints = NO;
        _iconTile.layer.cornerRadius = 9;
        _iconTile.layer.cornerCurve = kCACornerCurveContinuous;
        [self.contentView addSubview:_iconTile];

        _iconView = [[UIImageView alloc] init];
        _iconView.translatesAutoresizingMaskIntoConstraints = NO;
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        [_iconTile addSubview:_iconView];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.font = [CIVTypography body];
        _titleLabel.adjustsFontForContentSizeCategory = YES;
        _titleLabel.textColor = [CIVPalette ink];
        _titleLabel.numberOfLines = 0;

        _subtitleLabel = [[UILabel alloc] init];
        _subtitleLabel.font = [CIVTypography caption];
        _subtitleLabel.adjustsFontForContentSizeCategory = YES;
        _subtitleLabel.textColor = [CIVPalette secondaryInk];
        _subtitleLabel.numberOfLines = 0;

        _textStack = [[UIStackView alloc] initWithArrangedSubviews:@[_titleLabel, _subtitleLabel]];
        _textStack.translatesAutoresizingMaskIntoConstraints = NO;
        _textStack.axis = UILayoutConstraintAxisVertical;
        _textStack.spacing = 1;
        [self.contentView addSubview:_textStack];

        _detailLabel = [[UILabel alloc] init];
        _detailLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _detailLabel.font = [CIVTypography secondary];
        _detailLabel.adjustsFontForContentSizeCategory = YES;
        _detailLabel.textColor = [CIVPalette secondaryInk];
        _detailLabel.textAlignment = NSTextAlignmentRight;
        _detailLabel.numberOfLines = 1;
        [_detailLabel setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [_detailLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [self.contentView addSubview:_detailLabel];

        _toggle = [[UISwitch alloc] init];
        _toggle.translatesAutoresizingMaskIntoConstraints = NO;
        _toggle.onTintColor = [CIVPalette accent];
        [self.contentView addSubview:_toggle];

        _chevronView = [[UIImageView alloc] initWithImage:[CIVIcon imageWithSystemName:@"chevron.right" pointSize:12 weight:UIImageSymbolWeightSemibold]];
        _chevronView.translatesAutoresizingMaskIntoConstraints = NO;
        _chevronView.tintColor = [CIVPalette tertiaryInk];
        _chevronView.contentMode = UIViewContentModeScaleAspectFit;
        [self.contentView addSubview:_chevronView];

        _accessoryStack = [[UIStackView alloc] initWithArrangedSubviews:@[_detailLabel, _chevronView]];
        _accessoryStack.translatesAutoresizingMaskIntoConstraints = NO;
        _accessoryStack.axis = UILayoutConstraintAxisHorizontal;
        _accessoryStack.alignment = UIStackViewAlignmentCenter;
        _accessoryStack.spacing = 6;
        [self.contentView addSubview:_accessoryStack];

        _textTrailingToAccessory = [_textStack.trailingAnchor constraintLessThanOrEqualToAnchor:_accessoryStack.leadingAnchor constant:-8];
        _textTrailingToToggle = [_textStack.trailingAnchor constraintLessThanOrEqualToAnchor:_toggle.leadingAnchor constant:-8];

        [NSLayoutConstraint activateConstraints:@[
            [_iconTile.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:12],
            [_iconTile.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
            [_iconTile.widthAnchor constraintEqualToConstant:32],
            [_iconTile.heightAnchor constraintEqualToConstant:32],
            [_iconView.centerXAnchor constraintEqualToAnchor:_iconTile.centerXAnchor],
            [_iconView.centerYAnchor constraintEqualToAnchor:_iconTile.centerYAnchor],
            [_iconView.widthAnchor constraintEqualToConstant:18],
            [_iconView.heightAnchor constraintEqualToConstant:18],

            [_textStack.leadingAnchor constraintEqualToAnchor:_iconTile.trailingAnchor constant:10],
            [_textStack.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:8],
            [_textStack.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-8],
            [_textStack.trailingAnchor constraintLessThanOrEqualToAnchor:self.contentView.trailingAnchor constant:-12],
            _textTrailingToAccessory,

            [_toggle.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-12],
            [_toggle.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],

            [_accessoryStack.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-12],
            [_accessoryStack.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
            [_chevronView.widthAnchor constraintEqualToConstant:10],
            [_chevronView.heightAnchor constraintEqualToConstant:16],
            [self.contentView.heightAnchor constraintGreaterThanOrEqualToConstant:52]
        ]];
    }
    return self;
}

- (void)configureWithTitle:(NSString *)title
                  subtitle:(NSString *)subtitle
                    detail:(NSString *)detail
                    symbol:(NSString *)symbol
                accentIcon:(BOOL)accentIcon
                dangerIcon:(BOOL)dangerIcon
                showSwitch:(BOOL)showSwitch
                  switchOn:(BOOL)switchOn
                showChevron:(BOOL)showChevron {
    self.titleLabel.text = title;
    self.subtitleLabel.text = subtitle;
    self.subtitleLabel.hidden = subtitle.length == 0;
    self.detailLabel.text = detail;
    self.detailLabel.hidden = detail.length == 0;
    self.iconView.image = [CIVIcon imageWithSystemName:symbol pointSize:16 weight:UIImageSymbolWeightMedium];
    self.iconView.tintColor = dangerIcon ? [CIVPalette danger] : (accentIcon ? [CIVPalette accentInk] : [CIVPalette secondaryInk]);
    self.iconTile.backgroundColor = accentIcon ? [CIVPalette accentSoft] : [CIVPalette surface2];
    self.iconTile.hidden = symbol.length == 0;
    self.toggle.hidden = !showSwitch;
    self.toggle.on = switchOn;
    self.toggle.accessibilityLabel = title;
    self.chevronView.hidden = !showChevron;
    if (showSwitch) {
        self.accessoryStack.hidden = YES;
        self.textTrailingToAccessory.active = NO;
        self.textTrailingToToggle.active = YES;
    } else {
        self.accessoryStack.hidden = NO;
        self.textTrailingToToggle.active = NO;
        self.textTrailingToAccessory.active = YES;
        self.detailLabel.hidden = detail.length == 0;
        self.chevronView.hidden = !showChevron;
    }
    self.selectionStyle = showSwitch ? UITableViewCellSelectionStyleNone : UITableViewCellSelectionStyleDefault;
    self.accessibilityLabel = subtitle.length ? [NSString stringWithFormat:@"%@，%@", title, subtitle] : title;
    self.accessibilityValue = showSwitch ? (switchOn ? @"已开启" : @"已关闭") : detail;
}

@end

@interface czzSettingsViewController ()
@property (weak, nonatomic) UIBarButtonItem *debugBarButton;
@property (strong, nonatomic) NSArray<NSString *> *sectionTitles;
@property (strong, nonatomic) NSArray<NSArray<NSString *> *> *sectionCommands;
@property czzSettingsCentre *settingsCentre;
- (void)confirmBackupExportThenPerform:(void (^)(void))completion;
@end

@implementation czzSettingsViewController
@synthesize settingsTableView;
@synthesize settingsCentre;

- (void)loadView {
    UIView *rootView = [[UIView alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    rootView.backgroundColor = [CIVPalette canvas];
    self.view = rootView;

    self.navigationItem.title = @"设置";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;

    UITableView *tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    tableView.translatesAutoresizingMaskIntoConstraints = NO;
    tableView.backgroundColor = [CIVPalette canvas];
    tableView.separatorColor = [CIVPalette line];
    tableView.rowHeight = UITableViewAutomaticDimension;
    tableView.estimatedRowHeight = 56;
    tableView.dataSource = self;
    tableView.delegate = self;
    [tableView registerClass:[CIVSettingsRowCell class] forCellReuseIdentifier:kSettingsRowCellIdentifier];
    [rootView addSubview:tableView];
    settingsTableView = tableView;

    UILayoutGuide *safeArea = rootView.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [tableView.topAnchor constraintEqualToAnchor:safeArea.topAnchor],
        [tableView.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor],
        [tableView.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor],
        [tableView.bottomAnchor constraintEqualToAnchor:safeArea.bottomAnchor]
    ]];

    UIBarButtonItem *debugItem = [[UIBarButtonItem alloc] initWithTitle:@"DEBUG"
                                                                 style:UIBarButtonItemStylePlain
                                                                target:self
                                                                action:@selector(debugAction:)];
    debugItem.accessibilityLabel = @"Debug 设置";
    self.navigationItem.rightBarButtonItem = debugItem;
    self.debugBarButton = debugItem;
}

- (void)viewDidLoad {
    [super viewDidLoad];
#ifndef DEBUG
    self.navigationItem.rightBarButtonItem = nil;
#endif
    settingsCentre = [czzSettingsCentre sharedInstance];
    [self prepareCommands];
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(settingsDidChangedNotification:)
                                               name:settingsChangedNotification
                                             object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(timelineDidChangeNotification:)
                                               name:kSelectedTimelineDidChangeNotification
                                             object:nil];
}

- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.view.backgroundColor = [CIVPalette canvas];
    self.settingsTableView.backgroundColor = [CIVPalette canvas];
    [self prepareCommands];
    [self.settingsTableView reloadData];
}

- (void)settingsDidChangedNotification:(NSNotification *)notification {
    [self prepareCommands];
    [self.settingsTableView reloadData];
}

- (void)timelineDidChangeNotification:(NSNotification *)notification {
    if (!self.isViewLoaded) {
        return;
    }
    [self.settingsTableView reloadData];
}

- (void)prepareCommands {
    NSMutableArray<NSString *> *imageCommands = [NSMutableArray arrayWithObjects:
        kBigImageCommand, kAutoOpenCommand, kImageManagerButtonCommand, nil];
    if (settingsCentre.userDefShouldUseBigImage) {
        [imageCommands insertObject:kAutoDownloadCommand atIndex:1];
    }
    NSMutableArray<NSString *> *toolCommands = [NSMutableArray arrayWithObjects:
        kImageManagerCommand, kCookieManagerCommand, kSubscriptionsCommand, kMyPostsCommand, kMarkerManagerCommand, kLocalBackupCommand, kClearCacheCommand, kAuthorPageCommand, nil];
    NSURL *donationURL = [NSURL URLWithString:settingsCentre.donationLink ?: @""];
    if (donationURL && settingsCentre.donationLink.length > 0) {
        [toolCommands insertObject:kDonationCommand atIndex:toolCommands.count - 1];
    }
    self.sectionTitles = @[@"阅读与显示", @"图片", @"草稿与记录", @"工具", @"关于"];
    self.sectionCommands = @[
        @[kSwitchCommandImage, kQuickScrollCommand, kCollapseCommand, kTextSizeCommand, kThemeCommand],
        imageCommands,
        @[kDraftCommand, kRecordPageCommand, kTimelineCommand],
        toolCommands,
        @[kVersionCommand, kPrivacyCommand]
    ];
}

#pragma mark - Table view

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.sectionTitles.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.sectionCommands[section].count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return self.sectionTitles[section];
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 2) {
        return @"草稿只保存正文文字，不包含标题、名字、电邮或图片，且只保存在本机。关闭“启用草稿”后不会显示草稿入口，也不会保存草稿；已有草稿会保留。记录页码可在重新打开串时回到上次位置。";
    }
    if (section == self.sectionTitles.count - 1) {
        NSString *version = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"4.48";
        return [NSString stringWithFormat:@"X岛 %@ · 为岛民制作", version];
    }
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    CIVSettingsRowCell *cell = [tableView dequeueReusableCellWithIdentifier:kSettingsRowCellIdentifier forIndexPath:indexPath];
    NSString *command = self.sectionCommands[indexPath.section][indexPath.row];
    BOOL showSwitch = [self isSwitchCommand:command];
    NSString *subtitle = nil;
    NSString *detail = nil;
    NSString *symbol = @"circle";
    BOOL accentIcon = NO;
    BOOL dangerIcon = NO;
    BOOL showChevron = NO;

    if (showSwitch) {
        if ([command isEqualToString:kCollapseCommand]) {
            subtitle = @"长串里只显示前几段";
        } else if ([command isEqualToString:kBigImageCommand]) {
            subtitle = @"直接显示原图尺寸";
        } else if ([command isEqualToString:kImageManagerButtonCommand]) {
            subtitle = @"首页右下角浮动按钮";
        } else if ([command isEqualToString:kRecordPageCommand]) {
            subtitle = @"再次打开串时回到上次位置";
        }
    }

    if ([command isEqualToString:kSwitchCommandImage]) {
        symbol = @"photo";
        accentIcon = YES;
    } else if ([command isEqualToString:kQuickScrollCommand]) {
        symbol = @"arrow.up.arrow.down";
    } else if ([command isEqualToString:kCollapseCommand]) {
        symbol = @"rectangle.compress.vertical";
    } else if ([command isEqualToString:kTextSizeCommand]) {
        symbol = @"textformat.size";
        detail = [self textSizeTitle];
        showChevron = YES;
        accentIcon = YES;
    } else if ([command isEqualToString:kThemeCommand]) {
        symbol = @"moon";
        detail = [self themeTitle];
        showChevron = YES;
    } else if ([command isEqualToString:kBigImageCommand]) {
        symbol = @"arrow.up.left.and.arrow.down.right";
    } else if ([command isEqualToString:kAutoDownloadCommand]) {
        symbol = @"arrow.down.circle";
    } else if ([command isEqualToString:kAutoOpenCommand]) {
        symbol = @"photo.on.rectangle";
    } else if ([command isEqualToString:kImageManagerButtonCommand]) {
        symbol = @"photo.stack";
    } else if ([command isEqualToString:kDraftCommand]) {
        symbol = @"doc.text";
    } else if ([command isEqualToString:kRecordPageCommand]) {
        symbol = @"clock";
    } else if ([command isEqualToString:kTimelineCommand]) {
        symbol = @"clock.arrow.circlepath";
        detail = [czzTimelineManager displayTitleForTimeline:[czzTimelineManager sharedManager].selectedTimeline];
        showChevron = YES;
    } else if ([command isEqualToString:kImageManagerCommand]) {
        symbol = @"photo.on.rectangle";
        accentIcon = YES;
        czzImageCacheManager *cache = [czzImageCacheManager sharedInstance];
        NSInteger count = cache.fullsizeImages.count + cache.thumbnailImages.count;
        detail = [NSString stringWithFormat:@"%ld 张 · %@", (long)count, [cache totalSizeForThumbnails]];
        showChevron = YES;
    } else if ([command isEqualToString:kCookieManagerCommand]) {
        symbol = @"key.fill";
        accentIcon = YES;
        NSInteger count = [CookieManager currentACCookies].count;
        detail = [NSString stringWithFormat:@"%ld 个", (long)count];
        showChevron = YES;
    } else if ([command isEqualToString:kSubscriptionsCommand]) {
        symbol = @"bell.fill";
        accentIcon = YES;
        NSInteger count = [czzSubscriptionManager sharedManager].records.count;
        detail = [NSString stringWithFormat:@"%ld 个", (long)count];
        showChevron = YES;
    } else if ([command isEqualToString:kMyPostsCommand]) {
        symbol = @"text.bubble";
        accentIcon = YES;
        NSInteger count = [czzMyPostsManager sharedManager].posts.count;
        detail = [NSString stringWithFormat:@"%ld 条", (long)count];
        showChevron = YES;
    } else if ([command isEqualToString:kMarkerManagerCommand]) {
        symbol = @"flag.fill";
        accentIcon = YES;
        czzMarkerManager *marker = [czzMarkerManager sharedInstance];
        NSInteger count = marker.highlightedUIDs.count + marker.pendingHighlightUIDs.count + marker.blockedUIDs.count;
        detail = [NSString stringWithFormat:@"%ld 个", (long)count];
        showChevron = YES;
    } else if ([command isEqualToString:kClearCacheCommand]) {
        symbol = @"trash";
        dangerIcon = YES;
        subtitle = @"缩图与网络缓存";
    } else if ([command isEqualToString:kLocalBackupCommand]) {
        symbol = @"externaldrive";
        detail = @"JSON";
        showChevron = YES;
    } else if ([command isEqualToString:kAuthorPageCommand]) {
        symbol = @"person.crop.circle";
        detail = @"打开";
        showChevron = YES;
    } else if ([command isEqualToString:kDonationCommand]) {
        symbol = @"heart";
        accentIcon = YES;
        showChevron = YES;
    } else if ([command isEqualToString:kVersionCommand]) {
        symbol = @"info.circle";
        detail = [NSString stringWithFormat:@"%@ (%@)",
                  [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"4.48",
                  [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleVersion"] ?: @"4.48.1"];
    } else if ([command isEqualToString:kPrivacyCommand]) {
        symbol = @"lock.shield";
        detail = @"仅保存在本机";
        showChevron = YES;
    }

    [cell configureWithTitle:command
                    subtitle:subtitle
                      detail:detail
                      symbol:symbol
                  accentIcon:accentIcon
                  dangerIcon:dangerIcon
                  showSwitch:showSwitch
                    switchOn:showSwitch ? [self switchOnForCommand:command] : NO
                  showChevron:showChevron];
    if (showSwitch) {
        [cell.toggle removeTarget:self action:@selector(switchDidChanged:) forControlEvents:UIControlEventValueChanged];
        [cell.toggle addTarget:self action:@selector(switchDidChanged:) forControlEvents:UIControlEventValueChanged];
    }
    cell.selectionStyle = ([command isEqualToString:kVersionCommand]) ? UITableViewCellSelectionStyleNone : cell.selectionStyle;
    return cell;
}

- (BOOL)isSwitchCommand:(NSString *)command {
    return [command isEqualToString:kSwitchCommandImage] ||
        [command isEqualToString:kQuickScrollCommand] ||
        [command isEqualToString:kCollapseCommand] ||
        [command isEqualToString:kBigImageCommand] ||
        [command isEqualToString:kAutoDownloadCommand] ||
        [command isEqualToString:kAutoOpenCommand] ||
        [command isEqualToString:kImageManagerButtonCommand] ||
        [command isEqualToString:kDraftCommand] ||
        [command isEqualToString:kRecordPageCommand];
}

- (BOOL)switchOnForCommand:(NSString *)command {
    if ([command isEqualToString:kSwitchCommandImage]) return settingsCentre.userDefShouldDisplayThumbnail;
    if ([command isEqualToString:kQuickScrollCommand]) return settingsCentre.userDefShouldShowOnScreenCommand;
    if ([command isEqualToString:kCollapseCommand]) return settingsCentre.userDefShouldCollapseLongContent;
    if ([command isEqualToString:kBigImageCommand]) return settingsCentre.userDefShouldUseBigImage;
    if ([command isEqualToString:kAutoDownloadCommand]) return settingsCentre.userDefShouldAutoDownloadImage;
    if ([command isEqualToString:kAutoOpenCommand]) return settingsCentre.userDefShouldAutoOpenImage;
    if ([command isEqualToString:kImageManagerButtonCommand]) return settingsCentre.shouldShowImageManagerButton;
    if ([command isEqualToString:kDraftCommand]) return settingsCentre.userDefShouldShowDraft;
    if ([command isEqualToString:kRecordPageCommand]) return settingsCentre.userDefRecordPageNumber;
    return NO;
}

- (NSString *)textSizeTitle {
    switch (settingsCentre.threadTextSize) {
        case TextSizeBig: return @"偏大";
        case TextSizeExtraBig: return @"特大";
        case TextSizeSmall: return @"偏小";
        default: return @"默认";
    }
}

- (NSString *)themeTitle {
    if (settingsCentre.userDefUseSystemNightMode) return @"跟随系统";
    return settingsCentre.userDefNightyMode ? @"黑夜模式" : @"普通模式";
}

- (void)switchDidChanged:(UISwitch *)switchControl {
    UIView *view = switchControl;
    while (view && ![view isKindOfClass:[UITableViewCell class]]) {
        view = view.superview;
    }
    NSIndexPath *indexPath = [self.settingsTableView indexPathForCell:(UITableViewCell *)view];
    if (!indexPath || indexPath.section >= self.sectionCommands.count) {
        return;
    }
    NSString *command = self.sectionCommands[indexPath.section][indexPath.row];
    if ([command isEqualToString:kSwitchCommandImage]) settingsCentre.userDefShouldDisplayThumbnail = switchControl.isOn;
    else if ([command isEqualToString:kQuickScrollCommand]) settingsCentre.userDefShouldShowOnScreenCommand = switchControl.isOn;
    else if ([command isEqualToString:kCollapseCommand]) settingsCentre.userDefShouldCollapseLongContent = switchControl.isOn;
    else if ([command isEqualToString:kBigImageCommand]) settingsCentre.userDefShouldUseBigImage = switchControl.isOn;
    else if ([command isEqualToString:kAutoDownloadCommand]) settingsCentre.userDefShouldAutoDownloadImage = switchControl.isOn;
    else if ([command isEqualToString:kAutoOpenCommand]) settingsCentre.userDefShouldAutoOpenImage = switchControl.isOn;
    else if ([command isEqualToString:kImageManagerButtonCommand]) settingsCentre.shouldShowImageManagerButton = switchControl.isOn;
    else if ([command isEqualToString:kDraftCommand]) settingsCentre.userDefShouldShowDraft = switchControl.isOn;
    else if ([command isEqualToString:kRecordPageCommand]) settingsCentre.userDefRecordPageNumber = switchControl.isOn;

    [czzBannerNotificationUtil displayMessage:[NSString stringWithFormat:@"%@: %@", command, switchControl.isOn ? @"开启" : @"关闭"]
                                     position:BannerNotificationPositionTop];
    [settingsCentre saveSettings];
    [self prepareCommands];
    [self.settingsTableView reloadData];
    [[czzHomeViewManager sharedManager] reloadData];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSString *command = self.sectionCommands[indexPath.section][indexPath.row];
    if ([command isEqualToString:kTextSizeCommand]) {
        czzTextSizeSelectorViewController *textSizeSelector = [czzTextSizeSelectorViewController new];
        textSizeSelector.delegate = self;
        [CIVSheet configure:textSizeSelector];
        [self presentViewController:textSizeSelector animated:YES completion:nil];
    } else if ([command isEqualToString:kThemeCommand]) {
        ThemeSelectorViewController *themeSelector = [ThemeSelectorViewController new];
        [CIVSheet configure:themeSelector];
        [self presentViewController:themeSelector animated:YES completion:nil];
    } else if ([command isEqualToString:kImageManagerCommand]) {
        [self.navigationController pushViewController:[czzImageManagerViewController new] animated:YES];
    } else if ([command isEqualToString:kCookieManagerCommand]) {
        [self.navigationController pushViewController:[czzCookieManagerViewController new] animated:YES];
    } else if ([command isEqualToString:kSubscriptionsCommand]) {
        [self.navigationController pushViewController:[czzSubscriptionViewController new] animated:YES];
    } else if ([command isEqualToString:kMyPostsCommand]) {
        [self.navigationController pushViewController:[czzMyPostsViewController new] animated:YES];
    } else if ([command isEqualToString:kTimelineCommand]) {
        [czzTimelinePicker presentFromViewController:self selectionHandler:^(czzTimeline *timeline) {
            [[czzHomeViewManager sharedManager] activateTimelineForSelection:NO];
        }];
    } else if ([command isEqualToString:kMarkerManagerCommand]) {
        AddMarkerViewController *markerViewController = [[AddMarkerViewController alloc] initWithStyle:UITableViewStylePlain];
        CustomAppearanceNavigationController *nav = [[CustomAppearanceNavigationController alloc] initWithRootViewController:markerViewController];
        [self presentViewController:nav animated:YES completion:nil];
    } else if ([command isEqualToString:kClearCacheCommand]) {
        [self presentClearCacheSheet];
    } else if ([command isEqualToString:kLocalBackupCommand]) {
        [self presentLocalBackupSheet];
    } else if ([command isEqualToString:kDonationCommand]) {
        [self openDonationLink];
    } else if ([command isEqualToString:kAuthorPageCommand]) {
        [self openHomePage];
    } else if ([command isEqualToString:kPrivacyCommand]) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"隐私与数据"
                                                                       message:@"收藏、历史、草稿、标记和饼干都只保存在本机；换设备不会自动同步。"
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
    }
}

// On iOS 26 an action sheet is shown as an anchored popover, which hides its
// cancel action. Use an alert there so 取消 is always visible.
- (UIAlertControllerStyle)settingsConfirmationStyle {
    if (@available(iOS 26.0, *)) {
        return UIAlertControllerStyleAlert;
    }
    return UIAlertControllerStyleActionSheet;
}

- (void)presentClearCacheSheet {
    UIAlertController *actionSheet = [UIAlertController alertControllerWithTitle:@"清空缓存"
                                                                         message:@"会移除缩图与网络缓存，之后浏览帖子时会重新下载。"
                                                                  preferredStyle:[self settingsConfirmationStyle]];
    [actionSheet addAction:[UIAlertAction actionWithTitle:@"清空图片与网络缓存"
                                                    style:UIAlertActionStyleDestructive
                                                  handler:^(UIAlertAction *action) {
        [ProgressOverlay showInView:self.view];
        [[NSOperationQueue currentQueue] addOperationWithBlock:^{
            [[czzImageCacheManager sharedInstance] removeFullSizeImages];
            [[czzImageCacheManager sharedInstance] removeThumbnails];
            [[NSURLCache sharedURLCache] removeAllCachedResponses];
            dispatch_async(dispatch_get_main_queue(), ^{
                [czzBannerNotificationUtil displayMessage:@"图片缓存已清空" position:BannerNotificationPositionTop];
                [ProgressOverlay hideFromView:self.view animated:YES];
                [self.settingsTableView reloadData];
            });
        }];
    }]];
    [actionSheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    actionSheet.popoverPresentationController.sourceView = self.view;
    actionSheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
    [self presentViewController:actionSheet animated:YES completion:nil];
}

- (void)presentLocalBackupSheet {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"备份与恢复"
                                                                   message:@"导出/导入订阅、我的发言、标记、草稿、收藏、历史与阅读进度（JSON，仅本机数据，不含登录饼干；但包含订阅 UUID 密钥，请私下保管）。"
                                                            preferredStyle:[self settingsConfirmationStyle]];
    __weak typeof(self) weakSelf = self;
    [sheet addAction:[UIAlertAction actionWithTitle:@"复制备份到剪贴板" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [weakSelf confirmBackupExportThenPerform:^{
            NSError *error = nil;
            NSString *json = [czzLocalDataBackup exportJSONStringWithError:&error];
            if (!json.length) {
                [czzBannerNotificationUtil displayMessage:error.localizedDescription ?: @"导出失败" position:BannerNotificationPositionTop];
                return;
            }
            [[UIPasteboard generalPasteboard] setString:json];
            [czzBannerNotificationUtil displayMessage:@"备份 JSON 已复制到剪贴板" position:BannerNotificationPositionTop];
        }];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"分享备份" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [weakSelf confirmBackupExportThenPerform:^{
            NSError *error = nil;
            NSString *json = [czzLocalDataBackup exportJSONStringWithError:&error];
            if (!json.length) {
                [czzBannerNotificationUtil displayMessage:error.localizedDescription ?: @"导出失败" position:BannerNotificationPositionTop];
                return;
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                UIActivityViewController *activity = [[UIActivityViewController alloc] initWithActivityItems:@[json] applicationActivities:nil];
                activity.popoverPresentationController.sourceView = weakSelf.view;
                activity.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(weakSelf.view.bounds), CGRectGetMidY(weakSelf.view.bounds), 1, 1);
                [weakSelf presentViewController:activity animated:YES completion:nil];
            });
        }];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"从剪贴板恢复" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        NSString *json = [[UIPasteboard generalPasteboard] string];
        if (!json.length) {
            [czzBannerNotificationUtil displayMessage:@"剪贴板没有备份内容" position:BannerNotificationPositionTop];
            return;
        }
        UIAlertController *confirm = [UIAlertController alertControllerWithTitle:@"恢复本地数据？"
                                                                         message:@"将用剪贴板中的备份覆盖当前订阅、我的发言、标记、草稿、收藏与历史。"
                                                                  preferredStyle:UIAlertControllerStyleAlert];
        [confirm addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [confirm addAction:[UIAlertAction actionWithTitle:@"恢复" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *confirmAction) {
            NSError *error = nil;
            if ([czzLocalDataBackup importJSONString:json error:&error]) {
                [czzBannerNotificationUtil displayMessage:@"本地数据已恢复" position:BannerNotificationPositionTop];
                [weakSelf.settingsTableView reloadData];
                [[czzHomeViewManager sharedManager] reloadData];
            } else {
                [czzBannerNotificationUtil displayMessage:error.localizedDescription ?: @"备份格式无效" position:BannerNotificationPositionTop];
            }
        }]];
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf presentViewController:confirm animated:YES completion:nil];
        });
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.view;
    sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)confirmBackupExportThenPerform:(void (^)(void))completion {
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIAlertController *confirm = [UIAlertController alertControllerWithTitle:@"导出包含订阅密钥"
                                                                         message:[czzLocalDataBackup backupSecurityWarning]
                                                                  preferredStyle:UIAlertControllerStyleAlert];
        [confirm addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [confirm addAction:[UIAlertAction actionWithTitle:@"继续导出" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            if (completion) {
                completion();
            }
        }]];
        [weakSelf presentViewController:confirm animated:YES completion:nil];
    });
}

- (void)debugAction:(id)sender {
    [NavigationManager pushViewController:[czzDebugSettingsTableViewController new] animated:YES];
}

#pragma mark - Text size delegate

- (void)textSizeSelected:(czzTextSizeSelectorViewController *)viewController textSize:(ThreadViewTextSize)size {
    if (size != settingsCentre.threadTextSize) {
        settingsCentre.threadTextSize = size;
        [settingsCentre saveSettings];
        [self.settingsTableView reloadData];
        [[czzHomeViewManager sharedManager] reloadData];
    }
}

#pragma mark - Links

- (void)openHomePage {
    NSString *homePageURL = @"http://www.weibo.com/u/3868827431";
    [czzURLHandler handleURL:[NSURL URLWithString:homePageURL]];
}

- (void)openDonationLink {
    NSURL *donationLinkURL = [NSURL URLWithString:settingsCentre.donationLink];
    if (donationLinkURL && settingsCentre.donationLink.length > 0) {
        [czzURLHandler handleURL:donationLinkURL];
    } else {
        [czzBannerNotificationUtil displayMessage:@"谢谢，现在作者并不需要捐款。" position:BannerNotificationPositionTop];
    }
}

@end
