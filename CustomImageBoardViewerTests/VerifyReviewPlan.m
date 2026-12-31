//
//  VerifyReviewPlan.m
//  In-process coverage for the dead-code-cleanup review plan P0/P1 paths.
//

#import <XCTest/XCTest.h>
#import <objc/message.h>

#import "czzPostSender.h"
#import "czzForum.h"
#import "czzImageDownloader.h"
#import "czzThreadViewController.h"
#import "czzThread.h"
#import "czzThreadViewManager.h"
#import "czzPostViewController.h"
#import "czzEmojiCollectionViewController.h"
#import "czzSettingsViewController.h"
#import "czzCookieManagerViewController.h"
#import "czzCookieManager.h"
#import "czzACTokenUtil.h"
#import "czzFavouriteManagerViewController.h"

@interface VerifyReviewPlan : XCTestCase <czzImageDownloaderDelegate>
@property (nonatomic, strong) UIWindow *hostWindow;
@property (nonatomic, assign) NSInteger downloadFinishedCount;
@end

@implementation VerifyReviewPlan

- (void)tearDown {
    [self dismissPresentedControllers];
    self.hostWindow.hidden = YES;
    self.hostWindow = nil;
    [super tearDown];
}

- (void)dismissPresentedControllers {
    for (UIWindow *window in UIApplication.sharedApplication.windows) {
        UIViewController *root = window.rootViewController;
        while (root.presentedViewController) {
            [root dismissViewControllerAnimated:NO completion:nil];
            // Spin once so dismiss completes before the next iteration.
            [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        }
    }
}

- (UIViewController *)host:(UIViewController *)controller {
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:controller];
    self.hostWindow = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    self.hostWindow.rootViewController = nav;
    [self.hostWindow makeKeyAndVisible];
    [nav.view layoutIfNeeded];
    [controller.view setNeedsLayout];
    [controller.view layoutIfNeeded];
    return controller;
}

- (czzPostViewController *)hostComposerWithMode:(postViewControllerMode)mode {
    czzForum *forum = [czzForum new];
    forum.name = @"综合版1";
    forum.forumID = 4;
    czzPostViewController *controller = [czzPostViewController new];
    controller.postMode = mode;
    controller.forum = forum;
    if (mode == postViewControllerModeReply) {
        czzThread *parent = [czzThread new];
        parent.ID = 123456;
        parent.fid = 4;
        czzThread *replyTo = [czzThread new];
        replyTo.ID = 123457;
        replyTo.fid = 4;
        controller.parentThread = parent;
        controller.replyToThread = replyTo;
    }
    [self host:controller];
    return controller;
}

- (NSLayoutConstraint *)pinComposerScrollView:(UIScrollView *)scrollView toHeight:(CGFloat)height {
    UIView *rootView = scrollView.superview;
    for (NSLayoutConstraint *constraint in [rootView.constraints copy]) {
        if (constraint.firstAttribute == NSLayoutAttributeBottom
            && (constraint.firstItem == scrollView || constraint.secondItem == scrollView)) {
            constraint.active = NO;
        }
    }
    for (NSLayoutConstraint *constraint in [scrollView.constraints copy]) {
        if (constraint.firstItem == scrollView
            && constraint.secondItem == nil
            && constraint.firstAttribute == NSLayoutAttributeHeight) {
            constraint.active = NO;
        }
    }
    NSLayoutConstraint *heightConstraint = [scrollView.heightAnchor constraintEqualToConstant:height];
    heightConstraint.active = YES;
    [rootView layoutIfNeeded];
    return heightConstraint;
}

- (void)simulateKeyboardWillShowForController:(czzPostViewController *)controller {
    NSNotification *notification = [NSNotification notificationWithName:UIKeyboardWillShowNotification
                                                                 object:nil
                                                               userInfo:@{UIKeyboardAnimationDurationUserInfoKey: @0.0}];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"keyboardWillShow:") withObject:notification];
#pragma clang diagnostic pop
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
}

- (void)simulateKeyboardDidShowForController:(czzPostViewController *)controller {
    NSNotification *notification = [NSNotification notificationWithName:UIKeyboardDidShowNotification
                                                                 object:nil
                                                               userInfo:@{UIKeyboardAnimationDurationUserInfoKey: @0.0}];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"keyboardDidShow:") withObject:notification];
#pragma clang diagnostic pop
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
}

- (CGRect)statusChipRectInScrollView:(UIScrollView *)scrollView controller:(czzPostViewController *)controller {
    [controller.view layoutIfNeeded];
    UIView *statusRow = [controller valueForKey:@"statusChipRow"];
    return [statusRow convertRect:statusRow.bounds toView:scrollView];
}

- (UIAlertController *)findAlertController {
    for (UIWindow *window in UIApplication.sharedApplication.windows) {
        UIViewController *candidate = window.rootViewController;
        while (candidate.presentedViewController) {
            candidate = candidate.presentedViewController;
        }
        if ([candidate isKindOfClass:[UIAlertController class]]) {
            return (UIAlertController *)candidate;
        }
    }
    return nil;
}

#pragma mark - P0: post retry body

- (void)testSendPostRebuildsRequestBodyAfterTearDown {
    czzForum *forum = [czzForum new];
    forum.name = @"综合版1";
    forum.forumID = 1;

    czzPostSender *sender = [czzPostSender new];
    sender.postMode = postSenderModeNew;
    sender.forum = forum;
    sender.content = @"review-plan retry body";

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [sender performSelector:NSSelectorFromString(@"tearDownSession")];
#pragma clang diagnostic pop
    XCTAssertNil([sender valueForKey:@"requestBody"], @"tearDown must clear the body");

    [sender sendPost];

    NSMutableData *body = [sender valueForKey:@"requestBody"];
    XCTAssertNotNil(body, @"sendPost must recreate requestBody for retry");
    XCTAssertGreaterThan(body.length, 0u, @"retry body must not be empty");

    NSURLSession *session = [sender valueForKey:@"session"];
    [session invalidateAndCancel];
}

