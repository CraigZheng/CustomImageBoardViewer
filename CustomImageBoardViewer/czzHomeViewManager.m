//
//  czzThreadList.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 30/11/2014.
//  Copyright (c) 2014 Craig. All rights reserved.
//

#import "czzHomeViewManager.h"
#import "czzImageCacheManager.h"
#import "czzImageDownloaderManager.h"
#import "czzMarkerManager.h"
#import "czzNavigationController.h"
#import "CustomImageBoardViewer-Swift.h"
#import "czzAPIClient.h"
#import "czzTimelineManager.h"
#import "czzTimeline.h"

NSString * const kHomeViewManagerContentDidChangeNotification = @"czzHomeViewManagerContentDidChangeNotification";

@interface czzHomeViewManager ()
@property (nonatomic, assign) BOOL isDownloading;
@property (nonatomic, strong) LatestResponseDownloader *latestResponseDownloader;
@property (nonatomic, strong, readwrite) NSError *lastDownloadError;
@property (nonatomic, assign, readwrite) BOOL isLoadingTimeline;
@property (nonatomic, strong, readwrite) NSError *timelineLoadError;
@property (nonatomic, strong) id timelineObserver;
@property (nonatomic, strong) id markerObserver;
@property (nonatomic, assign) NSInteger lastActivatedSelectionTimelineID;
@property (nonatomic, assign) NSInteger currentTimelineID;
@property (nonatomic, assign) NSInteger inFlightTimelineID;
@property (nonatomic, assign) NSInteger inFlightTimelinePageNumber;
@property (nonatomic, assign) NSInteger timelineDataTimelineID;
@property (nonatomic, assign) BOOL hasFailedTimelinePage;
@property (nonatomic, assign) NSInteger failedTimelinePageNumber;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSSet<NSNumber *> *> *timelineForumIDsByPage;
@property (nonatomic, strong) NSMutableSet<NSNumber *> *loadedThreadIDs;
@property (nonatomic, assign, readwrite) BOOL hasReachedEndOfAvailablePages;
- (BOOL)syncTimelineContextToSelection:(NSInteger)timelineID;
- (void)startTimelinePageLoad:(NSInteger)pageNumber;
- (void)clearTimelineData;
- (void)clearTimelineDataPreservingSourceForums;
- (NSSet<NSNumber *> *)sourceForumIDsFromThreads:(NSArray<czzThread *> *)threads;
@end

@implementation czzHomeViewManager

-(instancetype)init {
    self = [super init];
    if (self) {
        self.pageNumber = self.totalPages = 1;
        self.currentTimelineID = [czzTimelineManager sharedManager].selectedTimelineID;
        self.timelineForumIDsByPage = [NSMutableDictionary new];
        self.loadedThreadIDs = [NSMutableSet new];
        __weak id weakSelf = self;
        self.markerObserver = [[NSNotificationCenter defaultCenter] addObserverForName:MarkerManagerDidUpdateNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(NSNotification * _Nonnull note) {
                                                          [weakSelf reloadData];
                                                      }];
    }
    self.latestResponseDownloader = [LatestResponseDownloader new];
    self.latestResponseDownloader.delegate = self;
    __weak typeof(self) weakSelf = self;
    self.timelineObserver = [[NSNotificationCenter defaultCenter] addObserverForName:kSelectedTimelineDidChangeNotification
                                                                               object:nil
                                                                                queue:[NSOperationQueue mainQueue]
                                                                           usingBlock:^(NSNotification * _Nonnull note) {
        czzHomeViewManager *strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        NSString *reason = note.userInfo[kTimelineChangeReasonKey];
        if ([reason isEqualToString:kTimelineChangeReasonMetadata]) {
            // The selection did not change; only its cached name/notice refreshed.
            return;
        }
        if ([reason isEqualToString:kTimelineChangeReasonSelection]) {
            // Picker selection from either screen enters timeline mode and
            // reloads once, replacing the old picker -> kPickedTimeline path.
            [strongSelf activateTimelineForSelection:YES];
            return;
        }
        BOOL changed = [strongSelf syncTimelineContextToSelection:[czzTimelineManager sharedManager].selectedTimelineID];
        strongSelf.lastActivatedSelectionTimelineID = 0;
        if (strongSelf.isShowingLatestResponse) {
            [strongSelf refresh];
            [strongSelf reloadData];
        } else if (changed) {
            [strongSelf reloadData];
        }
    }];
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    if (self.timelineObserver) {
        [[NSNotificationCenter defaultCenter] removeObserver:self.timelineObserver];
    }
    if (self.markerObserver) {
        [[NSNotificationCenter defaultCenter] removeObserver:self.markerObserver];
    }
}

