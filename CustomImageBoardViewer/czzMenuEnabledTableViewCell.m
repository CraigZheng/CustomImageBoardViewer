//
//  czzMenuEnabledTableViewCell.m
//  CustomImageBoardViewer
//
//  Created by Craig on 31/12/2013.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#define WARNINGHEADER @"**** 用户举报的不健康的内容 ****\n\n"


#import "czzMenuEnabledTableViewCell.h"
#import "czzAppDelegate.h"
#import "czzImageCacheManager.h"
#import "czzSettingsCentre.h"
#import "czzImageDownloader.h"
#import "czzThreadViewCellHeaderView.h"
#import "czzThreadViewCellFooterView.h"
#import <CoreText/CoreText.h>
#import "czzNoSelectionTextView.h"
#import "CustomImageBoardViewer-Swift.h"

#import <QuartzCore/QuartzCore.h>

static NSString * const kQuotedContent = @"quoted://";
NSInteger kCellImageViewHeight = 120;

@interface czzMenuEnabledTableViewCell()

@property (weak, nonatomic) NSLayoutConstraint *cellImageViewHeightConstraint;
@property (weak, nonatomic) NSLayoutConstraint *cellImageViewButtonMinimumWidthConstraint;
@property (weak, nonatomic) UIButton *cellImageViewButton;
@property (strong, nonatomic) UILabel *gifLabel;
@property (strong, nonatomic) NSString *thumbnailFolder;
@property (strong, nonatomic) NSString *imageFolder;
@property (strong, nonatomic) NSDateFormatter *dateFormatter;
@property (readonly, nonatomic) NSAttributedString *threadContent;
@property (strong, nonatomic) NSMutableParagraphStyle *increasedLineSpacingParagraphStyle;
@end

@implementation czzMenuEnabledTableViewCell

/// Layout constants carried over from the retired czzThreadViewTableViewCell nib.
static CGFloat const kContentInset = 8;
static CGFloat const kAccessoryInset = 20;
static CGFloat const kHeaderInset = 4;
static CGFloat const kSectionSpacing = 8;
static CGFloat const kSeparatorHeight = 1;
static CGFloat const kImageMinimumWidth = 36;

+ (instancetype)threadCell {
    return [[self alloc] initWithStyle:UITableViewCellStyleDefault
                       reuseIdentifier:THREAD_VIEW_CELL_IDENTIFIER];
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        [self buildViews];
        [self commonInit];
    }
    return self;
}

- (instancetype)initWithCoder:(NSCoder *)coder {
    self = [super initWithCoder:coder];
    if (self) {
        [self buildViews];
        [self commonInit];
    }
    return self;
}

