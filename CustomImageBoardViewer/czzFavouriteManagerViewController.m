//
//  czzFavouriteManagerViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig on 21/12/2013.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import "czzFavouriteManagerViewController.h"
#import "czzThread.h"
#import "czzAppDelegate.h"
#import "czzThreadViewController.h"
#import "czzHomeViewController.h"
#import "czzSettingsCentre.h"
#import "czzFavouriteManager.h"
#import "czzHistoryManager.h"
#import "czzForum.h"
#import "czzForumManager.h"
#import "czzImageCacheManager.h"
#import "czzThreadTableView.h"
#import "czzBannerNotificationUtil.h"
#import "CustomImageBoardViewer-Swift.h"

NSInteger const bookmarkIndex = 0;
NSInteger const historyIndex = 1;

static NSInteger const browserHistoryIndex = 0;
static NSInteger const postsHistoryIndex = 1;
static NSInteger const respondsHistoryIndex = 2;
static NSString * const kSavedThreadCellIdentifier = @"saved_thread_cell";

@interface CIVSavedThreadCell : UITableViewCell
@property (strong, nonatomic) UIImageView *thumbView;
@property (strong, nonatomic) UILabel *metaLabel;
@property (strong, nonatomic) UILabel *timeLabel;
@property (strong, nonatomic) UILabel *excerptLabel;
@property (strong, nonatomic) UILabel *footerLabel;
@property (strong, nonatomic) UIImageView *trailingIconView;
@property (strong, nonatomic) NSLayoutConstraint *thumbWidthConstraint;
@property (strong, nonatomic) NSLayoutConstraint *thumbHeightConstraint;
@property (strong, nonatomic) NSLayoutConstraint *excerptBottomConstraint;
@property (strong, nonatomic) NSLayoutConstraint *footerBottomConstraint;
- (void)configureWithThread:(czzThread *)thread favourite:(BOOL)favourite;
@end