#pragma mark - reload/refresh actions
- (void)reloadData {
    if ([self.delegate respondsToSelector:@selector(homeViewManagerWantsToReload:)]) {
        [self.delegate homeViewManagerWantsToReload:self];
    }
}

-(void)refresh {
  [self syncTimelineContextToSelection:[czzTimelineManager sharedManager].selectedTimelineID];
  // A refresh always resets accumulated timeline source forums, even when the
  // selected timeline itself has not changed.
  [self clearTimelineData];
  [self removeAll];
  self.isShowingLatestResponse ? [self loadLatestResponse] : [self loadMoreThreads:self.pageNumber];
}

- (void)loadLatestResponse {
    [self.downloader stop];
    [self startTimelinePageLoad:MAX(1, self.pageNumber)];
}

- (void)showTimelinePreservingSourceForumFilter {
    NSInteger selectedTimelineID = [czzTimelineManager sharedManager].selectedTimelineID;
    BOOL selectionChanged = [self syncTimelineContextToSelection:selectedTimelineID];
    BOOL wasShowingTimeline = self.isShowingLatestResponse;
    self.isShowingLatestResponse = YES;
    if (!wasShowingTimeline || selectionChanged) {
        self.threads = nil;
        self.lastBatchOfThreads = nil;
        if (self.isLoadingTimeline && self.inFlightTimelineID == selectedTimelineID) {
            // A settings-page prefetch is already in flight.
        } else if ([self hasLoadedTimelineDataForTimelineID:selectedTimelineID]) {
            if (self.latestResponses) {
                self.pageNumber = MAX(1, self.latestResponses.pageNumber);
            }
            self.totalPages = MAX(1, [czzTimelineManager sharedManager].selectedTimeline.maxPage);
        } else {
            [self refresh];
        }
    }
    [self reloadData];
}

- (void)activateTimelineForSelection:(BOOL)forceReload {
    NSInteger selectedTimelineID = [czzTimelineManager sharedManager].selectedTimelineID;
    BOOL timelineChanged = [self syncTimelineContextToSelection:selectedTimelineID];
    BOOL wasShowingTimeline = self.isShowingLatestResponse;
    // The selection notification and the picker's completion run back-to-back.
    // Treat them as one selection so only the first call starts a download.
    if (forceReload && !timelineChanged && self.lastActivatedSelectionTimelineID == selectedTimelineID) {
        return;
    }
    if (!forceReload && wasShowingTimeline && !timelineChanged) {
        [self reloadData];
        return;
    }
    if (timelineChanged || !wasShowingTimeline) {
        self.threads = nil;
        self.lastBatchOfThreads = nil;
    }
    self.isShowingLatestResponse = YES;
    self.lastActivatedSelectionTimelineID = selectedTimelineID;
    if (!self.delegate) {
        [self reloadData];
        return;
    }
    if (timelineChanged) {
        [self refresh];
    } else if (!wasShowingTimeline) {
        if ((self.isLoadingTimeline && self.inFlightTimelineID == selectedTimelineID) ||
            [self hasLoadedTimelineDataForTimelineID:selectedTimelineID]) {
            if (self.latestResponses) {
                self.pageNumber = MAX(1, self.latestResponses.pageNumber);
            }
            self.totalPages = MAX(1, [czzTimelineManager sharedManager].selectedTimeline.maxPage);
        } else {
            [self refresh];
        }
    } else if (forceReload) {
        [self refresh];
    }
    [self reloadData];
}

- (BOOL)syncTimelineContextToSelection:(NSInteger)timelineID {
    if (timelineID <= 0) {
        timelineID = 1;
    }
    if (self.currentTimelineID == timelineID) {
        return NO;
    }
    self.currentTimelineID = timelineID;
    _timelineSourceForumFilterID = 0;
    [self clearTimelineData];
    self.lastActivatedSelectionTimelineID = 0;
    return YES;
}

- (BOOL)syncTimelineSelectionIfNeeded {
    BOOL changed = [self syncTimelineContextToSelection:[czzTimelineManager sharedManager].selectedTimelineID];
    if (changed) {
        [self reloadData];
    }
    return changed;
}