/// Builds the normal-mode thread cell: header, body text, image preview, footer.
/// Subclasses override this to lay the cell out differently.
- (void)buildViews {
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    UIView *contentView = self.contentView;

    czzThreadViewCellHeaderView *cellHeaderView = [[czzThreadViewCellHeaderView alloc] init];
    cellHeaderView.translatesAutoresizingMaskIntoConstraints = NO;
    [contentView addSubview:cellHeaderView];
    self.cellHeaderView = cellHeaderView;

    UITextView *contentLabel = [[czzNoSelectionTextView alloc] init];
    contentLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [contentView addSubview:contentLabel];
    self.contentLabel = contentLabel;

    UIImageView *cellImageView = [[UIImageView alloc] init];
    cellImageView.translatesAutoresizingMaskIntoConstraints = NO;
    cellImageView.contentMode = UIViewContentModeScaleAspectFit;
    cellImageView.backgroundColor = [CIVPalette surface2];
    cellImageView.layer.cornerRadius = 12;
    cellImageView.layer.cornerCurve = kCACornerCurveContinuous;
    cellImageView.clipsToBounds = YES;
    [contentView addSubview:cellImageView];
    self.cellImageView = cellImageView;

    NSLayoutConstraint *imageHeight = [cellImageView.heightAnchor constraintEqualToConstant:kCellImageViewHeight];
    imageHeight.active = YES;
    self.cellImageViewHeightConstraint = imageHeight;

    UIButton *cellImageViewButton = [UIButton buttonWithType:UIButtonTypeCustom];
    cellImageViewButton.translatesAutoresizingMaskIntoConstraints = NO;
    [cellImageViewButton addTarget:self action:@selector(tapOnImageView:) forControlEvents:UIControlEventTouchUpInside];
    [contentView addSubview:cellImageViewButton];
    self.cellImageViewButton = cellImageViewButton;

    // Only constrains the image's width while it is visible, so the image can collapse away.
    NSLayoutConstraint *buttonMinimumWidth = [cellImageViewButton.widthAnchor constraintGreaterThanOrEqualToConstant:kImageMinimumWidth];
    buttonMinimumWidth.active = NO;
    self.cellImageViewButtonMinimumWidthConstraint = buttonMinimumWidth;

    UILabel *gifLabel = [[UILabel alloc] init];
    gifLabel.translatesAutoresizingMaskIntoConstraints = NO;
    gifLabel.text = @"GIF";
    gifLabel.font = [CIVTypography badge];
    gifLabel.adjustsFontForContentSizeCategory = YES;
    gifLabel.textColor = [CIVPalette accentInk];
    gifLabel.backgroundColor = [CIVPalette surface];
    gifLabel.textAlignment = NSTextAlignmentCenter;
    gifLabel.layer.cornerRadius = 6;
    gifLabel.layer.cornerCurve = kCACornerCurveContinuous;
    gifLabel.clipsToBounds = YES;
    gifLabel.hidden = YES;
    [contentView addSubview:gifLabel];
    self.gifLabel = gifLabel;

    czzThreadViewCellFooterView *cellFooterView = [[czzThreadViewCellFooterView alloc] init];
    cellFooterView.translatesAutoresizingMaskIntoConstraints = NO;
    [contentView addSubview:cellFooterView];
    self.cellFooterView = cellFooterView;

    UIView *bottomSeparator = [[UIView alloc] init];
    bottomSeparator.translatesAutoresizingMaskIntoConstraints = NO;
    bottomSeparator.backgroundColor = [CIVPalette line];
    [contentView addSubview:bottomSeparator];

    [NSLayoutConstraint activateConstraints:@[
        [cellHeaderView.topAnchor constraintEqualToAnchor:contentView.topAnchor],
        [cellHeaderView.leadingAnchor constraintEqualToAnchor:contentView.leadingAnchor constant:kHeaderInset],
        [contentView.trailingAnchor constraintEqualToAnchor:cellHeaderView.trailingAnchor constant:kHeaderInset],

        [contentLabel.topAnchor constraintEqualToAnchor:cellHeaderView.bottomAnchor constant:kSectionSpacing],
        [contentLabel.leadingAnchor constraintEqualToAnchor:contentView.leadingAnchor constant:kContentInset],
        [contentView.trailingAnchor constraintEqualToAnchor:contentLabel.trailingAnchor constant:kContentInset],

        [cellImageView.topAnchor constraintEqualToAnchor:contentLabel.bottomAnchor constant:kSectionSpacing],
        [cellImageView.leadingAnchor constraintEqualToAnchor:contentView.leadingAnchor constant:kAccessoryInset],

        [cellImageViewButton.centerXAnchor constraintEqualToAnchor:cellImageView.centerXAnchor],
        [cellImageViewButton.centerYAnchor constraintEqualToAnchor:cellImageView.centerYAnchor],
        [cellImageViewButton.widthAnchor constraintEqualToAnchor:cellImageView.widthAnchor],
        [cellImageViewButton.heightAnchor constraintEqualToAnchor:cellImageView.heightAnchor],
        buttonMinimumWidth,

        [gifLabel.centerXAnchor constraintEqualToAnchor:cellImageViewButton.centerXAnchor],
        [gifLabel.bottomAnchor constraintEqualToAnchor:cellImageViewButton.bottomAnchor],

        [cellFooterView.topAnchor constraintEqualToAnchor:cellImageViewButton.bottomAnchor],
        [cellFooterView.leadingAnchor constraintEqualToAnchor:contentView.leadingAnchor constant:kAccessoryInset],
        [contentView.trailingAnchor constraintEqualToAnchor:cellFooterView.trailingAnchor constant:kAccessoryInset],

        [bottomSeparator.topAnchor constraintEqualToAnchor:cellFooterView.bottomAnchor],
        [bottomSeparator.leadingAnchor constraintEqualToAnchor:contentView.leadingAnchor constant:16],
        [contentView.trailingAnchor constraintEqualToAnchor:bottomSeparator.trailingAnchor],
        [bottomSeparator.heightAnchor constraintEqualToConstant:kSeparatorHeight],
        [contentView.bottomAnchor constraintEqualToAnchor:bottomSeparator.bottomAnchor]
    ]];
}

