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
static NSString * const kSubscriptionStateV2Key = @"czzSubscriptionState.v2";
static NSTimeInterval const kSubscriptionRefreshCacheTTL = 60.0;
static NSTimeInterval const kSubscriptionProbeCacheTTL = 60.0;
static NSInteger const kSubscriptionMaxConcurrentProbes = 3;
static NSInteger const kSubscriptionMaxFeedPages = 20;

@interface CZSubscriptionRefreshCache : NSObject
@property (nonatomic, strong) NSDate *timestamp;
@property (nonatomic, copy) NSArray<czzThread *> *threads;
@end

@implementation CZSubscriptionRefreshCache
@end

@interface CZSubscriptionProbeCacheEntry : NSObject
@property (nonatomic, strong) NSDate *timestamp;
@property (nonatomic, assign) NSInteger replyCount;
@end

@implementation CZSubscriptionProbeCacheEntry
@end

@interface CZSubscriptionRefreshOperation : NSObject
@property (nonatomic, assign) NSUInteger generation;
@property (nonatomic, copy) NSString *uuid;
@property (nonatomic, assign) BOOL forceRefresh;
@property (nonatomic, copy) void (^completion)(NSArray<czzThread *> *threads, NSError *error);
@property (nonatomic, strong) NSMutableArray<NSURLSessionDataTask *> *tasks;
@property (nonatomic, strong) NSMutableArray<czzThread *> *feedThreads;
@property (nonatomic, strong) NSMutableSet<NSNumber *> *seenThreadIDs;
@property (nonatomic, strong) NSMutableSet<NSString *> *seenPageSignatures;
@property (nonatomic, strong) NSMutableArray<czzThread *> *pendingProbes;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSNumber *> *replyCounts;
@property (nonatomic, assign) NSInteger activeProbes;
@property (nonatomic, assign) BOOL finished;
@property (nonatomic, assign) BOOL cancelled;
@end

@implementation CZSubscriptionRefreshOperation
- (instancetype)init {
    self = [super init];
    if (self) {
        _tasks = [NSMutableArray new];
        _feedThreads = [NSMutableArray new];
        _seenThreadIDs = [NSMutableSet new];
        _seenPageSignatures = [NSMutableSet new];
        _pendingProbes = [NSMutableArray new];
        _replyCounts = [NSMutableDictionary new];
    }
    return self;
}
@end

static NSError *CZSubscriptionCancelledError(void) {
    return [NSError errorWithDomain:czzAPIErrorDomain
                               code:czzAPIErrorCodeCancelled
                           userInfo:@{NSLocalizedDescriptionKey: @"订阅刷新已取消"}];
}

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
        @"baselinePending": @(self.baselinePending),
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
        id pending = dictionary[@"baselinePending"];
        _baselinePending = pending ? [pending boolValue] : NO;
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
        @"profileKey": self.profileKey ?: @"",
        @"name": self.name ?: @"",
        @"createdAt": @(self.createdAt.timeIntervalSince1970)
    };
}

- (instancetype)initWithDictionary:(NSDictionary *)dictionary {
    self = [super init];
    if (self) {
        _uuid = [dictionary[@"uuid"] copy] ?: @"";
        _profileKey = [dictionary[@"profileKey"] copy] ?: @"";
        _name = [dictionary[@"name"] copy] ?: @"";
        NSTimeInterval created = [dictionary[@"createdAt"] doubleValue];
        _createdAt = created > 0 ? [NSDate dateWithTimeIntervalSince1970:created] : [NSDate date];
    }
    return self;
}

@end

@interface czzSubscriptionManager ()
@property (nonatomic, strong) NSMutableArray<czzSubscriptionProfile *> *mutableProfiles;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *> *recordsByProfileKey;
@property (nonatomic, copy) NSString *activeProfileKey;
@property (nonatomic, strong) NSUserDefaults *userDefaults;
@property (nonatomic, assign) BOOL secretsUnavailable;
@property (nonatomic, assign) NSUInteger refreshGeneration;
@property (nonatomic, strong) CZSubscriptionRefreshOperation *activeRefresh;
@property (nonatomic, strong) NSMutableDictionary<NSString *, CZSubscriptionRefreshCache *> *refreshCacheByUUID;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, CZSubscriptionProbeCacheEntry *> *probeCache;
@property (nonatomic, strong) NSMutableSet<NSNumber *> *unsubscribedDuringRefresh;
- (BOOL)isOperationCurrent:(CZSubscriptionRefreshOperation *)op;
- (void)cancelRefreshOperation:(CZSubscriptionRefreshOperation *)op;
- (void)completeRefreshOperation:(CZSubscriptionRefreshOperation *)op
                         threads:(NSArray<czzThread *> *)threads
                           error:(NSError *)error;
- (void)fetchFeedPage:(NSInteger)page forOperation:(CZSubscriptionRefreshOperation *)op;
- (void)handleFeedPage:(NSInteger)page
            jsonObject:(id)jsonObject
                 error:(NSError *)error
             operation:(CZSubscriptionRefreshOperation *)op;
- (void)startProbesForOperation:(CZSubscriptionRefreshOperation *)op;
- (void)startNextProbeBatchForOperation:(CZSubscriptionRefreshOperation *)op;
- (void)handleProbeResult:(id)probe
                    error:(NSError *)probeError
                 threadID:(NSInteger)threadID
                operation:(CZSubscriptionRefreshOperation *)op;
