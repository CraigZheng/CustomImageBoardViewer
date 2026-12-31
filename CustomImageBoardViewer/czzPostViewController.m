//
//  czzPostViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig on 29/09/13.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import "czzPostViewController.h"

#import "NSString+HTML.h"
#import "SMXMLDocument.h"
#import "czzPost.h"
#import "Toast+UIView.h"
#import "ValueFormatter.h"
#import "czzAppDelegate.h"
#import "czzEmojiCollectionViewController.h"
#import "czzForumManager.h"
#import "czzForumsViewController.h"
#import "czzMenuEnabledTableViewCell.h"
#import "czzPostSender.h"
#import "czzSettingsCentre.h"
#import "czzThreadDownloader.h"
#import "czzHistoryManager.h"
#import "czzBannerNotificationUtil.h"
#import "czzPostSenderManager.h"
#import "czzImageUploadPreparer.h"
#import "UIBarButtonItem+CIVLayout.h"
#import "CustomImageBoardViewer-Swift.h"
#import <AssetsLibrary/AssetsLibrary.h>

static NSString *kPostEmailKey = @"kPostEmailKey";
static NSString *kPostNameKey = @"kPostNameKey";

#pragma mark - Composer helpers

/// Pill-shaped button used for the composer status chips.
@interface CIVComposerPillButton : UIButton
@property (nonatomic, assign) BOOL filledAccent;
- (instancetype)initWithTitle:(NSString *)title;
- (void)applyFilledAccentState:(BOOL)filled;
@end

@implementation CIVComposerPillButton

- (instancetype)initWithTitle:(NSString *)title {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        [self setTitle:title forState:UIControlStateNormal];
        self.titleLabel.font = [CIVTypography smallButton];
        self.titleLabel.adjustsFontForContentSizeCategory = YES;
        self.titleLabel.numberOfLines = 1;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        self.contentEdgeInsets = UIEdgeInsetsMake(8, 14, 8, 14);
#pragma clang diagnostic pop
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.layer.borderWidth = 1;
        self.accessibilityTraits = UIAccessibilityTraitButton;
        [self.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
        [self applyFilledAccentState:NO];
    }
    return self;
}

