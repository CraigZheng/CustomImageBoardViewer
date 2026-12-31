//
//  czzSubThreadList.h
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 30/11/2014.
//  Copyright (c) 2014 Craig. All rights reserved.
//

#import "czzHomeViewManager.h"

@class czzThreadViewManager;
@protocol czzThreadViewManagerDelegate <czzHomeViewManagerDelegate>
@optional
- (void)viewManagerContinousDownloadUpdated:(czzThreadViewManager *)viewManager;
- (void)viewManager:(czzThreadViewManager *)viewManager continousDownloadCompleted:(BOOL)success;
@end

@interface czzThreadViewManager : czzHomeViewManager
@property (strong, nonatomic) NSString* parentID;
@property (weak, nonatomic) czzThread *parentThread;
@property (weak, nonatomic) id<czzThreadViewManagerDelegate> delegate;
@property (readonly, nonatomic) BOOL isMassiveDownloading;
@property (readonly, nonatomic) NSInteger totalPages;
// Whole-thread reply count retained from normal /Api/thread responses.
// /Api/po's ReplyCount counts only PO-authored replies, so this value is kept
// for subscription read progress while browsing PO pages.
@property (readonly, nonatomic) NSInteger totalThreadReplyCount;
// YES when a page returned only already-loaded replies or an empty reply list.
@property (readonly, nonatomic) BOOL hasReachedEndOfAvailablePages;
// When enabled, pages are fetched from Api/po instead of Api/thread and then
// filtered server-side (kept per-thread; the UI toggle drives this).
@property (nonatomic, assign) BOOL shouldUseServerSidePOFilter;

- (void)reset;
- (void)loadAll;
- (void)stopAllOperation;
- (void)jumpToPage:(NSInteger)page;
- (void)setOnlyShowUserID:(NSString*)userID;
- (instancetype)initWithParentThread:(czzThread*)thread andForum:(czzForum*)forum;

// Remembers the page the reader was on, in NSUserDefaults. This is the "记录页码"
// feature, not the removed thread-content cache; it stores one small record per
// thread, and only while that setting is on.
- (NSString*)saveCurrentState;
- (void)restorePreviousState;

// Converts page numbers written by older versions to the current key format and
// drops the old keys. Safe to call repeatedly; does the work once.
+ (void)migrateLegacyRecordedPageNumbersIfNeeded;
@end