- (void)finishWithMergedResultsForOperation:(CZSubscriptionRefreshOperation *)op;
- (NSString *)newProfileKey;
- (czzSubscriptionProfile *)profileForUUID:(NSString *)uuid;
- (czzSubscriptionProfile *)profileForKey:(NSString *)profileKey;
- (void)ensureProfileForActiveUUID;
- (void)persistV2StateAndRemoveLegacy;
- (NSDictionary *)legacyStateDictionary;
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

- (instancetype)init {
    return [self initWithSecretStore:[czzSubscriptionKeychainSecretStore sharedStore]
                        userDefaults:[NSUserDefaults standardUserDefaults]];
}

- (instancetype)initWithSecretStore:(id<czzSubscriptionSecretStoring>)secretStore
                       userDefaults:(NSUserDefaults *)userDefaults {
    self = [super init];
    if (self) {
        self.secretStore = secretStore ?: [czzSubscriptionKeychainSecretStore sharedStore];
        self.userDefaults = userDefaults ?: [NSUserDefaults standardUserDefaults];
        self.refreshCacheByUUID = [NSMutableDictionary new];
        self.probeCache = [NSMutableDictionary new];
        self.unsubscribedDuringRefresh = [NSMutableSet new];
        [self loadState];
    }
    return self;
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
            NSString *serverMessage = [czzAPIClient bareStringErrorFromJSONObject:json];
            *error = validationError ?: [NSError errorWithDomain:czzAPIErrorDomain
                                                            code:czzAPIErrorCodeInvalidJSON
                                                        userInfo:@{NSLocalizedDescriptionKey: serverMessage ?: @"订阅列表格式错误"}];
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
            record.baselinePending = YES;
        }
        record.fid = feedThread.fid > 0 ? feedThread.fid : record.fid;
        if (feedThread.title.length) record.title = feedThread.title;
        if (feedThread.content.string.length) record.contentSummary = feedThread.contentSummary;
        if (feedThread.UID.length) record.authorUID = feedThread.UID;
        record.lastUpdatedAt = now;
        NSNumber *probe = replyCounts[key];
        if (probe) {
            record.knownReplyCount = probe.integerValue;
            if (record.baselinePending) {
                // A thread imported from another device has no local read
                // baseline yet. The first authoritative probe seeds it so
                // historical replies are not all reported as unread.
                record.lastSeenReplyCount = MAX(0, probe.integerValue);
                record.baselinePending = NO;
            }
        } else if (isNew && feedThread.responseCount > 0) {
            record.knownReplyCount = feedThread.responseCount;
        }
        record.unreadCount = [self unreadCountForReplyCount:record.knownReplyCount
                                                   lastSeen:record.lastSeenReplyCount];
        merged[key] = record;

        feedThread.fid = record.fid;
        feedThread.responseCount = record.knownReplyCount;
        feedThread.unreadCount = record.unreadCount;
        feedThread.updateDateTime = record.lastUpdatedAt;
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

#pragma mark - Persistence

- (NSString *)newProfileKey {
    return [@"pk_" stringByAppendingString:[czzSubscriptionManager generatedUUIDString]];
}

- (czzSubscriptionProfile *)profileForKey:(NSString *)profileKey {
    if (!profileKey.length) {
        return nil;
    }
    for (czzSubscriptionProfile *profile in self.mutableProfiles) {
        if ([profile.profileKey isEqualToString:profileKey]) {
            return profile;
        }
    }
    return nil;
}

- (czzSubscriptionProfile *)profileForUUID:(NSString *)uuid {
    if (!uuid.length) {
        return nil;
    }
    for (czzSubscriptionProfile *profile in self.mutableProfiles) {
        if ([profile.uuid isEqualToString:uuid]) {
            return profile;
        }
    }
    return nil;
}

- (NSString *)activeUUID {
    czzSubscriptionProfile *profile = [self profileForKey:self.activeProfileKey];
    return profile.uuid.length ? profile.uuid : nil;
}

- (NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *)recordsForProfileKey:(NSString *)profileKey {
    if (!profileKey.length) {
        return [NSMutableDictionary new];
    }
    NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *records = self.recordsByProfileKey[profileKey];
    if (!records) {
        records = [NSMutableDictionary new];
        self.recordsByProfileKey[profileKey] = records;
    }
    return records;
}

- (NSDictionary<NSNumber *, czzSubscriptionRecord *> *)recordsFromStoredDictionary:(id)storedRecords {
    NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *records = [NSMutableDictionary new];
    if ([storedRecords isKindOfClass:[NSDictionary class]]) {
        for (NSString *key in (NSDictionary *)storedRecords) {
            NSDictionary *dict = ((NSDictionary *)storedRecords)[key];
            if ([dict isKindOfClass:[NSDictionary class]]) {
                czzSubscriptionRecord *record = [[czzSubscriptionRecord alloc] initWithDictionary:dict];
                if (record.threadID > 0) {
                    records[@(record.threadID)] = record;
                }
            }
        }
    }
    return records;
}

