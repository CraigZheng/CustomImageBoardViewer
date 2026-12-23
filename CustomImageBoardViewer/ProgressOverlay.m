//
//  ProgressOverlay.m
//  CustomImageBoardViewer
//

#import "ProgressOverlay.h"
#import "CustomImageBoardViewer-Swift.h"

static const NSInteger kProgressOverlayTag = 918273645;

@interface ProgressOverlay ()
@property (nonatomic, strong) UIView *panel;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, assign) BOOL determinate;
@end

@implementation ProgressOverlay

+ (instancetype)showInView:(UIView *)view {
    return [self showInView:view determinate:NO];
}

+ (instancetype)showDeterminateInView:(UIView *)view {
    return [self showInView:view determinate:YES];
}

+ (instancetype)showInView:(UIView *)view determinate:(BOOL)determinate {
    [self hideFromView:view animated:NO];
    ProgressOverlay *overlay = [[ProgressOverlay alloc] initWithFrame:view.bounds determinate:determinate];
    overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    overlay.tag = kProgressOverlayTag;
    [view addSubview:overlay];
    if (UIAccessibilityIsReduceMotionEnabled()) {
        overlay.alpha = 1;
    } else {
        overlay.alpha = 0;
        [UIView animateWithDuration:0.2 animations:^{
            overlay.alpha = 1;
        }];
    }
    return overlay;
}

+ (void)hideFromView:(UIView *)view animated:(BOOL)animated {
    UIView *existing = [view viewWithTag:kProgressOverlayTag];
    if (![existing isKindOfClass:[ProgressOverlay class]]) {
        return;
    }
    [(ProgressOverlay *)existing hideAnimated:animated];
}

- (instancetype)initWithFrame:(CGRect)frame determinate:(BOOL)determinate {
    self = [super initWithFrame:frame];
    if (self) {
        _determinate = determinate;
        self.accessibilityViewIsModal = YES;
        self.backgroundColor = [CIVPalette overlay];

        _panel = [[UIView alloc] init];
        _panel.translatesAutoresizingMaskIntoConstraints = NO;
        _panel.backgroundColor = [CIVPalette surface];
        _panel.layer.cornerRadius = 16;
        _panel.layer.cornerCurve = kCACornerCurveContinuous;
        _panel.layer.borderWidth = 0.75;
        _panel.layer.borderColor = [CIVPalette line].CGColor;
        _panel.layer.shadowColor = [CIVPalette shadow].CGColor;
        _panel.layer.shadowOpacity = 1;
        _panel.layer.shadowRadius = 16;
        _panel.layer.shadowOffset = CGSizeMake(0, 8);
        _panel.isAccessibilityElement = YES;
        _panel.accessibilityTraits = UIAccessibilityTraitUpdatesFrequently;
        [self addSubview:_panel];

        _statusLabel = [[UILabel alloc] init];
        _statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _statusLabel.textColor = [CIVPalette ink];
        _statusLabel.font = [CIVTypography secondaryEmphasis];
        _statusLabel.adjustsFontForContentSizeCategory = YES;
        _statusLabel.textAlignment = NSTextAlignmentCenter;
        _statusLabel.numberOfLines = 0;
        [_panel addSubview:_statusLabel];

        if (determinate) {
            _progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
            _progressView.translatesAutoresizingMaskIntoConstraints = NO;
            _progressView.progressTintColor = [CIVPalette accent];
            _progressView.trackTintColor = [CIVPalette line];
            [_panel addSubview:_progressView];
            [NSLayoutConstraint activateConstraints:@[
                [_panel.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
                [_panel.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
                [_panel.widthAnchor constraintGreaterThanOrEqualToConstant:180],
                [_panel.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.leadingAnchor constant:24],
                [_panel.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-24],
                [_progressView.topAnchor constraintEqualToAnchor:_panel.topAnchor constant:20],
                [_progressView.leadingAnchor constraintEqualToAnchor:_panel.leadingAnchor constant:16],
                [_progressView.trailingAnchor constraintEqualToAnchor:_panel.trailingAnchor constant:-16],
                [_statusLabel.topAnchor constraintEqualToAnchor:_progressView.bottomAnchor constant:12],
                [_statusLabel.leadingAnchor constraintEqualToAnchor:_panel.leadingAnchor constant:12],
                [_statusLabel.trailingAnchor constraintEqualToAnchor:_panel.trailingAnchor constant:-12],
                [_statusLabel.bottomAnchor constraintEqualToAnchor:_panel.bottomAnchor constant:-16]
            ]];
        } else {
            if (@available(iOS 13.0, *)) {
                _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleLarge];
            } else {
                _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
            }
            _spinner.translatesAutoresizingMaskIntoConstraints = NO;
            _spinner.color = [CIVPalette accent];
            [_spinner startAnimating];
            [_panel addSubview:_spinner];
            [NSLayoutConstraint activateConstraints:@[
                [_panel.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
                [_panel.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
                [_panel.widthAnchor constraintGreaterThanOrEqualToConstant:100],
                [_panel.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.leadingAnchor constant:24],
                [_panel.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-24],
                [_panel.heightAnchor constraintGreaterThanOrEqualToConstant:100],
                [_spinner.centerXAnchor constraintEqualToAnchor:_panel.centerXAnchor],
                [_spinner.centerYAnchor constraintEqualToAnchor:_panel.centerYAnchor],
                [_statusLabel.topAnchor constraintEqualToAnchor:_spinner.bottomAnchor constant:8],
                [_statusLabel.leadingAnchor constraintEqualToAnchor:_panel.leadingAnchor constant:12],
                [_statusLabel.trailingAnchor constraintEqualToAnchor:_panel.trailingAnchor constant:-12],
                [_statusLabel.bottomAnchor constraintLessThanOrEqualToAnchor:_panel.bottomAnchor constant:-12]
            ]];
        }
    }
    return self;
}

- (void)setProgress:(float)progress {
    _progress = progress;
    self.progressView.progress = progress;
}

- (void)setStatusText:(NSString *)statusText {
    _statusText = [statusText copy];
    self.statusLabel.text = statusText;
    self.panel.accessibilityLabel = statusText;
}

- (void)hideAnimated:(BOOL)animated {
    void (^remove)(void) = ^{
        [self removeFromSuperview];
    };
    if (animated && !UIAccessibilityIsReduceMotionEnabled()) {
        [UIView animateWithDuration:0.2 animations:^{
            self.alpha = 0;
        } completion:^(BOOL finished) {
            remove();
        }];
    } else {
        remove();
    }
}

@end
