//
//  czzTimeline.m
//  CustomImageBoardViewer
//

#import "czzTimeline.h"

@implementation czzTimeline

- (instancetype)initWithJSONDictionary:(NSDictionary *)dictionary {
    self = [super init];
    if (self && [dictionary isKindOfClass:[NSDictionary class]]) {
        _timelineID = [dictionary[@"id"] integerValue];
        _name = [dictionary[@"name"] isKindOfClass:[NSString class]] ? dictionary[@"name"] : @"";
        _displayName = [dictionary[@"display_name"] isKindOfClass:[NSString class]] ? dictionary[@"display_name"] : _name;
        if (!_displayName.length) {
            _displayName = _name;
        }
        _notice = [dictionary[@"notice"] isKindOfClass:[NSString class]] ? dictionary[@"notice"] : @"";
        _maxPage = MAX(1, [dictionary[@"max_page"] integerValue]);
    }
    return self;
}

- (NSDictionary *)dictionaryRepresentation {
    return @{
        @"id": @(self.timelineID),
        @"name": self.name ?: @"",
        @"display_name": self.displayName ?: @"",
        @"notice": self.notice ?: @"",
        @"max_page": @(self.maxPage)
    };
}

+ (NSArray<czzTimeline *> *)timelinesFromJSONObject:(id)jsonObject {
    if (![jsonObject isKindOfClass:[NSArray class]]) {
        return nil;
    }
    NSMutableArray<czzTimeline *> *timelines = [NSMutableArray new];
    for (id entry in (NSArray *)jsonObject) {
        if (![entry isKindOfClass:[NSDictionary class]]) {
            continue;
        }
        czzTimeline *timeline = [[czzTimeline alloc] initWithJSONDictionary:entry];
        if (timeline.timelineID > 0) {
            [timelines addObject:timeline];
        }
    }
    return timelines;
}

@end