- (void)loadLegacyState:(NSDictionary *)state {
    NSMutableDictionary<NSString *, NSString *> *uuidToKey = [NSMutableDictionary new];
    NSMutableSet<NSString *> *usedKeys = [NSMutableSet new];
    id storedProfiles = state[@"profiles"];
    NSArray *profileArray = [storedProfiles isKindOfClass:[NSArray class]] ? storedProfiles : @[];
    for (NSDictionary *profileDict in profileArray) {
        if (![profileDict isKindOfClass:[NSDictionary class]]) {
            continue;
        }
        czzSubscriptionProfile *profile = [[czzSubscriptionProfile alloc] initWithDictionary:profileDict];
        if (!profile.uuid.length) {
            continue;
        }
        if (!profile.profileKey.length || [usedKeys containsObject:profile.profileKey]) {
            profile.profileKey = [self newProfileKey];
        }
        [usedKeys addObject:profile.profileKey];
        uuidToKey[profile.uuid] = profile.profileKey;
        [self.mutableProfiles addObject:profile];
    }
    id rawLegacyActiveUUID = state[@"activeUUID"];
    NSString *legacyActiveUUID = [rawLegacyActiveUUID isKindOfClass:[NSString class]] ? [rawLegacyActiveUUID copy] : nil;
    if (legacyActiveUUID.length) {
        if (!uuidToKey[legacyActiveUUID]) {
            czzSubscriptionProfile *profile = [czzSubscriptionProfile new];
            profile.uuid = legacyActiveUUID;
            profile.profileKey = [self newProfileKey];
            profile.name = [NSString stringWithFormat:@"订阅 %lu", (unsigned long)(self.mutableProfiles.count + 1)];
            profile.createdAt = [NSDate date];
            uuidToKey[legacyActiveUUID] = profile.profileKey;
            [self.mutableProfiles addObject:profile];
        }
        self.activeProfileKey = uuidToKey[legacyActiveUUID];
    }
    NSDictionary *recordsStore = state[@"recordsByUUID"];
    if ([recordsStore isKindOfClass:[NSDictionary class]]) {
        for (NSString *uuid in recordsStore) {
            NSString *profileKey = uuidToKey[uuid];
            if (!profileKey) {
                czzSubscriptionProfile *profile = [czzSubscriptionProfile new];
                profile.uuid = uuid;
                profile.profileKey = [self newProfileKey];
                profile.name = [NSString stringWithFormat:@"订阅 %lu", (unsigned long)(self.mutableProfiles.count + 1)];
                profile.createdAt = [NSDate date];
                uuidToKey[uuid] = profile.profileKey;
                [self.mutableProfiles addObject:profile];
                profileKey = profile.profileKey;
            }
            self.recordsByProfileKey[profileKey] = [[self recordsFromStoredDictionary:recordsStore[uuid]] mutableCopy];
        }
    }
}

- (void)loadV2State:(NSDictionary *)state secrets:(NSDictionary<NSString *, NSString *> *)secrets {
    id storedProfiles = state[@"profiles"];
    NSArray *profileArray = [storedProfiles isKindOfClass:[NSArray class]] ? storedProfiles : @[];
    for (NSDictionary *profileDict in profileArray) {
        if (![profileDict isKindOfClass:[NSDictionary class]]) {
            continue;
        }
        NSString *profileKey = [profileDict[@"profileKey"] isKindOfClass:[NSString class]] ? profileDict[@"profileKey"] : nil;
        if (!profileKey.length) {
            continue;
        }
        czzSubscriptionProfile *profile = [czzSubscriptionProfile new];
        profile.profileKey = profileKey;
        profile.uuid = secrets[profileKey] ?: @"";
        profile.name = [profileDict[@"name"] isKindOfClass:[NSString class]] ? profileDict[@"name"] : @"";
        NSTimeInterval created = [profileDict[@"createdAt"] doubleValue];
        profile.createdAt = created > 0 ? [NSDate dateWithTimeIntervalSince1970:created] : [NSDate date];
        [self.mutableProfiles addObject:profile];
    }
    id rawActiveKey = state[@"activeProfileKey"];
    NSString *activeKey = [rawActiveKey isKindOfClass:[NSString class]] ? [rawActiveKey copy] : nil;
    if (activeKey.length && [self profileForKey:activeKey]) {
        self.activeProfileKey = activeKey;
    }
    NSDictionary *recordsStore = state[@"recordsByProfileKey"];
    if ([recordsStore isKindOfClass:[NSDictionary class]]) {
        for (NSString *profileKey in recordsStore) {
            self.recordsByProfileKey[profileKey] = [[self recordsFromStoredDictionary:recordsStore[profileKey]] mutableCopy];
        }
    }
}

- (NSDictionary *)legacyStateDictionary {
    NSMutableArray *profiles = [NSMutableArray new];
    for (czzSubscriptionProfile *profile in self.mutableProfiles) {
        [profiles addObject:[profile dictionaryRepresentation]];
    }
    NSMutableDictionary *recordsStore = [NSMutableDictionary new];
    for (NSString *profileKey in self.recordsByProfileKey) {
        czzSubscriptionProfile *profile = [self profileForKey:profileKey];
        if (!profile.uuid.length) {
            continue;
        }
        NSMutableDictionary *stored = [NSMutableDictionary new];
        NSDictionary<NSNumber *, czzSubscriptionRecord *> *records = self.recordsByProfileKey[profileKey];
        for (NSNumber *key in records) {
            stored[key.stringValue] = [records[key] dictionaryRepresentation];
        }
        recordsStore[profile.uuid] = stored;
    }
    return @{
        @"activeUUID": [self activeUUID] ?: @"",
        @"profiles": profiles,
        @"recordsByUUID": recordsStore
    };
}

