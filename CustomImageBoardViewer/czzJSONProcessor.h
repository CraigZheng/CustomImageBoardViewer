//
//  czzJSONProcessor.h
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 6/08/2014.
//  Copyright (c) 2014 Craig. All rights reserved.
//

#import <Foundation/Foundation.h>
#import "czzForum.h"

@class czzThread;
@class czzJSONProcessor;
@protocol czzJSONProcessorDelegate<NSObject>
@optional
-(void)threadListProcessed:(czzJSONProcessor*)processor :(NSArray*)newThread :(BOOL)success;
-(void)subThreadProcessedForThread:(czzJSONProcessor*)processor :(czzThread*)parentThread :(NSArray*)newThread :(BOOL) success;

-(void)threadListProcessed:(NSArray*)newThread :(BOOL)success;
-(void)subThreadProcessedForThread:(czzThread*)parentThread :(NSArray*)newThread :(BOOL) success;
-(void)pageNumberUpdated:(NSInteger)currentPage allPage:(NSInteger)allPage;
@end

@interface czzJSONProcessor : NSObject
-(void)processThreadListFromData:(NSData*)jsonData forForum:(czzForum*)forum;
-(void)processSubThreadFromData:(NSData*)jsonData forForum:(czzForum*)forum;

@property (weak, nonatomic) id<czzJSONProcessorDelegate> delegate;
@property (nonatomic, copy, readonly) NSString *lastErrorMessage;
@end

