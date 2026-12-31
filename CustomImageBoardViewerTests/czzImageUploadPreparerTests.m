//
//  czzImageUploadPreparerTests.m
//  CustomImageBoardViewerTests
//

#import <XCTest/XCTest.h>
#import <ImageIO/ImageIO.h>
#import "czzImageUploadPreparer.h"
#import "czzPost.h"
#import "czzPostSender.h"

@interface czzPostSender (CZImageUploadTesting)
- (NSMutableURLRequest *)createMutableURLRequestWithURL:(NSURL *)url;
@end

@interface czzImageUploadPreparerTests : XCTestCase
@end

@implementation czzImageUploadPreparerTests

- (NSData *)testImagePNG {
    NSString *path = [[NSBundle bundleForClass:self.class] pathForResource:@"test_image" ofType:@"png"];
    XCTAssertNotNil(path);
    return [NSData dataWithContentsOfFile:path];
}

- (void)testSniffsTrueFormatsFromMagicBytes {
    NSData *png = [self testImagePNG];
    XCTAssertEqualObjects([czzImageUploadPreparer formatForImageData:png], @"png");

    unsigned char jpeg[] = {0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10};
    XCTAssertEqualObjects([czzImageUploadPreparer formatForImageData:[NSData dataWithBytes:jpeg length:sizeof(jpeg)]], @"jpeg");

    NSData *gif = [[NSData alloc] initWithBase64EncodedString:@"R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==" options:0];
    XCTAssertEqualObjects([czzImageUploadPreparer formatForImageData:gif], @"gif");

    unsigned char webp[] = {'R','I','F','F', 0,0,0,0, 'W','E','B','P'};
    XCTAssertEqualObjects([czzImageUploadPreparer formatForImageData:[NSData dataWithBytes:webp length:sizeof(webp)]], @"webp");

    unsigned char bmp[] = {'B','M', 0,0,0,0};
    XCTAssertEqualObjects([czzImageUploadPreparer formatForImageData:[NSData dataWithBytes:bmp length:sizeof(bmp)]], @"bmp");

    unsigned char heic[] = {0,0,0,24, 'f','t','y','p', 'h','e','i','c'};
    XCTAssertEqualObjects([czzImageUploadPreparer formatForImageData:[NSData dataWithBytes:heic length:sizeof(heic)]], @"heic");

    unsigned char avif[] = {0,0,0,24, 'f','t','y','p', 'a','v','i','f'};
    XCTAssertEqualObjects([czzImageUploadPreparer formatForImageData:[NSData dataWithBytes:avif length:sizeof(avif)]], @"avif");

    XCTAssertEqualObjects([czzImageUploadPreparer formatForImageData:[@"hello" dataUsingEncoding:NSUTF8StringEncoding]], @"unknown");
}

- (void)testPNGAndJPEGPassThroughUnderByteLimit {
    NSData *png = [self testImagePNG];
    XCTAssertLessThan(png.length, kCzzMaxUploadImageBytes);
    czzPreparedImage *preparedPNG = [czzImageUploadPreparer prepareImageData:png];
    XCTAssertNotNil(preparedPNG);
    XCTAssertTrue(preparedPNG.passthrough);
    XCTAssertFalse(preparedPNG.converted);
    XCTAssertFalse(preparedPNG.resized);
    XCTAssertEqualObjects(preparedPNG.format, @"png");
    XCTAssertEqualObjects([czzImageUploadPreparer formatForImageData:preparedPNG.data], @"png");
    XCTAssertEqual([UIImage imageWithData:preparedPNG.data].size.width, [UIImage imageWithData:png].size.width);

    UIImage *image = [UIImage imageWithData:png];
    NSData *jpeg = UIImageJPEGRepresentation(image, 0.9);
    XCTAssertLessThan(jpeg.length, kCzzMaxUploadImageBytes);
    czzPreparedImage *preparedJPEG = [czzImageUploadPreparer prepareImageData:jpeg];
    XCTAssertTrue(preparedJPEG.passthrough);
    XCTAssertEqualObjects(preparedJPEG.format, @"jpeg");
    XCTAssertEqualObjects([czzImageUploadPreparer formatForImageData:preparedJPEG.data], @"jpeg");
    XCTAssertEqual([UIImage imageWithData:preparedJPEG.data].size.height, image.size.height);
}

