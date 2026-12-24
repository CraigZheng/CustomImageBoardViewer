//
//  czzSubscriptionManager.m
//  CustomImageBoardViewer
//

#import "czzSubscriptionManager.h"
#import "czzAPIClient.h"
#import "czzSettingsCentre.h"
#import "czzThread.h"

NSString * const kSubscriptionStateDidChangeNotification = @"czzSubscriptionStateDidChangeNotification";
static NSString * const kSubscriptionStateKey = @"czzSubscriptionState.v1";

@implementation czzSubscriptionRecord

- (NSDictionary *)dictionaryRepresentation {
    return @{
        @"threadID": @(self.threadID),
        @"fid": @(self.fid),
        @"title": self.title ?: @"",
        @"contentSummary": self.contentSummary ?: @"",
        @"authorUID": self.authorUID ?: @"",
        @"lastSeenReplyCount": @(self.lastSeenReplyCount),
        @"knownReplyCount": @(self.knownReplyCount),
        @"unreadCount": @(self.unreadCount),
        @"subscribedAt": @(self.subscribedAt.timeIntervalSince1970),
        @"lastUpdatedAt": @(self.lastUpdatedAt.timeIntervalSince1970)
    };
}

- (instancetype)initWithDictionary:(NSDictionary *)dictionary {
    self = [super init];
    if (self) {
        _threadID = [dictionary[@"threadID"] integerValue];
        _fid = [dictionary[@"fid"] integerValue];
        _title = [dictionary[@"title"] copy] ?: @"";
        _contentSummary = [dictionary[@"contentSummary"] copy] ?: @"";
        _authorUID = [dictionary[@"authorUID"] copy] ?: @"";
        _lastSeenReplyCount = [dictionary[@"lastSeenReplyCount"] integerValue];
        _knownReplyCount = [dictionary[@"knownReplyCount"] integerValue];
        _unreadCount = [dictionary[@"unreadCount"] integerValue];
        NSTimeInterval subscribed = [dictionary[@"subscribedAt"] doubleValue];
        NSTimeInterval updated = [dictionary[@"lastUpdatedAt"] doubleValue];
        _subscribedAt = subscribed > 0 ? [NSDate dateWithTimeIntervalSince1970:subscribed] : [NSDate date];
        _lastUpdatedAt = updated > 0 ? [NSDate dateWithTimeIntervalSince1970:updated] : [NSDate date];
    }
    return self;
}

@end

@implementation czzSubscriptionProfile

- (NSDictionary *)dictionaryRepresentation {
    return @{
        @"uuid": self.uuid ?: @"",
        @"name": self.name ?: @"",
        @"createdAt": @(self.createdAt.timeIntervalSince1970)
    };
}

- (instancetype)initWithDictionary:(NSDictionary *)dictionary {
    self = [super init];
    if (self) {
        _uuid = [dictionary[@"uuid"] copy] ?: @"";
        _name = [dictionary[@"name"] copy] ?: @"";
        NSTimeInterval created = [dictionary[@"createdAt"] doubleValue];
        _createdAt = created > 0 ? [NSDate dateWithTimeIntervalSince1970:created] : [NSDate date];
    }
    return self;
}

@end

@interface czzSubscriptionManager ()
@property (nonatomic, strong) NSMutableArray<czzSubscriptionProfile *> *mutableProfiles;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *> *recordsByUUID;
@property (nonatomic, copy) NSString *activeUUID;
@end

@implementation czzSubscriptionManager

+ (instancetype)sharedManager {
    static czzSubscriptionManager *manager;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        manager = [self new];
    });
    return manager;
}

+ (NSString *)normalizedUUIDString:(NSString *)input {
    if (![input isKindOfClass:[NSString class]]) {
        return nil;
    }
    NSString *trimmed = [input stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length < 8 || trimmed.length > 64) {
        return nil;
    }
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_"];
    if ([trimmed rangeOfCharacterFromSet:[allowed invertedSet]].location != NSNotFound) {
        return nil;
    }
    return trimmed;
}

+ (NSString *)generatedUUIDString {
    return [NSUUID.UUID.UUIDString stringByReplacingOccurrencesOfString:@"-" withString:@""].lowercaseString;
}

+ (NSInteger)unreadCountForReplyCount:(NSInteger)replyCount lastSeen:(NSInteger)lastSeen {
    return MAX(0, replyCount - MAX(0, lastSeen));
}

