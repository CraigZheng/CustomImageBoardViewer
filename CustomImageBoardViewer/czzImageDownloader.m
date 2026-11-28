//
//  czzImageDownloader.m
//  CustomImageBoardViewer
//
//  Created by Craig on 6/12/2013.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import "czzImageDownloader.h"
#import "czzAppDelegate.h"
#import "czzSettingsCentre.h"

@interface czzImageDownloader()<NSURLSessionDataDelegate>
@property NSURLSession *session;
@property NSURLSessionDataTask *urlTask;
@property NSMutableData *receivedData;
@property (strong, nonatomic) NSString *baseURLString;
@property (strong, nonatomic) NSString *fileName;
@property long long fileSize;
@property NSUInteger downloadedSize;
@property (strong, nonatomic) NSString *internalSavePath;
@property (strong, nonatomic) NSHTTPURLResponse *response;
@property (copy, nonatomic) NSString *requestFileName;
@property (assign, nonatomic) BOOL cancelledByClient;
@end

@implementation czzImageDownloader
@synthesize urlTask;
@synthesize imageURLString;
@synthesize receivedData;
@synthesize delegate;
@synthesize isThumbnail;
@synthesize fileSize;
@synthesize downloadedSize;
@synthesize backgroundTaskID;

-(instancetype)init {
    self = [super init];
    if (self) {
        // Zero is a *valid* background task identifier, so callers and the
        // expiry path must start from the invalid sentinel instead.
        backgroundTaskID = UIBackgroundTaskInvalid;
    }
    return self;
}

-(void)start{
    if (!imageURLString)
        return;
    if (self.session) {
        // Restart must drop the previous attempt without reporting it as a
        // failure, and must invalidate the old session so it releases us.
        self.cancelledByClient = YES;
        [urlTask cancel];
        [self.session invalidateAndCancel];
        self.session = nil;
        urlTask = nil;
        [self endBackgroundTaskIfNeeded];
    }
    NSURLRequest *urlRequest = [NSURLRequest requestWithURL:[NSURL URLWithString:self.targetURLString]];
    self.requestFileName = urlRequest.URL.lastPathComponent;
    self.cancelledByClient = NO;
    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration defaultSessionConfiguration];
    // NSURLConnection delivered its delegate messages on the run loop of the
    // thread that started it, which is always the main thread here. The
    // delegates update UIKit directly, so keep that guarantee.
    self.session = [NSURLSession sessionWithConfiguration:configuration delegate:self delegateQueue:[NSOperationQueue mainQueue]];
    urlTask = [self.session dataTaskWithRequest:urlRequest];
    [urlTask resume];

    // Notify delegate that download is started
    if ([delegate respondsToSelector:@selector(downloadStarted:)]){
        [delegate downloadStarted:self];
    }
}

-(void)stop{
    if (urlTask) {
        // NSURLConnection's cancel was silent; NSURLSession reports a
        // cancellation error. Suppress the finished callback so a stop is
        // not also reported as a failed download.
        self.cancelledByClient = YES;
        [urlTask cancel];
        [self.session invalidateAndCancel];
        self.session = nil;
        [self endBackgroundTaskIfNeeded];
        if ([self.delegate respondsToSelector:@selector(downloadStopped:)]) {
            [self.delegate downloadStopped:self];
        }
    }
}

#pragma mark - Getters

-(NSString *)targetURLString {
    NSString *targetURLString;
    if (![imageURLString hasPrefix:@"http"])
        targetURLString = [self.baseURLString stringByAppendingPathComponent:[imageURLString stringByReplacingOccurrencesOfString:@"~/" withString:@""]];
    else
        targetURLString = imageURLString;
    return targetURLString;
}

- (NSString *)baseURLString {
    if (isThumbnail) {
        return [settingCentre thumbnail_host];
    } else {
        return [settingCentre image_host];
    }
}


