//
//  czzAccountLoginViewController.m
//  CustomImageBoardViewer
//

#import "czzAccountLoginViewController.h"
#import "czzAccountClient.h"
#import "czzCookieManager.h"
#import "czzBannerNotificationUtil.h"
#import "CustomImageBoardViewer-Swift.h"

@interface czzAccountCookiesViewController : UITableViewController
@end

@interface czzAccountLoginViewController ()
@property (nonatomic, strong) UITextField *emailField;
@property (nonatomic, strong) UITextField *passwordField;
@property (nonatomic, strong) UITextField *captchaField;
@property (nonatomic, strong) UIImageView *captchaView;
@property (nonatomic, strong) CIVButton *loginButton;
@property (nonatomic, strong) UILabel *statusLabel;
@end

@implementation czzAccountLoginViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"账号登录";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.view.backgroundColor = [CIVPalette canvas];
    [self buildLayout];
    __weak typeof(self) weakSelf = self;
    [[czzAccountClient sharedClient] fetchLoginFormWithCompletion:^(NSDictionary<NSString *,NSString *> *hiddenFields, NSError *error) {
        // Hidden CSRF fields are cached by the client and merged into login
        // POSTs. Fetch the captcha after the login form so both share the same
        // session state.
        [weakSelf loadCaptcha];
    }];
}

- (void)buildLayout {
    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.alwaysBounceVertical = YES;
    [self.view addSubview:scroll];
    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    [scroll addSubview:stack];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:20],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-20],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-40]
    ]];

    UILabel *hint = [[UILabel alloc] init];
    hint.font = [CIVTypography secondary];
    hint.adjustsFontForContentSizeCategory = YES;
    hint.textColor = [CIVPalette secondaryInk];
    hint.numberOfLines = 0;
    hint.text = @"使用 X岛 账号登录后，可以查看、切换、申请与删除账号下的饼干。";
    [stack addArrangedSubview:hint];

    self.emailField = [self makeFieldWithPlaceholder:@"邮箱" secure:NO keyboard:UIKeyboardTypeEmailAddress];
    [stack addArrangedSubview:self.emailField];
    self.passwordField = [self makeFieldWithPlaceholder:@"密码" secure:YES keyboard:UIKeyboardTypeDefault];
    [stack addArrangedSubview:self.passwordField];

    UIStackView *captchaRow = [[UIStackView alloc] init];
    captchaRow.axis = UILayoutConstraintAxisHorizontal;
    captchaRow.spacing = 8;
    captchaRow.alignment = UIStackViewAlignmentCenter;
    self.captchaField = [self makeFieldWithPlaceholder:@"验证码" secure:NO keyboard:UIKeyboardTypeDefault];
    [captchaRow addArrangedSubview:self.captchaField];
    self.captchaView = [[UIImageView alloc] init];
    self.captchaView.translatesAutoresizingMaskIntoConstraints = NO;
    self.captchaView.contentMode = UIViewContentModeScaleAspectFit;
    self.captchaView.backgroundColor = [CIVPalette surface2];
    self.captchaView.layer.cornerRadius = 8;
    self.captchaView.clipsToBounds = YES;
    self.captchaView.userInteractionEnabled = YES;
    [self.captchaView addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(loadCaptcha)]];
    [self.captchaView.widthAnchor constraintEqualToConstant:110].active = YES;
    [self.captchaView.heightAnchor constraintEqualToConstant:44].active = YES;
    [captchaRow addArrangedSubview:self.captchaView];
    [stack addArrangedSubview:captchaRow];

    self.loginButton = [CIVButton primaryButtonWithTitle:@"登录" systemImageName:@"person.crop.circle.badge.checkmark"];
    [self.loginButton addTarget:self action:@selector(loginAction:) forControlEvents:UIControlEventTouchUpInside];
    [stack addArrangedSubview:self.loginButton];
    self.statusLabel = [[UILabel alloc] init];
    self.statusLabel.font = [CIVTypography caption];
    self.statusLabel.adjustsFontForContentSizeCategory = YES;
    self.statusLabel.textColor = [CIVPalette secondaryInk];
    self.statusLabel.numberOfLines = 0;
    self.statusLabel.text = @"点击验证码图片可刷新。";
    [stack addArrangedSubview:self.statusLabel];
}