- (void)applyFilledAccentState:(BOOL)filled {
    self.filledAccent = filled;
    if (filled) {
        self.backgroundColor = [CIVPalette accent];
        [self setTitleColor:[CIVPalette accentOn] forState:UIControlStateNormal];
        self.layer.borderColor = [CIVPalette accent].CGColor;
    } else {
        self.backgroundColor = [CIVPalette surface];
        [self setTitleColor:[CIVPalette secondaryInk] forState:UIControlStateNormal];
        self.layer.borderColor = [CIVPalette lineStrong].CGColor;
    }
    [self setNeedsLayout];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    if (@available(iOS 13.0, *)) {
        if ([self.traitCollection hasDifferentColorAppearanceComparedToTraitCollection:previousTraitCollection]) {
            [self applyFilledAccentState:self.filledAccent];
        }
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.layer.cornerRadius = CGRectGetHeight(self.bounds) / 2.0;
}

@end

/// Composer text view that exposes the spoiler action to the iOS 15
/// UIMenuController menu. On iOS 16+ the edit menu is supplied by the
/// UITextViewDelegate edit-menu callback.
@interface CIVComposerSpoilerTextView : UITextView
@property (nonatomic, copy, nullable) void (^spoilerActionHandler)(void);
@end

@implementation CIVComposerSpoilerTextView

- (BOOL)canPerformAction:(SEL)action withSender:(id)sender {
    if (action == @selector(insertSpoilerAction:)) {
        return self.editable;
    }
    return [super canPerformAction:action withSender:sender];
}

- (void)insertSpoilerAction:(id)sender {
    if (self.spoilerActionHandler) {
        self.spoilerActionHandler();
    }
}

@end

@interface czzPostViewController () <UIPopoverPresentationControllerDelegate, UIAdaptivePresentationControllerDelegate, UINavigationControllerDelegate, UIImagePickerControllerDelegate, czzEmojiCollectionViewControllerDelegate, DraftSelectorTableViewControllerDelegate, UITextFieldDelegate>
@property (nonatomic, strong) NSMutableData *receivedResponse;
@property (nonatomic, strong) czzEmojiCollectionViewController *emojiViewController;
@property (nonatomic, weak) DraftSelectorTableViewController *draftSelectorViewController;
@property (nonatomic, assign) BOOL didLayout;
@property (strong, nonatomic) UIBarButtonItem *postButton;
@property (weak, nonatomic) UIImageView *postImageView;
@property (strong, nonatomic) NSLayoutConstraint *postTextViewBottomConstraint;
@property (strong, nonatomic) UIScrollView *contentScrollView;
@property (strong, nonatomic) UIStackView *contentStack;
@property (strong, nonatomic) UIView *contextContainer;
@property (strong, nonatomic) UIImageView *contextIconView;
@property (strong, nonatomic) UILabel *contextTitleLabel;
@property (strong, nonatomic) UILabel *contextSubtitleLabel;
@property (strong, nonatomic) UIButton *contextCloseButton;
@property (strong, nonatomic) UIStackView *forumChipRow;
@property (strong, nonatomic) UIStackView *fieldsRow;
@property (strong, nonatomic) UIStackView *reportTypeRow;
@property (strong, nonatomic) UIView *reportTypeContainer;
@property (strong, nonatomic) NSMutableArray<CIVButton *> *reportTypeButtons;
@property (strong, nonatomic) UILabel *reportExplanationLabel;
@property (strong, nonatomic) NSString *selectedReportType;
@property (strong, nonatomic) UIView *imageSlotContainer;
@property (strong, nonatomic) UIView *previewWrapper;
@property (strong, nonatomic) CIVButton *addImageButton;
@property (strong, nonatomic) UIButton *removeImageButton;
@property (strong, nonatomic) UILabel *imageTitleLabel;
@property (strong, nonatomic) UILabel *imageSubtitleLabel;
@property (strong, nonatomic) UILabel *composerHintLabel;
@property (strong, nonatomic) UILabel *characterCountLabel;
@property (strong, nonatomic) UIScrollView *statusChipScrollView;
@property (strong, nonatomic) UIStackView *statusChipRow;
@property (strong, nonatomic) CIVComposerPillButton *forumStatusChip;
@property (strong, nonatomic) UIView *attachmentChip;
@property (strong, nonatomic) UIImageView *attachmentThumbnailView;
@property (strong, nonatomic) UILabel *attachmentChipLabel;
@property (strong, nonatomic) UIButton *attachmentRemoveButton;
@property (strong, nonatomic) UILabel *postTitleLabel;
@property (strong, nonatomic) UILabel *postSubtitleLabel;
@property (strong, nonatomic) NSLayoutConstraint *contentBottomConstraint;
@property (strong, nonatomic) NSLayoutConstraint *postTextViewMinHeightConstraint;
@property (assign, nonatomic) BOOL keyboardVisible;
@property (assign, nonatomic) BOOL statusChipRowAdjustmentScheduled;

@property (nonatomic, strong) NSData *pickedImageData;
@property (nonatomic, strong) UIBarButtonItem *keyboardBarButtonItem;
@property (nonatomic, strong) NSString *pickedImageFormat;
@property (nonatomic, strong) UIButton *sageControl;
@property (nonatomic, assign) BOOL sageEnabled;
@property (weak, nonatomic) UITextField *nameTextField;
@property (weak, nonatomic) UITextField *emailTextField;
@property (strong, nonatomic) CIVTextField *titleTextField;
@property (strong, nonatomic) UILabel *composerPlaceholderLabel;
@property (strong, nonatomic) NSObject *observation;

- (void)updateSageControlAppearance;
- (void)preparePostSenderForSubmission;
- (void)insertTextAtCurrentSelection:(NSString *)text cursorOffset:(NSInteger)cursorOffset;
- (void)installStatusChipRow;
- (void)configureStatusChipRowForForumName:(NSString *)forumName;
- (void)updateAttachmentChipAppearance;
- (void)ensureStatusChipRowVisible;
- (void)scheduleStatusChipRowVisibilityAdjustment;
- (void)configureLegacyEditMenuIfNeeded;
- (void)clearLegacyEditMenuIfNeeded;
- (UIMenu *)spoilerEditMenuWithSuggestedActions:(NSArray<UIMenuElement *> *)suggestedActions API_AVAILABLE(ios(16.0));
- (IBAction)insertSpoilerAction:(id)sender;
- (IBAction)insertDiceAction:(id)sender;
- (IBAction)toggleSageAction:(id)sender;

@end

@implementation czzPostViewController

- (void)dealloc {
    // The block based observer is retained by the notification centre until it is
    // removed, so dropping the token alone leaks the block and this controller.
    if (self.observation) {
        [[NSNotificationCenter defaultCenter] removeObserver:self.observation];
        self.observation = nil;
    }
}
@synthesize postTextView;
@synthesize postButton;
@synthesize receivedResponse;
@synthesize blacklistEntity;
@synthesize postSender;
@synthesize postMode;

- (instancetype)initWithNibName:(NSString *)nibNameOrNil bundle:(NSBundle *)nibBundleOrNil {
    self = [super initWithNibName:nibNameOrNil bundle:nibBundleOrNil];
    if (self) {
        self.hidesBottomBarWhenPushed = YES;
        self.restorationIdentifier = @"post_view_controller";
        self.automaticallyAdjustsScrollViewInsets = NO;
    }
    return self;
}

- (void)loadView {
    UIView *rootView = [[UIView alloc] init];
    rootView.backgroundColor = [CIVPalette canvas];
    self.view = rootView;

    UIScrollView *scrollView = [[UIScrollView alloc] init];
    scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    scrollView.alwaysBounceVertical = YES;
    scrollView.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    [rootView addSubview:scrollView];
    self.contentScrollView = scrollView;

    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    [scrollView addSubview:stack];
    self.contentStack = stack;

    // Context card (reply target / forum / report target).
    CIVCardView *contextCard = [[CIVCardView alloc] initWithCornerRadius:14];
    contextCard.backgroundColor = [CIVPalette surface2];
    self.contextContainer = contextCard;

    UIImageView *contextIcon = [[UIImageView alloc] init];
    contextIcon.translatesAutoresizingMaskIntoConstraints = NO;
    contextIcon.contentMode = UIViewContentModeScaleAspectFit;
    contextIcon.tintColor = [CIVPalette accentInk];
    [contextCard addSubview:contextIcon];
    self.contextIconView = contextIcon;

    UILabel *contextTitle = [[UILabel alloc] init];
    contextTitle.translatesAutoresizingMaskIntoConstraints = NO;
    contextTitle.font = [CIVTypography secondaryEmphasis];
    contextTitle.adjustsFontForContentSizeCategory = YES;
    contextTitle.textColor = [CIVPalette ink];
    contextTitle.numberOfLines = 0;
    self.contextTitleLabel = contextTitle;
    [contextCard addSubview:contextTitle];

    UILabel *contextSubtitle = [[UILabel alloc] init];
    contextSubtitle.translatesAutoresizingMaskIntoConstraints = NO;
    contextSubtitle.font = [CIVTypography caption];
    contextSubtitle.adjustsFontForContentSizeCategory = YES;
    contextSubtitle.textColor = [CIVPalette secondaryInk];
    contextSubtitle.numberOfLines = 0;
    self.contextSubtitleLabel = contextSubtitle;
    [contextCard addSubview:contextSubtitle];

    UIButton *contextClose = [UIButton buttonWithType:UIButtonTypeSystem];
    contextClose.translatesAutoresizingMaskIntoConstraints = NO;
    [contextClose setImage:[CIVIcon imageWithSystemName:@"xmark" pointSize:13 weight:UIImageSymbolWeightSemibold] forState:UIControlStateNormal];
    contextClose.tintColor = [CIVPalette secondaryInk];
    contextClose.accessibilityLabel = @"移除回复对象";
    contextClose.hidden = YES;
    [contextClose addTarget:self action:@selector(clearReplyContext:) forControlEvents:UIControlEventTouchUpInside];
    [contextCard addSubview:contextClose];
    self.contextCloseButton = contextClose;

    [NSLayoutConstraint activateConstraints:@[
        [contextIcon.leadingAnchor constraintEqualToAnchor:contextCard.leadingAnchor constant:12],
        [contextIcon.centerYAnchor constraintEqualToAnchor:contextCard.centerYAnchor],
        [contextIcon.widthAnchor constraintEqualToConstant:28],
        [contextIcon.heightAnchor constraintEqualToConstant:28],
        [contextTitle.leadingAnchor constraintEqualToAnchor:contextIcon.trailingAnchor constant:10],
        [contextTitle.trailingAnchor constraintLessThanOrEqualToAnchor:contextClose.leadingAnchor constant:-8],
        [contextTitle.topAnchor constraintEqualToAnchor:contextCard.topAnchor constant:11],
        [contextSubtitle.leadingAnchor constraintEqualToAnchor:contextTitle.leadingAnchor],
        [contextSubtitle.trailingAnchor constraintEqualToAnchor:contextTitle.trailingAnchor],
        [contextSubtitle.topAnchor constraintEqualToAnchor:contextTitle.bottomAnchor constant:1],
        [contextSubtitle.bottomAnchor constraintEqualToAnchor:contextCard.bottomAnchor constant:-11],
        [contextClose.trailingAnchor constraintEqualToAnchor:contextCard.trailingAnchor constant:-8],
        [contextClose.centerYAnchor constraintEqualToAnchor:contextCard.centerYAnchor],
        [contextClose.widthAnchor constraintEqualToConstant:44],
        [contextClose.heightAnchor constraintEqualToConstant:44]
    ]];
    [stack addArrangedSubview:contextCard];

    // Forum / draft chips for the new-thread composer.
    UIStackView *chipRow = [[UIStackView alloc] init];
    chipRow.axis = UILayoutConstraintAxisHorizontal;
    chipRow.spacing = 8;
    chipRow.alignment = UIStackViewAlignmentCenter;
    self.forumChipRow = chipRow;
    [stack addArrangedSubview:chipRow];

    CIVTextField *titleField = [[CIVTextField alloc] initWithPlaceholder:@"标题（选填）" systemImageName:@"textformat"];
    titleField.clearButtonMode = UITextFieldViewModeAlways;
    titleField.delegate = self;
    titleField.hidden = YES;
    self.titleTextField = titleField;
    [stack addArrangedSubview:titleField];

    CIVTextField *nameField = [[CIVTextField alloc] initWithPlaceholder:@"名字（选填）" systemImageName:@"person"];
    nameField.textContentType = UITextContentTypeName;
    nameField.clearButtonMode = UITextFieldViewModeAlways;
    nameField.delegate = self;
    self.nameTextField = nameField;

    CIVTextField *emailField = [[CIVTextField alloc] initWithPlaceholder:@"电邮（选填）" systemImageName:@"envelope"];
    emailField.textContentType = UITextContentTypeEmailAddress;
    emailField.clearButtonMode = UITextFieldViewModeAlways;
    emailField.delegate = self;
    self.emailTextField = emailField;

    UIStackView *fieldsRow = [[UIStackView alloc] initWithArrangedSubviews:@[nameField, emailField]];
    fieldsRow.axis = UILayoutConstraintAxisHorizontal;
    fieldsRow.spacing = 10;
    fieldsRow.distribution = UIStackViewDistributionFillEqually;
    self.fieldsRow = fieldsRow;
    [stack addArrangedSubview:fieldsRow];

    // Report type chips.
    UILabel *reportTypeLabel = [[UILabel alloc] init];
    reportTypeLabel.font = [CIVTypography caption];
    reportTypeLabel.adjustsFontForContentSizeCategory = YES;
    reportTypeLabel.textColor = [CIVPalette secondaryInk];
    reportTypeLabel.text = @"举报类型";

    UIStackView *reportTypes = [[UIStackView alloc] init];
    reportTypes.translatesAutoresizingMaskIntoConstraints = NO;
    reportTypes.axis = UILayoutConstraintAxisHorizontal;
    reportTypes.spacing = 6;
    reportTypes.alignment = UIStackViewAlignmentFill;
    reportTypes.distribution = UIStackViewDistributionFill;
    self.reportTypeRow = reportTypes;
    self.reportTypeButtons = [NSMutableArray new];
    NSArray<NSString *> *titles = @[@"违规内容", @"垃圾广告", @"人身攻击", @"其他"];
    self.selectedReportType = titles.firstObject;
    for (NSString *reportTitle in titles) {
        CIVButton *chip = [CIVButton secondaryButtonWithTitle:reportTitle systemImageName:nil];
        chip.titleLabel.font = [CIVTypography smallButton];
        chip.titleLabel.adjustsFontForContentSizeCategory = YES;
        chip.titleLabel.numberOfLines = 1;
        chip.titleLabel.lineBreakMode = NSLineBreakByClipping;
        chip.contentEdgeInsets = UIEdgeInsetsMake(8, 6, 8, 6);
        [chip addTarget:self action:@selector(reportTypeSelected:) forControlEvents:UIControlEventTouchUpInside];
        [self.reportTypeButtons addObject:chip];
        [reportTypes addArrangedSubview:chip];
    }
    [self.reportTypeButtons.firstObject setSoftAccentAppearance:YES];

    // Natural-width chips in a horizontal scroller: a single row on normal text
    // sizes and a readable scroll on accessibility Dynamic Type sizes.
    UIScrollView *reportScroll = [[UIScrollView alloc] init];
    reportScroll.translatesAutoresizingMaskIntoConstraints = NO;
    reportScroll.showsHorizontalScrollIndicator = NO;
    reportScroll.alwaysBounceHorizontal = NO;
    [reportScroll addSubview:reportTypes];
    [NSLayoutConstraint activateConstraints:@[
        [reportTypes.topAnchor constraintEqualToAnchor:reportScroll.contentLayoutGuide.topAnchor],
        [reportTypes.bottomAnchor constraintEqualToAnchor:reportScroll.contentLayoutGuide.bottomAnchor],
        [reportTypes.leadingAnchor constraintEqualToAnchor:reportScroll.contentLayoutGuide.leadingAnchor],
        [reportTypes.trailingAnchor constraintEqualToAnchor:reportScroll.contentLayoutGuide.trailingAnchor],
        [reportScroll.heightAnchor constraintEqualToAnchor:reportTypes.heightAnchor]
    ]];

    UIStackView *reportContainer = [[UIStackView alloc] initWithArrangedSubviews:@[reportTypeLabel, reportScroll]];
    reportContainer.axis = UILayoutConstraintAxisVertical;
    reportContainer.spacing = 8;
    reportContainer.hidden = YES;
    self.reportTypeRow = reportTypes;
    self.reportTypeContainer = reportContainer;
    [stack addArrangedSubview:reportContainer];

    UILabel *explanationLabel = [[UILabel alloc] init];
    explanationLabel.font = [CIVTypography caption];
    explanationLabel.adjustsFontForContentSizeCategory = YES;
    explanationLabel.textColor = [CIVPalette secondaryInk];
    explanationLabel.text = @"补充说明";
    explanationLabel.hidden = YES;
    self.reportExplanationLabel = explanationLabel;
    [stack addArrangedSubview:explanationLabel];

    CIVComposerSpoilerTextView *textView = [[CIVComposerSpoilerTextView alloc] init];
    textView.translatesAutoresizingMaskIntoConstraints = NO;
    textView.backgroundColor = [CIVPalette surface];
    textView.font = [CIVTypography body];
    textView.adjustsFontForContentSizeCategory = YES;
    textView.textColor = [CIVPalette ink];
    textView.tintColor = [CIVPalette accent];
    textView.textContainerInset = UIEdgeInsetsMake(12, 12, 12, 12);
    textView.textContainer.lineFragmentPadding = 0;
    textView.delegate = self;
    self.postTextView = textView;
    __weak typeof(self) weakSelf = self;
    textView.spoilerActionHandler = ^{
        [weakSelf insertSpoilerAction:nil];
    };

    CIVCardView *writingSurface = [[CIVCardView alloc] initWithCornerRadius:12];
    writingSurface.backgroundColor = [CIVPalette surface];

    UILabel *placeholderLabel = [[UILabel alloc] init];
    placeholderLabel.translatesAutoresizingMaskIntoConstraints = NO;
    placeholderLabel.font = [CIVTypography body];
    placeholderLabel.adjustsFontForContentSizeCategory = YES;
    placeholderLabel.textColor = [CIVPalette tertiaryInk];
    placeholderLabel.numberOfLines = 2;
    placeholderLabel.userInteractionEnabled = NO;
    placeholderLabel.isAccessibilityElement = NO;
    self.composerPlaceholderLabel = placeholderLabel;
    [writingSurface addSubview:placeholderLabel];
    [writingSurface addSubview:textView];
    self.postTextViewMinHeightConstraint = [textView.heightAnchor constraintGreaterThanOrEqualToConstant:176];
    [NSLayoutConstraint activateConstraints:@[
        [textView.topAnchor constraintEqualToAnchor:writingSurface.topAnchor],
        [textView.bottomAnchor constraintEqualToAnchor:writingSurface.bottomAnchor],
        [textView.leadingAnchor constraintEqualToAnchor:writingSurface.leadingAnchor],
        [textView.trailingAnchor constraintEqualToAnchor:writingSurface.trailingAnchor],
        [placeholderLabel.topAnchor constraintEqualToAnchor:writingSurface.topAnchor constant:12],
        [placeholderLabel.leadingAnchor constraintEqualToAnchor:writingSurface.leadingAnchor constant:12],
        [placeholderLabel.trailingAnchor constraintLessThanOrEqualToAnchor:writingSurface.trailingAnchor constant:-12],
        self.postTextViewMinHeightConstraint
    ]];
    [stack addArrangedSubview:writingSurface];

    // Single-image slot: add action when empty. New-thread and reply composers
    // show the picked image in the status chip row; the legacy preview remains
    // for display-only and report composers, which have no status chip row.
    UIStackView *imageSlot = [[UIStackView alloc] init];
    imageSlot.axis = UILayoutConstraintAxisHorizontal;
    imageSlot.alignment = UIStackViewAlignmentCenter;
    imageSlot.spacing = 12;
    self.imageSlotContainer = imageSlot;

    UIView *previewWrapper = [[UIView alloc] init];
    previewWrapper.translatesAutoresizingMaskIntoConstraints = NO;
    previewWrapper.hidden = YES;
    [imageSlot addArrangedSubview:previewWrapper];
    self.previewWrapper = previewWrapper;

    UIImageView *previewImageView = [[UIImageView alloc] init];
    previewImageView.translatesAutoresizingMaskIntoConstraints = NO;
    previewImageView.contentMode = UIViewContentModeScaleAspectFill;
    previewImageView.backgroundColor = [CIVPalette surface2];
    previewImageView.layer.cornerRadius = 12;
    previewImageView.layer.cornerCurve = kCACornerCurveContinuous;
    previewImageView.clipsToBounds = YES;
    [previewWrapper addSubview:previewImageView];
    self.postImageView = previewImageView;

    UIButton *removeImageButton = [UIButton buttonWithType:UIButtonTypeSystem];
    removeImageButton.translatesAutoresizingMaskIntoConstraints = NO;
    removeImageButton.backgroundColor = [UIColor clearColor];
    removeImageButton.tintColor = [CIVPalette ink];
    [removeImageButton setImage:[CIVIcon imageWithSystemName:@"xmark.circle.fill" pointSize:22 weight:UIImageSymbolWeightMedium] forState:UIControlStateNormal];
    removeImageButton.accessibilityLabel = @"移除图片";
    [removeImageButton addTarget:self action:@selector(removeImageAction:) forControlEvents:UIControlEventTouchUpInside];
    [previewWrapper addSubview:removeImageButton];
    self.removeImageButton = removeImageButton;

    [NSLayoutConstraint activateConstraints:@[
        [previewWrapper.widthAnchor constraintEqualToConstant:74],
        [previewWrapper.heightAnchor constraintEqualToConstant:74],
        [previewImageView.topAnchor constraintEqualToAnchor:previewWrapper.topAnchor],
        [previewImageView.bottomAnchor constraintEqualToAnchor:previewWrapper.bottomAnchor],
        [previewImageView.leadingAnchor constraintEqualToAnchor:previewWrapper.leadingAnchor],
        [previewImageView.trailingAnchor constraintEqualToAnchor:previewWrapper.trailingAnchor],
        [removeImageButton.topAnchor constraintEqualToAnchor:previewWrapper.topAnchor constant:-10],
        [removeImageButton.trailingAnchor constraintEqualToAnchor:previewWrapper.trailingAnchor constant:10],
        [removeImageButton.widthAnchor constraintEqualToConstant:44],
        [removeImageButton.heightAnchor constraintEqualToConstant:44]
    ]];

    UIStackView *imageTextStack = [[UIStackView alloc] init];
    imageTextStack.axis = UILayoutConstraintAxisVertical;
    imageTextStack.spacing = 4;
    imageTextStack.alignment = UIStackViewAlignmentLeading;
    [imageSlot addArrangedSubview:imageTextStack];

    CIVButton *addImageButton = [CIVButton secondaryButtonWithTitle:@"添加图片" systemImageName:@"photo.badge.plus"];
    addImageButton.titleLabel.numberOfLines = 1;
    addImageButton.titleLabel.lineBreakMode = NSLineBreakByClipping;
    addImageButton.titleLabel.adjustsFontSizeToFitWidth = YES;
    addImageButton.titleLabel.minimumScaleFactor = 0.8;
    [addImageButton setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [addImageButton setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [addImageButton addTarget:self action:@selector(pickImageAction:) forControlEvents:UIControlEventTouchUpInside];
    self.addImageButton = addImageButton;
    [imageTextStack addArrangedSubview:addImageButton];

    UILabel *imageTitle = [[UILabel alloc] init];
    imageTitle.font = [CIVTypography secondaryEmphasis];
    imageTitle.adjustsFontForContentSizeCategory = YES;
    imageTitle.textColor = [CIVPalette ink];
    imageTitle.numberOfLines = 0;
    imageTitle.text = @"已添加 1 张图片";
    imageTitle.hidden = YES;
    self.imageTitleLabel = imageTitle;
    [imageTextStack addArrangedSubview:imageTitle];

    UILabel *imageSubtitle = [[UILabel alloc] init];
    imageSubtitle.font = [CIVTypography caption];
    imageSubtitle.adjustsFontForContentSizeCategory = YES;
    imageSubtitle.textColor = [CIVPalette secondaryInk];
    imageSubtitle.numberOfLines = 0;
    imageSubtitle.text = @"仅支持 1 张；点按工具栏图片按钮可更换，点 × 可移除。";
    imageSubtitle.hidden = YES;
    self.imageSubtitleLabel = imageSubtitle;
    [imageTextStack addArrangedSubview:imageSubtitle];
    [stack addArrangedSubview:imageSlot];

    UILabel *hintLabel = [[UILabel alloc] init];
    hintLabel.font = [CIVTypography caption];
    hintLabel.adjustsFontForContentSizeCategory = YES;
    hintLabel.textColor = [CIVPalette tertiaryInk];
    hintLabel.numberOfLines = 0;
    self.composerHintLabel = hintLabel;
    [hintLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UILabel *countLabel = [[UILabel alloc] init];
    countLabel.font = [CIVTypography caption];
    countLabel.adjustsFontForContentSizeCategory = YES;
    countLabel.textColor = [CIVPalette tertiaryInk];
    countLabel.textAlignment = NSTextAlignmentRight;
    countLabel.text = @"0 / 500";
    [countLabel setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [countLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    self.characterCountLabel = countLabel;

    UIStackView *hintRow = [[UIStackView alloc] initWithArrangedSubviews:@[hintLabel, countLabel]];
    hintRow.axis = UILayoutConstraintAxisHorizontal;
    hintRow.alignment = UIStackViewAlignmentTop;
    hintRow.spacing = 8;
    [stack addArrangedSubview:hintRow];

    [self installStatusChipRow];
    [stack addArrangedSubview:self.statusChipScrollView];

    UILayoutGuide *safeArea = rootView.safeAreaLayoutGuide;
    self.contentBottomConstraint = [stack.bottomAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.bottomAnchor constant:-24];
    [NSLayoutConstraint activateConstraints:@[
        [scrollView.topAnchor constraintEqualToAnchor:safeArea.topAnchor],
        [scrollView.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor],
        [scrollView.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor],
        [scrollView.bottomAnchor constraintEqualToAnchor:rootView.keyboardLayoutGuide.topAnchor],
        [stack.topAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.topAnchor constant:12],
        [stack.leadingAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.trailingAnchor constant:-16],
        self.contentBottomConstraint,
        [stack.widthAnchor constraintEqualToAnchor:scrollView.frameLayoutGuide.widthAnchor constant:-32]
    ]];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = @"回复";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"取消"
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(cancelAction:)];
    UIBarButtonItem *sendItem = [[UIBarButtonItem alloc] initWithTitle:@"发送"
                                                                 style:UIBarButtonItemStyleDone
                                                                target:self
                                                                action:@selector(postAction:)];
    sendItem.tintColor = [CIVPalette accent];
    sendItem.accessibilityLabel = @"发送";
    self.postButton = sendItem;
    self.navigationItem.rightBarButtonItem = sendItem;
    [self installNavigationTitleView];
    [self updateNavigationTitle:@"回复" subtitle:nil];
    __weak typeof(self) weakSelf = self;
    self.observation = [[NSNotificationCenter defaultCenter] addObserverForName:settingsChangedNotification
                                                                         object:nil
                                                                          queue:nil
                                                                     usingBlock:^(NSNotification * _Nonnull note) {
        [weakSelf renderContent];
    }];
    [self installAccessoryToolbar];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(keyboardWillShow:)
                                                 name:UIKeyboardWillShowNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(keyboardWillHide:)
                                                 name:UIKeyboardWillHideNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(keyboardDidShow:)
                                                 name:UIKeyboardDidShowNotification
                                               object:nil];
    if ([NSUserDefaults.standardUserDefaults stringForKey:kPostNameKey].length > 0) {
        self.nameTextField.text = [NSUserDefaults.standardUserDefaults stringForKey:kPostNameKey];
    }
    if ([NSUserDefaults.standardUserDefaults stringForKey:kPostEmailKey].length > 0) {
        self.emailTextField.text = [NSUserDefaults.standardUserDefaults stringForKey:kPostEmailKey];
    }
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (!self.didLayout) {
        [self renderContent];
    }
}

-(void)viewDidAppear:(BOOL)animated{
    [super viewDidAppear:animated];
    if (NSClassFromString(@"XCTestCase") != nil) {
        return;
    }
    //Register focus on text view
    if (self.postMode != postViewControllerModeDisplayOnly) {
        [self.postTextView becomeFirstResponder];
    }
}

-(void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self clearLegacyEditMenuIfNeeded];
    [NSUserDefaults.standardUserDefaults setObject:self.nameTextField.text forKey:kPostNameKey];
    [NSUserDefaults.standardUserDefaults setObject:self.emailTextField.text forKey:kPostEmailKey];
}

#pragma mark - Prepare for segue

- (void)showDraftSelector:(id)sender {
    if (![DraftManager isEnabled]) {
        return;
    }
    [self.postTextView resignFirstResponder];
    DraftSelectorTableViewController *selector = [[DraftSelectorTableViewController alloc] initWithStyle:UITableViewStyleGrouped];
    selector.delegate = self;
    [CIVSheet configure:selector];
    self.draftSelectorViewController = selector;
    __weak typeof(self) weakSelf = self;
    [self presentViewController:selector animated:YES completion:^{
        selector.presentationController.delegate = weakSelf;
    }];
}

- (void)renderContent {
    if (self.didLayout) {
        return;
    }
    self.view.backgroundColor = [CIVPalette canvas];
    postTextView.backgroundColor = [UIColor clearColor];
    postTextView.font = [CIVTypography body];
    postTextView.adjustsFontForContentSizeCategory = YES;
    postTextView.textColor = [CIVPalette ink];
    postTextView.text = self.prefilledString;

    // If is display only mode, show the content and then return.
    if (postMode == postViewControllerModeDisplayOnly) {
        assert(self.displayPostSender);
        if (self.displayPostSender) {
            [self updateNavigationTitle:self.displayPostSender.title ?: @"帖子" subtitle:nil];
            self.postTextView.text = self.displayPostSender.content;
            self.postTextView.editable = NO; // No editable.
            if (self.displayPostSender.imgData) {
                [[AppDelegate window] makeToast:nil
                                       duration:1.5
                                       position:@"top"
                                          image:nil];
                self.postImageView.image = [UIImage imageWithData:self.displayPostSender.imgData];
            }
            [self setInteractionEnabled:NO];
        }
        self.contextContainer.hidden = YES;
        self.forumChipRow.hidden = YES;
        self.titleTextField.hidden = YES;
        self.fieldsRow.hidden = YES;
        self.nameTextField.enabled = NO;
        self.emailTextField.enabled = NO;
        self.titleTextField.enabled = NO;
        self.statusChipScrollView.hidden = YES;
        self.reportTypeContainer.hidden = YES;
        self.reportExplanationLabel.hidden = YES;
        self.composerHintLabel.text = nil;
        [self updateCharacterCount];
        [self updateAttachmentChipAppearance];
        [self updateImageSlotAppearance];
        self.postButton.enabled = NO;
        self.didLayout = YES;
        return;
    }

    NSString *title = @"回复";
    NSString *content = @"";
    NSString *targetURLString;
    BOOL restoringSender = postSender != nil;

    if (postSender) {
        targetURLString = postSender.targetURL.absoluteString;
        content = postSender.content;
        if (postSender.forum) {
            self.forum = postSender.forum;
        }
        if (postSender.parentThread) {
            self.parentThread = postSender.parentThread;
        }
        self.titleTextField.text = postSender.title;
        self.nameTextField.text = postSender.name ?: @"";
        BOOL sage = [postSender.email caseInsensitiveCompare:@"sage"] == NSOrderedSame;
        self.sageEnabled = sage;
        self.emailTextField.text = sage ? @"" : (postSender.email ?: @"");
        [self updateSageControlAppearance];
        if (postSender.imgData.length) {
            BOOL savedWatermark = postSender.watermark;
            self.pickedImageFormat = postSender.imageFormat ?: [czzImageUploadPreparer formatForImageData:postSender.imgData];
            self.pickedImageData = postSender.imgData;
            postSender.watermark = savedWatermark;
        }
        switch (postSender.postMode) {
            case postSenderModeNew:
                title = @"发布新串";
                break;
            case postSenderModeReply:
                if (postSender.parentThread.ID > 0) {
                    title = [NSString stringWithFormat:@"回复 #%ld", (long)postSender.parentThread.ID];
                } else {
                    title = @"回复";
                }
                break;
            case postSenderModeUnknown:
            default:
                break;
        }
    } else {
        postSender = [czzPostSender new];
        postSender.forum = self.forum;
        switch (postMode) {
            case postViewControllerModeNew:
                title = @"发布新串";
                postSender.parentThread = nil;
                targetURLString = [[settingCentre create_new_post_url] stringByReplacingOccurrencesOfString:FORUM_NAME withString:self.forum.name];
                postSender.forum = self.forum;
                postSender.postMode = postSenderModeNew;
                break;
            case postViewControllerModeReply:
                if (self.replyToThread)
                {
                    title = [NSString stringWithFormat:@"回复 #%ld", (long)self.replyToThread.ID];
                    if (settingCentre.reply_post_placeholder.length) {
                        content = [NSString stringWithFormat:settingCentre.reply_post_placeholder, (long) self.replyToThread.ID];
                    } else {
                        content = [NSString stringWithFormat:@">>No.%ld\n\n", (long)self.replyToThread.ID];
                    }
                } else if (self.parentThread.ID > 0) {
                    title = [NSString stringWithFormat:@"回复 #%ld", (long)self.parentThread.ID];
                }
                postSender.parentThread = self.parentThread;
                postSender.postMode = postSenderModeReply;
                break;
                
            case postViewControllerModeReport: {
                title = @"举报";
                NSString *forumName = @"值班室";
                targetURLString = [[settingCentre create_new_post_url] stringByReplacingOccurrencesOfString:FORUM_NAME withString:forumName];
                // Select the admin forum from the downloaded forums.
                for (czzForum *tempForum in [czzForumManager sharedManager].forums) {
                    if ([tempForum.name isEqualToString:forumName]) {
                        postSender.forum = tempForum;
                        break;
                    }
                }
                postSender.postMode = postSenderModeNew;
                break;
            }
            case postViewControllerModeUnknown:
            default:
                title = @"发布新串";
                break;
        }
    }
    [self updateNavigationTitle:title subtitle:[self composerSubtitle]];
    if (content.length && (restoringSender || !postTextView.text.length)) {
        postTextView.text = content;
    }
    [self configureContextForMode];
    self.reportExplanationLabel.hidden = self.postMode != postViewControllerModeReport;
    [self configureComposerHintForMode];
    [self updateImageSlotAppearance];
    [self updateCharacterCount];
    self.didLayout = YES;
}

- (void)installAccessoryToolbar {
    UIToolbar *toolbar = [[UIToolbar alloc] initWithFrame:CGRectMake(0, 0, self.view.frame.size.width, 48)];
    toolbar.autoresizingMask = toolbar.autoresizingMask | UIViewAutoresizingFlexibleHeight;
    toolbar.barTintColor = [CIVPalette barBackground];
    toolbar.tintColor = [CIVPalette ink];

    UIBarButtonItem *(^flex)(void) = ^UIBarButtonItem *(void) {
        return [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
    };

    CIVToolbarButton *emojiControl = [[CIVToolbarButton alloc] initWithTitle:@"表情" systemImageName:@"face.smiling" target:self action:@selector(pickEmojiAction:)];
    CIVToolbarButton *imageControl = [[CIVToolbarButton alloc] initWithTitle:@"图片" systemImageName:@"photo" target:self action:@selector(pickImageAction:)];
    CIVToolbarButton *keyboardControl = [[CIVToolbarButton alloc] initWithTitle:@"收起" systemImageName:@"keyboard.chevron.compact.down" target:self action:@selector(keyboardAction:)];

    UIBarButtonItem *keyboardItem = [[UIBarButtonItem alloc] initWithCustomView:keyboardControl];
    self.keyboardBarButtonItem = keyboardItem;
    NSMutableArray<UIBarButtonItem *> *items = [NSMutableArray arrayWithArray:@[
        flex(),
        [[UIBarButtonItem alloc] initWithCustomView:emojiControl],
        flex(),
        [[UIBarButtonItem alloc] initWithCustomView:imageControl]
    ]];
    if ([DraftManager isEnabled]) {
        CIVToolbarButton *draftControl = [[CIVToolbarButton alloc] initWithTitle:@"草稿" systemImageName:@"doc.text" target:self action:@selector(showDraftSelector:)];
        [items addObject:flex()];
        [items addObject:[[UIBarButtonItem alloc] initWithCustomView:draftControl]];
    }
    [items addObjectsFromArray:@[flex(), keyboardItem, flex()]];
    toolbar.items = items;
    self.postTextView.inputAccessoryView = toolbar;
}

- (void)updateSageControlAppearance {
    if (!self.sageControl) {
        return;
    }
    [self.sageControl setTitle:self.sageEnabled ? @"SAGE 已开启" : @"SAGE" forState:UIControlStateNormal];
    if ([self.sageControl isKindOfClass:[CIVComposerPillButton class]]) {
        [(CIVComposerPillButton *)self.sageControl applyFilledAccentState:self.sageEnabled];
    } else {
        [self.sageControl setTitleColor:self.sageEnabled ? [CIVPalette accentOn] : [CIVPalette secondaryInk] forState:UIControlStateNormal];
        self.sageControl.backgroundColor = self.sageEnabled ? [CIVPalette accent] : [CIVPalette surface];
    }
    self.sageControl.selected = self.sageEnabled;
    NSString *placeholder = self.sageEnabled ? @"SAGE" : @"电邮（选填）";
    self.emailTextField.attributedPlaceholder = [[NSAttributedString alloc] initWithString:placeholder
                                                                                attributes:@{
        NSForegroundColorAttributeName: [CIVPalette tertiaryInk],
        NSFontAttributeName: [CIVTypography body]
    }];
    self.emailTextField.accessibilityHint = self.sageEnabled ? @"提交时邮箱发送 sage" : nil;
    self.sageControl.accessibilityLabel = self.sageEnabled
        ? @"SAGE 已开启，提交时邮箱发送 sage"
        : @"SAGE 未开启";
}

- (void)installStatusChipRow {
    UIStackView *row = [[UIStackView alloc] init];
    row.translatesAutoresizingMaskIntoConstraints = NO;
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 8;
    self.statusChipRow = row;

    CIVComposerPillButton *forumChip = [[CIVComposerPillButton alloc] initWithTitle:@""];
    forumChip.userInteractionEnabled = NO;
    forumChip.accessibilityTraits = UIAccessibilityTraitStaticText;
    forumChip.accessibilityIdentifier = @"composer.status.forum";
    self.forumStatusChip = forumChip;
    [row addArrangedSubview:forumChip];

    CIVComposerPillButton *sageChip = [[CIVComposerPillButton alloc] initWithTitle:@"SAGE"];
    sageChip.accessibilityIdentifier = @"composer.status.sage";
    [sageChip addTarget:self action:@selector(toggleSageAction:) forControlEvents:UIControlEventTouchUpInside];
    self.sageControl = sageChip;
    [row addArrangedSubview:sageChip];

    CIVComposerPillButton *diceChip = [[CIVComposerPillButton alloc] initWithTitle:@"骰子"];
    diceChip.accessibilityIdentifier = @"composer.status.dice";
    diceChip.accessibilityLabel = @"插入骰子 [0,9]";
    [diceChip addTarget:self action:@selector(insertDiceAction:) forControlEvents:UIControlEventTouchUpInside];
    [diceChip.widthAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    [row addArrangedSubview:diceChip];

    CIVCardView *attachmentChip = [[CIVCardView alloc] initWithCornerRadius:22];
    attachmentChip.backgroundColor = [CIVPalette surface2];
    attachmentChip.hidden = YES;
    attachmentChip.accessibilityIdentifier = @"composer.status.attachment";
    self.attachmentChip = attachmentChip;

    UIImageView *thumbnail = [[UIImageView alloc] init];
    thumbnail.translatesAutoresizingMaskIntoConstraints = NO;
    thumbnail.contentMode = UIViewContentModeScaleAspectFill;
    thumbnail.clipsToBounds = YES;
    thumbnail.layer.cornerRadius = 6;
    thumbnail.layer.cornerCurve = kCACornerCurveContinuous;
    thumbnail.backgroundColor = [CIVPalette surface2];
    self.attachmentThumbnailView = thumbnail;
    [attachmentChip addSubview:thumbnail];

    UILabel *label = [[UILabel alloc] init];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.font = [CIVTypography smallButton];
    label.adjustsFontForContentSizeCategory = YES;
    label.textColor = [CIVPalette ink];
    label.numberOfLines = 1;
    label.text = @"图片 1";
    [label setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    self.attachmentChipLabel = label;
    [attachmentChip addSubview:label];

    UIButton *removeButton = [UIButton buttonWithType:UIButtonTypeSystem];
    removeButton.translatesAutoresizingMaskIntoConstraints = NO;
    [removeButton setImage:[CIVIcon imageWithSystemName:@"xmark" pointSize:12 weight:UIImageSymbolWeightSemibold] forState:UIControlStateNormal];
    removeButton.tintColor = [CIVPalette secondaryInk];
    removeButton.accessibilityLabel = @"移除图片";
    removeButton.accessibilityIdentifier = @"composer.status.attachment.remove";
    [removeButton addTarget:self action:@selector(removeImageAction:) forControlEvents:UIControlEventTouchUpInside];
    self.attachmentRemoveButton = removeButton;
    [attachmentChip addSubview:removeButton];

    [NSLayoutConstraint activateConstraints:@[
        [attachmentChip.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        [thumbnail.leadingAnchor constraintEqualToAnchor:attachmentChip.leadingAnchor constant:6],
        [thumbnail.centerYAnchor constraintEqualToAnchor:attachmentChip.centerYAnchor],
        [thumbnail.widthAnchor constraintEqualToConstant:32],
        [thumbnail.heightAnchor constraintEqualToConstant:32],
        [label.leadingAnchor constraintEqualToAnchor:thumbnail.trailingAnchor constant:6],
        [label.centerYAnchor constraintEqualToAnchor:attachmentChip.centerYAnchor],
        [label.trailingAnchor constraintEqualToAnchor:removeButton.leadingAnchor constant:-2],
        [removeButton.trailingAnchor constraintEqualToAnchor:attachmentChip.trailingAnchor constant:-2],
        [removeButton.topAnchor constraintEqualToAnchor:attachmentChip.topAnchor],
        [removeButton.bottomAnchor constraintEqualToAnchor:attachmentChip.bottomAnchor],
        [removeButton.widthAnchor constraintEqualToConstant:44],
        [removeButton.heightAnchor constraintEqualToConstant:44]
    ]];
    [row addArrangedSubview:attachmentChip];

    UIScrollView *scrollView = [[UIScrollView alloc] init];
    scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    scrollView.showsHorizontalScrollIndicator = NO;
    scrollView.alwaysBounceHorizontal = NO;
    [scrollView addSubview:row];
    self.statusChipScrollView = scrollView;
    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.trailingAnchor],
        [scrollView.heightAnchor constraintEqualToAnchor:row.heightAnchor]
    ]];
    scrollView.hidden = YES;
    [self updateSageControlAppearance];
    [self updateAttachmentChipAppearance];
}

- (void)configureStatusChipRowForForumName:(NSString *)forumName {
    [self.forumStatusChip setTitle:forumName forState:UIControlStateNormal];
    self.forumStatusChip.accessibilityLabel = forumName;
    BOOL visible = self.postMode == postViewControllerModeNew || self.postMode == postViewControllerModeReply;
    self.statusChipScrollView.hidden = !visible;
    [self updateAttachmentChipAppearance];
}

- (void)updateAttachmentChipAppearance {
    BOOL hasImage = self.postImageView.image != nil;
    BOOL visible = hasImage
        && !self.statusChipScrollView.hidden
        && self.postMode != postViewControllerModeDisplayOnly
        && self.postMode != postViewControllerModeReport;
    self.attachmentChip.hidden = !visible;
    self.attachmentThumbnailView.image = hasImage ? self.postImageView.image : nil;
    self.attachmentChipLabel.text = hasImage ? @"图片 1" : nil;
}

- (void)ensureStatusChipRowVisible {
    if (self.statusChipScrollView.hidden) {
        return;
    }
    // Only run in response to keyboard/image transitions; never during typing
    // or ordinary layout, so a manual scroll position is preserved.
    [self.view layoutIfNeeded];
    UIScrollView *scrollView = self.contentScrollView;
    CGRect statusRect = [self.statusChipRow convertRect:self.statusChipRow.bounds toView:scrollView];
    CGFloat visibleHeight = CGRectGetHeight(scrollView.bounds);
    CGFloat topInset = scrollView.adjustedContentInset.top;
    CGFloat minimumOffset = -topInset;
    CGFloat neededBottom = CGRectGetMaxY(statusRect) + 12;
    CGFloat targetOffset = neededBottom <= visibleHeight - topInset
        ? minimumOffset
        : neededBottom - visibleHeight;
    CGFloat maxOffset = MAX(minimumOffset, scrollView.contentSize.height - visibleHeight + scrollView.adjustedContentInset.bottom);
    targetOffset = MIN(MAX(targetOffset, minimumOffset), maxOffset);
    if (fabs(scrollView.contentOffset.y - targetOffset) > 0.5) {
        scrollView.contentOffset = CGPointMake(0, targetOffset);
    }
}

- (void)scheduleStatusChipRowVisibilityAdjustment {
    if (!self.keyboardVisible || self.statusChipRowAdjustmentScheduled) {
        return;
    }
    self.statusChipRowAdjustmentScheduled = YES;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        czzPostViewController *strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        strongSelf.statusChipRowAdjustmentScheduled = NO;
        if (!strongSelf.keyboardVisible) {
            return;
        }
        [strongSelf ensureStatusChipRowVisible];
    });
}

- (void)configureLegacyEditMenuIfNeeded {
    if (@available(iOS 16.0, *)) {
        return;
    }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    UIMenuItem *spoilerItem = [[UIMenuItem alloc] initWithTitle:@"剧透" action:@selector(insertSpoilerAction:)];
    [UIMenuController sharedMenuController].menuItems = @[spoilerItem];
    [[UIMenuController sharedMenuController] update];
#pragma clang diagnostic pop
}

- (void)clearLegacyEditMenuIfNeeded {
    if (@available(iOS 16.0, *)) {
        return;
    }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    [UIMenuController sharedMenuController].menuItems = @[];
    [[UIMenuController sharedMenuController] update];
#pragma clang diagnostic pop
}

- (void)setInteractionEnabled:(BOOL)enabled {
    UIToolbar *toolbar = (UIToolbar *)self.postTextView.inputAccessoryView;
    for (UIBarButtonItem *item in toolbar.items) {
        item.enabled = enabled;
        if ([item.customView isKindOfClass:[UIButton class]]) {
            ((UIButton *)item.customView).enabled = enabled;
        }
        item.customView.alpha = enabled ? 1 : 0.4;
    }
    self.characterCountLabel.alpha = enabled ? 1 : 0.4;
}

- (void)configureContextForMode {
    czzForum *forum = [self resolvedForum];
    NSString *forumName = forum.name.length ? forum.name : @"未选择板块";
    // The report composer focuses on the reported target and report type; the
    // reusable name/email fields stay for new threads and replies.
    self.titleTextField.hidden = postMode != postViewControllerModeNew;
    self.fieldsRow.hidden = postMode == postViewControllerModeReport || postMode == postViewControllerModeDisplayOnly;
    [self configureStatusChipRowForForumName:forumName];
    if (postMode == postViewControllerModeNew) {
        self.contextContainer.hidden = YES;
        self.forumChipRow.hidden = NO;
        self.reportTypeContainer.hidden = YES;
        for (UIView *view in self.forumChipRow.arrangedSubviews) {
            [view removeFromSuperview];
        }
        CIVBadgeLabel *forumBadge = [CIVBadgeLabel softBadgeWithText:forumName];
        [self.forumChipRow addArrangedSubview:forumBadge];
        NSString *draftBadgeText = [DraftManager isEnabled] ? @"草稿仅保存在本机" : @"草稿已关闭";
        CIVBadgeLabel *draftBadge = [CIVBadgeLabel neutralBadgeWithText:draftBadgeText];
        [self.forumChipRow addArrangedSubview:draftBadge];
        UIView *spacer = [[UIView alloc] init];
        [self.forumChipRow addArrangedSubview:spacer];
        return;
    }
    self.forumChipRow.hidden = YES;
    if (postMode == postViewControllerModeReport) {
        self.contextContainer.hidden = NO;
        self.contextIconView.image = [CIVIcon imageWithSystemName:@"flag.fill" pointSize:18 weight:UIImageSymbolWeightMedium];
        NSInteger reportedID = self.blacklistEntity.threadID;
        self.contextTitleLabel.text = reportedID > 0 ? [NSString stringWithFormat:@"举报 No.%ld", (long)reportedID] : @"举报内容";
        NSString *subtitle = forumName;
        if (reportedID > 0 && self.parentThread.ID == reportedID && self.parentThread.UID.length) {
            subtitle = [NSString stringWithFormat:@"%@ · %@", forumName, self.parentThread.UID];
        }
        self.contextSubtitleLabel.text = subtitle;
        self.contextCloseButton.hidden = YES;
        self.reportTypeContainer.hidden = NO;
        if (self.postTextView.text.length) {
            [self applySelectedReportTypeToText];
        }
        return;
    }
    if (postMode == postViewControllerModeReply) {
        self.contextContainer.hidden = NO;
        self.contextIconView.image = [CIVIcon imageWithSystemName:@"arrowshape.turn.up.left.fill" pointSize:18 weight:UIImageSymbolWeightMedium];
        czzThread *target = self.replyToThread ?: self.parentThread;
        NSString *targetUID = target.UID.length ? target.UID : @"匿名";
        self.contextTitleLabel.text = target ? [NSString stringWithFormat:@"回复 No.%ld · %@", (long)target.ID, targetUID] : @"回复";
        self.contextSubtitleLabel.text = forumName;
        self.contextCloseButton.hidden = NO;
        self.reportTypeContainer.hidden = YES;
        return;
    }
    self.contextContainer.hidden = YES;
    self.reportTypeContainer.hidden = YES;
}

- (void)configureComposerHintForMode {
    NSString *placeholder = @"";
    switch (self.postMode) {
        case postViewControllerModeReport:
            self.composerHintLabel.text = @"举报会发送到值班室，请尽量写明具体问题。";
            placeholder = @"请描述举报理由…";
            break;
        case postViewControllerModeNew:
            self.composerHintLabel.text = @"支持引用串号、插入 1 张图片与表情";
            placeholder = @"写点什么吧…";
            break;
        case postViewControllerModeReply:
            self.composerHintLabel.text = @"支持引用串号、插入图片与表情";
            placeholder = @"输入回复内容…";
            break;
        default:
            self.composerHintLabel.text = nil;
            break;
    }
    self.composerPlaceholderLabel.text = placeholder;
    [self updateCharacterCount];
}

#pragma mark - Navigation title

- (void)installNavigationTitleView {
    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.font = [CIVTypography navTitle];
    titleLabel.adjustsFontForContentSizeCategory = YES;
    titleLabel.textColor = [CIVPalette ink];
    titleLabel.textAlignment = NSTextAlignmentCenter;
    titleLabel.numberOfLines = 1;
    self.postTitleLabel = titleLabel;

    UILabel *subtitleLabel = [[UILabel alloc] init];
    subtitleLabel.font = [CIVTypography caption];
    subtitleLabel.adjustsFontForContentSizeCategory = YES;
    subtitleLabel.textColor = [CIVPalette secondaryInk];
    subtitleLabel.textAlignment = NSTextAlignmentCenter;
    subtitleLabel.numberOfLines = 1;
    self.postSubtitleLabel = subtitleLabel;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[titleLabel, subtitleLabel]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 0;
    self.navigationItem.titleView = stack;
}

- (void)updateNavigationTitle:(NSString *)title subtitle:(NSString *)subtitle {
    self.title = title;
    self.postTitleLabel.text = title;
    self.postSubtitleLabel.text = subtitle;
    self.postSubtitleLabel.hidden = subtitle.length == 0;
}

- (czzForum *)resolvedForum {
    if (self.forum.name.length) {
        return self.forum;
    }
    if (self.postSender.forum.name.length) {
        return self.postSender.forum;
    }
    czzThread *thread = self.parentThread ?: self.replyToThread;
    if (thread.fid > 0) {
        for (czzForum *candidate in [czzForumManager sharedManager].forums) {
            if (candidate.forumID == thread.fid) {
                return candidate;
            }
        }
    }
    return self.forum;
}

- (NSString *)composerSubtitle {
    NSString *forumName = [self resolvedForum].name;
    if (self.postMode == postViewControllerModeReport) {
        NSInteger reportedID = self.blacklistEntity.threadID;
        if (reportedID <= 0 && self.parentThread) {
            reportedID = self.parentThread.ID;
        }
        if (reportedID > 0) {
            return forumName.length
                ? [NSString stringWithFormat:@"%@ · No.%ld", forumName, (long)reportedID]
                : [NSString stringWithFormat:@"No.%ld", (long)reportedID];
        }
    }
    return forumName.length ? forumName : nil;
}

- (void)updateImageSlotAppearance {
    BOOL hasImage = self.postImageView.image != nil;
    BOOL displayOnly = self.postMode == postViewControllerModeDisplayOnly;
    BOOL usesStatusChipRow = self.postMode == postViewControllerModeNew || self.postMode == postViewControllerModeReply;
    BOOL hideEmptySlotForKeyboard = self.keyboardVisible && !hasImage &&
        (self.postMode == postViewControllerModeReply || self.postMode == postViewControllerModeReport);
    // New-thread and reply composers represent attached images with the status
    // chip row, so the legacy preview block must stay hidden and reserve no
    // layout space there. Display-only and report composers have no status chip
    // row, so they keep showing attached images in this slot.
    BOOL hideSlotForStatusChip = hasImage && usesStatusChipRow;
    self.imageSlotContainer.hidden = (displayOnly && !hasImage) || hideEmptySlotForKeyboard || hideSlotForStatusChip;
    self.previewWrapper.hidden = !hasImage || usesStatusChipRow;
    self.removeImageButton.hidden = !hasImage || displayOnly || usesStatusChipRow;
    self.addImageButton.hidden = hasImage || displayOnly;
    self.imageTitleLabel.hidden = !hasImage || usesStatusChipRow;
    if (displayOnly) {
        self.imageTitleLabel.text = hasImage ? @"附件图片" : nil;
        self.imageSubtitleLabel.hidden = YES;
    } else if (usesStatusChipRow) {
        self.imageTitleLabel.text = nil;
        self.imageSubtitleLabel.text = hasImage ? nil : @"仅支持 1 张图片";
        self.imageSubtitleLabel.hidden = hasImage;
    } else if (hasImage) {
        self.imageTitleLabel.text = @"已添加 1 张图片";
        self.imageSubtitleLabel.text = @"仅支持 1 张；点按工具栏图片按钮可更换，点 × 可移除。";
        self.imageSubtitleLabel.hidden = NO;
    } else {
        self.imageTitleLabel.text = nil;
        self.imageSubtitleLabel.text = @"仅支持 1 张图片";
        self.imageSubtitleLabel.hidden = NO;
    }
    [self updateAttachmentChipAppearance];
}

- (void)updateCharacterCount {
    NSUInteger length = self.postTextView.text.length;
    self.characterCountLabel.text = [NSString stringWithFormat:@"%lu / %lu",
                                     (unsigned long)length,
                                     (unsigned long)kCzzMaxPostContentLength];
    self.characterCountLabel.textColor = length >= kCzzMaxPostContentLength
        ? [CIVPalette danger]
        : [CIVPalette tertiaryInk];
    self.composerPlaceholderLabel.hidden = length > 0 || self.postMode == postViewControllerModeDisplayOnly;
}

- (void)showContentLimitBanner {
    [czzBannerNotificationUtil displayMessage:[NSString stringWithFormat:@"最多输入 %lu 个字符",
                                               (unsigned long)kCzzMaxPostContentLength]
                                     position:BannerNotificationPositionTop];
}

- (NSString *)limitedComposerText:(NSString *)text {
    if (text.length <= kCzzMaxPostContentLength) {
        return text ?: @"";
    }
    NSRange lastCharacter = [text rangeOfComposedCharacterSequenceAtIndex:kCzzMaxPostContentLength - 1];
    NSUInteger cut = NSMaxRange(lastCharacter) > kCzzMaxPostContentLength
        ? lastCharacter.location
        : kCzzMaxPostContentLength;
    return [text substringToIndex:cut];
}

- (void)clearReplyContext:(id)sender {
    self.replyToThread = nil;
    NSString *text = self.postTextView.text ?: @"";
    NSArray<NSString *> *lines = [text componentsSeparatedByString:@"\n"];
    NSMutableArray<NSString *> *kept = [NSMutableArray new];
    for (NSString *line in lines) {
        if (![line hasPrefix:@">>No."]) {
            [kept addObject:line];
        }
    }
    self.postTextView.text = [kept componentsJoinedByString:@"\n"];
    self.contextContainer.hidden = YES;
    self.composerHintLabel.text = @"已移除回复对象，可直接作为普通回复发送。";
    [self updateCharacterCount];
}

- (void)reportTypeSelected:(CIVButton *)sender {
    NSString *title = [sender titleForState:UIControlStateNormal];
    if (!title.length) {
        return;
    }
    self.selectedReportType = title;
    for (CIVButton *button in self.reportTypeButtons) {
        [button setSoftAccentAppearance:button == sender];
    }
    [self applySelectedReportTypeToText];
}

- (void)applySelectedReportTypeToText {
    if (!self.selectedReportType.length) {
        return;
    }
    NSString *text = self.postTextView.text ?: @"";
    NSArray<NSString *> *lines = [text componentsSeparatedByString:@"\n"];
    NSMutableArray<NSString *> *kept = [NSMutableArray new];
    for (NSString *line in lines) {
        if (![line hasPrefix:@"举报类型："]) {
            [kept addObject:line];
        }
    }
    NSString *prefix = [NSString stringWithFormat:@"举报类型：%@", self.selectedReportType];
    NSString *remainder = [kept componentsJoinedByString:@"\n"];
    NSString *updated = remainder.length ? [NSString stringWithFormat:@"%@\n%@", prefix, remainder] : prefix;
    if (updated.length > kCzzMaxPostContentLength) {
        [self showContentLimitBanner];
        updated = [self limitedComposerText:updated];
    }
    self.postTextView.text = updated;
    [self updateCharacterCount];
}

#pragma mark - UI actions.

- (void)keyboardAction:(id)sender {
    [self.draftSelectorViewController dismissViewControllerAnimated:NO completion:nil];
    if ([self.postTextView isFirstResponder]) {
        [self.postTextView resignFirstResponder];
    } else {
        [self.postTextView becomeFirstResponder];
    }
}

- (void)postAction:(id)sender {
    [self.draftSelectorViewController dismissViewControllerAnimated:NO completion:nil];
    if (self.postTextView.text.length > kCzzMaxPostContentLength) {
        [self showContentLimitBanner];
        return;
    }
    [self preparePostSenderForSubmission];
    if (postSender.content.length != 0 || postSender.imgData != nil) {
        // Let post sender manager handles the post sender in the background.
        [PostSenderManager firePostSender:postSender];
        [postTextView resignFirstResponder];
        [postButton setEnabled:NO];
        [self dismissWithCompletionHandler:^{
            [czzBannerNotificationUtil displayMessage:@"正在发送..."
                                             position:BannerNotificationPositionTop];
        }];
        // Reports are posted only as a normal thread in 值班室; the legacy
        // blacklist reporting server path has been retired.
        
        // Google Analytic integration.
        NSString *label = @"Post Text";
        // Chunk the text.
        if (self.postSender.imgData) {
            label = @"Post Image";
        }
    } else {
        [czzBannerNotificationUtil displayMessage:@"请检查内容" position:BannerNotificationPositionTop];
    }
}

- (void)preparePostSenderForSubmission {
    if (!postSender) {
        return;
    }
    postSender.content = postTextView.text;
    postSender.title = self.postMode == postViewControllerModeNew ? self.titleTextField.text : nil;
    postSender.name = self.nameTextField.text.length > 0 ? self.nameTextField.text : nil;
    if (self.sageEnabled) {
        postSender.email = @"sage";
    } else {
        postSender.email = self.emailTextField.text.length > 0 ? self.emailTextField.text : nil;
    }
}

- (void)pickImageAction:(id)sender {
    [self.draftSelectorViewController dismissViewControllerAnimated:NO completion:nil];
    [self.postTextView resignFirstResponder];
    UIImagePickerController *mediaUI = [[UIImagePickerController alloc] init];
    mediaUI.sourceType = UIImagePickerControllerSourceTypePhotoLibrary;
    mediaUI.allowsEditing = NO;
    mediaUI.delegate = self;
    [self presentViewController:mediaUI animated:YES completion:nil];
}

-(void)pickEmojiAction:(id)sender{
    [postTextView resignFirstResponder];
    self.emojiViewController = [czzEmojiCollectionViewController new];
    self.emojiViewController.delegate = self;
    [CIVSheet configure:self.emojiViewController];
    czzEmojiCollectionViewController *emojiController = self.emojiViewController;
    __weak typeof(self) weakSelf = self;
    [self presentViewController:emojiController animated:true completion:^{
        emojiController.presentationController.delegate = weakSelf;
    }];
}

- (void)insertTextAtCurrentSelection:(NSString *)text cursorOffset:(NSInteger)cursorOffset {
    if (!text.length) {
        return;
    }
    NSString *currentText = self.postTextView.text ?: @"";
    UITextRange *selection = self.postTextView.selectedTextRange;
    if (!selection) {
        NSString *proposed = [currentText stringByAppendingString:text];
        if (proposed.length > kCzzMaxPostContentLength) {
            [self showContentLimitBanner];
            return;
        }
        NSInteger startOffset = currentText.length;
        self.postTextView.text = proposed;
        NSInteger cursor = startOffset + cursorOffset;
        UITextPosition *position = [self.postTextView positionFromPosition:self.postTextView.beginningOfDocument offset:cursor];
        if (position) {
            self.postTextView.selectedTextRange = [self.postTextView textRangeFromPosition:position toPosition:position];
        }
        [self updateCharacterCount];
        return;
    }
    NSInteger startOffset = [self.postTextView offsetFromPosition:self.postTextView.beginningOfDocument
                                                      toPosition:selection.start];
    NSInteger selectedLength = [self.postTextView offsetFromPosition:selection.start toPosition:selection.end];
    NSString *proposed = [currentText stringByReplacingCharactersInRange:NSMakeRange((NSUInteger)startOffset, (NSUInteger)selectedLength)
                                                              withString:text];
    if (proposed.length > kCzzMaxPostContentLength) {
        [self showContentLimitBanner];
        return;
    }
    [self.postTextView replaceRange:selection withText:text];
    NSInteger cursor = startOffset + cursorOffset;
    UITextPosition *position = [self.postTextView positionFromPosition:self.postTextView.beginningOfDocument offset:cursor];
    if (position) {
        self.postTextView.selectedTextRange = [self.postTextView textRangeFromPosition:position toPosition:position];
    }
    [self updateCharacterCount];
}

- (IBAction)insertSpoilerAction:(id)sender {
    UITextRange *selection = self.postTextView.selectedTextRange;
    NSString *selectedText = selection ? [self.postTextView textInRange:selection] : @"";
    NSString *wrapped = [NSString stringWithFormat:@"[h]%@[/h]", selectedText ?: @""];
    NSInteger cursorOffset = selectedText.length ? wrapped.length : 3;
    [self insertTextAtCurrentSelection:wrapped cursorOffset:cursorOffset];
    [self.postTextView becomeFirstResponder];
}

- (IBAction)insertDiceAction:(id)sender {
    [self insertTextAtCurrentSelection:@"[0,9]" cursorOffset:5];
}

- (IBAction)toggleSageAction:(id)sender {
    self.sageEnabled = !self.sageEnabled;
    [self updateSageControlAppearance];
}

- (IBAction)cancelAction:(id)sender {
  if ((postTextView.text.length || postSender.imgData) &&
      postMode != postViewControllerModeDisplayOnly) {
    [self.postTextView resignFirstResponder];
    UIAlertController *actionSheet = [UIAlertController alertControllerWithTitle:@"确定要中断发送文章？"
                                                                         message:nil
                                                                  preferredStyle:UIAlertControllerStyleActionSheet];
    [actionSheet addAction:[UIAlertAction actionWithTitle:@"中断"
                                                    style:UIAlertActionStyleDestructive
                                                  handler:^(UIAlertAction *action) {
                                                      [self dismissWithCompletionHandler:nil];
                                                  }]];
    BOOL hasText = self.postTextView.text.length > 0;
    if ([DraftManager isEnabled] && hasText) {
        NSString *saveTitle = (self.titleTextField.text.length || postSender.imgData) ? @"中断并保存文字草稿" : @"中断并保存草稿";
        [actionSheet addAction:[UIAlertAction actionWithTitle:saveTitle
                                                        style:UIAlertActionStyleDefault
                                                      handler:^(UIAlertAction *action) {
                                                          [DraftManager save:self.postTextView.text];
                                                          [self dismissWithCompletionHandler:nil];
                                                      }]];
    }
    [actionSheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    actionSheet.popoverPresentationController.sourceView = self.view;
    actionSheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds),
                                                                     CGRectGetMidY(self.view.bounds), 1, 1);
    [self presentViewController:actionSheet animated:YES completion:nil];
  } else
    [self dismissWithCompletionHandler:nil];
}

- (void)textViewDidChange:(UITextView *)textView {
    [self.draftSelectorViewController dismissViewControllerAnimated:NO completion:nil];
    [self updateCharacterCount];
}

- (BOOL)textView:(UITextView *)textView shouldChangeTextInRange:(NSRange)range replacementText:(NSString *)text {
    if (textView != self.postTextView) {
        return YES;
    }
    NSString *currentText = textView.text ?: @"";
    NSString *proposed = [currentText stringByReplacingCharactersInRange:range
                                                               withString:text ?: @""];
    if (proposed.length <= kCzzMaxPostContentLength) {
        return YES;
    }
    if (text.length > 1) {
        [self showContentLimitBanner];
    }
    [self updateCharacterCount];
    return NO;
}

- (void)textViewDidBeginEditing:(UITextView *)textView {
    [self configureLegacyEditMenuIfNeeded];
}

- (void)textViewDidEndEditing:(UITextView *)textView {
    [self clearLegacyEditMenuIfNeeded];
}

- (void)textViewDidChangeSelection:(UITextView *)textView {
    if (@available(iOS 16.0, *)) {
        return;
    }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    [[UIMenuController sharedMenuController] update];
#pragma clang diagnostic pop
}

static BOOL CIVEditMenuElementMatches(UIMenuElement *element, NSArray<NSString *> *titles, NSString *identifierSuffix) {
    if (![element isKindOfClass:[UIAction class]]) {
        return NO;
    }
    UIAction *action = (UIAction *)element;
    if (action.title.length > 0) {
        for (NSString *title in titles) {
            if ([action.title caseInsensitiveCompare:title] == NSOrderedSame) {
                return YES;
            }
        }
    }
    if (identifierSuffix.length > 0 && action.identifier.length > 0) {
        NSString *identifier = action.identifier.lowercaseString;
        NSString *suffix = identifierSuffix.lowercaseString;
        if ([identifier isEqualToString:suffix]
            || [identifier hasSuffix:[@"." stringByAppendingString:suffix]]
            || [identifier hasSuffix:[@"-" stringByAppendingString:suffix]]) {
            return YES;
        }
    }
    return NO;
}

static BOOL CIVEditMenuElementIsPaste(UIMenuElement *element) {
    if ([element isKindOfClass:[UIAction class]] &&
        [((UIAction *)element).identifier isEqualToString:UIActionPaste]) {
        return YES;
    }
    return CIVEditMenuElementMatches(element, @[@"粘贴", @"粘貼", @"貼上", @"Paste"], @"paste");
}

static BOOL CIVEditMenuElementIsCopy(UIMenuElement *element) {
    return CIVEditMenuElementMatches(element, @[@"复制", @"拷贝", @"複製", @"拷貝", @"Copy"], @"copy");
}

/// Inserts an element immediately after the first matching action, looking inside
/// nested UIMenu groups as well. Returns nil when no action matches.
static NSArray<UIMenuElement *> *CIVEditMenuInsertingAfterMatchingElement(NSArray<UIMenuElement *> *elements,
                                                                          UIMenuElement *elementToInsert,
                                                                          BOOL (^matches)(UIMenuElement *)) {
    NSUInteger count = elements.count;
    for (NSUInteger index = 0; index < count; index++) {
        if (matches(elements[index])) {
            NSMutableArray<UIMenuElement *> *updated = [elements mutableCopy];
            [updated insertObject:elementToInsert atIndex:index + 1];
            return updated;
        }
    }
    for (NSUInteger index = 0; index < count; index++) {
        UIMenuElement *element = elements[index];
        if (![element isKindOfClass:[UIMenu class]]) {
            continue;
        }
        UIMenu *menu = (UIMenu *)element;
        NSArray<UIMenuElement *> *updatedChildren =
            CIVEditMenuInsertingAfterMatchingElement(menu.children, elementToInsert, matches);
        if (updatedChildren) {
            NSMutableArray<UIMenuElement *> *updated = [elements mutableCopy];
            updated[index] = [UIMenu menuWithTitle:menu.title
                                             image:menu.image
                                        identifier:menu.identifier
                                           options:menu.options
                                          children:updatedChildren];
            return updated;
        }
    }
    return nil;
}

- (UIMenu *)spoilerEditMenuWithSuggestedActions:(NSArray<UIMenuElement *> *)suggestedActions {
    if (!self.postTextView.editable || self.postMode == postViewControllerModeDisplayOnly) {
        return nil;
    }
    __weak typeof(self) weakSelf = self;
    UIAction *spoilerAction = [UIAction actionWithTitle:@"剧透"
                                                  image:[CIVIcon imageWithSystemName:@"eye.slash" pointSize:15 weight:UIImageSymbolWeightMedium]
                                             identifier:nil
                                                handler:^(__kindof UIAction * _Nonnull action) {
        [weakSelf insertSpoilerAction:action];
    }];
    NSArray<UIMenuElement *> *baseActions = suggestedActions ?: @[];
    NSArray<UIMenuElement *> *children =
        CIVEditMenuInsertingAfterMatchingElement(baseActions, spoilerAction, ^BOOL(UIMenuElement *element) {
            return CIVEditMenuElementIsPaste(element);
        });
    if (!children) {
        children = CIVEditMenuInsertingAfterMatchingElement(baseActions, spoilerAction, ^BOOL(UIMenuElement *element) {
            return CIVEditMenuElementIsCopy(element);
        });
    }
    if (!children) {
        NSMutableArray<UIMenuElement *> *fallback = [baseActions mutableCopy];
        [fallback insertObject:spoilerAction atIndex:0];
        children = fallback;
    }
    return [UIMenu menuWithTitle:@"" children:children];
}

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
- (UIMenu *)textView:(UITextView *)textView editMenuForTextInRange:(NSRange)range suggestedActions:(NSArray<UIMenuElement *> *)suggestedActions API_AVAILABLE(ios(16.0)) {
    return [self spoilerEditMenuWithSuggestedActions:suggestedActions];
}
#pragma clang diagnostic pop

-(void)resetContent{
    postTextView.text = @"";
    self.pickedImageData = nil;
    self.pickedImageFormat = nil;
    if (postSender) {
        [postSender setImgData:nil format:nil];
    }
    [self updateCharacterCount];
    [self updateImageSlotAppearance];
    [czzBannerNotificationUtil displayMessage:@"内容和图片已清空"
                                     position:BannerNotificationPositionTop];
}

- (void)dismissWithCompletionHandler:(void(^)(void))completionHandler {
    [self.draftSelectorViewController dismissViewControllerAnimated:NO completion:nil];
    BOOL isModalView = [self isModal];
    if (self.navigationController.viewControllers.count > 1) {
        [CATransaction begin];
        [CATransaction setCompletionBlock:^{
            if (completionHandler) {
                completionHandler();
            }
        }];
        
        [self.navigationController popViewControllerAnimated:YES];
        [CATransaction commit];
        
    } else if (isModalView) {
        [self.navigationController dismissViewControllerAnimated:YES completion:^{
            if (completionHandler) {
                completionHandler();
            }
        }];
    }
}

#pragma mark - UITextFieldDelegate
- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    if (textField == self.titleTextField) {
        [self.nameTextField becomeFirstResponder];
    } else if (textField == self.nameTextField) {
        [self.emailTextField becomeFirstResponder];
    } else if (textField == self.emailTextField) {
        [self.postTextView becomeFirstResponder];
    }
    return NO;
}

