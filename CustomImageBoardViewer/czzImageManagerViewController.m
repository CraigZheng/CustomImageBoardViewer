//
//  czzImageManagerViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig on 14/12/2013.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import "czzImageManagerViewController.h"
#import "czzImageCacheManager.h"
#import "czzAppDelegate.h"
#import "czzBannerNotificationUtil.h"
#import "czzImageViewerUtil.h"
#import "CustomImageBoardViewer-Swift.h"

#define FULL_SIZE_IMAGE 0
#define THUMBNAIL 1
#define ALL_IMAGE 2

static NSString * const kImageTileIdentifier = @"CIVImageCacheCell";
static NSString * const kImageHeaderIdentifier = @"CIVImageCacheHeaderView";

@interface CIVImageCacheCell : UICollectionViewCell
@property (strong, nonatomic) UIImageView *imageView;
@property (strong, nonatomic) UIView *selectionCircle;
@property (strong, nonatomic) UIImageView *checkView;
@property (assign, nonatomic) BOOL selectedState;
- (void)configureWithImage:(UIImage *)image selected:(BOOL)selected;
@end

@implementation CIVImageCacheCell

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.contentView.backgroundColor = [CIVPalette surface2];
        self.contentView.layer.cornerRadius = 14;
        self.contentView.layer.cornerCurve = kCACornerCurveContinuous;
        self.contentView.layer.borderWidth = 0.75;
        self.contentView.layer.borderColor = [CIVPalette line].CGColor;
        self.contentView.clipsToBounds = YES;

        _imageView = [[UIImageView alloc] init];
        _imageView.translatesAutoresizingMaskIntoConstraints = NO;
        _imageView.contentMode = UIViewContentModeScaleAspectFill;
        _imageView.clipsToBounds = YES;
        [self.contentView addSubview:_imageView];

        _selectionCircle = [[UIView alloc] init];
        _selectionCircle.translatesAutoresizingMaskIntoConstraints = NO;
        _selectionCircle.backgroundColor = [[CIVPalette surface] colorWithAlphaComponent:0.88];
        _selectionCircle.layer.cornerRadius = 11;
        _selectionCircle.layer.cornerCurve = kCACornerCurveContinuous;
        _selectionCircle.layer.borderWidth = 1;
        _selectionCircle.layer.borderColor = [CIVPalette lineStrong].CGColor;
        [self.contentView addSubview:_selectionCircle];

        _checkView = [[UIImageView alloc] initWithImage:[CIVIcon imageWithSystemName:@"checkmark" pointSize:10 weight:UIImageSymbolWeightBold]];
        _checkView.translatesAutoresizingMaskIntoConstraints = NO;
        _checkView.tintColor = [CIVPalette accentOn];
        _checkView.hidden = YES;
        [_selectionCircle addSubview:_checkView];

        [NSLayoutConstraint activateConstraints:@[
            [_imageView.topAnchor constraintEqualToAnchor:self.contentView.topAnchor],
            [_imageView.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor],
            [_imageView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],
            [_imageView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor],
            [_selectionCircle.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:8],
            [_selectionCircle.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-8],
            [_selectionCircle.widthAnchor constraintEqualToConstant:22],
            [_selectionCircle.heightAnchor constraintEqualToConstant:22],
            [_checkView.centerXAnchor constraintEqualToAnchor:_selectionCircle.centerXAnchor],
            [_checkView.centerYAnchor constraintEqualToAnchor:_selectionCircle.centerYAnchor],
            [_checkView.widthAnchor constraintEqualToConstant:12],
            [_checkView.heightAnchor constraintEqualToConstant:12]
        ]];
    }
    return self;
}

- (void)configureWithImage:(UIImage *)image selected:(BOOL)selected {
    self.imageView.image = image ?: [UIImage imageNamed:@"icon.png"];
    self.checkView.hidden = !selected;
    self.selectedState = selected;
    [self applySelectionAppearance];
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = selected ? @"已选择的图片" : @"缓存图片";
    self.accessibilityTraits = selected ? (UIAccessibilityTraitButton | UIAccessibilityTraitSelected) : UIAccessibilityTraitButton;
}

