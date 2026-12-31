//
//  czzAccountClientTests.m
//  CustomImageBoardViewerTests
//

#import <XCTest/XCTest.h>
#import "czzAccountClient.h"
#import "czzSettingsCentre.h"

@interface CZAccountMockURLProtocol : NSURLProtocol
+ (void)setHandler:(NSData *(^)(NSURLRequest *request, NSInteger *statusCode, NSError **error))handler;
+ (void)setResponseURL:(NSURL *)responseURL;
+ (NSArray<NSURLRequest *> *)recordedRequests;
+ (void)reset;
@end

static NSData *(^sAccountHandler)(NSURLRequest *, NSInteger *, NSError **);
static NSMutableArray<NSURLRequest *> *sAccountRequests;
static NSURL *sAccountResponseURL;

static NSData *CZCapturedRequestBody(NSURLRequest *request) {
    if (request.HTTPBody) {
        return request.HTTPBody;
    }
    NSInputStream *stream = request.HTTPBodyStream;
    if (!stream) {
        return nil;
    }
    [stream open];
    NSMutableData *body = [NSMutableData new];
    uint8_t buffer[4096];
    NSInteger bytesRead = 0;
    do {
        bytesRead = [stream read:buffer maxLength:sizeof(buffer)];
        if (bytesRead > 0) {
            [body appendBytes:buffer length:(NSUInteger)bytesRead];
        }
    } while (bytesRead > 0);
    [stream close];
    return body;
}

@implementation CZAccountMockURLProtocol

+ (void)initialize {
    if (self == [CZAccountMockURLProtocol class]) {
        sAccountRequests = [NSMutableArray new];
    }
}

+ (BOOL)canInitWithRequest:(NSURLRequest *)request {
    return request.URL.scheme.length > 0;
}

+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request {
    return request;
}

+ (void)setHandler:(NSData *(^)(NSURLRequest *, NSInteger *, NSError **))handler {
    @synchronized(self) {
        sAccountHandler = [handler copy];
    }
}

+ (void)setResponseURL:(NSURL *)responseURL {
    @synchronized(self) {
        sAccountResponseURL = responseURL;
    }
}

+ (NSArray<NSURLRequest *> *)recordedRequests {
    @synchronized(self) {
        return [sAccountRequests copy];
    }
}

+ (void)reset {
    @synchronized(self) {
        sAccountHandler = nil;
        sAccountResponseURL = nil;
        [sAccountRequests removeAllObjects];
    }
}

- (void)startLoading {
    NSURLRequest *request = self.request;
    NSMutableURLRequest *recordedRequest = [request mutableCopy];
    NSData *body = CZCapturedRequestBody(request);
    if (body) {
        recordedRequest.HTTPBody = body;
    }
    NSData *(^handler)(NSURLRequest *, NSInteger *, NSError **) = nil;
    @synchronized([CZAccountMockURLProtocol class]) {
        [sAccountRequests addObject:recordedRequest];
        handler = sAccountHandler;
    }
    NSInteger status = 200;
    NSError *error = nil;
    NSData *data = handler ? handler(request, &status, &error) : [NSData data];
    NSURL *responseURL = nil;
    @synchronized([CZAccountMockURLProtocol class]) {
        responseURL = sAccountResponseURL ?: request.URL;
    }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        if (error) {
            [self.client URLProtocol:self didFailWithError:error];
            return;
        }
        NSHTTPURLResponse *response = [[NSHTTPURLResponse alloc] initWithURL:responseURL
                                                                  statusCode:status
                                                                 HTTPVersion:@"HTTP/1.1"
                                                                headerFields:nil];
        [self.client URLProtocol:self didReceiveResponse:response cacheStoragePolicy:NSURLCacheStorageNotAllowed];
        [self.client URLProtocol:self didLoadData:data ?: [NSData data]];
        [self.client URLProtocolDidFinishLoading:self];
    });
}

- (void)stopLoading {
}

@end

@interface czzAccountClientTests : XCTestCase
@property (nonatomic, strong) NSURLSession *mockSession;
@property (nonatomic, copy) NSString *savedACIsleHost;
@property (nonatomic, strong) UIWindow *hostWindow;
@end

@implementation czzAccountClientTests