#pragma mark - P0: watermark alert after picker

- (void)testWatermarkAlertPresentsAfterImagePick {
    czzForum *forum = [czzForum new];
    forum.name = @"综合版1";
    forum.forumID = 1;

    czzPostViewController *controller = [czzPostViewController new];
    controller.postMode = postViewControllerModeNew;
    controller.forum = forum;
    [self host:controller];
    XCTAssertNotNil(controller.postSender);

    UIImagePickerController *picker = [UIImagePickerController new];
    [controller presentViewController:picker animated:NO completion:nil];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];

    UIImage *image = [self sampleImage];
    NSDictionary *info = @{
        UIImagePickerControllerOriginalImage: image,
        UIImagePickerControllerReferenceURL: [NSURL URLWithString:@"assets-library://asset/asset.JPG"]
    };

    SEL pickSel = @selector(imagePickerController:didFinishPickingMediaWithInfo:);
    XCTAssertTrue([controller respondsToSelector:pickSel]);
    ((void (*)(id, SEL, id, id))objc_msgSend)(controller, pickSel, picker, info);

    XCTestExpectation *alertAppears = [self expectationWithDescription:@"watermark alert"];
    __block UIAlertController *found = nil;
    // Poll: dismiss completion + present are async.
    for (NSInteger attempt = 0; attempt < 20; attempt++) {
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
        UIAlertController *alert = [self findAlertController];
        if ([alert.message containsString:@"水印"]) {
            found = alert;
            [alertAppears fulfill];
            break;
        }
    }
    [self waitForExpectationsWithTimeout:0.1 handler:nil];
    XCTAssertNotNil(found, @"watermark UIAlertController must present after picker dismiss");
    XCTAssertEqual(found.actions.count, 2u);
}

- (void)settleComposer:(czzPostViewController *)controller {
    [controller.view layoutIfNeeded];
    [CATransaction flush];
    // Let delayed keyboard animation completions finish before the next step.
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.3]];
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:2.0];
    while ([[controller valueForKey:@"statusChipRowAdjustmentScheduled"] boolValue] && deadline.timeIntervalSinceNow > 0) {
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    }
    XCTAssertFalse([[controller valueForKey:@"statusChipRowAdjustmentScheduled"] boolValue]);
}

- (UIImage *)sampleImage {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(8, 8), YES, 1.0);
    [[UIColor redColor] setFill];
    UIRectFill(CGRectMake(0, 0, 8, 8));
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

#pragma mark - P0/P1: image downloader restart

- (void)downloadFinished:(czzImageDownloader *)imgDownloader success:(BOOL)success isThumbnail:(BOOL)thumbnail saveTo:(NSString *)path {
    self.downloadFinishedCount += 1;
}

- (void)testImageDownloaderRestartIgnoresStaleSessionFailure {
    self.downloadFinishedCount = 0;
    czzImageDownloader *downloader = [czzImageDownloader new];
    downloader.delegate = self;
    downloader.imageURLString = @"https://example.invalid/does-not-exist.png";

    [downloader start];
    NSURLSession *firstSession = [downloader valueForKey:@"session"];
    XCTAssertNotNil(firstSession);

    [downloader start];
    NSURLSession *secondSession = [downloader valueForKey:@"session"];
    XCTAssertNotNil(secondSession);
    XCTAssertNotEqualObjects(firstSession, secondSession);

    NSError *cancelError = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil];
    SEL sel = @selector(URLSession:task:didCompleteWithError:);
    ((void (*)(id, SEL, id, id, id))objc_msgSend)(downloader, sel, firstSession, nil, cancelError);

    XCTAssertEqual(self.downloadFinishedCount, 0,
                   @"stale session completion must not report downloadFinished");
    [downloader stop];
}

#pragma mark - P1: jump alerts

// Home jump uses the same UIAlertController pattern as thread jump, but
// hosting czzHomeViewController in-process currently tears down the test
// runner (full home stack / managers). Cover the alert path via thread jump.

- (void)testThreadJumpAlertPresents {
    czzThread *thread = [czzThread new];
    thread.ID = 1;
    thread.content = [[NSAttributedString alloc] initWithString:@"x"];
    czzThreadViewController *controller = [czzThreadViewController new];
    controller.thread = thread;
    [self host:controller];

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"jumpAction:") withObject:nil];
#pragma clang diagnostic pop
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];

    UIAlertController *alert = [self findAlertController];
    XCTAssertNotNil(alert);
    XCTAssertTrue([alert.title containsString:@"跳页"]);
}

- (void)testThreadPOModeShowsPOPageAndGuardedJumpDialog {
    czzThread *thread = [czzThread new];
    thread.ID = 737373;
    thread.responseCount = 100;
    thread.content = [[NSAttributedString alloc] initWithString:@"x"];
    czzThreadViewController *controller = [czzThreadViewController new];
    // Load the view without commonInit (thread remains nil), so this unit test
    // never starts a network downloader.
    [controller loadViewIfNeeded];
    czzThreadViewManager *manager = [[czzThreadViewManager alloc] initWithParentThread:thread andForum:nil];
    manager.pageNumber = 3;
    manager.shouldUseServerSidePOFilter = YES;
    [controller setValue:manager forKey:@"threadViewManager"];
    UISwitch *poSwitch = [controller valueForKey:@"poOnlySwitch"];
    poSwitch.on = YES;

    #pragma clang diagnostic push
    #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"updateTableView")];
    #pragma clang diagnostic pop
    UIButton *pageButton = [controller valueForKey:@"pageNumberButton"];
    XCTAssertEqualObjects(pageButton.accessibilityLabel, @"PO 3 / 6");

    [self host:controller];
    #pragma clang diagnostic push
    #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"PromptForJumpToPage")];
    #pragma clang diagnostic pop
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    UIAlertController *alert = [self findAlertController];
    XCTAssertNotNil(alert);
    XCTAssertTrue([alert.title containsString:@"PO 跳页"]);
    XCTAssertTrue([alert.message containsString:@"PO 页序"]);
}

