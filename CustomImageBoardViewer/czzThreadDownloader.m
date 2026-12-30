//
//  czzThreadDownloader.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 15/11/2015.
//  Copyright © 2015 Craig. All rights reserved.
//

#import "czzThreadDownloader.h"

#import "czzThread.h"
#import "czzForum.h"
#import "czzSettingsCentre.h"
#import "czzAPIClient.h"

@interface czzURLDownloader (CZSession)
- (instancetype)initWithTargetURL:(NSURL *)url
                         delegate:(id<czzURLDownloaderProtocol>)delegate
                         startNow:(BOOL)now
            shouldUseDefaultCookit:(BOOL)should
                          session:(NSURLSession *)session;
@end

@class czzThreadDownloader;

@interface czzThreadDownloader ()
@property (nonatomic, strong) czzURLDownloader *urlDownloader;
@property (nonatomic, strong) czzJSONProcessor *jsonProcessor;
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, strong) id activeRequestProxy;
@property (nonatomic, assign) NSUInteger requestGeneration;
@property (nonatomic, assign) BOOL backupRetryAttempted;
@property (nonatomic, assign, readwrite) BOOL isBackupRetryInProgress;
- (void)handleDownloadOf:(NSURL *)url successed:(BOOL)successed result:(NSData *)downloadedData;
- (void)handleDownloadUpdated:(czzURLDownloader *)downloader progress:(CGFloat)progress;
- (void)handleDownloadStateChanged:(czzURLDownloader *)downloader;
- (void)cancelActiveRequest;
@end

@interface CZThreadRequestProxy : NSObject <czzURLDownloaderProtocol>
@property (nonatomic, weak) czzThreadDownloader *owner;
@property (nonatomic, assign) NSUInteger generation;
@end

@implementation CZThreadRequestProxy

- (BOOL)isCurrent {
    return self.owner != nil && self.owner.requestGeneration == self.generation;
}

- (void)downloadOf:(NSURL *)url successed:(BOOL)successed result:(NSData *)downloadedData {
    if (![self isCurrent]) return;
    [self.owner handleDownloadOf:url successed:successed result:downloadedData];
}

- (void)downloadUpdated:(czzURLDownloader *)downloader progress:(CGFloat)progress {
    if (![self isCurrent]) return;
    [self.owner handleDownloadUpdated:downloader progress:progress];
}

- (void)downloadStateChanged:(czzURLDownloader *)downloader {
    if (![self isCurrent]) return;
    [self.owner handleDownloadStateChanged:downloader];
}

@end

@implementation czzThreadDownloader

#pragma mark - init

- (instancetype)initWithForum:(czzForum *)forum {
    self = [self init];
    if (self) {
        self.parentForum = forum;
    }
    return self;
}

- (instancetype)initWithForum:(czzForum *)forum andThread:(czzThread *)thread{
    self = [self init];
    if (self) {
        self.parentThread = thread;
        self.parentForum = forum;
    }
    return self;
}

- (void)start {
    [self cancelActiveRequest];
    self.requestGeneration += 1;
    NSURL *targetURL = [NSURL URLWithString:[self.targetURLString stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]]];
    // Start only after the downloader has been assigned. Starting from within the initialiser
    // would notify our delegate before self.urlDownloader is set, so isDownloading (which reads
    // through to that property) would report NO and the loading indicator would never start.
    self.backupRetryAttempted = NO;
    self.isBackupRetryInProgress = NO;
    CZThreadRequestProxy *proxy = [CZThreadRequestProxy new];
    proxy.owner = self;
    proxy.generation = self.requestGeneration;
    self.activeRequestProxy = proxy;
    czzURLDownloader *downloader = [self downloaderForURL:targetURL];
    self.urlDownloader = downloader;
    [downloader start];
    DDLogDebug(@"Start downloading: %@", targetURL.absoluteString);
}

- (czzURLDownloader *)downloaderForURL:(NSURL *)url {
    id<czzURLDownloaderProtocol> requestDelegate = self.activeRequestProxy ?: self;
    if (self.session) {
        return [[czzURLDownloader alloc] initWithTargetURL:url
                                                  delegate:requestDelegate
                                                  startNow:NO
                                     shouldUseDefaultCookit:YES
                                                   session:self.session];
    }
    return [[czzURLDownloader alloc] initWithTargetURL:url
                                              delegate:requestDelegate
                                              startNow:NO];
}