#pragma mark - DraftSelectorTableViewControllerDelegate

- (void)draftSelector:(DraftSelectorTableViewController *)viewController selectedContent:(NSString *)selectedContent {
  if (selectedContent.length) {
      NSString *limitedContent = [self limitedComposerText:selectedContent];
      if (limitedContent.length < selectedContent.length) {
          [self showContentLimitBanner];
      }
      self.postTextView.text = limitedContent;
      [self updateCharacterCount];
      [DraftManager delete:selectedContent];
      UITextPosition *end = self.postTextView.endOfDocument;
      if (end) {
          self.postTextView.selectedTextRange = [self.postTextView textRangeFromPosition:end toPosition:end];
      }
  }
  [viewController dismissViewControllerAnimated:YES completion:^{
      [self.postTextView becomeFirstResponder];
  }];
}

- (void)draftSelectorDidDismiss:(DraftSelectorTableViewController *)viewController {
    if (self.postMode != postViewControllerModeDisplayOnly) {
        [self.postTextView becomeFirstResponder];
    }
}

- (void)presentationControllerDidDismiss:(UIPresentationController *)presentationController {
    if (self.postMode != postViewControllerModeDisplayOnly) {
        [self.postTextView becomeFirstResponder];
    }
}

#pragma mark - Setters

