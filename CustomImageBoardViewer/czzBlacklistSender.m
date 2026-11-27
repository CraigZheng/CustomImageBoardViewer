//
//  czzBlacklistSender.m
//  CustomImageBoardViewer
//
//  Created by Craig on 17/10/13.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import "czzBlacklistSender.h"
#import "czzURLDownloader.h"
#import "SMXMLDocument.h"
#import "czzBlacklist.h"
#import "czzAppDelegate.h"
#import "czzBlacklistDownloader.h"

@interface czzBlacklistSender()<czzBlacklistDownloaderDelegate>
@property NSURLSessionDataTask *urlTask;
@property NSMutableData *receivedResponse;
@end

@implementation czzBlacklistSender
@synthesize blacklistEntity;
@synthesize urlTask;
@synthesize targetURLString;
@synthesize receivedResponse;

-(id)init{
    self = [super init];
    if (self){
        //targetURLString = @"http://civ.my-realm.com/php/update_blacklist.php";
        targetURLString = [AppDelegate.myhost stringByAppendingPathComponent:@"php/update_blacklist.php"];
    }
    return  self;
}

-(void)sendBlacklistUpdate{
    if ([blacklistEntity isReady]){
        NSMutableURLRequest *urlRequest = [[NSMutableURLRequest alloc] initWithURL:[NSURL URLWithString:targetURLString] cachePolicy:NSURLRequestUseProtocolCachePolicy timeoutInterval:20];
        [urlRequest setHTTPMethod:@"POST"];
        [urlRequest setHTTPBody:blacklistEntity.requestBody];
        urlTask = [[NSURLSession sharedSession] dataTaskWithRequest:urlRequest
                                                 completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
            if (data) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    [self response:data];
                });
            }
        }];
        [urlTask resume];
    }
}

#pragma Decode the self.response xml data
-(void)response:(NSData*)xmlData{
    SMXMLDocument *xmlDoc = [[SMXMLDocument alloc]initWithData:xmlData error:nil];
    if (xmlDoc){
        BOOL success = NO;
        NSString *message = @"";
        for (SMXMLElement *child in xmlDoc.root.children){
            if ([child.name isEqualToString:@"Success"]){
                success = [child.value boolValue];
            }
            if ([child.name isEqualToString:@"Message"]){
                message = child.value;
            }
        }
        //inform the delegate
        if ([self.delegate respondsToSelector:@selector(statusReceived:message:)])
        {
            [self.delegate statusReceived:success message:message];
        }
        //refresh the blacklist
        czzBlacklistDownloader *blacklistDownloader = [czzBlacklistDownloader new];
        blacklistDownloader.delegate = self;
        [blacklistDownloader downloadBlacklist];
    }
}

#pragma czzBlacklistDownloader delegate
-(void)downloadSuccess:(BOOL)success result:(NSSet *)blacklistEntities{
    if (success){
        [[czzBlacklist sharedInstance] setBlacklistEntities:blacklistEntities];
    }
}

@end
