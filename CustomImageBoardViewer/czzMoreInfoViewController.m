//
//  czzMoreInfoViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 29/11/2013.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import "czzMoreInfoViewController.h"
#import "czzAppDelegate.h"
#import "czzSettingsCentre.h"
#import "czzForum.h"
#import "czzURLHandler.h"
#import "NSString+HTML.h"
#import "UIApplication+Util.h"
#import "CustomImageBoardViewer-Swift.h"

@interface czzMoreInfoViewController () <UITextViewDelegate>
@property (strong, nonatomic) UILabel *heroTitleLabel;
@property (strong, nonatomic) UILabel *heroSubtitleLabel;
@property (strong, nonatomic) UILabel *forumStatsLabel;
@property (strong, nonatomic) UIView *heroView;
- (NSString *)forumStatsText;
@end

@implementation czzMoreInfoViewController
@synthesize moreInfoNavItem;

- (instancetype)initWithNibName:(NSString *)nibNameOrNil bundle:(NSBundle *)nibBundleOrNil {
    self = [super initWithNibName:nibNameOrNil bundle:nibBundleOrNil];
    if (self) {
        self.extendedLayoutIncludesOpaqueBars = YES;
    }
    return self;
}

- (void)loadView {
    UIView *rootView = [[UIView alloc] init];
    rootView.backgroundColor = [CIVPalette canvas];
    self.view = rootView;

    UIScrollView *scrollView = [[UIScrollView alloc] init];
    scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [rootView addSubview:scrollView];
    self.containerScrollView = scrollView;

    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 16;
    [scrollView addSubview:stack];

    UIView *hero = [[UIView alloc] init];
    hero.translatesAutoresizingMaskIntoConstraints = NO;
    hero.backgroundColor = [CIVPalette surface2];
    hero.layer.cornerRadius = 16;
    hero.layer.cornerCurve = kCACornerCurveContinuous;
    hero.layer.borderWidth = 0.75;
    hero.layer.borderColor = [CIVPalette line].CGColor;
    self.heroView = hero;

    UIImageView *coverImageView = [[UIImageView alloc] init];
    coverImageView.translatesAutoresizingMaskIntoConstraints = NO;
    coverImageView.contentMode = UIViewContentModeScaleAspectFill;
    coverImageView.clipsToBounds = YES;
    coverImageView.layer.cornerRadius = 16;
    coverImageView.layer.cornerCurve = kCACornerCurveContinuous;
    coverImageView.hidden = YES;
    [hero addSubview:coverImageView];
    self.coverImageView = coverImageView;

    UIView *brandTile = [[UIView alloc] init];
    brandTile.translatesAutoresizingMaskIntoConstraints = NO;
    brandTile.backgroundColor = [CIVPalette accent];
    brandTile.layer.cornerRadius = 13;
    brandTile.layer.cornerCurve = kCACornerCurveContinuous;
    [hero addSubview:brandTile];

    CIVBrandMarkView *mark = [[CIVBrandMarkView alloc] initWithFrame:CGRectZero];
    mark.translatesAutoresizingMaskIntoConstraints = NO;
    mark.tintColor = [CIVPalette accentOn];
    [brandTile addSubview:mark];

    UILabel *heroTitle = [[UILabel alloc] init];
    heroTitle.translatesAutoresizingMaskIntoConstraints = NO;
    heroTitle.font = [CIVTypography sheetTitle];
    heroTitle.adjustsFontForContentSizeCategory = YES;
    heroTitle.textColor = [CIVPalette ink];
    heroTitle.numberOfLines = 0;
    self.heroTitleLabel = heroTitle;
    [hero addSubview:heroTitle];

    UILabel *heroSubtitle = [[UILabel alloc] init];
    heroSubtitle.translatesAutoresizingMaskIntoConstraints = NO;
    heroSubtitle.font = [CIVTypography caption];
    heroSubtitle.adjustsFontForContentSizeCategory = YES;
    heroSubtitle.textColor = [CIVPalette secondaryInk];
    heroSubtitle.numberOfLines = 0;
    self.heroSubtitleLabel = heroSubtitle;
    [hero addSubview:heroSubtitle];

    [NSLayoutConstraint activateConstraints:@[
        [coverImageView.topAnchor constraintEqualToAnchor:hero.topAnchor],
        [coverImageView.leadingAnchor constraintEqualToAnchor:hero.leadingAnchor],
        [coverImageView.trailingAnchor constraintEqualToAnchor:hero.trailingAnchor],
        [coverImageView.bottomAnchor constraintEqualToAnchor:hero.bottomAnchor],
        [brandTile.leadingAnchor constraintEqualToAnchor:hero.leadingAnchor constant:16],
        [brandTile.topAnchor constraintEqualToAnchor:hero.topAnchor constant:16],
        [brandTile.widthAnchor constraintEqualToConstant:44],
        [brandTile.heightAnchor constraintEqualToConstant:44],
        [mark.centerXAnchor constraintEqualToAnchor:brandTile.centerXAnchor],
        [mark.centerYAnchor constraintEqualToAnchor:brandTile.centerYAnchor],
        [mark.widthAnchor constraintEqualToConstant:26],
        [mark.heightAnchor constraintEqualToConstant:26],
        [heroTitle.leadingAnchor constraintEqualToAnchor:brandTile.trailingAnchor constant:12],
        [heroTitle.trailingAnchor constraintEqualToAnchor:hero.trailingAnchor constant:-16],
        [heroTitle.topAnchor constraintEqualToAnchor:brandTile.topAnchor constant:-1],
        [heroSubtitle.leadingAnchor constraintEqualToAnchor:heroTitle.leadingAnchor],
        [heroSubtitle.trailingAnchor constraintEqualToAnchor:heroTitle.trailingAnchor],
        [heroSubtitle.topAnchor constraintEqualToAnchor:heroTitle.bottomAnchor constant:2],
        [hero.bottomAnchor constraintGreaterThanOrEqualToAnchor:brandTile.bottomAnchor constant:16],
        [hero.bottomAnchor constraintGreaterThanOrEqualToAnchor:heroSubtitle.bottomAnchor constant:16]
    ]];
    [stack addArrangedSubview:hero];

    UILabel *forumStatsLabel = [[UILabel alloc] init];
    forumStatsLabel.translatesAutoresizingMaskIntoConstraints = NO;
    forumStatsLabel.font = [CIVTypography caption];
    forumStatsLabel.adjustsFontForContentSizeCategory = YES;
    forumStatsLabel.textColor = [CIVPalette secondaryInk];
    forumStatsLabel.numberOfLines = 0;
    forumStatsLabel.hidden = YES;
    forumStatsLabel.accessibilityLabel = @"板块信息";
    self.forumStatsLabel = forumStatsLabel;
    [stack addArrangedSubview:forumStatsLabel];

    UITextView *rulesTextView = [[UITextView alloc] init];
    rulesTextView.translatesAutoresizingMaskIntoConstraints = NO;
    rulesTextView.editable = NO;
    rulesTextView.selectable = YES;
    rulesTextView.scrollEnabled = NO;
    rulesTextView.backgroundColor = [UIColor clearColor];
    rulesTextView.textContainerInset = UIEdgeInsetsZero;
    rulesTextView.textContainer.lineFragmentPadding = 0;
    rulesTextView.font = [CIVTypography body];
    rulesTextView.adjustsFontForContentSizeCategory = YES;
    rulesTextView.textColor = [CIVPalette ink];
    rulesTextView.linkTextAttributes = @{
        NSForegroundColorAttributeName: [CIVPalette accent],
        NSUnderlineStyleAttributeName: @(NSUnderlineStyleSingle)
    };
    rulesTextView.delegate = self;
    [rulesTextView.heightAnchor constraintGreaterThanOrEqualToConstant:120].active = YES;
    self.rulesTextView = rulesTextView;

    UILabel *rulesTitleLabel = [[UILabel alloc] init];
    rulesTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    rulesTitleLabel.font = [CIVTypography sectionTitle];
    rulesTitleLabel.adjustsFontForContentSizeCategory = YES;
    rulesTitleLabel.textColor = [CIVPalette ink];
    rulesTitleLabel.text = @"版规与说明";
    [stack addArrangedSubview:rulesTitleLabel];
    [stack addArrangedSubview:rulesTextView];

    CIVCalloutView *callout = [CIVCalloutView infoCalloutWithText:@"举报不良内容时，请附上串地址和发言者 ID；敏感话题请优先使用【举报】功能。"];
    [stack addArrangedSubview:callout];

    UILayoutGuide *safeArea = rootView.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scrollView.topAnchor constraintEqualToAnchor:safeArea.topAnchor],
        [scrollView.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor],
        [scrollView.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor],
        [scrollView.bottomAnchor constraintEqualToAnchor:safeArea.bottomAnchor],
        [stack.topAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.topAnchor constant:16],
        [stack.leadingAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.trailingAnchor constant:-16],
        [stack.bottomAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.bottomAnchor constant:-24],
        [stack.widthAnchor constraintEqualToAnchor:scrollView.frameLayoutGuide.widthAnchor constant:-32]
    ]];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.moreInfoNavItem = self.navigationItem;
    self.moreInfoNavItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    if (self.navigationController.viewControllers.firstObject == self) {
        UIBarButtonItem *close = [[UIBarButtonItem alloc] initWithImage:[CIVIcon imageWithSystemName:@"xmark" fallbackAsset:@"delete.png"]
                                                                  style:UIBarButtonItemStylePlain
                                                                 target:self
                                                                 action:@selector(dismissAction:)];
        close.accessibilityLabel = @"关闭";
        self.navigationItem.leftBarButtonItem = close;
    }
    UIButton *shareControl = [UIButton buttonWithType:UIButtonTypeSystem];
    shareControl.frame = CGRectMake(0, 0, 36, 36);
    [shareControl setImage:[CIVIcon imageWithSystemName:@"square.and.arrow.up"] forState:UIControlStateNormal];
    shareControl.tintColor = [CIVPalette accent];
    shareControl.accessibilityLabel = @"分享";
    shareControl.accessibilityTraits = UIAccessibilityTraitButton;
    [shareControl addTarget:self action:@selector(shareAction:) forControlEvents:UIControlEventTouchUpInside];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:shareControl];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self renderContent];
}