#pragma mark - P2: settings / remaining screens smoke

- (void)testSettingsAndManagersStillRender {
    czzSettingsViewController *settings = [czzSettingsViewController new];
    [self host:settings];
    XCTAssertNotNil(settings.settingsTableView);
    XCTAssertEqual(settings.settingsTableView.numberOfSections, 5);

    [self host:[czzCookieManagerViewController new]];
    [self host:[czzFavouriteManagerViewController new]];
}

- (void)testPasteCookieInputValidation {
    XCTAssertEqualObjects([czzCookieManager normalizedUserhashValueFromInput:@"  userhash=AbC12345; path=/  "],
                          @"AbC12345");
    XCTAssertEqualObjects([czzCookieManager normalizedUserhashValueFromInput:@"  AbC_123-45 "],
                          @"AbC_123-45");
    XCTAssertNil([czzCookieManager normalizedUserhashValueFromInput:@"   "]);
    XCTAssertNil([czzCookieManager normalizedUserhashValueFromInput:@"userhash="]);
    XCTAssertNil([czzCookieManager normalizedUserhashValueFromInput:@"has space"]);
    NSHTTPCookie *cookie = [czzACTokenUtil createCookieWithValue:@"AbC12345"
                                                        comment:@"我的饼干"
                                                         forURL:[NSURL URLWithString:@"https://www.nmbxd1.com/"]];
    XCTAssertEqualObjects(cookie.name, @"userhash");
    XCTAssertEqualObjects(cookie.value, @"AbC12345");
    XCTAssertEqualObjects(cookie.comment, @"我的饼干");
}

- (void)testPostShortcutsSpoilerDiceAndSageReachSubmission {
    czzForum *forum = [czzForum new];
    forum.name = @"综合版1";
    forum.forumID = 4;
    czzThread *parent = [czzThread new];
    parent.ID = 123456;
    czzThread *replyTo = [czzThread new];
    replyTo.ID = 123457;

    czzPostViewController *controller = [czzPostViewController new];
    controller.postMode = postViewControllerModeReply;
    controller.parentThread = parent;
    controller.replyToThread = replyTo;
    controller.forum = forum;
    [self host:controller];
    XCTAssertNotNil(controller.postSender);

    controller.postTextView.text = @"hello";
    UITextPosition *start = controller.postTextView.beginningOfDocument;
    UITextPosition *end = controller.postTextView.endOfDocument;
    controller.postTextView.selectedTextRange = [controller.postTextView textRangeFromPosition:start toPosition:end];
    #pragma clang diagnostic push
    #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"insertSpoilerAction:") withObject:nil];
    #pragma clang diagnostic pop
    XCTAssertEqualObjects(controller.postTextView.text, @"[h]hello[/h]");

    [controller.postTextView becomeFirstResponder];
    controller.postTextView.selectedTextRange = [controller.postTextView textRangeFromPosition:controller.postTextView.endOfDocument
                                                                                         toPosition:controller.postTextView.endOfDocument];
    #pragma clang diagnostic push
    #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"insertDiceAction:") withObject:nil];
    [controller performSelector:NSSelectorFromString(@"toggleSageAction:") withObject:nil];
    [controller performSelector:NSSelectorFromString(@"preparePostSenderForSubmission")];
    #pragma clang diagnostic pop
    XCTAssertTrue([controller.postTextView.text containsString:@"[0,9]"]);
    XCTAssertEqualObjects(controller.postSender.email, @"sage");
    UIButton *sageControl = [controller valueForKey:@"sageControl"];
    XCTAssertTrue([sageControl.accessibilityLabel containsString:@"SAGE"]);
    XCTAssertTrue([sageControl.accessibilityLabel containsString:@"已开启"]);

    UITextField *emailField = [controller valueForKey:@"emailTextField"];
    emailField.text = @"a@b.com";
    #pragma clang diagnostic push
    #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"toggleSageAction:") withObject:nil];
    [controller performSelector:NSSelectorFromString(@"preparePostSenderForSubmission")];
    #pragma clang diagnostic pop
    XCTAssertEqualObjects(controller.postSender.email, @"a@b.com");
}

- (void)testEmoticonResetsPreviousImageFormatMetadata {
    czzForum *forum = [czzForum new];
    forum.name = @"综合版1";
    forum.forumID = 4;
    czzPostViewController *controller = [czzPostViewController new];
    controller.postMode = postViewControllerModeNew;
    controller.forum = forum;
    [self host:controller];
    XCTAssertNotNil(controller.postSender);

    [controller setValue:@"png" forKey:@"pickedImageFormat"];
    [controller setValue:[@"not-an-image" dataUsingEncoding:NSUTF8StringEncoding] forKey:@"pickedImageData"];
    UIImage *emoticon = [self sampleImage];
    #pragma clang diagnostic push
    #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"emoticonSelected:") withObject:emoticon];
    #pragma clang diagnostic pop
    XCTAssertEqualObjects([controller valueForKey:@"pickedImageFormat"], @"jpeg");
    XCTAssertNotNil([controller valueForKey:@"pickedImageData"]);
    XCTAssertEqualObjects([controller.postSender valueForKeyPath:@"myPost.imageFormat"], @"jpeg");
}

#pragma mark - B+C composer redesign

- (void)testSpoilerWrapsSelectionAndInsertsBetweenTagsAtCaret {
    czzPostViewController *controller = [self hostComposerWithMode:postViewControllerModeReply];
    UITextView *textView = controller.postTextView;

    textView.text = @"hello";
    UITextPosition *selectionStart = [textView positionFromPosition:textView.beginningOfDocument offset:1];
    UITextPosition *selectionEnd = [textView positionFromPosition:textView.beginningOfDocument offset:4];
    textView.selectedTextRange = [textView textRangeFromPosition:selectionStart toPosition:selectionEnd];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"insertSpoilerAction:") withObject:nil];
