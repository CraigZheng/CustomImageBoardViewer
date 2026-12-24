//
//  czzMyPostsViewController.m
//  CustomImageBoardViewer
//

#import "czzMyPostsViewController.h"
#import "czzMyPostsManager.h"
#import "czzURLHandler.h"
#import "czzSettingsCentre.h"
#import "czzThread.h"
#import "czzThreadViewController.h"
#import "czzNavigationManager.h"
#import "czzBannerNotificationUtil.h"
#import "CustomImageBoardViewer-Swift.h"

@interface czzMyPostsViewController ()
@property (nonatomic, strong) NSArray<czzMyPost *> *posts;
@end

@implementation czzMyPostsViewController

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"我的发言";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.tableView.backgroundColor = [CIVPalette canvas];
    self.tableView.separatorColor = [CIVPalette line];
    [self.tableView registerClass:[UITableViewCell class] forCellReuseIdentifier:@"my_post_cell"];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"清空"
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(clearAction:)];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(postsDidChange:)
                                                 name:kMyPostsDidChangeNotification
                                               object:nil];
    [self reload];
}

- (void)reload {
    self.posts = [czzMyPostsManager sharedManager].posts;
    [self.tableView reloadData];
}

- (void)postsDidChange:(NSNotification *)note {
    [self reload];
}

- (void)clearAction:(id)sender {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"清空我的发言？"
                                                                   message:@"仅清空本机记录。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"清空" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [[czzMyPostsManager sharedManager] clearPosts];
        [weakSelf reload];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.posts.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return self.posts.count ? [NSString stringWithFormat:@"本机记录 · %lu 条", (unsigned long)self.posts.count] : nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"my_post_cell" forIndexPath:indexPath];
    czzMyPost *post = self.posts[indexPath.row];
    cell.backgroundColor = [CIVPalette surface];
    cell.textLabel.font = [CIVTypography body];
    cell.textLabel.textColor = [CIVPalette ink];
    cell.textLabel.numberOfLines = 1;
    cell.detailTextLabel.font = [CIVTypography caption];
    cell.detailTextLabel.textColor = [CIVPalette secondaryInk];
    cell.detailTextLabel.numberOfLines = 2;
    NSString *title = post.title.length && ![post.title isEqualToString:@"无标题"] ? post.title : post.contentSummary;
    cell.textLabel.text = [NSString stringWithFormat:@"No.%ld  %@", (long)post.postID, title ?: @""];
    NSMutableArray *parts = [NSMutableArray new];
    if (post.isReply) [parts addObject:[NSString stringWithFormat:@"回复 No.%ld", (long)post.threadID]];
    if (post.authorUID.length) [parts addObject:post.authorUID];
    if (post.dateString.length) [parts addObject:post.dateString];
    cell.detailTextLabel.text = [parts componentsJoinedByString:@" · "];
    cell.accessoryType = post.threadID > 0 ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    czzMyPost *post = self.posts[indexPath.row];
    NSInteger threadID = post.threadID > 0 ? post.threadID : post.postID;
    if (threadID <= 0) return;
    czzThread *thread = [[czzThread alloc] initWithThreadID:threadID];
    if (thread) {
        czzThreadViewController *threadVC = [czzThreadViewController new];
        threadVC.thread = thread;
        [[czzNavigationManager sharedManager] pushViewController:threadVC animated:YES];
    } else {
        NSString *share = [[settingCentre share_post_url] stringByReplacingOccurrencesOfString:kThreadID
                                                                                     withString:[NSString stringWithFormat:@"%ld", (long)threadID]];
        [czzURLHandler handleURL:[NSURL URLWithString:share]];
    }
}

@end
