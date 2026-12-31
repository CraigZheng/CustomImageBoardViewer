//
//  czzTimelineManager.m
//  CustomImageBoardViewer
//

#import "czzTimelineManager.h"
#import "czzTimeline.h"
#import "czzAPIClient.h"
#import "czzSettingsCentre.h"

NSString * const kSelectedTimelineDidChangeNotification = @"czzSelectedTimelineDidChangeNotification";
NSString * const kTimelineChangeReasonKey = @"czzTimelineChangeReason";
NSString * const kTimelineChangeReasonSelection = @"selection";
NSString * const kTimelineChangeReasonReload = @"reload";
NSString * const kTimelineChangeReasonMetadata = @"metadata";
static NSString * const kCachedTimelinesKey = @"czzCachedTimelines.v1";
static NSString * const kSelectedTimelineIDKey = @"czzSelectedTimelineID";
static NSString * const kCachedTimelinesTimestampKey = @"czzCachedTimelinesTimestamp";
static NSTimeInterval const kTimelineListCacheTTL = 10 * 60;

@interface czzTimelineManager ()
@property (nonatomic, strong) NSArray<czzTimeline *> *mutableTimelines;
@property (nonatomic, assign) NSInteger mutableSelectedTimelineID;
@property (nonatomic, assign) NSTimeInterval cachedTimelinesTimestamp;
@end

@implementation czzTimelineManager

+ (instancetype)sharedManager {
    static czzTimelineManager *manager;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        manager = [self new];
    });
    return manager;
}

+ (BOOL)requiresLoginForTimelineID:(NSInteger)timelineID {
    // Live probes: 1 and 3 are public; 2, 4, 5, 6, 7 return the login envelope.
    return timelineID == 2 || timelineID == 4 || timelineID == 5 || timelineID == 6 || timelineID == 7;
}

+ (NSString *)displayTitleForTimeline:(czzTimeline *)timeline {
    if (!timeline) {
        return @"时间线";
    }
    NSString *title = timeline.displayName.length ? timeline.displayName : timeline.name;
    if ([self requiresLoginForTimelineID:timeline.timelineID]) {
        return [NSString stringWithFormat:@"%@（需登录）", title];
    }
    return title;
}

+ (NSTimeInterval)timelineListCacheTTL {
    return kTimelineListCacheTTL;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [self loadCachedTimelines];
        _mutableSelectedTimelineID = [[NSUserDefaults standardUserDefaults] integerForKey:kSelectedTimelineIDKey];
        if (_mutableSelectedTimelineID <= 0) {
            _mutableSelectedTimelineID = 1;
        }
    }
    return self;
}

- (void)loadCachedTimelines {
    NSArray *stored = [[NSUserDefaults standardUserDefaults] arrayForKey:kCachedTimelinesKey];
    NSMutableArray<czzTimeline *> *timelines = [NSMutableArray new];
    for (NSDictionary *dictionary in stored) {
        if ([dictionary isKindOfClass:[NSDictionary class]]) {
            czzTimeline *timeline = [[czzTimeline alloc] initWithJSONDictionary:dictionary];
            if (timeline.timelineID > 0) {
                [timelines addObject:timeline];
            }
        }
    }
    self.mutableTimelines = timelines;
    self.cachedTimelinesTimestamp = [[NSUserDefaults standardUserDefaults] doubleForKey:kCachedTimelinesTimestampKey];
}