- (void)persistV2StateAndRemoveLegacy {
    NSMutableArray *profiles = [NSMutableArray new];
    NSMutableDictionary<NSString *, NSString *> *secrets = [NSMutableDictionary new];
    for (czzSubscriptionProfile *profile in self.mutableProfiles) {
        if (!profile.profileKey.length) {
            profile.profileKey = [self newProfileKey];
        }
        [profiles addObject:@{
            @"profileKey": profile.profileKey,
            @"name": profile.name ?: @"",
            @"createdAt": @(profile.createdAt.timeIntervalSince1970)
        }];
        if (profile.uuid.length) {
            secrets[profile.profileKey] = profile.uuid;
        }
    }
    NSMutableDictionary *recordsStore = [NSMutableDictionary new];
    for (NSString *profileKey in self.recordsByProfileKey) {
        NSMutableDictionary *stored = [NSMutableDictionary new];
        NSDictionary<NSNumber *, czzSubscriptionRecord *> *records = self.recordsByProfileKey[profileKey];
        for (NSNumber *key in records) {
            stored[key.stringValue] = [records[key] dictionaryRepresentation];
        }
        recordsStore[profileKey] = stored;
    }
    NSDictionary *state = @{
        @"activeProfileKey": self.activeProfileKey ?: @"",
        @"profiles": profiles,
        @"recordsByProfileKey": recordsStore
    };
    [self.userDefaults setObject:state forKey:kSubscriptionStateV2Key];
    [self.userDefaults removeObjectForKey:kSubscriptionStateKey];
    [self.userDefaults synchronize];
    self.secretsUnavailable = NO;
}

- (BOOL)migrateSecretsToKeychainWithError:(NSError **)error {
    NSMutableDictionary<NSString *, NSString *> *secrets = [NSMutableDictionary new];
    for (czzSubscriptionProfile *profile in self.mutableProfiles) {
        if (!profile.profileKey.length) {
            profile.profileKey = [self newProfileKey];
        }
        if (profile.uuid.length) {
            secrets[profile.profileKey] = profile.uuid;
        }
    }
    if (![self.secretStore saveSecrets:secrets error:error]) {
        return NO;
    }
    [self persistV2StateAndRemoveLegacy];
    return YES;
}

- (void)loadState {
    [self.refreshCacheByUUID removeAllObjects];
    [self.probeCache removeAllObjects];
    [self.unsubscribedDuringRefresh removeAllObjects];
    self.mutableProfiles = [NSMutableArray new];
    self.recordsByProfileKey = [NSMutableDictionary new];
    self.activeProfileKey = nil;
    self.secretsUnavailable = NO;

    NSDictionary *legacy = [self.userDefaults dictionaryForKey:kSubscriptionStateKey];
    if ([legacy isKindOfClass:[NSDictionary class]]) {
        [self loadLegacyState:legacy];
        if (!self.mutableProfiles.count) {
            NSString *uuid = [czzSubscriptionManager generatedUUIDString];
            czzSubscriptionProfile *profile = [czzSubscriptionProfile new];
            profile.uuid = uuid;
            profile.profileKey = [self newProfileKey];
            profile.name = @"订阅 1";
            profile.createdAt = [NSDate date];
            [self.mutableProfiles addObject:profile];
        }
        [self ensureProfileForActiveUUID];
        NSError *migrationError = nil;
        if (![self migrateSecretsToKeychainWithError:&migrationError]) {
            // Keep the legacy plaintext state until a Keychain write succeeds;
            // losing the UUIDs would orphan the subscription lists.
            DDLogDebug(@"Subscription Keychain migration deferred: %@", migrationError);
        }
        return;
    }

    NSError *secretError = nil;
    NSDictionary<NSString *, NSString *> *secrets = [self.secretStore loadSecretsWithError:&secretError];
    if (secretError) {
        self.secretsUnavailable = YES;
        DDLogDebug(@"Unable to read subscription secrets: %@", secretError);
    }
    NSDictionary *state = [self.userDefaults dictionaryForKey:kSubscriptionStateV2Key];
    if ([state isKindOfClass:[NSDictionary class]]) {
        [self loadV2State:state secrets:secrets ?: @{}];
    }
    if (!self.mutableProfiles.count) {
        self.activeProfileKey = nil;
        NSString *uuid = [czzSubscriptionManager generatedUUIDString];
        czzSubscriptionProfile *profile = [czzSubscriptionProfile new];
        profile.uuid = uuid;
        profile.profileKey = [self newProfileKey];
        profile.name = @"订阅 1";
        profile.createdAt = [NSDate date];
        [self.mutableProfiles addObject:profile];
        self.activeProfileKey = profile.profileKey;
        [self saveState];
        return;
    }
    [self ensureProfileForActiveUUID];
}

- (void)ensureProfileForActiveUUID {
    if (self.activeProfileKey.length && [self profileForKey:self.activeProfileKey]) {
        return;
    }
    czzSubscriptionProfile *first = self.mutableProfiles.firstObject;
    if (first) {
        self.activeProfileKey = first.profileKey;
        return;
    }
}