- (void)applySelectionAppearance {
    BOOL selected = self.selectedState;
    self.selectionCircle.backgroundColor = selected ? [CIVPalette accent] : [[CIVPalette surface] colorWithAlphaComponent:0.88];
    self.selectionCircle.layer.borderColor = (selected ? [CIVPalette accent] : [CIVPalette lineStrong]).CGColor;
    self.contentView.layer.borderColor = (selected ? [CIVPalette accent] : [CIVPalette line]).CGColor;
    self.contentView.layer.borderWidth = selected ? 1.5 : 0.75;
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    if (@available(iOS 13.0, *)) {
        if ([previousTraitCollection hasDifferentColorAppearanceComparedToTraitCollection:self.traitCollection]) {
            [self applySelectionAppearance];
        }
    }
}

@end

@interface CIVImageCacheHeaderView : UICollectionReusableView
@property (strong, nonatomic) UILabel *titleLabel;
@property (strong, nonatomic) UILabel *detailLabel;
@end

@implementation CIVImageCacheHeaderView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _titleLabel = [[UILabel alloc] init];
        _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _titleLabel.font = [CIVTypography secondaryEmphasis];
        _titleLabel.adjustsFontForContentSizeCategory = YES;
        _titleLabel.textColor = [CIVPalette ink];
        _titleLabel.numberOfLines = 1;
        [self addSubview:_titleLabel];
        _detailLabel = [[UILabel alloc] init];
        _detailLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _detailLabel.font = [CIVTypography caption];
        _detailLabel.adjustsFontForContentSizeCategory = YES;
        _detailLabel.textColor = [CIVPalette secondaryInk];
        _detailLabel.numberOfLines = 0;
        [self addSubview:_detailLabel];
        [NSLayoutConstraint activateConstraints:@[
            [_titleLabel.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:16],
            [_titleLabel.topAnchor constraintEqualToAnchor:self.topAnchor constant:8],
            [_titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-16],
            [_detailLabel.leadingAnchor constraintEqualToAnchor:_titleLabel.leadingAnchor],
            [_detailLabel.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:2],
            [_detailLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-16],
            [_detailLabel.bottomAnchor constraintLessThanOrEqualToAnchor:self.bottomAnchor constant:-8]
        ]];
    }
    return self;
}

+ (CGFloat)heightForTitle:(NSString *)title detail:(NSString *)detail width:(CGFloat)width {
    CGFloat available = MAX(1, width - 32);
    CGFloat height = 8;
    if (title.length) {
        height += ceil([title boundingRectWithSize:CGSizeMake(available, CGFLOAT_MAX)
                                           options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading
                                        attributes:@{NSFontAttributeName: [CIVTypography secondaryEmphasis]}
                                           context:nil].size.height) + 2;
    }
    height += ceil([(detail ?: @"") boundingRectWithSize:CGSizeMake(available, CGFLOAT_MAX)
                                                 options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading
                                              attributes:@{NSFontAttributeName: [CIVTypography caption]}
                                                 context:nil].size.height);
    return height + 8;
}

@end

@interface czzImageManagerViewController ()
@property NSMutableArray<NSURL *> *Images;
@property NSInteger imageCategory;
@property czzImageViewerUtil *imageViewerUtil;
@property NSMutableSet<NSIndexPath *> *selectedIndexPaths;
@end

@implementation czzImageManagerViewController
@synthesize Images;
@synthesize gallarySegmentControl;
@synthesize imageCategory;
@synthesize imageViewerUtil;

