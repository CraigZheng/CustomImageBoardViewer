//
//  czzAPIClientTests.m
//  CustomImageBoardViewerTests
//

#import <XCTest/XCTest.h>
#import "czzAPIClient.h"
#import "czzJSONProcessor.h"
#import "czzSettingsCentre.h"
#import "czzURLDownloader.h"

@interface czzURLDownloader (CZTesting)
- (instancetype)initWithTargetURL:(NSURL *)url
                         delegate:(id<czzURLDownloaderProtocol>)delegate
                         startNow:(BOOL)now
            shouldUseDefaultCookit:(BOOL)should
                          session:(NSURLSession *)session;
@end

@interface CZAPIMockURLProtocol : NSURLProtocol
+ (void)setHandler:(NSData *(^)(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay))handler;
+ (NSArray<NSURLRequest *> *)recordedRequests;
+ (void)reset;
@end

static NSData *(^sAPIHandler)(NSURLRequest *, NSInteger *, NSError **, NSTimeInterval *);
static NSMutableArray<NSURLRequest *> *sAPIRequests;

@interface CZAPIMockURLProtocol ()
@property (atomic, assign) BOOL stopped;
@end

@implementation CZAPIMockURLProtocol

+ (void)initialize {
    if (self == [CZAPIMockURLProtocol class]) {
        sAPIRequests = [NSMutableArray new];
    }
}

+ (BOOL)canInitWithRequest:(NSURLRequest *)request {
    return request.URL.scheme.length > 0;
}

+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request {
    return request;
}

+ (void)setHandler:(NSData *(^)(NSURLRequest *, NSInteger *, NSError **, NSTimeInterval *))handler {
    @synchronized(self) {
        sAPIHandler = [handler copy];
    }
}

+ (NSArray<NSURLRequest *> *)recordedRequests {
    @synchronized(self) {
        return [sAPIRequests copy];
    }
}

+ (void)reset {
    @synchronized(self) {
        sAPIHandler = nil;
        [sAPIRequests removeAllObjects];
    }
}

- (void)startLoading {
    NSURLRequest *request = self.request;
    NSData *(^handler)(NSURLRequest *, NSInteger *, NSError **, NSTimeInterval *) = nil;
    @synchronized([CZAPIMockURLProtocol class]) {
        [sAPIRequests addObject:request];
        handler = sAPIHandler;
    }
    NSInteger status = 200;
    NSError *error = nil;
    NSTimeInterval delay = 0;
    NSData *data = handler ? handler(request, &status, &error, &delay) : [NSData data];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MAX(0, delay) * NSEC_PER_SEC)),
                   dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        if (self.stopped) {
            return;
        }
        if (error) {
            [self.client URLProtocol:self didFailWithError:error];
            return;
        }
        NSHTTPURLResponse *response = [[NSHTTPURLResponse alloc] initWithURL:request.URL
                                                                  statusCode:status
                                                                 HTTPVersion:@"HTTP/1.1"
                                                                headerFields:nil];
        [self.client URLProtocol:self didReceiveResponse:response cacheStoragePolicy:NSURLCacheStorageNotAllowed];
        [self.client URLProtocol:self didLoadData:data ?: [NSData data]];
        [self.client URLProtocolDidFinishLoading:self];
    });
}

- (void)stopLoading {
    self.stopped = YES;
}

@end

@interface CZURLDownloaderTestDelegate : NSObject <czzURLDownloaderProtocol>
@property (nonatomic, strong) XCTestExpectation *expectation;
@property (nonatomic, strong) NSURL *reportedURL;
@property (nonatomic, assign) BOOL success;
@end

@implementation CZURLDownloaderTestDelegate
- (void)downloadOf:(NSURL *)url successed:(BOOL)successed result:(NSData *)downloadedData {
    self.reportedURL = url;
    self.success = successed;
    [self.expectation fulfill];
}
@end

@interface czzSettingsCentre (CZImageCDNTesting)
- (BOOL)applyImageCDNConfigurationData:(NSData *)data;
@end

@interface czzAPIClientTests : XCTestCase
@property (nonatomic, strong) NSURLSession *mockSession;
@property (nonatomic, copy) NSString *savedActiveHost;
@property (nonatomic, strong) NSArray<NSString *> *savedBackupHosts;
@end

@implementation czzAPIClientTests

- (void)setUp {
    [super setUp];
    self.savedActiveHost = settingCentre.activeHost;
    self.savedBackupHosts = [[czzAPIClient sharedClient] cachedBackupHosts];
    [CZAPIMockURLProtocol reset];
}

