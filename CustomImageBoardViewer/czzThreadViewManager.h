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
