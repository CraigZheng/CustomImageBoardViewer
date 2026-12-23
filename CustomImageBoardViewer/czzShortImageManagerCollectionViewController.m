//
//  czzShortImageManagerCollectionViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig on 28/11/2014.
//  Copyright (c) 2014 Craig. All rights reserved.
//

#import "czzShortImageManagerCollectionViewController.h"
#import "czzAppDelegate.h"
#import "czzImageCacheManager.h"
#import "czzImageDownloader.h"
#import "czzImageDownloaderManager.h"
#import "czzImageViewerUtil.h"
#import "czzImageManagerViewController.h"
#import "czzSettingsCentre.h"
#import "UIApplication+Util.h"
#import "CustomImageBoardViewer-Swift.h"

static NSString * const kDownloadTileIdentifier = @"CIVDownloadTileCell";

@interface CIVDownloadTileCell : UICollectionViewCell
@property (strong, nonatomic) UIImageView *imageView;
@property (strong, nonatomic) UIProgressView *progressView;
@property (strong, nonatomic) UILabel *progressLabel;
@property (strong, nonatomic) UIView *shadeView;
- (void)configureImage:(UIImage *)image progress:(CGFloat)progress text:(NSString *)text;
@end

@implementation CIVDownloadTileCell

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.contentView.backgroundColor = [CIVPalette surface2];
        self.contentView.layer.cornerRadius = 12;
        self.contentView.layer.cornerCurve = kCACornerCurveContinuous;
        self.contentView.layer.borderWidth = 0.75;
        self.contentView.layer.borderColor = [CIVPalette line].CGColor;
        self.contentView.clipsToBounds = YES;

        _imageView = [[UIImageView alloc] init];
        _imageView.translatesAutoresizingMaskIntoConstraints = NO;
        _imageView.contentMode = UIViewContentModeScaleAspectFill;
        _imageView.clipsToBounds = YES;
        [self.contentView addSubview:_imageView];

        _shadeView = [[UIView alloc] init];
        _shadeView.translatesAutoresizingMaskIntoConstraints = NO;
        _shadeView.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.52];
        [self.contentView addSubview:_shadeView];

        _progressLabel = [[UILabel alloc] init];
        _progressLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _progressLabel.font = [CIVTypography monoSmall];
        _progressLabel.adjustsFontForContentSizeCategory = YES;
        _progressLabel.textColor = [UIColor whiteColor];
        _progressLabel.textAlignment = NSTextAlignmentCenter;
        _progressLabel.backgroundColor = [UIColor clearColor];
        [self.contentView addSubview:_progressLabel];

        _progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
        _progressView.translatesAutoresizingMaskIntoConstraints = NO;
        _progressView.progressTintColor = [CIVPalette accent];
        _progressView.trackTintColor = [[UIColor whiteColor] colorWithAlphaComponent:0.25];
        [self.contentView addSubview:_progressView];

        [NSLayoutConstraint activateConstraints:@[
            [_imageView.topAnchor constraintEqualToAnchor:self.contentView.topAnchor],
            [_imageView.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor],
            [_imageView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],
            [_imageView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor],
            [_shadeView.topAnchor constraintEqualToAnchor:self.contentView.topAnchor],
            [_shadeView.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor],
            [_shadeView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],
            [_shadeView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor],
            [_progressLabel.centerXAnchor constraintEqualToAnchor:self.contentView.centerXAnchor],
            [_progressLabel.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
            [_progressView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:10],
            [_progressView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-10],
            [_progressView.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-8]
        ]];
    }
    return self;
}