#pragma clang diagnostic pop
    XCTAssertEqualObjects(textView.text, @"h[h]ell[/h]o");

    textView.text = @"ab";
    UITextPosition *caret = [textView positionFromPosition:textView.beginningOfDocument offset:1];
    textView.selectedTextRange = [textView textRangeFromPosition:caret toPosition:caret];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"insertSpoilerAction:") withObject:nil];
#pragma clang diagnostic pop
    XCTAssertEqualObjects(textView.text, @"a[h][/h]b");
    NSInteger cursor = [textView offsetFromPosition:textView.beginningOfDocument
                                         toPosition:textView.selectedTextRange.start];
    XCTAssertEqual(cursor, 4, @"the caret should sit between [h] and [/h]");

    if (@available(iOS 16.0, *)) {
        id<UITextViewDelegate> delegate = (id<UITextViewDelegate>)controller;
        UIAction *cut = [UIAction actionWithTitle:@"剪切" image:nil identifier:nil handler:^(__kindof UIAction * _Nonnull action) {}];
        UIAction *copy = [UIAction actionWithTitle:@"复制" image:nil identifier:nil handler:^(__kindof UIAction * _Nonnull action) {}];
        UIAction *paste = [UIAction actionWithTitle:@"粘贴" image:nil identifier:nil handler:^(__kindof UIAction * _Nonnull action) {}];
        UIAction *translate = [UIAction actionWithTitle:@"简繁" image:nil identifier:nil handler:^(__kindof UIAction * _Nonnull action) {}];
        UIAction *autoFill = [UIAction actionWithTitle:@"自动填充" image:nil identifier:nil handler:^(__kindof UIAction * _Nonnull action) {}];

        UIMenu *menu = [delegate textView:textView
                 editMenuForTextInRange:NSMakeRange(0, 2)
                         suggestedActions:@[cut, copy, paste, translate, autoFill]];
        XCTAssertNotNil(menu);
        NSMutableArray<NSString *> *titles = [NSMutableArray new];
        for (UIMenuElement *element in menu.children) {
            if ([element isKindOfClass:[UIAction class]]) {
                [titles addObject:((UIAction *)element).title];
            }
        }
        XCTAssertEqualObjects(titles, (@[@"剪切", @"复制", @"粘贴", @"剧透", @"简繁", @"自动填充"]),
                              @"剧透 must follow the paste action instead of being pushed into overflow");

        UIAction *nestedPaste = [UIAction actionWithTitle:@"Paste" image:nil identifier:nil handler:^(__kindof UIAction * _Nonnull action) {}];
        UIMenu *nestedGroup = [UIMenu menuWithTitle:@"更多" image:nil identifier:nil options:0 children:@[copy, nestedPaste, translate]];
        UIMenu *nestedMenu = [delegate textView:textView
                        editMenuForTextInRange:NSMakeRange(0, 2)
                                suggestedActions:@[cut, nestedGroup]];
        XCTAssertNotNil(nestedMenu);
        XCTAssertEqual(nestedMenu.children.count, 2u);
        XCTAssertTrue([nestedMenu.children[0] isKindOfClass:[UIAction class]]);
        XCTAssertTrue([nestedMenu.children[1] isKindOfClass:[UIMenu class]]);
        UIMenu *rebuiltGroup = (UIMenu *)nestedMenu.children[1];
        XCTAssertEqualObjects(rebuiltGroup.title, @"更多");
        NSMutableArray<NSString *> *nestedTitles = [NSMutableArray new];
        for (UIMenuElement *element in rebuiltGroup.children) {
            if ([element isKindOfClass:[UIAction class]]) {
                [nestedTitles addObject:((UIAction *)element).title];
            }
        }
        XCTAssertEqualObjects(nestedTitles, (@[@"复制", @"Paste", @"剧透", @"简繁"]),
                              @"剧透 must be inserted into the nested group after paste");

        UIMenu *menuWithoutPaste = [delegate textView:textView
                              editMenuForTextInRange:NSMakeRange(0, 2)
                                      suggestedActions:@[cut, copy, translate]];
        NSMutableArray<NSString *> *fallbackTitles = [NSMutableArray new];
        for (UIMenuElement *element in menuWithoutPaste.children) {
            if ([element isKindOfClass:[UIAction class]]) {
                [fallbackTitles addObject:((UIAction *)element).title];
            }
        }
        XCTAssertEqualObjects(fallbackTitles, (@[@"剪切", @"复制", @"剧透", @"简繁"]),
                              @"剧透 should stay near the leading standard actions when paste is absent");
    }
}

- (void)testDiceInsertionAndPanelDelegatePath {
    czzPostViewController *controller = [self hostComposerWithMode:postViewControllerModeNew];
    UITextView *textView = controller.postTextView;
    textView.text = @"ab";
    UITextPosition *caret = [textView positionFromPosition:textView.beginningOfDocument offset:1];
    textView.selectedTextRange = [textView textRangeFromPosition:caret toPosition:caret];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"insertDiceAction:") withObject:nil];
#pragma clang diagnostic pop
    XCTAssertEqualObjects(textView.text, @"a[0,9]b");

    textView.text = @"x";
    textView.selectedTextRange = [textView textRangeFromPosition:textView.endOfDocument
                                                        toPosition:textView.endOfDocument];
    id<czzEmojiCollectionViewControllerDelegate> delegate = (id<czzEmojiCollectionViewControllerDelegate>)controller;
    [delegate diceSelected];
    XCTAssertEqualObjects(textView.text, @"x[0,9]");
}