- (void)testGIFIsNeverModified {
    NSData *gif = [[NSData alloc] initWithBase64EncodedString:@"R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==" options:0];
    czzPreparedImage *prepared = [czzImageUploadPreparer prepareImageData:gif maxBytes:kCzzMaxUploadImageBytes];
    XCTAssertNotNil(prepared);
    XCTAssertTrue(prepared.passthrough);
    XCTAssertFalse(prepared.resized);
    XCTAssertEqualObjects(prepared.format, @"gif");
    XCTAssertEqualObjects(prepared.data, gif);
}

- (void)testOversizedGIFReturnsClearError {
    NSData *gif = [[NSData alloc] initWithBase64EncodedString:@"R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==" options:0];
    NSMutableData *oversized = [NSMutableData dataWithData:gif];
    [oversized increaseLengthBy:kCzzMaxUploadImageBytes];
    XCTAssertGreaterThan(oversized.length, kCzzMaxUploadImageBytes);
    NSError *error = nil;
    czzPreparedImage *prepared = [czzImageUploadPreparer prepareImageData:oversized maxBytes:kCzzMaxUploadImageBytes error:&error];
    XCTAssertNil(prepared);
    XCTAssertNotNil(error);
    XCTAssertEqual(error.code, czzImageUploadErrorGIFTooLarge);
    XCTAssertTrue([error.localizedDescription containsString:@"GIF"]);
}

- (void)testPNGAndJPEGPassthroughStripsGPSAndCameraMetadata {
    NSData *png = [self testImagePNG];
    UIImage *image = [UIImage imageWithData:png];
    NSMutableData *jpegWithMetadata = [NSMutableData data];
    CGImageDestinationRef destination = CGImageDestinationCreateWithData((__bridge CFMutableDataRef)jpegWithMetadata,
                                                                         CFSTR("public.jpeg"), 1, NULL);
    XCTAssertTrue(destination != NULL);
    NSDictionary *properties = @{
        (id)kCGImagePropertyGPSDictionary: @{
            (id)kCGImagePropertyGPSLatitude: @37.7749,
            (id)kCGImagePropertyGPSLatitudeRef: @"N",
            (id)kCGImagePropertyGPSLongitude: @(-122.4194),
            (id)kCGImagePropertyGPSLongitudeRef: @"W"
        },
        (id)kCGImagePropertyExifDictionary: @{
            (id)kCGImagePropertyExifDateTimeOriginal: @"2026:12:25 10:00:00"
        },
        (id)kCGImagePropertyTIFFDictionary: @{
            (id)kCGImagePropertyTIFFMake: @"SecretCamera",
            (id)kCGImagePropertyTIFFModel: @"SecretModel"
        }
    };
    CGImageDestinationAddImage(destination, image.CGImage, (__bridge CFDictionaryRef)properties);
    XCTAssertTrue(CGImageDestinationFinalize(destination));
    CFRelease(destination);

    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)jpegWithMetadata, NULL);
    XCTAssertTrue(source != NULL);
    NSDictionary *sourceProperties = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source, 0, NULL));
    CFRelease(source);
    XCTAssertNotNil(sourceProperties[(id)kCGImagePropertyGPSDictionary], @"test fixture should carry GPS metadata");

    czzPreparedImage *preparedJPEG = [czzImageUploadPreparer prepareImageData:jpegWithMetadata];
    XCTAssertNotNil(preparedJPEG);
    XCTAssertEqualObjects(preparedJPEG.format, @"jpeg");
    XCTAssertTrue(preparedJPEG.passthrough);
    CGImageSourceRef strippedSource = CGImageSourceCreateWithData((__bridge CFDataRef)preparedJPEG.data, NULL);
    XCTAssertTrue(strippedSource != NULL);
    NSDictionary *strippedProperties = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(strippedSource, 0, NULL));
    CFRelease(strippedSource);
    XCTAssertNotNil(strippedProperties);
    XCTAssertNil(strippedProperties[(id)kCGImagePropertyGPSDictionary]);
    XCTAssertNil([strippedProperties[(id)kCGImagePropertyExifDictionary] objectForKey:(id)kCGImagePropertyExifDateTimeOriginal]);
    XCTAssertNil([strippedProperties[(id)kCGImagePropertyTIFFDictionary] objectForKey:(id)kCGImagePropertyTIFFMake]);
    XCTAssertNil([strippedProperties[(id)kCGImagePropertyTIFFDictionary] objectForKey:(id)kCGImagePropertyTIFFModel]);

    czzPreparedImage *preparedPNG = [czzImageUploadPreparer prepareImageData:png];
    XCTAssertNotNil(preparedPNG);
    XCTAssertEqualObjects(preparedPNG.format, @"png");
    CGImageSourceRef pngSource = CGImageSourceCreateWithData((__bridge CFDataRef)preparedPNG.data, NULL);
    XCTAssertTrue(pngSource != NULL);
    NSDictionary *pngProperties = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(pngSource, 0, NULL));
    CFRelease(pngSource);
    XCTAssertNotNil(pngProperties);
    XCTAssertNil(pngProperties[(id)kCGImagePropertyGPSDictionary]);
    XCTAssertNil([pngProperties[(id)kCGImagePropertyExifDictionary] objectForKey:(id)kCGImagePropertyExifDateTimeOriginal]);
}