- (void)tearDown {
    settingCentre.activeHost = self.savedActiveHost;
    [[czzAPIClient sharedClient] setCachedBackupHosts:self.savedBackupHosts];
    [[czzAPIClient sharedClient] setValue:nil forKey:@"session"];
    [self.mockSession invalidateAndCancel];
    self.mockSession = nil;
    [CZAPIMockURLProtocol reset];
    [super tearDown];
}

- (void)useMockSession {
    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    configuration.protocolClasses = @[[CZAPIMockURLProtocol class]];
    self.mockSession = [NSURLSession sessionWithConfiguration:configuration];
    [[czzAPIClient sharedClient] setValue:self.mockSession forKey:@"session"];
}

- (NSData *)fixtureDataNamed:(NSString *)name directory:(NSString *)directory {
    NSBundle *bundle = [NSBundle bundleForClass:self.class];
    NSString *path = [bundle pathForResource:name ofType:@"json" inDirectory:directory];
    if (!path.length) {
        return nil;
    }
    return [NSData dataWithContentsOfFile:path];
}

- (void)testErrorEnvelopeFixture {
    NSData *data = [self fixtureDataNamed:@"nmbxd1-timeline-line7-login-gate"
                                directory:@"api-fixtures/responses"];
    XCTAssertNotNil(data, @"timeline login gate fixture should be bundled");
    NSError *error = nil;
    id parsed = [czzAPIClient JSONObjectFromData:data HTTPStatus:200 isNull:NULL error:&error];
    XCTAssertNil(parsed);
    XCTAssertNotNil(error);
    XCTAssertEqual(error.code, czzAPIErrorCodeServerEnvelope);
    XCTAssertEqualObjects(error.localizedDescription, @"必须登入领取饼干后才可以访问");
}

- (void)testSearchErrorEnvelopeFixture {
    NSData *data = [self fixtureDataNamed:@"nmbxd1-search-error" directory:@"api-fixtures/responses"];
    XCTAssertNotNil(data);
    XCTAssertTrue([czzAPIClient isErrorEnvelope:[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]]);
}

- (void)testValidJSONAndNullAndHTTPFailures {
    NSData *timelineData = [self fixtureDataNamed:@"nmbxd1-getTimelineList" directory:@"api-fixtures/responses"];
    NSError *error = nil;
    id parsed = [czzAPIClient JSONObjectFromData:timelineData HTTPStatus:200 isNull:NULL error:&error];
    XCTAssertNil(error);
    XCTAssertTrue([parsed isKindOfClass:[NSArray class]]);
    XCTAssertEqual([(NSArray *)parsed count], 7);

    BOOL isNull = NO;
    error = nil;
    id nullResult = [czzAPIClient JSONObjectFromData:[@"null" dataUsingEncoding:NSUTF8StringEncoding]
                                           HTTPStatus:200
                                               isNull:&isNull
                                                error:&error];
    XCTAssertNil(nullResult);
    XCTAssertTrue(isNull);
    XCTAssertNil(error);

    error = nil;
    id httpFail = [czzAPIClient JSONObjectFromData:timelineData HTTPStatus:503 isNull:NULL error:&error];
    XCTAssertNil(httpFail);
    XCTAssertEqual(error.code, czzAPIErrorCodeHTTPStatus);

    error = nil;
    id badJSON = [czzAPIClient JSONObjectFromData:[@"<html>oops" dataUsingEncoding:NSUTF8StringEncoding]
                                        HTTPStatus:200
                                            isNull:NULL
                                             error:&error];
    XCTAssertNil(badJSON);
    XCTAssertEqual(error.code, czzAPIErrorCodeInvalidJSON);
}

- (void)testBackupURLParsingAndDefaults {
    NSData *data = [self fixtureDataNamed:@"nmbxd1-backupUrl" directory:@"api-fixtures/responses"];
    NSArray *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    NSArray<NSString *> *hosts = [czzAPIClient validBackupHostsFromJSONObject:json];
    XCTAssertEqualObjects(hosts, @[@"https://api.nmb.best"]);

    NSArray<NSString *> *mixed = [czzAPIClient validBackupHostsFromJSONObject:@[@"api.nmb.best/",
                                                                                 @"ftp://bad.example",
                                                                                 @"http://api.nmb.best",
                                                                                 @"http://backup.example",
                                                                                 @42,
                                                                                 @"https://api.nmb.best"]];
    XCTAssertEqualObjects(mixed, (@[@"https://api.nmb.best"]));
    XCTAssertTrue([czzAPIClient validBackupHostsFromJSONObject:@[@"http://api.nmb.best"]].count == 0,
                  @"discovered backup hosts must require HTTPS");

    XCTAssertEqualObjects([czzAPIClient normalizedHost:@"http://Example.com:8080/path?x=1"],
                          @"http://example.com:8080");
    XCTAssertEqualObjects([czzAPIClient defaultBackupHost], @"https://api.nmb.best");
}

