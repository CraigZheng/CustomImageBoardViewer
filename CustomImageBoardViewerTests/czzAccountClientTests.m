//
//  czzAccountClientTests.m
//  CustomImageBoardViewerTests
//

#import <XCTest/XCTest.h>
#import "czzAccountClient.h"

@interface czzAccountClientTests : XCTestCase
@end

@implementation czzAccountClientTests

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
    XCTAssertNil([czzAccountClient cookieValueFromExportHTML:@"<html>not a cookie page here</html>"]);
    XCTAssertNil([czzAccountClient cookieValueFromExportHTML:@""]);
}

- (void)testLoginResponseHeuristics {
    XCTAssertTrue([czzAccountClient loginResponseIndicatesSuccess:@"<a>退出登录</a>" statusCode:200 location:@"/Member/User/Index/index.html"]);
    XCTAssertTrue([czzAccountClient loginResponseIndicatesSuccess:@"" statusCode:302 location:@"/Member/User/Cookie/index.html"]);
    XCTAssertFalse([czzAccountClient loginResponseIndicatesSuccess:@"验证码错误" statusCode:200 location:@"/Member/User/Index/login.html"]);
    XCTAssertFalse([czzAccountClient loginResponseIndicatesSuccess:@"<div>登录成功</div>" statusCode:200 location:@"/Member/User/Index/login.html"]);
    XCTAssertFalse([czzAccountClient loginResponseIndicatesSuccess:@"密码错误" statusCode:200 location:@"/Member/User/Index/index.html"]);
    XCTAssertFalse([czzAccountClient loginResponseIndicatesSuccess:@"退出" statusCode:500 location:@"/Member/User/Index/index.html"]);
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

@end
