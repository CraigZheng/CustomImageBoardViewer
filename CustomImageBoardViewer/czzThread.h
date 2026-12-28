//
//  czzThread.h
//  CustomImageBoardViewer
//
//  Created by Craig on 27/09/13.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import <Foundation/Foundation.h>

#import "czzForum.h"
#import "czzWKThread.h"

// Marks ranges produced from the server's [h]...[/h] spoiler markup.
extern NSString * const kCZThreadSpoilerAttributeName;

@interface czzThread : NSObject
@property (assign, nonatomic) NSInteger responseCount;
@property (assign, nonatomic) NSInteger ID;
@property (strong, nonatomic) NSString *UID;
@property (assign, nonatomic) NSInteger fid;
@property (strong, nonatomic) NSString *name;
@property (strong, nonatomic) NSString *email;
@property (strong, nonatomic) NSString *title;
@property (strong, nonatomic) NSAttributedString *content;
@property (readonly, nonatomic) NSString *contentSummary;
@property (strong, nonatomic) NSString *imgSrc;
@property (strong, nonatomic) NSString *thImgSrc;
@property (assign, nonatomic) BOOL lock;
@property (assign, nonatomic) BOOL sage;
@property (assign, nonatomic) BOOL admin;
// Reply count still remaining after the preview replies returned on list pages.
@property (assign, nonatomic) NSInteger remainReplies;
// Server-side moderation flag (Hide) and post status (e.g. "n" in ref replies).
@property (assign, nonatomic) BOOL hidden;
@property (strong, nonatomic) NSString *status;
// The "Tips" pseudo-reply injected on page one is not a real reply and must
// not be counted or paged as one.
@property (assign, nonatomic) BOOL isTips;
// Client-side unread hint used by the subscription list (not part of the API).
@property (assign, nonatomic) NSInteger unreadCount;
@property (strong, nonatomic) NSDate *postDateTime;
@property (strong, nonatomic) NSDate *updateDateTime;
@property (assign, nonatomic) NSInteger parentID;
#pragma mark - CLICKABLE CONTENT
@property (strong, nonatomic) NSMutableArray *replyToList;

- (NSAttributedString*)renderHTMLToAttributedString:(NSString*)htmlString;

- (BOOL)isEqual:(id)object;
- (NSUInteger)hash;
- (instancetype)initWithJSONDictionary:(NSDictionary*)data;
- (instancetype)initWithThreadID:(NSInteger)threadID;
- (instancetype)initWithParentID:(NSInteger)parentID;
// Non-blocking equivalent of initWithThreadID: for UI paths that must not
// freeze the main thread. Completion is always delivered on the main queue.
+ (NSURLSessionDataTask *)fetchThreadWithID:(NSInteger)threadID
                                 completion:(void (^)(czzThread *thread, NSError *error))completion;
+ (NSURLSessionDataTask *)fetchThreadWithID:(NSInteger)threadID
                                    session:(NSURLSession *)session
                                 completion:(void (^)(czzThread *thread, NSError *error))completion;

-(czzWKThread *)watchKitThread;

/*
 {
 "id": "7300953",
 "img": "2015-12-12/566b717ee1bec",
 "ext": ".png",
 "now": "2015-12-12(六)08:59:42",
 "userid": "GFlBXe8",
 "name": "无名氏",
 "email": "",
 "title": "无标题",
 "content": "&gt;&gt;No.7299829",
 "sage": "0",
 "admin": "0"
 }
 */
@end