#pragma NSURLSession delegate
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    // A restarted download replaces self.session; ignore the old session's
    // completion so it cannot report a failure for the new attempt.
    if (session != self.session) {
        return;
    }
    [self finishWithError:error];
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask
didReceiveResponse:(NSURLResponse *)response
 completionHandler:(void (^)(NSURLSessionResponseDisposition discovery))completionHandler {
    if (session != self.session) {
        completionHandler(NSURLSessionResponseCancel);
        return;
    }
    if ([response isKindOfClass:NSHTTPURLResponse.class]) {
        self.response = (NSHTTPURLResponse *)response;
    }
    receivedData = [NSMutableData new];
    fileSize = [response expectedContentLength];
    downloadedSize = 0;

    self.backgroundTaskID = [[UIApplication sharedApplication] beginBackgroundTaskWithExpirationHandler:^{
        [dataTask cancel];
    }];
    completionHandler(NSURLSessionResponseAllow);
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask didReceiveData:(NSData *)data {
    if (session != self.session) {
        return;
    }
    [receivedData appendData:data];
    downloadedSize = receivedData.length;
    //inform delegate that a part of download is finished
    if ([delegate respondsToSelector:@selector(downloaderProgressUpdated:expectedLength:downloadedLength:)]){
        [delegate downloaderProgressUpdated:self expectedLength:(NSUInteger)fileSize downloadedLength:downloadedSize];
    }
}

// A session retains its delegate until it is invalidated, and this downloader
// owns the session. Without this, every download would leak the downloader
// together with the image bytes it received.
-(void)tearDownSession {
    // The only task has already finished, so there is nothing to drain; use
    // the immediate variant so the session does not hold the delegate a beat
    // longer than necessary.
    [self.session invalidateAndCancel];
    self.session = nil;
    urlTask = nil;
}

-(void)endBackgroundTaskIfNeeded {
    if (self.backgroundTaskID != UIBackgroundTaskInvalid) {
        [[UIApplication sharedApplication] endBackgroundTask:self.backgroundTaskID];
        self.backgroundTaskID = UIBackgroundTaskInvalid;
    }
}

-(void)finishWithError:(NSError *)connectionError {
    if (self.cancelledByClient) {
        // stop already told the delegate; just release the task.
        [self endBackgroundTaskIfNeeded];
        [self tearDownSession];
        return;
    }
    if (connectionError || !receivedData.length || self.response.statusCode != 200) {
        if (connectionError) {
            DDLogDebug(@"%@", connectionError);
        }
        if ([delegate respondsToSelector:@selector(downloadFinished:success:isThumbnail:saveTo:)]){
            [delegate downloadFinished:self success:NO isThumbnail:isThumbnail saveTo:nil];
        }
        [self endBackgroundTaskIfNeeded];
        receivedData = nil;
        [self tearDownSession];
        return;
    }
    //save to library directory
    NSString* basePath = [czzAppDelegate libraryFolder];
    //save to thumbnail folder or fullsize folder
    if (isThumbnail)
        basePath = [basePath stringByAppendingPathComponent:@"Thumbnails"];
    else
        basePath = [basePath
                    stringByAppendingPathComponent:@"Images"];
    NSString *filePath = [basePath stringByAppendingPathComponent:self.fileName];
    NSError *error;
    [receivedData writeToFile:filePath options:NSDataWritingAtomic error:&error];
    self.internalSavePath = filePath;
    BOOL saveSuccessful = error == nil;
    if ([delegate respondsToSelector:@selector(downloadFinished:success:isThumbnail:saveTo:)]){
        if (error){
            DDLogDebug(@"%@", error);
        }
        [delegate downloadFinished:self success:saveSuccessful isThumbnail:isThumbnail saveTo:filePath];
    }
    [self endBackgroundTaskIfNeeded];
    // Release the image bytes; they are on disk now.
    receivedData = nil;
    [self tearDownSession];
}

//current downloading progress
-(CGFloat)progress{
    double pro = (double)downloadedSize / (double)fileSize;
    return pro;
}

#pragma mark - Getters

//determine if 2 downloaders are equal by compare the target URL
-(BOOL)isEqual:(id)object{
    if ([object isKindOfClass:[czzImageDownloader class]]) {
        czzImageDownloader *incomingDownloader = (czzImageDownloader*)object;
        return [incomingDownloader.targetURLString isEqualToString:self.targetURLString];
    }
    return NO;
}

-(NSUInteger)hash{
    return imageURLString.hash;
}

-(NSString *)savePath {
    return self.internalSavePath;
}

- (NSString *)fileName {
    return self.requestFileName;
}

@end
