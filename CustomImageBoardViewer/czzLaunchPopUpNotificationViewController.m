//
//  czzLaunchPopUpNotificationViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 25/03/2016.
//  Copyright © 2016 Craig. All rights reserved.
//

#import "czzLaunchPopUpNotificationViewController.h"
#import "czzURLHandler.h"
#import "czzLaunchPopUpNotification.h"
#import "NSString+HTML.h"
#import "CustomImageBoardViewer-Swift.h"

#import "SlideNavigationController.h"

static NSString * const kLastConfirmedNotificationKey = @"kLastConfirmedNotificationKey";

@interface czzLaunchPopUpNotificationViewController () <UIGestureRecognizerDelegate>
@property (weak, nonatomic) UISwitch *confirmSwitch;
@property (weak, nonatomic) UILabel *bodyLabel;
@property (weak, nonatomic) UIView *cardView;
@end

@implementation czzLaunchPopUpNotificationViewController

- (instancetype)initWithNibName:(NSString *)nibNameOrNil bundle:(NSBundle *)nibBundleOrNil {
    self = [super initWithNibName:nibNameOrNil bundle:nibBundleOrNil];
    if (self) {
        self.modalPresentationStyle = UIModalPresentationOverFullScreen;
    }
    return self;
}

- (void)loadView {
    UIView *rootView = [[UIView alloc] initWithFrame:CGRectZero];
    rootView.backgroundColor = [CIVPalette overlay];
    self.view = rootView;

    UITapGestureRecognizer *backgroundTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapOnBackgroundAction:)];
    backgroundTap.delegate = self;
    [rootView addGestureRecognizer:backgroundTap];

    CIVCardView *card = [[CIVCardView alloc] initWithCornerRadius:24];
    self.cardView = card;
    [rootView addSubview:card];
    [CIVStyle applyCardShadow:card];

    UIScrollView *scrollView = [[UIScrollView alloc] init];
    scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    scrollView.alwaysBounceVertical = NO;
    scrollView.showsVerticalScrollIndicator = YES;
    [card addSubview:scrollView];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 14;
    [scrollView addSubview:stack];

    UIView *brandTile = [[UIView alloc] init];
    brandTile.translatesAutoresizingMaskIntoConstraints = NO;
    brandTile.backgroundColor = [CIVPalette accent];
    brandTile.layer.cornerRadius = 13;
    brandTile.layer.cornerCurve = kCACornerCurveContinuous;
    CIVBrandMarkView *mark = [[CIVBrandMarkView alloc] initWithFrame:CGRectZero];
    mark.translatesAutoresizingMaskIntoConstraints = NO;
    mark.tintColor = [CIVPalette accentOn];
    [brandTile addSubview:mark];
    [NSLayoutConstraint activateConstraints:@[
        [brandTile.widthAnchor constraintEqualToConstant:42],
        [brandTile.heightAnchor constraintEqualToConstant:42],
        [mark.centerXAnchor constraintEqualToAnchor:brandTile.centerXAnchor],
        [mark.centerYAnchor constraintEqualToAnchor:brandTile.centerYAnchor],
        [mark.widthAnchor constraintEqualToConstant:26],
        [mark.heightAnchor constraintEqualToConstant:26]
    ]];

    UILabel *kickerLabel = [[UILabel alloc] init];
    kickerLabel.font = [CIVTypography caption];
    kickerLabel.adjustsFontForContentSizeCategory = YES;
    kickerLabel.textColor = [CIVPalette accentInk];
    kickerLabel.text = @"X岛公告";

    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.font = [CIVTypography sheetTitle];
    titleLabel.adjustsFontForContentSizeCategory = YES;
    titleLabel.textColor = [CIVPalette ink];
    titleLabel.numberOfLines = 0;
    titleLabel.text = @"维护与使用提示";

    UIStackView *headerText = [[UIStackView alloc] initWithArrangedSubviews:@[kickerLabel, titleLabel]];
    headerText.axis = UILayoutConstraintAxisVertical;
    headerText.spacing = 2;

    UIStackView *header = [[UIStackView alloc] initWithArrangedSubviews:@[brandTile, headerText]];
    header.axis = UILayoutConstraintAxisHorizontal;
    header.alignment = UIStackViewAlignmentCenter;
    header.spacing = 12;
    [stack addArrangedSubview:header];

    UILabel *bodyLabel = [[UILabel alloc] init];
    bodyLabel.translatesAutoresizingMaskIntoConstraints = NO;
    bodyLabel.numberOfLines = 0;
    bodyLabel.font = [CIVTypography body];
    bodyLabel.adjustsFontForContentSizeCategory = YES;
    bodyLabel.textColor = [CIVPalette ink];
    self.bodyLabel = bodyLabel;
    [stack addArrangedSubview:bodyLabel];

    CIVCalloutView *callout = [CIVCalloutView warningCalloutWithText:@"服务维护中，恢复时间以官方通知为准。"];
    [stack addArrangedSubview:callout];

    UIView *separator = [[UIView alloc] init];
    separator.translatesAutoresizingMaskIntoConstraints = NO;
    separator.backgroundColor = [CIVPalette line];
    [separator.heightAnchor constraintEqualToConstant:1].active = YES;
    [stack addArrangedSubview:separator];

    UILabel *optOutTitle = [[UILabel alloc] init];
    optOutTitle.font = [CIVTypography secondaryEmphasis];
    optOutTitle.adjustsFontForContentSizeCategory = YES;
    optOutTitle.textColor = [CIVPalette ink];
    optOutTitle.numberOfLines = 0;
    optOutTitle.text = @"不再提示这条公告";

    UILabel *optOutSubtitle = [[UILabel alloc] init];
    optOutSubtitle.font = [CIVTypography caption];
    optOutSubtitle.adjustsFontForContentSizeCategory = YES;
    optOutSubtitle.textColor = [CIVPalette secondaryInk];
    optOutSubtitle.numberOfLines = 0;
    optOutSubtitle.text = @"下次启动时直接进入社区";

    UIStackView *optOutText = [[UIStackView alloc] initWithArrangedSubviews:@[optOutTitle, optOutSubtitle]];
    optOutText.axis = UILayoutConstraintAxisVertical;
    optOutText.spacing = 2;

    UISwitch *confirmSwitch = [[UISwitch alloc] init];
    confirmSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    confirmSwitch.onTintColor = [CIVPalette accent];
    confirmSwitch.accessibilityLabel = @"不再提示这条公告";
    confirmSwitch.accessibilityHint = @"下次启动时直接进入社区";
    self.confirmSwitch = confirmSwitch;

    UIStackView *optOutRow = [[UIStackView alloc] initWithArrangedSubviews:@[optOutText, confirmSwitch]];
    optOutRow.axis = UILayoutConstraintAxisHorizontal;
    optOutRow.alignment = UIStackViewAlignmentCenter;
    optOutRow.spacing = 12;
    [stack addArrangedSubview:optOutRow];

    CIVButton *confirmButton = [CIVButton primaryButtonWithTitle:@"我知道了" systemImageName:nil];
    [confirmButton addTarget:self action:@selector(confirmAction:) forControlEvents:UIControlEventTouchUpInside];
    [stack addArrangedSubview:confirmButton];

    UILayoutGuide *safeArea = rootView.safeAreaLayoutGuide;
    NSLayoutConstraint *scrollMatchesContent = [scrollView.heightAnchor constraintEqualToAnchor:stack.heightAnchor constant:40];
    scrollMatchesContent.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [card.centerXAnchor constraintEqualToAnchor:rootView.centerXAnchor],
        [card.centerYAnchor constraintEqualToAnchor:rootView.centerYAnchor],
        [card.leadingAnchor constraintGreaterThanOrEqualToAnchor:safeArea.leadingAnchor constant:16],
        [card.trailingAnchor constraintLessThanOrEqualToAnchor:safeArea.trailingAnchor constant:-16],
        [card.widthAnchor constraintLessThanOrEqualToConstant:372],
        [card.topAnchor constraintGreaterThanOrEqualToAnchor:safeArea.topAnchor constant:16],
        [card.bottomAnchor constraintLessThanOrEqualToAnchor:safeArea.bottomAnchor constant:-16],

        [scrollView.topAnchor constraintEqualToAnchor:card.topAnchor],
        [scrollView.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
        [scrollView.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [scrollView.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
        [scrollView.heightAnchor constraintLessThanOrEqualToAnchor:rootView.heightAnchor multiplier:0.82],
        scrollMatchesContent,

        [stack.topAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.topAnchor constant:20],
        [stack.bottomAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.bottomAnchor constant:-20],
        [stack.leadingAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.trailingAnchor constant:-20],
        [stack.widthAnchor constraintEqualToAnchor:scrollView.frameLayoutGuide.widthAnchor constant:-40]
    ]];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [self renderNotice];
}

