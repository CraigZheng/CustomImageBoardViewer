//
//  czzOnScreenImageManagerViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 18/11/2014.
//  Copyright (c) 2014 Craig. All rights reserved.
//

#import "czzOnScreenImageManagerViewController.h"
#import "czzNavigationController.h"
#import "UIImage+animatedGIF.h"
#import "czzImageDownloader.h"
#import "czzImageDownloaderManager.h"
#import "czzImageCacheManager.h"
#import "czzSettingsCentre.h"
#import "czzImageViewerUtil.h"
#import "CustomImageBoardViewer-Swift.h"

#import <QuartzCore/QuartzCore.h>

#import "czzShortImageManagerCollectionViewController.h"
#import "CPAutoFillView.h"
#import "UIView+SimpleBadge.h"

@interface czzOnScreenImageManagerViewController () <czzImageDownloaderManagerDelegate, czzShortImageManagerCollectionViewControllerProtocol>
@property (assign, nonatomic) BOOL iconAnimating;
@property (assign, nonatomic) BOOL isShowingShortImageManagerController;
@property (strong, nonatomic) czzImageViewerUtil *imageViewerUtil;
@property (assign, nonatomic) NSInteger unviewedImageCount;
@end

@implementation czzOnScreenImageManagerViewController
@synthesize mainIcon;
@synthesize iconAnimating;
@synthesize delegate;
@synthesize isShowingShortImageManagerController;

- (void)loadView {
    CPAutoFillView *rootView = [[CPAutoFillView alloc] initWithFrame:CGRectMake(0, 0, 200, 120)];
    rootView.backgroundColor = [UIColor clearColor];
    self.view = rootView;

    UIView *iconContainer = [[UIView alloc] init];
    iconContainer.translatesAutoresizingMaskIntoConstraints = NO;
    iconContainer.backgroundColor = [CIVPalette accent];
    iconContainer.layer.cornerRadius = 26;
    iconContainer.layer.cornerCurve = kCACornerCurveContinuous;
    iconContainer.layer.shadowColor = [CIVPalette shadow].CGColor;
    iconContainer.layer.shadowOpacity = 1;
    iconContainer.layer.shadowRadius = 12;
    iconContainer.layer.shadowOffset = CGSizeMake(0, 6);
    [rootView addSubview:iconContainer];
    self.mainIconContainer = iconContainer;

    UIImageView *iconView = [[UIImageView alloc] initWithImage:[CIVIcon imageWithSystemName:@"photo.stack" pointSize:22 weight:UIImageSymbolWeightMedium]];
    iconView.translatesAutoresizingMaskIntoConstraints = NO;
    iconView.contentMode = UIViewContentModeScaleAspectFit;
    iconView.backgroundColor = [UIColor clearColor];
    iconView.tintColor = [CIVPalette accentOn];
    iconView.userInteractionEnabled = YES;
    [iconView addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapOnImageManagerIconAction:)]];
    [iconContainer addSubview:iconView];
    self.mainIcon = iconView;

    [NSLayoutConstraint activateConstraints:@[
        [iconContainer.centerXAnchor constraintEqualToAnchor:rootView.centerXAnchor],
        [iconContainer.centerYAnchor constraintEqualToAnchor:rootView.centerYAnchor],
        [iconContainer.widthAnchor constraintEqualToConstant:52],
        [iconContainer.heightAnchor constraintEqualToConstant:52],
        [iconView.centerXAnchor constraintEqualToAnchor:iconContainer.centerXAnchor],
        [iconView.centerYAnchor constraintEqualToAnchor:iconContainer.centerYAnchor],
        [iconView.widthAnchor constraintEqualToConstant:26],
        [iconView.heightAnchor constraintEqualToConstant:26]
    ]];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    iconAnimating = NO;
    self.mainIconContainer.isAccessibilityElement = YES;
    self.mainIconContainer.accessibilityLabel = @"图片下载队列";
    self.mainIconContainer.accessibilityTraits = UIAccessibilityTraitButton;
    self.mainIcon.accessibilityLabel = @"图片下载队列";
    self.mainIcon.accessibilityTraits = UIAccessibilityTraitButton;
    self.mainIcon.isAccessibilityElement = YES;
    
    //badge view
    [self.mainIconContainer.badgeView setPosition:MGBadgePositionTopRight];
    [self.mainIconContainer.badgeView setBadgeColor:[CIVPalette danger]];

    // Add self to be a delegate of czzImageDownloaderManager
    [[czzImageDownloaderManager sharedManager] addDelegate:self];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if ([czzImageDownloaderManager sharedManager].isDownloading) {
        [self startAnimating];
    }
    self.mainIconContainer.badgeView.badgeValue = self.unviewedImageCount;
}