- (UITextField *)makeFieldWithPlaceholder:(NSString *)placeholder secure:(BOOL)secure keyboard:(UIKeyboardType)keyboard {
    UITextField *field = [[UITextField alloc] init];
    field.translatesAutoresizingMaskIntoConstraints = NO;
    field.placeholder = placeholder;
    field.secureTextEntry = secure;
    field.keyboardType = keyboard;
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.font = [CIVTypography body];
    field.textColor = [CIVPalette ink];
    field.backgroundColor = [CIVPalette surface];
    field.layer.cornerRadius = 10;
    field.layer.cornerCurve = kCACornerCurveContinuous;
    field.layer.borderWidth = 0.75;
    field.layer.borderColor = [CIVPalette line].CGColor;
    field.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 12, 1)];
    field.leftViewMode = UITextFieldViewModeAlways;
    field.rightView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 12, 1)];
    field.rightViewMode = UITextFieldViewModeAlways;
    [field.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    return field;
}

- (void)loadCaptcha {
    [[czzAccountClient sharedClient] fetchCaptchaWithCompletion:^(NSData *pngData, NSError *error) {
        if (pngData.length) {
            self.captchaView.image = [UIImage imageWithData:pngData];
            self.statusLabel.text = @"点击验证码图片可刷新。";
        } else {
            self.statusLabel.text = error.localizedDescription ?: @"验证码加载失败，点击图片重试。";
        }
    }];
}

- (void)loginAction:(id)sender {
    NSString *email = [self.emailField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *password = self.passwordField.text;
    NSString *verify = [self.captchaField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!email.length || !password.length || !verify.length) {
        self.statusLabel.text = @"请填写邮箱、密码与验证码。";
        return;
    }
    self.loginButton.enabled = NO;
    self.statusLabel.text = @"正在登录…";
    [[czzAccountClient sharedClient] loginWithEmail:email password:password verify:verify completion:^(BOOL success, NSString *message) {
        self.loginButton.enabled = YES;
        self.statusLabel.text = message;
        if (!success) {
            [self loadCaptcha];
            self.captchaField.text = @"";
            return;
        }
        [czzBannerNotificationUtil displayMessage:@"登录成功" position:BannerNotificationPositionTop];
        [self showCookieList];
    }];
}

- (void)showCookieList {
    czzAccountCookiesViewController *cookies = [czzAccountCookiesViewController new];
    [self.navigationController pushViewController:cookies animated:YES];
}

@end

@interface czzAccountCookiesViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) NSArray<czzAccountCookieInfo *> *cookies;
@property (nonatomic, strong) UIView *headerView;
@property (nonatomic, strong) UIImageView *captchaView;
@property (nonatomic, strong) UITextField *verifyField;
@end

@implementation czzAccountCookiesViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"账号饼干";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.tableView.backgroundColor = [CIVPalette canvas];
    self.tableView.separatorColor = [CIVPalette line];
    [self.tableView registerClass:[UITableViewCell class] forCellReuseIdentifier:@"account_cookie_cell"];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"刷新"
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(refreshAction:)];
    if ([czzAccountClient hasActiveSession]) {
        UIBarButtonItem *logout = [[UIBarButtonItem alloc] initWithTitle:@"退出"
                                                                   style:UIBarButtonItemStylePlain
                                                                  target:self
                                                                  action:@selector(logoutAction:)];
        logout.accessibilityLabel = @"退出账号登录";
        self.navigationItem.leftBarButtonItem = logout;
    }
    [self buildHeader];
    [self loadCaptcha];
    [self refreshAction:nil];
}

