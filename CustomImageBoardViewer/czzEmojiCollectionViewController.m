//
//  czzEmojiCollectionViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig on 9/01/2014.
//  Copyright (c) 2014 Craig. All rights reserved.
//

#import "czzEmojiCollectionViewController.h"
#import "czzEmojiCollectionViewCell.h"
#import "czzSettingsCentre.h"
#import "CustomImageBoardViewer-Swift.h"

static NSString * const acEmoji = @"acfun_emoji_UTF8";
static NSString * const zhuizhuiEmoji = @"zhuizhui_emoji";

static NSString * const emojiCellIdentifier = @"emoji_collection_cell_identifier";
static NSString * const emoticonCellIdentifier = @"emoticon_collection_view_cell";

static NSInteger const emoticonSegmentedControlIndex = 2;
static NSString * const diceTileTitle = @"骰子 [0,9]";

@interface czzEmojiCollectionViewController () <UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDataSourcePrefetching>
@property (nonatomic, strong) CIVSheetHeaderView *sheetHeaderView;
@property (nonatomic, strong) UISegmentedControl *emojiSelectorSegmentedControl;
@property (nonatomic, strong) UISegmentedControl *emoPackPickerSegmentedControl;
@property (nonatomic, strong) NSLayoutConstraint *emoPackPickerHeightConstraint;
@property (nonatomic, strong) NSArray<NSString *> *emojis;
@property (nonatomic, strong) NSString *emojiSource;
@property (nonatomic, strong) NSArray<NSString *> *emoPack;
@property (nonatomic, strong) NSArray<NSString *> *classicAC;
@property (nonatomic, strong) NSArray<NSString *> *neoAC;
@property (nonatomic, strong) NSArray<NSString *> *reedColor;
@property (nonatomic, strong) NSArray<NSString *> *reedGirl;
@property (nonatomic, assign) BOOL notifyDelegateOnDismiss;
@end

@implementation czzEmojiCollectionViewController
@synthesize emojiCollectionView = _emojiCollectionView;

- (void)loadView {
    UIView *rootView = [[UIView alloc] initWithFrame:CGRectZero];
    rootView.backgroundColor = [CIVPalette surface];
    self.view = rootView;

    CIVSheetHeaderView *header = [[CIVSheetHeaderView alloc] initWithTitle:@"表情"
                                                                  subtitle:@"点按插入到光标位置"
                                                                    target:self
                                                                    action:@selector(cancelAction:)];
    self.sheetHeaderView = header;
    [rootView addSubview:header];

    UISegmentedControl *selector = [[UISegmentedControl alloc] initWithItems:@[@"颜文字", @"表情", @"表情包"]];
    selector.translatesAutoresizingMaskIntoConstraints = NO;
    selector.selectedSegmentIndex = 0;
    [selector addTarget:self action:@selector(selectSourceAction:) forControlEvents:UIControlEventValueChanged];
    [CIVStyle styleSegmentedControl:selector];
    self.emojiSelectorSegmentedControl = selector;
    [rootView addSubview:selector];

    UISegmentedControl *pack = [[UISegmentedControl alloc] initWithItems:@[@"芦苇娘", @"经典AC娘", @"新AC娘", @"彩色芦苇"]];
    pack.translatesAutoresizingMaskIntoConstraints = NO;
    pack.selectedSegmentIndex = 3;
    [pack addTarget:self action:@selector(emoPackSelectionChanged:) forControlEvents:UIControlEventValueChanged];
    [CIVStyle styleSegmentedControl:pack];
    pack.hidden = YES;
    self.emoPackPickerSegmentedControl = pack;
    [rootView addSubview:pack];

    self.emoPackPickerHeightConstraint = [pack.heightAnchor constraintEqualToConstant:0];
    self.emoPackPickerHeightConstraint.active = YES;

    UICollectionViewFlowLayout *flowLayout = [[UICollectionViewFlowLayout alloc] init];
    flowLayout.minimumLineSpacing = 8;
    flowLayout.minimumInteritemSpacing = 8;
    flowLayout.sectionInset = UIEdgeInsetsMake(8, 16, 16, 16);

    UICollectionView *collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:flowLayout];
    collectionView.translatesAutoresizingMaskIntoConstraints = NO;
    collectionView.backgroundColor = [CIVPalette surface];
    collectionView.dataSource = self;
    collectionView.delegate = self;
    collectionView.alwaysBounceVertical = YES;
    [rootView addSubview:collectionView];
    _emojiCollectionView = collectionView;

    UILayoutGuide *safeArea = rootView.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [header.topAnchor constraintEqualToAnchor:safeArea.topAnchor constant:12],
        [header.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor constant:16],
        [header.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor constant:-16],

        [selector.topAnchor constraintEqualToAnchor:header.bottomAnchor constant:10],
        [selector.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor constant:16],
        [selector.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor constant:-16],
        [selector.heightAnchor constraintGreaterThanOrEqualToConstant:44],

        [pack.topAnchor constraintEqualToAnchor:selector.bottomAnchor constant:8],
        [pack.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor constant:16],
        [pack.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor constant:-16],
        self.emoPackPickerHeightConstraint,

        [collectionView.topAnchor constraintEqualToAnchor:pack.bottomAnchor constant:4],
        [collectionView.leadingAnchor constraintEqualToAnchor:rootView.leadingAnchor],
        [collectionView.trailingAnchor constraintEqualToAnchor:rootView.trailingAnchor],
        [collectionView.bottomAnchor constraintEqualToAnchor:rootView.bottomAnchor]
    ]];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [CIVPalette surface];
    [self.emojiCollectionView registerClass:[czzEmojiCollectionViewCell class]
                 forCellWithReuseIdentifier:emojiCellIdentifier];
    [self.emojiCollectionView registerClass:[czzEmoticonCollectionViewCell class]
                 forCellWithReuseIdentifier:emoticonCellIdentifier];
    self.emojiSource = acEmoji;
    self.emoPackPickerSegmentedControl.enabled = settingCentre.shouldShowEmoPackPicker;
    [self emoPackSelectionChanged:nil];
    if ([self.emojiCollectionView respondsToSelector:@selector(setPrefetchDataSource:)]) {
        self.emojiCollectionView.prefetchDataSource = self;
    }
    [self.emojiCollectionView reloadData];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [CIVSheet configure:self];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (self.notifyDelegateOnDismiss) {
        self.notifyDelegateOnDismiss = NO;
        id<czzEmojiCollectionViewControllerDelegate> delegate = self.delegate;
        if ([delegate respondsToSelector:@selector(emojiPickerDidCancel)]) {
            [delegate emojiPickerDidCancel];
        }
    }
}