@implementation CIVSavedThreadCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.backgroundColor = [CIVPalette surface];
        self.contentView.backgroundColor = [CIVPalette surface];
        self.selectionStyle = UITableViewCellSelectionStyleDefault;

        _thumbView = [[UIImageView alloc] init];
        _thumbView.translatesAutoresizingMaskIntoConstraints = NO;
        _thumbView.backgroundColor = [CIVPalette surface2];
        _thumbView.layer.cornerRadius = 12;
        _thumbView.layer.cornerCurve = kCACornerCurveContinuous;
        _thumbView.clipsToBounds = YES;
        _thumbView.contentMode = UIViewContentModeScaleAspectFill;
        [self.contentView addSubview:_thumbView];

        _metaLabel = [[UILabel alloc] init];
        _metaLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _metaLabel.font = [CIVTypography caption];
        _metaLabel.adjustsFontForContentSizeCategory = YES;
        _metaLabel.textColor = [CIVPalette secondaryInk];
        _metaLabel.numberOfLines = 1;
        [self.contentView addSubview:_metaLabel];

        _timeLabel = [[UILabel alloc] init];
        _timeLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _timeLabel.font = [CIVTypography caption];
        _timeLabel.adjustsFontForContentSizeCategory = YES;
        _timeLabel.textColor = [CIVPalette secondaryInk];
        _timeLabel.textAlignment = NSTextAlignmentRight;
        _timeLabel.numberOfLines = 1;
        _timeLabel.hidden = YES;
        [_timeLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [_timeLabel setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [self.contentView addSubview:_timeLabel];

        _excerptLabel = [[UILabel alloc] init];
        _excerptLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _excerptLabel.font = [CIVTypography secondary];
        _excerptLabel.adjustsFontForContentSizeCategory = YES;
        _excerptLabel.textColor = [CIVPalette ink];
        _excerptLabel.numberOfLines = 2;
        _excerptLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [self.contentView addSubview:_excerptLabel];

        _footerLabel = [[UILabel alloc] init];
        _footerLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _footerLabel.font = [CIVTypography caption];
        _footerLabel.adjustsFontForContentSizeCategory = YES;
        _footerLabel.textColor = [CIVPalette secondaryInk];
        _footerLabel.numberOfLines = 1;
        [self.contentView addSubview:_footerLabel];

        _trailingIconView = [[UIImageView alloc] init];
        _trailingIconView.translatesAutoresizingMaskIntoConstraints = NO;
        _trailingIconView.contentMode = UIViewContentModeScaleAspectFit;
        [self.contentView addSubview:_trailingIconView];

        _thumbWidthConstraint = [_thumbView.widthAnchor constraintEqualToConstant:58];
        _thumbHeightConstraint = [_thumbView.heightAnchor constraintEqualToConstant:58];
        _excerptBottomConstraint = [_excerptLabel.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-12];
        _footerBottomConstraint = [_footerLabel.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-12];

        [NSLayoutConstraint activateConstraints:@[
            [_thumbView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:16],
            [_thumbView.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:12],
            [_thumbView.bottomAnchor constraintLessThanOrEqualToAnchor:self.contentView.bottomAnchor constant:-12],
            _thumbWidthConstraint,
            _thumbHeightConstraint,
            [_metaLabel.leadingAnchor constraintEqualToAnchor:_thumbView.trailingAnchor constant:12],
            [_metaLabel.topAnchor constraintEqualToAnchor:_thumbView.topAnchor],
            [_metaLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_timeLabel.leadingAnchor constant:-8],
            [_timeLabel.trailingAnchor constraintEqualToAnchor:_trailingIconView.leadingAnchor constant:-8],
            [_timeLabel.centerYAnchor constraintEqualToAnchor:_metaLabel.centerYAnchor],
            [_excerptLabel.leadingAnchor constraintEqualToAnchor:_metaLabel.leadingAnchor],
            [_excerptLabel.trailingAnchor constraintEqualToAnchor:_trailingIconView.leadingAnchor constant:-8],
            [_excerptLabel.topAnchor constraintEqualToAnchor:_metaLabel.bottomAnchor constant:2],
            [_footerLabel.leadingAnchor constraintEqualToAnchor:_metaLabel.leadingAnchor],
            [_footerLabel.topAnchor constraintEqualToAnchor:_excerptLabel.bottomAnchor constant:4],
            [_footerLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_trailingIconView.leadingAnchor constant:-8],
            _footerBottomConstraint,
            [_trailingIconView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-16],
            [_trailingIconView.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
            [_trailingIconView.widthAnchor constraintEqualToConstant:20],
            [_trailingIconView.heightAnchor constraintEqualToConstant:20]
        ]];
    }
    return self;
}

- (void)configureWithThread:(czzThread *)thread favourite:(BOOL)favourite {
    NSString *imageName = thread.imgSrc.lastPathComponent;
    UIImage *image = nil;
    if (imageName.length) {
        NSURL *thumbURL = [[czzImageCacheManager sharedInstance] pathForThumbnailWithName:imageName];
        if (thumbURL.path.length) {
            image = [UIImage imageWithContentsOfFile:thumbURL.path];
        }
        if (!image) {
            NSURL *fullURL = [[czzImageCacheManager sharedInstance] pathForImageWithName:imageName];
            if (fullURL.path.length) {
                image = [UIImage imageWithContentsOfFile:fullURL.path];
            }
        }
    }
    self.thumbView.image = image ?: [UIImage imageNamed:@"Icon.png"];
    self.metaLabel.text = [NSString stringWithFormat:@"%ld · %@", (long)thread.ID, thread.UID.length ? thread.UID : @"匿名"];
    self.excerptLabel.text = thread.content.string.length ? thread.content.string : @"（无正文）";

    NSString *forumName = @"X岛";
    for (czzForum *forum in [czzForumManager sharedManager].forums) {
        if (thread.fid == forum.forumID) {
            forumName = forum.name;
            break;
        }
    }
    NSDateFormatter *formatter = [NSDateFormatter new];
    formatter.dateFormat = @"HH:mm";
    NSString *time = thread.postDateTime ? [formatter stringFromDate:thread.postDateTime] : @"";
    self.thumbWidthConstraint.constant = favourite ? 58 : 52;
    self.thumbHeightConstraint.constant = favourite ? 58 : 52;
    self.thumbView.layer.cornerRadius = favourite ? 12 : 11;
    if (favourite) {
        self.timeLabel.hidden = YES;
        self.timeLabel.text = nil;
        self.footerLabel.hidden = NO;
        self.footerLabel.text = [NSString stringWithFormat:@"%@ · %ld 条回复", forumName, (long)thread.responseCount];
        self.excerptBottomConstraint.active = NO;
        self.footerBottomConstraint.active = YES;
        self.trailingIconView.image = [CIVIcon imageWithSystemName:@"star.fill" pointSize:16 weight:UIImageSymbolWeightMedium];
        self.trailingIconView.tintColor = [CIVPalette accent];
    } else {
        self.timeLabel.hidden = NO;
        self.timeLabel.text = time;
        self.footerLabel.hidden = YES;
        self.footerLabel.text = nil;
        self.excerptBottomConstraint.active = YES;
        self.footerBottomConstraint.active = NO;
        self.trailingIconView.image = [CIVIcon imageWithSystemName:@"chevron.right" pointSize:12 weight:UIImageSymbolWeightSemibold];
        self.trailingIconView.tintColor = [CIVPalette tertiaryInk];
    }
    [self setNeedsUpdateConstraints];
}

@end

@interface czzFavouriteManagerViewController () <UIStateRestoring>
@property (nonatomic, strong) NSIndexPath *selectedIndex;
@property (nonatomic, strong) NSMutableSet *internalThreads;
@property (nonatomic, strong) czzThread *selectedThread;
@property (weak, nonatomic) id selectedManager;
@property (nonatomic, strong) NSArray *updatedThreads;
@property (strong, nonatomic) UIView *segmentedHeaderView;
@property (strong, nonatomic) UILabel *sectionLabel;
@property (strong, nonatomic) UIBarButtonItem *editBarButton;
@end

@implementation czzFavouriteManagerViewController
@synthesize titleSegmentedControl;
@synthesize historyTypeSegmentedControl;
@synthesize tableView;
@synthesize threads;
@synthesize selectedThread;
@synthesize selectedManager;

- (void)loadView {
    UIView *rootView = [[UIView alloc] init];
    rootView.backgroundColor = [CIVPalette canvas];
    self.view = rootView;

    czzThreadTableView *threadView = [[czzThreadTableView alloc] initWithFrame:CGRectZero];
    threadView.translatesAutoresizingMaskIntoConstraints = NO;
    threadView.backgroundColor = [CIVPalette surface];
    threadView.separatorColor = [CIVPalette line];
    threadView.separatorInset = UIEdgeInsetsMake(0, 16, 0, 16);
    threadView.dataSource = self;
    threadView.delegate = self;
    threadView.rowHeight = UITableViewAutomaticDimension;
    threadView.estimatedRowHeight = 84;
    [threadView registerClass:[CIVSavedThreadCell class] forCellReuseIdentifier:kSavedThreadCellIdentifier];
    [rootView addSubview:threadView];
    self.tableView = threadView;

    UILayoutGuide *safeArea = rootView.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [threadView.topAnchor constraintEqualToAnchor:safeArea.topAnchor],
        [threadView.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor],
        [threadView.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor],
        [threadView.bottomAnchor constraintEqualToAnchor:safeArea.bottomAnchor]
    ]];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.navigationItem.title = @"收藏与历史";

    UIBarButtonItem *editItem = [[UIBarButtonItem alloc] initWithTitle:@"编辑"
                                                                 style:UIBarButtonItemStylePlain
                                                                target:self
                                                                action:@selector(editAction:)];
    editItem.accessibilityLabel = @"编辑列表";
    self.editBarButton = editItem;
    self.navigationItem.rightBarButtonItem = editItem;

    UISegmentedControl *titles = [[UISegmentedControl alloc] initWithItems:@[@"收藏", @"历史"]];
    titles.translatesAutoresizingMaskIntoConstraints = NO;
    titles.selectedSegmentIndex = 0;
    [titles addTarget:self action:@selector(titleSegmentedControlAction:) forControlEvents:UIControlEventValueChanged];
    [CIVStyle styleSegmentedControl:titles];
    self.titleSegmentedControl = titles;

    UISegmentedControl *historyTypes = [[UISegmentedControl alloc] initWithItems:@[@"浏览", @"发送", @"回复"]];
    historyTypes.translatesAutoresizingMaskIntoConstraints = NO;
    historyTypes.selectedSegmentIndex = 0;
    [historyTypes addTarget:self action:@selector(historyTypeSegmentedControlAction:) forControlEvents:UIControlEventValueChanged];
    [CIVStyle styleSegmentedControl:historyTypes];
    self.historyTypeSegmentedControl = historyTypes;

    UILabel *sectionLabel = [[UILabel alloc] init];
    sectionLabel.translatesAutoresizingMaskIntoConstraints = NO;
    sectionLabel.font = [CIVTypography caption];
    sectionLabel.adjustsFontForContentSizeCategory = YES;
    sectionLabel.textColor = [CIVPalette secondaryInk];
    self.sectionLabel = sectionLabel;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[titles, historyTypes, sectionLabel]];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 8;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 134)];
    header.backgroundColor = [CIVPalette canvas];
    [header addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:header.topAnchor constant:10],
        [stack.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-16],
        [stack.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-4],
        [titles.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        [historyTypes.heightAnchor constraintGreaterThanOrEqualToConstant:44]
    ]];
    self.segmentedHeaderView = header;
    tableView.tableHeaderView = header;

    self.titleSegmentedControl.selectedSegmentIndex = self.launchToIndex;
    [self copyDataFromManager];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.view.backgroundColor = [CIVPalette canvas];
    self.tableView.backgroundColor = [CIVPalette surface];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [historyManager saveCurrentState];
    [favouriteManager saveCurrentState];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.segmentedHeaderView && CGRectGetWidth(self.tableView.bounds) > 0) {
        CGFloat width = CGRectGetWidth(self.tableView.bounds);
        CGSize fittingSize = [self.segmentedHeaderView systemLayoutSizeFittingSize:CGSizeMake(width, 0)
                                                 withHorizontalFittingPriority:UILayoutPriorityRequired
                                                       verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
        CGFloat height = MAX(134, ceil(fittingSize.height));
        CGRect frame = self.segmentedHeaderView.frame;
        if (CGRectGetWidth(frame) != width || fabs(CGRectGetHeight(frame) - height) > 0.5) {
            frame.size = CGSizeMake(width, height);
            self.segmentedHeaderView.frame = frame;
            self.tableView.tableHeaderView = self.segmentedHeaderView;
        }
    }
}