- (void)setUp {
    [super setUp];
    self.savedACIsleHost = [settingCentre valueForKey:@"ac_isle_host"];
    [self removeTestSessionCookies];
    [[czzAccountClient sharedClient] setValue:nil forKey:@"loginHiddenFields"];
    [[czzAccountClient sharedClient] setValue:nil forKey:@"cookieFormHiddenFields"];
    [CZAccountMockURLProtocol reset];
    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    configuration.protocolClasses = @[[CZAccountMockURLProtocol class]];
    self.mockSession = [NSURLSession sessionWithConfiguration:configuration];
    [[czzAccountClient sharedClient] setValue:self.mockSession forKey:@"session"];
}

- (void)tearDown {
    if (self.hostWindow.rootViewController.presentedViewController) {
        [self.hostWindow.rootViewController dismissViewControllerAnimated:NO completion:nil];
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    }
    self.hostWindow.hidden = YES;
    self.hostWindow = nil;
    [settingCentre setValue:self.savedACIsleHost forKey:@"ac_isle_host"];
    [[czzAccountClient sharedClient] setValue:nil forKey:@"session"];
    [self.mockSession invalidateAndCancel];
    self.mockSession = nil;
    [CZAccountMockURLProtocol reset];
    [self removeTestSessionCookies];
    [super tearDown];
}

- (void)removeTestSessionCookies {
    NSHTTPCookieStorage *storage = [NSHTTPCookieStorage sharedHTTPCookieStorage];
    for (NSHTTPCookie *cookie in storage.cookies) {
        if ([cookie.name isEqualToString:@"memberUserspapapa"] ||
            [cookie.name isEqualToString:@"PHPSESSID"]) {
            [storage deleteCookie:cookie];
        }
    }
}

- (NSHTTPCookie *)sessionCookieNamed:(NSString *)name value:(NSString *)value {
    return [NSHTTPCookie cookieWithProperties:@{
        NSHTTPCookieDomain: @"www.nmbxd1.com",
        NSHTTPCookiePath: @"/",
        NSHTTPCookieName: name,
        NSHTTPCookieValue: value,
        NSHTTPCookieExpires: [NSDate dateWithTimeIntervalSinceNow:3600]
    }];
}

- (NSArray<NSURLRequest *> *)recordedRequestsContainingPath:(NSString *)pathPart {
    NSMutableArray<NSURLRequest *> *matching = [NSMutableArray new];
    for (NSURLRequest *request in [CZAccountMockURLProtocol recordedRequests]) {
        if ([request.URL.path containsString:pathPart]) {
            [matching addObject:request];
        }
    }
    return matching;
}

- (void)pumpRunLoop:(NSTimeInterval)seconds {
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]];
}

- (void)testCookieListHTMLParsing {
    NSString *html = @"<div class='cookie'><span>使用中</span>"
                     @"<a href='/Member/User/Cookie/export/id/42.html'>导出</a>"
                     @"<a href='/Member/User/Cookie/switchTo/id/42.html'>切换</a></div>"
                     @"<div class='cookie' title='备用饼干'><a href='/Member/User/Cookie/export/id/77.html'>导出</a></div>";
    NSArray<czzAccountCookieInfo *> *infos = [czzAccountClient cookieInfosFromListHTML:html];
    XCTAssertEqual(infos.count, 2u);
    XCTAssertEqualObjects(infos[0].cookieID, @"42");
    XCTAssertTrue(infos[0].active);
    XCTAssertEqualObjects(infos[0].statusText, @"使用中");
    XCTAssertEqualObjects(infos[1].cookieID, @"77");
    XCTAssertFalse(infos[1].active);
    XCTAssertEqualObjects(infos[1].label, @"备用饼干");
    XCTAssertEqual([czzAccountClient cookieInfosFromListHTML:@""].count, 0u);
}

- (void)testCookieExportHTMLParsing {
    XCTAssertEqualObjects([czzAccountClient cookieValueFromExportHTML:@"<html>userhash=abc123XYZ; path=/</html>"], @"abc123XYZ");
    XCTAssertEqualObjects([czzAccountClient cookieValueFromExportHTML:@"<input name=\"userhash\" value=\"cookieValue9\" />"], @"cookieValue9");
    XCTAssertEqualObjects([czzAccountClient cookieValueFromExportHTML:@"<code>  Ab_12345 </code>"], @"Ab_12345");
    XCTAssertEqualObjects([czzAccountClient cookieValueFromExportHTML:@"plainValue7"], @"plainValue7");
    XCTAssertEqualObjects([czzAccountClient cookieValueFromExportHTML:@"userhash=0WtBKWo"], @"0WtBKWo");
    XCTAssertEqualObjects([czzAccountClient cookieValueFromExportHTML:@"<html><body>AbC12345</body></html>"], @"AbC12345");
    XCTAssertNil([czzAccountClient cookieValueFromExportHTML:@"error"]);
    XCTAssertNil([czzAccountClient cookieValueFromExportHTML:@"<html>error</html>"]);
    XCTAssertNil([czzAccountClient cookieValueFromExportHTML:@"userhash=error"]);
    XCTAssertNil([czzAccountClient cookieValueFromExportHTML:@"<html>not a cookie page here</html>"]);
    XCTAssertNil([czzAccountClient cookieValueFromExportHTML:@""]);
}