- (void)configureImage:(UIImage *)image progress:(CGFloat)progress text:(NSString *)text {
    self.imageView.image = image ?: [UIImage imageNamed:@"icon.png"];
    if (text.length) {
        self.shadeView.hidden = NO;
        self.progressLabel.hidden = NO;
        self.progressView.hidden = NO;
        self.progressLabel.text = text;
        self.progressView.progress = (float)MAX(0, MIN(1, progress));
        self.contentView.layer.borderColor = [CIVPalette accent].CGColor;
    } else {
        self.shadeView.hidden = YES;
        self.progressLabel.hidden = YES;
        self.progressView.hidden = YES;
        self.contentView.layer.borderColor = [CIVPalette line].CGColor;
    }
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = text.length ? [NSString stringWithFormat:@"下载中的图片，%@", text] : @"已下载图片";
    self.accessibilityTraits = text.length ? UIAccessibilityTraitButton : UIAccessibilityTraitImage;
}

@end

@interface czzShortImageManagerCollectionViewController () <czzImageDownloaderManagerDelegate>
@property (strong, nonatomic) czzImageViewerUtil *imageViewerUtil;
@property (strong, nonatomic) NSArray *downloadedImages;
@property (readonly, nonatomic) NSArray *downloaders;
@property (strong, nonatomic) UILabel *footerLabel;
@property (strong, nonatomic) UIButton *pauseButton;
@end

@implementation czzShortImageManagerCollectionViewController
@synthesize delegate;
@synthesize managerCollectionView;
@synthesize placeholderView;
@synthesize imageViewerUtil;

- (instancetype)initWithNibName:(NSString *)nibNameOrNil bundle:(NSBundle *)nibBundleOrNil {
    self = [super initWithNibName:nibNameOrNil bundle:nibBundleOrNil];
    if (self) {
        self.modalPresentationStyle = UIModalPresentationPageSheet;
    }
    return self;
}

