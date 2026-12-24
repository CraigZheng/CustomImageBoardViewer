//
//  czzTimelineManager.h
//  CustomImageBoardViewer
//
//  Timeline descriptor list (Api/getTimelineList), selected timeline and
//  timeline URL construction (Api/timeline?id=&page=).
//

#import <Foundation/Foundation.h>

extern NSString * const kSelectedTimelineDidChangeNotification;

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

// Testable parsing helpers.
+ (NSArray<czzTimeline *> *)timelinesFromData:(NSData *)data error:(NSError **)error;

@end