- (void)testHiddenFormFieldsParsingAndPosting {
    NSString *html = @"<form><input name='email' type='text'>"
                     @"<input type=\"hidden\" name=\"__token__\" value=\"abc&amp;123\">"
                     @"<input type='hidden' value='csrf9' name='_csrf'></form>";
    NSDictionary<NSString *, NSString *> *fields = [czzAccountClient hiddenFormFieldsFromHTML:html];
    XCTAssertEqual(fields.count, 2u);
    XCTAssertEqualObjects(fields[@"__token__"], @"abc&123");
    XCTAssertEqualObjects(fields[@"_csrf"], @"csrf9");
    XCTAssertNil(fields[@"email"]);

    [CZAccountMockURLProtocol setResponseURL:[NSURL URLWithString:@"https://www.nmbxd1.com/Member/User/Cookie/index.html"]];
    [CZAccountMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error) {
        if ([request.URL.path containsString:@"/Index/login.html"] && [request.HTTPMethod isEqualToString:@"GET"]) {
            return [html dataUsingEncoding:NSUTF8StringEncoding];
        }
        if ([request.URL.path containsString:@"/Index/login.html"]) {
            return [@"<a>退出登录</a>" dataUsingEncoding:NSUTF8StringEncoding];
        }
        if ([request.URL.path containsString:@"/Cookie/index.html"]) {
            return [@"<input type='hidden' name='cookie_csrf' value='cc1'><a href='/Member/User/Cookie/export/id/42.html'>导出</a>" dataUsingEncoding:NSUTF8StringEncoding];
        }
        return [@"<p>申请成功</p>" dataUsingEncoding:NSUTF8StringEncoding];
    }];
    XCTestExpectation *form = [self expectationWithDescription:@"login form fetched"];
    [[czzAccountClient sharedClient] fetchLoginFormWithCompletion:^(NSDictionary<NSString *,NSString *> *result, NSError *error) {
        XCTAssertNil(error);
        XCTAssertEqualObjects(result[@"__token__"], @"abc&123");
        [form fulfill];
    }];
    [self waitForExpectations:@[form] timeout:2.0];

    XCTestExpectation *login = [self expectationWithDescription:@"login posted with hidden fields"];
    [[czzAccountClient sharedClient] loginWithEmail:@"a@b.com" password:@"p" verify:@"1234" completion:^(BOOL success, NSString *message) {
        XCTAssertTrue(success);
        [login fulfill];
    }];
    [self waitForExpectations:@[login] timeout:2.0];
    NSURLRequest *loginRequest = [self recordedRequestsContainingPath:@"/Index/login.html"].lastObject;
    NSString *loginBody = [[NSString alloc] initWithData:loginRequest.HTTPBody encoding:NSUTF8StringEncoding];
    XCTAssertTrue([loginBody containsString:@"__token__=abc%26123"]);
    XCTAssertTrue([loginBody containsString:@"email=a%40b.com"]);

    XCTestExpectation *list = [self expectationWithDescription:@"cookie list fetched"];
    [[czzAccountClient sharedClient] fetchCookieListWithCompletion:^(NSArray<czzAccountCookieInfo *> *cookies, NSError *error) {
        XCTAssertNil(error);
        XCTAssertEqual(cookies.count, 1u);
        [list fulfill];
    }];
    [self waitForExpectations:@[list] timeout:2.0];

    XCTestExpectation *apply = [self expectationWithDescription:@"apply posted with hidden field"];
    [[czzAccountClient sharedClient] applyForCookieWithVerify:@"1234" completion:^(BOOL success, NSString *message) {
        XCTAssertTrue(success);
        [apply fulfill];
    }];
    [self waitForExpectations:@[apply] timeout:2.0];
    NSURLRequest *applyRequest = [self recordedRequestsContainingPath:@"/Cookie/apply.html"].lastObject;
    NSString *applyBody = [[NSString alloc] initWithData:applyRequest.HTTPBody encoding:NSUTF8StringEncoding];
    XCTAssertTrue([applyBody containsString:@"cookie_csrf=cc1"]);
    XCTAssertTrue([applyBody containsString:@"verify=1234"]);
}

