//
//  czzImageUploadPreparer.h
//  CustomImageBoardViewer
//
//  Prepares picked image bytes for upload under the current 2048 KB limit:
//  sniffs the true format, passes through PNG/JPEG under the byte limit and
//  GIFs untouched, converts unsupported static formats to PNG, and only
//  re-encodes/downscales when a static image exceeds the byte limit.
//

#import <Foundation/Foundation.h>

extern NSUInteger const kCzzMaxUploadImageBytes;
extern NSString * const kCzzImageUploadErrorDomain;

typedef NS_ENUM(NSInteger, czzImageUploadErrorCode) {
    czzImageUploadErrorUnreadable = 1,
    czzImageUploadErrorGIFTooLarge = 2,
    czzImageUploadErrorTooLarge = 3
};

@interface czzPreparedImage : NSObject
@property (nonatomic, strong) NSData *data;
// "png", "jpeg" or "gif" — the format actually uploaded.
@property (nonatomic, copy) NSString *format;
// Detected source format, or "unknown" when the magic bytes are not recognised.
@property (nonatomic, copy) NSString *sourceFormat;
@property (nonatomic, assign) BOOL passthrough;
@property (nonatomic, assign) BOOL converted;
@property (nonatomic, assign) BOOL resized;
@end

@interface czzImageUploadPreparer : NSObject

// Returns one of png/jpeg/gif/webp/bmp/tiff/heic/avif/unknown from magic bytes.
+ (NSString *)formatForImageData:(NSData *)data;

+ (czzPreparedImage *)prepareImageData:(NSData *)data;
+ (czzPreparedImage *)prepareImageData:(NSData *)data maxBytes:(NSUInteger)maxBytes;
+ (czzPreparedImage *)prepareImageData:(NSData *)data maxBytes:(NSUInteger)maxBytes error:(NSError **)error;

@end