- (void)saveState {
    NSUInteger profileCountWithUUID = 0;
    NSMutableDictionary<NSString *, NSString *> *secrets = [NSMutableDictionary new];
    for (czzSubscriptionProfile *profile in self.mutableProfiles) {
        if (!profile.profileKey.length) {
            profile.profileKey = [self newProfileKey];
        }
        if (profile.uuid.length) {
            profileCountWithUUID += 1;
            secrets[profile.profileKey] = profile.uuid;
        }
    }
    BOOL canWriteSecrets = self.mutableProfiles.count > 0 && profileCountWithUUID == self.mutableProfiles.count;
    if (canWriteSecrets) {
        NSError *secretError = nil;
        if ([self.secretStore saveSecrets:secrets error:&secretError]) {
            [self persistV2StateAndRemoveLegacy];
        } else {
            // Keychain write failed. Keep a complete legacy copy in defaults so
            // the user's subscriptions are never lost; a later load retries.
            DDLogDebug(@"Saving subscription secrets failed: %@", secretError);
            NSDictionary *legacyState = [self legacyStateDictionary];
            [self.userDefaults setObject:legacyState forKey:kSubscriptionStateKey];
            [self.userDefaults removeObjectForKey:kSubscriptionStateV2Key];
            [self.userDefaults synchronize];
        }
    } else {
        // Secrets could not be read (for example while the device is locked).
        // Persist only non-secret metadata/records and leave the Keychain alone.
        NSMutableArray *profiles = [NSMutableArray new];
        for (czzSubscriptionProfile *profile in self.mutableProfiles) {
            [profiles addObject:@{
                @"profileKey": profile.profileKey,
                @"name": profile.name ?: @"",
                @"createdAt": @(profile.createdAt.timeIntervalSince1970)
            }];
        }
        NSMutableDictionary *recordsStore = [NSMutableDictionary new];
        for (NSString *profileKey in self.recordsByProfileKey) {
            NSMutableDictionary *stored = [NSMutableDictionary new];
            NSDictionary<NSNumber *, czzSubscriptionRecord *> *records = self.recordsByProfileKey[profileKey];
            for (NSNumber *key in records) {
                stored[key.stringValue] = [records[key] dictionaryRepresentation];
            }
            recordsStore[profileKey] = stored;
        }
        NSDictionary *state = @{
            @"activeProfileKey": self.activeProfileKey ?: @"",
            @"profiles": profiles,
            @"recordsByProfileKey": recordsStore
        };
        [self.userDefaults setObject:state forKey:kSubscriptionStateV2Key];
        [self.userDefaults synchronize];
    }
    NSString *activeUUID = [self activeUUID];
    if (activeUUID) {
        [self.refreshCacheByUUID removeObjectForKey:activeUUID];
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:kSubscriptionStateDidChangeNotification object:self];
}

- (NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *)activeRecords {
    if (!self.activeProfileKey.length) {
        return [NSMutableDictionary new];
    }
    return [self recordsForProfileKey:self.activeProfileKey];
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
    [self cancelSubscriptionRefresh];
    [self.refreshCacheByUUID removeAllObjects];
    [self.probeCache removeAllObjects];
    czzSubscriptionProfile *profile = [self profileForUUID:uuid];
    if (!profile) {
        profile = [czzSubscriptionProfile new];
        profile.uuid = uuid;
        profile.profileKey = [self newProfileKey];
        profile.name = [NSString stringWithFormat:@"订阅 %lu", (unsigned long)(self.mutableProfiles.count + 1)];
        profile.createdAt = [NSDate date];
        [self.mutableProfiles addObject:profile];
    }
    self.activeProfileKey = profile.profileKey;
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
    if (![self.activeUUID isEqualToString:uuid]) {
        [self cancelSubscriptionRefresh];
        [self.refreshCacheByUUID removeAllObjects];
        [self.probeCache removeAllObjects];
    }
    for (czzSubscriptionProfile *existing in self.mutableProfiles) {
        if ([existing.uuid isEqualToString:uuid]) {
            if (name.length) existing.name = name;
            self.activeProfileKey = existing.profileKey;
            [self saveState];
            return existing;
        }
    }
    czzSubscriptionProfile *profile = [czzSubscriptionProfile new];
    profile.uuid = uuid;
    profile.profileKey = [self newProfileKey];
    profile.name = name.length ? name : [NSString stringWithFormat:@"订阅 %lu", (unsigned long)(self.mutableProfiles.count + 1)];
    profile.createdAt = [NSDate date];
    [self.mutableProfiles addObject:profile];
    self.activeProfileKey = profile.profileKey;
    [self saveState];
    return profile;
}

