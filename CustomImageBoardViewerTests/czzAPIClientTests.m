//
//  czzAPIClientTests.m
//  CustomImageBoardViewerTests
//

#import <XCTest/XCTest.h>
#import "czzAPIClient.h"
#import "czzJSONProcessor.h"
#import "czzSettingsCentre.h"

@interface czzSettingsCentre (CZImageCDNTesting)
- (BOOL)applyImageCDNConfigurationData:(NSData *)data;
@end

@interface czzAPIClientTests : XCTestCase
@end

@implementation czzAPIClientTests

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
                                                                                 @42,
                                                                                 @"https://api.nmb.best"]];
    XCTAssertEqualObjects(mixed, (@[@"https://api.nmb.best"]));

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

@end