- (void)renderNotice {
    NSString *plain = [self.htmlContent stringByConvertingHTMLToPlainText];
    plain = [plain stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!plain.length) {
        plain = @"欢迎来到 X岛。请遵守社区规则，友善交流。";
    }
    NSMutableParagraphStyle *paragraphStyle = [NSMutableParagraphStyle new];
    paragraphStyle.lineSpacing = 5;
    self.bodyLabel.attributedText = [[NSAttributedString alloc] initWithString:plain
                                                                    attributes:@{
        NSFontAttributeName: [CIVTypography body],
        NSForegroundColorAttributeName: [CIVPalette ink],
        NSParagraphStyleAttributeName: paragraphStyle
    }];
}

#pragma mark - UI actions.

- (IBAction)confirmAction:(id)sender {
    if (self.confirmSwitch.isOn && self.popUpNotification.identifier.length) {
        [[NSUserDefaults standardUserDefaults] setObject:self.popUpNotification.identifier
                                                  forKey:kLastConfirmedNotificationKey];
        [[NSUserDefaults standardUserDefaults] synchronize];
    }
    [self dismissViewControllerAnimated:YES completion:self.completionHandler];
}

- (IBAction)tapOnBackgroundAction:(id)sender {
    [self dismissViewControllerAnimated:YES completion:self.completionHandler];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    return ![touch.view isDescendantOfView:self.cardView];
}