- (void)testOversizedPNGIsResizedUnderLimit {
    NSData *png = [self testImagePNG];
    NSUInteger tinyLimit = 60000;
    czzPreparedImage *prepared = [czzImageUploadPreparer prepareImageData:png maxBytes:tinyLimit];
    XCTAssertNotNil(prepared);
    XCTAssertTrue(prepared.resized);
    XCTAssertLessThanOrEqual(prepared.data.length, tinyLimit);
    XCTAssertEqualObjects(prepared.format, @"png");
    UIImage *resizedImage = [UIImage imageWithData:prepared.data];
    XCTAssertNotNil(resizedImage);
    XCTAssertLessThan(resizedImage.size.width, 720);
}

- (void)testOversizedJPEGIsCompressedUnderLimit {
    UIImage *image = [UIImage imageWithData:[self testImagePNG]];
    NSData *jpeg = UIImageJPEGRepresentation(image, 1.0);
    NSUInteger tinyLimit = 40000;
    czzPreparedImage *prepared = [czzImageUploadPreparer prepareImageData:jpeg maxBytes:tinyLimit];
    XCTAssertNotNil(prepared);
    XCTAssertLessThanOrEqual(prepared.data.length, tinyLimit);
    XCTAssertEqualObjects(prepared.format, @"jpeg");
    XCTAssertNotNil([UIImage imageWithData:prepared.data]);
}

- (void)testBMPConvertsToPNG {
    NSData *bmp = [[NSData alloc] initWithBase64EncodedString:@"Qk1GAAAAAAAAADYAAAAoAAAAAgAAAAIAAAABABgAAAAAABAAAAATCwAAEwsAAAAAAAAAAAAAAAD/AAD/AAAAAP8AAP8AAA==" options:0];
    XCTAssertEqualObjects([czzImageUploadPreparer formatForImageData:bmp], @"bmp");
    czzPreparedImage *prepared = [czzImageUploadPreparer prepareImageData:bmp];
    XCTAssertNotNil(prepared, @"BMP should be decodable and converted");
    XCTAssertTrue(prepared.converted);
    XCTAssertEqualObjects(prepared.format, @"png");
    XCTAssertEqualObjects([czzImageUploadPreparer formatForImageData:prepared.data], @"png");
    XCTAssertNotNil([UIImage imageWithData:prepared.data]);
}

