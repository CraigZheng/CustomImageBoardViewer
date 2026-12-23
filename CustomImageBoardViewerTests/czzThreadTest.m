//
//  czzThreadTest.m
//  CustomImageBoardViewer
//
//  Created by Craig on 11/12/2015.
//  Copyright © 2015 Craig. All rights reserved.
//

#import <XCTest/XCTest.h>

#import "czzThread.h"

@interface czzThreadTest : XCTestCase
@property (nonatomic, readonly) NSString *listingJson;
@property (nonatomic, readonly) NSString *contentJson;
@end

@implementation czzThreadTest

- (void)setUp {
    [super setUp];
    // Put setup code here. This method is called before the invocation of each test method in the class.
}

- (void)tearDown {
    // Put teardown code here. This method is called after the invocation of each test method in the class.
    [super tearDown];
}

- (void)testThreadListing {
    NSArray *jsonArray = [NSJSONSerialization JSONObjectWithData:[self.listingJson dataUsingEncoding:NSUTF8StringEncoding]
                                                         options:NSJSONReadingMutableContainers
                                                           error:nil];
    XCTAssert(jsonArray.count == 20);
    for (NSDictionary *dict in jsonArray) {
        czzThread *thread = [[czzThread alloc] initWithJSONDictionary:dict];
        XCTAssert(thread.content.length);
        XCTAssert([thread.postDateTime compare:[NSDate dateWithTimeIntervalSince1970:0]] != NSOrderedSame);
        XCTAssertTrue(thread.ID > 0);
        
    }
}

- (void)testThreadContent {
    // The live content endpoint returns one thread object with the OP fields and a
    // `Replies` array (see api-fixtures/responses/nmbxd1-thread-52752005-page1.json).
    NSDictionary *threadObject = [NSJSONSerialization JSONObjectWithData:[self.contentJson dataUsingEncoding:NSUTF8StringEncoding]
                                                               options:NSJSONReadingMutableContainers
                                                                 error:nil];
    XCTAssertTrue([threadObject isKindOfClass:[NSDictionary class]]);
    NSArray *replies = threadObject[@"Replies"];
    XCTAssertTrue([replies isKindOfClass:[NSArray class]]);
    XCTAssert(replies.count > 0);

    czzThread *parentThread = [[czzThread alloc] initWithJSONDictionary:threadObject];
    XCTAssert(parentThread.ID > 0);
    XCTAssert(parentThread.content.length);
    XCTAssert([parentThread.postDateTime compare:[NSDate dateWithTimeIntervalSince1970:0]] != NSOrderedSame);

    for (NSDictionary *dict in replies) {
        czzThread *thread = [[czzThread alloc] initWithJSONDictionary:dict];
        XCTAssert(thread.content.length);
        XCTAssert([thread.postDateTime compare:[NSDate dateWithTimeIntervalSince1970:0]] != NSOrderedSame);
        XCTAssertTrue(thread.ID > 0);
    }
}

#pragma mark - Getters

- (NSString *)listingJson {
    NSString *listingJson = [NSString stringWithContentsOfFile:[[NSBundle bundleForClass:self.class] pathForResource:@"Threads" ofType:@"json"]
                                                      encoding:NSUTF8StringEncoding
                                                         error:nil];
    return listingJson;
}

- (NSString *)contentJson {
    NSString *contentJson = [NSString stringWithContentsOfFile:[[NSBundle bundleForClass:self.class] pathForResource:@"ThreadContent" ofType:@"json"]
                                                      encoding:NSUTF8StringEncoding
                                                         error:nil];
    return contentJson;
}

@end