- (void)startTimelinePageLoad:(NSInteger)pageNumber {
    NSInteger selectedTimelineID = [czzTimelineManager sharedManager].selectedTimelineID;
    BOOL selectionChanged = [self syncTimelineContextToSelection:selectedTimelineID];
    NSInteger maxPage = MAX(1, [czzTimelineManager sharedManager].selectedTimeline.maxPage);
    pageNumber = MAX(1, MIN(maxPage, pageNumber));
    self.inFlightTimelineID = selectedTimelineID;
    self.inFlightTimelinePageNumber = pageNumber;
    self.isLoadingTimeline = YES;
    self.timelineLoadError = nil;
    self.hasFailedTimelinePage = NO;
    self.failedTimelinePageNumber = 0;
    self.latestResponseDownloader.pageNumber = pageNumber;
    [self.latestResponseDownloader start];
    if (selectionChanged) {
        [self reloadData];
    }
}

- (BOOL)loadTimelineFirstPageIfNeeded {
    NSInteger selectedTimelineID = [czzTimelineManager sharedManager].selectedTimelineID;
    BOOL selectionChanged = [self syncTimelineContextToSelection:selectedTimelineID];
    if (selectionChanged) {
        [self reloadData];
    }
    if (self.isLoadingTimeline && self.inFlightTimelineID == selectedTimelineID) {
        return NO;
    }
    if ([self hasLoadedTimelineDataForTimelineID:selectedTimelineID]) {
        return NO;
    }
    [self startTimelinePageLoad:1];
    return YES;
}

- (BOOL)retryTimelineLoad {
    NSInteger selectedTimelineID = [czzTimelineManager sharedManager].selectedTimelineID;
    BOOL selectionChanged = [self syncTimelineContextToSelection:selectedTimelineID];
    if (selectionChanged) {
        [self reloadData];
    }
    if (self.isLoadingTimeline && self.inFlightTimelineID == selectedTimelineID) {
        return NO;
    }
    if (!self.hasFailedTimelinePage && [self hasLoadedTimelineDataForTimelineID:selectedTimelineID]) {
        return NO;
    }
    NSInteger pageNumber = self.hasFailedTimelinePage ? self.failedTimelinePageNumber : 1;
    [self startTimelinePageLoad:MAX(1, pageNumber)];
    return YES;
}

- (BOOL)hasLoadedTimelineDataForTimelineID:(NSInteger)timelineID {
    if (timelineID <= 0) {
        return NO;
    }
    if (self.latestResponses) {
        return self.timelineDataTimelineID == 0 || self.timelineDataTimelineID == timelineID;
    }
    return self.timelineForumIDsByPage.count > 0 && self.timelineDataTimelineID == timelineID;
}

- (void)clearTimelineData {
    [self.latestResponseDownloader stop];
    self.latestResponses = nil;
    [self.timelineForumIDsByPage removeAllObjects];
    self.timelineDataTimelineID = 0;
    self.isLoadingTimeline = NO;
    self.timelineLoadError = nil;
    self.inFlightTimelineID = 0;
    self.inFlightTimelinePageNumber = 0;
    self.hasFailedTimelinePage = NO;
    self.failedTimelinePageNumber = 0;
}

- (void)clearTimelineDataPreservingSourceForums {
    NSMutableDictionary<NSNumber *, NSSet<NSNumber *> *> *preservedForums = [self.timelineForumIDsByPage mutableCopy];
    NSInteger preservedTimelineID = self.timelineDataTimelineID;
    [self clearTimelineData];
    self.timelineForumIDsByPage = preservedForums ?: [NSMutableDictionary new];
    self.timelineDataTimelineID = preservedTimelineID;
}

- (void)loadPreviousPage {
  if (self.isShowingLatestResponse) {
    if (self.pageNumber > 1) {
      [self loadMoreThreads:self.pageNumber - 1];
    } else {
      [self refresh];
    }
    return;
  }
  if (self.threads.firstObject.pageNumber > 1) {
    [self loadMoreThreads:self.threads.firstObject.pageNumber - 1];
  } else {
    [self refresh];
  }
}

- (void)loadMoreThreads {
  if (self.isShowingLatestResponse) {
    NSInteger maxPage = MAX(1, [czzTimelineManager sharedManager].selectedTimeline.maxPage);
    NSInteger nextPage = MIN(maxPage, self.pageNumber + 1);
    [self loadMoreThreads:nextPage];
    return;
  }
  if (self.hasReachedEndOfAvailablePages) {
    return;
  }
  if (self.threads.lastObject) {
    [self loadMoreThreads:self.threads.lastObject.pageNumber +1 ];
  } else {
    [self loadMoreThreads:self.pageNumber + 1];
  }
}