- (void)testBackupURLBuilders {
    NSURL *primary = [NSURL URLWithString:@"https://www.nmbxd1.com/Api/thread/id/52752005/page/1?appID=test&version=1"];
    NSURL *backup = [czzAPIClient backupURLForPrimaryURL:primary];
    XCTAssertEqualObjects(backup.host, @"api.nmb.best");
    XCTAssertEqualObjects(backup.path, @"/api/thread/id/52752005/page/1");
    XCTAssertTrue([backup.query containsString:@"appID=test"]);
    XCTAssertTrue([backup.query containsString:@"version=1"]);

    NSURL *built = [czzAPIClient URLForAPIPath:@"/Api/feed"
                                         query:@{@"uuid": @"abc", @"page": @1}
                                       baseURL:@"https://api.nmb.best"
                                        backup:YES];
    XCTAssertEqualObjects(built.host, @"api.nmb.best");
    XCTAssertEqualObjects(built.path, @"/api/feed");
    XCTAssertTrue([built.query containsString:@"uuid=abc"]);
    XCTAssertTrue([built.query containsString:@"page=1"]);
}

- (void)testBackupHostCacheRoundTrip {
    czzAPIClient *client = [czzAPIClient sharedClient];
    NSArray<NSString *> *original = [client cachedBackupHosts];
    [client setCachedBackupHosts:@[@"https://backup.example/"]];
    XCTAssertEqualObjects([client cachedBackupHosts], @[@"https://backup.example"]);
    [client setCachedBackupHosts:original];
}

- (void)testDefaultConfigurationUsesHTTPSAndNewCDN {
    NSBundle *appBundle = [NSBundle bundleForClass:NSClassFromString(@"czzHomeViewController")];
    NSString *path = [appBundle pathForResource:@"default_configuration" ofType:@"json"];
    XCTAssertNotNil(path);
    NSArray *configurations = [NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:path]
                                                              options:0
                                                                error:nil];
    NSDictionary *ac = nil;
    for (NSDictionary *entry in configurations) {
        if ([entry[@"configuration_name"] isEqualToString:@"AC"]) {
            ac = entry;
            break;
        }
    }
    XCTAssertNotNil(ac);
    for (NSString *key in @[@"forum_list_detail_url", @"reply_post_url", @"create_new_post_url",
                            @"share_post_url", @"thread_url", @"a_isle_host", @"thread_list_host",
                            @"thread_content_host", @"quote_thread_host", @"timeline_url",
                            @"image_cdn_configuration"]) {
        NSString *value = ac[key];
        XCTAssertTrue([value hasPrefix:@"https://"], @"%@ should use HTTPS: %@", key, value);
    }
    XCTAssertEqualObjects(ac[@"a_isle_host"], @"https://www.nmbxd1.com/");
    XCTAssertTrue([ac[@"image_host"] hasPrefix:@"https://image.nmb.best/"]);
    XCTAssertTrue([ac[@"thumbnail_host"] hasPrefix:@"https://image.nmb.best/"]);
    XCTAssertFalse([ac[@"image_host"] containsString:@"fastmirror"]);
}

- (void)testDefaultConfigurationAndBundleRejectCleartextNetworking {
    NSBundle *appBundle = [NSBundle bundleForClass:NSClassFromString(@"czzHomeViewController")];
    NSString *path = [appBundle pathForResource:@"default_configuration" ofType:@"json"];
    XCTAssertNotNil(path);
    NSArray *configurations = [NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:path]
                                                              options:0
                                                                error:nil];
    NSMutableArray<NSString *> *cleartextValues = [NSMutableArray new];
    for (NSDictionary *configuration in configurations) {
        for (id key in configuration) {
            id value = configuration[key];
            if ([value isKindOfClass:[NSString class]] &&
                [(NSString *)value hasPrefix:@"http://"]) {
                [cleartextValues addObject:[NSString stringWithFormat:@"%@=%@", key, value]];
            }
        }
    }
    XCTAssertEqual(cleartextValues.count, 0u, @"default configuration contains HTTP URLs: %@", cleartextValues);

    NSDictionary *info = appBundle.infoDictionary;
    NSDictionary *ats = info[@"NSAppTransportSecurity"];
    XCTAssertFalse([ats[@"NSAllowsArbitraryLoads"] boolValue],
                   @"the app must not enable blanket arbitrary loads");
}