#pragma mark - Table view

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.threads.count;
}

- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    CIVSavedThreadCell *cell = [table dequeueReusableCellWithIdentifier:kSavedThreadCellIdentifier forIndexPath:indexPath];
    czzThread *thread = self.threads[indexPath.row];
    [cell configureWithThread:thread favourite:self.titleSegmentedControl.selectedSegmentIndex == bookmarkIndex];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    self.selectedIndex = indexPath;
    if (indexPath.row < self.threads.count) {
        self.selectedThread = self.threads[indexPath.row];
        czzThreadViewController *threadViewController = [czzThreadViewController new];
        threadViewController.thread = self.selectedThread;
        [NavigationManager pushViewController:threadViewController animated:YES];
    }
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle != UITableViewCellEditingStyleDelete) {
        return;
    }
    if (indexPath.row >= self.threads.count) {
        [self copyDataFromManager];
        return;
    }
    czzThread *threadToDelete = self.threads[indexPath.row];
    if (self.titleSegmentedControl.selectedSegmentIndex == bookmarkIndex) {
        [favouriteManager removeFavourite:threadToDelete];
    } else if (self.titleSegmentedControl.selectedSegmentIndex == historyIndex) {
        [historyManager removeThread:threadToDelete fromList:[self selectedHistoryListType]];
    }
    [self copyDataFromManager];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return YES;
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.row >= self.threads.count) {
        return nil;
    }
    czzThread *threadToDelete = self.threads[indexPath.row];
    UIContextualAction *deleteAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
                                                                               title:@"移除"
                                                                             handler:^(UIContextualAction * _Nonnull action, UIView * _Nonnull sourceView, void (^ _Nonnull completionHandler)(BOOL)) {
        if (self.titleSegmentedControl.selectedSegmentIndex == bookmarkIndex) {
            [favouriteManager removeFavourite:threadToDelete];
        } else {
            [historyManager removeThread:threadToDelete fromList:[self selectedHistoryListType]];
        }
        [self copyDataFromManager];
        completionHandler(YES);
    }];
    return [UISwipeActionsConfiguration configurationWithActions:@[deleteAction]];
}