- (void)setPickedImageData:(NSData *)pickedImageData {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self setPickedImageData:pickedImageData];
        });
        return;
    }
    _pickedImageData = pickedImageData;
    if (postSender) {
        [postSender setImgData:_pickedImageData format:self.pickedImageFormat];
        postSender.watermark = NO;
    }
    self.postImageView.image = pickedImageData.length ? [UIImage imageWithData:pickedImageData] : nil;
    [self updateImageSlotAppearance];
    [self scheduleStatusChipRowVisibilityAdjustment];
}

- (void)removeImageAction:(id)sender {
    self.pickedImageFormat = nil;
    self.pickedImageData = nil;
    if (postSender) {
        [postSender setImgData:nil format:nil];
    }
    self.postImageView.image = nil;
    [self updateImageSlotAppearance];
    [self scheduleStatusChipRowVisibilityAdjustment];
}

#pragma mark - Getters

- (UIBarButtonItem *)keyboardBarButtonItem {
    if (!_keyboardBarButtonItem) {
        _keyboardBarButtonItem = [UIBarButtonItem civ_itemWithImage:[UIImage imageNamed:@"keyboard.png"]
                                                             target:self
                                                             action:@selector(keyboardAction:)];
    }
    return _keyboardBarButtonItem;
}

#pragma UIImagePickerController delegate
- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary *)info{
    UIImage *pickedImage = [info valueForKey:UIImagePickerControllerOriginalImage];
    NSURL *originalURL = [info valueForKey:UIImagePickerControllerReferenceURL];
    NSURL *imageURL = [info valueForKey:UIImagePickerControllerImageURL];

    // Prefer the original file bytes so PNG/JPEG/GIF pass through untouched and
    // the true format can be sniffed before applying the 2048 KB upload limit.
    NSData *originalData = nil;
    if (imageURL.isFileURL) {
        originalData = [NSData dataWithContentsOfURL:imageURL];
    }

    // Gif image, need to load from ALAssets representation.
    if (!originalData && [originalURL.pathExtension.lowercaseString isEqualToString:@"gif"]) {
        __weak typeof(self) weakSelf = self;
        [[ALAssetsLibrary new] assetForURL:originalURL resultBlock:^(ALAsset *asset) {
            ALAssetRepresentation *rep = [asset defaultRepresentation];
            if (!rep || rep.size == 0) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    [weakSelf failImagePickWithMessage:@"无法读取这张 GIF，请换一张尝试" picker:picker];
                });
                return;
            }
            Byte *buffer = (Byte*)malloc(rep.size);
            NSUInteger buffered = [rep getBytes:buffer fromOffset:0.0 length:rep.size error:nil];
            NSData *assetData = [NSData dataWithBytesNoCopy:buffer length:buffered freeWhenDone:YES];
            dispatch_async(dispatch_get_main_queue(), ^{
                [weakSelf finishPickingImageData:assetData picker:picker];
            });
        } failureBlock:^(NSError *error) {
            DDLogDebug(@"%@", error);
            dispatch_async(dispatch_get_main_queue(), ^{
                [weakSelf failImagePickWithMessage:@"无法读取这张 GIF，请换一张尝试" picker:picker];
            });
        }];
    } else {
        if (!originalData.length && pickedImage) {
            originalData = UIImageJPEGRepresentation(pickedImage, 1.0);
        }
        [self finishPickingImageData:originalData picker:picker];
    }
}