- (void)renderContent {
    if (!self.isViewLoaded) {
        return;
    }
    self.view.backgroundColor = [CIVPalette canvas];
    NSString *html = nil;
    if (self.forum) {
        self.title = self.forum.name;
        self.heroTitleLabel.text = self.forum.name;
        NSString *status = self.forum.lock ? @"已锁定" : @"公开版块";
        self.heroSubtitleLabel.text = [NSString stringWithFormat:@"综合讨论 · 发帖间隔 %ld 秒 · %@",
                                       (long)self.forum.cooldown, status];
        self.forumStatsLabel.text = [self forumStatsText];
        self.forumStatsLabel.hidden = !self.forumStatsLabel.text.length;
        html = [self.forum.header stringByReplacingOccurrencesOfString:@"@Time"
                                                           withString:[NSString stringWithFormat:@"%ld", (long)self.forum.cooldown]];
    } else {
        self.title = @"更多信息";
        self.forumStatsLabel.text = nil;
        self.forumStatsLabel.hidden = YES;
        self.heroTitleLabel.text = @"X岛-AC匿名版";
        self.heroSubtitleLabel.text = @"社区规则与使用说明";
        html = [[NSString alloc] initWithContentsOfFile:[[NSBundle mainBundle] pathForResource:@"rules" ofType:@"html"]
                                               encoding:NSUTF8StringEncoding
                                                  error:nil];
    }
    NSString *plain = [(html ?: @"") stringByConvertingHTMLToPlainText];
    plain = [plain stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

    NSMutableParagraphStyle *paragraphStyle = [NSMutableParagraphStyle new];
    paragraphStyle.lineSpacing = 6;
    NSMutableAttributedString *attributed = [[NSMutableAttributedString alloc] initWithString:plain
                                                                                   attributes:@{
        NSFontAttributeName: [CIVTypography body],
        NSForegroundColorAttributeName: [CIVPalette ink],
        NSParagraphStyleAttributeName: paragraphStyle
    }];
    NSDataDetector *detector = [NSDataDetector dataDetectorWithTypes:NSTextCheckingTypeLink error:nil];
    [detector enumerateMatchesInString:plain
                               options:0
                                 range:NSMakeRange(0, plain.length)
                            usingBlock:^(NSTextCheckingResult * _Nullable result, NSMatchingFlags flags, BOOL * _Nonnull stop) {
        if (result.URL) {
            [attributed addAttributes:@{
                NSLinkAttributeName: result.URL,
                NSForegroundColorAttributeName: [CIVPalette accent],
                NSUnderlineStyleAttributeName: @(NSUnderlineStyleSingle)
            } range:result.range];
        }
    }];
    self.rulesTextView.attributedText = attributed;
    [self.view setNeedsLayout];
}

- (NSString *)forumStatsText {
    if (!self.forum) {
        return nil;
    }
    NSNumberFormatter *formatter = [NSNumberFormatter new];
    formatter.numberStyle = NSNumberFormatterDecimalStyle;
    formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US"];
    NSString *threadCount = [formatter stringFromNumber:@(MAX(0, self.forum.threadCount))] ?: [NSString stringWithFormat:@"%ld", (long)self.forum.threadCount];
    NSString *safeMode = self.forum.safeMode ? @"开启" : @"关闭";
    NSString *autoDelete = self.forum.autoDelete > 0
        ? [NSString stringWithFormat:@"%ld", (long)self.forum.autoDelete]
        : @"关闭";
    return [NSString stringWithFormat:@"主题 %@ · 发帖间隔 %ld 秒 · 权限等级 %ld · 安全模式%@ · 自动删除 %@",
            threadCount,
            (long)MAX(0, self.forum.cooldown),
            (long)MAX(0, self.forum.permissionLevel),
            safeMode,
            autoDelete];
}

- (BOOL)textView:(UITextView *)textView shouldInteractWithURL:(NSURL *)URL inRange:(NSRange)characterRange interaction:(UITextItemInteraction)interaction {
    [czzURLHandler handleURL:URL];
    return NO;
}

- (IBAction)shareAction:(id)sender {
    NSString *title = self.forum.name.length ? self.forum.name : @"X岛匿名版";
    NSString *urlString = [settingCentre activeHost] ?: @"";
    NSString *text = urlString.length ? [NSString stringWithFormat:@"%@\n%@", title, urlString] : title;
    UIActivityViewController *activity = [[UIActivityViewController alloc] initWithActivityItems:@[text] applicationActivities:nil];
    activity.popoverPresentationController.sourceView = self.view;
    activity.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
    [self presentViewController:activity animated:YES completion:nil];
}

- (IBAction)dismissAction:(id)sender {
    if (self.navigationController.viewControllers.count > 1) {
        [self.navigationController popViewControllerAnimated:YES];
    } else {
        [self dismissViewControllerAnimated:YES completion:nil];
    }
}

- (void)encodeRestorableStateWithCoder:(NSCoder *)coder {
    if (self.forum) {
        [coder encodeObject:self.forum forKey:@"forum"];
    }
    [super encodeRestorableStateWithCoder:coder];
}

- (void)decodeRestorableStateWithCoder:(NSCoder *)coder {
    [super decodeRestorableStateWithCoder:coder];
    czzForum *forum;
    if ([(forum = [coder decodeObjectForKey:@"forum"]) isKindOfClass:[czzForum class]]) {
        self.forum = forum;
    }
}

- (void)applicationFinishedRestoringState {
    [self renderContent];
}

+ (instancetype)new {
    return [[self alloc] init];
}

@end
