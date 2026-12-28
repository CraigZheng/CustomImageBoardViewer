//
//  czzSubscriptionSecretStore.m
//  CustomImageBoardViewer
//

#import "czzSubscriptionSecretStore.h"
#import <Security/Security.h>

static NSString * const kDefaultSubscriptionKeychainService = @"com.craig.ac-channel-browser.subscriptions";
static NSString * const kDefaultSubscriptionKeychainAccount = @"profile-uuids-v1";

@interface czzSubscriptionKeychainSecretStore ()
@property (nonatomic, copy) NSString *service;
@property (nonatomic, copy) NSString *account;
@end

@implementation czzSubscriptionKeychainSecretStore

+ (instancetype)sharedStore {
    static czzSubscriptionKeychainSecretStore *store;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        store = [[self alloc] initWithService:kDefaultSubscriptionKeychainService
                                      account:kDefaultSubscriptionKeychainAccount];
    });
    return store;
}

- (instancetype)initWithService:(NSString *)service account:(NSString *)account {
    self = [super init];
    if (self) {
        _service = service.length ? [service copy] : kDefaultSubscriptionKeychainService;
        _account = account.length ? [account copy] : kDefaultSubscriptionKeychainAccount;
    }
    return self;
}

- (NSMutableDictionary *)baseQuery {
    return [@{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: self.service,
        (__bridge id)kSecAttrAccount: self.account
    } mutableCopy];
}

- (NSError *)errorWithStatus:(OSStatus)status description:(NSString *)description {
    NSString *message = description ?: @"Keychain operation failed";
    CFStringRef systemError = SecCopyErrorMessageString(status, NULL);
    NSString *systemMessage = systemError ? CFBridgingRelease(systemError) : nil;
    if (systemMessage.length) {
        message = [NSString stringWithFormat:@"%@ (%@)", message, systemMessage];
    }
    return [NSError errorWithDomain:NSOSStatusErrorDomain
                               code:status
                           userInfo:@{NSLocalizedDescriptionKey: message}];
}

- (NSData *)loadDataWithError:(NSError **)error {
    NSMutableDictionary *query = [self baseQuery];
    query[(__bridge id)kSecReturnData] = @YES;
    query[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
    CFTypeRef result = NULL;
    OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
    if (status == errSecItemNotFound) {
        return [NSData data];
    }
    if (status != errSecSuccess) {
        if (error) {
            *error = [self errorWithStatus:status description:@"无法读取订阅密钥"];
        }
        return nil;
    }
    NSData *data = CFBridgingRelease(result);
    return [data isKindOfClass:[NSData class]] ? data : [NSData data];
}

- (NSDictionary<NSString *, NSString *> *)loadSecretsWithError:(NSError **)error {
    NSData *data = [self loadDataWithError:error];
    if (!data) {
        return nil;
    }
    if (!data.length) {
        return @{};
    }
    id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    if (![json isKindOfClass:[NSDictionary class]]) {
        if (error && !*error) {
            *error = [NSError errorWithDomain:@"czzSubscriptionSecretStore"
                                         code:1
                                     userInfo:@{NSLocalizedDescriptionKey: @"订阅密钥格式无效"}];
        }
        return nil;
    }
    NSMutableDictionary<NSString *, NSString *> *secrets = [NSMutableDictionary new];
    for (id key in (NSDictionary *)json) {
        id value = ((NSDictionary *)json)[key];
        if ([key isKindOfClass:[NSString class]] && [value isKindOfClass:[NSString class]]) {
            secrets[key] = value;
        }
    }
    return secrets.copy;
}

- (BOOL)saveSecrets:(NSDictionary<NSString *, NSString *> *)secrets error:(NSError **)error {
    NSDictionary<NSString *, NSString *> *clean = @{};
    if (secrets.count) {
        NSMutableDictionary<NSString *, NSString *> *filtered = [NSMutableDictionary new];
        for (id key in secrets) {
            id value = secrets[key];
            if ([key isKindOfClass:[NSString class]] && [value isKindOfClass:[NSString class]] &&
                [(NSString *)key length] && [(NSString *)value length]) {
                filtered[key] = value;
            }
        }
        clean = filtered.copy;
    }
    if (!clean.count) {
        OSStatus status = SecItemDelete((__bridge CFDictionaryRef)[self baseQuery]);
        if (status == errSecSuccess || status == errSecItemNotFound) {
            return YES;
        }
        if (error) {
            *error = [self errorWithStatus:status description:@"无法清除订阅密钥"];
        }
        return NO;
    }
    NSError *serializationError = nil;
    NSData *data = [NSJSONSerialization dataWithJSONObject:clean
                                                   options:0
                                                     error:&serializationError];
    if (!data) {
        if (error) *error = serializationError;
        return NO;
    }
    NSMutableDictionary *query = [self baseQuery];
    OSStatus status = SecItemUpdate((__bridge CFDictionaryRef)query,
                                    (__bridge CFDictionaryRef)@{(__bridge id)kSecValueData: data});
    if (status == errSecItemNotFound) {
        NSMutableDictionary *item = [self baseQuery];
        item[(__bridge id)kSecValueData] = data;
        item[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly;
        status = SecItemAdd((__bridge CFDictionaryRef)item, NULL);
    }
    if (status != errSecSuccess) {
        if (error) {
            *error = [self errorWithStatus:status description:@"无法写入订阅密钥"];
        }
        return NO;
    }
    // Verify the write before the caller removes plaintext defaults.
    NSError *readError = nil;
    NSDictionary<NSString *, NSString *> *stored = [self loadSecretsWithError:&readError];
    if (readError || ![stored isEqualToDictionary:clean]) {
        if (error) {
            *error = readError ?: [NSError errorWithDomain:@"czzSubscriptionSecretStore"
                                                      code:2
                                                  userInfo:@{NSLocalizedDescriptionKey: @"订阅密钥写入校验失败"}];
        }
        return NO;
    }
    return YES;
}

@end