- (BOOL)selectProfileWithUUID:(NSString *)uuidString {
    for (czzSubscriptionProfile *profile in self.mutableProfiles) {
        if ([profile.uuid isEqualToString:uuidString]) {
            if (![self.activeUUID isEqualToString:profile.uuid]) {
                [self cancelSubscriptionRefresh];
                [self.refreshCacheByUUID removeAllObjects];
                [self.probeCache removeAllObjects];
            }
            self.activeProfileKey = profile.profileKey;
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
    NSString *removedProfileKey = self.mutableProfiles[indexes.firstIndex].profileKey;
    BOOL removedActive = [removedProfileKey isEqualToString:self.activeProfileKey];
    [self.mutableProfiles removeObjectsAtIndexes:indexes];
    if (removedProfileKey.length) {
        [self.recordsByProfileKey removeObjectForKey:removedProfileKey];
    }
    if (removedActive) {
        [self cancelSubscriptionRefresh];
        [self.refreshCacheByUUID removeAllObjects];
        [self.probeCache removeAllObjects];
        self.activeProfileKey = self.mutableProfiles.firstObject.profileKey;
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
    [self recordReadProgressForThread:thread
                            replyCount:replyCount
                           seenThrough:replyCount
                            markAllRead:YES];
}

- (void)recordReadProgressForThread:(czzThread *)thread
                         replyCount:(NSInteger)replyCount
                        seenThrough:(NSInteger)seenThrough
                         markAllRead:(BOOL)markAllRead {
    if (thread.ID <= 0 || ![self isSubscribedToThreadID:thread.ID]) {
        return;
    }
    czzSubscriptionRecord *record = [self activeRecords][@(thread.ID)];
    NSInteger normalizedReplyCount = MAX(0, replyCount);
    record.knownReplyCount = MAX(record.knownReplyCount, normalizedReplyCount);
    record.baselinePending = NO;
    if (markAllRead) {
        record.lastSeenReplyCount = MAX(record.knownReplyCount, normalizedReplyCount);
        record.unreadCount = 0;
    } else {
        NSInteger progress = MIN(record.knownReplyCount, MAX(0, seenThrough));
        record.lastSeenReplyCount = MIN(record.knownReplyCount,
                                        MAX(record.lastSeenReplyCount, progress));
        record.unreadCount = [czzSubscriptionManager unreadCountForReplyCount:record.knownReplyCount
                                                                     lastSeen:record.lastSeenReplyCount];
    }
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
        thread.updateDateTime = record.lastUpdatedAt;
        [threads addObject:thread];
    }
    [threads sortUsingComparator:^NSComparisonResult(czzThread *a, czzThread *b) {
        return [@(b.ID) compare:@(a.ID)];
    }];
    return threads;
}

#pragma mark - Backup secrets

- (NSDictionary<NSString *, NSString *> *)exportBackupSecrets {
    NSMutableDictionary<NSString *, NSString *> *secrets = [NSMutableDictionary new];
    for (czzSubscriptionProfile *profile in self.mutableProfiles) {
        if (profile.profileKey.length && profile.uuid.length) {
            secrets[profile.profileKey] = profile.uuid;
        }
    }
    return secrets.copy;
}

- (BOOL)importBackupSecrets:(NSDictionary<NSString *, NSString *> *)secrets error:(NSError **)error {
    NSMutableDictionary<NSString *, NSString *> *clean = [NSMutableDictionary new];
    for (id key in secrets) {
        id value = secrets[key];
        if ([key isKindOfClass:[NSString class]] && [value isKindOfClass:[NSString class]] &&
            [(NSString *)key length] && [(NSString *)value length]) {
            clean[key] = value;
        }
    }
    if (![self.secretStore saveSecrets:clean error:error]) {
        return NO;
    }
    self.secretsUnavailable = NO;
    return YES;
}

#pragma mark - Network

+ (NSURL *)feedURLForUUID:(NSString *)uuid page:(NSInteger)page backup:(BOOL)backup {
    NSString *primary = settingCentre.activeHost.length ? settingCentre.activeHost : settingCentre.ac_isle_host;
    NSString *base = nil;
    if (backup && [czzAPIClient isXIslandHost:[NSURL URLWithString:primary].host]) {
        base = [czzAPIClient sharedClient].cachedBackupHosts.firstObject;
    }
    if (!base.length) {
        base = primary;
    }
    if (!base.length) {
        base = @"https://www.nmbxd1.com";
    }
    return [czzAPIClient URLForAPIPath:@"/Api/feed"
                                 query:@{@"uuid": uuid ?: @"", @"page": @(MAX(1, page))}
                               baseURL:base
                                backup:backup];
}

- (void)cancelSubscriptionRefresh {
    self.refreshGeneration += 1;
    CZSubscriptionRefreshOperation *op = self.activeRefresh;
    if (op) {
        [self cancelRefreshOperation:op];
    }
    [self.unsubscribedDuringRefresh removeAllObjects];
}

- (void)reload {
    [self cancelSubscriptionRefresh];
    [self.refreshCacheByUUID removeAllObjects];
    [self.probeCache removeAllObjects];
    [self loadState];
    [[NSNotificationCenter defaultCenter] postNotificationName:kSubscriptionStateDidChangeNotification object:self];
}

- (BOOL)isOperationCurrent:(CZSubscriptionRefreshOperation *)op {
    return op &&
        !op.finished &&
        !op.cancelled &&
        self.activeRefresh == op &&
        op.generation == self.refreshGeneration &&
        [op.uuid isEqualToString:self.activeUUID];
}

- (void)cancelRefreshOperation:(CZSubscriptionRefreshOperation *)op {
    if (!op || op.finished) {
        return;
    }
    op.cancelled = YES;
    op.finished = YES;
    NSArray<NSURLSessionDataTask *> *tasks = [op.tasks copy];
    [op.tasks removeAllObjects];
    if (self.activeRefresh == op) {
        self.activeRefresh = nil;
    }
    void (^completion)(NSArray<czzThread *> *, NSError *) = op.completion;
    op.completion = nil;
    for (NSURLSessionDataTask *task in tasks) {
        [task cancel];
    }
    if (completion) {
        NSError *error = CZSubscriptionCancelledError();
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(nil, error);
        });
    }
}

- (void)completeRefreshOperation:(CZSubscriptionRefreshOperation *)op
                         threads:(NSArray<czzThread *> *)threads
                           error:(NSError *)error {
    if (!op || op.finished) {
        return;
    }
    op.finished = YES;
    [op.tasks removeAllObjects];
    if (self.activeRefresh == op) {
        self.activeRefresh = nil;
    }
    void (^completion)(NSArray<czzThread *> *, NSError *) = op.completion;
    op.completion = nil;
    if (!completion) {
        return;
    }
    if ([NSThread isMainThread]) {
        completion(threads, error);
    } else {
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(threads, error);
        });
    }
}

- (void)refreshSubscriptionsWithCompletion:(void (^)(NSArray<czzThread *> *, NSError *))completion {
    [self refreshSubscriptionsWithCompletion:completion forceRefresh:NO];
}