- (void)testCDNConfigurationSelectionAndFallback {
    NSData *data = [self fixtureDataNamed:@"nmbxd1-getCdnPath" directory:@"api-fixtures/responses"];
    XCTAssertNotNil(data);
    BOOL applied = [settingCentre applyImageCDNConfigurationData:data];
    XCTAssertTrue(applied);
    XCTAssertTrue([settingCentre.image_host hasPrefix:@"https://image.nmb.best/"]);
    XCTAssertTrue([settingCentre.thumbnail_host hasPrefix:@"https://image.nmb.best/"]);

    // Invalid payload falls back to the cached configuration.
    NSData *invalid = [@"{\"success\":false,\"error\":\"error\"}" dataUsingEncoding:NSUTF8StringEncoding];
    XCTAssertTrue([settingCentre applyImageCDNConfigurationData:invalid]);
    XCTAssertTrue([settingCentre.image_host hasPrefix:@"https://image.nmb.best/"]);

    // Without a cache, invalid payload still avoids legacy hosts.
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"czzCachedImageCDNConfigurations"];
    XCTAssertFalse([settingCentre applyImageCDNConfigurationData:invalid]);
    XCTAssertEqualObjects(settingCentre.image_host, @"https://image.nmb.best/image/");
    XCTAssertEqualObjects(settingCentre.thumbnail_host, @"https://image.nmb.best/thumb/");
}

- (void)testBackupFailoverOnlyTargetsXIslandHosts {
    [[czzAPIClient sharedClient] setCachedBackupHosts:@[@"https://api.nmb.best"]];
    XCTAssertTrue([czzAPIClient isXIslandHost:@"www.nmbxd1.com"]);
    XCTAssertTrue([czzAPIClient isXIslandHost:@"api.nmb.best"]);
    XCTAssertTrue([czzAPIClient isXIslandHost:@"nmbxd.com"]);
    XCTAssertFalse([czzAPIClient isXIslandHost:@"tnmb.org"]);
    NSURL *tnmb = [NSURL URLWithString:@"https://tnmb.org/Api/thread/id/52752005/page/1"];
    XCTAssertNil([czzAPIClient backupURLForPrimaryURL:tnmb], @"tnmb.org must never be rewritten to X岛 backup");
    NSURL *xIsland = [NSURL URLWithString:@"https://www.nmbxd1.com/Api/thread/id/52752005/page/1"];
    NSURL *backup = [czzAPIClient backupURLForPrimaryURL:xIsland];
    XCTAssertEqualObjects(backup.host, @"api.nmb.best");
    XCTAssertEqualObjects(backup.path, @"/api/thread/id/52752005/page/1");
}

- (void)testGETJSONPathDoesNotFailoverForNonXIslandPrimary {
    [self useMockSession];
    settingCentre.activeHost = @"https://tnmb.org/";
    [[czzAPIClient sharedClient] setCachedBackupHosts:@[@"https://api.nmb.best"]];
    [CZAPIMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        *error = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCannotConnectToHost userInfo:nil];
        return nil;
    }];
    XCTestExpectation *expectation = [self expectationWithDescription:@"tnmb request fails without backup"];
    [[czzAPIClient sharedClient] GETJSONPath:@"/Api/showf"
                                      query:@{@"id": @4}
                          allowBackupRetry:YES
                                 completion:^(id jsonObject, NSError *error) {
        XCTAssertNil(jsonObject);
        XCTAssertNotNil(error);
        [expectation fulfill];
    }];
    [self waitForExpectations:@[expectation] timeout:3.0];
    NSArray<NSURLRequest *> *requests = [CZAPIMockURLProtocol recordedRequests];
    XCTAssertEqual(requests.count, 1u);
    XCTAssertEqualObjects(requests.firstObject.URL.host, @"tnmb.org");
}

- (void)testNetworkErrorFailsOverToBackupForXIslandPrimary {
    [self useMockSession];
    settingCentre.activeHost = @"https://www.nmbxd1.com/";
    [[czzAPIClient sharedClient] setCachedBackupHosts:@[@"https://api.nmb.best"]];
    [CZAPIMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        if ([request.URL.host isEqualToString:@"www.nmbxd1.com"]) {
            *error = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCannotConnectToHost userInfo:nil];
            return nil;
        }
        return [@"{\"ok\":true}" dataUsingEncoding:NSUTF8StringEncoding];
    }];
    XCTestExpectation *expectation = [self expectationWithDescription:@"backup success"];
    [[czzAPIClient sharedClient] GETJSONPath:@"/Api/showf"
                                      query:@{@"id": @4}
                          allowBackupRetry:YES
                                 completion:^(id jsonObject, NSError *error) {
        XCTAssertNil(error);
        NSDictionary *json = [jsonObject isKindOfClass:[NSDictionary class]] ? jsonObject : nil;
        XCTAssertEqualObjects(json[@"ok"], @YES);
        [expectation fulfill];
    }];
    [self waitForExpectations:@[expectation] timeout:3.0];
    NSArray<NSURLRequest *> *requests = [CZAPIMockURLProtocol recordedRequests];
    XCTAssertEqual(requests.count, 2u);
    XCTAssertEqualObjects(requests[0].URL.host, @"www.nmbxd1.com");
    XCTAssertEqualObjects(requests[1].URL.host, @"api.nmb.best");
}

