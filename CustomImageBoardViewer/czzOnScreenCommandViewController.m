//
//  czzOnScreenCommandViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig on 30/05/2014.
//  Copyright (c) 2014 Craig. All rights reserved.
//

#import "czzOnScreenCommandViewController.h"
#import "czzAppDelegate.h"
#import "czzThreadTableView.h"
#import "CustomImageBoardViewer-Swift.h"

@interface czzOnScreenCommandViewController ()
@property NSTimer *timeoutTimer;
@end

@implementation czzOnScreenCommandViewController
@synthesize upperButton;
@synthesize bottomButton;
@synthesize timeoutInterval;
@synthesize timeoutTimer;
@synthesize size;

static CGFloat const kQuickScrollWidth = 176;
static CGFloat const kQuickScrollHeight = 48;
static CGFloat const kQuickScrollInset = 10;
static CGFloat const kQuickScrollToolbarSpacing = 16;

- (void)loadView {
    UIView *rootView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, kQuickScrollWidth, kQuickScrollHeight)];
    rootView.backgroundColor = [UIColor clearColor];
    self.view = rootView;
    self.edgesForExtendedLayout = UIRectEdgeNone;

    CIVCardView *capsule = [[CIVCardView alloc] initWithCornerRadius:kQuickScrollHeight / 2];
    capsule.translatesAutoresizingMaskIntoConstraints = NO;
    capsule.backgroundColor = [CIVPalette surface];
    [CIVStyle applyCardShadow:capsule];
    [rootView addSubview:capsule];

    CIVToolbarButton *upButton = [[CIVToolbarButton alloc] initWithTitle:@"顶部"
                                                       systemImageName:@"chevron.up"
                                                                target:self
                                                                action:@selector(upButtonAction:)];
    [upButton setAccentStyle:NO];
    upButton.accessibilityLabel = @"滚动到顶部";
    [rootView addSubview:upButton];
    self.upperButton = upButton;

    CIVToolbarButton *downButton = [[CIVToolbarButton alloc] initWithTitle:@"底部"
                                                         systemImageName:@"chevron.down"
                                                                  target:self
                                                                  action:@selector(bottomButtonAction:)];
    [downButton setAccentStyle:NO];
    downButton.accessibilityLabel = @"滚动到底部";
    [rootView addSubview:downButton];
    self.bottomButton = downButton;

    [NSLayoutConstraint activateConstraints:@[
        [capsule.topAnchor constraintEqualToAnchor:rootView.topAnchor],
        [capsule.bottomAnchor constraintEqualToAnchor:rootView.bottomAnchor],
        [capsule.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor],
        [capsule.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor],

        [upButton.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor],
        [upButton.topAnchor constraintEqualToAnchor:rootView.topAnchor],
        [upButton.bottomAnchor constraintEqualToAnchor:rootView.bottomAnchor],
        [upButton.widthAnchor constraintEqualToAnchor:rootView.widthAnchor multiplier:0.5],

        [downButton.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor],
        [downButton.topAnchor constraintEqualToAnchor:rootView.topAnchor],
        [downButton.bottomAnchor constraintEqualToAnchor:rootView.bottomAnchor],
        [downButton.widthAnchor constraintEqualToAnchor:rootView.widthAnchor multiplier:0.5]
    ]];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    timeoutInterval = 2.0;
    self.view.layer.cornerRadius = kQuickScrollHeight / 2;
    self.view.layer.cornerCurve = kCACornerCurveContinuous;
    [self hide];
}

- (void)upButtonAction:(id)sender {
    [self.delegate onScreenCommandTapOnUp:self];
    [self updateTimer];
}

- (void)bottomButtonAction:(id)sender {
    [self.delegate onScreenCommandTapOnDown:self];
    [self updateTimer];
}

- (void)show {
    if (self.view.hidden) {
        size = CGSizeMake(kQuickScrollWidth, kQuickScrollHeight);
        if (!self.view.superview) {
            [AppDelegate.window addSubview:self.view];
        }
        [self updateFrame];
        self.view.hidden = NO;
    }
    [self updateTimer];
}

- (void)hide {
    self.view.hidden = YES;
}

- (void)updateTimer {
    if (timeoutTimer.isValid) {
        [timeoutTimer invalidate];
    }
    timeoutTimer = [NSTimer scheduledTimerWithTimeInterval:timeoutInterval
                                                    target:self
                                                  selector:@selector(hide)
                                                  userInfo:nil
                                                   repeats:NO];
}

- (void)updateFrame {
    if (UIInterfaceOrientationIsPortrait(NavigationManager.delegate.interfaceOrientation)) {
        [self updateVerticalFrame];
    } else {
        [self updateHorizontalFrame];
    }
}

- (UIEdgeInsets)containerInsets {
    UIView *container = self.view.superview ?: AppDelegate.window;
    if (@available(iOS 11.0, *)) {
        return container.safeAreaInsets;
    }
    return UIEdgeInsetsZero;
}

