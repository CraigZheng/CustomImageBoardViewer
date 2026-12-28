//
//  czzThreadTest.m
//  CustomImageBoardViewer
//
//  Created by Craig on 11/12/2015.
//  Copyright © 2015 Craig. All rights reserved.
//

#import <XCTest/XCTest.h>

#import "czzThread.h"
#import "czzMenuEnabledTableViewCell.h"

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

- (void)testSpoilersStayHiddenInRenderedCellsAndResetOnReuse {
    NSDictionary *dictionary = @{
        @"id": @69990002,
        @"fid": @4,
        @"ReplyCount": @0,
        @"now": @"2026-12-25(五)10:00:00",
        @"user_hash": @"abc1234",
        @"title": @"spoiler test",
        @"content": @"前 [h]秘密内容[/h] 后"
    };
    czzThread *thread = [[czzThread alloc] initWithJSONDictionary:dictionary];
    XCTAssertNotNil(thread);
    czzMenuEnabledTableViewCell *cell = [czzMenuEnabledTableViewCell threadCell];
    cell.thread = thread;
    [cell renderContent];

    NSAttributedString *rendered = cell.contentLabel.attributedText;
    NSRange secretRange = [rendered.string rangeOfString:@"秘密内容"];
    XCTAssertNotEqual(secretRange.location, NSNotFound);
    UIColor *foreground = [rendered attribute:NSForegroundColorAttributeName atIndex:secretRange.location effectiveRange:NULL];
    UIColor *background = [rendered attribute:NSBackgroundColorAttributeName atIndex:secretRange.location effectiveRange:NULL];
    XCTAssertNotNil(foreground);
    XCTAssertNotNil(background);
    XCTAssertTrue([foreground isEqual:background], @"spoiler foreground and background must match so it stays hidden");
    XCTAssertNotNil([rendered attribute:kCZThreadSpoilerAttributeName atIndex:secretRange.location effectiveRange:NULL]);

    NSRange normalRange = [rendered.string rangeOfString:@"前"];
    XCTAssertNotEqual(normalRange.location, NSNotFound);
    XCTAssertNil([rendered attribute:NSBackgroundColorAttributeName atIndex:normalRange.location effectiveRange:NULL]);

    XCTAssertTrue([cell revealSpoilerAtCharacterIndex:secretRange.location]);
    rendered = cell.contentLabel.attributedText;
    XCTAssertNil([rendered attribute:NSBackgroundColorAttributeName atIndex:secretRange.location effectiveRange:NULL],
                 @"revealed spoiler must lose its concealed background");
    UIColor *revealedForeground = [rendered attribute:NSForegroundColorAttributeName atIndex:secretRange.location effectiveRange:NULL];
    XCTAssertNotNil(revealedForeground);

    // Reusing the cell resets any revealed spoiler.
    [cell prepareForReuse];
    [cell renderContent];
    rendered = cell.contentLabel.attributedText;
    foreground = [rendered attribute:NSForegroundColorAttributeName atIndex:secretRange.location effectiveRange:NULL];
    background = [rendered attribute:NSBackgroundColorAttributeName atIndex:secretRange.location effectiveRange:NULL];
    XCTAssertNotNil(background);
    XCTAssertTrue([foreground isEqual:background]);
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
