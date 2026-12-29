//
//  czzForumsViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig on 29/09/13.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import "czzForumsViewController.h"
#import "czzForumGroup.h"
#import "czzAppDelegate.h"
#import "czzSettingsCentre.h"
#import "czzForum.h"
#import "czzForumManager.h"
#import "czzHomeViewManager.h"
#import "czzTimelineManager.h"
#import "czzTimeline.h"
#import "czzTimelinePicker.h"
#import "czzTimelineSettingsViewController.h"
#import "czzMoreInfoViewController.h"
#import "NSString+HTML.h"
#import "SlideNavigationController.h"
#import "CustomImageBoardViewer-Swift.h"

NSString * const kForumPickedNotification = @"ForumNamePicked";
NSString * const kPickedForum = @"PickedForum";
NSString * const kPickedTimeline = @"kPickedTimeline";

static NSString * const kForumCellIdentifier = @"forum_drawer_cell";
static NSString * const kFavoriteForumIDsKey = @"CIVFavoriteForumIDs";
static NSString * const kTimelineSettingsRowIdentifier = @"CIVTimelineSettingsRow";

@interface CIVForumDrawerCell : UITableViewCell
@property (strong, nonatomic) UIView *pillView;
@property (strong, nonatomic) UILabel *titleLabel;
@property (strong, nonatomic) UIImageView *chevronView;
@property (strong, nonatomic) UIImageView *checkView;
- (void)configureWithTitle:(NSString *)title
                     symbol:(NSString *)symbol
                   selected:(BOOL)selected
                  favourite:(BOOL)favourite;
@end

@implementation CIVForumDrawerCell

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
        _titleLabel.numberOfLines = 1;
        [_pillView addSubview:_titleLabel];

        _chevronView = [[UIImageView alloc] init];
        _chevronView.translatesAutoresizingMaskIntoConstraints = NO;
        _chevronView.image = [CIVIcon imageWithSystemName:@"chevron.right" pointSize:12 weight:UIImageSymbolWeightSemibold];
        _chevronView.tintColor = [CIVPalette tertiaryInk];
        _chevronView.contentMode = UIViewContentModeScaleAspectFit;
        [_pillView addSubview:_chevronView];

        _checkView = [[UIImageView alloc] init];
        _checkView.translatesAutoresizingMaskIntoConstraints = NO;
        _checkView.image = [CIVIcon imageWithSystemName:@"checkmark" pointSize:14 weight:UIImageSymbolWeightSemibold];
        _checkView.tintColor = [CIVPalette accentInk];
        [_pillView addSubview:_checkView];

        [NSLayoutConstraint activateConstraints:@[
            [_pillView.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:2],
            [_pillView.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-2],
            [_pillView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:8],
            [_pillView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-8],
            [_titleLabel.leadingAnchor constraintEqualToAnchor:_pillView.leadingAnchor constant:12],
            [_titleLabel.topAnchor constraintEqualToAnchor:_pillView.topAnchor constant:10],
            [_titleLabel.bottomAnchor constraintEqualToAnchor:_pillView.bottomAnchor constant:-10],
            [_titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_chevronView.leadingAnchor constant:-8],
            [_chevronView.trailingAnchor constraintEqualToAnchor:_pillView.trailingAnchor constant:-12],
            [_chevronView.centerYAnchor constraintEqualToAnchor:_pillView.centerYAnchor],
            [_chevronView.widthAnchor constraintEqualToConstant:10],
            [_chevronView.heightAnchor constraintEqualToConstant:16],
            [_checkView.trailingAnchor constraintEqualToAnchor:_pillView.trailingAnchor constant:-12],
            [_checkView.centerYAnchor constraintEqualToAnchor:_pillView.centerYAnchor],
            [_checkView.widthAnchor constraintEqualToConstant:18],
            [_checkView.heightAnchor constraintEqualToConstant:18]
        ]];
        [self.contentView.heightAnchor constraintGreaterThanOrEqualToConstant:46].active = YES;
    }
    return self;
}