- (instancetype)init {
    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.minimumLineSpacing = 8;
    layout.minimumInteritemSpacing = 8;
    layout.sectionInset = UIEdgeInsetsMake(8, 12, 24, 12);
    self = [super initWithCollectionViewLayout:layout];
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.collectionView.backgroundColor = [CIVPalette canvas];
    self.collectionView.alwaysBounceVertical = YES;
    [self.collectionView registerClass:[CIVImageCacheCell class] forCellWithReuseIdentifier:kImageTileIdentifier];
    [self.collectionView registerClass:[CIVImageCacheHeaderView class]
            forSupplementaryViewOfKind:UICollectionElementKindSectionHeader
                   withReuseIdentifier:kImageHeaderIdentifier];
    [self.collectionView registerClass:[CIVImageCacheHeaderView class]
            forSupplementaryViewOfKind:UICollectionElementKindSectionFooter
                   withReuseIdentifier:kImageHeaderIdentifier];

    UISegmentedControl *categoryControl = [[UISegmentedControl alloc] initWithItems:@[@"大图", @"缩图", @"全部"]];
    categoryControl.selectedSegmentIndex = 0;
    [categoryControl addTarget:self action:@selector(gallarySegmentControlAction:) forControlEvents:UIControlEventValueChanged];
    [CIVStyle styleSegmentedControl:categoryControl];
    self.navigationItem.titleView = categoryControl;
    self.gallarySegmentControl = categoryControl;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;

    UIButton *trashControl = [UIButton buttonWithType:UIButtonTypeSystem];
    trashControl.frame = CGRectMake(0, 0, 36, 36);
    [trashControl setImage:[CIVIcon imageWithSystemName:@"trash" pointSize:17 weight:UIImageSymbolWeightMedium] forState:UIControlStateNormal];
    trashControl.tintColor = [CIVPalette accent];
    trashControl.accessibilityLabel = @"清空当前分类缓存";
    [trashControl addTarget:self action:@selector(trashAction:) forControlEvents:UIControlEventTouchUpInside];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:trashControl];

    UILongPressGestureRecognizer *longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLongPress:)];
    longPress.minimumPressDuration = 0.35;
    [self.collectionView addGestureRecognizer:longPress];

    self.selectedIndexPaths = [NSMutableSet new];
    self.imageViewerUtil = [czzImageViewerUtil new];
    self.imageCategory = FULL_SIZE_IMAGE;
    [self reloadImageFiles];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.collectionView.backgroundColor = [CIVPalette canvas];
    [self reloadImageFiles];
}

- (void)reloadImageFiles {
    Images = [NSMutableArray new];
    if (imageCategory == ALL_IMAGE) {
        [Images addObjectsFromArray:[[czzImageCacheManager sharedInstance] thumbnailImages]];
        [Images addObjectsFromArray:[[czzImageCacheManager sharedInstance] fullsizeImages]];
    } else if (imageCategory == FULL_SIZE_IMAGE) {
        [Images addObjectsFromArray:[[czzImageCacheManager sharedInstance] fullsizeImages]];
    } else if (imageCategory == THUMBNAIL) {
        [Images addObjectsFromArray:[[czzImageCacheManager sharedInstance] thumbnailImages]];
    }
    [self.selectedIndexPaths removeAllObjects];
    [self updateEmptyState];
    [self updateRightBarButton];
    [self.collectionView reloadData];
}

- (void)updateEmptyState {
    if (Images.count > 0) {
        self.collectionView.backgroundView = nil;
        return;
    }
    NSString *title = imageCategory == FULL_SIZE_IMAGE ? @"还没有大图缓存" : (imageCategory == THUMBNAIL ? @"还没有缩图缓存" : @"缓存是空的");
    NSString *message = @"浏览帖子里的图片后，它们会保存在本机。清空后再次浏览会自动重新下载。";
    CIVEmptyStateView *empty = [CIVEmptyStateView emptyStateWithSymbol:@"photo.on.rectangle.angled"
                                                                   title:title
                                                                 message:message
                                                             actionTitle:nil
                                                            actionSymbol:nil
                                                                  target:nil
                                                                  action:nil];
    empty.translatesAutoresizingMaskIntoConstraints = YES;
    empty.frame = self.collectionView.bounds;
    empty.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.collectionView.backgroundView = empty;
}

- (void)updateSummaryHeader {
    // Header view is populated through the supplementary view data source.
    [self.collectionView reloadData];
}

