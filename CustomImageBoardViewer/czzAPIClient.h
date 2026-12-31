//
//  czzAPIClient.h
//  CustomImageBoardViewer
//
//  Shared JSON API client: validates HTTP status and the site's
//  {"success":false,"error":"..."} envelope, and fails over to the backup
//  API host discovered from /Api/backupUrl.
//

#import <Foundation/Foundation.h>

extern NSString * const czzAPIErrorDomain;

typedef NS_ENUM(NSInteger, czzAPIErrorCode) {
    czzAPIErrorCodeHTTPStatus = 1,
    czzAPIErrorCodeInvalidJSON = 2,
    czzAPIErrorCodeServerEnvelope = 3,
    czzAPIErrorCodeNetwork = 4,
    czzAPIErrorCodeCancelled = 5
};

@interface czzAPIClient : NSObject

+ (instancetype)sharedClient;

// Parses a JSON body. Returns nil and fills error when the HTTP status is not
// 2xx, the body is not valid JSON, or the body is an error envelope
// ({"success":false,"error":"..."}). A JSON null returns nil with *isNull = YES
// and no error.
+ (id)JSONObjectFromData:(NSData *)data
              HTTPStatus:(NSInteger)statusCode
                  isNull:(BOOL *)isNull
                   error:(NSError **)error;

// Returns the server supplied error string for an error envelope, or nil.
+ (NSString *)serverErrorMessageFromJSONObject:(id)jsonObject;
+ (BOOL)isErrorEnvelope:(id)jsonObject;
// Some array/object endpoints report failures as a bare JSON string with HTTP
// 200 (for example "该串不存在" or "该板块不存在"). Returns the message for a
// non-empty NSString, otherwise nil. Callers whose success payload is itself a
// string (addFeed/delFeed) should not use this helper.
+ (NSString *)bareStringErrorFromJSONObject:(id)jsonObject;

// Backup host helpers. Hosts are normalised to scheme://host[:port] with no
// trailing slash.
+ (NSArray<NSString *> *)validBackupHostsFromJSONObject:(id)jsonObject;
+ (NSString *)normalizedHost:(NSString *)host;
// Only X岛 hosts are eligible for api.nmb.best failover; other sites such as
// tnmb.org must keep talking to their own origin.
+ (BOOL)isXIslandHost:(NSString *)host;
+ (NSURL *)URLForAPIPath:(NSString *)path
                   query:(NSDictionary<NSString *, id> *)query
                 baseURL:(NSString *)baseURL
                  backup:(BOOL)isBackup;

// Default backup host used when discovery has not populated the cache yet.
+ (NSString *)defaultBackupHost;

- (NSArray<NSString *> *)cachedBackupHosts;
- (void)setCachedBackupHosts:(NSArray<NSString *> *)hosts;

// Fetches /Api/backupUrl from the active primary host, validates and caches
// the returned list. Calls completion on the main queue.
- (void)refreshBackupHostsWithCompletion:(void (^)(NSArray<NSString *> *hosts))completion;

// Fetches JSON from path (e.g. @"/Api/feed") using the active host, retrying
// each backup host on connection/server failures when allowBackup is YES.
// The completion is called on the main queue with either the parsed JSON
// object or an error.
- (NSURLSessionDataTask *)GETJSONPath:(NSString *)path
                                query:(NSDictionary<NSString *, id> *)query
                    allowBackupRetry:(BOOL)allowBackup
                           completion:(void (^)(id jsonObject, NSError *error))completion;

// Maps a URL on the primary host onto the first backup host, using the
// backup mirror's /api/ prefix and preserving the query string.
+ (NSURL *)backupURLForPrimaryURL:(NSURL *)primaryURL;

@end
