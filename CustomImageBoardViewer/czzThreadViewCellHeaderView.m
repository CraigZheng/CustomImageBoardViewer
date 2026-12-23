//
//  czzThreadViewCellHeaderView.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 2/10/2015.
//  Copyright © 2015 Craig. All rights reserved.
//

#import "czzThreadViewCellHeaderView.h"
#import "czzSettingsCentre.h"
#import "CustomImageBoardViewer-Swift.h"
#import <CoreText/CoreText.h>

// The header button has a nil target, so the action travels up the responder chain to the
// host view controller. Both czzHomeViewController and czzThreadViewController implement it.
@interface NSObject (czzLoadPreviousPageAction)
- (void)tappedOnLoadPreviousPage:(id)sender;
@end

@interface czzThreadViewCellHeaderView ()
@property (strong, nonatomic) UILabel *idLabel;
@property (strong, nonatomic) UILabel *posterLabel;
@property (strong, nonatomic) UILabel *dateLabel;
@property (strong, nonatomic) UILabel *titleLabel;
@property (strong, nonatomic) UILabel *nameLabel;
@property (strong, nonatomic) UILabel *nicknameLabel;
@property (strong, nonatomic) UIImageView *flagImageView;
@property (strong, nonatomic) CIVBadgeLabel *poBadge;
@property (strong, nonatomic) CIVBadgeLabel *adminBadge;
@property (strong, nonatomic) UIView *topSeparator;
@property (strong, nonatomic) UIView *headerContainerView;
@property (strong, nonatomic) UIStackView *headerStackView;
@property (strong, nonatomic) NSDateFormatter *dateFormatter;
@end

@implementation czzThreadViewCellHeaderView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        [self setupViews];
    }
    return self;
}

- (instancetype)initWithCoder:(NSCoder *)coder {
    self = [super initWithCoder:coder];
    if (self) {
        [self setupViews];
    }
    return self;
}

