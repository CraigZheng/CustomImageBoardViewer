//
//  czzPostSenderManagerViewController.m
//  CustomImageBoardViewer
//
//  Created by Craig on 22/02/2016.
//  Copyright © 2016 Craig. All rights reserved.
//

#import "czzPostSenderManagerViewController.h"
#import "UIImage+animatedGIF.h"
#import "czzPostSenderManager.h"
#import "czzPostSender.h"
#import "czzPostViewController.h"
#import "czzReplyUtil.h"
#import "czzBannerNotificationUtil.h"
#import "czzCookieManagerViewController.h"
#import "CPAutoFillView.h"
#import "CustomImageBoardViewer-Swift.h"

@interface czzPostSenderManagerViewController ()<czzPostSenderManagerDelegate>
@property (strong, nonatomic) UIView *indicatorContainer;
@property (strong, nonatomic) UIImageView *indicatorImageView;
@property (strong, nonatomic) UIActivityIndicatorView *spinner;
@property (strong, nonatomic) czzPostViewController *lastPostViewController;
@end

@implementation czzPostSenderManagerViewController

- (void)loadView {
  CPAutoFillView *rootView = [[CPAutoFillView alloc] initWithFrame:CGRectMake(0, 0, 200, 200)];
  rootView.backgroundColor = [UIColor clearColor];
  self.view = rootView;

  UIView *indicatorContainer = [[UIView alloc] init];
  indicatorContainer.translatesAutoresizingMaskIntoConstraints = NO;
  indicatorContainer.backgroundColor = [UIColor clearColor];
  indicatorContainer.layer.cornerRadius = 22;
  indicatorContainer.layer.cornerCurve = kCACornerCurveContinuous;
  indicatorContainer.accessibilityTraits = UIAccessibilityTraitButton;
  [indicatorContainer addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapOnIndicatorView:)]];
  [rootView addSubview:indicatorContainer];
  self.indicatorContainer = indicatorContainer;

  UIImageView *imageView = [[UIImageView alloc] init];
  imageView.translatesAutoresizingMaskIntoConstraints = NO;
  imageView.contentMode = UIViewContentModeCenter;
  imageView.hidden = YES;
  [indicatorContainer addSubview:imageView];
  self.indicatorImageView = imageView;

  UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
  spinner.translatesAutoresizingMaskIntoConstraints = NO;
  spinner.color = [CIVPalette accent];
  spinner.hidesWhenStopped = YES;
  [indicatorContainer addSubview:spinner];
  self.spinner = spinner;

  [NSLayoutConstraint activateConstraints:@[
    [indicatorContainer.centerXAnchor constraintEqualToAnchor:rootView.centerXAnchor],
    [indicatorContainer.centerYAnchor constraintEqualToAnchor:rootView.centerYAnchor],
    [indicatorContainer.widthAnchor constraintEqualToConstant:44],
    [indicatorContainer.heightAnchor constraintEqualToConstant:44],
    [imageView.centerXAnchor constraintEqualToAnchor:indicatorContainer.centerXAnchor],
    [imageView.centerYAnchor constraintEqualToAnchor:indicatorContainer.centerYAnchor],
    [imageView.widthAnchor constraintEqualToConstant:22],
    [imageView.heightAnchor constraintEqualToConstant:22],
    [spinner.centerXAnchor constraintEqualToAnchor:indicatorContainer.centerXAnchor],
    [spinner.centerYAnchor constraintEqualToAnchor:indicatorContainer.centerYAnchor]
  ]];
}

- (void)viewDidLoad {
  [super viewDidLoad];
  [PostSenderManager addDelegate:self];
  [self stopAnimatingWithCompletionHandler:nil]; // On viewDidLoad, clear everything.
  
}

- (void)viewWillAppear:(BOOL)animated {
  [super viewWillAppear:animated];
  // Adjust self according to the status of PostSenderManager.
  [self stopAnimatingWithCompletionHandler:nil];
  // If there's any active posting.
  if (PostSenderManager.lastPostSender) {
    [self startAnimating];
  }
  // If there's any remaining failed post sender, show warning.
  else if (PostSenderManager.lastFailedPostSender) {
    [self showError];
  }
}

