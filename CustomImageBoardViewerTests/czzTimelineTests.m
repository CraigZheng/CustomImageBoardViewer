//
//  czzTimelineTests.m
//  CustomImageBoardViewerTests
//

#import <XCTest/XCTest.h>
#import "czzTimeline.h"
#import "czzTimelineManager.h"
#import "czzTimelinePicker.h"
#import "czzSettingsCentre.h"

@interface czzTimelineTests : XCTestCase
@end

@implementation czzTimelineTests

- (NSData *)fixtureNamed:(NSString *)name {
    NSString *path = [[NSBundle bundleForClass:self.class] pathForResource:name
                                                                    ofType:@"json"
                                                               inDirectory:@"api-fixtures/responses"];
    XCTAssertNotNil(path, @"missing fixture %@", name);
    return [NSData dataWithContentsOfFile:path];
}

- (void)testParsesTimelineListFixture {
    NSError *error = nil;
    NSArray<czzTimeline *> *timelines = [czzTimelineManager timelinesFromData:[self fixtureNamed:@"nmbxd1-getTimelineList"]
                                                                         error:&error];
    XCTAssertNil(error);
    XCTAssertEqual(timelines.count, 7u);
    XCTAssertEqual(timelines.firstObject.timelineID, 1);
    XCTAssertEqualObjects(timelines.firstObject.displayName, @"综合线");
    XCTAssertEqualObjects(timelines.firstObject.notice, @"不包含部分特殊版块");
    XCTAssertEqual(timelines.firstObject.maxPage, 20);

    czzTimeline *creative = timelines[1];
    XCTAssertEqual(creative.timelineID, 2);
    XCTAssertEqualObjects(creative.name, @"创作线");
    XCTAssertEqualObjects(creative.displayName, @"创作线");
    XCTAssertEqual(creative.maxPage, 30);
    XCTAssertEqualObjects(creative.notice, @"");
}

- (void)testTimelineErrorEnvelope {
    NSError *error = nil;
    NSArray *timelines = [czzTimelineManager timelinesFromData:[self fixtureNamed:@"nmbxd1-timeline-line7-login-gate"]
                                                         error:&error];
    XCTAssertNil(timelines);
    XCTAssertNotNil(error);
    XCTAssertEqualObjects(error.localizedDescription, @"必须登入领取饼干后才可以访问");
}

- (void)testLoginGatingAndDisplayTitles {
    XCTAssertFalse([czzTimelineManager requiresLoginForTimelineID:1]);
    XCTAssertFalse([czzTimelineManager requiresLoginForTimelineID:3]);
    for (NSNumber *timelineID in @[@2, @4, @5, @6, @7]) {
        XCTAssertTrue([czzTimelineManager requiresLoginForTimelineID:timelineID.integerValue]);
    }
    czzTimeline *timeline = [[czzTimeline alloc] initWithJSONDictionary:@{@"id": @7, @"name": @"生活线", @"display_name": @"生活线", @"max_page": @20}];
    XCTAssertTrue([[czzTimelineManager displayTitleForTimeline:timeline] containsString:@"需登录"]);
    XCTAssertTrue([[czzTimelinePicker titleForTimeline:timeline] containsString:@"最多 20 页"]);
}

- (void)testTimelineURLUsesQueryIDAndPage {
    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    NSString *urlString = [manager timelineURLStringForID:2 page:3];
    NSURLComponents *components = [NSURLComponents componentsWithString:urlString];
    XCTAssertEqualObjects(components.host, @"www.nmbxd1.com");
    XCTAssertEqualObjects(components.path, @"/Api/timeline");
    NSDictionary *items = [NSDictionary dictionaryWithObjects:[components.queryItems valueForKey:@"value"]
                                                     forKeys:[components.queryItems valueForKey:@"name"]];
    XCTAssertEqualObjects(items[@"id"], @"2");
    XCTAssertEqualObjects(items[@"page"], @"3");
}

- (void)testSelectedTimelinePersistsAndFallsBack {
    czzTimelineManager *manager = [czzTimelineManager sharedManager];
    NSInteger original = manager.selectedTimelineID;
    [manager selectTimelineID:3];
    XCTAssertEqual(manager.selectedTimelineID, 3);
    XCTAssertNotNil(manager.selectedTimeline);
    [manager selectTimelineID:original];
    XCTAssertEqual(manager.selectedTimelineID, original);
    XCTAssertNotNil(manager.selectedTimeline);
}

@end
