//
//  czzTimelineManager.h
//  CustomImageBoardViewer
//
//  Timeline descriptor list (Api/getTimelineList), selected timeline and
//  timeline URL construction (Api/timeline?id=&page=).
//

#import <Foundation/Foundation.h>

extern NSString * const kSelectedTimelineDidChangeNotification;

// User-info keys/values on kSelectedTimelineDidChangeNotification.
extern NSString * const kTimelineChangeReasonKey;
extern NSString * const kTimelineChangeReasonSelection;
extern NSString * const kTimelineChangeReasonReload;
extern NSString * const kTimelineChangeReasonMetadata;

@class czzTimeline;

@interface czzTimelineManager : NSObject

+ (instancetype)sharedManager;

+ (BOOL)requiresLoginForTimelineID:(NSInteger)timelineID;
+ (NSString *)displayTitleForTimeline:(czzTimeline *)timeline;

@property (nonatomic, assign) NSInteger selectedTimelineID;
@property (nonatomic, readonly) czzTimeline *selectedTimeline;
@property (nonatomic, readonly) NSArray<czzTimeline *> *cachedTimelines;

- (void)selectTimelineID:(NSInteger)timelineID;
- (czzTimeline *)timelineWithID:(NSInteger)timelineID;
- (NSString *)timelineURLStringForID:(NSInteger)timelineID page:(NSInteger)page;
- (void)fetchTimelineListWithCompletion:(void (^)(NSArray<czzTimeline *> *timelines, NSError *error))completion;
// YES when the persisted timeline descriptor list is still inside the cache TTL.
- (BOOL)hasFreshCachedTimelines;
+ (NSTimeInterval)timelineListCacheTTL;
// Re-reads the cached timeline list and selected timeline after an external
// change such as a backup restore.
- (void)reload;

// Testable parsing helpers.
+ (NSArray<czzTimeline *> *)timelinesFromData:(NSData *)data error:(NSError **)error;

@end