+ (NSArray<czzThread *> *)threadsFromFeedData:(NSData *)data error:(NSError **)error {
    NSError *validationError = nil;
    id json = [czzAPIClient JSONObjectFromData:data HTTPStatus:200 isNull:NULL error:&validationError];
    if (validationError || ![json isKindOfClass:[NSArray class]]) {
        if (error) {
            *error = validationError ?: [NSError errorWithDomain:czzAPIErrorDomain
                                                            code:czzAPIErrorCodeInvalidJSON
                                                        userInfo:@{NSLocalizedDescriptionKey: @"订阅列表格式错误"}];
        }
        return nil;
    }
    NSMutableArray<czzThread *> *threads = [NSMutableArray new];
    for (NSDictionary *entry in (NSArray *)json) {
        if (![entry isKindOfClass:[NSDictionary class]]) {
            continue;
        }
        czzThread *thread = [[czzThread alloc] initWithJSONDictionary:entry];
        if (thread) {
            [threads addObject:thread];
        }
    }
    return threads;
}

+ (NSArray<czzThread *> *)mergeFeedThreads:(NSArray<czzThread *> *)feedThreads
                                replyCounts:(NSDictionary<NSNumber *, NSNumber *> *)replyCounts
                                    records:(NSDictionary<NSNumber *, czzSubscriptionRecord *> *)records
                             updatedRecords:(NSDictionary<NSNumber *, czzSubscriptionRecord *> * __autoreleasing *)updatedRecords {
    NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *merged = [NSMutableDictionary new];
    NSMutableArray<czzThread *> *threads = [NSMutableArray new];
    NSDate *now = [NSDate date];
    for (czzThread *feedThread in feedThreads) {
        NSNumber *key = @(feedThread.ID);
        czzSubscriptionRecord *record = records[key];
        BOOL isNew = record == nil;
        if (!record) {
            record = [czzSubscriptionRecord new];
            record.threadID = feedThread.ID;
            record.subscribedAt = now;
            record.lastSeenReplyCount = 0;
        }
        record.fid = feedThread.fid > 0 ? feedThread.fid : record.fid;
        if (feedThread.title.length) record.title = feedThread.title;
        if (feedThread.content.string.length) record.contentSummary = feedThread.contentSummary;
        if (feedThread.UID.length) record.authorUID = feedThread.UID;
        record.lastUpdatedAt = now;
        NSNumber *probe = replyCounts[key];
        if (probe) {
            record.knownReplyCount = probe.integerValue;
        } else if (isNew && feedThread.responseCount > 0) {
            record.knownReplyCount = feedThread.responseCount;
        }
        record.unreadCount = [self unreadCountForReplyCount:record.knownReplyCount
                                                   lastSeen:record.lastSeenReplyCount];
        merged[key] = record;

        feedThread.fid = record.fid;
        feedThread.responseCount = record.knownReplyCount;
        feedThread.unreadCount = record.unreadCount;
        if (!feedThread.title.length && record.title.length) {
            feedThread.title = record.title;
        }
        if (!feedThread.content.string.length && record.contentSummary.length) {
            feedThread.content = [[NSAttributedString alloc] initWithString:record.contentSummary];
        }
        [threads addObject:feedThread];
    }
    // Keep locally-known subscriptions that have not appeared in the feed yet
    // (for example when offline or paging) so their records are not lost.
    for (NSNumber *key in records) {
        if (!merged[key]) {
            merged[key] = records[key];
        }
    }
    if (updatedRecords) {
        *updatedRecords = merged.copy;
    }
    return threads;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [self loadState];
    }
    return self;
}

#pragma mark - Persistence

- (void)loadState {
    self.mutableProfiles = [NSMutableArray new];
    self.recordsByUUID = [NSMutableDictionary new];
    self.activeUUID = nil;
    NSDictionary *state = [[NSUserDefaults standardUserDefaults] dictionaryForKey:kSubscriptionStateKey];
    if ([state isKindOfClass:[NSDictionary class]]) {
        for (NSDictionary *profileDict in state[@"profiles"]) {
            if ([profileDict isKindOfClass:[NSDictionary class]]) {
                czzSubscriptionProfile *profile = [[czzSubscriptionProfile alloc] initWithDictionary:profileDict];
                if (profile.uuid.length) {
                    [self.mutableProfiles addObject:profile];
                }
            }
        }
        self.activeUUID = [state[@"activeUUID"] copy];
        NSDictionary *recordsStore = state[@"recordsByUUID"];
        if ([recordsStore isKindOfClass:[NSDictionary class]]) {
            for (NSString *uuid in recordsStore) {
                NSDictionary *storedRecords = recordsStore[uuid];
                NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *records = [NSMutableDictionary new];
                if ([storedRecords isKindOfClass:[NSDictionary class]]) {
                    for (NSString *key in storedRecords) {
                        NSDictionary *dict = storedRecords[key];
                        if ([dict isKindOfClass:[NSDictionary class]]) {
                            czzSubscriptionRecord *record = [[czzSubscriptionRecord alloc] initWithDictionary:dict];
                            if (record.threadID > 0) {
                                records[@(record.threadID)] = record;
                            }
                        }
                    }
                }
                self.recordsByUUID[uuid] = records;
            }
        }
    }
    if (!self.activeUUID.length) {
        self.activeUUID = [czzSubscriptionManager generatedUUIDString];
        [self ensureProfileForActiveUUID];
        [self saveState];
    }
}