- (void)buildHeader {
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 230)];
    self.headerView = header;
    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 10;
    [header addSubview:stack];
    UILabel *hint = [[UILabel alloc] init];
    hint.font = [CIVTypography secondary];
    hint.adjustsFontForContentSizeCategory = YES;
    hint.textColor = [CIVPalette secondaryInk];
    hint.numberOfLines = 0;
    hint.text = @"点按一行切换到该饼干（会同时加入本机保鲜区）；输入验证码后可申请新饼干，左滑可删除。";
    [stack addArrangedSubview:hint];
    UIStackView *row = [[UIStackView alloc] init];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 8;
    self.verifyField = [[UITextField alloc] init];
    self.verifyField.placeholder = @"验证码";
    self.verifyField.font = [CIVTypography body];
    self.verifyField.textColor = [CIVPalette ink];
    self.verifyField.backgroundColor = [CIVPalette surface];
    self.verifyField.layer.cornerRadius = 10;
    self.verifyField.layer.borderWidth = 0.75;
    self.verifyField.layer.borderColor = [CIVPalette line].CGColor;
    self.verifyField.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 12, 1)];
    self.verifyField.leftViewMode = UITextFieldViewModeAlways;
    [self.verifyField.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    [row addArrangedSubview:self.verifyField];
    self.captchaView = [[UIImageView alloc] init];
    self.captchaView.translatesAutoresizingMaskIntoConstraints = NO;
    self.captchaView.backgroundColor = [CIVPalette surface2];
    self.captchaView.contentMode = UIViewContentModeScaleAspectFit;
    self.captchaView.userInteractionEnabled = YES;
    [self.captchaView addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(loadCaptcha)]];
    [self.captchaView.widthAnchor constraintEqualToConstant:110].active = YES;
    [self.captchaView.heightAnchor constraintEqualToConstant:44].active = YES;
    [row addArrangedSubview:self.captchaView];
    [stack addArrangedSubview:row];
    CIVButton *apply = [CIVButton secondaryButtonWithTitle:@"申请新饼干" systemImageName:@"plus.circle"];
    [apply addTarget:self action:@selector(applyAction:) forControlEvents:UIControlEventTouchUpInside];
    [stack addArrangedSubview:apply];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:header.topAnchor constant:10],
        [stack.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-16],
        [stack.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-8]
    ]];
    self.tableView.tableHeaderView = header;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.headerView && CGRectGetWidth(self.tableView.bounds) > 0) {
        CGFloat width = CGRectGetWidth(self.tableView.bounds);
        CGSize fitted = [self.headerView systemLayoutSizeFittingSize:CGSizeMake(width, 0)
                                      withHorizontalFittingPriority:UILayoutPriorityRequired
                                            verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
        if (CGRectGetWidth(self.headerView.frame) != width || fabs(CGRectGetHeight(self.headerView.frame) - fitted.height) > 0.5) {
            self.headerView.frame = CGRectMake(0, 0, width, fitted.height);
            [self.headerView layoutIfNeeded];
            self.tableView.tableHeaderView = self.headerView;
        }
    }
}

- (void)loadCaptcha {
    [[czzAccountClient sharedClient] fetchCaptchaWithCompletion:^(NSData *pngData, NSError *error) {
        if (pngData.length) {
            self.captchaView.image = [UIImage imageWithData:pngData];
        }
    }];
}

- (void)refreshAction:(id)sender {
    __weak typeof(self) weakSelf = self;
    [[czzAccountClient sharedClient] fetchCookieListWithCompletion:^(NSArray<czzAccountCookieInfo *> *cookies, NSError *error) {
        if (error) {
            [czzBannerNotificationUtil displayMessage:error.localizedDescription ?: @"饼干列表获取失败" position:BannerNotificationPositionTop];
        }
        weakSelf.cookies = cookies ?: @[];
        [weakSelf.tableView reloadData];
    }];
}