- (void)testDiceChipIsVisibleAndTappableBesideSageInAllComposerStates {
    NSData *png = UIImagePNGRepresentation([self sampleImage]);
    NSArray<NSNumber *> *modes = @[@(postViewControllerModeNew), @(postViewControllerModeReply)];
    for (NSNumber *modeNumber in modes) {
        czzPostViewController *controller = [self hostComposerWithMode:modeNumber.integerValue];
        // Give the composer enough height to show every chip without scrolling.
        [self pinComposerScrollView:[controller valueForKey:@"contentScrollView"] toHeight:730];
        UIStackView *row = [controller valueForKey:@"statusChipRow"];
        UIScrollView *chipScroll = [controller valueForKey:@"statusChipScrollView"];
        UIButton *sage = [controller valueForKey:@"sageControl"];
        UIButton *dice = nil;
        for (UIView *view in row.arrangedSubviews) {
            if ([view.accessibilityIdentifier isEqualToString:@"composer.status.dice"]) {
                dice = (UIButton *)view;
            }
        }
        XCTAssertNotNil(dice, @"a dice chip must appear beside SAGE");
        if (!dice) {
            continue;
        }

        for (NSNumber *imageNumber in @[@NO, @YES, @NO]) {
            [controller setValue:(imageNumber.boolValue ? png : nil) forKey:@"pickedImageData"];
            for (NSNumber *keyboardNumber in @[@NO, @YES]) {
                if (keyboardNumber.boolValue) {
                    [self simulateKeyboardWillShowForController:controller];
                    [self simulateKeyboardDidShowForController:controller];
                } else {
                    NSNotification *notification = [NSNotification notificationWithName:UIKeyboardWillHideNotification
                                                                                 object:nil
                                                                               userInfo:@{UIKeyboardAnimationDurationUserInfoKey: @0.0}];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
                    [controller performSelector:NSSelectorFromString(@"keyboardWillHide:") withObject:notification];
#pragma clang diagnostic pop
                }
                [self.hostWindow layoutIfNeeded];
                [self settleComposer:controller];

                NSString *context = [NSString stringWithFormat:@"mode=%@ image=%@ keyboard=%@", modeNumber, imageNumber, keyboardNumber];
                XCTAssertFalse(chipScroll.hidden, @"%@", context);
                XCTAssertFalse(dice.hidden, @"%@", context);
                XCTAssertEqualWithAccuracy(dice.alpha, 1.0, 0.001, @"%@", context);
                XCTAssertTrue(dice.enabled, @"%@", context);
                XCTAssertEqual([row.arrangedSubviews indexOfObject:dice], [row.arrangedSubviews indexOfObject:sage] + 1, @"%@", context);
                XCTAssertGreaterThanOrEqual(CGRectGetWidth(dice.bounds), 44.0, @"%@", context);
                XCTAssertGreaterThanOrEqual(CGRectGetHeight(dice.bounds), 44.0, @"%@", context);

                CGRect inChips = [dice convertRect:dice.bounds toView:chipScroll];
                XCTAssertTrue(CGRectContainsRect(CGRectInset(chipScroll.bounds, -0.5, -0.5), inChips), @"%@: dice %@ outside %@", context, NSStringFromCGRect(inChips), NSStringFromCGRect(chipScroll.bounds));

                UIScrollView *content = [controller valueForKey:@"contentScrollView"];
                [content scrollRectToVisible:[dice convertRect:dice.bounds toView:content] animated:NO];
                // Finish layout and scrolling animations so the hit test checks
                // the settled interface rather than a scrolling transition.
                [content.layer removeAllAnimations];
                [controller.view layoutIfNeeded];
                CGPoint center = [dice convertPoint:CGPointMake(CGRectGetMidX(dice.bounds), CGRectGetMidY(dice.bounds)) toView:self.hostWindow];
                UIView *hit = [self.hostWindow hitTest:center withEvent:nil];
                XCTAssertTrue(hit == dice || [hit isDescendantOfView:dice], @"%@: settled dice control at %@ was hit through %@", context, NSStringFromCGPoint(center), hit);

                controller.postTextView.text = @"ab";
                UITextPosition *caret = [controller.postTextView positionFromPosition:controller.postTextView.beginningOfDocument offset:1];
                controller.postTextView.selectedTextRange = [controller.postTextView textRangeFromPosition:caret toPosition:caret];
                [dice sendActionsForControlEvents:UIControlEventTouchUpInside];
                XCTAssertEqualObjects(controller.postTextView.text, @"a[0,9]b", @"%@", context);

                BOOL wasSelected = sage.selected;
                [sage sendActionsForControlEvents:UIControlEventTouchUpInside];
                XCTAssertEqual(sage.selected, !wasSelected, @"%@", context);
                [sage sendActionsForControlEvents:UIControlEventTouchUpInside];
                XCTAssertEqual(sage.selected, wasSelected, @"%@", context);
            }
        }
    }
}

- (void)testSageChipTogglesAndSyncsWithEmailField {
    czzPostViewController *controller = [self hostComposerWithMode:postViewControllerModeReply];
    UIButton *sageChip = [controller valueForKey:@"sageControl"];
    UITextField *emailField = [controller valueForKey:@"emailTextField"];
    UIStackView *statusRow = [controller valueForKey:@"statusChipRow"];

    XCTAssertTrue([sageChip isDescendantOfView:statusRow]);
    XCTAssertEqualObjects([sageChip titleForState:UIControlStateNormal], @"SAGE");
    XCTAssertEqualObjects(emailField.attributedPlaceholder.string, @"电邮（选填）");

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"toggleSageAction:") withObject:sageChip];
#pragma clang diagnostic pop
    XCTAssertEqualObjects([sageChip titleForState:UIControlStateNormal], @"SAGE 已开启");
    XCTAssertTrue(sageChip.selected);
    XCTAssertEqualObjects(emailField.attributedPlaceholder.string, @"SAGE");
    XCTAssertTrue([sageChip.accessibilityLabel containsString:@"已开启"]);
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"preparePostSenderForSubmission")];
#pragma clang diagnostic pop
    XCTAssertEqualObjects(controller.postSender.email, @"sage");

    emailField.text = @"a@b.com";
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"toggleSageAction:") withObject:sageChip];
#pragma clang diagnostic pop
    XCTAssertEqualObjects([sageChip titleForState:UIControlStateNormal], @"SAGE");
    XCTAssertFalse(sageChip.selected);
    XCTAssertEqualObjects(emailField.attributedPlaceholder.string, @"电邮（选填）");
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [controller performSelector:NSSelectorFromString(@"preparePostSenderForSubmission")];
#pragma clang diagnostic pop
    XCTAssertEqualObjects(controller.postSender.email, @"a@b.com");
}