- (void)configureWithTitle:(NSString *)title
                    symbol:(NSString *)symbol
                  selected:(BOOL)selected
                 favourite:(BOOL)favourite {
    (void)symbol;
    self.titleLabel.text = title;
    if (selected) {
        self.pillView.backgroundColor = [CIVPalette accentSoft];
        self.titleLabel.textColor = [CIVPalette accentInk];
        self.checkView.hidden = NO;
        self.chevronView.hidden = YES;
    } else {
        self.pillView.backgroundColor = [UIColor clearColor];
        self.titleLabel.textColor = [CIVPalette ink];
        self.checkView.hidden = YES;
        self.chevronView.hidden = NO;
        self.chevronView.tintColor = favourite ? [CIVPalette accentInk] : [CIVPalette tertiaryInk];
    }
    self.accessibilityLabel = selected ? [NSString stringWithFormat:@"%@，已选中", title] : title;
    self.accessibilityTraits = UIAccessibilityTraitButton;
}

@end

@interface czzForumsViewController () <UITextFieldDelegate>
@property (strong, nonatomic) czzForumManager *forumManager;
@property (strong, nonatomic) NSDate *lastUpdateTime;
@property (assign, nonatomic) NSTimeInterval updateInterval;
@property (strong, nonatomic) NSObject *customForumObserver;
@property (strong, nonatomic) UIView *drawerHeaderView;
@property (strong, nonatomic) CIVTextField *searchField;
@property (strong, nonatomic) UISegmentedControl *filterSegment;
@property (strong, nonatomic) NSArray<NSString *> *sectionTitles;
@property (strong, nonatomic) NSArray<NSArray *> *sectionForums;
@property (strong, nonatomic) NSMutableSet<NSNumber *> *favoriteForumIDs;
@end

@implementation czzForumsViewController

- (void)dealloc {
    if (self.customForumObserver) {
        [[NSNotificationCenter defaultCenter] removeObserver:self.customForumObserver];
        self.customForumObserver = nil;
    }
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (instancetype)initWithStyle:(UITableViewStyle)style {
    self = [super initWithStyle:style];
    if (self) {
        self.edgesForExtendedLayout = UIRectEdgeNone;
    }
    return self;
}

- (void)loadView {
    [super loadView];
    self.view.backgroundColor = [CIVPalette surface];
    self.tableView.backgroundColor = [CIVPalette surface];
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 46;
    self.tableView.sectionHeaderHeight = 34;
    self.tableView.sectionFooterHeight = 0;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    [self.tableView registerClass:[CIVForumDrawerCell class] forCellReuseIdentifier:kForumCellIdentifier];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.backBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"返回"
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:nil
                                                                            action:nil];
    self.updateInterval = 10 * 60;
    self.favoriteForumIDs = [NSMutableSet new];
    for (NSNumber *forumID in [[NSUserDefaults standardUserDefaults] arrayForKey:kFavoriteForumIDsKey]) {
        [self.favoriteForumIDs addObject:forumID];
    }
    self.forumManager = [czzForumManager sharedManager];
    [self buildHeader];
    [self buildFooter];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleSettingsChangedNotification)
                                                 name:settingsChangedNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleSelectedTimelineChangedNotification:)
                                                 name:kSelectedTimelineDidChangeNotification
                                               object:nil];
    // The drawer reveals its existing view without necessarily calling viewWillAppear.
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleSelectedTimelineChangedNotification:)
                                                 name:SlideNavigationControllerDidReveal
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleSelectedTimelineChangedNotification:)
                                                 name:kHomeViewManagerContentDidChangeNotification
                                               object:nil];
    __weak typeof(self) weakSelf = self;
    self.customForumObserver = [[NSNotificationCenter defaultCenter] addObserverForName:kCustomForumDidChangeNotification
                                                                                object:nil
                                                                                 queue:[NSOperationQueue mainQueue]
                                                                            usingBlock:^(NSNotification * _Nonnull note) {
        [weakSelf rebuildFilteredData];
    }];
    [self rebuildFilteredData];
    [self refreshContent];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationController.navigationBarHidden = YES;
    [self rebuildFilteredData];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    self.navigationController.navigationBarHidden = NO;
}