#pragma mark - Showing - hiding.

- (BOOL)tryShow {
    BOOL shouldShow = YES;
    NSString *confirmedNotificationIdentifier = [[NSUserDefaults standardUserDefaults] objectForKey:kLastConfirmedNotificationKey];
    if (confirmedNotificationIdentifier.length && [self.popUpNotification.identifier isEqualToString:confirmedNotificationIdentifier]) {
        shouldShow = NO;
    }
    if (shouldShow && self.popUpNotification.enable && [UIApplication sharedApplication].applicationState == UIApplicationStateActive) {
        if ([[SlideNavigationController sharedInstance] isMenuOpen]) {
            __weak typeof(self) weakSelf = self;
            [[SlideNavigationController sharedInstance] closeMenuWithCompletion:^{
                [weakSelf show];
            }];
        } else {
            [self show];
        }
        shouldShow = YES;
    } else {
        shouldShow = NO;
    }
    return shouldShow;
}

- (void)show {
    UIViewController *rootViewController = [UIApplication rootViewController];
    UIViewController *presentedViewController = rootViewController.presentedViewController;
    self.htmlContent = self.popUpNotification.notificationContent;
    if (presentedViewController) {
        [rootViewController dismissViewControllerAnimated:NO completion:^{
            [rootViewController presentViewController:self animated:YES completion:nil];
        }];
    } else {
        [rootViewController presentViewController:self animated:YES completion:nil];
    }
}

@end