- (void)ensureProfileForActiveUUID {
    if (!self.activeUUID.length) {
        return;
    }
    for (czzSubscriptionProfile *profile in self.mutableProfiles) {
        if ([profile.uuid isEqualToString:self.activeUUID]) {
            return;
        }
    }
    czzSubscriptionProfile *profile = [czzSubscriptionProfile new];
    profile.uuid = self.activeUUID;
    profile.name = [NSString stringWithFormat:@"订阅 %lu", (unsigned long)(self.mutableProfiles.count + 1)];
    profile.createdAt = [NSDate date];
    [self.mutableProfiles addObject:profile];
}

- (void)saveState {
    NSMutableArray *profiles = [NSMutableArray new];
    for (czzSubscriptionProfile *profile in self.mutableProfiles) {
        [profiles addObject:[profile dictionaryRepresentation]];
    }
    NSMutableDictionary *recordsStore = [NSMutableDictionary new];
    for (NSString *uuid in self.recordsByUUID) {
        NSMutableDictionary *stored = [NSMutableDictionary new];
        for (NSNumber *key in self.recordsByUUID[uuid]) {
            stored[key.stringValue] = [self.recordsByUUID[uuid][key] dictionaryRepresentation];
        }
        recordsStore[uuid] = stored;
    }
    NSDictionary *state = @{
        @"activeUUID": self.activeUUID ?: @"",
        @"profiles": profiles,
        @"recordsByUUID": recordsStore
    };
    [[NSUserDefaults standardUserDefaults] setObject:state forKey:kSubscriptionStateKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:kSubscriptionStateDidChangeNotification object:self];
}

- (NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *)activeRecords {
    if (!self.activeUUID.length) {
        return [NSMutableDictionary new];
    }
    NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *records = self.recordsByUUID[self.activeUUID];
    if (!records) {
        records = [NSMutableDictionary new];
        self.recordsByUUID[self.activeUUID] = records;
    }
    return records;
}

- (NSDictionary<NSNumber *, czzSubscriptionRecord *> *)records {
    return [self.activeRecords copy];
}

#pragma mark - Profiles

- (BOOL)importUUIDString:(NSString *)string {
    NSString *uuid = [czzSubscriptionManager normalizedUUIDString:string];
    if (!uuid) {
        return NO;
    }
    self.activeUUID = uuid;
    [self ensureProfileForActiveUUID];
    [self saveState];
    return YES;
}

- (NSString *)exportUUIDString {
    return self.activeUUID;
}

- (czzSubscriptionProfile *)addProfileWithUUIDString:(NSString *)uuidString name:(NSString *)name {
    NSString *uuid = [czzSubscriptionManager normalizedUUIDString:uuidString];
    if (!uuid) {
        return nil;
    }
    for (czzSubscriptionProfile *existing in self.mutableProfiles) {
        if ([existing.uuid isEqualToString:uuid]) {
            if (name.length) existing.name = name;
            self.activeUUID = uuid;
            [self saveState];
            return existing;
        }
    }
    czzSubscriptionProfile *profile = [czzSubscriptionProfile new];
    profile.uuid = uuid;
    profile.name = name.length ? name : [NSString stringWithFormat:@"订阅 %lu", (unsigned long)(self.mutableProfiles.count + 1)];
    profile.createdAt = [NSDate date];
    [self.mutableProfiles addObject:profile];
    self.activeUUID = uuid;
    [self saveState];
    return profile;
}

- (BOOL)selectProfileWithUUID:(NSString *)uuidString {
    for (czzSubscriptionProfile *profile in self.mutableProfiles) {
        if ([profile.uuid isEqualToString:uuidString]) {
            self.activeUUID = profile.uuid;
            [self saveState];
            return YES;
        }
    }
    return NO;
}