-(void)awakeFromNib {
    [super awakeFromNib];
    [self commonInit];
}

-(void)commonInit {
    self.thumbnailFolder = [czzAppDelegate thumbnailFolder];
    self.imageFolder = [czzAppDelegate imageFolder];
    self.shouldBlock = NO;
    self.allowImage = YES;
    self.shouldAllowClickOnImage = YES;
    self.contentLabel.delegate = self;
    self.contentLabel.editable = NO;
    self.contentLabel.scrollEnabled = NO;
    self.contentLabel.dataDetectorTypes = UIDataDetectorTypeLink;
    self.contentLabel.textContainerInset = UIEdgeInsetsZero;
    self.contentLabel.textContainer.lineFragmentPadding = 0;
    self.contentLabel.backgroundColor = [UIColor clearColor];
    self.contentLabel.adjustsFontForContentSizeCategory = YES;
    self.contentLabel.linkTextAttributes = @{
        NSForegroundColorAttributeName: [CIVPalette accentInk]
    };
    self.increasedLineSpacingParagraphStyle = [NSMutableParagraphStyle new];
    self.increasedLineSpacingParagraphStyle.lineSpacing = 4;
    // Add tap getsture recognizer to the image.
    // Add self to be a delegate of czzImageDownloaderManager.
    [[czzImageDownloaderManager sharedManager] addDelegate:self];
}

-(BOOL)canPerformAction:(SEL)action withSender:(id)sender{
    // Text selection on contentLabel should not surface the custom edit menu.
    if ([self.contentLabel isFirstResponder]) {
        return NO;
    }
    if (action == @selector(menuActionOpen:) && self.links.count > 0)
        return YES;
    return (action == @selector(menuActionReply:)
            || action == @selector(menuActionCopy:)
            // Delegate has to be responsiding this selector.
            || (action == @selector(menuActionTemporarilyHighlight:) && [self.delegate respondsToSelector:@selector(userWantsToTemporarilyHighlightUser:)])
            || action == @selector(menuActionHighlight:)
            || action == @selector(menuActionSearch:)
            || action == @selector(menuActionBlock:)
            || action == @selector(menuActionReport:));
}

-(BOOL)canBecomeFirstResponder{
    return YES;
}

-(void)resetViewBackgroundColours {
    UIColor *background = [CIVPalette surface];
    if (self.shouldTemporarilyHighlight) {
        background = [[CIVPalette accentSoft] colorWithAlphaComponent:0.85];
    } else if (self.shouldBlock) {
        background = [CIVPalette surface2];
    } else if (self.cellType == threadViewCellTypeThread && self.parentThread && self.thread.ID == self.parentThread.ID) {
        background = [[CIVPalette accentSoft] colorWithAlphaComponent:0.55];
    }
    self.backgroundColor = background;
    self.contentView.backgroundColor = background;
    self.cellFooterView.backgroundColor = [UIColor clearColor];
    self.cellHeaderView.backgroundColor = [UIColor clearColor];
    self.contentLabel.backgroundColor = [UIColor clearColor];
}

