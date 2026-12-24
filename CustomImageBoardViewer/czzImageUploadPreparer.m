//
//  czzImageUploadPreparer.m
//  CustomImageBoardViewer
//

#import "czzImageUploadPreparer.h"
#import <UIKit/UIKit.h>
#import <ImageIO/ImageIO.h>

NSUInteger const kCzzMaxUploadImageBytes = 2048 * 1024;

@implementation czzPreparedImage
@end

@implementation czzImageUploadPreparer

+ (NSString *)formatForImageData:(NSData *)data {
    if (data.length < 4) {
        return @"unknown";
    }
    const unsigned char *bytes = data.bytes;
    if (data.length >= 8 &&
        bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47 &&
        bytes[4] == 0x0D && bytes[5] == 0x0A && bytes[6] == 0x1A && bytes[7] == 0x0A) {
        return @"png";
    }
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
        return @"jpeg";
    }
    if (data.length >= 6 &&
        bytes[0] == 'G' && bytes[1] == 'I' && bytes[2] == 'F' &&
        bytes[3] == '8' && (bytes[4] == '7' || bytes[4] == '9') && bytes[5] == 'a') {
        return @"gif";
    }
    if (data.length >= 12 &&
        bytes[0] == 'R' && bytes[1] == 'I' && bytes[2] == 'F' && bytes[3] == 'F' &&
        bytes[8] == 'W' && bytes[9] == 'E' && bytes[10] == 'B' && bytes[11] == 'P') {
        return @"webp";
    }
    if (bytes[0] == 'B' && bytes[1] == 'M') {
        return @"bmp";
    }
    if (data.length >= 4 &&
        ((bytes[0] == 'I' && bytes[1] == 'I' && bytes[2] == 0x2A && bytes[3] == 0x00) ||
         (bytes[0] == 'M' && bytes[1] == 'M' && bytes[2] == 0x00 && bytes[3] == 0x2A))) {
        return @"tiff";
    }
    if (data.length >= 12 &&
        bytes[4] == 'f' && bytes[5] == 't' && bytes[6] == 'y' && bytes[7] == 'p') {
        NSString *brand = [[NSString alloc] initWithBytes:bytes + 8 length:4 encoding:NSASCIIStringEncoding];
        brand = brand.lowercaseString;
        if ([brand isEqualToString:@"avif"] || [brand isEqualToString:@"avis"]) {
            return @"avif";
        }
        if ([brand hasPrefix:@"hei"] || [brand hasPrefix:@"hev"] ||
            [brand isEqualToString:@"mif1"] || [brand isEqualToString:@"msf1"]) {
            return @"heic";
        }
    }
    return @"unknown";
}

+ (czzPreparedImage *)prepareImageData:(NSData *)data {
    return [self prepareImageData:data maxBytes:kCzzMaxUploadImageBytes];
}

+ (UIImage *)normalizedImageFromImage:(UIImage *)image {
    CGSize size = image.size;
    if (size.width <= 0 || size.height <= 0) {
        return nil;
    }
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
    format.scale = 1;
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext * _Nonnull context) {
        [image drawInRect:CGRectMake(0, 0, size.width, size.height)];
    }];
}

+ (UIImage *)decodedImageFromData:(NSData *)data {
    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
    if (source) {
        CGImageRef cgImage = CGImageSourceCreateImageAtIndex(source, 0, NULL);
        UIImageOrientation orientation = UIImageOrientationUp;
        NSDictionary *properties = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source, 0, NULL));
        NSNumber *orientationValue = properties[(id)kCGImagePropertyOrientation];
        if (orientationValue) {
            switch (orientationValue.integerValue) {
                case 2: orientation = UIImageOrientationUpMirrored; break;
                case 3: orientation = UIImageOrientationDown; break;
                case 4: orientation = UIImageOrientationDownMirrored; break;
                case 5: orientation = UIImageOrientationLeftMirrored; break;
                case 6: orientation = UIImageOrientationRight; break;
                case 7: orientation = UIImageOrientationRightMirrored; break;
                case 8: orientation = UIImageOrientationLeft; break;
                default: break;
            }
        }
        UIImage *image = cgImage ? [UIImage imageWithCGImage:cgImage scale:1 orientation:orientation] : nil;
        if (cgImage) {
            CGImageRelease(cgImage);
        }
        CFRelease(source);
        if (image) {
            return [self normalizedImageFromImage:image];
        }
    }
    UIImage *fallback = [UIImage imageWithData:data];
    return fallback ? [self normalizedImageFromImage:fallback] : nil;
}

+ (NSData *)encodeImage:(UIImage *)image format:(NSString *)format quality:(CGFloat)quality {
    if ([format isEqualToString:@"png"]) {
        return UIImagePNGRepresentation(image);
    }
    return UIImageJPEGRepresentation(image, quality);
}

+ (czzPreparedImage *)prepareImageData:(NSData *)data maxBytes:(NSUInteger)maxBytes {
    if (!data.length || maxBytes == 0) {
        return nil;
    }
    NSString *sourceFormat = [self formatForImageData:data];
    czzPreparedImage *result = [czzPreparedImage new];
    result.sourceFormat = sourceFormat;
    result.data = data;
    result.format = sourceFormat;

    // Animated GIFs must stay byte-identical so animation survives.
    if ([sourceFormat isEqualToString:@"gif"]) {
        result.format = @"gif";
        result.passthrough = YES;
        return result;
    }
    BOOL isPNGOrJPEG = [sourceFormat isEqualToString:@"png"] || [sourceFormat isEqualToString:@"jpeg"];
    if (isPNGOrJPEG && data.length <= maxBytes) {
        result.passthrough = YES;
        return result;
    }

    UIImage *image = [self decodedImageFromData:data];
    if (!image) {
        return nil;
    }
    NSString *targetFormat = [sourceFormat isEqualToString:@"jpeg"] ? @"jpeg" : @"png";
    result.format = targetFormat;
    result.converted = !isPNGOrJPEG;

    CGFloat quality = [targetFormat isEqualToString:@"jpeg"] ? 0.9 : 1.0;
    NSData *encoded = [self encodeImage:image format:targetFormat quality:quality];
    BOOL resized = NO;
    UIImage *working = image;
    // Try lower JPEG quality before touching dimensions.
    if ([targetFormat isEqualToString:@"jpeg"]) {
        for (CGFloat candidate = 0.75; encoded.length > maxBytes && candidate >= 0.45; candidate -= 0.15) {
            NSData *smaller = [self encodeImage:working format:targetFormat quality:candidate];
            if (smaller.length < encoded.length) {
                encoded = smaller;
            }
        }
    }
    int attempts = 0;
    while (encoded.length > maxBytes && attempts < 20) {
        attempts++;
        CGSize size = working.size;
        if (size.width <= 1 || size.height <= 1) {
            break;
        }
        CGFloat factor = 0.85;
        CGSize newSize = CGSizeMake(MAX(1, floor(size.width * factor)), MAX(1, floor(size.height * factor)));
        UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
        format.scale = 1;
        format.opaque = NO;
        UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:newSize format:format];
        working = [renderer imageWithActions:^(UIGraphicsImageRendererContext * _Nonnull context) {
            [working drawInRect:CGRectMake(0, 0, newSize.width, newSize.height)];
        }];
        resized = YES;
        encoded = [self encodeImage:working format:targetFormat quality:quality];
    }
    if (encoded.length > maxBytes) {
        return nil;
    }
    result.data = encoded;
    result.resized = resized;
    return result;
}

@end