- (IBAction)tapOnImageManagerIconAction:(id)sender {
    czzShortImageManagerCollectionViewController *shortImageManager = [czzShortImageManagerCollectionViewController new];
    shortImageManager.delegate = self;
    [CIVSheet configure:shortImageManager];
    self.unviewedImageCount = 0;
    self.mainIconContainer.badgeView.badgeValue = 0;
    [self presentViewController:shortImageManager animated:YES completion:nil];
}

-(void)startAnimating {
    iconAnimating = YES;
    NSURL *acURL = [[NSBundle mainBundle] URLForResource:@"running_ac" withExtension:@"gif"];
    mainIcon.image = [UIImage animatedImageWithAnimatedGIFURL:acURL];
}

-(void)stopAnimating {
    iconAnimating = NO;
    mainIcon.image = [CIVIcon imageWithSystemName:@"photo.stack" pointSize:22 weight:UIImageSymbolWeightMedium];
    mainIcon.tintColor = [CIVPalette accentOn];
}

#pragma mark - czzImageDownloaderDelegate
-(void)imageDownloaderManager:(czzImageDownloaderManager *)manager downloadedFinished:(czzImageDownloader *)downloader imageName:(NSString *)imageName wasSuccessful:(BOOL)success {
    if (!downloader.isThumbnail) {
        if (success) {
            if (![settingCentre userDefShouldAutoOpenImage] &&
                !self.isShowingShortImageManagerController) {
                // Badge value needs to be reset as well.
                self.mainIconContainer.badgeView.badgeValue = self.unviewedImageCount;
            } else {
                self.unviewedImageCount = self.mainIconContainer.badgeView.badgeValue = 0;
            }
        }
        if (manager.imageDownloaders.count <= 0)
        {
            [self stopAnimating];
        }
    }
}

-(void)imageDownloaderManager:(czzImageDownloaderManager *)manager downloadedStarted:(czzImageDownloader *)downloader imageName:(NSString *)imageName {
    if (!downloader.isThumbnail && !iconAnimating)
        [self startAnimating];
}

-(void)imageDownloaderManager:(czzImageDownloaderManager *)manager downloadedStopped:(czzImageDownloader *)downloader imageName:(NSString *)imageName {
    if (manager.imageDownloaders.count <= 0)
    {
        [self stopAnimating];
    }
}

#pragma mark - czzShortImageManagerCollectionViewController

- (void)shortImageManager:(czzShortImageManagerCollectionViewController *)manager selectedImageWithIndex:(NSInteger)index inImages:(NSArray *)imageSource {
    self.imageViewerUtil = [czzImageViewerUtil new];
    [self.imageViewerUtil showPhotos:imageSource withIndex:index];
}

#pragma mark - Getters && Setters

- (BOOL)isShowingShortImageManagerController {
    // If the topViewController is a czzShortImageManagerCollectionViewController, return YES.
    if ([[UIApplication topViewController] isMemberOfClass:[czzShortImageManagerCollectionViewController class]]) {
        return YES;
    }
    return NO;
}

- (NSInteger)unviewedImageCount {
    NSInteger count = [czzImageDownloaderManager sharedManager].unviewedImageCount;
    return count;
}

- (void)setUnviewedImageCount:(NSInteger)unviewedImageCount {
    [czzImageDownloaderManager sharedManager].unviewedImageCount = unviewedImageCount;
}

+ (instancetype)new {
    return [[self alloc] init];
}
@end