- (void)failImagePickWithMessage:(NSString *)message picker:(UIImagePickerController *)picker {
    [czzBannerNotificationUtil displayMessage:message position:BannerNotificationPositionTop];
    if (!picker.presentingViewController) {
        [self.postTextView becomeFirstResponder];
        return;
    }
    [picker dismissViewControllerAnimated:YES completion:^{
        [self.postTextView becomeFirstResponder];
    }];
}

- (void)finishPickingImageData:(NSData *)originalData picker:(UIImagePickerController *)picker {
    if (!originalData.length) {
        [picker dismissViewControllerAnimated:YES completion:^{
            [self.postTextView becomeFirstResponder];
        }];
        return;
    }
    __weak typeof(self) weakSelf = self;
    __weak UIImagePickerController *weakPicker = picker;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *prepError = nil;
        czzPreparedImage *prepared = [czzImageUploadPreparer prepareImageData:originalData
                                                                     maxBytes:kCzzMaxUploadImageBytes
                                                                        error:&prepError];
        UIImage *previewImage = prepared.data.length ? [UIImage imageWithData:prepared.data] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            czzPostViewController *strongSelf = weakSelf;
            UIImagePickerController *strongPicker = weakPicker;
            if (!strongSelf) {
                return;
            }
            if (!prepared) {
                [czzBannerNotificationUtil displayMessage:prepError.localizedDescription ?: @"无法读取这张图片，请换一张尝试"
                                                 position:BannerNotificationPositionTop];
                if (strongPicker) {
                    [strongPicker dismissViewControllerAnimated:YES completion:^{
                        [strongSelf.postTextView becomeFirstResponder];
                    }];
                }
                return;
            }
            strongSelf.pickedImageFormat = prepared.format;
            strongSelf.pickedImageData = prepared.data;
            NSString *originalSize = [ValueFormatter convertByte:originalData.length];
            NSString *finalSize = [ValueFormatter convertByte:prepared.data.length];
            if (prepared.resized) {
                [[AppDelegate window] makeToast:[NSString stringWithFormat:@"%@ -> %@", originalSize, finalSize]
                                       duration:1.5
                                       position:@"top"
                                          title:@"图片超过 2 MB，已压缩"
                                          image:previewImage];
            } else if (prepared.converted) {
                [[AppDelegate window] makeToast:[NSString stringWithFormat:@"%@ -> %@", originalSize, finalSize]
                                       duration:1.5
                                       position:@"top"
                                          title:[NSString stringWithFormat:@"已转换为 %@", prepared.format.uppercaseString]
                                          image:previewImage];
            } else {
                [[AppDelegate window] makeToast:finalSize
                                       duration:1.5
                                       position:@"top"
                                          image:previewImage];
            }
            // Confirm watermark after the picker is gone. UIAlertController cannot
            // present over another presented controller the way UIAlertView could.
            if (!strongPicker) {
                return;
            }
            [strongPicker dismissViewControllerAnimated:YES completion:^{
                UIAlertController *watermarkAlert = [UIAlertController alertControllerWithTitle:nil
                                                                                        message:@"是否包含水印？"
                                                                                 preferredStyle:UIAlertControllerStyleAlert];
                [watermarkAlert addAction:[UIAlertAction actionWithTitle:@"否" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
                    [weakSelf.postTextView becomeFirstResponder];
                }]];
                [watermarkAlert addAction:[UIAlertAction actionWithTitle:@"是" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                    weakSelf.postSender.watermark = YES;
                    [weakSelf.postTextView becomeFirstResponder];
                }]];
                [strongSelf presentViewController:watermarkAlert animated:YES completion:nil];
            }];
        });
    });
}