#pragma mark - custom menu action
-(void)menuActionCopy:(id)sender{
    UIViewController *presenter = [UIApplication topViewController];
    UIAlertController *actionSheet = [UIAlertController alertControllerWithTitle:@"复制..."
                                                                        message:nil
                                                                 preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSString *title in @[@"内容", @"串号", @"用户饼干"]) {
        [actionSheet addAction:[UIAlertAction actionWithTitle:title
                                                        style:UIAlertActionStyleDefault
                                                      handler:^(UIAlertAction *action) {
                                                          [self copyActionWithTitle:action.title];
                                                      }]];
    }
    [actionSheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    actionSheet.popoverPresentationController.sourceView = presenter.view;
    actionSheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(presenter.view.bounds),
                                                                     CGRectGetMidY(presenter.view.bounds), 1, 1);
    [presenter presentViewController:actionSheet animated:YES completion:nil];
}

-(void)menuActionReply:(id)sender{
    if ([self.delegate respondsToSelector:@selector(userWantsToReply:inParentThread:)]) {
        [self.delegate userWantsToReply:self.thread inParentThread:self.parentThread ? self.parentThread : self.thread];
    }
}

- (UIAlertController *)linkPicker {
    // UIActionSheet silently does nothing on iOS 26, so the link picker must be a
    // UIAlertController presented on the top view controller.
    UIAlertController *picker = [UIAlertController alertControllerWithTitle:@"打开链接"
                                                                    message:nil
                                                             preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSString *link in self.links) {
        [picker addAction:[UIAlertAction actionWithTitle:link
                                                   style:UIAlertActionStyleDefault
                                                 handler:^(UIAlertAction *action) {
                                                     [self openLink:link];
                                                 }]];
    }
    [picker addAction:[UIAlertAction actionWithTitle:@"取消"
                                               style:UIAlertActionStyleCancel
                                             handler:nil]];
    return picker;
}

-(void)menuActionOpen:(id)sender{
    UIViewController *host = [UIApplication topViewController];
    if (!host) {
        return;
    }
    [host presentViewController:[self linkPicker] animated:YES completion:nil];
}

- (void)openLink:(NSString *)buttonTitle {
    // Compare hosts, not the full prefix: thread content carries https links while
    // activeHost is http, so a prefix match never fired and on-site links were
    // handed to Safari instead of opening in the app.
    NSURL *siteURL = [NSURL URLWithString:[settingCentre activeHost]];
    NSURL *linkURL = [NSURL URLWithString:buttonTitle];
    BOOL onSite = siteURL.host.length && linkURL.host &&
        [linkURL.host caseInsensitiveCompare:siteURL.host] == NSOrderedSame;
    if (onSite) {
        if ([self.delegate respondsToSelector:@selector(userTapInQuotedText:)]) {
            NSString *schemeHost = [NSString stringWithFormat:@"%@://%@", linkURL.scheme, linkURL.host];
            [self.delegate userTapInQuotedText:[buttonTitle stringByReplacingOccurrencesOfString:schemeHost withString:@""]];
        }
        return;
    }
    [[UIApplication sharedApplication] openURL:linkURL options:@{} completionHandler:nil];
}

- (void)menuActionReport:(id)sender {
    if ([self.delegate respondsToSelector:@selector(userWantsToReport:inParentThread:)]) {
        [self.delegate userWantsToReport:self.thread inParentThread:self.parentThread ? self.parentThread : self.thread];
    }
}

- (void)menuActionTemporarilyHighlight:(id)sender {
    if ([self.delegate respondsToSelector:@selector(userWantsToTemporarilyHighlightUser:)]) {
        [self.delegate userWantsToTemporarilyHighlightUser:self.thread.UID];
    }
}

-(void)menuActionHighlight:(id)sender {
    if ([self.delegate respondsToSelector:@selector(userWantsToHighlightUser:)]) {
        [self.delegate userWantsToHighlightUser:self.thread.UID];
    }
}

- (void)menuActionBlock:(id)sender {
    if ([self.delegate respondsToSelector:@selector(userWantsToBlockUser:)]) {
        [self.delegate userWantsToBlockUser:self.thread.UID];
    }
}