- (void)cancelActiveRequest {
    self.requestGeneration += 1;
    if ([self.activeRequestProxy isKindOfClass:[CZThreadRequestProxy class]]) {
        ((CZThreadRequestProxy *)self.activeRequestProxy).owner = nil;
    }
    self.activeRequestProxy = nil;
    self.urlDownloader.delegate = nil;
    [self.urlDownloader stop];
    self.urlDownloader = nil;
    self.isBackupRetryInProgress = NO;
}

- (void)stop {
    DDLogDebug(@"%s", __PRETTY_FUNCTION__);
    [self cancelActiveRequest];
    // A stopped request must never invoke a callback that was configured for
    // the previous page/mode (for example after toggling PO mode mid-request).
    self.completionHandler = nil;
}

- (void)notifyDelegateSuccess:(BOOL)success downloadedThreads:(NSArray *)downloadedThreads error:(NSError *)error {
    if ([self.delegate respondsToSelector:@selector(threadDownloaderCompleted:success:downloadedThreads:error:)]) {
        [self.delegate threadDownloaderCompleted:self
                                         success:success
                               downloadedThreads:downloadedThreads
                                           error:error];
    }
    if (self.completionHandler) {
        self.completionHandler(success, downloadedThreads, error);
    }
}

- (void)notifyDelegatePageNumberUpdated:(NSInteger)current total:(NSInteger)total {
    if ([self.delegate respondsToSelector:@selector(pageNumberUpdated:allPage:)]) {
        [self.delegate pageNumberUpdated:current allPage:total];
    }
}

#pragma mark - Setters

- (void)setParentForum:(czzForum *)parentForum {
    _parentForum = parentForum;
}

- (void)setParentThread:(czzThread *)parentThread {
    _parentThread = parentThread;
}

#pragma mark - Getters

- (BOOL)isDownloading {
    BOOL isDownloading = self.urlDownloader.isDownloading;
    return isDownloading;
}

- (NSString *)targetURLString {
    if (self.parentThread && self.usePOEndpoint) {
        NSString *base = settingCentre.activeHost.length ? settingCentre.activeHost : settingCentre.ac_isle_host;
        if (!base.length) {
            base = @"https://www.nmbxd1.com";
        }
        NSURL *url = [czzAPIClient URLForAPIPath:@"/Api/po"
                                            query:@{@"id": @(self.parentThread.ID), @"page": @(self.pageNumber)}
                                          baseURL:base
                                           backup:NO];
        return url.absoluteString;
    }
    NSString *targetURLString;

    // Thread have higher priority than forum.
    if (self.parentThread) {
        // For browsing a thread.
        targetURLString = [settingCentre thread_content_host];
        targetURLString = [targetURLString stringByReplacingOccurrencesOfString:kParentID
                                                                     withString:[NSString stringWithFormat:@"%ld", (long)self.parentThread.ID]];
    } else if (self.parentForum) {
        // For browsing forum.
        targetURLString = [settingCentre thread_list_host];
        targetURLString = [targetURLString stringByReplacingOccurrencesOfString:kForumID
                                                                     withString:[NSString stringWithFormat:@"%ld", (long)self.parentForum.forumID]];
    }
    assert(targetURLString.length != 0);
    targetURLString = [targetURLString stringByReplacingOccurrencesOfString:kPageNumber
                                                                 withString:[NSString stringWithFormat:@"%ld", (long)self.pageNumber]];
    return targetURLString;
}

/**
 Page number should not be smaller than 1.
 */
- (NSInteger)pageNumber {
    if (_pageNumber <= 1) {
        _pageNumber = 1;
    }
    return _pageNumber;
}

- (czzJSONProcessor *)jsonProcessor {
    if (!_jsonProcessor) {
        _jsonProcessor = [czzJSONProcessor new];
        _jsonProcessor.delegate = self;
    }
    return _jsonProcessor;
}

