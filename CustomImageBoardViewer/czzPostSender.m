//
//  czzPostSender.m
//  CustomImageBoardViewer
//
//  Created by Craig on 6/10/13.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import "czzPostSender.h"
#import "czzPost.h"
#import "czzSettingsCentre.h"
#import "SMXMLDocument.h"
#import "Toast+UIView.h"

@interface czzPostSender() <NSURLSessionDataDelegate>
@property czzPost *myPost;
@property NSURLSession *session;
@property NSURLSessionDataTask *urlTask;
@property NSMutableURLRequest *urlRequest;
@property NSMutableData *requestBody;
@property NSMutableData *receivedData;
@property (nonatomic, strong) NSURLResponse *receivedResponse;
@end

@implementation czzPostSender
@synthesize name, email, title, content, imgData;
@synthesize myPost;
@synthesize urlTask;
@synthesize targetURL, forum, forumID, parentThread;
@synthesize urlRequest, requestBody;
@synthesize receivedData;

-(id)init{
    self = [super init];
    if (self){
        myPost = [czzPost new];
        requestBody = [NSMutableData new];
    }
    return self;
}

-(void)sendPost{
    switch (self.postMode) {
        case postSenderModeNew:
            targetURL = [NSURL URLWithString:[[settingCentre create_new_post_url] stringByReplacingOccurrencesOfString:kForum withString:[forum.name stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding]]];
            break;
        case postSenderModeReply:
            targetURL = [NSURL URLWithString:[[settingCentre reply_post_url] stringByReplacingOccurrencesOfString:kParentID withString:[NSString stringWithFormat:@"%ld", (long)parentThread.ID]]];
            break;
        case postSenderModeUnknown:
        default:
            // An unconfigured sender has no target URL. Report it through the same
            // delegate path the rest of the failures use instead of raising.
            DDLogDebug(@"Cannot send post: unsupported post mode %ld", (long)self.postMode);
            if ([self.delegate respondsToSelector:@selector(postSender:completedPosting:message:response:)]) {
                [self.delegate postSender:self
                         completedPosting:NO
                                  message:@"无法发送：未知的发送类型"
                                 response:nil];
            }
            return;
    }
    urlRequest = [self createMutableURLRequestWithURL:targetURL];
    if (myPost.isReady && urlRequest){
        // Always rebuild the body. tearDownSession clears requestBody after each
        // attempt, and retries reuse this same sender instance.
        requestBody = [NSMutableData new];
        [requestBody appendData:myPost.makeRequestBody];
        [urlRequest setHTTPBody:requestBody];
        // Uploads must use an upload task; a normal data task would not
        // report the body progress the compose screen shows.
        // NSURLConnection delivered delegate messages on the starting thread,
        // which is the main thread here; the compose screen updates its title
        // straight from progressUpdated:.
        self.session = [NSURLSession sessionWithConfiguration:[NSURLSessionConfiguration defaultSessionConfiguration]
                                                     delegate:self
                                                delegateQueue:[NSOperationQueue mainQueue]];
        urlTask = [self.session uploadTaskWithRequest:urlRequest fromData:requestBody];
        [urlTask resume];
        DDLogDebug(@"Sending post to: %@", urlRequest);
    } else {
        if ([self.delegate respondsToSelector:@selector(postSender:completedPosting:message:response:)])
        {
            [self.delegate postSender:self
                     completedPosting:NO
                              message:@"请检查内容"
                             response:nil];
        }
        
    }
}

#pragma NSURLSession delegate
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    if (error) {
        //inform the delegate
        if ([self.delegate respondsToSelector:@selector(postSender:completedPosting:message:response:)])
        {
            [self.delegate postSender:self
                     completedPosting:NO
                              message:[NSString stringWithFormat:@"网络错误"]
                             response:nil];
            DDLogDebug(@"%@", error);
        }
        [self tearDownSession];
        return;
    }
    NSString *receivedResponseMessage = [[NSString alloc] initWithData:self.receivedData encoding:NSUTF8StringEncoding];
    DDLogDebug(@"received response: \n%@", receivedResponseMessage);

    if ([self.delegate respondsToSelector:@selector(postSender:completedPosting:message:response:)])
    {
        if ([(NSHTTPURLResponse*)self.receivedResponse statusCode] == 200) {
            [self.delegate postSender:self
                     completedPosting:YES
                              message:@"成功"
                             response:receivedResponseMessage];
        } else {
            [self.delegate postSender:self
                     completedPosting:NO
                              message:[NSString stringWithFormat:@"Failed! Status code: %ld", (long)[(NSHTTPURLResponse*)self.receivedResponse statusCode]]
                             response:receivedResponseMessage];
        }
    }
    [self tearDownSession];
}