-(void)menuActionSearch:(id) sender {
    if ([self.delegate respondsToSelector:@selector(userWantsToSearch:)]) {
        [self.delegate userWantsToSearch:self.thread];
    }
}

#pragma mark - consturct UI elements

- (CGRect)frameOfTextRange:(NSRange)range inTextView:(UITextView *)textView {
    UITextPosition *beginning = textView.beginningOfDocument;
    UITextPosition *start = [textView positionFromPosition:beginning offset:range.location];
    UITextPosition *end = [textView positionFromPosition:start offset:range.length];
    UITextRange *textRange = [textView textRangeFromPosition:start toPosition:end];
    CGRect rect = [textView firstRectForRange:textRange];
    return rect;
}

-(void)renderContent {
    [self resetViewBackgroundColours];
    if (self.shouldBlock) {
        NSMutableParagraphStyle *style = [NSMutableParagraphStyle new];
        style.lineSpacing = 4;
        self.contentLabel.attributedText = [[NSAttributedString alloc] initWithString:@"已屏蔽该用户内容 · 长按查看"
                                                                            attributes:@{
            NSFontAttributeName: settingCentre.contentFont,
            NSForegroundColorAttributeName: [CIVPalette secondaryInk],
            NSParagraphStyleAttributeName: style
        }];
    } else {
        NSMutableAttributedString *contentAttrString = [self.threadContent mutableCopy];
        UIFont *baseFont = settingCentre.contentFont;
        [contentAttrString addAttributes:@{
            NSFontAttributeName: baseFont,
            NSForegroundColorAttributeName: [CIVPalette ink],
            NSParagraphStyleAttributeName: self.increasedLineSpacingParagraphStyle
        }
                                   range:NSMakeRange(0, contentAttrString.length)];
        // Real URLs stay links with accent ink and an underline.
        for (NSString *link in self.links) {
            for (NSValue *rangeValue in [contentAttrString.string rangesOf:link]) {
                [contentAttrString addAttributes:@{
                    NSForegroundColorAttributeName: [CIVPalette accentInk],
                    NSUnderlineStyleAttributeName: @(NSUnderlineStyleSingle)
                }
                                           range:rangeValue.rangeValue];
            }
        }
        UIFont *tabularFont = [UIFont fontWithDescriptor:[baseFont.fontDescriptor fontDescriptorByAddingAttributes:@{
            UIFontDescriptorFeatureSettingsAttribute: @[
                @{UIFontFeatureTypeIdentifierKey: @(kNumberSpacingType),
                  UIFontFeatureSelectorIdentifierKey: @(kMonospacedNumbersSelector)}
            ]
        }] size:0];
        // For quoted contents, made the responding text clickable.
        for (NSNumber *quotedNumber in self.thread.replyToList) {
            for (NSValue *rangeValue in [contentAttrString.string rangesOf:quotedNumber.stringValue]) {
                [contentAttrString addAttributes:@{
                    NSLinkAttributeName:[NSString stringWithFormat:@"%@%@", kQuotedContent, quotedNumber.stringValue],
                    NSForegroundColorAttributeName: [CIVPalette accentInk],
                    NSBackgroundColorAttributeName: [CIVPalette accentSoft],
                    NSFontAttributeName: tabularFont
                }
                                           range:rangeValue.rangeValue];
            }
        }
        self.contentLabel.attributedText = contentAttrString;
    }
    // Images.
    UIImage *previewImage;
    NSString *imageName;
    if (self.allowImage && (imageName = self.thread.imgSrc.lastPathComponent).length) {
        previewImage = [UIImage imageWithData:[NSData dataWithContentsOfURL:[[czzImageCacheManager sharedInstance] pathForThumbnailWithName:imageName]]];
        self.cellImageView.image = previewImage ?: self.placeholderImage;
        self.cellImageView.hidden = NO;
        self.cellImageViewHeightConstraint.constant = kCellImageViewHeight;
        self.cellImageViewButtonMinimumWidthConstraint.active = YES;
        self.gifLabel.hidden = ![imageName.pathExtension.lowercaseString isEqualToString:@"gif"];
    } else {
        // Completely invisible.
        self.cellImageView.image = nil;
        self.cellImageView.hidden = YES;
        self.cellImageViewHeightConstraint.constant = 0;
        self.cellImageViewButtonMinimumWidthConstraint.active = NO;
        self.gifLabel.hidden = YES;
    }
    [self setNeedsUpdateConstraints];
    // Header and footer.
    self.cellHeaderView.highlightColour = self.highlightColour;
    self.cellHeaderView.nickname = self.nickname;
    self.cellHeaderView.parentUID = self.parentThread.UID;
    self.cellFooterView.thread = self.cellHeaderView.thread = self.thread;
}