- (void)testCancelledRequestDoesNotRetryBackupHost {
    [self useMockSession];
    settingCentre.activeHost = @"https://www.nmbxd1.com/";
    [[czzAPIClient sharedClient] setCachedBackupHosts:@[@"https://api.nmb.best"]];
    [CZAPIMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        *delay = 0.5;
        return [@"{\"ok\":true}" dataUsingEncoding:NSUTF8StringEncoding];
    }];
    XCTestExpectation *expectation = [self expectationWithDescription:@"cancelled completion"];
    __block NSError *completionError = nil;
    NSURLSessionDataTask *task = [[czzAPIClient sharedClient] GETJSONPath:@"/Api/showf"
                                                                    query:@{@"id": @4}
                                                        allowBackupRetry:YES
                                                               completion:^(id jsonObject, NSError *error) {
        completionError = error;
        [expectation fulfill];
    }];
    XCTAssertNotNil(task);
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:1.0];
    while ([CZAPIMockURLProtocol recordedRequests].count == 0 && [deadline timeIntervalSinceNow] > 0) {
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    }
    XCTAssertEqual([CZAPIMockURLProtocol recordedRequests].count, 1u);
    [task cancel];
    [self waitForExpectations:@[expectation] timeout:2.0];
    XCTAssertNotNil(completionError);
    XCTAssertEqual(completionError.code, NSURLErrorCancelled);
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
    XCTAssertEqual([CZAPIMockURLProtocol recordedRequests].count, 1u,
                   @"cancelled primary request must not be retried on the mirror");
}

- (void)testAttemptBlockDoesNotRetainCompletionAfterFinish {
    [self useMockSession];
    settingCentre.activeHost = @"https://www.nmbxd1.com/";
    [CZAPIMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        return [@"{\"ok\":true}" dataUsingEncoding:NSUTF8StringEncoding];
    }];
    XCTestExpectation *expectation = [self expectationWithDescription:@"request finishes"];
    __weak NSObject *weakSentinel = nil;
    @autoreleasepool {
        NSObject *sentinel = [NSObject new];
        weakSentinel = sentinel;
        [[czzAPIClient sharedClient] GETJSONPath:@"/Api/showf"
                                          query:nil
                              allowBackupRetry:NO
                                     completion:^(id jsonObject, NSError *error) {
            XCTAssertNil(error);
            (void)sentinel;
            [expectation fulfill];
        }];
        [self waitForExpectations:@[expectation] timeout:3.0];
    }
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
    XCTAssertNil(weakSentinel, @"recursive attempt block must not keep its completion alive");
}

- (void)testURLDownloaderReportsOriginalURLWhenResponseURLIsNil {
    [self useMockSession];
    [CZAPIMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error, NSTimeInterval *delay) {
        *error = [NSError errorWithDomain:NSURLErrorDomain
                                     code:NSURLErrorCannotFindHost
                                 userInfo:@{NSLocalizedDescriptionKey: @"mock DNS failure"}];
        return nil;
    }];
    NSURL *target = [NSURL URLWithString:@"https://www.nmbxd1.com/Api/thread/id/123/page/1"];
    CZURLDownloaderTestDelegate *delegate = [CZURLDownloaderTestDelegate new];
    delegate.expectation = [self expectationWithDescription:@"downloader delegate"];
    czzURLDownloader *downloader = [[czzURLDownloader alloc] initWithTargetURL:target
                                                                      delegate:delegate
                                                                      startNow:NO
                                                         shouldUseDefaultCookit:NO
                                                                       session:self.mockSession];
    [downloader start];
    [self waitForExpectations:@[delegate.expectation] timeout:3.0];
    XCTAssertFalse(delegate.success);
    XCTAssertNotNil(delegate.reportedURL, @"delegate must receive the original request URL on DNS failure");
    XCTAssertEqualObjects(delegate.reportedURL.host, target.host);
    XCTAssertEqualObjects(delegate.reportedURL.path, target.path);
}

@end
