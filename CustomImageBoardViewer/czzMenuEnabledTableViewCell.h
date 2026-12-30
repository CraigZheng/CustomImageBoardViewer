//
//  czzMenuEnabledTableViewCell.h
//  CustomImageBoardViewer
//
//  Created by Craig on 31/12/2013.
//  Copyright (c) 2013 Craig. All rights reserved.
//

/*
 sub class uitableview cell to enable custom menu action
 */

#define THREAD_VIEW_CELL_MARGIN 4 * 2

#define THREAD_VIEW_CELL_IDENTIFIER @"thread_cell_identifier"

#import <UIKit/UIKit.h>
#import "czzThread.h"
#import "czzImageDownloaderManager.h"

extern NSInteger kCellImageViewHeight;

typedef NS_ENUM(NSInteger, threadViewCellType) {
    threadViewCellTypeHome = 1,
    threadViewCellTypeThread = 2,
    threadViewCellTypeUndefined = 0
};

@class czzMenuEnabledTableViewCell, czzThreadViewCellHeaderView, czzThreadViewCellFooterView;

@protocol czzMenuEnabledTableViewCellProtocol <NSObject>
@optional
-(void)userTapInQuotedText:(NSString*)text;
-(void)userTapInImageView:(id)sender;
// Menu actions
- (void)userWantsToReply:(czzThread *)thread inParentThread:(czzThread *)parentThread;
- (void)userWantsToReport:(czzThread *)thread inParentThread:(czzThread *)parentThread;
- (void)userWantsToTemporarilyHighlightUser:(NSString *)UID;
- (void)userWantsToHighlightUser:(NSString *)UID;
- (void)userWantsToBlockUser:(NSString *)UID;
- (void)userWantsToSearch:(czzThread *)thread;
// UI command
- (void)threadViewCellContentChanged:(czzMenuEnabledTableViewCell *)cell;
@end

@interface czzMenuEnabledTableViewCell : UITableViewCell <czzImageDownloaderManagerDelegate, UITextViewDelegate>
@property NSIndexPath *myIndexPath;

@property (weak, nonatomic) id<czzMenuEnabledTableViewCellProtocol> delegate;
@property (weak, nonatomic) UITextView *contentLabel;
@property (weak, nonatomic) czzThreadViewCellHeaderView *cellHeaderView;
@property (weak, nonatomic) czzThreadViewCellFooterView *cellFooterView;
@property (weak, nonatomic) UIImageView *cellImageView;
@property (readonly, nonatomic) UIImage *placeholderImage;
@property NSDictionary *downloadedImages;
@property (assign, nonatomic) BOOL shouldBlock;
@property (assign, nonatomic) BOOL shouldAllowClickOnImage;
@property (nonatomic, assign) BOOL shouldTemporarilyHighlight;
@property (nonatomic, strong) NSMutableArray *links;
@property (nonatomic, strong) czzThread *parentThread;
@property (nonatomic, strong) czzThread *thread;
@property (nonatomic, assign) BOOL bigImageMode;
@property (nonatomic, assign) BOOL allowImage;
@property (nonatomic, assign) BOOL nightyMode;
@property (nonatomic, assign) threadViewCellType cellType;
@property (nonatomic, strong) UIColor *highlightColour;
@property (nonatomic, strong) NSString *nickname;

- (void)renderContent;
/// Reveals the spoiler range containing the given character index and re-renders.
- (BOOL)revealSpoilerAtCharacterIndex:(NSUInteger)characterIndex;
/// Opens a chosen link, either as a quoted thread or through the system.
- (void)openLink:(NSString *)buttonTitle;
/// Builds the link picker for the current cell content (for testing).
- (UIAlertController *)linkPicker;
- (void)tapOnImageView:(id)sender;

/// Builds the shared normal-mode thread cell used by every thread list.
+ (instancetype)threadCell;

/// Subclass hooks: buildViews lays out the cell, commonInit wires up behaviour.
- (void)buildViews;
- (void)commonInit;

/// The GIF badge shown over the preview image.
@property (strong, nonatomic, readonly) UILabel *gifLabel;

#pragma mark - Menu actions.
- (void)menuActionCopy:(id)sender;
- (void)menuActionReply:(id)sender;
- (void)menuActionOpen:(id)sender;
- (void)menuActionTemporarilyHighlight:(id)sender;
- (void)menuActionHighlight:(id)sender;
- (void)menuActionSearch:(id)sender;
- (void)menuActionBlock:(id)sender;
- (void)menuActionReport:(id)sender;
@end
