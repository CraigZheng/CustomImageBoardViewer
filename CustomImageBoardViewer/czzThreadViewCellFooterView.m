//
//  czzThreadViewCellFooterView.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 3/10/2015.
//  Copyright © 2015 Craig. All rights reserved.
//

#import "czzThreadViewCellFooterView.h"
#import "czzForum.h"
#import "czzForumManager.h"
#import "CustomImageBoardViewer-Swift.h"

@interface czzThreadViewCellFooterView ()
@property (strong, nonatomic) CIVBadgeLabel *sageLabel;
@property (strong, nonatomic) CIVBadgeLabel *lockedLabel;
@property (strong, nonatomic) CIVBadgeLabel *hiddenLabel;
@property (strong, nonatomic) UILabel *remainingRepliesLabel;
@property (strong, nonatomic) UILabel *responseCountLabel;
@property (strong, nonatomic) UILabel *forumLabel;
@property (strong, nonatomic) UIImageView *chatImageView;
@property (strong, nonatomic) UIStackView *stackView;
@end

@implementation czzThreadViewCellFooterView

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
    _showRemainingReplies = YES;

    _forumLabel = [[UILabel alloc] init];
    _forumLabel.font = [CIVTypography caption];
    _forumLabel.adjustsFontForContentSizeCategory = YES;
    _forumLabel.textColor = [CIVPalette secondaryInk];
    _forumLabel.numberOfLines = 1;

    _sageLabel = [CIVBadgeLabel neutralBadgeWithText:@"SAGE"];
    _lockedLabel = [CIVBadgeLabel dangerBadgeWithText:@"已锁"];
    _hiddenLabel = [CIVBadgeLabel amberBadgeWithText:@"隐藏"];

    _remainingRepliesLabel = [[UILabel alloc] init];
    _remainingRepliesLabel.font = [CIVTypography caption];
    _remainingRepliesLabel.adjustsFontForContentSizeCategory = YES;
    _remainingRepliesLabel.textColor = [CIVPalette tertiaryInk];
    _remainingRepliesLabel.numberOfLines = 1;
    _remainingRepliesLabel.hidden = YES;

    _responseCountLabel = [[UILabel alloc] init];
    _responseCountLabel.font = [CIVTypography caption];
    _responseCountLabel.adjustsFontForContentSizeCategory = YES;
    _responseCountLabel.textColor = [CIVPalette secondaryInk];
    _responseCountLabel.textAlignment = NSTextAlignmentRight;
    _responseCountLabel.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleCaption1]
        scaledFontForFont:[UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightMedium]];

    _chatImageView = [[UIImageView alloc] initWithImage:[CIVIcon imageWithSystemName:@"bubble.left" pointSize:13 weight:UIImageSymbolWeightMedium]];
    _chatImageView.tintColor = [CIVPalette tertiaryInk];
    _chatImageView.contentMode = UIViewContentModeScaleAspectFit;
    [_chatImageView.widthAnchor constraintEqualToConstant:16].active = YES;
    [_chatImageView.heightAnchor constraintEqualToConstant:16].active = YES;

    _stackView = [[UIStackView alloc] initWithArrangedSubviews:@[_forumLabel, _sageLabel, _lockedLabel, _hiddenLabel, _remainingRepliesLabel, _chatImageView, _responseCountLabel]];
    _stackView.translatesAutoresizingMaskIntoConstraints = NO;
    _stackView.axis = UILayoutConstraintAxisHorizontal;
    _stackView.alignment = UIStackViewAlignmentCenter;
    _stackView.spacing = 6;
    [_stackView setCustomSpacing:0 afterView:_chatImageView];
    [self addSubview:_stackView];

    // Add a flexible spacer between status labels and the reply count.
    UIView *spacer = [[UIView alloc] init];
    [spacer setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [_stackView insertArrangedSubview:spacer atIndex:6];

    [NSLayoutConstraint activateConstraints:@[
        [_stackView.topAnchor constraintEqualToAnchor:self.topAnchor constant:6],
        [_stackView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:16],
        [_stackView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-16],
        [_stackView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-2]
    ]];
}

- (void)setThread:(czzThread *)myThread {
    _thread = myThread;
    self.sageLabel.hidden = !myThread.sage;
    self.lockedLabel.hidden = !myThread.lock;
    self.hiddenLabel.hidden = !myThread.hidden;
    BOOL showRemaining = self.showRemainingReplies && myThread.remainReplies > 0;
    self.remainingRepliesLabel.hidden = !showRemaining;
    self.remainingRepliesLabel.text = showRemaining
        ? [NSString stringWithFormat:@"还有 %ld 条回复", (long)myThread.remainReplies]
        : nil;
    self.responseCountLabel.hidden = myThread.responseCount <= 0;
    self.chatImageView.hidden = myThread.responseCount <= 0;
    self.responseCountLabel.text = myThread.responseCount > 0 ? [NSString stringWithFormat:@"%ld", (long)myThread.responseCount] : nil;

    self.forumLabel.text = nil;
    if (myThread.fid) {
        for (czzForum *forum in [czzForumManager sharedManager].forums) {
            if (myThread.fid == forum.forumID) {
                self.forumLabel.text = forum.name;
                break;
            }
        }
    }
    [self setNeedsLayout];
}

@end