- (void)loadView {
    UIView *rootView = [[UIView alloc] init];
    rootView.backgroundColor = [CIVPalette surface];
    self.view = rootView;

    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    titleLabel.font = [CIVTypography sheetTitle];
    titleLabel.adjustsFontForContentSizeCategory = YES;
    titleLabel.textColor = [CIVPalette ink];
    titleLabel.text = @"图片下载";
    [rootView addSubview:titleLabel];

    UILabel *subtitleLabel = [[UILabel alloc] init];
    subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    subtitleLabel.font = [CIVTypography secondary];
    subtitleLabel.adjustsFontForContentSizeCategory = YES;
    subtitleLabel.textColor = [CIVPalette secondaryInk];
    subtitleLabel.text = @"下载进度与最近完成";
    [rootView addSubview:subtitleLabel];

    UIButton *pauseButton = [UIButton buttonWithType:UIButtonTypeSystem];
    pauseButton.translatesAutoresizingMaskIntoConstraints = NO;
    [pauseButton setTitle:@"全部暂停" forState:UIControlStateNormal];
    [pauseButton setTitleColor:[CIVPalette accent] forState:UIControlStateNormal];
    pauseButton.titleLabel.font = [CIVTypography smallButton];
    pauseButton.titleLabel.adjustsFontForContentSizeCategory = YES;
    pauseButton.accessibilityLabel = @"全部暂停";
    [pauseButton.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    [pauseButton addTarget:self action:@selector(pauseAllAction:) forControlEvents:UIControlEventTouchUpInside];
    [rootView addSubview:pauseButton];
    self.pauseButton = pauseButton;

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.minimumLineSpacing = 8;
    layout.minimumInteritemSpacing = 8;
    layout.sectionInset = UIEdgeInsetsMake(8, 16, 12, 16);
    UICollectionView *collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    collectionView.translatesAutoresizingMaskIntoConstraints = NO;
    collectionView.backgroundColor = [CIVPalette surface];
    collectionView.dataSource = self;
    collectionView.delegate = self;
    collectionView.alwaysBounceVertical = YES;
    [collectionView registerClass:[CIVDownloadTileCell class] forCellWithReuseIdentifier:kDownloadTileIdentifier];
    [rootView addSubview:collectionView];
    self.managerCollectionView = collectionView;

    CIVEmptyStateView *emptyView = [CIVEmptyStateView emptyStateWithSymbol:@"photo.stack"
                                                                     title:@"没有下载中的图片"
                                                                   message:@"在帖子里点开图片即可开始下载，进度会显示在这里。"
                                                               actionTitle:@"打开图片管理器"
                                                              actionSymbol:@"photo.on.rectangle"
                                                                    target:self
                                                                    action:@selector(openImageManagerAction:)];
    [rootView addSubview:emptyView];
    self.placeholderView = emptyView;

    UILabel *footerLabel = [[UILabel alloc] init];
    footerLabel.translatesAutoresizingMaskIntoConstraints = NO;
    footerLabel.font = [CIVTypography caption];
    footerLabel.adjustsFontForContentSizeCategory = YES;
    footerLabel.textColor = [CIVPalette tertiaryInk];
    footerLabel.textAlignment = NSTextAlignmentCenter;
    footerLabel.text = @"已下载 0 张缩图";
    [rootView addSubview:footerLabel];
    self.footerLabel = footerLabel;

    UILayoutGuide *safeArea = rootView.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [titleLabel.topAnchor constraintEqualToAnchor:safeArea.topAnchor constant:16],
        [titleLabel.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor constant:20],
        [subtitleLabel.leadingAnchor constraintEqualToAnchor:titleLabel.leadingAnchor],
        [subtitleLabel.topAnchor constraintEqualToAnchor:titleLabel.bottomAnchor constant:2],
        [pauseButton.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor constant:-16],
        [pauseButton.centerYAnchor constraintEqualToAnchor:titleLabel.centerYAnchor],
        [pauseButton.leadingAnchor constraintGreaterThanOrEqualToAnchor:titleLabel.trailingAnchor constant:8],
        [pauseButton.heightAnchor constraintEqualToConstant:44],

        [collectionView.topAnchor constraintEqualToAnchor:subtitleLabel.bottomAnchor constant:8],
        [collectionView.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor],
        [collectionView.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor],
        [collectionView.bottomAnchor constraintEqualToAnchor:footerLabel.topAnchor constant:-8],

        [emptyView.topAnchor constraintEqualToAnchor:collectionView.topAnchor],
        [emptyView.bottomAnchor constraintEqualToAnchor:collectionView.bottomAnchor],
        [emptyView.leadingAnchor constraintEqualToAnchor:collectionView.leadingAnchor],
        [emptyView.trailingAnchor constraintEqualToAnchor:collectionView.trailingAnchor],

        [footerLabel.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor constant:20],
        [footerLabel.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor constant:-20],
        [footerLabel.bottomAnchor constraintEqualToAnchor:safeArea.bottomAnchor constant:-12]
    ]];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [CIVPalette surface];
    [[czzImageDownloaderManager sharedManager] addDelegate:self];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [CIVSheet configure:self];
    [self reloadState];
}

- (void)reloadState {
    [self.managerCollectionView reloadData];
    NSInteger itemCount = self.downloaders.count + self.downloadedImages.count;
    self.placeholderView.hidden = itemCount > 0;
    self.managerCollectionView.hidden = itemCount == 0;
    self.pauseButton.enabled = self.downloaders.count > 0;
    self.pauseButton.alpha = self.downloaders.count > 0 ? 1 : 0.35;
    czzImageCacheManager *cache = [czzImageCacheManager sharedInstance];
    self.footerLabel.text = [NSString stringWithFormat:@"已下载 %ld 张缩图 · %@",
                             (long)cache.thumbnailImages.count,
                             [cache totalSizeForThumbnails]];
}

- (void)pauseAllAction:(id)sender {
    for (czzImageDownloader *downloader in [self.downloaders copy]) {
        [[czzImageDownloaderManager sharedManager] stopDownloadingImage:downloader.imageURLString.lastPathComponent];
    }
    [self reloadState];
}

- (void)openImageManagerAction:(id)sender {
    UIViewController *presenter = [UIApplication rootViewController];
    [self dismissViewControllerAnimated:YES completion:^{
        czzImageManagerViewController *manager = [czzImageManagerViewController new];
        CustomAppearanceNavigationController *nav = [[CustomAppearanceNavigationController alloc] initWithRootViewController:manager];
        [presenter presentViewController:nav animated:YES completion:nil];
    }];
}