- (void)buildHeader {
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 170)];
    header.backgroundColor = [CIVPalette surface];
    self.drawerHeaderView = header;

    UIView *brandTile = [[UIView alloc] init];
    brandTile.translatesAutoresizingMaskIntoConstraints = NO;
    brandTile.backgroundColor = [CIVPalette accent];
    brandTile.layer.cornerRadius = 12;
    brandTile.layer.cornerCurve = kCACornerCurveContinuous;
    [header addSubview:brandTile];

    CIVBrandMarkView *mark = [[CIVBrandMarkView alloc] initWithFrame:CGRectZero];
    mark.translatesAutoresizingMaskIntoConstraints = NO;
    mark.tintColor = [CIVPalette accentOn];
    [brandTile addSubview:mark];

    UILabel *brandLabel = [[UILabel alloc] init];
    brandLabel.translatesAutoresizingMaskIntoConstraints = NO;
    brandLabel.font = [CIVTypography sheetTitle];
    brandLabel.adjustsFontForContentSizeCategory = YES;
    brandLabel.textColor = [CIVPalette ink];
    brandLabel.text = @"X岛";
    [header addSubview:brandLabel];

    UILabel *brandSubtitle = [[UILabel alloc] init];
    brandSubtitle.translatesAutoresizingMaskIntoConstraints = NO;
    brandSubtitle.font = [CIVTypography caption];
    brandSubtitle.adjustsFontForContentSizeCategory = YES;
    brandSubtitle.textColor = [CIVPalette secondaryInk];
    brandSubtitle.text = @"匿名版 · 发现讨论";
    [header addSubview:brandSubtitle];

    UIButton *closeButton = [UIButton buttonWithType:UIButtonTypeSystem];
    closeButton.translatesAutoresizingMaskIntoConstraints = NO;
    [closeButton setImage:[CIVIcon imageWithSystemName:@"xmark" pointSize:15 weight:UIImageSymbolWeightSemibold] forState:UIControlStateNormal];
    closeButton.tintColor = [CIVPalette secondaryInk];
    closeButton.backgroundColor = [CIVPalette chip];
    closeButton.layer.cornerRadius = 22;
    closeButton.layer.cornerCurve = kCACornerCurveContinuous;
    closeButton.accessibilityLabel = @"关闭板块菜单";
    [closeButton addTarget:self action:@selector(closeMenuAction:) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:closeButton];

    CIVTextField *searchField = [[CIVTextField alloc] initWithPlaceholder:@"搜索板块" systemImageName:@"magnifyingglass"];
    searchField.returnKeyType = UIReturnKeySearch;
    searchField.autocorrectionType = UITextAutocorrectionTypeNo;
    searchField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    searchField.delegate = self;
    [searchField addTarget:self action:@selector(searchTextChanged:) forControlEvents:UIControlEventEditingChanged];
    self.searchField = searchField;
    [header addSubview:searchField];

    UISegmentedControl *filter = [[UISegmentedControl alloc] initWithItems:@[@"全部板块", @"收藏"]];
    filter.translatesAutoresizingMaskIntoConstraints = NO;
    filter.selectedSegmentIndex = 0;
    [filter addTarget:self action:@selector(filterChanged:) forControlEvents:UIControlEventValueChanged];
    [CIVStyle styleSegmentedControl:filter];
    self.filterSegment = filter;
    [header addSubview:filter];

    [NSLayoutConstraint activateConstraints:@[
        [brandTile.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:16],
        [brandTile.topAnchor constraintEqualToAnchor:header.topAnchor constant:14],
        [brandTile.widthAnchor constraintEqualToConstant:38],
        [brandTile.heightAnchor constraintEqualToConstant:38],
        [mark.centerXAnchor constraintEqualToAnchor:brandTile.centerXAnchor],
        [mark.centerYAnchor constraintEqualToAnchor:brandTile.centerYAnchor],
        [mark.widthAnchor constraintEqualToConstant:24],
        [mark.heightAnchor constraintEqualToConstant:24],
        [brandLabel.leadingAnchor constraintEqualToAnchor:brandTile.trailingAnchor constant:10],
        [brandLabel.topAnchor constraintEqualToAnchor:brandTile.topAnchor constant:-1],
        [brandSubtitle.leadingAnchor constraintEqualToAnchor:brandLabel.leadingAnchor],
        [brandSubtitle.topAnchor constraintEqualToAnchor:brandLabel.bottomAnchor constant:1],
        [brandSubtitle.trailingAnchor constraintLessThanOrEqualToAnchor:closeButton.leadingAnchor constant:-8],
        [closeButton.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-16],
        [closeButton.centerYAnchor constraintEqualToAnchor:brandTile.centerYAnchor],
        [closeButton.widthAnchor constraintEqualToConstant:44],
        [closeButton.heightAnchor constraintEqualToConstant:44],
        [searchField.topAnchor constraintEqualToAnchor:brandTile.bottomAnchor constant:14],
        [searchField.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:16],
        [searchField.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-16],
        [filter.topAnchor constraintEqualToAnchor:searchField.bottomAnchor constant:10],
        [filter.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:16],
        [filter.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-16],
        [filter.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-8]
    ]];
    self.tableView.tableHeaderView = header;
}