- (void)saveCachedTimelines {
    NSMutableArray *stored = [NSMutableArray new];
    for (czzTimeline *timeline in self.mutableTimelines) {
        [stored addObject:[timeline dictionaryRepresentation]];
    }
    [[NSUserDefaults standardUserDefaults] setObject:stored forKey:kCachedTimelinesKey];
    self.cachedTimelinesTimestamp = [[NSDate date] timeIntervalSince1970];
    [[NSUserDefaults standardUserDefaults] setDouble:self.cachedTimelinesTimestamp forKey:kCachedTimelinesTimestampKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (NSArray<czzTimeline *> *)cachedTimelines {
    return [self.mutableTimelines copy] ?: @[];
}

- (BOOL)hasFreshCachedTimelines {
    if (!self.mutableTimelines.count || self.cachedTimelinesTimestamp <= 0) {
        return NO;
    }
    return ([[NSDate date] timeIntervalSince1970] - self.cachedTimelinesTimestamp) < kTimelineListCacheTTL;
}

- (NSInteger)selectedTimelineID {
    if (_mutableSelectedTimelineID <= 0) {
        _mutableSelectedTimelineID = 1;
    }
    return _mutableSelectedTimelineID;
}

- (void)setSelectedTimelineID:(NSInteger)selectedTimelineID {
    [self selectTimelineID:selectedTimelineID];
}

- (void)selectTimelineID:(NSInteger)timelineID {
    if (timelineID <= 0) {
        return;
    }
    BOOL changed = _mutableSelectedTimelineID != timelineID;
    _mutableSelectedTimelineID = timelineID;
    [[NSUserDefaults standardUserDefaults] setInteger:timelineID forKey:kSelectedTimelineIDKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    if (changed) {
        [self postTimelineChangeNotificationWithReason:kTimelineChangeReasonSelection];
    }
}

- (void)reload {
    [self loadCachedTimelines];
    NSInteger selected = [[NSUserDefaults standardUserDefaults] integerForKey:kSelectedTimelineIDKey];
    _mutableSelectedTimelineID = selected > 0 ? selected : 1;
    [self postTimelineChangeNotificationWithReason:kTimelineChangeReasonReload];
}

- (void)postTimelineChangeNotificationWithReason:(NSString *)reason {
    NSDictionary *userInfo = reason.length ? @{kTimelineChangeReasonKey: reason} : nil;
    void (^post)(void) = ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:kSelectedTimelineDidChangeNotification
                                                            object:self
                                                          userInfo:userInfo];
    };
    if ([NSThread isMainThread]) {
        post();
    } else {
        dispatch_async(dispatch_get_main_queue(), post);
    }
}

- (void)notifyIfSelectedTimelineDisplayChangedFromTitle:(NSString *)previousTitle
                                                  notice:(NSString *)previousNotice {
    czzTimeline *selected = [self selectedTimeline];
    NSString *currentTitle = [czzTimelineManager displayTitleForTimeline:selected];
    NSString *currentNotice = selected.notice ?: @"";
    if (![previousTitle isEqualToString:currentTitle] ||
        ![previousNotice isEqualToString:currentNotice]) {
        [self postTimelineChangeNotificationWithReason:kTimelineChangeReasonMetadata];
    }
}

- (czzTimeline *)timelineWithID:(NSInteger)timelineID {
    for (czzTimeline *timeline in self.mutableTimelines) {
        if (timeline.timelineID == timelineID) {
            return timeline;
        }
    }
    return nil;
}

- (czzTimeline *)selectedTimeline {
    czzTimeline *timeline = [self timelineWithID:self.selectedTimelineID];
    if (timeline) {
        return timeline;
    }
    czzTimeline *fallback = [[czzTimeline alloc] initWithJSONDictionary:@{
        @"id": @(self.selectedTimelineID),
        @"name": self.selectedTimelineID == 1 ? @"综合线" : @"时间线",
        @"display_name": self.selectedTimelineID == 1 ? @"综合线" : @"时间线",
        @"notice": @"",
        @"max_page": @20
    }];
    return fallback;
}

- (NSString *)timelineURLStringForID:(NSInteger)timelineID page:(NSInteger)page {
    NSString *configured = settingCentre.timeline_url.length ? settingCentre.timeline_url : @"https://www.nmbxd1.com/Api/timeline";
    NSURLComponents *components = [NSURLComponents componentsWithString:configured];
    if (!components) {
        return configured;
    }
    if (!components.path.length || [components.path isEqualToString:@"/"]) {
        components.path = @"/Api/timeline";
    }
    NSMutableArray<NSURLQueryItem *> *items = [NSMutableArray arrayWithArray:components.queryItems ?: @[]];
    [items filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSURLQueryItem *item, NSDictionary *bindings) {
        return ![item.name isEqualToString:@"id"] && ![item.name isEqualToString:@"page"];
    }]];
    [items addObject:[NSURLQueryItem queryItemWithName:@"id" value:[NSString stringWithFormat:@"%ld", (long)timelineID]]];
    [items addObject:[NSURLQueryItem queryItemWithName:@"page" value:[NSString stringWithFormat:@"%ld", (long)MAX(1, page)]]];
    components.queryItems = items;
    return components.URL.absoluteString;
}

+ (NSArray<czzTimeline *> *)timelinesFromData:(NSData *)data error:(NSError **)error {
    NSError *validationError = nil;
    id json = [czzAPIClient JSONObjectFromData:data HTTPStatus:200 isNull:NULL error:&validationError];
    if (validationError) {
        if (error) *error = validationError;
        return nil;
    }
    NSArray<czzTimeline *> *timelines = [czzTimeline timelinesFromJSONObject:json];
    if (!timelines) {
        if (error) {
            NSString *serverMessage = [czzAPIClient bareStringErrorFromJSONObject:json];
            *error = [NSError errorWithDomain:czzAPIErrorDomain
                                         code:czzAPIErrorCodeInvalidJSON
                                     userInfo:@{NSLocalizedDescriptionKey: serverMessage ?: @"时间线列表格式错误"}];
        }
        return nil;
    }
    return timelines;
}

- (void)fetchTimelineListWithCompletion:(void (^)(NSArray<czzTimeline *> *, NSError *))completion {
    [[czzAPIClient sharedClient] GETJSONPath:@"/Api/getTimelineList"
                                       query:nil
                           allowBackupRetry:YES
                                  completion:^(id jsonObject, NSError *error) {
        if (error) {
            NSArray<czzTimeline *> *cached = [self cachedTimelines];
            if (completion) {
                completion(cached.count ? cached : nil, error);
            }
            return;
        }
        NSArray<czzTimeline *> *timelines = [czzTimeline timelinesFromJSONObject:jsonObject];
        if (!timelines.count) {
            if (completion) {
                NSString *serverMessage = [czzAPIClient bareStringErrorFromJSONObject:jsonObject];
                completion(nil, [NSError errorWithDomain:czzAPIErrorDomain
                                                     code:czzAPIErrorCodeInvalidJSON
                                                 userInfo:@{NSLocalizedDescriptionKey: serverMessage ?: @"时间线列表格式错误"}]);
            }
            return;
        }
        czzTimeline *previousSelected = [self selectedTimeline];
        NSString *previousTitle = [czzTimelineManager displayTitleForTimeline:previousSelected];
        NSString *previousNotice = previousSelected.notice ?: @"";

        self.mutableTimelines = timelines;
        [self saveCachedTimelines];
        [self notifyIfSelectedTimelineDisplayChangedFromTitle:previousTitle notice:previousNotice];
        if (completion) {
            completion(timelines, nil);
        }
    }];
}

@end