-(void)loadMoreThreads:(NSInteger)pageNumber {
  if (self.isShowingLatestResponse) {
#ifdef UNITTEST
    NSData *mockData = [[NSData dataWithContentsOfFile:[[NSBundle mainBundle] pathForResource:@"threadList" ofType:@"json"]]];
    [self downloadOf:nil successed:YES result:mockData];
    return;
#endif
    [self startTimelinePageLoad:pageNumber];
    return;
  }
  if (!self.forum) {
    DDLogDebug(@"Forum not set, cannot load more.");
    return;
  }
#ifdef UNITTEST
  NSData *mockData = [[NSData dataWithContentsOfFile:[[NSBundle mainBundle] pathForResource:@"threadList" ofType:@"json"]]];
  [self downloadOf:nil successed:YES result:mockData];
  return;
#endif
  if (self.downloader.isDownloading) {
    [self.downloader stop];
  }
  self.hasReachedEndOfAvailablePages = NO;
  pageNumber = MAX(1, MIN([self maximumPageNumberForLoading], pageNumber));
  // Construct and start downloading for forum with page number,
  self.downloader.pageNumber = pageNumber;
  [self.downloader start];
}

- (NSInteger)maximumPageNumberForLoading {
    return self.totalPages;
}

-(void)removeAll {
  self.pageNumber = 1;
  // Clear all.
  self.lastBatchOfThreads = nil;
  self.threads = nil;
  [self.loadedThreadIDs removeAllObjects];
  self.hasReachedEndOfAvailablePages = NO;
  if (self.isShowingLatestResponse) {
    // Moving to another page of the same timeline must keep the accumulated
    // source-forum choices; explicit refresh/selection changes still clear them.
    [self clearTimelineDataPreservingSourceForums];
  } else {
    [self clearTimelineData];
  }
}

- (void)scrollToContentOffset:(CGPoint)offset {
    if ([self.delegate respondsToSelector:@selector(homeViewManager:wantsToScrollToContentOffset:)]) {
        [self.delegate homeViewManager:self wantsToScrollToContentOffset:offset];
    }
}

#pragma mark - Marking/blocking

- (void)highlightUID:(NSString *)UID {
    [[czzMarkerManager sharedInstance] prepareToHighlightUID:UID];
    AddMarkerViewController *markerViewController = [[AddMarkerViewController alloc] initWithStyle:UITableViewStylePlain];
    [NavigationManager.delegate presentViewController:[[CustomAppearanceNavigationController alloc] initWithRootViewController:markerViewController]
                                             animated:YES
                                           completion:nil];
}

- (void)blockUID:(NSString *)UID {
    if ([[czzMarkerManager sharedInstance] isUIDBlocked:UID]) {
        [[czzMarkerManager sharedInstance] unBlockUID:UID];
    } else {
        [[czzMarkerManager sharedInstance] blockUID:UID];
    }
    [self reloadData];
}

#pragma mark - Delegate actions
- (void)showContentWithThread:(czzThread *)thread {
    if (thread && [self.delegate respondsToSelector:@selector(homeViewManager:wantsToShowContentForThread:)]) {
        [self.delegate homeViewManager:self wantsToShowContentForThread:thread];
    } else {
        DDLogDebug(@"Thread or delegate nil: %s", __PRETTY_FUNCTION__);
    }
}

#pragma mark - czzThreadDownloaderDelegate
- (void)threadDownloaderStateChanged:(czzThreadDownloader *)downloader {
    self.isDownloading = downloader.isDownloading;
    if ([self.delegate respondsToSelector:@selector(viewManagerDownloadStateChanged:)]) {
        [self.delegate viewManagerDownloadStateChanged:self];
    }
}

- (void)threadDownloaderDownloadUpdated:(czzThreadDownloader *)downloader progress:(CGFloat)progress {
    if ([self.delegate respondsToSelector:@selector(homeViewManager:downloadProgressUpdated:)])
        [self.delegate homeViewManager:self downloadProgressUpdated:progress];
}