- (void)setupViews {
    self.backgroundColor = [UIColor clearColor];

    _headerButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _headerButton.translatesAutoresizingMaskIntoConstraints = NO;
    _headerButton.backgroundColor = [CIVPalette surface2];
    _headerButton.layer.cornerRadius = 10;
    _headerButton.layer.cornerCurve = kCACornerCurveContinuous;
    _headerButton.titleLabel.font = [CIVTypography secondaryEmphasis];
    _headerButton.titleLabel.adjustsFontForContentSizeCategory = YES;
    [_headerButton setTitle:@"点击以加载" forState:UIControlStateNormal];
    [_headerButton setTitleColor:[CIVPalette accentInk] forState:UIControlStateNormal];
    _headerButton.contentEdgeInsets = UIEdgeInsetsMake(8, 12, 8, 12);
    [_headerButton addTarget:nil
                      action:@selector(tappedOnLoadPreviousPage:)
            forControlEvents:UIControlEventTouchUpInside];

    _headerContainerView = [[UIView alloc] init];
    _headerContainerView.translatesAutoresizingMaskIntoConstraints = NO;
    _headerContainerView.clipsToBounds = YES;
    [_headerContainerView addSubview:_headerButton];

    _headerStackView = [[UIStackView alloc] initWithArrangedSubviews:@[_headerContainerView]];
    _headerStackView.translatesAutoresizingMaskIntoConstraints = NO;
    _headerStackView.axis = UILayoutConstraintAxisVertical;
    _headerStackView.spacing = 8;
    [self addSubview:_headerStackView];

    _topSeparator = [[UIView alloc] init];
    _topSeparator.translatesAutoresizingMaskIntoConstraints = NO;
    _topSeparator.backgroundColor = [CIVPalette line];
    [self addSubview:_topSeparator];

    _idLabel = [self createLabelWithColor:[CIVPalette ink] weight:UIFontWeightSemibold size:13];
    _idLabel.font = [self tabularFont:[CIVTypography meta]];

    _posterLabel = [self createLabelWithColor:[CIVPalette secondaryInk] weight:UIFontWeightSemibold size:13];
    _posterLabel.font = [self tabularFont:[CIVTypography meta]];

    _poBadge = [CIVBadgeLabel softBadgeWithText:@"PO"];
    _adminBadge = [CIVBadgeLabel amberBadgeWithText:@"Admin"];
    _poBadge.hidden = YES;
    _adminBadge.hidden = YES;

    _flagImageView = [[UIImageView alloc] init];
    _flagImageView.translatesAutoresizingMaskIntoConstraints = NO;
    _flagImageView.image = [[UIImage imageNamed:@"flag"] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    _flagImageView.contentMode = UIViewContentModeScaleAspectFit;
    _flagImageView.hidden = YES;

    _dateLabel = [self createLabelWithColor:[CIVPalette tertiaryInk] weight:UIFontWeightRegular size:12];
    _dateLabel.font = [self tabularFont:[CIVTypography caption]];
    _dateLabel.textAlignment = NSTextAlignmentRight;
    [_dateLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisHorizontal];

    _titleLabel = [self createLabelWithColor:[CIVPalette secondaryInk] weight:UIFontWeightMedium size:13];
    _titleLabel.numberOfLines = 0;

    _nameLabel = [self createLabelWithColor:[CIVPalette secondaryInk] weight:UIFontWeightMedium size:13];
    _nameLabel.numberOfLines = 0;

    _nicknameLabel = [self createLabelWithColor:[CIVPalette accentInk] weight:UIFontWeightSemibold size:13];
    _nicknameLabel.numberOfLines = 0;

    UIStackView *idStack = [[UIStackView alloc] initWithArrangedSubviews:@[_idLabel, _poBadge, _adminBadge, _posterLabel, _flagImageView]];
    idStack.axis = UILayoutConstraintAxisHorizontal;
    idStack.alignment = UIStackViewAlignmentCenter;
    idStack.spacing = 6;
    [idStack setCustomSpacing:8 afterView:_idLabel];
    [idStack setContentHuggingPriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisHorizontal];

    // A flexible spacer absorbs any spare width. Without it, the outer stack
    // can stretch either the id stack or the date label depending on the
    // self-sizing pass, which made the PO badge drift across cells.
    UIView *flexSpacer = [[UIView alloc] init];
    flexSpacer.translatesAutoresizingMaskIntoConstraints = NO;
    [flexSpacer setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [flexSpacer setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [idStack setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [_dateLabel setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *metaRow = [[UIStackView alloc] initWithArrangedSubviews:@[idStack, flexSpacer, _dateLabel]];
    metaRow.axis = UILayoutConstraintAxisHorizontal;
    metaRow.alignment = UIStackViewAlignmentCenter;
    metaRow.spacing = 8;
    [metaRow setCustomSpacing:0 afterView:idStack];

    UIStackView *textStack = [[UIStackView alloc] initWithArrangedSubviews:@[metaRow, _titleLabel, _nameLabel, _nicknameLabel]];
    textStack.translatesAutoresizingMaskIntoConstraints = NO;
    textStack.axis = UILayoutConstraintAxisVertical;
    textStack.alignment = UIStackViewAlignmentFill;
    textStack.spacing = 3;
    [self addSubview:textStack];

    _headerButtonContainerViewHeightConstraint = [_headerContainerView.heightAnchor constraintEqualToConstant:0];
    _headerButtonContainerViewHeightConstraint.active = YES;

    NSLayoutConstraint *buttonHeight = [_headerButton.heightAnchor constraintEqualToConstant:44];
    buttonHeight.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [_headerStackView.topAnchor constraintEqualToAnchor:self.topAnchor],
        [_headerStackView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:16],
        [_headerStackView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-16],

        [_headerButton.centerYAnchor constraintEqualToAnchor:_headerContainerView.centerYAnchor],
        [_headerButton.leadingAnchor constraintEqualToAnchor:_headerContainerView.leadingAnchor],
        [_headerButton.trailingAnchor constraintEqualToAnchor:_headerContainerView.trailingAnchor],
        buttonHeight,

        [_topSeparator.topAnchor constraintEqualToAnchor:_headerStackView.bottomAnchor],
        [_topSeparator.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_topSeparator.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [_topSeparator.heightAnchor constraintEqualToConstant:1],

        [textStack.topAnchor constraintEqualToAnchor:_headerStackView.bottomAnchor constant:8],
        [textStack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:16],
        [textStack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-16],
        [textStack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-4],

        [_flagImageView.widthAnchor constraintEqualToConstant:14],
        [_flagImageView.heightAnchor constraintEqualToConstant:14]
    ]];
}

- (UILabel *)createLabelWithColor:(UIColor *)color weight:(UIFontWeight)weight size:(CGFloat)size {
    UILabel *label = [[UILabel alloc] init];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.font = [CIVTypography scaledFontWithBaseSize:size weight:weight textStyle:UIFontTextStyleFootnote];
    label.adjustsFontForContentSizeCategory = YES;
    label.textColor = color;
    label.backgroundColor = [UIColor clearColor];
    return label;
}

- (UIFont *)tabularFont:(UIFont *)font {
    return [UIFont fontWithDescriptor:[font.fontDescriptor fontDescriptorByAddingAttributes:@{
        UIFontDescriptorFeatureSettingsAttribute: @[
            @{UIFontFeatureTypeIdentifierKey: @(kNumberSpacingType),
              UIFontFeatureSelectorIdentifierKey: @(kMonospacedNumbersSelector)}
        ]
    }] size:0];
}

- (void)layoutSubviews {
    self.topSeparator.hidden = self.headerButton.isHidden;
    [super layoutSubviews];
}

#pragma mark - Setters

- (void)setThread:(czzThread *)myThread {
    _thread = myThread;
    if (!myThread) {
        return;
    }
    self.idLabel.text = [NSString stringWithFormat:@"%ld", (long)myThread.ID];
    self.posterLabel.text = myThread.UID.length ? myThread.UID : @"匿名";
    self.posterLabel.textColor = myThread.admin ? [CIVPalette accentInk] : [CIVPalette secondaryInk];
    self.adminBadge.hidden = !myThread.admin;
    self.poBadge.hidden = !(self.parentUID.length && [myThread.UID isEqualToString:self.parentUID]);

    NSString *title = [myThread.title isEqualToString:settingCentre.empty_title] ? nil : myThread.title;
    self.titleLabel.text = title.length ? [NSString stringWithFormat:@"标题：%@", title] : nil;
    self.titleLabel.hidden = title.length == 0;

    NSString *name = [myThread.name isEqualToString:settingCentre.empty_username] ? nil : myThread.name;
    self.nameLabel.text = name.length ? [NSString stringWithFormat:@"用户：%@", name] : nil;
    self.nameLabel.hidden = name.length == 0;

    self.nicknameLabel.text = self.nickname.length ? [NSString stringWithFormat:@"昵称：%@", self.nickname] : nil;
    self.nicknameLabel.hidden = self.nickname.length == 0;

    self.dateLabel.text = myThread.postDateTime ? [self.dateFormatter stringFromDate:myThread.postDateTime] : nil;
    [self setNeedsLayout];
}

- (void)setParentUID:(NSString *)parentUID {
    _parentUID = parentUID;
    if (self.thread) {
        self.poBadge.hidden = !(parentUID.length && [self.thread.UID isEqualToString:parentUID]);
    }
}

- (void)setNickname:(NSString *)nickname {
    _nickname = nickname;
    self.nicknameLabel.text = nickname.length ? [NSString stringWithFormat:@"昵称：%@", nickname] : nil;
    self.nicknameLabel.hidden = nickname.length == 0;
}

- (void)setHighlightColour:(UIColor *)highlightColour {
    self.flagImageView.hidden = highlightColour == nil;
    if (highlightColour) {
        self.flagImageView.tintColor = highlightColour;
    }
}

- (UIColor *)highlightColour {
    return self.flagImageView.tintColor;
}

#pragma mark - Getters

- (NSDateFormatter *)dateFormatter {
    if (!_dateFormatter) {
        _dateFormatter = [NSDateFormatter new];
        _dateFormatter.dateFormat = @"dd/MM/yyyy, HH:mm";
    }
    return _dateFormatter;
}

@end
