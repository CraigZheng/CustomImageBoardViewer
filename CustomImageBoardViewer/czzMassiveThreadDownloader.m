//
//  czzMassiveThreadDownloader.m
//  CustomImageBoardViewer
//
//  Created by Craig on 8/03/2016.
//  Copyright © 2016 Craig. All rights reserved.
//

#import "czzMassiveThreadDownloader.h"
#import "czzThread.h"
#import "czzSettingsCentre.h"

@interface czzMassiveThreadDownloader()
@property (nonatomic, strong) NSMutableArray *bulkThreads;
@property (nonatomic, strong) NSMutableSet<NSNumber *> *seenReplyIDs;
@property (nonatomic, weak) id<czzMassiveThreadDownloaderDelegate> delegate;
@property (nonatomic, assign) BOOL manuallyStopped; // A Boolean to indicate that user has manually stopped the operation.
@property (nonatomic, assign) BOOL reachedEnd;
@end

@implementation czzMassiveThreadDownloader
@dynamic delegate;

- (void)start {
    // Must make sure the parentThread is not nil.
    assert(self.parentThread);
    self.manuallyStopped = NO;
    self.reachedEnd = NO;
    [super start];
}

- (void)stop {
    if (super.isDownloading) {
        [self markAsStop];
    }
    [super stop];
}

/**
 Set manuallyStopped to YES, and stop all sequencial downloading.
 */
- (void)markAsStop {
    self.manuallyStopped = YES;
    if ([self.delegate respondsToSelector:@selector(threadDownloaderStateChanged:)]) {
        [self.delegate threadDownloaderStateChanged:self];
    }
}

- (void)subThreadProcessedForThread:(czzJSONProcessor *)processor :(czzThread *)parentThread :(NSArray *)newThread :(BOOL)success {
    if (!self.seenReplyIDs) {
        self.seenReplyIDs = [NSMutableSet new];
    }
    NSArray<czzThread *> *rawThreads = newThread ?: @[];
    NSMutableArray<czzThread *> *uniqueThreads = [NSMutableArray new];
    for (czzThread *thread in rawThreads) {
        if (thread.ID > 0) {
            NSNumber *key = @(thread.ID);
            if ([self.seenReplyIDs containsObject:key]) {
                continue;
            }
            [self.seenReplyIDs addObject:key];
        }
        [uniqueThreads addObject:thread];
    }
    BOOL repeatedOrEmptyPage = (uniqueThreads.count == 0);
    [self.bulkThreads addObjectsFromArray:uniqueThreads];
    // Let the super class finish its processing.
    [super subThreadProcessedForThread:processor :parentThread :uniqueThreads :success];
    // A good time to inform delegate that a new page has been downloaded.
    if ([self.delegate respondsToSelector:@selector(massiveDownloaderUpdated:)]) {
        [self.delegate massiveDownloaderUpdated:self];
    }
    // /Api/po's ReplyCount counts PO replies, so totalPages is the PO page
    // count. A short/empty page (or a repeated page beyond the anonymous
    // 100-page clamp) still marks the end.
    NSInteger realReplyCount = 0;
    for (czzThread *thread in uniqueThreads) {
        if (!thread.isTips) {
            realReplyCount += 1;
        }
    }
    NSInteger pageSize = MAX(1, settingCentre.response_per_page);
    BOOL reachedPOEnd = self.usePOEndpoint && realReplyCount < pageSize;
    BOOL reachedEnd = reachedPOEnd || repeatedOrEmptyPage;
    if (reachedEnd) {
        self.reachedEnd = YES;
    }
    // If success and self.pageNumber not equals to self.total pages, load more.
    if (success && !self.manuallyStopped && !reachedEnd) {
        if (self.pageNumber < self.totalPages) {
            self.pageNumber ++;
            [self start];
        } else {
            // Notify delegate that the download is over.
            [self.delegate massiveDownloader:self
                                     success:success
                           downloadedThreads:self.bulkThreads
                                      errors:nil]; // TODO: an array of errors.
        }
    } else {
        // Download failed prematurelly.
        [self.delegate massiveDownloader:self
                                 success:success
                       downloadedThreads:self.bulkThreads
                                  errors:nil];
    }
}

- (void)downloadOf:(NSURL *)url successed:(BOOL)successed result:(NSData *)downloadedData {
    // Let super class handle most of the work.
    [super downloadOf:url successed:successed result:downloadedData];
    // A failed primary request that is being retried on the backup host is not
    // a terminal failure; keep the operation alive and report progress when
    // the retry completes.
    if (self.isBackupRetryInProgress) {
        return;
    }
    // If not successful, notify delegate.
    if (!successed) {
        // Stop manually.
        [self markAsStop];
        if ([self.delegate respondsToSelector:@selector(massiveDownloader:success:downloadedThreads:errors:)]) {
            [self.delegate massiveDownloader:self success:NO downloadedThreads:nil errors:nil];
        }
    }
}

#pragma mark - Getters

- (NSMutableSet<NSNumber *> *)seenReplyIDs {
    if (!_seenReplyIDs) {
        _seenReplyIDs = [NSMutableSet new];
    }
    return _seenReplyIDs;
}

- (void)setPreviouslyLoadedReplyIDs:(NSSet<NSNumber *> *)replyIDs {
    if (replyIDs.count) {
        [self.seenReplyIDs unionSet:replyIDs];
    }
}

- (NSMutableArray *)bulkThreads {
    if (!_bulkThreads) {
        _bulkThreads = [NSMutableArray new];
    }
    return _bulkThreads;
}

- (BOOL)isDownloading {
    BOOL normalDownloading = super.isDownloading;
    BOOL massiveDownloading = !self.reachedEnd && self.pageNumber < self.totalPages;
    return (normalDownloading || massiveDownloading) && !self.manuallyStopped;
}

@end
