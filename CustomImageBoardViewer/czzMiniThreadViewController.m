//
//  czzMiniThreadViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 7/11/2014.
//  Copyright (c) 2014 Craig. All rights reserved.
//

#import "czzMiniThreadViewController.h"
#import "Toast+UIView.h"
#import "czzAppDelegate.h"
#import "czzImageViewerUtil.h"
#import "czzImageCacheManager.h"
#import "czzSettingsCentre.h"
#import "czzThread.h"
#import "czzThreadViewController.h"
#import "czzForumManager.h"
#import "czzForum.h"
#import "UIApplication+Util.h"
#import "CustomImageBoardViewer-Swift.h"

@interface czzMiniThreadViewController ()
@property (strong, nonatomic) UILabel *titleLabel;
@property (strong, nonatomic) UILabel *subtitleLabel;
@property (strong, nonatomic) CIVBadgeLabel *statusBadge;
@property (strong, nonatomic) UIImageView *previewImageView;
@property (strong, nonatomic) UILabel *excerptLabel;
@property (strong, nonatomic) UILabel *metaLabel;
@property (strong, nonatomic) CIVButton *openButton;
@property (strong, nonatomic) NSDateFormatter *dateFormatter;
@end

@implementation czzMiniThreadViewController
@synthesize myThread;

- (instancetype)initWithNibName:(NSString *)nibNameOrNil bundle:(NSBundle *)nibBundleOrNil {
    self = [super initWithNibName:nibNameOrNil bundle:nibBundleOrNil];
    if (self) {
        self.modalPresentationStyle = UIModalPresentationPageSheet;
    }
    return self;
}

