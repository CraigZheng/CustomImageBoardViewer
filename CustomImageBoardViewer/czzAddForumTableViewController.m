//
//  czzAddForumTableViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 24/08/2016.
//  Copyright © 2016 Craig. All rights reserved.
//

#import "czzAddForumTableViewController.h"
#import "czzForum.h"
#import "czzForumManager.h"
#import "SlideNavigationController.h"
#import "CustomImageBoardViewer-Swift.h"

static NSString * const kCustomForumCellIdentifier = @"custom_forum_cell";

@interface czzAddForumTableViewController () <UITextFieldDelegate>
@property (strong, nonatomic) UITextField *forumNameTextField;
@property (strong, nonatomic) UITextField *forumIDTextField;
@property (strong, nonatomic) NSString *forumName;
@property (assign, nonatomic) NSInteger forumID;
@property (strong, nonatomic) CIVEmptyStateView *emptyView;
@property (strong, nonatomic) UIView *footerView;
@end

@implementation czzAddForumTableViewController

- (instancetype)initWithStyle:(UITableViewStyle)style {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.backgroundColor = [CIVPalette canvas];
    self.tableView.separatorColor = [CIVPalette line];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 56;
    [self.tableView registerClass:[UITableViewCell class] forCellReuseIdentifier:kCustomForumCellIdentifier];
    self.navigationItem.title = @"自定义板块";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;

    UIButton *closeControl = [UIButton buttonWithType:UIButtonTypeSystem];
    closeControl.frame = CGRectMake(0, 0, 36, 36);
    [closeControl setImage:[CIVIcon imageWithSystemName:@"xmark" pointSize:15 weight:UIImageSymbolWeightSemibold] forState:UIControlStateNormal];
    closeControl.tintColor = [CIVPalette accent];
    closeControl.accessibilityLabel = @"关闭自定义板块管理";
    [closeControl addTarget:self action:@selector(cancelButtonAction:) forControlEvents:UIControlEventTouchUpInside];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:closeControl];

    UIBarButtonItem *editItem = [[UIBarButtonItem alloc] initWithTitle:@"编辑"
                                                                 style:UIBarButtonItemStylePlain
                                                                target:self
                                                                action:@selector(editButtonAction:)];
    editItem.accessibilityLabel = @"编辑自定义板块";
    self.navigationItem.rightBarButtonItem = editItem;

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 78)];
    header.backgroundColor = [CIVPalette canvas];
    CIVCalloutView *callout = [CIVCalloutView infoCalloutWithText:@"4.45 版本中板块切换分段控件已移除，此页面暂不可从界面进入；这里保留完整流程供设计参考。"];
    [header addSubview:callout];
    [NSLayoutConstraint activateConstraints:@[
        [callout.topAnchor constraintEqualToAnchor:header.topAnchor constant:8],
        [callout.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:16],
        [callout.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-16],
        [callout.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-4]
    ]];
    self.tableView.tableHeaderView = header;

    self.emptyView = [CIVEmptyStateView emptyStateWithSymbol:@"square.grid.2x2"
                                                        title:@"还没有自定义板块"
                                                      message:@"添加后可以在侧边栏快速进入，适合常看的冷门或自建板块。"
                                                  actionTitle:@"添加自定义板块"
                                                 actionSymbol:@"plus"
                                                       target:self
                                                       action:@selector(addButtonAction:)];
    self.emptyView.translatesAutoresizingMaskIntoConstraints = YES;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.view.backgroundColor = [CIVPalette canvas];
    self.tableView.backgroundColor = [CIVPalette canvas];
    [self updateContentState];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    UIView *header = self.tableView.tableHeaderView;
    if (header && CGRectGetWidth(self.tableView.bounds) > 0) {
        CGFloat width = CGRectGetWidth(self.tableView.bounds);
        CGSize size = [header systemLayoutSizeFittingSize:CGSizeMake(width, 0)
                             withHorizontalFittingPriority:UILayoutPriorityRequired
                                   verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
        if (CGRectGetWidth(header.frame) != width || fabs(CGRectGetHeight(header.frame) - size.height) > 0.5) {
            header.frame = CGRectMake(0, 0, width, size.height);
            self.tableView.tableHeaderView = header;
        }
    }
    self.emptyView.frame = self.tableView.bounds;
}