- (void)testPostSenderHeadersAndWaterFlag {
    czzPostSender *sender = [czzPostSender new];
    NSURL *url = [NSURL URLWithString:@"https://www.nmbxd1.com/Home/Forum/doReplyThread.html"];
    NSMutableURLRequest *request = [sender createMutableURLRequestWithURL:url];
    XCTAssertEqualObjects([request valueForHTTPHeaderField:@"Accept-Language"], @"zh-CN,zh;q=0.9");
    XCTAssertEqualObjects([request valueForHTTPHeaderField:@"Referer"], @"https://www.nmbxd1.com/Forum");

    NSData *png = [self testImagePNG];
    czzPost *post = [czzPost new];
    post.content = @"hello";
    post.imgData = png;
    post.imageFormat = @"png";
    post.watermark = YES;
    NSData *body = [post makeRequestBody];
    XCTAssertNotNil(body);
    NSData *waterField = [@"name=\"water\"\r\n\r\ntrue" dataUsingEncoding:NSUTF8StringEncoding];
    XCTAssertNotEqual([body rangeOfData:waterField options:0 range:NSMakeRange(0, body.length)].location, NSNotFound);
    NSData *imageTypeField = [@"Content-Type: image/png" dataUsingEncoding:NSUTF8StringEncoding];
    XCTAssertNotEqual([body rangeOfData:imageTypeField options:0 range:NSMakeRange(0, body.length)].location, NSNotFound);

    czzPost *textOnly = [czzPost new];
    textOnly.content = @"hello";
    NSData *textBody = [textOnly makeRequestBody];
    NSData *waterKey = [@"water=" dataUsingEncoding:NSUTF8StringEncoding];
    XCTAssertEqual([textBody rangeOfData:waterKey options:0 range:NSMakeRange(0, textBody.length)].location, NSNotFound);
}

- (void)testTextOnlyPostBodyIsMultipartAndPreservesReservedCharacters {
    czzForum *forum = [czzForum new];
    forum.forumID = 4;
    czzPostSender *sender = [czzPostSender new];
    sender.forum = forum;
    sender.name = @"N&me";
    sender.email = @"sage";
    sender.title = @"T=1";
    sender.content = @"a&b=c+d%25\n第二行";

    NSMutableURLRequest *request = [sender createMutableURLRequestWithURL:[NSURL URLWithString:@"https://example.com/"]];
    XCTAssertTrue([[request valueForHTTPHeaderField:@"Content-Type"] hasPrefix:@"multipart/form-data;"]);

    czzPost *post = [sender valueForKey:@"myPost"];
    NSData *body = [post makeRequestBody];
    XCTAssertNotNil(body);
    NSString *bodyString = [[NSString alloc] initWithData:body encoding:NSUTF8StringEncoding];
    XCTAssertTrue([bodyString containsString:@"name=\"content\"\r\n\r\na&b=c+d%25\n第二行\r\n"]);
    XCTAssertTrue([bodyString containsString:@"name=\"name\"\r\n\r\nN&me\r\n"]);
    XCTAssertTrue([bodyString containsString:@"name=\"title\"\r\n\r\nT=1\r\n"]);
    XCTAssertTrue([bodyString containsString:@"name=\"email\"\r\n\r\nsage\r\n"]);

    NSUInteger fidCount = 0;
    NSRange searchRange = NSMakeRange(0, bodyString.length);
    while (searchRange.location < bodyString.length) {
        NSRange found = [bodyString rangeOfString:@"name=\"fid\"" options:0 range:searchRange];
        if (found.location == NSNotFound) {
            break;
        }
        fidCount += 1;
        searchRange.location = NSMaxRange(found);
        searchRange.length = bodyString.length - searchRange.location;
    }
    XCTAssertEqual(fidCount, 1u, @"fid must not be duplicated");
    XCTAssertFalse([bodyString containsString:@"name=\"water\""]);
}

- (void)testPostRejectsContentOverFiveHundredCharacters {
    czzPost *post = [czzPost new];
    post.content = [@"" stringByPaddingToLength:501 withString:@"a" startingAtIndex:0];
    XCTAssertFalse([post isReady]);
    XCTAssertNil([post makeRequestBody]);
}

@end
