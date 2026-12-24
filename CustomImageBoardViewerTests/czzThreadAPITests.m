//
//  czzThreadAPITests.m
//  CustomImageBoardViewerTests
//

#import <XCTest/XCTest.h>
#import "czzThread.h"
#import "czzJSONProcessor.h"
#import "czzThreadDownloader.h"
#import "czzThreadViewManager.h"
#import "czzAPIClient.h"
#import "czzThreadViewCellFooterView.h"
#import "czzThreadViewCellHeaderView.h"

@interface CZJSONProcessorRecorder : NSObject <czzJSONProcessorDelegate>
@property (nonatomic, assign) BOOL called;
@property (nonatomic, assign) BOOL success;
@property (nonatomic, strong) NSArray *threads;
@property (nonatomic, strong) czzThread *parentThread;
@end

@implementation CZJSONProcessorRecorder
- (void)subThreadProcessedForThread:(czzJSONProcessor *)processor :(czzThread *)parentThread :(NSArray *)newThread :(BOOL)success {
    self.called = YES;
    self.success = success;
    self.parentThread = parentThread;
    self.threads = newThread;
}
- (void)threadListProcessed:(czzJSONProcessor *)processor :(NSArray *)newThread :(BOOL)success {
    self.called = YES;
    self.success = success;
    self.threads = newThread;
}
@end

@interface czzThreadAPITests : XCTestCase
@end

@implementation czzThreadAPITests

- (NSData *)fixtureNamed:(NSString *)name {
    NSString *path = [[NSBundle bundleForClass:self.class] pathForResource:name
                                                                    ofType:@"json"
                                                               inDirectory:@"api-fixtures/responses"];
    XCTAssertNotNil(path, @"missing fixture %@", name);
    return [NSData dataWithContentsOfFile:path];
}

- (void)testShowfParsesRemainRepliesAndHide {
    NSData *data = [self fixtureNamed:@"nmbxd1-showf-4-page1"];
    NSArray *array = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    XCTAssertGreaterThan(array.count, 1);
    czzThread *first = [[czzThread alloc] initWithJSONDictionary:array[0]];
    czzThread *second = [[czzThread alloc] initWithJSONDictionary:array[1]];
    XCTAssertEqual(first.remainReplies, 2);
    XCTAssertEqual(second.remainReplies, 15);
    XCTAssertFalse(first.hidden);
    XCTAssertFalse(second.hidden);
    XCTAssertFalse(first.isTips);
    XCTAssertEqual(first.responseCount, 7);
}

- (void)testRefParsesStatusAndSageAdmin {
    NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:[self fixtureNamed:@"nmbxd1-ref-52752005"]
                                                         options:0
                                                           error:nil];
    czzThread *thread = [[czzThread alloc] initWithJSONDictionary:dict];
    XCTAssertEqualObjects(thread.status, @"n");
    XCTAssertTrue(thread.sage);
    XCTAssertTrue(thread.admin);
    XCTAssertFalse(thread.isTips);
}

- (void)testTipsPseudoReplyIsIdentifiedAndExcluded {
    NSData *threadData = [self fixtureNamed:@"nmbxd1-thread-52752005-page1"];
    NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:threadData options:0 error:nil];
    XCTAssertEqual([dict[@"Replies"] count], 8);
    czzThread *tips = [[czzThread alloc] initWithJSONDictionary:dict[@"Replies"][0]];
    XCTAssertTrue(tips.isTips);
    XCTAssertEqual(tips.ID, 9999999);
    czzThread *real = [[czzThread alloc] initWithJSONDictionary:dict[@"Replies"][1]];
    XCTAssertFalse(real.isTips);

    CZJSONProcessorRecorder *recorder = [CZJSONProcessorRecorder new];
    czzJSONProcessor *processor = [czzJSONProcessor new];
    processor.delegate = recorder;
    [processor processSubThreadFromData:threadData forForum:nil];
    XCTAssertTrue(recorder.called);
    XCTAssertTrue(recorder.success);
    XCTAssertEqualObjects(recorder.parentThread.status, nil);
    XCTAssertEqual(recorder.parentThread.responseCount, 7);
    XCTAssertEqual(recorder.threads.count, 7, @"Tips pseudo-reply must not be counted");
    for (czzThread *thread in recorder.threads) {
        XCTAssertFalse(thread.isTips);
    }
}

- (void)testPOTipsExcludedAsWell {
    NSData *poData = [self fixtureNamed:@"nmbxd1-po-52752005-page1"];
    CZJSONProcessorRecorder *recorder = [CZJSONProcessorRecorder new];
    czzJSONProcessor *processor = [czzJSONProcessor new];
    processor.delegate = recorder;
    [processor processSubThreadFromData:poData forForum:nil];
    XCTAssertTrue(recorder.success);
    XCTAssertEqual(recorder.threads.count, 7);
    XCTAssertEqual(recorder.parentThread.responseCount, 7);
}

- (void)testErrorEnvelopeFailsThreadProcessor {
    NSData *gate = [self fixtureNamed:@"nmbxd1-timeline-line7-login-gate"];
    CZJSONProcessorRecorder *recorder = [CZJSONProcessorRecorder new];
    czzJSONProcessor *processor = [czzJSONProcessor new];
    processor.delegate = recorder;
    [processor processThreadListFromData:gate forForum:nil];
    XCTAssertTrue(recorder.called);
    XCTAssertFalse(recorder.success);

    CZJSONProcessorRecorder *subRecorder = [CZJSONProcessorRecorder new];
    processor.delegate = subRecorder;
    [processor processSubThreadFromData:gate forForum:nil];
    XCTAssertTrue(subRecorder.called);
    XCTAssertFalse(subRecorder.success);
}