- (void)refreshSubscriptionsWithCompletion:(void (^)(NSArray<czzThread *> *, NSError *))completion
                              forceRefresh:(BOOL)forceRefresh {
    NSString *uuid = self.activeUUID;
    if (!uuid.length) {
        if (completion) {
            NSError *error = [NSError errorWithDomain:czzAPIErrorDomain
                                                 code:czzAPIErrorCodeInvalidJSON
                                             userInfo:@{NSLocalizedDescriptionKey: @"订阅 UUID 无效"}];
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(nil, error);
            });
        }
        return;
    }
    if (!forceRefresh) {
        CZSubscriptionRefreshCache *cache = self.refreshCacheByUUID[uuid];
        if (cache && [[NSDate date] timeIntervalSinceDate:cache.timestamp] < kSubscriptionRefreshCacheTTL) {
            NSArray<czzThread *> *cachedThreads = [cache.threads copy] ?: @[];
            if (completion) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    completion(cachedThreads, nil);
                });
            }
            return;
        }
    }

    // Starting a new refresh cancels any previous one and invalidates its
    // callbacks so they cannot mutate newer state.
    [self cancelSubscriptionRefresh];
    [self.refreshCacheByUUID removeObjectForKey:uuid];
    self.refreshGeneration += 1;
    CZSubscriptionRefreshOperation *op = [CZSubscriptionRefreshOperation new];
    op.generation = self.refreshGeneration;
    op.uuid = uuid;
    op.forceRefresh = forceRefresh;
    op.completion = completion;
    self.activeRefresh = op;
    [self.unsubscribedDuringRefresh removeAllObjects];
    [self fetchFeedPage:1 forOperation:op];
}

- (void)fetchFeedPage:(NSInteger)page forOperation:(CZSubscriptionRefreshOperation *)op {
    if (![self isOperationCurrent:op]) {
        return;
    }
    if (page > kSubscriptionMaxFeedPages) {
        [self startProbesForOperation:op];
        return;
    }
    __weak typeof(self) weakSelf = self;
    NSURLSessionDataTask *task = [[czzAPIClient sharedClient] GETJSONPath:@"/Api/feed"
                                                                     query:@{@"uuid": op.uuid ?: @"", @"page": @(page)}
                                                         allowBackupRetry:YES
                                                                completion:^(id jsonObject, NSError *error) {
        czzSubscriptionManager *strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        [strongSelf handleFeedPage:page jsonObject:jsonObject error:error operation:op];
    }];
    if (task) {
        [op.tasks addObject:task];
    }
}

- (void)handleFeedPage:(NSInteger)page
            jsonObject:(id)jsonObject
                 error:(NSError *)error
             operation:(CZSubscriptionRefreshOperation *)op {
    if (![self isOperationCurrent:op]) {
        return;
    }
    if (error || ![jsonObject isKindOfClass:[NSArray class]]) {
        NSError *resultError = error ?: [NSError errorWithDomain:czzAPIErrorDomain
                                                            code:czzAPIErrorCodeInvalidJSON
                                                        userInfo:@{NSLocalizedDescriptionKey: @"订阅列表格式错误"}];
        [self completeRefreshOperation:op threads:nil error:resultError];
        return;
    }
    NSMutableArray<czzThread *> *pageThreads = [NSMutableArray new];
    for (NSDictionary *entry in (NSArray *)jsonObject) {
        if (![entry isKindOfClass:[NSDictionary class]]) {
            continue;
        }
        czzThread *thread = [[czzThread alloc] initWithJSONDictionary:entry];
        if (thread && thread.ID > 0) {
            [pageThreads addObject:thread];
        }
    }
    if (!pageThreads.count) {
        [self startProbesForOperation:op];
        return;
    }
    // Stop if the server repeats a page instead of advancing (broken paging
    // would otherwise loop forever even with a page cap).
    NSMutableArray<NSNumber *> *threadIDs = [NSMutableArray new];
    for (czzThread *thread in pageThreads) {
        [threadIDs addObject:@(thread.ID)];
    }
    NSArray<NSNumber *> *sortedIDs = [threadIDs sortedArrayUsingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) {
        return [a compare:b];
    }];
    NSString *signature = [sortedIDs componentsJoinedByString:@","];
    if ([op.seenPageSignatures containsObject:signature]) {
        [self startProbesForOperation:op];
        return;
    }
    [op.seenPageSignatures addObject:signature];
    BOOL addedAny = NO;
    for (czzThread *thread in pageThreads) {
        NSNumber *key = @(thread.ID);
        if (![op.seenThreadIDs containsObject:key]) {
            [op.seenThreadIDs addObject:key];
            [op.feedThreads addObject:thread];
            addedAny = YES;
        }
    }
    if (!addedAny) {
        [self startProbesForOperation:op];
        return;
    }
    [self fetchFeedPage:page + 1 forOperation:op];
}

- (void)startProbesForOperation:(CZSubscriptionRefreshOperation *)op {
    if (![self isOperationCurrent:op]) {
        return;
    }
    [op.pendingProbes removeAllObjects];
    [op.replyCounts removeAllObjects];
    op.activeProbes = 0;
    NSDate *now = [NSDate date];
    for (czzThread *thread in op.feedThreads) {
        NSNumber *key = @(thread.ID);
        if ([self.unsubscribedDuringRefresh containsObject:key]) {
            continue;
        }
        CZSubscriptionProbeCacheEntry *cached = self.probeCache[key];
        if (!op.forceRefresh && cached && [now timeIntervalSinceDate:cached.timestamp] < kSubscriptionProbeCacheTTL) {
            op.replyCounts[key] = @(cached.replyCount);
        } else {
            [op.pendingProbes addObject:thread];
        }
    }
    if (!op.pendingProbes.count) {
        [self finishWithMergedResultsForOperation:op];
        return;
    }
    [self startNextProbeBatchForOperation:op];
}