- (void)loadView {
    UIView *rootView = [[UIView alloc] initWithFrame:CGRectZero];
    rootView.backgroundColor = [CIVPalette surface];
    self.view = rootView;

    UIScrollView *scrollView = [[UIScrollView alloc] init];
    scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    scrollView.alwaysBounceVertical = YES;
    [rootView addSubview:scrollView];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 16;
    [scrollView addSubview:stack];

    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.font = [CIVTypography sheetTitle];
    titleLabel.adjustsFontForContentSizeCategory = YES;
    titleLabel.textColor = [CIVPalette ink];
    titleLabel.numberOfLines = 1;
    self.titleLabel = titleLabel;

    UILabel *subtitleLabel = [[UILabel alloc] init];
    subtitleLabel.font = [CIVTypography secondary];
    subtitleLabel.adjustsFontForContentSizeCategory = YES;
    subtitleLabel.textColor = [CIVPalette secondaryInk];
    subtitleLabel.numberOfLines = 1;
    self.subtitleLabel = subtitleLabel;

    CIVBadgeLabel *statusBadge = [CIVBadgeLabel amberBadgeWithText:@""];
    statusBadge.hidden = YES;
    self.statusBadge = statusBadge;

    UIStackView *titleStack = [[UIStackView alloc] initWithArrangedSubviews:@[titleLabel, subtitleLabel, statusBadge]];
    titleStack.axis = UILayoutConstraintAxisVertical;
    titleStack.spacing = 2;
    titleStack.alignment = UIStackViewAlignmentLeading;

    UIButton *closeButton = [UIButton buttonWithType:UIButtonTypeSystem];
    closeButton.translatesAutoresizingMaskIntoConstraints = false;
    [closeButton setImage:[CIVIcon imageWithSystemName:@"xmark" pointSize:15 weight:UIImageSymbolWeightSemibold] forState:UIControlStateNormal];
    closeButton.tintColor = [CIVPalette secondaryInk];
    closeButton.backgroundColor = [CIVPalette chip];
    closeButton.layer.cornerRadius = 22;
    closeButton.layer.cornerCurve = kCACornerCurveContinuous;
    closeButton.accessibilityLabel = @"关闭预览";
    [closeButton addTarget:self action:@selector(dismissAction:) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *headerRow = [[UIStackView alloc] initWithArrangedSubviews:@[titleStack, closeButton]];
    headerRow.axis = UILayoutConstraintAxisHorizontal;
    headerRow.alignment = UIStackViewAlignmentCenter;
    headerRow.spacing = 12;
    [closeButton.widthAnchor constraintEqualToConstant:44].active = YES;
    [closeButton.heightAnchor constraintEqualToConstant:44].active = YES;
    [stack addArrangedSubview:headerRow];

    UIImageView *previewImageView = [[UIImageView alloc] init];
    previewImageView.translatesAutoresizingMaskIntoConstraints = false;
    previewImageView.backgroundColor = [CIVPalette surface2];
    previewImageView.layer.cornerRadius = 12;
    previewImageView.layer.cornerCurve = kCACornerCurveContinuous;
    previewImageView.clipsToBounds = YES;
    previewImageView.contentMode = UIViewContentModeScaleAspectFill;
    previewImageView.image = [UIImage imageNamed:@"Icon.png"];
    self.previewImageView = previewImageView;

    UILabel *excerptLabel = [[UILabel alloc] init];
    excerptLabel.font = [CIVTypography body];
    excerptLabel.adjustsFontForContentSizeCategory = YES;
    excerptLabel.textColor = [CIVPalette ink];
    excerptLabel.numberOfLines = 5;
    excerptLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.excerptLabel = excerptLabel;

    UILabel *metaLabel = [[UILabel alloc] init];
    metaLabel.font = [CIVTypography caption];
    metaLabel.adjustsFontForContentSizeCategory = YES;
    metaLabel.textColor = [CIVPalette secondaryInk];
    metaLabel.numberOfLines = 1;
    self.metaLabel = metaLabel;

    UIStackView *excerptStack = [[UIStackView alloc] initWithArrangedSubviews:@[excerptLabel, metaLabel]];
    excerptStack.axis = UILayoutConstraintAxisVertical;
    excerptStack.spacing = 6;

    UIStackView *previewRow = [[UIStackView alloc] initWithArrangedSubviews:@[previewImageView, excerptStack]];
    previewRow.axis = UILayoutConstraintAxisHorizontal;
    previewRow.alignment = UIStackViewAlignmentTop;
    previewRow.spacing = 14;
    [previewImageView.widthAnchor constraintEqualToConstant:88].active = YES;
    [previewImageView.heightAnchor constraintEqualToConstant:88].active = YES;
    [stack addArrangedSubview:previewRow];

    CIVButton *openButton = [CIVButton primaryButtonWithTitle:@"打开完整串" systemImageName:@"chevron.right"];
    [openButton addTarget:self action:@selector(openAction:) forControlEvents:UIControlEventTouchUpInside];
    self.openButton = openButton;

    CIVButton *shareButton = [CIVButton secondaryButtonWithTitle:@"分享" systemImageName:@"square.and.arrow.up"];
    [shareButton addTarget:self action:@selector(shareAction:) forControlEvents:UIControlEventTouchUpInside];
    [shareButton.widthAnchor constraintEqualToConstant:88].active = YES;

    UIStackView *actionRow = [[UIStackView alloc] initWithArrangedSubviews:@[openButton, shareButton]];
    actionRow.axis = UILayoutConstraintAxisHorizontal;
    actionRow.spacing = 10;
    actionRow.distribution = UIStackViewDistributionFill;
    [stack addArrangedSubview:actionRow];

    UILayoutGuide *safeArea = rootView.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scrollView.topAnchor constraintEqualToAnchor:safeArea.topAnchor],
        [scrollView.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor],
        [scrollView.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor],
        [scrollView.bottomAnchor constraintEqualToAnchor:rootView.bottomAnchor],
        [stack.topAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.topAnchor constant:16],
        [stack.leadingAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.trailingAnchor constant:-20],
        [stack.bottomAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.bottomAnchor constant:-24],
        [stack.widthAnchor constraintEqualToAnchor:scrollView.frameLayoutGuide.widthAnchor constant:-40]
    ]];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [self renderThread];
}