- (void)updateContentState {
    BOOL empty = [czzForumManager sharedManager].customForums.count == 0;
    if (empty) {
        self.emptyView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.tableView.backgroundView = self.emptyView;
        self.tableView.tableFooterView = nil;
    } else {
        self.tableView.backgroundView = nil;
        UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 86)];
        footer.backgroundColor = [CIVPalette canvas];
        CIVButton *addButton = [CIVButton primaryButtonWithTitle:@"添加自定义板块" systemImageName:@"plus"];
        [addButton addTarget:self action:@selector(addButtonAction:) forControlEvents:UIControlEventTouchUpInside];
        [footer addSubview:addButton];
        [NSLayoutConstraint activateConstraints:@[
            [addButton.topAnchor constraintEqualToAnchor:footer.topAnchor constant:12],
            [addButton.leadingAnchor constraintEqualToAnchor:footer.leadingAnchor constant:16],
            [addButton.trailingAnchor constraintEqualToAnchor:footer.trailingAnchor constant:-16],
            [addButton.bottomAnchor constraintLessThanOrEqualToAnchor:footer.bottomAnchor constant:-8]
        ]];
        self.footerView = footer;
        self.tableView.tableFooterView = footer;
    }
    [self.tableView reloadData];
}

#pragma mark - Table view

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return [czzForumManager sharedManager].customForums.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kCustomForumCellIdentifier forIndexPath:indexPath];
    cell.backgroundColor = [CIVPalette surface];
    cell.textLabel.font = [CIVTypography body];
    cell.textLabel.adjustsFontForContentSizeCategory = YES;
    cell.textLabel.textColor = [CIVPalette ink];
    cell.accessoryType = UITableViewCellAccessoryNone;
    czzForum *forum = [czzForumManager sharedManager].customForums[indexPath.row];
    cell.textLabel.text = [NSString stringWithFormat:@"%@  ·  ID %ld", forum.name, (long)forum.forumID];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return YES;
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        czzForum *forum = [czzForumManager sharedManager].customForums[indexPath.row];
        [[czzForumManager sharedManager] removeCustomForum:forum];
        [self updateContentState];
    }
}

#pragma mark - UI actions

- (IBAction)cancelButtonAction:(id)sender {
    if (self.navigationController.viewControllers.count > 1) {
        [self.navigationController popViewControllerAnimated:YES];
    } else {
        [self dismissViewControllerAnimated:YES completion:nil];
    }
}

- (IBAction)editButtonAction:(id)sender {
    [self.tableView setEditing:!self.tableView.editing animated:YES];
}

- (IBAction)addButtonAction:(id)sender {
    self.forumID = 0;
    self.forumName = nil;
    self.forumIDTextField = self.forumNameTextField = nil;
    UIAlertController *alertController = [UIAlertController alertControllerWithTitle:@"自定义板块" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alertController addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull textField) {
        textField.placeholder = @"请输入名称";
        [textField addTarget:self action:@selector(textFieldDidChange:) forControlEvents:UIControlEventEditingChanged];
        self.forumNameTextField = textField;
    }];
    [alertController addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull textField) {
        textField.placeholder = @"请输入 ID";
        textField.keyboardType = UIKeyboardTypeNumberPad;
        [textField addTarget:self action:@selector(textFieldDidChange:) forControlEvents:UIControlEventEditingChanged];
        self.forumIDTextField = textField;
    }];
    [alertController addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        if (self.forumName.length) {
            [[czzForumManager sharedManager] addCustomForumWithName:self.forumName forumID:self.forumID];
            [self updateContentState];
        }
    }]];
    [alertController addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alertController animated:YES completion:nil];
}

- (void)textFieldDidChange:(UITextField *)sender {
    if (sender == self.forumNameTextField) {
        self.forumName = sender.text;
    } else if (sender == self.forumIDTextField) {
        self.forumID = sender.text.integerValue;
    }
}

@end
