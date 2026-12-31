//
//  VerifyEmojiSelection.m
//  Selecting the last emoticon must not read past the end of the pack.
//

#import <XCTest/XCTest.h>
#import "czzEmojiCollectionViewController.h"
#import "czzEmojiCollectionViewCell.h"

@interface VerifyEmojiSelection : XCTestCase <czzEmojiCollectionViewControllerDelegate>
@property (nonatomic, assign) BOOL selected;
@property (nonatomic, assign) BOOL selectedDice;
@property (nonatomic, assign) BOOL cancelled;
@property (nonatomic, copy) NSString *selectedEmoji;
@end

@implementation VerifyEmojiSelection

- (void)emojiSelected:(NSString *)emoji { self.selectedEmoji = emoji; }
- (void)emoticonSelected:(UIImage *)emoticon { self.selected = YES; }
- (void)diceSelected { self.selectedDice = YES; }
- (void)emojiPickerDidCancel { self.cancelled = YES; }

- (void)testSelectingPastTheEndIsIgnored {
    czzEmojiCollectionViewController *controller = [czzEmojiCollectionViewController new];
    controller.delegate = self;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:controller];
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    window.rootViewController = nav;
    [window makeKeyAndVisible];
    [controller.view layoutIfNeeded];

    UICollectionView *collectionView = controller.emojiCollectionView;
    NSInteger itemCount = [collectionView numberOfItemsInSection:0];
    XCTAssertGreaterThan(itemCount, 0, @"emo pack should have items");

    // Exactly at the end: previously <= let this through and crashed on indexing.
    NSIndexPath *outOfRange = [NSIndexPath indexPathForItem:itemCount inSection:0];
    XCTAssertNoThrow([collectionView.delegate collectionView:collectionView didSelectItemAtIndexPath:outOfRange],
                     @"out of range selection must be ignored");

    // A valid last item still works.
    self.selected = NO;
    NSIndexPath *last = [NSIndexPath indexPathForItem:itemCount - 1 inSection:0];
    XCTAssertNoThrow([collectionView.delegate collectionView:collectionView didSelectItemAtIndexPath:last]);
}

- (void)testDiceTileIsFirstInEveryPackAndSelectsDice {
    czzEmojiCollectionViewController *controller = [czzEmojiCollectionViewController new];
    controller.delegate = self;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:controller];
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    window.rootViewController = nav;
    [window makeKeyAndVisible];
    [controller.view layoutIfNeeded];

    UICollectionView *collectionView = controller.emojiCollectionView;
    id<UICollectionViewDataSource> dataSource = collectionView.dataSource;
    NSIndexPath *firstPath = [NSIndexPath indexPathForItem:0 inSection:0];

    UICollectionViewCell *firstCell = [dataSource collectionView:collectionView cellForItemAtIndexPath:firstPath];
    XCTAssertTrue([firstCell isKindOfClass:[czzEmojiCollectionViewCell class]]);
    XCTAssertEqualObjects(((czzEmojiCollectionViewCell *)firstCell).emojiLabel.text, @"骰子 [0,9]",
                          @"the dice tile must be the first tile when the panel opens");

    self.selectedDice = NO;
    self.selectedEmoji = nil;
    [collectionView.delegate collectionView:collectionView didSelectItemAtIndexPath:firstPath];
    XCTAssertTrue(self.selectedDice);
    XCTAssertNil(self.selectedEmoji);

    // Switch to the emoticon packs; the dice tile stays first in each pack.
    UISegmentedControl *source = [controller valueForKey:@"emojiSelectorSegmentedControl"];
    source.selectedSegmentIndex = 2;
    [controller performSelector:NSSelectorFromString(@"selectSourceAction:") withObject:source];
    UISegmentedControl *pack = [controller valueForKey:@"emoPackPickerSegmentedControl"];
    for (NSInteger packIndex = 0; packIndex < 4; packIndex++) {
        pack.selectedSegmentIndex = packIndex;
        [controller performSelector:NSSelectorFromString(@"emoPackSelectionChanged:") withObject:pack];
        UICollectionViewCell *cell = [dataSource collectionView:collectionView cellForItemAtIndexPath:firstPath];
        XCTAssertTrue([cell isKindOfClass:[czzEmojiCollectionViewCell class]]);
        XCTAssertEqualObjects(((czzEmojiCollectionViewCell *)cell).emojiLabel.text, @"骰子 [0,9]");
    }
}

- (void)testCancelNotifiesDelegate {
    czzEmojiCollectionViewController *controller = [czzEmojiCollectionViewController new];
    controller.delegate = self;
    self.cancelled = NO;
    [controller cancelAction:nil];
    XCTAssertTrue([[controller valueForKey:@"notifyDelegateOnDismiss"] boolValue]);
    [controller viewDidDisappear:NO];
    XCTAssertTrue(self.cancelled, @"cancelling the emoji sheet must notify the composer to restore the keyboard");
}

@end