- (void)threadDownloaderCompleted:(czzThreadDownloader *)downloader success:(BOOL)success downloadedThreads:(NSArray *)threads error:(NSError *)error {
  if (downloader != self.latestResponseDownloader && self.isShowingLatestResponse) {
    // A normal forum download that was in flight before switching to the
    // timeline is stale; it must not replace or append to timeline content.
    return;
  }
  self.lastDownloadError = success ? nil : error;
  if (downloader == self.latestResponseDownloader) {
    NSInteger selectedTimelineID = [czzTimelineManager sharedManager].selectedTimelineID;
    NSInteger requestTimelineID = self.inFlightTimelineID > 0 ? self.inFlightTimelineID : selectedTimelineID;
    NSInteger failedPageNumber = MAX(1, self.inFlightTimelinePageNumber > 0 ? self.inFlightTimelinePageNumber : downloader.pageNumber);
    self.isLoadingTimeline = NO;
    if (self.inFlightTimelineID > 0 && self.inFlightTimelineID != selectedTimelineID) {
      // A response for a timeline that is no longer selected must not replace
      // the new selection's data.
      self.inFlightTimelineID = 0;
      self.inFlightTimelinePageNumber = 0;
      return;
    }
    self.inFlightTimelineID = 0;
    self.inFlightTimelinePageNumber = 0;
    if (success) {
      if (self.timelineDataTimelineID != 0 && self.timelineDataTimelineID != requestTimelineID) {
        [self.timelineForumIDsByPage removeAllObjects];
      }
      self.timelineDataTimelineID = requestTimelineID;
      ContentPage *page = [[ContentPage alloc] init];
      page.threads = threads;
      page.pageNumber = downloader.pageNumber;
      page.forum = self.forum;
      self.latestResponses = page;
      self.timelineForumIDsByPage[@(page.pageNumber)] = [self sourceForumIDsFromThreads:threads];
      self.timelineLoadError = nil;
      self.hasFailedTimelinePage = NO;
      self.failedTimelinePageNumber = 0;
      if (self.isShowingLatestResponse) {
        self.pageNumber = downloader.pageNumber;
        self.totalPages = MAX(1, [czzTimelineManager sharedManager].selectedTimeline.maxPage);
      }
    } else {
      self.timelineLoadError = error ?: [NSError errorWithDomain:czzAPIErrorDomain
                                                            code:czzAPIErrorCodeNetwork
                                                        userInfo:@{NSLocalizedDescriptionKey: @"时间线加载失败"}];
      self.hasFailedTimelinePage = YES;
      self.failedTimelinePageNumber = failedPageNumber;
    }
  } else if (success) {
    NSArray<czzThread *> *incomingThreads = threads ?: @[];
    NSMutableArray<czzThread *> *uniqueThreads = [NSMutableArray new];
    for (czzThread *thread in incomingThreads) {
      NSNumber *key = @(thread.ID);
      if (thread.ID > 0 && [self.loadedThreadIDs containsObject:key]) {
        continue;
      }
      if (thread.ID > 0) {
        [self.loadedThreadIDs addObject:key];
      }
      [uniqueThreads addObject:thread];
    }
    if (uniqueThreads.count == 0) {
      // Repeated page (e.g. the server's anonymous page-100 clamp) or an empty
      // page: stop appending rather than duplicating threads or looping.
      self.hasReachedEndOfAvailablePages = YES;
      self.lastBatchOfThreads = @[];
    } else {
      ContentPage *page = [[ContentPage alloc] init];
      page.threads = uniqueThreads;
      page.pageNumber = downloader.pageNumber;
      page.forum = self.forum;
      if (self.shouldHideImageForThisForum)
      {
        for (czzThread *thread in uniqueThreads) {
          thread.thImgSrc = nil;
        }
      }
      self.lastBatchOfThreads = uniqueThreads;
      // Add to total threads.
      if (self.pageNumber < downloader.pageNumber) {
        [self.threads addObject:page];
      } else {
        [self.threads insertObject:page atIndex:0];
      }
      self.pageNumber = downloader.pageNumber;
    }
  }
  [[NSNotificationCenter defaultCenter] postNotificationName:kHomeViewManagerContentDidChangeNotification
                                                      object:self];
  if ([self.delegate respondsToSelector:@selector(homeViewManager:threadListProcessed:newThreads:allThreads:)]) {
    [self.delegate homeViewManager:self threadListProcessed:success newThreads:self.lastBatchOfThreads allThreads:self.threads];
  }
  if ([self.delegate respondsToSelector:@selector(homeViewManager:downloadSuccessful:)]) {
    [self.delegate homeViewManager:self downloadSuccessful:success];
  }
}

- (void)pageNumberUpdated:(NSInteger)currentPage allPage:(NSInteger)allPage {
    DDLogDebug(@"%s : %ld/%ld", __PRETTY_FUNCTION__, (long)currentPage, (long)allPage);
    if (self.isShowingLatestResponse) {
        self.totalPages = MAX(1, [czzTimelineManager sharedManager].selectedTimeline.maxPage);
    } else {
        self.totalPages = allPage;
    }
}