-(void)imagePickerControllerDidCancel:(UIImagePickerController *)picker{
    [picker dismissViewControllerAnimated:YES completion:^{
        [postTextView becomeFirstResponder];
    }];
}

#pragma mark - resize UIImage
//copied stright from the almighty internet
-(UIImage *)resizeImage:(UIImage *)image width:(CGFloat)resizedWidth height:(CGFloat)resizedHeight
{
    CGImageRef imageRef = [image CGImage];
    
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    CGContextRef bitmap = CGBitmapContextCreate(NULL, resizedWidth, resizedHeight, 8, 4 * resizedWidth, colorSpace, (CGBitmapInfo)kCGImageAlphaPremultipliedFirst);
    CGContextDrawImage(bitmap, CGRectMake(0, 0, resizedWidth, resizedHeight), imageRef);
    CGImageRef ref = CGBitmapContextCreateImage(bitmap);
    UIImage *result = [UIImage imageWithCGImage:ref];
    
    CGContextRelease(bitmap);
    CGImageRelease(ref);
    
    return result;
}

-(UIImage*)imageWithImage: (UIImage*) sourceImage scaleLongEdgeTo: (float) newLongEdge
{
    float scaleFactor = newLongEdge / MAX(sourceImage.size.width, sourceImage.size.height);
    
    float newHeight = sourceImage.size.height * scaleFactor;
    float newWidth = sourceImage.size.width * scaleFactor;
    
    UIGraphicsBeginImageContext(CGSizeMake(newWidth, newHeight));
    [sourceImage drawInRect:CGRectMake(0, 0, newWidth, newHeight)];
    UIImage *newImage = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return newImage;
}