- (void)startNextProbeBatchForOperation:(CZSubscriptionRefreshOperation *)op {
    if (![self isOperationCurrent:op]) {
        return;
    }
    while (op.activeProbes < kSubscriptionMaxConcurrentProbes && op.pendingProbes.count > 0) {
        czzThread *thread = op.pendingProbes.firstObject;
        [op.pendingProbes removeObjectAtIndex:0];
        NSNumber *key = @(thread.ID);
        if ([self.unsubscribedDuringRefresh containsObject:key]) {
            continue;
        }
        op.activeProbes += 1;
        __weak typeof(self) weakSelf = self;
        NSURLSessionDataTask *task = [[czzAPIClient sharedClient] GETJSONPath:@"/Api/thread"
                                                                         query:@{@"id": @(thread.ID), @"page": @999999}
                                                             allowBackupRetry:YES
                                                                    completion:^(id probe, NSError *probeError) {
            czzSubscriptionManager *strongSelf = weakSelf;
            if (!strongSelf) {
                return;
            }
            [strongSelf handleProbeResult:probe error:probeError threadID:thread.ID operation:op];
        }];
        if (task) {
            [op.tasks addObject:task];
        }
    }
    if (op.activeProbes == 0 && op.pendingProbes.count == 0) {
        [self finishWithMergedResultsForOperation:op];
    }
}

- (void)handleProbeResult:(id)probe
                    error:(NSError *)probeError
                 threadID:(NSInteger)threadID
                operation:(CZSubscriptionRefreshOperation *)op {
    if (![self isOperationCurrent:op]) {
        return;
    }
    op.activeProbes = MAX(0, op.activeProbes - 1);
    NSNumber *key = @(threadID);
    if (![self.unsubscribedDuringRefresh containsObject:key] &&
        !probeError &&
        [probe isKindOfClass:[NSDictionary class]]) {
        id count = ((NSDictionary *)probe)[@"ReplyCount"];
        if ([count respondsToSelector:@selector(integerValue)]) {
            NSInteger replyCount = [count integerValue];
            op.replyCounts[key] = @(replyCount);
            CZSubscriptionProbeCacheEntry *entry = [CZSubscriptionProbeCacheEntry new];
            entry.timestamp = [NSDate date];
            entry.replyCount = replyCount;
            self.probeCache[key] = entry;
        }
    }
    if (op.pendingProbes.count) {
        [self startNextProbeBatchForOperation:op];
    } else if (op.activeProbes == 0) {
        [self finishWithMergedResultsForOperation:op];
    }
}

- (void)finishWithMergedResultsForOperation:(CZSubscriptionRefreshOperation *)op {
    if (![self isOperationCurrent:op]) {
        return;
    }
    NSMutableArray<czzThread *> *feedThreads = [NSMutableArray new];
    for (czzThread *thread in op.feedThreads) {
        if (![self.unsubscribedDuringRefresh containsObject:@(thread.ID)]) {
            [feedThreads addObject:thread];
        }
    }
    NSMutableDictionary<NSNumber *, NSNumber *> *replyCounts = [op.replyCounts mutableCopy];
    for (NSNumber *key in self.unsubscribedDuringRefresh) {
        [replyCounts removeObjectForKey:key];
    }
    NSDictionary<NSNumber *, czzSubscriptionRecord *> *updated = nil;
    NSArray<czzThread *> *threads = [czzSubscriptionManager mergeFeedThreads:feedThreads
                                                                  replyCounts:replyCounts
                                                                      records:[self activeRecords]
                                                               updatedRecords:&updated];
    if (updated) {
        NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *filtered = [updated mutableCopy];
        NSMutableDictionary<NSNumber *, czzSubscriptionRecord *> *active = [self activeRecords];
        for (NSNumber *key in self.unsubscribedDuringRefresh) {
            [filtered removeObjectForKey:key];
            [active removeObjectForKey:key];
        }
        [active addEntriesFromDictionary:filtered];
        [self saveState];
    }
    CZSubscriptionRefreshCache *cache = [CZSubscriptionRefreshCache new];
    cache.timestamp = [NSDate date];
    cache.threads = [threads copy] ?: @[];
    self.refreshCacheByUUID[op.uuid] = cache;
    [self.unsubscribedDuringRefresh removeAllObjects];
    [self completeRefreshOperation:op threads:threads error:nil];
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
            [self.unsubscribedDuringRefresh removeObject:@(thread.ID)];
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
    BOOL trackTombstone = (self.activeRefresh != nil && [uuid isEqualToString:self.activeUUID]);
    if (trackTombstone) {
        [self.unsubscribedDuringRefresh addObject:@(threadID)];
    }
    [[czzAPIClient sharedClient] GETJSONPath:@"/Api/delFeed"
                                       query:@{@"uuid": uuid, @"tid": @(threadID)}
                           allowBackupRetry:YES
                                  completion:^(id jsonObject, NSError *error) {
        if (error || ![jsonObject isKindOfClass:[NSString class]]) {
            if (trackTombstone) {
                [self.unsubscribedDuringRefresh removeObject:@(threadID)];
            }
            if (completion) {
                completion(NO, error.localizedDescription ?: @"取消订阅失败");
            }
            return;
        }
        NSString *message = (NSString *)jsonObject;
        if (![message containsString:@"成功"]) {
            if (trackTombstone) {
                [self.unsubscribedDuringRefresh removeObject:@(threadID)];
            }
            if (completion) completion(NO, message);
            return;
        }
        if ([uuid isEqualToString:self.activeUUID]) {
            [self.unsubscribedDuringRefresh addObject:@(threadID)];
            [[self activeRecords] removeObjectForKey:@(threadID)];
            [self saveState];
        }
        if (completion) completion(YES, message);
    }];
}

@end
