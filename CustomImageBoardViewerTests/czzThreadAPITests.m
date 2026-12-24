//
//  czzThreadAPITests.m
//  CustomImageBoardViewerTests
//

#import <XCTest/XCTest.h>
#import "czzThread.h"
#import "czzJSONProcessor.h"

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

@end