-(void)enablePostButton{
    [postButton setEnabled:YES];
}

#pragma mark - Keyboard events.
-(void)keyboardWillShow:(NSNotification*)notification{
    [self.draftSelectorViewController dismissViewControllerAnimated:NO completion:nil];
    self.keyboardVisible = YES;
    // Shrink the writing surface and drop the empty image placeholder in reply/
    // report modes so the context card and hint both fit above the keyboard.
    NSTimeInterval duration = [[notification.userInfo objectForKey:UIKeyboardAnimationDurationUserInfoKey] doubleValue];
    self.contentBottomConstraint.constant = -120;
    self.postTextViewMinHeightConstraint.constant = 140;
    [self updateImageSlotAppearance];
    [UIView animateWithDuration:duration animations:^{
        [self.view layoutIfNeeded];
        [self ensureStatusChipRowVisible];
    } completion:^(BOOL finished) {
        [self scheduleStatusChipRowVisibilityAdjustment];
    }];
}

-(void)keyboardDidShow:(NSNotification*)notification{
    if (!self.keyboardVisible) {
        return;
    }
    // UIKit can auto-scroll the ancestor scroll view when the text view becomes
    // first responder, and keyboardLayoutGuide may settle after willShow.
    [self ensureStatusChipRowVisible];
    [self scheduleStatusChipRowVisibilityAdjustment];
}

