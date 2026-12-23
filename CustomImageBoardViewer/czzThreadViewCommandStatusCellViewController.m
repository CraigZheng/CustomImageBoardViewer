//
//  czzThreadViewCommandStatusCellViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig on 27/08/2015.
//  Copyright (c) 2015 Craig. All rights reserved.
//

#import "czzThreadViewCommandStatusCellViewController.h"
#import "czzSettingsCentre.h"
#import "czzThreadViewManager.h"
#import "CPAutoFillView.h"
#import "CustomImageBoardViewer-Swift.h"

@interface NSObject (czzLoadPreviousPageAction)
- (void)tappedOnLoadPreviousPage:(id)sender;
@end

@interface czzThreadViewCommandStatusCellViewController ()
@property (strong, nonatomic) CIVButton *commandButton;
@property (strong, nonatomic) UILabel *detailLabel;
@end

@implementation czzThreadViewCommandStatusCellViewController

- (void)loadView {
    CPAutoFillView *rootView = [[CPAutoFillView alloc] initWithFrame:CGRectMake(0, 0, 320, 76)];
    rootView.backgroundColor = [CIVPalette surface];
    self.view = rootView;

    CIVButton *commandButton = [CIVButton secondaryButtonWithTitle:@"加载下一页" systemImageName:@"chevron.down"];
    [commandButton addTarget:nil action:@selector(tappedOnLoadPreviousPage:) forControlEvents:UIControlEventTouchUpInside];
    [rootView addSubview:commandButton];
    self.commandButton = commandButton;

    UILabel *detailLabel = [[UILabel alloc] init];
    detailLabel.translatesAutoresizingMaskIntoConstraints = NO;
    detailLabel.font = [CIVTypography caption];
    detailLabel.adjustsFontForContentSizeCategory = YES;
    detailLabel.textColor = [CIVPalette tertiaryInk];
    detailLabel.textAlignment = NSTextAlignmentCenter;
    detailLabel.numberOfLines = 1;
    [rootView addSubview:detailLabel];
    self.detailLabel = detailLabel;

    [NSLayoutConstraint activateConstraints:@[
        [commandButton.topAnchor constraintEqualToAnchor:rootView.topAnchor constant:8],
        [commandButton.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor constant:16],
        [commandButton.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor constant:-16],
        [detailLabel.topAnchor constraintEqualToAnchor:commandButton.bottomAnchor constant:8],
        [detailLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:rootView.leadingAnchor constant:16],
        [detailLabel.trailingAnchor constraintLessThanOrEqualToAnchor:rootView.trailingAnchor constant:-16],
        [detailLabel.centerXAnchor constraintEqualToAnchor:rootView.centerXAnchor],
        [rootView.bottomAnchor constraintGreaterThanOrEqualToAnchor:detailLabel.bottomAnchor constant:12]
    ]];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.cellType = czzThreadViewCommandStatusCellViewTypeLoadMore;
    [self renderContent];
}

- (void)renderContent {
    @try {
        self.view.backgroundColor = [CIVPalette surface];
        NSString *pageString = @"";
        NSString *detailString = nil;
        NSString *title = @"加载下一页";
        BOOL isThreadManager = [self.homeViewManager isKindOfClass:[czzThreadViewManager class]];
        if (isThreadManager) {
            czzThreadViewManager *threadManager = (czzThreadViewManager *)self.homeViewManager;
            NSInteger currentPage = MAX(1, threadManager.threads.lastObject.pageNumber);
            NSInteger totalPages = MAX(1, threadManager.totalPages);
            pageString = [NSString stringWithFormat:@" · 第 %ld / %ld 页", (long)currentPage, (long)totalPages];
            if (self.cellType == czzThreadViewCommandStatusCellViewTypeLoadMore ||
                self.cellType == czzThreadViewCommandStatusCellViewTypeReleaseToLoadMore) {
                NSInteger loaded = 0;
                for (ContentPage *page in threadManager.threads) {
                    NSInteger pageCount = page.displayableThreadCount;
                    if (page.pageNumber == 0 && pageCount > 0) {
                        pageCount -= 1; // Exclude the OP from the reply count.
                    }
                    loaded += MAX(0, pageCount);
                }
                NSInteger total = threadManager.parentThread.responseCount > 0 ? threadManager.parentThread.responseCount : MAX(loaded, 1);
                detailString = [NSString stringWithFormat:@"已显示 %ld / %ld 条回复", (long)loaded, (long)total];
            }
        } else {
            NSInteger currentPage = MAX(1, self.homeViewManager.pageNumber);
            NSInteger totalPages = MAX(1, self.homeViewManager.totalPages);
            if (currentPage < totalPages) {
                pageString = [NSString stringWithFormat:@" · 第 %ld / %ld 页", (long)currentPage, (long)totalPages];
            }
        }

        switch (self.cellType) {
            case czzThreadViewCommandStatusCellViewTypeLoadMore:
                title = [NSString stringWithFormat:@"加载下一页%@", pageString];
                self.commandButton.enabled = YES;
                break;
            case czzThreadViewCommandStatusCellViewTypeReleaseToLoadMore:
                title = [NSString stringWithFormat:@"松开以加载%@", pageString];
                self.commandButton.enabled = YES;
                break;
            case czzThreadViewCommandStatusCellViewTypeNoMore:
                title = isThreadManager ? @"没有更多回复" : @"没有更多内容";
                self.commandButton.enabled = NO;
                break;
            case czzThreadViewCommandStatusCellViewTypeLoading:
                title = @"加载中…";
                self.commandButton.enabled = NO;
                break;
        }
        [self.commandButton setTitleText:title];
        self.detailLabel.text = detailString;
        self.detailLabel.hidden = detailString.length == 0;
    } @catch (NSException *exception) {
        DDLogDebug(@"%@", exception);
    }
}

#pragma mark - Setters

- (void)setCellType:(czzThreadViewCommandStatusCellViewType)cellType {
    _cellType = cellType;
    [self renderContent];
}

+ (instancetype)new {
    return [[self alloc] init];
}

@end