#pragma mark - Data source

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    NSInteger dataCount = self.emojiSelectorSegmentedControl.selectedSegmentIndex == emoticonSegmentedControlIndex
        ? self.emoPack.count
        : self.emojis.count;
    return dataCount + 1;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.row == 0) {
        czzEmojiCollectionViewCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:emojiCellIdentifier forIndexPath:indexPath];
        cell.emojiLabel.text = diceTileTitle;
        cell.accessibilityIdentifier = @"composer.dice.tile";
        cell.accessibilityLabel = diceTileTitle;
        cell.isAccessibilityElement = YES;
        return cell;
    }
    NSInteger dataRow = indexPath.row - 1;
    if (self.emojiSelectorSegmentedControl.selectedSegmentIndex == emoticonSegmentedControlIndex) {
        czzEmoticonCollectionViewCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:emoticonCellIdentifier forIndexPath:indexPath];
        if (dataRow >= 0 && dataRow < (NSInteger)self.emoPack.count) {
            [cell.iconView setImage:[UIImage imageNamed:self.emoPack[dataRow]]];
        }
        return cell;
    }
    czzEmojiCollectionViewCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:emojiCellIdentifier forIndexPath:indexPath];
    cell.accessibilityIdentifier = nil;
    cell.accessibilityLabel = nil;
    cell.isAccessibilityElement = NO;
    if (dataRow >= 0 && dataRow < (NSInteger)self.emojis.count) {
        cell.emojiLabel.text = self.emojis[dataRow];
    }
    return cell;
}

- (CGSize)collectionView:(UICollectionView *)collectionView
                 layout:(UICollectionViewLayout *)collectionViewLayout
 sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat width = CGRectGetWidth(collectionView.bounds);
    if (width <= 0) {
        width = CGRectGetWidth(self.view.bounds) ?: 393;
    }
    CGFloat available = width - 32 - 24;
    CGFloat itemWidth = floor(available / 4);
    itemWidth = MAX(54, MIN(itemWidth, 110));
    CGFloat height = self.emojiSelectorSegmentedControl.selectedSegmentIndex == emoticonSegmentedControlIndex ? itemWidth : 56;
    return CGSizeMake(itemWidth, height);
}

#pragma mark - Prefetching

- (void)collectionView:(UICollectionView *)collectionView prefetchItemsAtIndexPaths:(NSArray<NSIndexPath *> *)indexPaths {
    if (self.emojiSelectorSegmentedControl.selectedSegmentIndex == emoticonSegmentedControlIndex) {
        for (NSIndexPath *indexPath in indexPaths) {
            NSInteger dataRow = indexPath.row - 1;
            if (dataRow >= 0 && dataRow < (NSInteger)self.emoPack.count) {
                [UIImage imageNamed:self.emoPack[dataRow]];
            }
        }
    }
}