- (void)updateRightBarButton {
    UIButton *button = (UIButton *)self.navigationItem.rightBarButtonItem.customView;
    if (self.selectedIndexPaths.count > 0) {
        button.accessibilityLabel = [NSString stringWithFormat:@"删除选中的 %lu 张图片", (unsigned long)self.selectedIndexPaths.count];
        [button setImage:[CIVIcon imageWithSystemName:@"trash.fill" pointSize:17 weight:UIImageSymbolWeightMedium] forState:UIControlStateNormal];
    } else {
        button.accessibilityLabel = @"清空当前分类缓存";
        [button setImage:[CIVIcon imageWithSystemName:@"trash" pointSize:17 weight:UIImageSymbolWeightMedium] forState:UIControlStateNormal];
    }
}

#pragma mark - Collection view

- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)collectionView {
    return 1;
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return Images.count;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    CIVImageCacheCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:kImageTileIdentifier forIndexPath:indexPath];
    NSURL *imageFileURL = Images[indexPath.item];
    NSString *imageName = imageFileURL.lastPathComponent;
    UIImage *previewImage = nil;
    if ([[czzImageCacheManager sharedInstance] hasThumbnailWithName:imageName]) {
        previewImage = [UIImage imageWithContentsOfFile:[[czzImageCacheManager sharedInstance] pathForThumbnailWithName:imageName].path];
    }
    if (!previewImage) {
        previewImage = [UIImage imageWithContentsOfFile:[[czzImageCacheManager sharedInstance] pathForImageWithName:imageName].path];
    }
    [cell configureWithImage:previewImage selected:[self.selectedIndexPaths containsObject:indexPath]];
    return cell;
}

- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)collectionViewLayout sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat width = CGRectGetWidth(collectionView.bounds);
    if (width <= 0) {
        width = CGRectGetWidth(self.view.bounds) ?: 393;
    }
    CGFloat itemWidth = floor((width - 24 - 16) / 3.0);
    return CGSizeMake(itemWidth, itemWidth);
}

- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)collectionViewLayout referenceSizeForHeaderInSection:(NSInteger)section {
    CGFloat width = CGRectGetWidth(collectionView.bounds);
    if (width <= 0) {
        width = CGRectGetWidth(self.view.bounds) ?: 393;
    }
    NSString *title = imageCategory == FULL_SIZE_IMAGE ? @"大图缓存" : (imageCategory == THUMBNAIL ? @"缩图缓存" : @"全部缓存");
    NSString *sizeText = imageCategory == FULL_SIZE_IMAGE ? [[czzImageCacheManager sharedInstance] totalSizeForFullSizeImages]
        : [[czzImageCacheManager sharedInstance] totalSizeForThumbnails];
    NSString *detail = [NSString stringWithFormat:@"%lu 张图片 · %@ · 本机", (unsigned long)Images.count, sizeText];
    CGFloat height = [CIVImageCacheHeaderView heightForTitle:title detail:detail width:width];
    return CGSizeMake(width, MAX(62, height));
}

- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)collectionViewLayout referenceSizeForFooterInSection:(NSInteger)section {
    if (Images.count == 0) {
        return CGSizeZero;
    }
    CGFloat width = CGRectGetWidth(collectionView.bounds);
    if (width <= 0) {
        width = CGRectGetWidth(self.view.bounds) ?: 393;
    }
    NSString *detail = @"点按查看大图，长按选择图片。清空缩图后再次浏览会自动重新下载。";
    CGFloat height = [CIVImageCacheHeaderView heightForTitle:nil detail:detail width:width];
    return CGSizeMake(width, MAX(54, height));
}