- (void)buildFooter {
    UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 48)];
    footer.backgroundColor = [CIVPalette surface];
    UILabel *versionLabel = [[UILabel alloc] init];
    versionLabel.translatesAutoresizingMaskIntoConstraints = NO;
    versionLabel.font = [CIVTypography caption];
    versionLabel.adjustsFontForContentSizeCategory = YES;
    versionLabel.textColor = [CIVPalette tertiaryInk];
    NSString *version = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"";
    versionLabel.text = [NSString stringWithFormat:@"X岛 %@ · 本机保存", version];
    [footer addSubview:versionLabel];
    [NSLayoutConstraint activateConstraints:@[
        [versionLabel.leadingAnchor constraintEqualToAnchor:footer.leadingAnchor constant:18],
        [versionLabel.centerYAnchor constraintEqualToAnchor:footer.centerYAnchor]
    ]];
    self.tableView.tableFooterView = footer;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.drawerHeaderView && CGRectGetWidth(self.tableView.bounds) > 0) {
        CGFloat width = CGRectGetWidth(self.tableView.bounds);
        CGSize fitted = [self.drawerHeaderView systemLayoutSizeFittingSize:CGSizeMake(width, 0)
                                            withHorizontalFittingPriority:UILayoutPriorityRequired
                                                  verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
        CGRect frame = self.drawerHeaderView.frame;
        if (CGRectGetWidth(frame) != width || fabs(CGRectGetHeight(frame) - fitted.height) > 0.5) {
            frame.size = CGSizeMake(width, fitted.height);
            self.drawerHeaderView.frame = frame;
            [self.drawerHeaderView layoutIfNeeded];
            self.tableView.tableHeaderView = self.drawerHeaderView;
        }
    }
}

#pragma mark - Data

- (NSString *)displayNameForForum:(czzForum *)forum {
    if (forum.screenName.length) {
        return [forum.screenName stringByConvertingHTMLToPlainText];
    }
    return forum.name ?: @"";
}

- (BOOL)isFavoriteForum:(czzForum *)forum {
    return [self.favoriteForumIDs containsObject:@(forum.forumID)];
}

