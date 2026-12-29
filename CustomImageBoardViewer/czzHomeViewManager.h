//
//  czzThreadList.h
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 30/11/2014.
//  Copyright (c) 2014 Craig. All rights reserved.
//

#import "czzThread.h"
#import "czzForum.h"
#import "czzSettingsCentre.h"
#import "czzAppDelegate.h"
#import "czzThreadDownloader.h"

#import <Foundation/Foundation.h>

extern NSString * const kHomeViewManagerContentDidChangeNotification;

@class czzHomeViewManager, ContentPage;
@protocol czzHomeViewManagerDelegate <NSObject>
@optional
-(void)viewManagerDownloadStateChanged:(czzHomeViewManager*)homeViewManager;
-(void)homeViewManager:(czzHomeViewManager*)homeViewManager threadListProcessed:(BOOL)wasSuccessul newThreads:(NSArray*)newThreads allThreads:(NSArray*)allThreads;
-(void)homeViewManager:(czzHomeViewManager*)homeViewManager threadContentProcessed:(BOOL)wasSuccessul newThreads:(NSArray*)newThreads allThreads:(NSArray*)allThreads;
- (void)homeViewManager:(czzHomeViewManager*)homeViewManager wantsToScrollToContentOffset:(CGPoint)offset;

//updates
-(void)homeViewManager:(czzHomeViewManager*)homeViewManager downloadProgressUpdated:(CGFloat)progress;
-(void)homeViewManager:(czzHomeViewManager*)homeViewManager downloadSuccessful:(BOOL)wasSuccessful;

// Need to reload
-(void)homeViewManagerWantsToReload:(czzHomeViewManager*)manager;
-(void)homeViewManager:(czzHomeViewManager*)homeViewManager wantsToShowContentForThread:(czzThread*)thread;

@end

@interface czzHomeViewManager : NSObject <czzThreadDownloaderDelegate>
@property (nonatomic, assign) BOOL shouldHideImageForThisForum;
@property (nonatomic, strong) czzForum *forum;
@property (nonatomic, assign) NSInteger pageNumber;
@property (nonatomic, assign) NSInteger totalPages;
@property (nonatomic, strong) NSMutableArray<ContentPage *> *threads;
@property (nonatomic, strong) NSArray *lastBatchOfThreads;
@property (nonatomic, weak) id<czzHomeViewManagerDelegate> delegate;
@property (nonatomic, readonly) BOOL isDownloading;
@property (nonatomic, readonly) NSString *baseURLString;
@property (nonatomic, assign) CGPoint currentOffSet;
@property (nonatomic, strong) czzThread *displayedThread;
@property (nonatomic, strong) ContentPage *latestResponses;
@property (nonatomic, strong) czzThreadDownloader *downloader;
@property (nonatomic, assign) BOOL isShowingLatestResponse;
// 0 = all source forums. Applies only while showing a timeline; filters the
// already-loaded timeline threads locally by their fid.
@property (nonatomic, assign) NSInteger timelineSourceForumFilterID;
@property (nonatomic, strong, readonly) NSError *lastDownloadError;

- (void)refresh;
- (void)reloadData;
- (void)loadPreviousPage;
- (void)loadMoreThreads;
- (void)loadMoreThreads:(NSInteger)pageNumber;
// Upper bound applied to page requests. Thread view overrides this in PO mode
// because the PO page count is not derived from the total ReplyCount.
- (NSInteger)maximumPageNumberForLoading;
// Switches Home to the selected timeline without clearing the source-forum filter.
- (void)showTimelinePreservingSourceForumFilter;
// Switches Home to the selected timeline for a picker selection. A changed
// selection forces a reload; re-picking the current timeline only switches
// when Home was showing a forum, avoiding duplicate downloads.
- (void)activateTimelineForSelection:(BOOL)forceReload;
- (void)loadLatestResponse;
- (void)removeAll;

- (void)scrollToContentOffset:(CGPoint)offset;
- (void)showContentWithThread:(czzThread*)thread;
- (void)highlightUID:(NSString *)UID;
- (void)blockUID:(NSString *)UID;

+ (instancetype)sharedManager;
@end
