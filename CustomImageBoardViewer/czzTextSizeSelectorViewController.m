//
//  czzTextSizeSelectorViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 21/08/2016.
//  Copyright © 2016 Craig. All rights reserved.
//

#import "czzTextSizeSelectorViewController.h"
#import "CustomImageBoardViewer-Swift.h"

@interface czzTextSizeSelectorViewController ()
@property (nonatomic, strong) NSArray<NSString *> *sizeTitles;
@property (nonatomic, strong) NSArray<NSNumber *> *sampleSizes;
@property (nonatomic, strong) NSMutableArray<UIButton *> *optionButtons;
@property (nonatomic, assign) NSInteger selectedIndex;
@end

@implementation czzTextSizeSelectorViewController

- (void)loadView {
    UIView *rootView = [[UIView alloc] initWithFrame:CGRectZero];
    rootView.backgroundColor = [CIVPalette surface];
    self.view = rootView;

    self.sizeTitles = @[@"默认", @"偏小", @"偏大", @"特大"];
    self.sampleSizes = @[@15, @14, @17, @19];
    self.optionButtons = [NSMutableArray new];

    UIScrollView *scrollView = [[UIScrollView alloc] init];
    scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    scrollView.alwaysBounceVertical = YES;
    [rootView addSubview:scrollView];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 8;
    [scrollView addSubview:stack];

    CIVSheetHeaderView *header = [[CIVSheetHeaderView alloc] initWithTitle:@"字体偏好"
                                                                  subtitle:@"调整帖子和回复的文字大小"
                                                                    target:self
                                                                    action:@selector(cancelAction:)];
    [stack addArrangedSubview:header];

    [stack setCustomSpacing:14 afterView:header];

    NSArray<NSString *> *samples = @[
        @"这是一段帖子正文的默认字号。",
        @"这是一段帖子正文的偏小字号。",
        @"这是一段帖子正文的偏大字号。",
        @"这是一段帖子正文的特大字号。"
    ];
    for (NSInteger index = 0; index < self.sizeTitles.count; index++) {
        NSInteger optionIndex = index;
        UIButton *row = [UIButton buttonWithType:UIButtonTypeCustom];
        row.translatesAutoresizingMaskIntoConstraints = NO;
        row.layer.cornerRadius = 12;
        row.layer.cornerCurve = kCACornerCurveContinuous;
        row.layer.borderWidth = 0.75;
        row.tag = optionIndex;
        row.accessibilityLabel = [NSString stringWithFormat:@"%@字号", self.sizeTitles[index]];
        row.accessibilityTraits = UIAccessibilityTraitButton;
        [row addTarget:self action:@selector(selectOption:) forControlEvents:UIControlEventTouchUpInside];

        UIImageView *checkView = [[UIImageView alloc] initWithImage:[CIVIcon imageWithSystemName:@"checkmark.circle.fill" pointSize:18 weight:UIImageSymbolWeightSemibold]];
        checkView.translatesAutoresizingMaskIntoConstraints = NO;
        checkView.tintColor = [CIVPalette accent];
        checkView.tag = 10;
        [row addSubview:checkView];

        UILabel *titleLabel = [[UILabel alloc] init];
        titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        titleLabel.font = [CIVTypography secondaryEmphasis];
        titleLabel.adjustsFontForContentSizeCategory = YES;
        titleLabel.textColor = [CIVPalette ink];
        titleLabel.text = self.sizeTitles[index];
        titleLabel.tag = 11;
        [row addSubview:titleLabel];

        UILabel *sampleLabel = [[UILabel alloc] init];
        sampleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        sampleLabel.font = [CIVTypography scaledFontWithBaseSize:[self.sampleSizes[index] doubleValue]
                                                          weight:UIFontWeightRegular
                                                       textStyle:UIFontTextStyleBody];
        sampleLabel.adjustsFontForContentSizeCategory = YES;
        sampleLabel.textColor = [CIVPalette secondaryInk];
        sampleLabel.text = samples[index];
        sampleLabel.numberOfLines = 1;
        sampleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        sampleLabel.tag = 12;
        [row addSubview:sampleLabel];

        UIView *separator = [[UIView alloc] init];
        separator.translatesAutoresizingMaskIntoConstraints = NO;
        separator.backgroundColor = [CIVPalette line];
        [row addSubview:separator];

        [NSLayoutConstraint activateConstraints:@[
            [row.heightAnchor constraintGreaterThanOrEqualToConstant:58],
            [checkView.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:12],
            [checkView.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
            [checkView.widthAnchor constraintEqualToConstant:20],
            [checkView.heightAnchor constraintEqualToConstant:20],
            [separator.leadingAnchor constraintEqualToAnchor:checkView.trailingAnchor constant:10],
            [separator.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
            [separator.widthAnchor constraintEqualToConstant:1],
            [separator.topAnchor constraintEqualToAnchor:row.topAnchor constant:10],
            [separator.bottomAnchor constraintEqualToAnchor:row.bottomAnchor constant:-10],
            [titleLabel.leadingAnchor constraintEqualToAnchor:separator.trailingAnchor constant:10],
            [titleLabel.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-12],
            [titleLabel.topAnchor constraintEqualToAnchor:row.topAnchor constant:9],
            [sampleLabel.leadingAnchor constraintEqualToAnchor:titleLabel.leadingAnchor],
            [sampleLabel.trailingAnchor constraintEqualToAnchor:titleLabel.trailingAnchor],
            [sampleLabel.topAnchor constraintEqualToAnchor:titleLabel.bottomAnchor constant:2],
            [row.bottomAnchor constraintGreaterThanOrEqualToAnchor:sampleLabel.bottomAnchor constant:9]
        ]];
        [self.optionButtons addObject:row];
        [stack addArrangedSubview:row];
    }

    CIVButton *doneButton = [CIVButton primaryButtonWithTitle:@"完成" systemImageName:nil];
    [doneButton addTarget:self action:@selector(doneAction:) forControlEvents:UIControlEventTouchUpInside];
    [stack setCustomSpacing:14 afterView:self.optionButtons.lastObject];
    [stack addArrangedSubview:doneButton];

    UILayoutGuide *safeArea = rootView.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scrollView.topAnchor constraintEqualToAnchor:safeArea.topAnchor],
        [scrollView.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor],
        [scrollView.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor],
        [scrollView.bottomAnchor constraintEqualToAnchor:rootView.bottomAnchor],
        [stack.topAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.topAnchor constant:12],
        [stack.leadingAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.trailingAnchor constant:-16],
        [stack.bottomAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.bottomAnchor constant:-24],
        [stack.widthAnchor constraintEqualToAnchor:scrollView.frameLayoutGuide.widthAnchor constant:-32]
    ]];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.selectedIndex = settingCentre.threadTextSize;
    [self updateSelectionAppearance];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [CIVSheet configure:self];
}

- (void)updateSelectionAppearance {
    for (UIButton *button in self.optionButtons) {
        BOOL selected = button.tag == self.selectedIndex;
        button.backgroundColor = selected ? [CIVPalette accentSoft] : [CIVPalette surface2];
        button.layer.borderColor = (selected ? [CIVPalette accent] : [CIVPalette line]).CGColor;
        UIImageView *check = [button viewWithTag:10];
        check.hidden = !selected;
        UILabel *title = [button viewWithTag:11];
        title.textColor = selected ? [CIVPalette accentInk] : [CIVPalette ink];
        button.accessibilityValue = selected ? @"已选中" : nil;
        button.selected = selected;
    }
}

#pragma mark - UI actions

- (IBAction)selectOption:(UIButton *)sender {
    self.selectedIndex = sender.tag;
    [self updateSelectionAppearance];
}

- (IBAction)doneAction:(id)sender {
    if ([self.delegate respondsToSelector:@selector(textSizeSelected:textSize:)]) {
        [self.delegate textSizeSelected:self textSize:(ThreadViewTextSize)self.selectedIndex];
    }
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (IBAction)cancelAction:(id)sender {
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end
