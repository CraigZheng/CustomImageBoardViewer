//
//  czzReply.m
//  CustomImageBoardViewer
//
//  Created by Craig on 29/09/13.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import "czzPost.h"

NSUInteger const kCzzMaxPostContentLength = 500;

@implementation czzPost
@synthesize name, email,title, content, imgData, access_token;
@synthesize parentID, forum;//forumName;
@synthesize forumID;

//during the initialisation, init the access token with data from the last time
-(id)init{
    self = [super init];
    if (self){
        NSString *oldToken = [[NSUserDefaults standardUserDefaults] stringForKey:@"access_token"];
        if (oldToken)
            access_token = oldToken;
    }
    return self;
}

-(NSMutableData *)makeRequestBody{
    @try {
        if ([self isReady]) {
            NSString *boundary = @"-0-x-K-h-T-m-L-b-O-u-N-d-A-r-Y-";
            NSMutableData *body = [NSMutableData new];
            NSMutableDictionary *params = [NSMutableDictionary new];

            NSString *resolvedForumID = forumID.length
                ? forumID
                : (forum ? [NSString stringWithFormat:@"%ld", (long)forum.forumID] : nil);
            if (resolvedForumID.length > 0) {
                [params setObject:resolvedForumID forKey:@"fid"];
            }
            if (parentID > 0){
                [params setObject:[NSString stringWithFormat:@"%ld", (long)parentID] forKey:@"resto"];
            }
            if (access_token.length > 0){
                [params setObject:access_token forKey:@"access_token"];
            }
            if (name && name.length > 0){
                [params setObject:name forKey:@"name"];
            }
            if (email && email.length > 0){
                [params setObject:email forKey:@"email"];
            }
            if (title && title.length > 0){
                [params setObject:title forKey:@"title"];
            }
            if (content && content.length > 0){
                [params setObject:content forKey:@"content"];
            }

            if (imgData) {
                [params setObject:self.watermark ? @"true" : @"false" forKey:@"water"];
            }

            NSArray<NSString *> *keys = [params.allKeys sortedArrayUsingSelector:@selector(compare:)];
            for (NSString *key in keys) {
                [body appendData:[[NSString stringWithFormat:@"--%@\r\n", boundary] dataUsingEncoding:NSUTF8StringEncoding]];
                [body appendData:[[NSString stringWithFormat:@"Content-Disposition: form-data; name=\"%@\"\r\n\r\n", key] dataUsingEncoding:NSUTF8StringEncoding]];
                [body appendData:[[NSString stringWithFormat:@"%@\r\n", [params objectForKey:key]] dataUsingEncoding:NSUTF8StringEncoding]];
            }

            if (imgData) {
                [body appendData:[[NSString stringWithFormat:@"--%@\r\n", boundary] dataUsingEncoding:NSUTF8StringEncoding]];
                [body appendData:[[NSString stringWithFormat:@"Content-Disposition: form-data; name=\"image\"; filename=\"image.%@\"\r\n", self.imageFormat ?: @"jpg"] dataUsingEncoding:NSUTF8StringEncoding]];
                [body appendData:[[NSString stringWithFormat:@"Content-Type: image/%@\r\n\r\n", self.imageFormat ?: @"jpeg"] dataUsingEncoding:NSUTF8StringEncoding]];
                [body appendData:imgData];
                [body appendData:[[NSString stringWithFormat:@"\r\n"] dataUsingEncoding:NSUTF8StringEncoding]];
            }
            [body appendData:[[NSString stringWithFormat:@"--%@--\r\n", boundary] dataUsingEncoding:NSUTF8StringEncoding]];
            return body;
        }
    }
    @catch (NSException *exception) {
        DDLogDebug(@"%@", exception);
    }
    return nil;
}

-(BOOL)isReady{
    if (self.content.length > kCzzMaxPostContentLength)
        return NO;
    if (self.content.length != 0 || self.imgData != nil)
        return YES;
    return NO;
}

-(void)saveAccessToken{
    if (access_token)
    {
        [[NSUserDefaults standardUserDefaults] setObject:access_token forKey:@"access_token"];
        [[NSUserDefaults standardUserDefaults] synchronize];
    }
}

@end