#pragma mark - Setters
- (void)setIsShowingLatestResponse:(BOOL)isShowingLatestResponse {
    BOOL wasShowingTimeline = _isShowingLatestResponse;
    _isShowingLatestResponse = isShowingLatestResponse;
    if (wasShowingTimeline && !isShowingLatestResponse) {
        // Switching back to a normal forum discards timeline state, including
        // accumulated source forums and any in-flight timeline prefetch.
        [self clearTimelineData];
    }
}

-(void)setForum:(czzForum *)forum {
    _forum = forum;
}

#pragma mark - Getters

- (czzThreadDownloader *)downloader {
    if (!_downloader) {
        _downloader =  [[czzThreadDownloader alloc] initWithForum:self.forum];
    }
    _downloader.delegate = self;
    _downloader.parentForum = self.forum;
    return _downloader;
}

/**
 Total page should never be smaller than 1.
 */
- (NSInteger)totalPages {
    if (_totalPages <= 1) {
        _totalPages = 1;
    }
    return _totalPages;
}

/**
 Shhould never be smaller than 1.
 */
- (NSInteger)pageNumber {
    if (_pageNumber <= 1) {
        _pageNumber = 1;
    }
    return _pageNumber;
}

- (NSMutableArray<ContentPage *> *)threads {
  if (self.isShowingLatestResponse && self.latestResponses.displayableThreadCount) {
    if (self.timelineSourceForumFilterID > 0) {
      ContentPage *source = self.latestResponses;
      NSMutableArray<czzThread *> *matches = [NSMutableArray new];
      for (czzThread *thread in source.threads) {
        if (thread.fid == self.timelineSourceForumFilterID) {
          [matches addObject:thread];
        }
      }
      ContentPage *filtered = [[ContentPage alloc] init];
      filtered.pageNumber = source.pageNumber;
      filtered.forum = source.forum;
      filtered.showOnlyUserID = source.showOnlyUserID;
      filtered.threads = matches;
      return @[filtered].mutableCopy;
    }
    return @[self.latestResponses].mutableCopy;
  }
  if (!_threads) {
    _threads = [[NSMutableArray alloc] init];
  }
  return _threads;
}

- (NSSet<NSNumber *> *)sourceForumIDsFromThreads:(NSArray<czzThread *> *)threads {
    NSMutableSet<NSNumber *> *forumIDs = [NSMutableSet new];
    for (czzThread *thread in threads) {
        if (thread.fid > 0) {
            [forumIDs addObject:@(thread.fid)];
        }
    }
    return forumIDs.copy;
}

- (NSArray<NSNumber *> *)timelineLoadedSourceForumIDs {
    NSMutableSet<NSNumber *> *forumIDs = [NSMutableSet new];
    NSInteger selectedTimelineID = [czzTimelineManager sharedManager].selectedTimelineID;
    if (self.timelineDataTimelineID == 0 || self.timelineDataTimelineID == selectedTimelineID) {
        for (NSSet<NSNumber *> *pageForumIDs in self.timelineForumIDsByPage.allValues) {
            [forumIDs unionSet:pageForumIDs];
        }
    }
    if (self.latestResponses &&
        (self.timelineDataTimelineID == 0 || self.timelineDataTimelineID == selectedTimelineID)) {
        [forumIDs unionSet:[self sourceForumIDsFromThreads:self.latestResponses.threads]];
    }
    return [forumIDs.allObjects sortedArrayUsingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) {
        return [a compare:b];
    }];
}

- (void)setTimelineSourceForumFilterID:(NSInteger)timelineSourceForumFilterID {
    NSInteger normalized = MAX(0, timelineSourceForumFilterID);
    if (_timelineSourceForumFilterID == normalized) {
        return;
    }
    _timelineSourceForumFilterID = normalized;
    [self reloadData];
}

__strong static id _sharedObject = nil;
+ (instancetype)sharedManager
{
    // structure used to test whether the block has completed or not
    static dispatch_once_t p = 0;
    
    // initialize sharedObject as nil (first call only)
    
    // executes a block object once and only once for the lifetime of an application
    dispatch_once(&p, ^{
        if (!_sharedObject) {
            _sharedObject = [[self alloc] init];
        }
    });
    
    // returns the same object each time
    return _sharedObject;
}

@end