- (void)removeProfileWithUUID:(NSString *)uuidString {
    if (self.mutableProfiles.count <= 1) {
        return;
    }
    NSIndexSet *indexes = [self.mutableProfiles indexesOfObjectsPassingTest:^BOOL(czzSubscriptionProfile * _Nonnull profile, NSUInteger idx, BOOL * _Nonnull stop) {
        return [profile.uuid isEqualToString:uuidString];
    }];
    if (!indexes.count) {
        return;
    }
    [self.mutableProfiles removeObjectsAtIndexes:indexes];
    [self.recordsByUUID removeObjectForKey:uuidString];
    if ([self.activeUUID isEqualToString:uuidString]) {
        self.activeUUID = self.mutableProfiles.firstObject.uuid;
    }
    [self saveState];
}

- (NSArray<czzSubscriptionProfile *> *)profiles {
    return [self.mutableProfiles copy] ?: @[];
}

#pragma mark - Local state

- (BOOL)isSubscribedToThreadID:(NSInteger)threadID {
    return [self activeRecords][@(threadID)] != nil;
}

- (czzSubscriptionRecord *)recordForThreadID:(NSInteger)threadID {
    return [self activeRecords][@(threadID)];
}

- (void)markThreadSeen:(czzThread *)thread replyCount:(NSInteger)replyCount {
    if (thread.ID <= 0 || ![self isSubscribedToThreadID:thread.ID]) {
        return;
    }
    czzSubscriptionRecord *record = [self activeRecords][@(thread.ID)];
    NSInteger seen = MAX(replyCount, record.knownReplyCount);
    record.lastSeenReplyCount = MAX(seen, 0);
    record.knownReplyCount = MAX(record.knownReplyCount, seen);
    record.unreadCount = 0;
    record.lastUpdatedAt = [NSDate date];
    [self saveState];
}

- (NSArray<czzThread *> *)cachedSubscribedThreads {
    NSMutableArray<czzThread *> *threads = [NSMutableArray new];
    for (czzSubscriptionRecord *record in [self activeRecords].allValues) {
        czzThread *thread = [czzThread new];
        thread.ID = record.threadID;
        thread.fid = record.fid;
        thread.title = record.title;
        thread.UID = record.authorUID;
        thread.content = [[NSAttributedString alloc] initWithString:record.contentSummary ?: @""];
        thread.responseCount = record.knownReplyCount;
        thread.unreadCount = record.unreadCount;
        [threads addObject:thread];
    }
    [threads sortUsingComparator:^NSComparisonResult(czzThread *a, czzThread *b) {
        return [@(b.ID) compare:@(a.ID)];
    }];
    return threads;
}

#pragma mark - Network

+ (NSURL *)feedURLForUUID:(NSString *)uuid page:(NSInteger)page backup:(BOOL)backup {
    NSString *base = backup ? [czzAPIClient sharedClient].cachedBackupHosts.firstObject : nil;
    if (!base.length) {
        base = settingCentre.activeHost.length ? settingCentre.activeHost : settingCentre.ac_isle_host;
    }
    if (!base.length) {
        base = @"https://www.nmbxd1.com";
    }
    return [czzAPIClient URLForAPIPath:@"/Api/feed"
                                 query:@{@"uuid": uuid ?: @"", @"page": @(MAX(1, page))}
                               baseURL:base
                                backup:backup];
}