#pragma mark - UI actions
- (IBAction)tapOnImageView:(id)sender {
    DDLogDebug(@"%@", NSStringFromSelector(_cmd));
    if (self.shouldAllowClickOnImage && [self.delegate respondsToSelector:@selector(userTapInImageView:)]) {
        [self.delegate userTapInImageView:self];
    } else {
        DDLogDebug(@"Tap on image view not allow.");
    }
}

- (void)showThreadWithID:(NSString *)threadID {
    if ([self.delegate respondsToSelector:@selector(userTapInQuotedText:)]) {
        [self.delegate userTapInQuotedText:threadID];
    }
}

#pragma - mark copy action
-(void)copyActionWithTitle:(NSString *)buttonTitle{
    if (!buttonTitle.length) {
        return;
    }
    NSString *copyContent = @"";
    if ([buttonTitle isEqualToString:@"内容"]) {
        NSString *sharingContent = self.thread.content.string;
        NSString *threadLink = [[settingCentre share_post_url] stringByReplacingOccurrencesOfString:kThreadID
                                                                                         withString:[NSString stringWithFormat:@"%ld", (long)[(self.parentThread ? self.parentThread : self.thread) ID]]];
        copyContent = [NSString stringWithFormat:@"%@\n\n%@", sharingContent, threadLink];
    } else if ([buttonTitle isEqualToString:@"串号"]) {
        copyContent = [NSString stringWithFormat:@"No.%ld", (long)self.thread.ID];
    } else if ([buttonTitle isEqualToString:@"用户饼干"]) {
        copyContent = self.thread.UID;
    }
    if (copyContent.length) {
        [[UIPasteboard generalPasteboard] setString:copyContent];
        [AppDelegate showToast:[NSString stringWithFormat:@"%@ 已复制", buttonTitle]];
    }
}

#pragma mark - Setters

-(void)setThread:(czzThread *)thread{
    if (_thread != thread) {
        _thread = thread;
        if (thread.content) {
            NSDataDetector *linkDetector = [NSDataDetector dataDetectorWithTypes:NSTextCheckingTypeLink error:nil];
            self.links = [NSMutableArray new];
            NSArray *matches = [linkDetector matchesInString:self.threadContent.string
                                                     options:0
                                                       range:NSMakeRange(0, [self.threadContent.string length])];
            for (NSTextCheckingResult *match in matches) {
                if ([match resultType] == NSTextCheckingTypeLink) {
                    NSURL *url = [match URL];
                    [self.links addObject:url.absoluteString];
                }
            }
        }
    }
}

#pragma mark - Getters

- (NSAttributedString *)threadContent {
    NSAttributedString *threadContent;
    // When the cell is displaying in home view controller, and the content is very long.
    if (settingCentre.userDefShouldCollapseLongContent
        && self.cellType == threadViewCellTypeHome
        && self.thread.content.length > settingCentre.long_thread_threshold) {
        NSMutableAttributedString *tempThreadContent = [[self.thread.content attributedSubstringFromRange:NSMakeRange(0, settingCentre.long_thread_threshold)] mutableCopy];
        [tempThreadContent appendAttributedString:[[NSAttributedString alloc] initWithString:@"..."
                                                                                  attributes:@{NSForegroundColorAttributeName:[UIColor lightGrayColor]}]];
        threadContent = tempThreadContent;
    } else {
        threadContent = self.thread.content;
    }
    return threadContent;
}