#pragma mark - czzURLDownloaderDelegate

- (void)downloadOf:(NSURL *)url successed:(BOOL)successed result:(NSData *)downloadedData {
    [self handleDownloadOf:url successed:successed result:downloadedData];
}

- (void)handleDownloadOf:(NSURL *)url successed:(BOOL)successed result:(NSData *)downloadedData {
    if (!successed && !self.backupRetryAttempted) {
        NSURL *backupURL = [czzAPIClient backupURLForPrimaryURL:url];
        if (backupURL && ![backupURL.absoluteString isEqualToString:url.absoluteString]) {
            self.backupRetryAttempted = YES;
            self.isBackupRetryInProgress = YES;
            DDLogDebug(@"Primary API failed, retrying backup: %@", backupURL.absoluteString);
            czzURLDownloader *downloader = [self downloaderForURL:backupURL];
            self.urlDownloader = downloader;
            [downloader start];
            return;
        }
    }
    self.isBackupRetryInProgress = NO;
    if (successed) {
        if (self.parentThread) {
            [self.jsonProcessor processSubThreadFromData:downloadedData
                                                forForum:self.parentForum];
        } else {
            [self.jsonProcessor processThreadListFromData:downloadedData
                                                 forForum:self.parentForum];
        }
    } else {
        // Inform delegate about the failure.
        NSError *error = [NSError errorWithDomain:czzAPIErrorDomain
                                             code:czzAPIErrorCodeNetwork
                                         userInfo:@{NSLocalizedDescriptionKey: @"下载失败"}];
        [self notifyDelegateSuccess:NO downloadedThreads:nil error:error];
    }
}

- (void)downloadUpdated:(czzURLDownloader *)downloader progress:(CGFloat)progress {
    [self handleDownloadUpdated:downloader progress:progress];
}

- (void)handleDownloadUpdated:(czzURLDownloader *)downloader progress:(CGFloat)progress {
    if ([self.delegate respondsToSelector:@selector(threadDownloaderDownloadUpdated:progress:)]) {
        [self.delegate threadDownloaderDownloadUpdated:self
                                              progress:progress];
    }
}

- (void)downloadStateChanged:(czzURLDownloader *)downloader {
    [self handleDownloadStateChanged:downloader];
}

- (void)handleDownloadStateChanged:(czzURLDownloader *)downloader {
    if ([self.delegate respondsToSelector:@selector(threadDownloaderStateChanged:)]) {
        [self.delegate threadDownloaderStateChanged:self];
    }
}

#pragma mark - czzJSONProcessorDelegate

- (void)threadListProcessed:(czzJSONProcessor *)processor :(NSArray *)newThread :(BOOL)success {
    // TODO: give proper error.
    NSError *error = nil;
    if (!success) {
        error = [NSError errorWithDomain:czzAPIErrorDomain
                                    code:czzAPIErrorCodeServerEnvelope
                                userInfo:@{NSLocalizedDescriptionKey: processor.lastErrorMessage ?: @"下载失败"}];
    }
    [self notifyDelegatePageNumberUpdated:success ? self.pageNumber : self.pageNumber-- total:INT32_MAX];
    [self notifyDelegateSuccess:success downloadedThreads:newThread error:error];
}

- (void)subThreadProcessedForThread:(czzJSONProcessor *)processor :(czzThread *)parentThread :(NSArray *)newThread :(BOOL)success {
    CGFloat totalPages = (CGFloat)parentThread.responseCount / (CGFloat)settingCentre.response_per_page;
    self.totalPages = ceilf(totalPages);
    self.parentThread = parentThread;
    // Notify delegate about the page number
    [self notifyDelegatePageNumberUpdated:self.pageNumber
                                    total:self.totalPages];
    
    // Notify delegate about the successful download.
    NSError *error = nil;
    if (!success) {
        error = [NSError errorWithDomain:czzAPIErrorDomain
                                    code:czzAPIErrorCodeServerEnvelope
                                userInfo:@{NSLocalizedDescriptionKey: processor.lastErrorMessage ?: @"下载失败"}];
    }
    [self notifyDelegateSuccess:success downloadedThreads:newThread error:error];
}

@end
