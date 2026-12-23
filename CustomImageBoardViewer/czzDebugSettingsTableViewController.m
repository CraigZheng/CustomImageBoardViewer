//
//  czzDebugSettingsTableViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig on 22/12/2015.
//  Copyright © 2015 Craig. All rights reserved.
//

#import "czzDebugSettingsTableViewController.h"
#import "czzSettingsCentre.h"
#import "CustomImageBoardViewer-Swift.h"

static NSString * const kDebugSettingCellIdentifier = @"CIVDebugSettingCell";

@interface CIVDebugSettingCell : UITableViewCell
@property (strong, nonatomic) UILabel *keyLabel;
@property (strong, nonatomic) UITextView *valueView;
- (void)configureWithKey:(NSString *)key value:(NSString *)value;
@end

@implementation CIVDebugSettingCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.backgroundColor = [CIVPalette surface];
        self.contentView.backgroundColor = [CIVPalette surface];
        self.selectionStyle = UITableViewCellSelectionStyleNone;

        _keyLabel = [[UILabel alloc] init];
        _keyLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _keyLabel.font = [CIVTypography mono];
        _keyLabel.adjustsFontForContentSizeCategory = YES;
        _keyLabel.textColor = [CIVPalette ink];
        _keyLabel.numberOfLines = 0;
        [self.contentView addSubview:_keyLabel];

        _valueView = [[UITextView alloc] init];
        _valueView.translatesAutoresizingMaskIntoConstraints = NO;
        _valueView.editable = NO;
        _valueView.selectable = YES;
        _valueView.scrollEnabled = NO;
        _valueView.backgroundColor = [UIColor clearColor];
        _valueView.textContainerInset = UIEdgeInsetsZero;
        _valueView.textContainer.lineFragmentPadding = 0;
        _valueView.font = [CIVTypography monoSmall];
        _valueView.adjustsFontForContentSizeCategory = YES;
        _valueView.textColor = [CIVPalette secondaryInk];
        _valueView.dataDetectorTypes = UIDataDetectorTypeLink;
        _valueView.linkTextAttributes = @{
            NSForegroundColorAttributeName: [CIVPalette accentInk],
            NSUnderlineStyleAttributeName: @(NSUnderlineStyleSingle)
        };
        _valueView.tintColor = [CIVPalette accentInk];
        [_valueView setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisVertical];
        [self.contentView addSubview:_valueView];

        [NSLayoutConstraint activateConstraints:@[
            [_keyLabel.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:10],
            [_keyLabel.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:14],
            [_keyLabel.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-14],
            [_valueView.topAnchor constraintEqualToAnchor:_keyLabel.bottomAnchor constant:3],
            [_valueView.leadingAnchor constraintEqualToAnchor:_keyLabel.leadingAnchor],
            [_valueView.trailingAnchor constraintEqualToAnchor:_keyLabel.trailingAnchor],
            [_valueView.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-10]
        ]];
    }
    return self;
}

- (void)configureWithKey:(NSString *)key value:(NSString *)value {
    self.keyLabel.text = key;
    self.valueView.text = value ?: @"nil";
    self.accessibilityLabel = [NSString stringWithFormat:@"%@，%@", key, value ?: @"nil"];
}

@end

@interface czzDebugSettingsTableViewController () <UITextFieldDelegate>
@property (nonatomic, copy) NSArray<NSString *> *propertyKeys;
@property (nonatomic, copy) NSArray<NSString *> *filteredKeys;
@property (strong, nonatomic) CIVTextField *searchField;
@property (strong, nonatomic) UIView *headerView;
@end

@implementation czzDebugSettingsTableViewController

- (instancetype)init {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"DEBUG 设置";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.tableView.backgroundColor = [CIVPalette canvas];
    self.tableView.separatorColor = [CIVPalette line];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 68;
    [self.tableView registerClass:[CIVDebugSettingCell class] forCellReuseIdentifier:kDebugSettingCellIdentifier];

    NSDictionary *properties = [NSObject classPropsFor:[settingCentre class]];
    self.propertyKeys = [properties.allKeys sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
    self.filteredKeys = self.propertyKeys;

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 140)];
    header.backgroundColor = [CIVPalette canvas];
    CIVCalloutView *warning = [CIVCalloutView warningCalloutWithText:@"仅 DEBUG 构建可用。Release 4.45 的「设置」页不会显示这个入口。"];
    [header addSubview:warning];
    CIVTextField *search = [[CIVTextField alloc] initWithPlaceholder:@"筛选配置项" systemImageName:@"magnifyingglass"];
    search.autocorrectionType = UITextAutocorrectionTypeNo;
    search.autocapitalizationType = UITextAutocapitalizationTypeNone;
    search.returnKeyType = UIReturnKeyDone;
    search.delegate = self;
    [search addTarget:self action:@selector(searchChanged:) forControlEvents:UIControlEventEditingChanged];
    [header addSubview:search];
    self.searchField = search;
    self.headerView = header;
    [NSLayoutConstraint activateConstraints:@[
        [warning.topAnchor constraintEqualToAnchor:header.topAnchor constant:10],
        [warning.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:16],
        [warning.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-16],
        [search.topAnchor constraintEqualToAnchor:warning.bottomAnchor constant:10],
        [search.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:16],
        [search.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-16],
        [search.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-8]
    ]];
    self.tableView.tableHeaderView = header;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.view.backgroundColor = [CIVPalette canvas];
    self.tableView.backgroundColor = [CIVPalette canvas];
    [self.tableView reloadData];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.headerView && CGRectGetWidth(self.tableView.bounds) > 0) {
        CGFloat width = CGRectGetWidth(self.tableView.bounds);
        CGSize size = [self.headerView systemLayoutSizeFittingSize:CGSizeMake(width, 0)
                                       withHorizontalFittingPriority:UILayoutPriorityRequired
                                             verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
        if (CGRectGetWidth(self.headerView.frame) != width || fabs(CGRectGetHeight(self.headerView.frame) - size.height) > 0.5) {
            self.headerView.frame = CGRectMake(0, 0, width, size.height);
            self.tableView.tableHeaderView = self.headerView;
        }
    }
}

- (void)searchChanged:(UITextField *)sender {
    NSString *query = [sender.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].lowercaseString;
    if (!query.length) {
        self.filteredKeys = self.propertyKeys;
    } else {
        NSMutableArray<NSString *> *filtered = [NSMutableArray new];
        for (NSString *key in self.propertyKeys) {
            id value = [settingCentre valueForKey:key];
            NSString *valueString = [NSString stringWithFormat:@"%@", value];
            if ([key.lowercaseString containsString:query] || [valueString.lowercaseString containsString:query]) {
                [filtered addObject:key];
            }
        }
        self.filteredKeys = filtered;
    }
    [self.tableView reloadData];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

#pragma mark - Table view

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.filteredKeys.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return @"当前配置";
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return @"配置会随远端设置更新，请以实际运行值为准。";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    CIVDebugSettingCell *cell = [tableView dequeueReusableCellWithIdentifier:kDebugSettingCellIdentifier forIndexPath:indexPath];
    NSString *key = self.filteredKeys[indexPath.row];
    id value = [settingCentre valueForKey:key];
    NSString *valueString;
    if ([value isKindOfClass:[NSString class]]) {
        valueString = value;
    } else if ([value isKindOfClass:[NSNumber class]]) {
        valueString = [value stringValue];
    } else if (value) {
        valueString = [value description];
    } else {
        valueString = @"nil";
    }
    [cell configureWithKey:key value:valueString];
    return cell;
}

@end
