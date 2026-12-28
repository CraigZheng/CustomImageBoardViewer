//
//  czzLocalDataBackup.m
//  CustomImageBoardViewer
//

#import "czzLocalDataBackup.h"
#import "czzMarkerManager.h"
#import "czzFavouriteManager.h"
#import "czzHistoryManager.h"
#import "czzSubscriptionManager.h"
#import "czzMyPostsManager.h"
#import "czzTimelineManager.h"
#import "czzSettingsCentre.h"

NSString * const czzLocalDataBackupVersion = @"1";

static NSArray<NSString *> *CZBackupDefaultsKeys(void) {
    return @[
        @"czzSubscriptionState.v1",
        @"czzSubscriptionState.v2",
        @"czzMyPosts.v1",
        @"czzSelectedTimelineID",
        @"czzCachedTimelines.v1",
        @"czzCachedTimelinesTimestamp",
        @"CIVFavoriteForumIDs",
        @"Key.drafts",
        @"Key.dates"
    ];
}

static id CZJSONSafeObject(id object) {
    if ([object isKindOfClass:[NSDate class]]) {
        return @{@"$date": @([(NSDate *)object timeIntervalSince1970])};
    }
    if ([object isKindOfClass:[NSData class]]) {
        return @{@"$data": [(NSData *)object base64EncodedStringWithOptions:0]};
    }
    if ([object isKindOfClass:[NSArray class]]) {
        NSMutableArray *converted = [NSMutableArray new];
        for (id item in (NSArray *)object) {
            id safe = CZJSONSafeObject(item);
            if (safe) [converted addObject:safe];
        }
        return converted;
    }
    if ([object isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *converted = [NSMutableDictionary new];
        [(NSDictionary *)object enumerateKeysAndObjectsUsingBlock:^(id key, id value, BOOL *stop) {
            NSString *stringKey = [key isKindOfClass:[NSString class]] ? key : [key description];
            id safe = CZJSONSafeObject(value);
            if (stringKey.length && safe) {
                converted[stringKey] = safe;
            }
        }];
        return converted;
    }
    if ([object isKindOfClass:[NSString class]] || [object isKindOfClass:[NSNumber class]] ||
        [object isKindOfClass:[NSNull class]]) {
        return object;
    }
    return nil;
}

static id CZRestoreSpecialObjects(id object) {
    if ([object isKindOfClass:[NSArray class]]) {
        NSMutableArray *restored = [NSMutableArray new];
        for (id item in (NSArray *)object) {
            id value = CZRestoreSpecialObjects(item);
            if (value) [restored addObject:value];
        }
        return restored;
    }
    if ([object isKindOfClass:[NSDictionary class]]) {
        NSDictionary *dict = (NSDictionary *)object;
        if (dict.count == 1 && [dict[@"$date"] isKindOfClass:[NSNumber class]]) {
            return [NSDate dateWithTimeIntervalSince1970:[dict[@"$date"] doubleValue]];
        }
        if (dict.count == 1 && [dict[@"$data"] isKindOfClass:[NSString class]]) {
            return [[NSData alloc] initWithBase64EncodedString:dict[@"$data"] options:0];
        }
        NSMutableDictionary *restored = [NSMutableDictionary new];
        [dict enumerateKeysAndObjectsUsingBlock:^(id key, id value, BOOL *stop) {
            id converted = CZRestoreSpecialObjects(value);
            if (converted) restored[key] = converted;
        }];
        return restored;
    }
    return object;
}

@implementation czzLocalDataBackup

+ (NSString *)backupSecurityWarning {
    return @"备份 JSON 包含订阅 UUID 密钥，可用来读取或修改你的订阅列表。请只保存在私密位置，不要公开分享或发送给他人。";
}

+ (NSData *)exportDataWithError:(NSError **)error {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSMutableDictionary *defaultsPayload = [NSMutableDictionary new];
    for (NSString *key in CZBackupDefaultsKeys()) {
        id value = [defaults objectForKey:key];
        if (value) {
            id safe = CZJSONSafeObject(value);
            if (safe) defaultsPayload[key] = safe;
        }
    }
    // Recorded reading positions (keys with the namespaced prefix).
    NSMutableDictionary *recordedPages = [NSMutableDictionary new];
    for (NSString *key in defaults.dictionaryRepresentation.allKeys) {
        if ([key hasPrefix:@"czzRecordedPageNumber."]) {
            id value = [defaults objectForKey:key];
            id safe = CZJSONSafeObject(value);
            if (safe) recordedPages[key] = safe;
        }
    }
    // Markers live both in memory/file archives and in defaults (colours/nicknames).
    czzMarkerManager *marker = [czzMarkerManager sharedInstance];
    NSMutableDictionary *markers = [NSMutableDictionary new];
    markers[@"blockedUIDs"] = marker.blockedUIDs.array ?: @[];
    markers[@"highlightedUIDs"] = marker.highlightedUIDs.array ?: @[];
    NSMutableDictionary *nicknames = [NSMutableDictionary new];
    NSMutableDictionary *colours = [NSMutableDictionary new];
    for (NSString *uid in marker.highlightedUIDs) {
        NSString *nickname = [marker nicknameForUID:uid];
        if (nickname.length) nicknames[uid] = nickname;
        NSData *colourData = [defaults dataForKey:uid];
        if (colourData) colours[uid] = [colourData base64EncodedStringWithOptions:0];
    }
    markers[@"nicknames"] = nicknames;
    markers[@"colours"] = colours;

    NSMutableDictionary *payload = [NSMutableDictionary new];
    payload[@"version"] = czzLocalDataBackupVersion;
    payload[@"exportedAt"] = @([[NSDate date] timeIntervalSince1970]);
    payload[@"defaults"] = defaultsPayload;
    payload[@"recordedPages"] = recordedPages;
    payload[@"markers"] = markers;

    // Subscription profile UUIDs live in the Keychain, not in the defaults
    // payload. Export them explicitly so another device can restore the same
    // subscription lists; the UI warns that this makes the backup secret.
    NSDictionary<NSString *, NSString *> *subscriptionSecrets =
        [[czzSubscriptionManager sharedManager] exportBackupSecrets];
    if (subscriptionSecrets.count) {
        payload[@"subscriptionSecrets"] = subscriptionSecrets;
    }

    // Favourites and history are NSCoding archives of czzThread sets.
    NSData *favourites = nil;
    @try {
        NSArray *favouriteArray = [czzFavouriteManager sharedInstance].favouriteThreads.array ?: @[];
        favourites = [NSKeyedArchiver archivedDataWithRootObject:favouriteArray];
    } @catch (NSException *exception) {
        DDLogDebug(@"backup favourites failed: %@", exception);
    }
    if (favourites) payload[@"favourites"] = [favourites base64EncodedStringWithOptions:0];

    NSMutableDictionary *history = [NSMutableDictionary new];
    czzHistoryManager *histManager = [czzHistoryManager sharedInstance];
    NSDictionary *historyLists = @{
        @"browser": (histManager.browserHistory ?: [NSOrderedSet orderedSet]),
        @"posted": (histManager.postedThreads ?: [NSOrderedSet orderedSet]),
        @"responded": (histManager.respondedThreads ?: [NSOrderedSet orderedSet])
    };
    for (NSString *name in historyLists) {
        @try {
            NSData *archived = [NSKeyedArchiver archivedDataWithRootObject:[(NSOrderedSet *)historyLists[name] array]];
            if (archived) history[name] = [archived base64EncodedStringWithOptions:0];
        } @catch (NSException *exception) {
            DDLogDebug(@"backup history %@ failed: %@", name, exception);
        }
    }
    payload[@"history"] = history;

    NSData *data = [NSJSONSerialization dataWithJSONObject:payload
                                                   options:NSJSONWritingPrettyPrinted
                                                     error:error];
    return data;
}

+ (NSString *)exportJSONStringWithError:(NSError **)error {
    NSData *data = [self exportDataWithError:error];
    if (!data) return nil;
    return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
}

+ (BOOL)importData:(NSData *)data error:(NSError **)error {
    if (!data.length) {
        if (error) *error = [NSError errorWithDomain:@"czzLocalDataBackup" code:1 userInfo:@{NSLocalizedDescriptionKey: @"备份数据为空"}];
        return NO;
    }
    id payload = [NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    if (![payload isKindOfClass:[NSDictionary class]]) {
        if (error && !*error) {
            *error = [NSError errorWithDomain:@"czzLocalDataBackup" code:2 userInfo:@{NSLocalizedDescriptionKey: @"备份格式无效"}];
        }
        return NO;
    }
    NSDictionary *dict = (NSDictionary *)payload;
    NSString *version = [dict[@"version"] description];
    if (version.length && ![version isEqualToString:czzLocalDataBackupVersion]) {
        if (error) *error = [NSError errorWithDomain:@"czzLocalDataBackup" code:3 userInfo:@{NSLocalizedDescriptionKey: @"备份版本不受支持"}];
        return NO;
    }
    NSDictionary *subscriptionSecrets = dict[@"subscriptionSecrets"];
    if (subscriptionSecrets && ![subscriptionSecrets isKindOfClass:[NSDictionary class]]) {
        if (error) *error = [NSError errorWithDomain:@"czzLocalDataBackup" code:4 userInfo:@{NSLocalizedDescriptionKey: @"订阅密钥格式无效"}];
        return NO;
    }
    for (id key in subscriptionSecrets) {
        id value = subscriptionSecrets[key];
        if (![key isKindOfClass:[NSString class]] || ![value isKindOfClass:[NSString class]]) {
            if (error) *error = [NSError errorWithDomain:@"czzLocalDataBackup" code:4 userInfo:@{NSLocalizedDescriptionKey: @"订阅密钥格式无效"}];
            return NO;
        }
    }
    if ([subscriptionSecrets isKindOfClass:[NSDictionary class]] && subscriptionSecrets.count) {
        NSError *secretError = nil;
        if (![[czzSubscriptionManager sharedManager] importBackupSecrets:subscriptionSecrets error:&secretError]) {
            if (error) {
                *error = secretError ?: [NSError errorWithDomain:@"czzLocalDataBackup"
                                                            code:5
                                                        userInfo:@{NSLocalizedDescriptionKey: @"无法保存备份中的订阅密钥"}];
            }
            return NO;
        }
    }
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSDictionary *defaultsPayload = dict[@"defaults"];
    if ([defaultsPayload isKindOfClass:[NSDictionary class]]) {
        BOOL replacesSubscriptionState = defaultsPayload[@"czzSubscriptionState.v1"] != nil ||
            defaultsPayload[@"czzSubscriptionState.v2"] != nil;
        if (replacesSubscriptionState) {
            // Do not let a stale v1 state outrank an imported v2 state (or
            // vice versa) on the reload below.
            [defaults removeObjectForKey:@"czzSubscriptionState.v1"];
            [defaults removeObjectForKey:@"czzSubscriptionState.v2"];
        }
        for (NSString *key in defaultsPayload) {
            if (![CZBackupDefaultsKeys() containsObject:key]) continue;
            id value = CZRestoreSpecialObjects(defaultsPayload[key]);
            if (value) {
                [defaults setObject:value forKey:key];
            }
        }
    }
    NSDictionary *recordedPages = dict[@"recordedPages"];
    if ([recordedPages isKindOfClass:[NSDictionary class]]) {
        for (NSString *key in recordedPages) {
            if (![key hasPrefix:@"czzRecordedPageNumber."]) continue;
            id value = CZRestoreSpecialObjects(recordedPages[key]);
            if (value) [defaults setObject:value forKey:key];
        }
    }
    NSDictionary *markers = dict[@"markers"];
    if ([markers isKindOfClass:[NSDictionary class]]) {
        czzMarkerManager *marker = [czzMarkerManager sharedInstance];
        marker.blockedUIDs = [NSMutableOrderedSet orderedSetWithArray:markers[@"blockedUIDs"] ?: @[]];
        marker.highlightedUIDs = [NSMutableOrderedSet orderedSetWithArray:markers[@"highlightedUIDs"] ?: @[]];
        NSDictionary *nicknames = markers[@"nicknames"];
        NSDictionary *colours = markers[@"colours"];
        for (NSString *uid in marker.highlightedUIDs) {
            if ([nicknames[uid] isKindOfClass:[NSString class]]) {
                [marker highlightUID:uid withNickname:nicknames[uid]];
            }
            if ([colours[uid] isKindOfClass:[NSString class]]) {
                NSData *colourData = [[NSData alloc] initWithBase64EncodedString:colours[uid] options:0];
                if (colourData) [defaults setObject:colourData forKey:uid];
            }
        }
        [marker save];
    }
    if ([dict[@"favourites"] isKindOfClass:[NSString class]]) {
        @try {
            NSData *archived = [[NSData alloc] initWithBase64EncodedString:dict[@"favourites"] options:0];
            NSArray *threads = archived ? [NSKeyedUnarchiver unarchiveObjectWithData:archived] : nil;
            if ([threads isKindOfClass:[NSArray class]]) {
                [czzFavouriteManager sharedInstance].favouriteThreads = [NSMutableOrderedSet orderedSetWithArray:threads];
                [[czzFavouriteManager sharedInstance] saveCurrentState];
            }
        } @catch (NSException *exception) {
            DDLogDebug(@"import favourites failed: %@", exception);
        }
    }
    NSDictionary *history = dict[@"history"];
    if ([history isKindOfClass:[NSDictionary class]]) {
        czzHistoryManager *manager = [czzHistoryManager sharedInstance];
        NSDictionary<NSString *, NSMutableOrderedSet *> *targets = @{
            @"browser": (manager.browserHistory ?: [NSMutableOrderedSet orderedSet]),
            @"posted": (manager.postedThreads ?: [NSMutableOrderedSet orderedSet]),
            @"responded": (manager.respondedThreads ?: [NSMutableOrderedSet orderedSet])
        };
        if (!manager.browserHistory) manager.browserHistory = targets[@"browser"];
        if (!manager.postedThreads) manager.postedThreads = targets[@"posted"];
        if (!manager.respondedThreads) manager.respondedThreads = targets[@"responded"];
        for (NSString *name in history) {
            if (![history[name] isKindOfClass:[NSString class]]) continue;
            @try {
                NSData *archived = [[NSData alloc] initWithBase64EncodedString:history[name] options:0];
                NSArray *threads = archived ? [NSKeyedUnarchiver unarchiveObjectWithData:archived] : nil;
                if (![threads isKindOfClass:[NSArray class]]) continue;
                if ([name isEqualToString:@"browser"]) manager.browserHistory = [NSMutableOrderedSet orderedSetWithArray:threads];
                else if ([name isEqualToString:@"posted"]) manager.postedThreads = [NSMutableOrderedSet orderedSetWithArray:threads];
                else if ([name isEqualToString:@"responded"]) manager.respondedThreads = [NSMutableOrderedSet orderedSetWithArray:threads];
            } @catch (NSException *exception) {
                DDLogDebug(@"import history %@ failed: %@", name, exception);
            }
        }
        [manager saveCurrentState];
    }
    [defaults synchronize];
    // Reload singletons immediately so their in-memory state (and subsequent
    // saves) reflect the restored data instead of overwriting it.
    [[czzSubscriptionManager sharedManager] reload];
    [[czzMyPostsManager sharedManager] reload];
    [[czzTimelineManager sharedManager] reload];
    [[NSNotificationCenter defaultCenter] postNotificationName:settingsChangedNotification object:nil];
    return YES;
}

+ (BOOL)importJSONString:(NSString *)jsonString error:(NSError **)error {
    if (!jsonString.length) {
        if (error) *error = [NSError errorWithDomain:@"czzLocalDataBackup" code:1 userInfo:@{NSLocalizedDescriptionKey: @"备份内容为空"}];
        return NO;
    }
    return [self importData:[jsonString dataUsingEncoding:NSUTF8StringEncoding] error:error];
}

@end
