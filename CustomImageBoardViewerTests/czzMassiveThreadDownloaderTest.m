//
//  czzMassiveThreadDownloaderTest.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 25/03/2016.
//  Copyright © 2016 Craig. All rights reserved.
//

#import <XCTest/XCTest.h>

#import "czzMassiveThreadDownloader.h"
#import "czzThread.h"
#import "czzThreadViewManager.h"
#import "czzForum.h"

@interface czzMassiveThreadDownloader (CZTesting)
- (void)subThreadProcessedForThread:(czzJSONProcessor *)processor :(czzThread *)parentThread :(NSArray *)newThread :(BOOL)success;
@end

@interface czzThreadViewManager (CZTesting)
- (czzMassiveThreadDownloader *)massiveDownloaderForForum:(czzForum *)forum thread:(czzThread *)thread;
@end

@interface CZTestMassiveThreadDownloader : czzMassiveThreadDownloader
@property (nonatomic, assign) NSInteger startCount;
@end

@implementation CZTestMassiveThreadDownloader
- (void)start {
    self.startCount += 1;
}
@end

@interface CZMassiveTestDelegate : NSObject <czzMassiveThreadDownloaderDelegate>
@property (nonatomic, assign) BOOL completed;
@property (nonatomic, assign) BOOL success;
@property (nonatomic, strong) NSArray *threads;
@end

@implementation CZMassiveTestDelegate
- (void)threadDownloaderStateChanged:(czzThreadDownloader *)downloader {
}
- (void)threadDownloaderCompleted:(czzThreadDownloader *)downloader success:(BOOL)success downloadedThreads:(NSArray *)threads error:(NSError *)error {
}
- (void)massiveDownloader:(czzMassiveThreadDownloader *)downloader success:(BOOL)success downloadedThreads:(NSArray *)threads errors:(NSArray *)errors {
    self.completed = YES;
    self.success = success;
    self.threads = threads;
}
@end

@interface CZTestingThreadViewManager : czzThreadViewManager
@property (nonatomic, strong) CZTestMassiveThreadDownloader *createdDownloader;
@end

@implementation CZTestingThreadViewManager
- (czzMassiveThreadDownloader *)massiveDownloaderForForum:(czzForum *)forum thread:(czzThread *)thread {
    self.createdDownloader = [[CZTestMassiveThreadDownloader alloc] initWithForum:forum andThread:thread];
    return self.createdDownloader;
}
@end

@interface czzMassiveThreadDownloaderTest : XCTestCase <czzMassiveThreadDownloaderDelegate>
@property (nonatomic, strong) czzMassiveThreadDownloader *massiveDownloader;
@property (nonatomic, strong) XCTestExpectation *expectation;
@end

@implementation czzMassiveThreadDownloaderTest

- (void)setUp {
    [super setUp];
    // Put setup code here. This method is called before the invocation of each test method in the class.
}

- (void)tearDown {
    // Put teardown code here. This method is called after the invocation of each test method in the class.
    [super tearDown];
}

- (void)testMassiveDownloader {
    self.expectation = [self expectationWithDescription:@""];
    // Use thie thread: 4214593
    self.massiveDownloader = [[czzMassiveThreadDownloader alloc] initWithForum:nil
                                                                     andThread:[[czzThread alloc] initWithParentID:4214593]];
    self.massiveDownloader.delegate = self;
    [self.massiveDownloader start];
    [self waitForExpectationsWithTimeout:120 handler:nil];
}

#pragma mark - czzMassiveThreadDownloaderDelegate
- (void)threadDownloaderDownloadUpdated:(czzThreadDownloader *)downloader progress:(CGFloat)progress {
    XCTAssert(downloader.parentThread.responseCount == 66);
}

- (void)pageNumberUpdated:(NSInteger)currentPage allPage:(NSInteger)allPage {
    DLog(@"%ld - %ld - %ld", (long)currentPage, (long)allPage, (long)self.massiveDownloader.pageNumber);
    XCTAssert(currentPage == self.massiveDownloader.pageNumber);
    XCTAssert(allPage == 4);
}

- (void)massiveDownloader:(czzMassiveThreadDownloader *)downloader success:(BOOL)success downloadedThreads:(NSArray *)threads errors:(NSArray *)errors {
    XCTAssert(success);
    XCTAssert(threads.count == downloader.parentThread.responseCount);
    XCTAssert(errors.count == 0);
    [self.expectation fulfill];
}

- (void)massiveDownloaderUpdated:(czzMassiveThreadDownloader *)downloader {
    XCTAssert(downloader == self.massiveDownloader);
}

- (NSArray<czzThread *> *)repliesWithCount:(NSInteger)count {
    NSMutableArray<czzThread *> *replies = [NSMutableArray new];
    for (NSInteger index = 0; index < count; index++) {
        czzThread *thread = [czzThread new];
        thread.ID = 700000 + index;
        thread.content = [[NSAttributedString alloc] initWithString:@"reply"];
        [replies addObject:thread];
    }
    return replies;
}

- (void)testPOPaginationStopsOnShortOrEmptyPage {
    czzThread *parent = [czzThread new];
    parent.ID = 52752005;
    parent.responseCount = 10000;
    for (NSNumber *replyCount in @[@18, @0]) {
        CZTestMassiveThreadDownloader *downloader = [[CZTestMassiveThreadDownloader alloc] initWithForum:nil andThread:parent];
        downloader.usePOEndpoint = YES;
        downloader.pageNumber = 1;
        CZMassiveTestDelegate *delegate = [CZMassiveTestDelegate new];
        downloader.delegate = delegate;
        [downloader subThreadProcessedForThread:nil
                                                :parent
                                                :[self repliesWithCount:replyCount.integerValue]
                                                :YES];
        XCTAssertEqual(downloader.startCount, 0, @"a short/empty PO page is the last page");
        XCTAssertTrue(delegate.completed);
        XCTAssertTrue(delegate.success);
        XCTAssertFalse(downloader.isDownloading);
    }
}

- (void)testPOPaginationContinuesOnFullPage {
    czzThread *parent = [czzThread new];
    parent.ID = 52752005;
    parent.responseCount = 10000;
    CZTestMassiveThreadDownloader *downloader = [[CZTestMassiveThreadDownloader alloc] initWithForum:nil andThread:parent];
    downloader.usePOEndpoint = YES;
    downloader.pageNumber = 1;
    CZMassiveTestDelegate *delegate = [CZMassiveTestDelegate new];
    downloader.delegate = delegate;
    [downloader subThreadProcessedForThread:nil
                                            :parent
                                            :[self repliesWithCount:19]
                                            :YES];
    XCTAssertEqual(downloader.startCount, 1);
    XCTAssertEqual(downloader.pageNumber, 2);
    XCTAssertFalse(delegate.completed);
}

- (void)testThreadViewManagerLoadAllCopiesPOEndpointFlag {
    czzThread *thread = [czzThread new];
    thread.ID = 52752005;
    thread.responseCount = 100;
    CZTestingThreadViewManager *manager = [[CZTestingThreadViewManager alloc] initWithParentThread:thread andForum:nil];
    manager.shouldUseServerSidePOFilter = YES;
    [manager loadAll];
    XCTAssertNotNil(manager.createdDownloader);
    XCTAssertTrue(manager.createdDownloader.usePOEndpoint);
    XCTAssertEqual(manager.createdDownloader.pageNumber, 1);
}

@end