- (void)startAnimating {
  self.indicatorImageView.hidden = YES;
  self.indicatorImageView.image = nil;
  self.spinner.hidden = NO;
  [self.spinner startAnimating];
  self.indicatorContainer.backgroundColor = [CIVPalette accentSoft];
  self.indicatorContainer.isAccessibilityElement = YES;
  self.indicatorContainer.accessibilityElementsHidden = NO;
  self.indicatorContainer.accessibilityLabel = @"正在发送";
  self.view.superview.userInteractionEnabled = YES;
}

- (void)stopAnimatingWithCompletionHandler:(void(^)(void))completionHandler {
  [self.spinner stopAnimating];
  self.spinner.hidden = YES;
  self.indicatorImageView.image = nil;
  self.indicatorImageView.hidden = YES;
  self.indicatorContainer.backgroundColor = [UIColor clearColor];
  self.indicatorContainer.isAccessibilityElement = NO;
  self.indicatorContainer.accessibilityElementsHidden = YES;
  self.indicatorContainer.accessibilityLabel = nil;
  // If currently not visible, set userInteractionEnabled to NO.
  self.view.superview.userInteractionEnabled = NO;
  // If a display only post view controller is currently presented, dismiss it.
  if (self.lastPostViewController) {
    [self.lastPostViewController dismissViewControllerAnimated:YES completion:completionHandler];
    self.lastPostViewController = nil;
  } else {
    // Not displaying last post view controller, perform completionHandler immediately.
    if (completionHandler) {
      completionHandler();
    }
  }
}

- (void)showIndicatorWithBackground:(UIColor *)background
                             symbol:(NSString *)symbolName
                               tint:(UIColor *)tint
                 accessibilityLabel:(NSString *)label {
  [self.spinner stopAnimating];
  self.spinner.hidden = YES;
  self.indicatorImageView.image = [CIVIcon imageWithSystemName:symbolName pointSize:20 weight:UIImageSymbolWeightSemibold];
  self.indicatorImageView.tintColor = tint;
  self.indicatorImageView.hidden = NO;
  self.indicatorContainer.backgroundColor = background;
  self.indicatorContainer.isAccessibilityElement = YES;
  self.indicatorContainer.accessibilityElementsHidden = NO;
  self.indicatorContainer.accessibilityLabel = label;
}

- (void)showError {
  [self showIndicatorWithBackground:[CIVPalette dangerSoft]
                             symbol:@"exclamationmark.triangle.fill"
                               tint:[CIVPalette danger]
                 accessibilityLabel:@"发送失败，点按重试"];
  self.view.superview.userInteractionEnabled = YES;
}

- (void)showWarning {
  [self showIndicatorWithBackground:[CIVPalette amberSoft]
                             symbol:@"exclamationmark.triangle"
                               tint:[CIVPalette amber]
                 accessibilityLabel:@"无法确认是否发送成功，点按查看"];
  self.view.superview.userInteractionEnabled = YES;
}

#pragma mark - UI actions.

- (IBAction)tapOnIndicatorView:(id)sender {
  DLog(@"");
  if (PostSenderManager.lastFailedPostSender) {
    [self showRetryAlertWithTitle:@"发送失败,是否重试?"];
  } else if (PostSenderManager.severeWarnedPostSender) {
    [self showRetryAlertWithTitle:@"无法确认信息发送成功,可能是网络错误,没有饼干,图片太大,或者含有敏感词!"];
  } else if (PostSenderManager.lastPostSender) {
    self.lastPostViewController = [czzPostViewController new];
    self.lastPostViewController.postMode = postViewControllerModeDisplayOnly;
    self.lastPostViewController.displayPostSender = PostSenderManager.lastPostSender;
    [[UIApplication rootViewController] presentViewController:[[CustomAppearanceNavigationController alloc] initWithRootViewController:self.lastPostViewController]
                                                     animated:YES
                                                   completion:nil];
  }
}

#pragma mark - Retry alert

- (void)showRetryAlertWithTitle:(NSString *)title {
  UIAlertController *alertController = [UIAlertController alertControllerWithTitle:title
                                                                          message:nil
                                                                   preferredStyle:UIAlertControllerStyleAlert];
  __weak typeof(self) weakSelf = self;
  [alertController addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
    [weakSelf consumeFailedPostSenderAndRetry:NO];
  }]];
  [alertController addAction:[UIAlertAction actionWithTitle:@"重试" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
    [weakSelf consumeFailedPostSenderAndRetry:YES];
  }]];
  // This controller is embedded as a child view, so present from the
  // topmost controller rather than from self.
  [[UIApplication topViewController] presentViewController:alertController animated:YES completion:nil];
}

