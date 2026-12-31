//
//  czzAccountClient.h
//  CustomImageBoardViewer
//
//  Native account/cookie management against the site's HTML form flows:
//  captcha -> login (session cookie) -> list/export/switchTo/apply/delete.
//  These are HTML scraping endpoints, not JSON API endpoints.
//

#import <Foundation/Foundation.h>

@interface czzAccountCookieInfo : NSObject
@property (nonatomic, copy) NSString *cookieID;
@property (nonatomic, copy) NSString *label;
@property (nonatomic, copy) NSString *statusText;
@property (nonatomic, assign) BOOL active;
@end

@interface czzAccountClient : NSObject

+ (instancetype)sharedClient;

// Parsing helpers (also covered by unit tests with saved HTML shapes).
+ (NSArray<czzAccountCookieInfo *> *)cookieInfosFromListHTML:(NSString *)html;
+ (NSString *)cookieValueFromExportHTML:(NSString *)html;
+ (BOOL)loginResponseIndicatesSuccess:(NSString *)html
                           statusCode:(NSInteger)statusCode
                             location:(NSString *)location;
+ (BOOL)formResponseIndicatesSuccess:(NSString *)html statusCode:(NSInteger)statusCode;
// YES for the site's ThinkPHP "并没有权限访问" jump page, which is returned
// with HTTP 200 when the account session is missing or expired.
+ (BOOL)isPermissionDeniedHTML:(NSString *)html;
+ (NSString *)formEncodedStringForParameters:(NSDictionary<NSString *, NSString *> *)parameters;
+ (NSURL *)URLForPath:(NSString *)path query:(NSDictionary<NSString *, NSString *> *)query;
// Extracts <input type="hidden"> fields so CSRF tokens can be reposted with
// login/cookie forms. Keys/values are plain strings.
+ (NSDictionary<NSString *, NSString *> *)hiddenFormFieldsFromHTML:(NSString *)html;
// The memberUserspapapa login-session cookie is separate from the posting
// userhash cookie.
+ (BOOL)hasActiveSession;
+ (BOOL)hasActiveSessionInCookieStorage:(NSHTTPCookieStorage *)cookieStorage;
+ (void)clearSessionCookiesInCookieStorage:(NSHTTPCookieStorage *)cookieStorage;

@property (nonatomic, strong) NSArray<czzAccountCookieInfo *> *cachedCookies;

- (void)fetchCaptchaWithCompletion:(void (^)(NSData *pngData, NSError *error))completion;
- (void)fetchLoginFormWithCompletion:(void (^)(NSDictionary<NSString *, NSString *> *hiddenFields, NSError *error))completion;
- (void)loginWithEmail:(NSString *)email
              password:(NSString *)password
                verify:(NSString *)verify
            completion:(void (^)(BOOL success, NSString *message))completion;
- (void)fetchCookieListWithCompletion:(void (^)(NSArray<czzAccountCookieInfo *> *cookies, NSError *error))completion;
- (void)exportCookieWithID:(NSString *)cookieID completion:(void (^)(NSString *cookieValue, NSError *error))completion;
- (void)switchToCookieWithID:(NSString *)cookieID completion:(void (^)(BOOL success, NSString *message))completion;
- (void)applyForCookieWithVerify:(NSString *)verify completion:(void (^)(BOOL success, NSString *message))completion;
- (void)deleteCookieWithID:(NSString *)cookieID verify:(NSString *)verify completion:(void (^)(BOOL success, NSString *message))completion;
- (void)logoutWithCompletion:(void (^)(BOOL success, NSString *message))completion;

@end