- (NSDateFormatter *)dateFormatter {
    if (!_dateFormatter) {
        _dateFormatter = [NSDateFormatter new];
        [_dateFormatter setDateFormat:@"yyyy MM-dd, HH:mm"];
    }
    
    return _dateFormatter;
}

- (UIImage *)placeholderImage {
    return [UIImage imageNamed:@"iTunesArtwork.png"];
}

#pragma mark - czzImageDownloaderManagerDelegate
-(void)imageDownloaderManager:(czzImageDownloaderManager *)manager downloadedFinished:(czzImageDownloader *)downloader imageName:(NSString *)imageName wasSuccessful:(BOOL)success {
    if (success &&
        [self.delegate respondsToSelector:@selector(threadViewCellContentChanged:)]) {
        if ([downloader.targetURLString.lastPathComponent isEqualToString:self.thread.imgSrc.lastPathComponent]) {
            if (downloader.isThumbnail) {
                // Assign the thumbnail image.
                self.cellImageView.image = [UIImage imageWithData:[NSData dataWithContentsOfURL:[[czzImageCacheManager sharedInstance] pathForThumbnailWithName:downloader.targetURLString.lastPathComponent]]];
                self.cellImageView.alpha = 0.5;
                [UIView animateWithDuration:0.2 animations:^{
                    self.cellImageView.alpha = 1;
                }];
                [self.delegate threadViewCellContentChanged:self];
            }
        }
    }
}

#pragma mark - UITextViewDelegate

- (UIMenu *)textView:(UITextView *)textView editMenuForTextInRange:(NSRange)range suggestedActions:(NSArray<UIMenuElement *> *)suggestedActions API_AVAILABLE(ios(16.0)) {
    return [UIMenu menuWithChildren:@[]];
}

- (BOOL)textView:(UITextView *)textView shouldInteractWithURL:(NSURL *)URL inRange:(NSRange)characterRange interaction:(UITextItemInteraction)interaction {
    if ([URL.absoluteString hasPrefix:kQuotedContent] && URL.absoluteString.numericString.integerValue > 0) {
        [self showThreadWithID:URL.absoluteString.numericString];
    } else if ([URL.absoluteString containsString:[settingCentre activeHost]]) {
        NSString *lastComponent = [URL.absoluteString componentsSeparatedByString:@"/"].lastObject;
        if (lastComponent.integerValue > 0) {
            [self showThreadWithID:lastComponent];
        }
    } else if ([URL.scheme isEqualToString:@"applewebdata"]) {
        // Strip out applewebdata://<UUID> prefix applied when HTML is loaded locally
        NSString *requestURLString = URL.absoluteString;
        NSString *trimmedRequestURLString = [requestURLString stringByReplacingOccurrencesOfString:@"^(?:applewebdata://[0-9A-Z-]*/?)" withString:@"" options:NSRegularExpressionSearch range:NSMakeRange(0, requestURLString.length)].stringByRemovingPercentEncoding;
        NSDataDetector *linkDetector = [NSDataDetector dataDetectorWithTypes:NSTextCheckingTypeLink error:nil];
        NSArray *matches = [linkDetector matchesInString:trimmedRequestURLString
                                                 options:0
                                                   range:NSMakeRange(0, [trimmedRequestURLString length])];
        for (NSTextCheckingResult *match in matches) {
            if ([match resultType] == NSTextCheckingTypeLink) {
                [czzURLHandler handleURL:match.URL];
            }
        }
    } else {
        [czzURLHandler handleURL:URL];
    }
    return NO;
}

#pragma mark - UIResponder methods.

- (BOOL)resignFirstResponder {
    // Resign contentLabel, the primary responder.
    [self.contentLabel resignFirstResponder];
    return [super resignFirstResponder];
}

@end