- (void)testPOEndpointURL {
    czzThread *thread = [czzThread new];
    thread.ID = 52752005;
    czzThreadDownloader *downloader = [[czzThreadDownloader alloc] initWithForum:nil andThread:thread];
    downloader.pageNumber = 2;
    downloader.usePOEndpoint = YES;
    NSURLComponents *components = [NSURLComponents componentsWithString:downloader.targetURLString];
    XCTAssertEqualObjects(components.path, @"/Api/po");
    NSDictionary *items = [NSDictionary dictionaryWithObjects:[components.queryItems valueForKey:@"value"]
                                                     forKeys:[components.queryItems valueForKey:@"name"]];
    XCTAssertEqualObjects(items[@"id"], @"52752005");
    XCTAssertEqualObjects(items[@"page"], @"2");

    NSURL *backup = [czzAPIClient backupURLForPrimaryURL:components.URL];
    XCTAssertEqualObjects(backup.host, @"api.nmb.best");
    XCTAssertEqualObjects(backup.path, @"/api/po");
    XCTAssertTrue([backup.query containsString:@"id=52752005"]);
}

- (void)testViewManagerForwardsServerPOFlag {
    czzThread *thread = [czzThread new];
    thread.ID = 52752005;
    czzThreadViewManager *manager = [[czzThreadViewManager alloc] initWithParentThread:thread andForum:nil];
    manager.shouldUseServerSidePOFilter = YES;
    manager.downloader.pageNumber = 3;
    XCTAssertTrue(manager.downloader.usePOEndpoint);
    XCTAssertTrue([manager.downloader.targetURLString containsString:@"/Api/po"]);
    XCTAssertTrue([manager.downloader.targetURLString containsString:@"page=3"]);
    manager.shouldUseServerSidePOFilter = NO;
    XCTAssertFalse(manager.downloader.usePOEndpoint);
    XCTAssertTrue([manager.downloader.targetURLString containsString:@"/Api/thread"]);
}

- (void)testSpoilerAndDiceMarkupStyling {
    czzThread *thread = [czzThread new];
    NSAttributedString *rendered = [thread renderHTMLToAttributedString:@"<b>4</b><small>[1,6]</small> [h]隐藏内容[/h]"];
    NSString *plain = rendered.string;
    XCTAssertTrue([plain containsString:@"隐藏内容"]);
    XCTAssertFalse([plain containsString:@"[h]"]);
    XCTAssertFalse([plain containsString:@"[/h]"]);
    XCTAssertTrue([plain containsString:@"[1,6]"]);
    NSRange spoilerRange = [plain rangeOfString:@"隐藏内容"];
    XCTAssertNotEqual(spoilerRange.location, NSNotFound);
    NSDictionary *spoilerAttributes = [rendered attributesAtIndex:spoilerRange.location effectiveRange:nil];
    XCTAssertNotNil(spoilerAttributes[NSBackgroundColorAttributeName]);
    NSRange diceRange = [plain rangeOfString:@"[1,6]"];
    XCTAssertNotEqual(diceRange.location, NSNotFound);
    NSDictionary *diceAttributes = [rendered attributesAtIndex:diceRange.location effectiveRange:nil];
    XCTAssertNotNil(diceAttributes[NSFontAttributeName]);
    XCTAssertNotNil(diceAttributes[NSForegroundColorAttributeName]);
}

- (void)collectVisibleLabelTexts:(UIView *)view into:(NSMutableArray<NSString *> *)texts {
    if (view.isHidden) {
        return;
    }
    if ([view isKindOfClass:[UILabel class]] && ((UILabel *)view).text.length) {
        [texts addObject:((UILabel *)view).text];
    }
    for (UIView *subview in view.subviews) {
        [self collectVisibleLabelTexts:subview into:texts];
    }
}

- (void)testSageAdminAndHiddenBadges {
    NSDictionary *dict = @{
        @"id": @123, @"fid": @4, @"ReplyCount": @3, @"sage": @1, @"admin": @1,
        @"Hide": @1, @"now": @"2026-12-25(五)10:00:00", @"user_hash": @"Admin",
        @"name": @"无名氏", @"title": @"无标题", @"content": @"body"
    };
    czzThread *thread = [[czzThread alloc] initWithJSONDictionary:dict];
    XCTAssertTrue(thread.sage);
    XCTAssertTrue(thread.admin);
    XCTAssertTrue(thread.hidden);

    czzThreadViewCellFooterView *footer = [[czzThreadViewCellFooterView alloc] initWithFrame:CGRectMake(0, 0, 320, 40)];
    footer.thread = thread;
    [footer layoutIfNeeded];
    NSMutableArray<NSString *> *footerTexts = [NSMutableArray new];
    [self collectVisibleLabelTexts:footer into:footerTexts];
    XCTAssertTrue([footerTexts containsObject:@"SAGE"]);
    XCTAssertTrue([footerTexts containsObject:@"隐藏"]);
    XCTAssertTrue([footerTexts containsObject:@"3"]);

    czzThreadViewCellHeaderView *header = [[czzThreadViewCellHeaderView alloc] initWithFrame:CGRectMake(0, 0, 320, 120)];
    header.thread = thread;
    header.parentUID = thread.UID;
    [header layoutIfNeeded];
    NSMutableArray<NSString *> *headerTexts = [NSMutableArray new];
    [self collectVisibleLabelTexts:header into:headerTexts];
    XCTAssertTrue([headerTexts containsObject:@"Admin"]);
    XCTAssertTrue([headerTexts containsObject:@"PO"]);
}

@end