- (void)testSessionCookieDetectionAndLogoutPreservesUserhash {
    NSHTTPCookieStorage *storage = [NSHTTPCookieStorage sharedHTTPCookieStorage];
    NSHTTPCookie *userhash = [self sessionCookieNamed:@"userhash" value:@"userhash123"];
    NSHTTPCookie *session = [self sessionCookieNamed:@"memberUserspapapa" value:@"session123"];
    [storage setCookie:userhash];
    [storage setCookie:session];
    XCTAssertTrue([czzAccountClient hasActiveSession]);
    XCTAssertTrue([czzAccountClient hasActiveSessionInCookieStorage:storage]);

    XCTestExpectation *logout = [self expectationWithDescription:@"logout"];
    [[czzAccountClient sharedClient] logoutWithCompletion:^(BOOL success, NSString *message) {
        XCTAssertTrue(success);
        [logout fulfill];
    }];
    [self waitForExpectations:@[logout] timeout:2.0];
    XCTAssertFalse([czzAccountClient hasActiveSession]);
    BOOL userhashStillPresent = NO;
    for (NSHTTPCookie *cookie in storage.cookies) {
        if ([cookie.name isEqualToString:@"userhash"] && [cookie.value isEqualToString:@"userhash123"]) {
            userhashStillPresent = YES;
        }
    }
    XCTAssertTrue(userhashStillPresent, @"logout must only clear account-session cookies");
    [storage deleteCookie:userhash];
}

- (void)testLoginResponseHeuristics {
    XCTAssertTrue([czzAccountClient loginResponseIndicatesSuccess:@"<a>退出登录</a>" statusCode:200 location:@"/Member/User/Index/index.html"]);
    XCTAssertTrue([czzAccountClient loginResponseIndicatesSuccess:@"" statusCode:302 location:@"/Member/User/Cookie/index.html"]);
    XCTAssertFalse([czzAccountClient loginResponseIndicatesSuccess:@"验证码错误" statusCode:200 location:@"/Member/User/Index/login.html"]);
    XCTAssertFalse([czzAccountClient loginResponseIndicatesSuccess:@"<div>登录成功</div>" statusCode:200 location:@"/Member/User/Index/login.html"]);
    XCTAssertFalse([czzAccountClient loginResponseIndicatesSuccess:@"密码错误" statusCode:200 location:@"/Member/User/Index/index.html"]);
    XCTAssertFalse([czzAccountClient loginResponseIndicatesSuccess:@"退出" statusCode:500 location:@"/Member/User/Index/index.html"]);
}

- (void)testPermissionDeniedPageIsNotTreatedAsLoggedIn {
    NSString *html = @"<title>跳转提示</title>"
                     @"<p class=\"error\">并没有权限访问_(:з」∠)_，请等待自动跳转</p>"
                     @"<a id=\"href\" href=\"/Member/User/Index/login.html\">跳转</a>";
    XCTAssertTrue([czzAccountClient isPermissionDeniedHTML:html]);
    XCTAssertFalse([czzAccountClient isPermissionDeniedHTML:@"<a href='/Member/User/Index/login.html'>登录</a>"]);
    XCTAssertFalse([czzAccountClient loginResponseIndicatesSuccess:html
                                                         statusCode:200
                                                           location:@"/Member/User/Cookie/index.html"]);

    [CZAccountMockURLProtocol setResponseURL:[NSURL URLWithString:@"https://www.nmbxd1.com/Member/User/Cookie/index.html"]];
    [CZAccountMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error) {
        return [html dataUsingEncoding:NSUTF8StringEncoding];
    }];

    XCTestExpectation *list = [self expectationWithDescription:@"logged-out cookie list reports login error"];
    [[czzAccountClient sharedClient] fetchCookieListWithCompletion:^(NSArray<czzAccountCookieInfo *> *cookies, NSError *error) {
        XCTAssertNil(cookies);
        XCTAssertNotNil(error);
        XCTAssertTrue([error.localizedDescription containsString:@"登录"]);
        [list fulfill];
    }];
    [self waitForExpectations:@[list] timeout:2.0];

    XCTestExpectation *switchTo = [self expectationWithDescription:@"logged-out switch fails"];
    [[czzAccountClient sharedClient] switchToCookieWithID:@"42" completion:^(BOOL success, NSString *message) {
        XCTAssertFalse(success);
        XCTAssertTrue([message containsString:@"登录"]);
        [switchTo fulfill];
    }];
    [self waitForExpectations:@[switchTo] timeout:2.0];
}