- (void)setFavoriteForum:(czzForum *)forum favorite:(BOOL)favorite {
    NSNumber *forumID = @(forum.forumID);
    if (favorite) {
        [self.favoriteForumIDs addObject:forumID];
    } else {
        [self.favoriteForumIDs removeObject:forumID];
    }
    NSArray *IDs = [self.favoriteForumIDs.allObjects sortedArrayUsingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) {
        return [a compare:b];
    }];
    [[NSUserDefaults standardUserDefaults] setObject:IDs forKey:kFavoriteForumIDsKey];
}

- (void)rebuildFilteredData {
    NSString *query = [self.searchField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].lowercaseString;
    BOOL favoritesOnly = self.filterSegment.selectedSegmentIndex == 1;
    NSMutableArray<NSString *> *titles = [NSMutableArray new];
    NSMutableArray<NSArray *> *sections = [NSMutableArray new];

    for (czzForumGroup *group in self.forumManager.forumGroups) {
        NSMutableArray *matched = [NSMutableArray new];
        for (czzForum *forum in group.forums) {
            NSString *displayName = [self displayNameForForum:forum];
            if (query.length && [displayName.lowercaseString rangeOfString:query].location == NSNotFound) {
                continue;
            }
            if (favoritesOnly && ![self isFavoriteForum:forum]) {
                continue;
            }
            [matched addObject:forum];
        }
        if (!favoritesOnly && query.length == 0 && [group isEqual:self.forumManager.forumGroups.firstObject]) {
            NSUInteger insertionIndex = 0;
            if (settingCentre.timeline_url.length) {
                [matched insertObject:[NSNull null] atIndex:0];
                insertionIndex = 1;
            }
            [matched insertObject:kTimelineSettingsRowIdentifier atIndex:insertionIndex];
        }
        if (matched.count) {
            [titles addObject:group.area ?: @"板块"];
            [sections addObject:matched];
        }
    }
    self.sectionTitles = titles;
    self.sectionForums = sections;
    [self.tableView reloadData];
}

#pragma mark - Data source / delegate

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.sectionForums.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.sectionForums[section].count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return self.sectionTitles[section];
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    UITableViewHeaderFooterView *header = [tableView dequeueReusableHeaderFooterViewWithIdentifier:@"forum_section_header"];
    if (!header) {
        header = [[UITableViewHeaderFooterView alloc] initWithReuseIdentifier:@"forum_section_header"];
        header.contentView.backgroundColor = [CIVPalette surface];
        header.textLabel.font = [CIVTypography caption];
        header.textLabel.adjustsFontForContentSizeCategory = YES;
        header.textLabel.textColor = [CIVPalette secondaryInk];
    }
    header.textLabel.text = self.sectionTitles[section];
    return header;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    CIVForumDrawerCell *cell = [tableView dequeueReusableCellWithIdentifier:kForumCellIdentifier forIndexPath:indexPath];
    id item = self.sectionForums[indexPath.section][indexPath.row];
    if ([item isEqual:kTimelineSettingsRowIdentifier]) {
        [cell configureWithTitle:@"时间线公告与筛选" symbol:@"slider.horizontal.3" selected:NO favourite:NO];
        return cell;
    }
    if (item == [NSNull null]) {
        BOOL selected = [czzHomeViewManager sharedManager].isShowingLatestResponse;
        NSString *name = [czzTimelineManager displayTitleForTimeline:[czzTimelineManager sharedManager].selectedTimeline];
        [cell configureWithTitle:[NSString stringWithFormat:@"时间线 · %@", name] symbol:@"clock" selected:selected favourite:NO];
        return cell;
    }
    czzForum *forum = (czzForum *)item;
    czzHomeViewManager *homeManager = [czzHomeViewManager sharedManager];
    BOOL selected = homeManager.forum != nil &&
        homeManager.forum.forumID == forum.forumID &&
        !homeManager.isShowingLatestResponse;
    [cell configureWithTitle:[self displayNameForForum:forum]
                      symbol:@"bubble.left.and.bubble.right"
                    selected:selected
                   favourite:[self isFavoriteForum:forum]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    id item = self.sectionForums[indexPath.section][indexPath.row];
    if ([item isEqual:kTimelineSettingsRowIdentifier]) {
        [self openTimelineSettings];
        return;
    }
    if (item == [NSNull null]) {
        [czzTimelinePicker presentFromViewController:self selectionHandler:^(czzTimeline *timeline) {
            [[czzHomeViewManager sharedManager] activateTimelineForSelection:NO];
            [[SlideNavigationController sharedInstance] closeMenuWithCompletion:nil];
        }];
        return;
    } else if ([item isKindOfClass:[czzForum class]]) {
        [[NSNotificationCenter defaultCenter] postNotificationName:kForumPickedNotification
                                                            object:self
                                                          userInfo:@{kPickedForum: item}];
    }
    [[SlideNavigationController sharedInstance] closeMenuWithCompletion:nil];
}