- (void)consumeFailedPostSenderAndRetry:(BOOL)shouldRetry {
  czzPostSender *failedPostSender = PostSenderManager.lastFailedPostSender ?: PostSenderManager.severeWarnedPostSender;
  PostSenderManager.lastFailedPostSender = PostSenderManager.severeWarnedPostSender = nil; // The failed post sender has been consumed.
  if (shouldRetry && failedPostSender) {
    // Retry the failed post sender.
    [self stopAnimatingWithCompletionHandler:^{
      czzPostViewController *retryPostViewController = [czzPostViewController new];
      retryPostViewController.postSender = failedPostSender;
      retryPostViewController.forum = failedPostSender.forum;
      retryPostViewController.parentThread = failedPostSender.parentThread;
      switch (failedPostSender.postMode) {
        case postSenderModeNew:
          retryPostViewController.postMode = postViewControllerModeNew;
          break;
        case postSenderModeReply:
          retryPostViewController.postMode = postViewControllerModeReply;
          break;
        default:
          break;
      }
      [[UIApplication rootViewController] presentViewController:[[CustomAppearanceNavigationController alloc] initWithRootViewController:retryPostViewController]
                                                       animated:YES
                                                     completion:nil];
    }];
  } else {
    // Don't retry, just dismiss the error.
    [self stopAnimatingWithCompletionHandler:nil];
  }
}

#pragma mark - czzPostSenderManagerDelegate

- (void)postSenderManager:(czzPostSenderManager *)manager startPostingForSender:(czzPostSender *)postSender {
  [self startAnimating];
}

- (void)postSenderManager:(czzPostSenderManager *)manager severeWarningReceivedForPostSender:(czzPostSender *)postSender message:(NSString *)message {
  [self showWarning];
  if (postSender.content.length) {
    [DraftManager save:postSender.content];
  }
  [MessagePopup showMessagePopupWithTitle:@"无法确认信息发送成功"
                                  message:message
                                   layout:MessagePopupLayoutMessageView
                                    theme:MessagePopupThemeError
                                 position:MessagePopupPresentationStyleBottom
                              buttonTitle:@"OK"
                      buttonActionHandler:^(UIButton * _Nonnull button){
    [MessagePopup hide];
  }];
}

- (void)postSenderManager:(czzPostSenderManager *)manager postingCompletedForSender:(czzPostSender *)postSender success:(BOOL)success message:(NSString *)message {
  [self stopAnimatingWithCompletionHandler:^{
    // Delay just a bit.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
      if (success) {
        [czzBannerNotificationUtil displayMessage:@"提交成功"
                                         position:BannerNotificationPositionTop];
      } else if (manager.severeWarnedPostSender == postSender) {
        // The severe-warning callback below owns the warning icon and popup.
        return;
      } else {
        // Keep a reference to the failed post sender, and display the warning icon.
        [self showError];
        if (postSender.content.length) {
          [DraftManager save:postSender.content];
        }
        [MessagePopup showMessagePopupWithTitle:@"提交出错啦"
                                        message:message.length ? message : @"未知错误"
                                         layout:MessagePopupLayoutMessageView
                                          theme:MessagePopupThemeError
                                       position:MessagePopupPresentationStyleBottom
                                    buttonTitle:@"OK"
                            buttonActionHandler:^(UIButton * _Nonnull button){
          [MessagePopup hide];
          if ([message containsString:@"未应用饼干"]) {
            [self.navigationController pushViewController:[czzCookieManagerViewController new] animated:YES];
          }
        }];
      }
    });
  }];
}

- (void)postSenderManager:(czzPostSenderManager *)manager postSender:(czzPostSender *)postSender progressUpdated:(CGFloat)percentage {
  // Display progress.
  if (PostSenderManager.lastPostSender == self.lastPostViewController.displayPostSender) {
    self.lastPostViewController.title = [NSString stringWithFormat:@"发送中 - %d%%", (int)(percentage * 100)];
  }
}

+ (instancetype)new {
  return [[self alloc] init];
}

@end