-(void)keyboardWillHide:(NSNotification*)notification{
    [self.draftSelectorViewController dismissViewControllerAnimated:NO completion:nil];
    self.keyboardVisible = NO;
    NSTimeInterval duration = [[notification.userInfo objectForKey:UIKeyboardAnimationDurationUserInfoKey] doubleValue];
    self.contentBottomConstraint.constant = -24;
    self.postTextViewMinHeightConstraint.constant = 176;
    [self updateImageSlotAppearance];
    [UIView animateWithDuration:duration animations:^{
        [self.view layoutIfNeeded];
    }];
}

#pragma mark - czzEmojiCollectionViewController delegate
-(void)emojiSelected:(NSString *)emoji{
    [self insertTextAtCurrentSelection:emoji cursorOffset:emoji.length];
    [self dismissViewControllerAnimated:true completion:^{
        [postTextView becomeFirstResponder];
    }];
}

- (void)emojiPickerDidCancel {
    [self.postTextView becomeFirstResponder];
}

- (void)diceSelected {
    [self insertDiceAction:nil];
    [self dismissViewControllerAnimated:YES completion:^{
        [self.postTextView becomeFirstResponder];
    }];
}

- (void)emoticonSelected:(UIImage *)emoticon {
    // Emoticons are encoded as JPEG, so discard any previous sticker/image
    // format metadata before assigning the new bytes.
    self.pickedImageFormat = @"jpeg";
    self.pickedImageData = UIImageJPEGRepresentation(emoticon, 1);
    [self dismissViewControllerAnimated:true completion:^ {
        [postTextView becomeFirstResponder];
    }];
}

#pragma mark - UIStateRestoring

- (void)encodeRestorableStateWithCoder:(NSCoder *)coder {
    [super encodeRestorableStateWithCoder:coder];
    if (self.parentThread) {
        [coder encodeObject:self.parentThread forKey:@"parentThread"];
    }
    if (self.replyToThread) {
        [coder encodeObject:self.replyToThread forKey:@"replyToThread"];
    }
    if (self.forum) {
        [coder encodeObject:self.forum forKey:@"forum"];
    }
    [coder encodeInteger:self.postMode forKey:@"postMode"];
    [coder encodeObject:self.postTextView.text forKey:@"postTextView.text"];
}

- (void)decodeRestorableStateWithCoder:(NSCoder *)coder {
    [super decodeRestorableStateWithCoder:coder];
    czzThread *parentThread = [coder decodeObjectForKey:@"parentThread"];
    czzThread *replyToThread = [coder decodeObjectForKey:@"replyToThread"];
    czzForum *forum = [coder decodeObjectForKey:@"forum"];
    if ([parentThread isKindOfClass:[czzThread class]]) {
        self.parentThread = parentThread;
    }
    if ([replyToThread isKindOfClass:[czzThread class]]) {
        self.replyToThread = replyToThread;
    }
    if ([forum isKindOfClass:[czzForum class]]) {
        self.forum = forum;
    }
    self.postMode = [coder decodeIntegerForKey:@"postMode"];
    self.prefilledString = [coder decodeObjectForKey:@"postTextView.text"];
}

+ (instancetype)new {
    return [[self alloc] init];
}

@end