- (void)updateVerticalFrame {
    UIView *container = self.view.superview ?: AppDelegate.window;
    CGRect bounds = container.bounds;
    UIEdgeInsets insets = [self containerInsets];
    size = CGSizeMake(kQuickScrollWidth, kQuickScrollHeight);
    CGFloat x = (CGRectGetWidth(bounds) - size.width) / 2;
    CGFloat y = [self bottomYForSize:size container:container bounds:bounds insets:insets];
    self.view.frame = CGRectMake(x, y, size.width, size.height);
}

- (void)updateHorizontalFrame {
    UIView *container = self.view.superview ?: AppDelegate.window;
    CGRect bounds = container.bounds;
    UIEdgeInsets insets = [self containerInsets];
    size = CGSizeMake(kQuickScrollWidth, kQuickScrollHeight);
    CGFloat x = CGRectGetWidth(bounds) - size.width - insets.right - kQuickScrollInset;
    CGFloat y = [self bottomYForSize:size container:container bounds:bounds insets:insets];
    self.view.frame = CGRectMake(x, y, size.width, size.height);
}

- (CGFloat)bottomYForSize:(CGSize)size container:(UIView *)container bounds:(CGRect)bounds insets:(UIEdgeInsets)insets {
    CGFloat y = CGRectGetHeight(bounds) - size.height - insets.bottom - kQuickScrollInset;
    // The root navigation toolbar floats inside the safe area, so anchoring to
    // the safe-area bottom leaves the capsule sitting on top of the tab labels.
    UINavigationController *nav = [self hostNavigationController];
    if (nav && !nav.toolbarHidden && nav.toolbar && !nav.toolbar.hidden) {
        CGFloat barTop = [self bottomBarTopInContainer:container navigationController:nav];
        if (barTop < CGFLOAT_MAX) {
            y = MIN(y, barTop - size.height - kQuickScrollToolbarSpacing);
        } else if (insets.bottom > 0) {
            // Fallback for a standard bottom toolbar when the bar is hosted
            // outside the navigation view hierarchy.
            y = MIN(y, CGRectGetHeight(bounds) - size.height - insets.bottom - 49 - kQuickScrollToolbarSpacing);
        }
    }
    return MAX(y, insets.top);
}

- (CGFloat)bottomBarTopInContainer:(UIView *)container navigationController:(UINavigationController *)nav {
    CGFloat height = CGRectGetHeight(nav.view.bounds);
    CGFloat bestTop = CGFLOAT_MAX;
    if (nav.toolbar.window && !nav.toolbar.hidden && nav.toolbar.bounds.size.height > 0) {
        CGRect rect = [nav.toolbar convertRect:nav.toolbar.bounds toView:container];
        if (CGRectGetMinY(rect) > CGRectGetHeight(container.bounds) * 0.5) {
            bestTop = CGRectGetMinY(rect);
        }
    }
    // iOS 26 hosts the bottom toolbar in a floating bar container instead of
    // attaching `navigationController.toolbar` to the view hierarchy. Walk that
    // container for the visible bar surface in the bottom half of the screen.
    UIView *floatingContainer = nil;
    for (UIView *subview in nav.view.subviews) {
        if ([NSStringFromClass(subview.class) containsString:@"FloatingBar"]) {
            floatingContainer = subview;
            break;
        }
    }
    if (floatingContainer) {
        NSMutableArray<UIView *> *pending = [NSMutableArray arrayWithObject:floatingContainer];
        while (pending.count) {
            UIView *view = pending.lastObject;
            [pending removeLastObject];
            if (view.hidden || view.alpha < 0.05) {
                continue;
            }
            CGRect frame = [view convertRect:view.bounds toView:nav.view];
            if (CGRectGetWidth(frame) >= CGRectGetWidth(nav.view.bounds) * 0.5 &&
                CGRectGetHeight(frame) >= 24 &&
                CGRectGetHeight(frame) <= height * 0.4 &&
                CGRectGetMinY(frame) >= height * 0.5) {
                CGRect rect = [view convertRect:view.bounds toView:container];
                bestTop = MIN(bestTop, CGRectGetMinY(rect));
            }
            [pending addObjectsFromArray:view.subviews];
        }
    }
    return bestTop;
}

- (UINavigationController *)hostNavigationController {
    UIWindow *window = self.view.window ?: AppDelegate.window;
    UIViewController *controller = window.rootViewController;
    while (controller.presentedViewController) {
        controller = controller.presentedViewController;
    }
    if ([controller isKindOfClass:[UINavigationController class]]) {
        return (UINavigationController *)controller;
    }
    return controller.navigationController;
}

#pragma mark - setter

- (void)setDelegate:(czzThreadTableView<czzOnScreenCommandViewControllerDelegate> *)delegate {
    _delegate = delegate;
    if (delegate.superview) {
        [delegate.superview addSubview:self.view];
    }
}

+ (instancetype)new {
    return [[self alloc] init];
}

@end