- (void)openTimelineSettings {
    if (!self.navigationController) {
        return;
    }
    self.navigationController.navigationBarHidden = NO;
    czzTimelineSettingsViewController *settings = [czzTimelineSettingsViewController new];
    settings.homeViewManager = [czzHomeViewManager sharedManager];
    [self.navigationController pushViewController:settings animated:YES];
}

- (UIContextMenuConfiguration *)tableView:(UITableView *)tableView
contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath
                                    point:(CGPoint)point API_AVAILABLE(ios(13.0)) {
    id item = self.sectionForums[indexPath.section][indexPath.row];
    if (![item isKindOfClass:[czzForum class]]) {
        return nil;
    }
    czzForum *forum = (czzForum *)item;
    BOOL favorite = [self isFavoriteForum:forum];
    NSString *title = favorite ? @"取消收藏板块" : @"收藏板块";
    return [UIContextMenuConfiguration configurationWithIdentifier:nil
                                                   previewProvider:nil
                                                    actionProvider:^UIMenu * _Nullable(NSArray<UIMenuElement *> * _Nonnull suggestedActions) {
        UIAction *action = [UIAction actionWithTitle:title
                                               image:[CIVIcon imageWithSystemName:favorite ? @"star.slash" : @"star"]
                                          identifier:nil
                                             handler:^(__kindof UIAction * _Nonnull action) {
            [self setFavoriteForum:forum favorite:!favorite];
            [self rebuildFilteredData];
        }];
        return [UIMenu menuWithTitle:@"" children:@[action]];
    }];
}

#pragma mark - UI actions

- (void)closeMenuAction:(id)sender {
    [[SlideNavigationController sharedInstance] closeMenuWithCompletion:nil];
}

- (void)searchTextChanged:(UITextField *)sender {
    [self rebuildFilteredData];
}

- (void)filterChanged:(UISegmentedControl *)sender {
    [self rebuildFilteredData];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

- (IBAction)moreInfoAction:(id)sender {
    UINavigationController *navigationController = [[CustomAppearanceNavigationController alloc] initWithRootViewController:[czzMoreInfoViewController new]];
    navigationController.restorationIdentifier = NSStringFromClass([UINavigationController class]);
    [NavigationManager.delegate presentViewController:navigationController animated:YES completion:nil];
}

- (void)refreshContent {
    if (!self.lastUpdateTime || [[NSDate new] timeIntervalSinceDate:self.lastUpdateTime] > self.updateInterval) {
        self.lastUpdateTime = [NSDate new];
        [self refreshForums];
    }
}

- (void)refreshForums {
    __weak typeof(self) weakSelf = self;
    [self.forumManager updateForums:^(BOOL success, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf rebuildFilteredData];
        });
    }];
}

- (void)reloadDataSources {
    [self.forumManager resetForums];
    [self rebuildFilteredData];
}

- (void)handleSettingsChangedNotification {
    [self rebuildFilteredData];
}

- (void)handleSelectedTimelineChangedNotification:(NSNotification *)notification {
    if (!self.isViewLoaded) {
        return;
    }
    [self rebuildFilteredData];
}

@end
