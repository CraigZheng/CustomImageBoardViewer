//
//  NSObject+NSCodingCompatibleObject.h
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 13/12/2015.
//  Copyright © 2015 Craig. All rights reserved.
//

#import <Foundation/Foundation.h>

@interface NSObject (NSCodingCompatibleObject) <NSCoding>

@end

// Existing saved data and backups use non-secure keyed archives, because several
// model classes only implement NSCoding. Keep the same format so old and new
// versions can read each other's archives.
static inline id CIVUnarchiveData(id data) {
    if (![data isKindOfClass:[NSData class]] || [(NSData *)data length] == 0) {
        return nil;
    }
    NSKeyedUnarchiver *unarchiver = [[NSKeyedUnarchiver alloc] initForReadingFromData:data error:nil];
    if (!unarchiver) {
        return nil;
    }
    unarchiver.requiresSecureCoding = NO;
    id object = nil;
    @try {
        object = [unarchiver decodeObjectForKey:NSKeyedArchiveRootObjectKey];
    } @finally {
        [unarchiver finishDecoding];
    }
    return object;
}

static inline NSData *CIVArchiveData(id object) {
    NSKeyedArchiver *archiver = [[NSKeyedArchiver alloc] initRequiringSecureCoding:NO];
    [archiver encodeObject:object forKey:NSKeyedArchiveRootObjectKey];
    [archiver finishEncoding];
    if (archiver.error) {
        return nil;
    }
    return archiver.encodedData;
}

static inline id CIVUnarchiveFile(NSString *path) {
    if (!path.length) {
        return nil;
    }
    NSData *data = [NSData dataWithContentsOfFile:path];
    return data ? CIVUnarchiveData(data) : nil;
}

static inline BOOL CIVArchiveFile(id object, NSString *path) {
    if (!path.length) {
        return NO;
    }
    NSData *data = CIVArchiveData(object);
    return data != nil && [data writeToFile:path options:NSDataWritingAtomic error:nil];
}