#pragma mark - Actions

- (IBAction)editAction:(id)sender {
    BOOL editing = !self.tableView.editing;
    [self.tableView setEditing:editing animated:YES];
    self.editBarButton.title = editing ? @"完成" : @"编辑";
}

- (IBAction)titleSegmentedControlAction:(id)sender {
    [self copyDataFromManager];
}

- (void)historyTypeSegmentedControlAction:(id)sender {
    [self copyDataFromManager];
}

- (void)clearCurrentListAction:(id)sender {
    czzHistoryListType listType = [self selectedHistoryListType];
    NSString *title = listType == czzHistoryListTypeBrowser ? @"清空浏览记录"
        : (listType == czzHistoryListTypePosted ? @"清空发送记录" : @"清空回复记录");
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
                                                                   message:@"此操作不可撤销"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    [alert addAction:[UIAlertAction actionWithTitle:@"确认清空"
                                              style:UIAlertActionStyleDestructive
                                            handler:^(UIAlertAction * _Nonnull action) {
        [historyManager clearList:listType];
        [self copyDataFromManager];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    alert.popoverPresentationController.sourceView = self.view;
    alert.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
    [self presentViewController:alert animated:YES completion:nil];
}

- (czzHistoryListType)selectedHistoryListType {
    switch (self.historyTypeSegmentedControl.selectedSegmentIndex) {
        case postsHistoryIndex:
            return czzHistoryListTypePosted;
        case respondsHistoryIndex:
            return czzHistoryListTypeResponded;
        case browserHistoryIndex:
        default:
            return czzHistoryListTypeBrowser;
    }
}

- (void)copyDataFromManager {
    BOOL isHistory = self.titleSegmentedControl.selectedSegmentIndex == historyIndex;
    if (!isHistory) {
        threads = [favouriteManager favouriteThreads].objectEnumerator.allObjects.mutableCopy;
        selectedManager = favouriteManager;
        self.historyTypeSegmentedControl.hidden = YES;
        self.sectionLabel.text = [NSString stringWithFormat:@"已收藏 %lu 条 · 左滑移除", (unsigned long)threads.count];
    } else {
        NSMutableOrderedSet *historyThreads;
        if (self.historyTypeSegmentedControl.selectedSegmentIndex == browserHistoryIndex) {
            historyThreads = [historyManager browserHistory];
        } else if (self.historyTypeSegmentedControl.selectedSegmentIndex == postsHistoryIndex) {
            historyThreads = historyManager.postedThreads;
        } else {
            historyThreads = historyManager.respondedThreads;
        }
        selectedManager = historyManager;
        threads = [NSMutableOrderedSet orderedSetWithArray:[[historyThreads reverseObjectEnumerator] allObjects]];
        self.historyTypeSegmentedControl.hidden = NO;
        self.sectionLabel.text = [NSString stringWithFormat:@"%lu 条记录 · 自动保存 100 条",
                                  (unsigned long)threads.count];
    }
    self.historyTypeSegmentedControl.enabled = isHistory;
    self.tableView.tableHeaderView = self.segmentedHeaderView;
    [self updateEmptyState];
    [self updateFooterAction];
    [self.tableView reloadData];
    [self.tableView setContentOffset:CGPointZero animated:NO];
}

- (void)updateEmptyState {
    if (self.threads.count > 0) {
        self.tableView.backgroundView = nil;
        return;
    }
    BOOL isHistory = self.titleSegmentedControl.selectedSegmentIndex == historyIndex;
    NSString *title = isHistory ? @"还没有浏览记录" : @"还没有收藏";
    NSString *message = isHistory ? @"打开过的帖子会按时间保存在这里。" : @"在帖子底部点按收藏，稍后可以从这里快速找回。";
    CIVEmptyStateView *empty = [CIVEmptyStateView emptyStateWithSymbol:isHistory ? @"clock" : @"star"
                                                                   title:title
                                                                 message:message
                                                             actionTitle:nil
                                                            actionSymbol:nil
                                                                  target:nil
                                                                  action:nil];
    empty.translatesAutoresizingMaskIntoConstraints = YES;
    empty.frame = self.tableView.bounds;
    empty.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.backgroundView = empty;
}

- (void)updateFooterAction {
    if (self.titleSegmentedControl.selectedSegmentIndex != historyIndex) {
        if (self.threads.count == 0) {
            self.tableView.tableFooterView = nil;
            return;
        }
        UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, CGRectGetWidth(self.tableView.bounds), 56)];
        footer.backgroundColor = [CIVPalette surface];
        footer.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        UILabel *note = [[UILabel alloc] init];
        note.translatesAutoresizingMaskIntoConstraints = NO;
        note.font = [CIVTypography caption];
        note.adjustsFontForContentSizeCategory = YES;
        note.textColor = [CIVPalette secondaryInk];
        note.numberOfLines = 0;
        note.text = @"收藏的串会保存在本机，换设备后不会自动同步。";
        [footer addSubview:note];
        [NSLayoutConstraint activateConstraints:@[
            [note.topAnchor constraintEqualToAnchor:footer.topAnchor constant:12],
            [note.leadingAnchor constraintEqualToAnchor:footer.leadingAnchor constant:16],
            [note.trailingAnchor constraintEqualToAnchor:footer.trailingAnchor constant:-16],
            [note.bottomAnchor constraintLessThanOrEqualToAnchor:footer.bottomAnchor constant:-8]
        ]];
        self.tableView.tableFooterView = footer;
        return;
    }
    UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, CGRectGetWidth(self.tableView.bounds), 76)];
    footer.backgroundColor = [CIVPalette canvas];
    footer.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    czzHistoryListType listType = [self selectedHistoryListType];
    NSString *title = listType == czzHistoryListTypeBrowser ? @"清空浏览记录"
        : (listType == czzHistoryListTypePosted ? @"清空发送记录" : @"清空回复记录");
    CIVButton *button = [CIVButton dangerButtonWithTitle:title systemImageName:@"trash"];
    [button addTarget:self action:@selector(clearCurrentListAction:) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:button];
    [NSLayoutConstraint activateConstraints:@[
        [button.topAnchor constraintEqualToAnchor:footer.topAnchor constant:16],
        [button.leadingAnchor constraintEqualToAnchor:footer.leadingAnchor constant:16],
        [button.trailingAnchor constraintEqualToAnchor:footer.trailingAnchor constant:-16],
        [button.bottomAnchor constraintLessThanOrEqualToAnchor:footer.bottomAnchor constant:-4]
    ]];
    self.tableView.tableFooterView = footer;
}