- (void)testAttachmentChipRemovesImageThroughExistingRemovalPath {
    czzPostViewController *controller = [self hostComposerWithMode:postViewControllerModeNew];
    UIView *chip = [controller valueForKey:@"attachmentChip"];
    UILabel *label = [controller valueForKey:@"attachmentChipLabel"];
    UIImageView *thumbnail = [controller valueForKey:@"attachmentThumbnailView"];
    UIButton *removeButton = [controller valueForKey:@"attachmentRemoveButton"];

    XCTAssertTrue(chip.hidden, @"the attachment chip stays hidden until an image is attached");
    NSData *png = UIImagePNGRepresentation([self sampleImage]);
    [controller setValue:png forKey:@"pickedImageData"];
    XCTAssertFalse(chip.hidden);
    XCTAssertEqualObjects(label.text, @"图片 1");
    XCTAssertNotNil(thumbnail.image);
    XCTAssertEqualObjects(controller.postSender.imgData, png);
    XCTAssertTrue([removeButton isDescendantOfView:chip]);
    XCTAssertEqualObjects(removeButton.accessibilityLabel, @"移除图片");

    [removeButton sendActionsForControlEvents:UIControlEventTouchUpInside];
    XCTAssertTrue(chip.hidden);
    XCTAssertNil([controller valueForKey:@"pickedImageData"]);
    UIImageView *postImageView = [controller valueForKey:@"postImageView"];
    XCTAssertNil(postImageView.image);
    XCTAssertNil(controller.postSender.imgData);
}

- (void)testAttachedImageHidesLegacyPreviewAndKeepsChipInNewAndReplyComposers {
    NSData *png = UIImagePNGRepresentation([self sampleImage]);
    NSArray<NSNumber *> *modes = @[@(postViewControllerModeNew), @(postViewControllerModeReply)];
    for (NSNumber *modeNumber in modes) {
        postViewControllerMode mode = (postViewControllerMode)modeNumber.integerValue;
        czzPostViewController *controller = [self hostComposerWithMode:mode];
        UIView *chip = [controller valueForKey:@"attachmentChip"];
        UILabel *chipLabel = [controller valueForKey:@"attachmentChipLabel"];
        UIImageView *thumbnail = [controller valueForKey:@"attachmentThumbnailView"];
        UIView *previewWrapper = [controller valueForKey:@"previewWrapper"];
        UIView *imageSlot = [controller valueForKey:@"imageSlotContainer"];
        UILabel *imageTitle = [controller valueForKey:@"imageTitleLabel"];
        UILabel *imageSubtitle = [controller valueForKey:@"imageSubtitleLabel"];
        UIButton *addImageButton = [controller valueForKey:@"addImageButton"];
        UIImageView *postImageView = [controller valueForKey:@"postImageView"];

        XCTAssertTrue(chip.hidden, @"the attachment chip starts hidden");
        XCTAssertFalse(addImageButton.hidden, @"the empty state should offer 添加图片");
        if (mode == postViewControllerModeNew) {
            XCTAssertFalse(imageSlot.hidden, @"the empty image slot should be visible");
        }
        XCTAssertTrue(previewWrapper.hidden, @"the legacy preview should be hidden when empty");

        [controller setValue:png forKey:@"pickedImageData"];
        [controller.view layoutIfNeeded];

        XCTAssertNotNil(postImageView.image);
        XCTAssertFalse(chip.hidden, @"the attachment chip must stay visible as the only indicator");
        XCTAssertEqualObjects(chipLabel.text, @"图片 1");
        XCTAssertNotNil(thumbnail.image);
        XCTAssertTrue(previewWrapper.hidden, @"the legacy preview must be hidden while an image is attached");
        XCTAssertTrue(imageTitle.hidden, @"the legacy 已添加 1 张图片 title must stay hidden");
        XCTAssertTrue(imageSubtitle.hidden, @"the legacy remove guidance must stay hidden");
        XCTAssertTrue(addImageButton.hidden);
        XCTAssertTrue(imageSlot.hidden, @"the whole image slot must collapse while an image is attached");
        XCTAssertLessThan(CGRectGetHeight(imageSlot.frame), 0.5, @"the collapsed image slot must take no layout space");

        UIButton *removeButton = [controller valueForKey:@"attachmentRemoveButton"];
        [removeButton sendActionsForControlEvents:UIControlEventTouchUpInside];
        [controller.view layoutIfNeeded];

        XCTAssertTrue(chip.hidden);
        XCTAssertNil(postImageView.image);
        if (mode == postViewControllerModeNew) {
            XCTAssertFalse(imageSlot.hidden, @"removing the image should restore the empty state");
        }
        XCTAssertFalse(addImageButton.hidden, @"removing the image should restore the 添加图片 button");
        XCTAssertFalse(imageSubtitle.hidden);
        XCTAssertEqualObjects(imageSubtitle.text, @"仅支持 1 张图片");
        XCTAssertTrue(previewWrapper.hidden);
    }
}