// A session retains its delegate until it is invalidated, and this sender owns
// the session. Without this, every post would leak the sender together with the
// multipart body holding the attached image.
-(void)tearDownSession {
    // The only task has already finished, so there is nothing to drain.
    [self.session invalidateAndCancel];
    self.session = nil;
    urlTask = nil;
    self.requestBody = nil;
    receivedData = nil;
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask
didReceiveResponse:(NSURLResponse *)response
 completionHandler:(void (^)(NSURLSessionResponseDisposition disposition))completionHandler {
    receivedData = [NSMutableData new];
    self.receivedResponse = response;
    completionHandler(NSURLSessionResponseAllow);
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask didReceiveData:(NSData *)data {
    [receivedData appendData:data];
}

-(void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
   didSendBodyData:(int64_t)bytesSent
    totalBytesSent:(int64_t)totalBytesSent
totalBytesExpectedToSend:(int64_t)totalBytesExpectedToSend {
    if (self.delegate && [self.delegate respondsToSelector:@selector(postSender:progressUpdated:)]) {
        [self.delegate postSender:self progressUpdated:(CGFloat)totalBytesSent / (CGFloat)totalBytesExpectedToSend];
    }
}

#pragma mark - Decode the self.response xml data - at Aug 2014, they've changed to return value to json format
-(void)response:(NSData*)jsonData{
    DDLogDebug(@"%@", [[NSString alloc] initWithData:jsonData encoding:NSUTF8StringEncoding]);
}

#pragma mark - Setters, while setting the members of this class, also set the member of myPost object

- (void)setWatermark:(BOOL)watermark {
    myPost.watermark = watermark;
}

-(void)setForum:(czzForum *)f {
    forum = f;
    myPost.forum = forum;
    [self setForumID:[NSString stringWithFormat:@"%ld", (long)forum.forumID]];
}

-(void)setForumID:(NSString *)fid {
    forumID = fid;
    myPost.forumID = [self encodeNSString:forumID];
}

-(void)setParentThread:(czzThread *)thread{
    parentThread = thread;
    myPost.parentID = parentThread.ID;
}

-(void)setName:(NSString *)n{
    name = n;
    myPost.name = [self encodeNSString:name];
}

-(void)setEmail:(NSString *)e{
    email = e;
    myPost.email = [self encodeNSString:email];
}

-(void)setTitle:(NSString *)t{
    title = t;
    myPost.title = [self encodeNSString:title];
}

-(void)setContent:(NSString *)c{
    content = c;
    myPost.content = [self encodeNSString:content];
}

-(void)setImgData:(NSData *)i format:(NSString *)format{
    imgData = i;
    myPost.imgData = imgData;
    myPost.imageFormat = format;
}

-(NSMutableURLRequest*)createMutableURLRequestWithURL:(NSURL*)url{
    NSMutableURLRequest *request = [[NSMutableURLRequest alloc] initWithURL:url cachePolicy:NSURLRequestUseProtocolCachePolicy timeoutInterval:20];
    [request setHTTPMethod:@"POST"];
    // Current server proxies reject posting without these headers.
    [request setValue:@"zh-CN,zh;q=0.9" forHTTPHeaderField:@"Accept-Language"];
    if (url.scheme.length && url.host.length) {
        [request setValue:[NSString stringWithFormat:@"%@://%@/Forum", url.scheme, url.host]
       forHTTPHeaderField:@"Referer"];
    }
    if (imgData) {
        [request setTimeoutInterval:120];
        NSString *boundary = @"-0-x-K-h-T-m-L-b-O-u-N-d-A-r-Y-";
        NSString *contentType = [NSString stringWithFormat:@"multipart/form-data; boundary=%@",boundary];
        [request setValue:contentType forHTTPHeaderField: @"Content-Type"];
    }
    //specify xml as return format
    [request setValue:@"application/xml" forHTTPHeaderField:@"Accept"];
    
    return request;
}

-(NSString*)encodeNSString:(NSString*)unencodedString{
    //do nothing
    return unencodedString;
    /*
    NSString * encodedString = (NSString *)CFBridgingRelease(CFURLCreateStringByAddingPercentEscapes(
                                                                                   NULL,
                                                                                   (CFStringRef)unencodedString,
                                                                                   NULL,
                                                                                   (CFStringRef)@"!*'();:@&=+$,/?%#[]",
                                                                                   kCFStringEncodingUTF8 ));
    return encodedString;
     */
}

#pragma mark - Getter.

- (BOOL)watermark {
    return myPost.watermark;
}

@end