- (void)logoutAction:(id)sender {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"退出账号？"
                                                                   message:@"将清除本机的账号登录会话；已保存的饼干不会删除。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"退出" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [[czzAccountClient sharedClient] logoutWithCompletion:^(BOOL success, NSString *message) {
            [czzBannerNotificationUtil displayMessage:message ?: @"已退出账号" position:BannerNotificationPositionTop];
            weakSelf.cookies = @[];
            weakSelf.navigationItem.leftBarButtonItem = nil;
            [weakSelf.tableView reloadData];
            if (weakSelf.navigationController.viewControllers.count > 1) {
                [weakSelf.navigationController popToRootViewControllerAnimated:YES];
            }
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)applyAction:(id)sender {
    NSString *verify = [self.verifyField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!verify.length) {
        [czzBannerNotificationUtil displayMessage:@"请先输入验证码" position:BannerNotificationPositionTop];
        return;
    }
    [[czzAccountClient sharedClient] applyForCookieWithVerify:verify completion:^(BOOL success, NSString *message) {
        [czzBannerNotificationUtil displayMessage:message ?: (success ? @"申请成功" : @"申请失败") position:BannerNotificationPositionTop];
        self.verifyField.text = @"";
        [self loadCaptcha];
        if (success) [self refreshAction:nil];
    }];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.cookies.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"account_cookie_cell" forIndexPath:indexPath];
    czzAccountCookieInfo *info = self.cookies[indexPath.row];
    cell.backgroundColor = [CIVPalette surface];
    cell.textLabel.font = [CIVTypography body];
    cell.textLabel.textColor = [CIVPalette ink];
    cell.textLabel.text = info.label;
    cell.detailTextLabel.font = [CIVTypography caption];
    cell.detailTextLabel.textColor = info.active ? [CIVPalette accentInk] : [CIVPalette secondaryInk];
    cell.detailTextLabel.text = [NSString stringWithFormat:@"ID %@ · %@", info.cookieID, info.statusText ?: @"可用"];
    cell.accessoryType = info.active ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    czzAccountCookieInfo *info = self.cookies[indexPath.row];
    czzAccountClient *client = [czzAccountClient sharedClient];
    __weak typeof(self) weakSelf = self;
    [client exportCookieWithID:info.cookieID completion:^(NSString *cookieValue, NSError *error) {
        if (error || !cookieValue.length) {
            [czzBannerNotificationUtil displayMessage:error.localizedDescription ?: @"饼干导出失败，未切换"
                                             position:BannerNotificationPositionTop];
            return;
        }
        if (![CookieManager addValueAsCookie:cookieValue]) {
            [czzBannerNotificationUtil displayMessage:@"饼干保存失败，未切换"
                                             position:BannerNotificationPositionTop];
            return;
        }
        [client switchToCookieWithID:info.cookieID completion:^(BOOL success, NSString *message) {
            [czzBannerNotificationUtil displayMessage:success ? @"已切换并保存该饼干" : (message ?: @"切换失败")
                                             position:BannerNotificationPositionTop];
            [weakSelf refreshAction:nil];
        }];
    }];
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    czzAccountCookieInfo *info = self.cookies[indexPath.row];
    __weak typeof(self) weakSelf = self;
    UIContextualAction *delete = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
                                                                         title:@"删除"
                                                                       handler:^(UIContextualAction *action, UIView *source, void (^done)(BOOL)) {
        NSString *verify = [weakSelf.verifyField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (!verify.length) {
            [czzBannerNotificationUtil displayMessage:@"请先在顶部输入验证码再删除" position:BannerNotificationPositionTop];
            done(NO);
            return;
        }
        czzAccountCookiesViewController *strongSelf = weakSelf;
        if (!strongSelf) {
            done(NO);
            return;
        }
        UIAlertController *confirm = [UIAlertController alertControllerWithTitle:@"删除饼干"
                                                                         message:[NSString stringWithFormat:@"确定删除“%@”吗？此操作不可撤销。", info.label.length ? info.label : info.cookieID]
                                                                  preferredStyle:UIAlertControllerStyleAlert];
        [confirm addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
            done(NO);
        }]];
        [confirm addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
            [[czzAccountClient sharedClient] deleteCookieWithID:info.cookieID verify:verify completion:^(BOOL success, NSString *message) {
                [czzBannerNotificationUtil displayMessage:message ?: (success ? @"已删除" : @"删除失败") position:BannerNotificationPositionTop];
                strongSelf.verifyField.text = @"";
                [strongSelf loadCaptcha];
                if (success) [strongSelf refreshAction:nil];
                done(success);
            }];
        }]];
        [strongSelf presentViewController:confirm animated:YES completion:nil];
    }];
    return [UISwipeActionsConfiguration configurationWithActions:@[delete]];
}

@end