#pragma mark - State restoration

- (void)encodeRestorableStateWithCoder:(NSCoder *)coder {
    [super encodeRestorableStateWithCoder:coder];
    [coder encodeInteger:self.titleSegmentedControl.selectedSegmentIndex forKey:@"titleSegmentedControl"];
    [coder encodeInteger:self.historyTypeSegmentedControl.selectedSegmentIndex forKey:@"historyTypeSegmentedControl"];
    [coder encodeObject:[NSValue valueWithCGPoint:self.tableView.contentOffset] forKey:@"TableViewContentOffset"];
}

- (void)decodeRestorableStateWithCoder:(NSCoder *)coder {
    self.titleSegmentedControl.selectedSegmentIndex = [coder decodeIntegerForKey:@"titleSegmentedControl"];
    self.historyTypeSegmentedControl.selectedSegmentIndex = [coder decodeIntegerForKey:@"historyTypeSegmentedControl"];
    NSValue *contentOffsetValue = [coder decodeObjectForKey:@"TableViewContentOffset"];
    if ([contentOffsetValue isKindOfClass:[NSValue class]]) {
        [self.tableView setContentOffset:contentOffsetValue.CGPointValue];
    }
    [super decodeRestorableStateWithCoder:coder];
}

- (void)applicationFinishedRestoringState {
    [self copyDataFromManager];
}

+ (instancetype)new {
    return [[self alloc] init];
}

+ (UIViewController *)newInNavigationController {
    return [self new];
}

@end