- (void)testDisplayOnlyAndReportComposersStillShowAttachedImagePreview {
    NSData *png = UIImagePNGRepresentation([self sampleImage]);

    czzPostViewController *displayController = [czzPostViewController new];
    displayController.postMode = postViewControllerModeDisplayOnly;
    czzPostSender *displaySender = [czzPostSender new];
    displaySender.content = @"read only";
    [displaySender setImgData:png format:@"png"];
    displayController.displayPostSender = displaySender;
    [self host:displayController];
    UIView *displayPreview = [displayController valueForKey:@"previewWrapper"];
    UIImageView *displayImageView = [displayController valueForKey:@"postImageView"];
    UIView *displaySlot = [displayController valueForKey:@"imageSlotContainer"];
    UIView *displayChip = [displayController valueForKey:@"attachmentChip"];
    XCTAssertNotNil(displayImageView.image);
    XCTAssertFalse(displayPreview.hidden);
    XCTAssertFalse(displaySlot.hidden);
    XCTAssertTrue(displayChip.hidden);

    czzPostViewController *reportController = [self hostComposerWithMode:postViewControllerModeReport];
    [reportController setValue:png forKey:@"pickedImageData"];
    [reportController.view layoutIfNeeded];
    UIView *reportPreview = [reportController valueForKey:@"previewWrapper"];
    UIImageView *reportImageView = [reportController valueForKey:@"postImageView"];
    UIView *reportSlot = [reportController valueForKey:@"imageSlotContainer"];
    UIView *reportChip = [reportController valueForKey:@"attachmentChip"];
    XCTAssertNotNil(reportImageView.image);
    XCTAssertFalse(reportPreview.hidden);
    XCTAssertFalse(reportSlot.hidden);
    XCTAssertTrue(reportChip.hidden);
}

- (void)testStatusChipRowShowsForumAndHidesForDisplayOnlyAndReport {
    czzPostViewController *newController = [self hostComposerWithMode:postViewControllerModeNew];
    UIScrollView *newStatus = [newController valueForKey:@"statusChipScrollView"];
    UIButton *forumChip = [newController valueForKey:@"forumStatusChip"];
    XCTAssertFalse(newStatus.hidden);
    XCTAssertEqualObjects([forumChip titleForState:UIControlStateNormal], @"综合版1");

    czzPostViewController *replyController = [self hostComposerWithMode:postViewControllerModeReply];
    XCTAssertFalse([(UIView *)[replyController valueForKey:@"statusChipScrollView"] isHidden]);

    czzPostViewController *displayController = [czzPostViewController new];
    displayController.postMode = postViewControllerModeDisplayOnly;
    czzPostSender *displaySender = [czzPostSender new];
    displaySender.content = @"read only";
    displayController.displayPostSender = displaySender;
    [self host:displayController];
    XCTAssertTrue([(UIView *)[displayController valueForKey:@"statusChipScrollView"] isHidden]);

    czzPostViewController *reportController = [self hostComposerWithMode:postViewControllerModeReport];
    XCTAssertTrue([(UIView *)[reportController valueForKey:@"statusChipScrollView"] isHidden]);
}

- (void)assertComposerToolbarHasFourActions:(czzPostViewController *)controller {
    UIToolbar *toolbar = (UIToolbar *)controller.postTextView.inputAccessoryView;
    XCTAssertTrue([toolbar isKindOfClass:[UIToolbar class]]);
    NSMutableArray<NSString *> *titles = [NSMutableArray new];
    NSUInteger spacerItems = 0;
    for (UIBarButtonItem *item in toolbar.items) {
        if (item.customView) {
            XCTAssertTrue([item.customView isKindOfClass:[UIButton class]]);
            UIButton *button = (UIButton *)item.customView;
            XCTAssertNotNil([button imageForState:UIControlStateNormal], @"toolbar actions need icons");
            NSString *title = [button titleForState:UIControlStateNormal];
            XCTAssertNotNil(title);
            if (title) {
                [titles addObject:title];
            }
            BOOL hasMinimumHeight = NO;
            BOOL hasMinimumWidth = NO;
            for (NSLayoutConstraint *constraint in button.constraints) {
                if (constraint.firstAttribute == NSLayoutAttributeHeight
                    && constraint.relation == NSLayoutRelationGreaterThanOrEqual
                    && constraint.constant >= 44) {
                    hasMinimumHeight = YES;
                }
                if (constraint.firstAttribute == NSLayoutAttributeWidth
                    && constraint.relation == NSLayoutRelationGreaterThanOrEqual
                    && constraint.constant >= 44) {
                    hasMinimumWidth = YES;
                }
            }
            XCTAssertTrue(hasMinimumHeight && hasMinimumWidth, @"tap target must be at least 44pt");
        } else {
            spacerItems += 1;
        }
    }
    XCTAssertEqualObjects(titles, (@[@"表情", @"图片", @"草稿", @"收起"]));
    XCTAssertEqual(spacerItems, 5u, @"the four actions should be evenly spaced");
    XCTAssertEqual(toolbar.items.count, 9u);
}

- (void)testComposerToolbarHasExactlyFourActionsForNewThreadsAndReplies {
    czzPostViewController *newController = [self hostComposerWithMode:postViewControllerModeNew];
    [self assertComposerToolbarHasFourActions:newController];
    UIButton *addImageButton = [newController valueForKey:@"addImageButton"];
    XCTAssertEqual(addImageButton.titleLabel.numberOfLines, 1, @"添加图片 should stay on one line");

    czzPostViewController *replyController = [self hostComposerWithMode:postViewControllerModeReply];
    [self assertComposerToolbarHasFourActions:replyController];
}

- (void)testKeyboardDidShowResetsFittingComposerToTopWithAttachedImage {
    NSData *png = UIImagePNGRepresentation([self sampleImage]);
    NSArray<NSNumber *> *modes = @[@(postViewControllerModeNew), @(postViewControllerModeReply)];
    for (NSNumber *modeNumber in modes) {
        postViewControllerMode mode = (postViewControllerMode)modeNumber.integerValue;
        czzPostViewController *controller = [self hostComposerWithMode:mode];
        [controller setValue:png forKey:@"pickedImageData"];

        UIScrollView *scrollView = [controller valueForKey:@"contentScrollView"];
        [self simulateKeyboardWillShowForController:controller];
        CGFloat neededBottom = CGRectGetMaxY([self statusChipRectInScrollView:scrollView controller:controller]) + 12;
        [self pinComposerScrollView:scrollView toHeight:neededBottom + 8];
        [controller.view layoutIfNeeded];

        // Simulate UIKit scrolling an ancestor view too far when the text view
        // becomes first responder.
        scrollView.contentOffset = CGPointMake(0, 70);
        [self simulateKeyboardDidShowForController:controller];

        XCTAssertEqualWithAccuracy(scrollView.contentOffset.y, 0, 0.5,
                                   @"mode %ld should return to the top when the whole form fits", (long)mode);
        CGRect statusRect = [self statusChipRectInScrollView:scrollView controller:controller];
        XCTAssertLessThanOrEqual(CGRectGetMaxY(statusRect) + 12, CGRectGetHeight(scrollView.bounds) + 0.5,
                                 @"status chips should remain visible");
        UIView *topView = mode == postViewControllerModeNew
            ? [controller valueForKey:@"forumChipRow"]
            : [controller valueForKey:@"contextContainer"];
        XCTAssertFalse(topView.hidden);
        CGRect topRect = [topView convertRect:topView.bounds toView:scrollView];
        XCTAssertGreaterThanOrEqual(CGRectGetMinY(topRect) - scrollView.contentOffset.y, -0.5,
                                    @"the reply context card or forum badges should stay visible");
    }
}