- (UICollectionReusableView *)collectionView:(UICollectionView *)collectionView
           viewForSupplementaryElementOfKind:(NSString *)kind
                                 atIndexPath:(NSIndexPath *)indexPath {
    CIVImageCacheHeaderView *header = [collectionView dequeueReusableSupplementaryViewOfKind:kind
                                                                         withReuseIdentifier:kImageHeaderIdentifier
                                                                                forIndexPath:indexPath];
    if ([kind isEqualToString:UICollectionElementKindSectionFooter]) {
        header.titleLabel.text = nil;
        header.detailLabel.text = @"点按查看大图，长按选择图片。清空缩图后再次浏览会自动重新下载。";
        return header;
    }
    NSString *title = imageCategory == FULL_SIZE_IMAGE ? @"大图缓存" : (imageCategory == THUMBNAIL ? @"缩图缓存" : @"全部缓存");
    NSString *sizeText = imageCategory == FULL_SIZE_IMAGE ? [[czzImageCacheManager sharedInstance] totalSizeForFullSizeImages]
        : [[czzImageCacheManager sharedInstance] totalSizeForThumbnails];
    header.titleLabel.text = title;
    header.detailLabel.text = [NSString stringWithFormat:@"%lu 张图片 · %@ · 本机", (unsigned long)Images.count, sizeText];
    return header;
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    if (self.selectedIndexPaths.count > 0) {
        [self toggleSelectionAtIndexPath:indexPath];
        return;
    }
    [self.imageViewerUtil showPhotos:Images withIndex:indexPath.item];
}

- (void)handleLongPress:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateBegan) {
        return;
    }
    CGPoint point = [gesture locationInView:self.collectionView];
    NSIndexPath *indexPath = [self.collectionView indexPathForItemAtPoint:point];
    if (indexPath) {
        [self toggleSelectionAtIndexPath:indexPath];
    }
}

- (void)toggleSelectionAtIndexPath:(NSIndexPath *)indexPath {
    if ([self.selectedIndexPaths containsObject:indexPath]) {
        [self.selectedIndexPaths removeObject:indexPath];
    } else {
        [self.selectedIndexPaths addObject:indexPath];
    }
    [self.collectionView reloadItemsAtIndexPaths:@[indexPath]];
    [self updateRightBarButton];
}

- (IBAction)gallarySegmentControlAction:(id)sender {
    UISegmentedControl *control = (UISegmentedControl *)sender;
    imageCategory = control.selectedSegmentIndex;
    [self reloadImageFiles];
}

- (void)trashAction:(id)sender {
    if (self.selectedIndexPaths.count > 0) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"删除所选图片"
                                                                       message:@"选中的缓存图片会从本机删除。"
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [alert addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
            NSMutableArray<NSURL *> *toDelete = [NSMutableArray new];
            for (NSIndexPath *indexPath in self.selectedIndexPaths) {
                if (indexPath.item < self.Images.count) {
                    [toDelete addObject:self.Images[indexPath.item]];
                }
            }
            for (NSURL *url in toDelete) {
                [[NSFileManager defaultManager] removeItemAtURL:url error:nil];
            }
            [[czzImageCacheManager sharedInstance] reloadCaches];
            [self reloadImageFiles];
        }]];
        [self presentViewController:alert animated:YES completion:nil];
    } else {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"清空缓存"
                                                                       message:@"会删除当前分类的所有缓存图片。"
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [alert addAction:[UIAlertAction actionWithTitle:@"清空" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
            czzImageCacheManager *cache = [czzImageCacheManager sharedInstance];
            if (self.imageCategory == FULL_SIZE_IMAGE) {
                [cache removeFullSizeImages];
            } else if (self.imageCategory == THUMBNAIL) {
                [cache removeThumbnails];
            } else {
                [cache removeAllImages];
            }
            [self reloadImageFiles];
            [czzBannerNotificationUtil displayMessage:@"缓存已清空" position:BannerNotificationPositionTop];
        }]];
        [self presentViewController:alert animated:YES completion:nil];
    }
}

- (void)didReceiveMemoryWarning {
    [super didReceiveMemoryWarning];
    [self dismissViewControllerAnimated:YES completion:nil];
    [self.navigationController popToRootViewControllerAnimated:YES];
    [czzBannerNotificationUtil displayMessage:@"内存不足，退出图片管理器以避免崩溃"
                                     position:BannerNotificationPositionTop];
}

@end
