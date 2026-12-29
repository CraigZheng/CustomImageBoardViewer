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
#import "czzTimelineManager.h"
#import "czzTimeline.h"

NSString * const kHomeViewManagerContentDidChangeNotification = @"czzHomeViewManagerContentDidChangeNotification";

@interface czzHomeViewManager ()
@property (nonatomic, assign) BOOL isDownloading;
@property (nonatomic, strong) LatestResponseDownloader *latestResponseDownloader;
@property (nonatomic, strong, readwrite) NSError *lastDownloadError;
@property (nonatomic, strong) id timelineObserver;
@property (nonatomic, assign) NSInteger lastActivatedSelectionTimelineID;
@end

@implementation czzHomeViewManager

-(instancetype)init {
    self = [super init];
    if (self) {
        self.pageNumber = self.totalPages = 1;
        __weak id weakSelf = self;
        [[NSNotificationCenter defaultCenter] addObserverForName:MarkerManagerDidUpdateNotification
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
        NSString *reason = note.userInfo[kTimelineChangeReasonKey];
        if ([reason isEqualToString:kTimelineChangeReasonMetadata]) {
            // The selection did not change; only its cached name/notice refreshed.
            return;
        }
        if ([reason isEqualToString:kTimelineChangeReasonSelection]) {
            // Picker selection from either screen enters timeline mode and
            // reloads once, replacing the old picker -> kPickedTimeline path.
            [weakSelf activateTimelineForSelection:YES];
            return;
        }
        weakSelf.lastActivatedSelectionTimelineID = 0;
        if (weakSelf.isShowingLatestResponse) {
            [weakSelf refresh];
            [weakSelf reloadData];
        }
    }];
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    if (self.timelineObserver) {
        [[NSNotificationCenter defaultCenter] removeObserver:self.timelineObserver];
    }
}

#pragma mark - reload/refresh actions
- (void)reloadData {
    if ([self.delegate respondsToSelector:@selector(homeViewManagerWantsToReload:)]) {
        [self.delegate homeViewManagerWantsToReload:self];
    }
}

-(void)refresh {
  [self removeAll];
  self.isShowingLatestResponse ? [self loadLatestResponse] : [self loadMoreThreads:self.pageNumber];
}

- (void)loadLatestResponse {
    [self.downloader stop];
    self.latestResponseDownloader.pageNumber = MAX(1, self.pageNumber);
    [self.latestResponseDownloader start];
}

- (void)showTimelinePreservingSourceForumFilter {
    BOOL wasShowingTimeline = self.isShowingLatestResponse;
    self.isShowingLatestResponse = YES;
    if (!wasShowingTimeline) {
        [self refresh];
    }
    [self reloadData];
}

- (void)activateTimelineForSelection:(BOOL)forceReload {
    if (!self.delegate) {
        return;
    }
    BOOL wasShowingTimeline = self.isShowingLatestResponse;
    NSInteger selectedTimelineID = [czzTimelineManager sharedManager].selectedTimelineID;
    // The selection notification and the picker's completion run back-to-back.
    // Treat them as one selection so only the first call starts a download.
    if (forceReload && self.lastActivatedSelectionTimelineID == selectedTimelineID) {
        return;
    }
    if (!forceReload && wasShowingTimeline) {
        return;
    }
    if (self.timelineSourceForumFilterID != 0) {
        self.timelineSourceForumFilterID = 0;
    }
    self.isShowingLatestResponse = YES;
    self.lastActivatedSelectionTimelineID = selectedTimelineID;
    [self refresh];
    [self reloadData];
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
    if (self.latestResponseDownloader.isDownloading) {
      [self.latestResponseDownloader stop];
    }
    NSInteger maxPage = MAX(1, [czzTimelineManager sharedManager].selectedTimeline.maxPage);
    pageNumber = MAX(1, MIN(maxPage, pageNumber));
    self.latestResponseDownloader.pageNumber = pageNumber;
    [self.latestResponseDownloader start];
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
  self.lastDownloadError = success ? nil : error;
  if (success){
    ContentPage *page = [[ContentPage alloc] init];
    page.threads = threads;
    page.pageNumber = downloader.pageNumber;
    page.forum = self.forum;
    if (downloader == self.latestResponseDownloader) {
      self.latestResponses = page;
      self.pageNumber = downloader.pageNumber;
      self.totalPages = MAX(1, [czzTimelineManager sharedManager].selectedTimeline.maxPage);
    } else {
      self.latestResponses = nil;
      if (self.shouldHideImageForThisForum)
      {
        for (czzThread *thread in threads) {
          thread.thImgSrc = nil;
        }
      }
      self.lastBatchOfThreads = threads;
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