- (void)dismissWithCompletionHandler:(void(^)(void))completionHandler {
    [self dismissViewControllerAnimated:YES completion:completionHandler];
}

- (void)tapOnBackgroundViewAction:(id)sender {
    [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - Collection view

- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)collectionView {
    return 1;
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return self.downloaders.count + self.downloadedImages.count;
}

- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)collectionViewLayout sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat width = CGRectGetWidth(collectionView.bounds) ?: CGRectGetWidth(self.view.bounds);
    CGFloat itemWidth = floor((width - 32 - 16) / 3.0);
    return CGSizeMake(MAX(72, itemWidth), MAX(72, itemWidth));
}

- (__kindof UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    CIVDownloadTileCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:kDownloadTileIdentifier forIndexPath:indexPath];
    if (indexPath.item < self.downloaders.count) {
        czzImageDownloader *downloader = self.downloaders[indexPath.item];
        NSString *name = downloader.imageURLString.lastPathComponent;
        UIImage *thumbnail = [UIImage imageWithContentsOfFile:[[czzAppDelegate thumbnailFolder] stringByAppendingPathComponent:name]];
        NSString *progressText = [NSString stringWithFormat:@"%.0f%%", downloader.progress * 100];
        [cell configureImage:thumbnail progress:downloader.progress text:progressText];
    } else {
        NSInteger index = indexPath.item - self.downloaders.count;
        NSString *path = self.downloadedImages[index];
        NSString *name = path.lastPathComponent;
        UIImage *image = [UIImage imageWithContentsOfFile:[[czzAppDelegate thumbnailFolder] stringByAppendingPathComponent:name]];
        if (!image) {
            image = [UIImage imageWithContentsOfFile:path];
        }
        [cell configureImage:image progress:0 text:nil];
    }
    return cell;
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.item < self.downloaders.count) {
        czzImageDownloader *downloader = self.downloaders[indexPath.item];
        [[czzImageDownloaderManager sharedManager] stopDownloadingImage:downloader.imageURLString.lastPathComponent];
        [self reloadState];
        return;
    }
    NSInteger index = indexPath.item - self.downloaders.count;
    if (self.delegate && [self.delegate respondsToSelector:@selector(shortImageManager:selectedImageWithIndex:inImages:)]) {
        NSArray *images = [self.downloadedImages copy];
        [self dismissWithCompletionHandler:^{
            [self.delegate shortImageManager:self selectedImageWithIndex:index inImages:images];
        }];
    } else {
        self.imageViewerUtil = [czzImageViewerUtil new];
        [self.imageViewerUtil showPhotos:self.downloadedImages withIndex:index];
    }
}

#pragma mark - Download manager

- (void)imageDownloaderManager:(czzImageDownloaderManager *)manager downloadedUpdated:(czzImageDownloader *)downloader imageName:(NSString *)imageName progress:(CGFloat)progress {
    [self.managerCollectionView reloadData];
}

- (void)imageDownloaderManager:(czzImageDownloaderManager *)manager downloadedFinished:(czzImageDownloader *)downloader imageName:(NSString *)imageName wasSuccessful:(BOOL)success {
    if (!downloader.isThumbnail) {
        [self reloadState];
    }
}

- (void)imageDownloaderManager:(czzImageDownloaderManager *)manager downloadedStopped:(czzImageDownloader *)downloader imageName:(NSString *)imageName {
    [self reloadState];
}

#pragma mark - Getters

- (NSArray *)downloaders {
    return [[[czzImageDownloaderManager sharedManager] imageDownloaders] allObjects];
}

- (NSArray *)downloadedImages {
    return [[[[czzImageDownloaderManager sharedManager] downloadedImages] reverseObjectEnumerator] allObjects];
}

+ (instancetype)new {
    return [[self alloc] init];
}

@end
