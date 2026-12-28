//
//  czzSubscriptionSecretStore.h
//  CustomImageBoardViewer
//
//  Keychain-backed storage for subscription profile UUIDs. Subscription UUIDs
//  are effectively bearer secrets: anyone who knows one can read or modify that
//  subscription list.
//

#import <Foundation/Foundation.h>

@protocol czzSubscriptionSecretStoring <NSObject>
- (NSDictionary<NSString *, NSString *> *)loadSecretsWithError:(NSError **)error;
- (BOOL)saveSecrets:(NSDictionary<NSString *, NSString *> *)secrets error:(NSError **)error;
@end

@interface czzSubscriptionKeychainSecretStore : NSObject <czzSubscriptionSecretStoring>
+ (instancetype)sharedStore;
- (instancetype)initWithService:(NSString *)service account:(NSString *)account;
@end
