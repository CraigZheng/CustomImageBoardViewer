//
//  czzTimeline.h
//  CustomImageBoardViewer
//
//  One entry from Api/getTimelineList.
//

#import <Foundation/Foundation.h>

@interface czzTimeline : NSObject
@property (nonatomic, assign) NSInteger timelineID;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, copy) NSString *notice;
@property (nonatomic, assign) NSInteger maxPage;

- (instancetype)initWithJSONDictionary:(NSDictionary *)dictionary;
- (NSDictionary *)dictionaryRepresentation;
+ (NSArray<czzTimeline *> *)timelinesFromJSONObject:(id)jsonObject;
@end