- (void)renderThread {
    if (!self.myThread) {
        return;
    }
    self.titleLabel.text = [NSString stringWithFormat:@"No.%ld", (long)self.myThread.ID];
    NSString *forumName = @"X岛";
    for (czzForum *forum in [czzForumManager sharedManager].forums) {
        if (self.myThread.fid == forum.forumID) {
            forumName = forum.name;
            break;
        }
    }
    self.subtitleLabel.text = [NSString stringWithFormat:@"%@ · %ld 条回复", forumName, (long)self.myThread.responseCount];
    NSString *status = [self.myThread.status stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    BOOL showsStatus = status.length > 0 && ![status.lowercaseString isEqualToString:@"n"];
    self.statusBadge.hidden = !showsStatus;
    if (showsStatus) {
        [self.statusBadge setText:[NSString stringWithFormat:@"状态：%@", status]];
        self.statusBadge.accessibilityLabel = [NSString stringWithFormat:@"引用内容状态：%@", status];
    }
    self.excerptLabel.text = self.myThread.content.string.length ? self.myThread.content.string : @"（无正文）";
    NSDate *date = self.myThread.postDateTime;
    self.metaLabel.text = date ? [NSString stringWithFormat:@"%@ · %@",
                                  self.myThread.UID.length ? self.myThread.UID : @"匿名",
                                  [self.dateFormatter stringFromDate:date]] : (self.myThread.UID ?: @"");

    NSString *imageName = self.myThread.imgSrc.lastPathComponent;
    if (imageName.length) {
        NSURL *thumbnailURL = [[czzImageCacheManager sharedInstance] pathForThumbnailWithName:imageName];
        NSURL *fullURL = [[czzImageCacheManager sharedInstance] pathForImageWithName:imageName];
        UIImage *image = nil;
        if ([thumbnailURL.path length]) {
            image = [UIImage imageWithContentsOfFile:thumbnailURL.path];
        }
        if (!image && [fullURL.path length]) {
            image = [UIImage imageWithContentsOfFile:fullURL.path];
        }
        if (image) {
            self.previewImageView.image = image;
        }
    }
}

- (void)modalShow {
    [CIVSheet configure:self];
    [[UIApplication rootViewController] presentViewController:self animated:YES completion:nil];
}

- (IBAction)openAction:(id)sender {
    [self dismissViewControllerAnimated:YES completion:nil];
    if (self.myThread) {
        czzThreadViewController *threadViewController = [czzThreadViewController new];
        threadViewController.thread = self.myThread;
        [NavigationManager pushViewController:threadViewController animated:YES];
    }
}

- (IBAction)shareAction:(id)sender {
    if (!self.myThread) {
        return;
    }
    NSString *summary = self.myThread.content.string.length ? self.myThread.content.string : @"";
    if (summary.length > 100) {
        summary = [[summary substringToIndex:100] stringByAppendingString:@"…"];
    }
    NSString *link = [[settingCentre share_post_url] stringByReplacingOccurrencesOfString:kThreadID
                                                                                withString:[NSString stringWithFormat:@"%ld", (long)self.myThread.ID]];
    NSString *shareText = link.length ? [NSString stringWithFormat:@"%@\n%@", summary, link] : summary;
    UIActivityViewController *activity = [[UIActivityViewController alloc] initWithActivityItems:@[shareText] applicationActivities:nil];
    activity.popoverPresentationController.sourceView = sender;
    activity.popoverPresentationController.sourceRect = ((UIView *)sender).bounds;
    [self presentViewController:activity animated:YES completion:nil];
}

- (IBAction)dismissAction:(id)sender {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSDateFormatter *)dateFormatter {
    if (!_dateFormatter) {
        _dateFormatter = [NSDateFormatter new];
        _dateFormatter.dateFormat = @"dd/MM/yyyy, HH:mm";
    }
    return _dateFormatter;
}

+ (instancetype)new {
    return [[self alloc] init];
}

@end