- (void)testFormResponseHeuristicsAndEncoding {
    XCTAssertTrue([czzAccountClient formResponseIndicatesSuccess:@"<p>申请成功</p>" statusCode:200]);
    XCTAssertFalse([czzAccountClient formResponseIndicatesSuccess:@"验证码错误" statusCode:200]);
    XCTAssertFalse([czzAccountClient formResponseIndicatesSuccess:@"成功" statusCode:500]);
    NSString *encoded = [czzAccountClient formEncodedStringForParameters:@{@"email": @"a@b.com", @"verify": @"x y"}];
    XCTAssertTrue([encoded containsString:@"email=a%40b.com"]);
    XCTAssertTrue([encoded containsString:@"verify=x%20y"]);
    NSURL *url = [czzAccountClient URLForPath:@"/Member/User/Cookie/index.html" query:@{@"a": @"1"}];
    XCTAssertTrue([url.host containsString:@"nmbxd1.com"]);
    XCTAssertEqualObjects(url.path, @"/Member/User/Cookie/index.html");
    XCTAssertTrue([url.query containsString:@"a=1"]);
}

- (void)testLoginRequiresHTTPSForPasswordSubmission {
    [CZAccountMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error) {
        return [@"<a>退出登录</a>" dataUsingEncoding:NSUTF8StringEncoding];
    }];
    [settingCentre setValue:@"http://www.nmbxd1.com/" forKey:@"ac_isle_host"];
    XCTestExpectation *refused = [self expectationWithDescription:@"HTTP login refused"];
    [[czzAccountClient sharedClient] loginWithEmail:@"a@b.com" password:@"secret" verify:@"1234" completion:^(BOOL success, NSString *message) {
        XCTAssertFalse(success);
        XCTAssertTrue([[message lowercaseString] containsString:@"https"]);
        [refused fulfill];
    }];
    [self waitForExpectations:@[refused] timeout:2.0];
    XCTAssertEqual([CZAccountMockURLProtocol recordedRequests].count, 0u,
                   @"password must never be posted over HTTP");

    [settingCentre setValue:@"https://www.nmbxd1.com/" forKey:@"ac_isle_host"];
    [CZAccountMockURLProtocol reset];
    [CZAccountMockURLProtocol setResponseURL:[NSURL URLWithString:@"https://www.nmbxd1.com/Member/User/Cookie/index.html"]];
    [CZAccountMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error) {
        return [@"<a>退出登录</a>" dataUsingEncoding:NSUTF8StringEncoding];
    }];
    XCTestExpectation *allowed = [self expectationWithDescription:@"HTTPS login allowed"];
    [[czzAccountClient sharedClient] loginWithEmail:@"a@b.com" password:@"secret" verify:@"1234" completion:^(BOOL success, NSString *message) {
        XCTAssertTrue(success);
        [allowed fulfill];
    }];
    [self waitForExpectations:@[allowed] timeout:2.0];
    NSArray<NSURLRequest *> *requests = [CZAccountMockURLProtocol recordedRequests];
    XCTAssertEqual(requests.count, 1u);
    XCTAssertEqualObjects(requests.firstObject.URL.scheme, @"https");
    XCTAssertEqualObjects(requests.firstObject.HTTPMethod, @"POST");
    XCTAssertEqualObjects(requests.firstObject.URL.path, @"/Member/User/Index/login.html");
}

- (UITableViewController *)hostCookiesViewController {
    Class cookiesClass = NSClassFromString(@"czzAccountCookiesViewController");
    XCTAssertNotNil(cookiesClass);
    UITableViewController *controller = (UITableViewController *)[[cookiesClass alloc] initWithStyle:UITableViewStylePlain];
    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:controller];
    self.hostWindow = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 393, 852)];
    self.hostWindow.rootViewController = navigation;
    [self.hostWindow makeKeyAndVisible];
    [navigation.view layoutIfNeeded];
    [controller loadViewIfNeeded];
    [controller.view setNeedsLayout];
    [controller.view layoutIfNeeded];
    [navigation.view layoutIfNeeded];
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:2.0];
    while ([self recordedRequestsContainingPath:@"/Member/User/Cookie/index.html"].count == 0 &&
           [deadline timeIntervalSinceNow] > 0) {
        [self pumpRunLoop:0.02];
    }
    [self pumpRunLoop:0.1];
    return controller;
}

