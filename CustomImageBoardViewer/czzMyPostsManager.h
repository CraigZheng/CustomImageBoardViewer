//
//  czzMyPostsManager.h
//  CustomImageBoardViewer
//
//  Local "my posts" history plus getLastPost cookie validation / post
//  confirmation helpers.
//

#import <Foundation/Foundation.h>

extern NSString * const kMyPostsDidChangeNotification;

@class czzPostSender;

@interface czzMyPost : NSObject
@property (nonatomic, assign) NSInteger postID;
@property (nonatomic, assign) NSInteger threadID;
@property (nonatomic, assign) BOOL isReply;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *contentSummary;
@property (nonatomic, copy) NSString *authorUID;
@property (nonatomic, copy) NSString *dateString;
@property (nonatomic, strong) NSDate *recordedAt;
- (NSDictionary *)dictionaryRepresentation;
- (instancetype)initWithDictionary:(NSDictionary *)dictionary;
@end

@interface czzMyPostsManager : NSObject

+ (instancetype)sharedManager;

@property (nonatomic, readonly) NSArray<czzMyPost *> *posts;

- (void)addPost:(czzMyPost *)post;
- (void)clearPosts;
// Re-reads persisted posts after an external change such as a backup restore.
- (void)reload;

+ (czzMyPost *)postFromJSONDictionary:(NSDictionary *)dictionary parentThreadID:(NSInteger)parentThreadID;
+ (BOOL)isValidLastPostResponse:(id)jsonObject isNull:(BOOL)isNull hasPost:(BOOL *)hasPost;
+ (BOOL)lastPostJSON:(NSDictionary *)dictionary matchesPostSender:(czzPostSender *)postSender;

// Validates the current userhash cookie via Api/getLastPost (requires shared cookie storage).
+ (void)validateCurrentCookieWithCompletion:(void (^)(BOOL valid, BOOL hasPost, NSDictionary *lastPost, NSString *message))completion;

// Confirms a post after the HTML upload reported success and records it locally.
+ (void)confirmPostSender:(czzPostSender *)postSender completion:(void (^)(BOOL confirmed, czzMyPost *post))completion API_AVAILABLE(ios(15.0));

// Fetches the latest post for the current cookie. completion runs on main queue.
+ (void)fetchLastPostWithCompletion:(void (^)(id jsonObject, BOOL isNull, BOOL validCookie, NSError *error))completion;

@end