- (void)refreshSubscriptionsWithCompletion:(void (^)(NSArray<czzThread *> *, NSError *))completion {
    NSString *uuid = self.activeUUID;
    [[czzAPIClient sharedClient] GETJSONPath:@"/Api/feed"
                                       query:@{@"uuid": uuid, @"page": @1}
                           allowBackupRetry:YES
                                  completion:^(id jsonObject, NSError *firstError) {
        if (firstError || ![jsonObject isKindOfClass:[NSArray class]]) {
            NSError *error = firstError ?: [NSError errorWithDomain:czzAPIErrorDomain
                                                                 code:czzAPIErrorCodeInvalidJSON
                                                             userInfo:@{NSLocalizedDescriptionKey: @"订阅列表格式错误"}];
            if (completion) {
                completion(nil, error);
            }
            return;
        }
        NSMutableArray<czzThread *> *feedThreads = [NSMutableArray new];
        for (NSDictionary *entry in (NSArray *)jsonObject) {
            if (![entry isKindOfClass:[NSDictionary class]]) continue;
            czzThread *thread = [[czzThread alloc] initWithJSONDictionary:entry];
            if (thread) [feedThreads addObject:thread];
        }
        dispatch_group_t group = dispatch_group_create();
        NSMutableDictionary<NSNumber *, NSNumber *> *replyCounts = [NSMutableDictionary new];
        NSObject *lock = [NSObject new];
        for (czzThread *thread in feedThreads) {
            dispatch_group_enter(group);
            [[czzAPIClient sharedClient] GETJSONPath:@"/Api/thread"
                                               query:@{@"id": @(thread.ID), @"page": @999999}
                                   allowBackupRetry:YES
                                          completion:^(id probe, NSError *probeError) {
                if (!probeError && [probe isKindOfClass:[NSDictionary class]]) {
                    id count = ((NSDictionary *)probe)[@"ReplyCount"];
                    if ([count respondsToSelector:@selector(integerValue)]) {
                        @synchronized(lock) {
                            replyCounts[@(thread.ID)] = @([count integerValue]);
                        }
                    }
                }
                dispatch_group_leave(group);
            }];
        }
        dispatch_group_notify(group, dispatch_get_main_queue(), ^{
            if (![uuid isEqualToString:self.activeUUID]) {
                // Profile switched while refreshing; ignore the stale result.
                if (completion) {
                    completion(nil, nil);
                }
                return;
            }
            NSDictionary<NSNumber *, czzSubscriptionRecord *> *updated = nil;
            NSArray<czzThread *> *threads = [czzSubscriptionManager mergeFeedThreads:feedThreads
                                                                          replyCounts:replyCounts
                                                                              records:[self activeRecords]
                                                                       updatedRecords:&updated];
            if (updated) {
                [self.activeRecords addEntriesFromDictionary:updated];
                [self saveState];
            }
            if (completion) {
                completion(threads, nil);
            }
        });
    }];
}

- (void)subscribeToThread:(czzThread *)thread completion:(void (^)(BOOL, NSString *))completion {
    if (thread.ID <= 0) {
        if (completion) completion(NO, @"无效的串号");
        return;
    }
    NSString *uuid = self.activeUUID;
    [[czzAPIClient sharedClient] GETJSONPath:@"/Api/addFeed"
                                       query:@{@"uuid": uuid, @"tid": @(thread.ID)}
                           allowBackupRetry:YES
                                  completion:^(id jsonObject, NSError *error) {
        if (error || ![jsonObject isKindOfClass:[NSString class]]) {
            if (completion) {
                completion(NO, error.localizedDescription ?: @"订阅失败");
            }
            return;
        }
        NSString *message = (NSString *)jsonObject;
        if (![message containsString:@"成功"]) {
            if (completion) completion(NO, message);
            return;
        }
        if ([uuid isEqualToString:self.activeUUID]) {
            czzSubscriptionRecord *record = [self activeRecords][@(thread.ID)];
            if (!record) {
                record = [czzSubscriptionRecord new];
                record.threadID = thread.ID;
                record.lastSeenReplyCount = MAX(0, thread.responseCount);
                record.knownReplyCount = MAX(0, thread.responseCount);
                record.subscribedAt = [NSDate date];
            }
            record.fid = thread.fid;
            if (thread.title.length) record.title = thread.title;
            if (thread.content.string.length) record.contentSummary = thread.contentSummary;
            if (thread.UID.length) record.authorUID = thread.UID;
            record.lastUpdatedAt = [NSDate date];
            record.unreadCount = 0;
            NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *records = [self activeRecords];
            records[@(thread.ID)] = record;
            [self saveState];
        }
        if (completion) completion(YES, message);
    }];
}

- (void)unsubscribeThreadID:(NSInteger)threadID completion:(void (^)(BOOL, NSString *))completion {
    if (threadID <= 0) {
        if (completion) completion(NO, @"无效的串号");
        return;
    }
    NSString *uuid = self.activeUUID;
    [[czzAPIClient sharedClient] GETJSONPath:@"/Api/delFeed"
                                       query:@{@"uuid": uuid, @"tid": @(threadID)}
                           allowBackupRetry:YES
                                  completion:^(id jsonObject, NSError *error) {
        if (error || ![jsonObject isKindOfClass:[NSString class]]) {
            if (completion) {
                completion(NO, error.localizedDescription ?: @"取消订阅失败");
            }
            return;
        }
        NSString *message = (NSString *)jsonObject;
        if (![message containsString:@"成功"]) {
            if (completion) completion(NO, message);
            return;
        }
        if ([uuid isEqualToString:self.activeUUID]) {
            [[self activeRecords] removeObjectForKey:@(threadID)];
            [self saveState];
        }
        if (completion) completion(YES, message);
    }];
}

@end
