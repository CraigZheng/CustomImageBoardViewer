//
//  czzSubscriptionManager.h
//  CustomImageBoardViewer
//
//  Thread subscriptions backed by Api/feed, Api/addFeed and Api/delFeed.
//  Subscriptions are keyed only by a client-chosen UUID, which is persisted
//  locally and can be exported/imported (text or QR) to migrate or share a
//  subscription list.
//

#import <Foundation/Foundation.h>
#import "czzSubscriptionSecretStore.h"

extern NSString * const kSubscriptionStateDidChangeNotification;

@class czzThread;

@interface czzSubscriptionRecord : NSObject
@property (nonatomic, assign) NSInteger threadID;
@property (nonatomic, assign) NSInteger fid;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *contentSummary;
@property (nonatomic, copy) NSString *authorUID;
@property (nonatomic, assign) NSInteger lastSeenReplyCount;
@property (nonatomic, assign) NSInteger knownReplyCount;
@property (nonatomic, assign) NSInteger unreadCount;
// YES for records first discovered from a remote feed whose first reply-count
// probe has not yet supplied a read baseline.
@property (nonatomic, assign) BOOL baselinePending;
@property (nonatomic, strong) NSDate *subscribedAt;
@property (nonatomic, strong) NSDate *lastUpdatedAt;
- (NSDictionary *)dictionaryRepresentation;
- (instancetype)initWithDictionary:(NSDictionary *)dictionary;
@end

@interface czzSubscriptionProfile : NSObject
@property (nonatomic, copy) NSString *uuid;
// Opaque local key used to associate non-secret records without persisting the
// UUID itself in NSUserDefaults.
@property (nonatomic, copy) NSString *profileKey;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, strong) NSDate *createdAt;
- (NSDictionary *)dictionaryRepresentation;
- (instancetype)initWithDictionary:(NSDictionary *)dictionary;
@end

@interface czzSubscriptionManager : NSObject

+ (instancetype)sharedManager;
- (instancetype)initWithSecretStore:(id<czzSubscriptionSecretStoring>)secretStore
                       userDefaults:(NSUserDefaults *)userDefaults;

+ (NSString *)normalizedUUIDString:(NSString *)input;
+ (NSString *)generatedUUIDString;
+ (NSInteger)unreadCountForReplyCount:(NSInteger)replyCount lastSeen:(NSInteger)lastSeen;
+ (NSArray<czzThread *> *)threadsFromFeedData:(NSData *)data error:(NSError **)error;
+ (NSArray<czzThread *> *)mergeFeedThreads:(NSArray<czzThread *> *)feedThreads
                                replyCounts:(NSDictionary<NSNumber *, NSNumber *> *)replyCounts
                                    records:(NSDictionary<NSNumber *, czzSubscriptionRecord *> *)records
                             updatedRecords:(NSDictionary<NSNumber *, czzSubscriptionRecord *> * __autoreleasing *)updatedRecords;

// Active profile/key.
@property (nonatomic, readonly) NSString *activeUUID;
@property (nonatomic, readonly) NSArray<czzSubscriptionProfile *> *profiles;
@property (nonatomic, readonly) NSDictionary<NSNumber *, czzSubscriptionRecord *> *records;
// Injectable secret storage (defaults to the Keychain-backed store).
@property (nonatomic, strong) id<czzSubscriptionSecretStoring> secretStore;

- (BOOL)importUUIDString:(NSString *)string;
- (NSString *)exportUUIDString;

// Multiple subscription profiles / UUIDs.
- (czzSubscriptionProfile *)addProfileWithUUIDString:(NSString *)uuidString name:(NSString *)name;
- (BOOL)selectProfileWithUUID:(NSString *)uuidString;
- (void)removeProfileWithUUID:(NSString *)uuidString;

// Local cache / unread state.
- (BOOL)isSubscribedToThreadID:(NSInteger)threadID;
- (czzSubscriptionRecord *)recordForThreadID:(NSInteger)threadID;
- (void)markThreadSeen:(czzThread *)thread replyCount:(NSInteger)replyCount;
- (void)recordReadProgressForThread:(czzThread *)thread
                         replyCount:(NSInteger)replyCount
                        seenThrough:(NSInteger)seenThrough
                         markAllRead:(BOOL)markAllRead;
- (NSArray<czzThread *> *)cachedSubscribedThreads;

// Secret-profile backup helpers (used by czzLocalDataBackup).
- (NSDictionary<NSString *, NSString *> *)exportBackupSecrets;
- (BOOL)importBackupSecrets:(NSDictionary<NSString *, NSString *> *)secrets error:(NSError **)error;

// Network operations (completion on main queue).
- (void)refreshSubscriptionsWithCompletion:(void (^)(NSArray<czzThread *> *threads, NSError *error))completion;
- (void)refreshSubscriptionsWithCompletion:(void (^)(NSArray<czzThread *> *threads, NSError *error))completion
                              forceRefresh:(BOOL)forceRefresh;
- (void)cancelSubscriptionRefresh;
// Re-reads persisted profiles and records, cancelling any in-flight refresh.
- (void)reload;
- (void)subscribeToThread:(czzThread *)thread completion:(void (^)(BOOL success, NSString *message))completion;
- (void)unsubscribeThreadID:(NSInteger)threadID completion:(void (^)(BOOL success, NSString *message))completion;

// Selector helpers for tests/UI.
+ (NSURL *)feedURLForUUID:(NSString *)uuid page:(NSInteger)page backup:(BOOL)backup;

@end