- (czzAccountCookieInfo *)cookieInfo {
    czzAccountCookieInfo *info = [czzAccountCookieInfo new];
    info.cookieID = @"42";
    info.label = @"测试饼干";
    info.statusText = @"可用";
    return info;
}

- (NSString *)bannerTitleInView:(UIView *)view {
    for (UIView *subview in view.subviews) {
        if ([NSStringFromClass(subview.class) isEqualToString:@"CZBannerView"] ||
            [NSStringFromClass(subview.class) isEqualToString:@"czzBannerView"]) {
            return [subview valueForKey:@"title"];
        }
        NSString *title = [self bannerTitleInView:subview];
        if (title.length) {
            return title;
        }
    }
    return nil;
}

- (NSString *)visibleBannerTitle {
    for (UIWindow *window in UIApplication.sharedApplication.windows) {
        NSString *title = [self bannerTitleInView:window];
        if (title.length) {
            return title;
        }
    }
    return nil;
}

- (void)testExportErrorDuringSwitchIsSurfacedAndSkipsSwitch {
    UITableViewController *controller = [self hostCookiesViewController];
    [controller setValue:@[[self cookieInfo]] forKey:@"cookies"];
    [CZAccountMockURLProtocol reset];
    [CZAccountMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error) {
        if ([request.URL.path containsString:@"/export/"]) {
            return [@"<html>no cookie value</html>" dataUsingEncoding:NSUTF8StringEncoding];
        }
        return [NSData data];
    }];
    [(id<UITableViewDelegate>)controller tableView:controller.tableView didSelectRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]];
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:2.0];
    while ([self recordedRequestsContainingPath:@"/export/"].count == 0 && [deadline timeIntervalSinceNow] > 0) {
        [self pumpRunLoop:0.02];
    }
    [self pumpRunLoop:0.2];
    XCTAssertEqual([self recordedRequestsContainingPath:@"/export/"].count, 1u);
    XCTAssertEqual([self recordedRequestsContainingPath:@"/switchTo/"].count, 0u,
                   @"an export failure must not silently continue to switch cookies");
    NSString *bannerTitle = [self visibleBannerTitle];
    XCTAssertTrue([bannerTitle containsString:@"失败"], @"export error should be surfaced, got: %@", bannerTitle);
}

- (void)testDeleteCookieShowsConfirmationBeforeRequestingDeletion {
    UITableViewController *controller = [self hostCookiesViewController];
    [controller setValue:@[[self cookieInfo]] forKey:@"cookies"];
    UITextField *verifyField = [controller valueForKey:@"verifyField"];
    verifyField.text = @"1234";
    [CZAccountMockURLProtocol reset];
    [CZAccountMockURLProtocol setHandler:^NSData *(NSURLRequest *request, NSInteger *statusCode, NSError **error) {
        return [@"成功" dataUsingEncoding:NSUTF8StringEncoding];
    }];
    NSIndexPath *indexPath = [NSIndexPath indexPathForRow:0 inSection:0];
    UISwipeActionsConfiguration *configuration = [(id<UITableViewDelegate>)controller tableView:controller.tableView
                               trailingSwipeActionsConfigurationForRowAtIndexPath:indexPath];
    XCTAssertEqual(configuration.actions.count, 1u);
    UIContextualAction *deleteAction = configuration.actions.firstObject;
    XCTAssertNotNil(deleteAction.handler);
    deleteAction.handler(deleteAction, controller.view, ^(BOOL didPerform) {
    });
    [self pumpRunLoop:0.2];

    UIViewController *presented = controller;
    while (presented.presentedViewController) {
        presented = presented.presentedViewController;
    }
    XCTAssertTrue([presented isKindOfClass:[UIAlertController class]], @"delete requires an explicit confirmation alert");
    UIAlertController *alert = (UIAlertController *)presented;
    XCTAssertTrue([alert.title containsString:@"删除"]);
    XCTAssertEqual(alert.actions.count, 2u);
    XCTAssertEqual([self recordedRequestsContainingPath:@"/delete/"].count, 0u,
                   @"cookie deletion must wait for confirmation");
}

@end