#pragma mark - Delegate

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.row == 0) {
        if ([self.delegate respondsToSelector:@selector(diceSelected)]) {
            [self.delegate diceSelected];
        }
        return;
    }
    NSInteger dataRow = indexPath.row - 1;
    if (self.emojiSelectorSegmentedControl.selectedSegmentIndex == emoticonSegmentedControlIndex) {
        if (dataRow >= 0 && dataRow < (NSInteger)self.emoPack.count) {
            UIImage *image = [UIImage imageNamed:self.emoPack[dataRow]];
            if (image) {
                [self.delegate emoticonSelected:image];
            }
        }
    } else if (dataRow >= 0 && dataRow < (NSInteger)self.emojis.count) {
        [self.delegate emojiSelected:self.emojis[dataRow]];
    }
}

#pragma mark - Actions

- (IBAction)emoPackSelectionChanged:(id)sender {
    switch (self.emoPackPickerSegmentedControl.selectedSegmentIndex) {
        case 0:
            self.emoPack = self.reedGirl;
            break;
        case 1:
            self.emoPack = self.classicAC;
            break;
        case 2:
            self.emoPack = self.neoAC;
            break;
        case 3:
        default:
            self.emoPack = self.reedColor;
            break;
    }
    [self.emojiCollectionView reloadData];
}

- (IBAction)cancelAction:(id)sender {
    self.notifyDelegateOnDismiss = YES;
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (IBAction)selectSourceAction:(id)sender {
    self.emojis = nil;
    if (self.emojiSelectorSegmentedControl.selectedSegmentIndex == 0) {
        self.emojiSource = acEmoji;
    } else if (self.emojiSelectorSegmentedControl.selectedSegmentIndex == 1) {
        self.emojiSource = zhuizhuiEmoji;
    }
    BOOL isEmoticonSelected = self.emojiSelectorSegmentedControl.selectedSegmentIndex == emoticonSegmentedControlIndex;
    if (isEmoticonSelected) {
        self.emoPackPickerHeightConstraint.constant = 44;
        self.emoPackPickerSegmentedControl.hidden = NO;
    } else {
        self.emoPackPickerHeightConstraint.constant = 0;
        self.emoPackPickerSegmentedControl.hidden = YES;
    }
    [self.emojiCollectionView reloadData];
}

#pragma mark - Data

- (NSArray *)readyEmoji {
    NSMutableArray *tempEmojis = [NSMutableArray new];
    NSString *emojiFile = [[NSBundle mainBundle] pathForResource:self.emojiSource ofType:@"txt"];
    NSError *error;
    NSString *emojiFileContent = [NSString stringWithContentsOfFile:emojiFile encoding:NSUTF8StringEncoding error:&error];
    if (error) {
        DDLogDebug(@"%@", error);
    }
    NSArray *lines = [emojiFileContent componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    for (NSString *line in lines) {
        if (line.length != 0) {
            [tempEmojis addObject:line];
        }
    }
    return tempEmojis;
}

- (NSArray *)emojis {
    if (!_emojis) {
        _emojis = [self readyEmoji];
    }
    return _emojis;
}

- (NSArray<NSString *> *)classicAC {
    if (!_classicAC) {
        _classicAC = [self emoPackWithFormat:@"ac-classic%ld.png" quantity:54];
    }
    return _classicAC;
}

- (NSArray<NSString *> *)neoAC {
    if (!_neoAC) {
        _neoAC = [self emoPackWithFormat:@"ac-new%ld.png" quantity:95];
    }
    return _neoAC;
}

- (NSArray<NSString *> *)reedColor {
    if (!_reedColor) {
        _reedColor = [self emoPackWithFormat:@"reed-color%ld.png" quantity:105];
    }
    return _reedColor;
}

- (NSArray<NSString *> *)reedGirl {
    if (!_reedGirl) {
        _reedGirl = [self emoPackWithFormat:@"reed-classic%ld.png" quantity:106];
    }
    return _reedGirl;
}

- (NSArray<NSString *> *)emoPackWithFormat:(NSString *)format quantity:(NSInteger)quantity {
    NSMutableArray<NSString *> *imageNames = [NSMutableArray new];
    for (NSInteger i = 1; i <= quantity; i++) {
        NSString *name = [NSString stringWithFormat:format, (long)i];
        if (name) {
            [imageNames addObject:name];
        }
    }
    return imageNames;
}

@end