- (void)testAttachingImageWhileKeyboardOpenReturnsToTopAfterDeferredLayout {
    NSData *png = UIImagePNGRepresentation([self sampleImage]);
    NSArray<NSNumber *> *modes = @[@(postViewControllerModeNew), @(postViewControllerModeReply)];
    for (NSNumber *modeNumber in modes) {
        postViewControllerMode mode = (postViewControllerMode)modeNumber.integerValue;
        czzPostViewController *controller = [self hostComposerWithMode:mode];
        UIScrollView *scrollView = [controller valueForKey:@"contentScrollView"];
        [self pinComposerScrollView:scrollView toHeight:400];
        [self simulateKeyboardWillShowForController:controller];

        [controller setValue:png forKey:@"pickedImageData"];
        [controller.view layoutIfNeeded];
        CGFloat neededBottom = CGRectGetMaxY([self statusChipRectInScrollView:scrollView controller:controller]) + 12;
        [self pinComposerScrollView:scrollView toHeight:neededBottom + 8];
        [controller.view layoutIfNeeded];
        [self settleComposer:controller];
        scrollView.contentOffset = CGPointMake(0, 70);

        // Attach again after setting the stale offset so the assertion always
        // observes a newly scheduled deferred adjustment.
        [controller setValue:nil forKey:@"pickedImageData"];
        [controller setValue:png forKey:@"pickedImageData"];
        scrollView.contentOffset = CGPointMake(0, 70);
        XCTAssertTrue([[controller valueForKey:@"statusChipRowAdjustmentScheduled"] boolValue]);
        [self settleComposer:controller];

        XCTAssertEqualWithAccuracy(scrollView.contentOffset.y, 0, 0.5,
                                   @"mode %ld should return to the top after attaching an image", (long)mode);
        CGRect statusRect = [self statusChipRectInScrollView:scrollView controller:controller];
        XCTAssertLessThanOrEqual(CGRectGetMaxY(statusRect) + 12, CGRectGetHeight(scrollView.bounds) + 0.5);
    }
}

- (void)testKeyboardDidShowScrollsOnlyAsNeededWhenFormDoesNotFit {
    NSData *png = UIImagePNGRepresentation([self sampleImage]);
    czzPostViewController *controller = [self hostComposerWithMode:postViewControllerModeReply];
    [controller setValue:png forKey:@"pickedImageData"];
    UIScrollView *scrollView = [controller valueForKey:@"contentScrollView"];
    [self simulateKeyboardWillShowForController:controller];
    CGFloat neededBottom = CGRectGetMaxY([self statusChipRectInScrollView:scrollView controller:controller]) + 12;
    CGFloat visibleHeight = neededBottom - 35;
    [self pinComposerScrollView:scrollView toHeight:visibleHeight];
    [controller.view layoutIfNeeded];

    scrollView.contentOffset = CGPointZero;
    [self simulateKeyboardDidShowForController:controller];
    CGFloat expectedOffset = neededBottom - visibleHeight;
    XCTAssertEqualWithAccuracy(scrollView.contentOffset.y, expectedOffset, 1.0,
                               @"should scroll just enough to reveal the chips");

    // An over-scrolled position must be reduced to the minimum required offset.
    scrollView.contentOffset = CGPointMake(0, expectedOffset + 60);
    [self simulateKeyboardDidShowForController:controller];
    XCTAssertEqualWithAccuracy(scrollView.contentOffset.y, expectedOffset, 1.0,
                               @"should not keep excessive scroll offset");
    CGRect statusRect = [self statusChipRectInScrollView:scrollView controller:controller];
    XCTAssertEqualWithAccuracy(CGRectGetMaxY(statusRect) + 12 - scrollView.contentOffset.y,
                               visibleHeight, 1.0,
                               @"status chips and bottom padding should align with the visible bottom");
}

- (void)testComposerPreservesManualScrollWhileTyping {
    NSData *png = UIImagePNGRepresentation([self sampleImage]);
    czzPostViewController *controller = [self hostComposerWithMode:postViewControllerModeReply];
    [controller setValue:png forKey:@"pickedImageData"];
    UIScrollView *scrollView = [controller valueForKey:@"contentScrollView"];
    [self simulateKeyboardWillShowForController:controller];
    CGFloat neededBottom = CGRectGetMaxY([self statusChipRectInScrollView:scrollView controller:controller]) + 12;
    [self pinComposerScrollView:scrollView toHeight:neededBottom + 8];
    [controller.view layoutIfNeeded];
    [self simulateKeyboardDidShowForController:controller];
    [self settleComposer:controller];
    XCTAssertEqualWithAccuracy(scrollView.contentOffset.y, 0, 0.5);

    scrollView.contentOffset = CGPointMake(0, 24);
    controller.postTextView.text = @"typing";
    [controller.view setNeedsLayout];
    [controller.view layoutIfNeeded];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    XCTAssertEqualWithAccuracy(scrollView.contentOffset.y, 24, 0.5,
                               @"typing and normal layout must not yank the user's scroll position");
}

@end
