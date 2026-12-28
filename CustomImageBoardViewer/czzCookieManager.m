//
//  czzCookieManager.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 25/01/2015.
//  Copyright (c) 2015 Craig. All rights reserved.
//

#import "czzCookieManager.h"
#import "czzSettingsCentre.h"
#import "czzAppDelegate.h"
#import "czzACTokenUtil.h"
#import "czzURLDownloader.h"

@interface czzCookieManager() <czzURLDownloaderProtocol>
@property (nonatomic, strong) NSHTTPCookieStorage *cookieStorage;
@property (nonatomic, strong) NSMutableArray *acCookies;
@property (nonatomic, readonly) NSString *archiveFilePath;
@property (nonatomic, readonly) NSString *inUseFilePath;
- (NSURL *)storageURLForCookie:(NSHTTPCookie *)cookie preferredURL:(NSURL *)url;
@end

@implementation czzCookieManager

//http://ano-zhai-so.n1.yun.tf:8999/Home/Api/getCookie
-(instancetype)init {
    self = [super init];
    if (self) {
        // On init, check the cache folder and files.
        // Always make sure the archive file exists, and can be read when the phone is locked.
        NSFileManager *manager = [NSFileManager defaultManager];
        NSError *error;
        if (![manager fileExistsAtPath:self.cookieFolder]){
            [manager createDirectoryAtPath:self.cookieFolder
               withIntermediateDirectories:NO
                                attributes:@{NSFileProtectionKey:NSFileProtectionNone}
                                     error:nil];
            DDLogDebug(@"Create document folder: %@", self.cookieFolder);
        } else {
            [manager setAttributes:@{NSFileProtectionKey:NSFileProtectionNone}
                      ofItemAtPath:self.cookieFolder
                             error:&error];
        }
        if (error) {
            DLog(@"%@", error);
        }
        // In use file.
        // Always make sure the archive file exists, and can be read when the phone is locked.
        if ([manager fileExistsAtPath:self.inUseFilePath]) {
            [manager setAttributes:@{NSFileProtectionKey:NSFileProtectionNone}
                      ofItemAtPath:self.inUseFilePath
                             error:&error];
        } else {
            DLog(@"Need to create cache file at path: %@", self.inUseFilePath);
            [[NSFileManager defaultManager] createFileAtPath:self.inUseFilePath
                                                    contents:nil
                                                  attributes:@{NSFileProtectionKey:NSFileProtectionNone}];
        }
        // Archive file.
        if ([manager fileExistsAtPath:self.archiveFilePath]) {
            [manager setAttributes:@{NSFileProtectionKey:NSFileProtectionNone}
                      ofItemAtPath:self.archiveFilePath
                             error:&error];
        } else {
            DLog(@"Need to create file at path: %@", self.archiveFilePath);
            [[NSFileManager defaultManager] createFileAtPath:self.archiveFilePath
                                                    contents:nil
                                                  attributes:@{NSFileProtectionKey:NSFileProtectionNone}];
        }
        
        self.archivedCookies = [NSMutableArray new];
        [self restoreArchivedCookies];
        [self getCookieIfHungry];
        
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(handleDidEnterBackgroundNotification)
                                                     name:UIApplicationDidEnterBackgroundNotification
                                                   object:nil];
    }
    
    return self;
}

#pragma mark - Life cycle.
- (void)handleDidEnterBackgroundNotification {
    [self saveCurrentState];
}

-(void)getCookieIfHungry {
  if (self.acCookies.count > 0) {
    DDLogDebug(@"%s: no need for anymore cookies.", __PRETTY_FUNCTION__);
    return;
  }
  DDLogDebug(@"current cookie empty, try to eat a cookie");
  NSString *getCookieURLString = [[settingCentre bt_isle_host] stringByAppendingPathComponent:[NSString stringWithFormat:@"/Home/Api/getCookie?deviceid=%@", [UIDevice currentDevice].identifierForVendor.UUIDString]];
  
  czzURLDownloader *urlDownloader = [[czzURLDownloader alloc] initWithTargetURL:[NSURL URLWithString:getCookieURLString] delegate:self startNow:YES shouldUseDefaultCookit:NO];
  [urlDownloader start];
}

-(void)setACCookie:(NSHTTPCookie *)cookie ForURL:(NSURL *)url {
    if (!cookie)
    {
        DDLogDebug(@"incoming cookie is nil");
        return;
    }
    DDLogDebug(@"Set in use cookie:");
    DDLogDebug(@"Cookie: %@", cookie);
    DDLogDebug(@"URL: %@", url);
    NSURL *storageURL = [self storageURLForCookie:cookie preferredURL:url];
    if (!storageURL) {
        DDLogDebug(@"Unable to derive a storage URL for cookie %@", cookie);
        return;
    }
    [self.cookieStorage setCookies:@[cookie]
                            forURL:storageURL
                   mainDocumentURL:nil];
    [self saveCurrentState];
}

-(void)deleteCookie:(NSHTTPCookie *)cookie {
    [self.cookieStorage deleteCookie:cookie];
    [self saveCurrentState];
}

-(NSArray *)currentACCookies {
    return [self.acCookies copy];
}

-(NSHTTPCookie *)currentInUseCookie {
  NSArray *acCookies = [self.cookieStorage cookiesForURL:[NSURL URLWithString:[settingCentre ac_isle_host]]];
  NSArray *btCookies = [self.cookieStorage cookiesForURL:[NSURL URLWithString:[settingCentre bt_isle_host]]];
  NSHTTPCookie *inUseCookie;
  for (NSHTTPCookie *cookie in [acCookies arrayByAddingObjectsFromArray:btCookies]) {
    if ([cookie.name.lowercaseString isEqualToString:cookieName.lowercaseString]) {
      inUseCookie = cookie;
      break;
    }
  }
  // Cookies can also arrive for a host whose URL differs from the two island
  // defaults (for example https vs http, or a saved custom host). Fall back to
  // the shared cookie store so imported cookies are not counted as missing.
  if (!inUseCookie && settingCentre.activeHost.length) {
    NSURL *activeURL = [NSURL URLWithString:settingCentre.activeHost];
    for (NSHTTPCookie *cookie in [self.cookieStorage cookiesForURL:activeURL]) {
      if ([cookie.name.lowercaseString isEqualToString:cookieName.lowercaseString]) {
        inUseCookie = cookie;
        break;
      }
    }
  }
  if (!inUseCookie) {
    for (NSHTTPCookie *cookie in [self.cookieStorage cookies]) {
      if ([cookie.name.lowercaseString isEqualToString:cookieName.lowercaseString]) {
        inUseCookie = cookie;
        break;
      }
    }
  }
  return inUseCookie;
}

-(BOOL)addValueAsCookie:(NSString *)cookieValue {
    return [self addValueAsCookie:cookieValue name:nil];
}

+ (NSString *)normalizedUserhashValueFromInput:(NSString *)input {
    if (![input isKindOfClass:[NSString class]]) {
        return nil;
    }
    NSString *value = [input stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!value.length) {
        return nil;
    }
    // Accept either the bare userhash value or a copied cookie header such as
    // "userhash=AbC123; path=/".
    NSRange userhashRange = [value rangeOfString:@"userhash=" options:NSCaseInsensitiveSearch];
    if (userhashRange.location != NSNotFound) {
        value = [value substringFromIndex:NSMaxRange(userhashRange)];
        NSRange end = [value rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@";\r\n"]];
        if (end.location != NSNotFound) {
            value = [value substringToIndex:end.location];
        }
    }
    value = [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (value.length >= 2 &&
        (( [value hasPrefix:@"\""] && [value hasSuffix:@"\""]) ||
         ( [value hasPrefix:@"'"] && [value hasSuffix:@"'"]))) {
        value = [value substringWithRange:NSMakeRange(1, value.length - 2)];
    }
    value = [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!value.length || value.length > 512) {
        return nil;
    }
    NSCharacterSet *whitespace = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    if ([value rangeOfCharacterFromSet:whitespace].location != NSNotFound) {
        return nil;
    }
    return value;
}

-(BOOL)addValueAsCookie:(NSString *)cookieValue name:(NSString *)name {
    NSString *normalizedValue = [czzCookieManager normalizedUserhashValueFromInput:cookieValue];
    if (!normalizedValue.length) {
        return NO;
    }
    NSString *host = settingCentre.activeHost.length ? settingCentre.activeHost : settingCentre.ac_isle_host;
    NSURL *url = [NSURL URLWithString:host];
    if (!url.host.length) {
        return NO;
    }
    NSString *trimmedName = [name stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSHTTPCookie *newCookie = [czzACTokenUtil createCookieWithValue:normalizedValue
                                                           comment:trimmedName.length ? trimmedName : nil
                                                             forURL:url];
    if (newCookie) {
        [self archiveCookie:newCookie];
        [self setACCookie:newCookie ForURL:url];
        return YES;
    }
    return NO;
}

-(void)archiveCookie:(NSHTTPCookie *)cookie {
    [self.archivedCookies addObject:cookie];
    [self saveCurrentState];
}

-(void)deleteArchiveCookie:(NSHTTPCookie *)cookie {
    [self.archivedCookies removeObject:cookie];
    [self saveCurrentState];
}

-(void)saveCurrentState {
    [NSKeyedArchiver archiveRootObject:self.archivedCookies toFile:self.archiveFilePath];
    if (self.currentInUseCookie) {
        [NSKeyedArchiver archiveRootObject:self.currentInUseCookie toFile:self.inUseFilePath];
    }
}

-(void)restoreArchivedCookies {
    // Restore the archived cookies.
    if ([[NSFileManager defaultManager] fileExistsAtPath:self.archiveFilePath]) {
        id archivedCookies = [NSKeyedUnarchiver unarchiveObjectWithFile:self.archiveFilePath];
        // Check is a non-empty array.
        if ([archivedCookies isKindOfClass:[NSMutableArray class]] &&
            [(NSMutableArray *)archivedCookies count]){
            self.archivedCookies = archivedCookies;
            DDLogDebug(@"%s: in archive", __PRETTY_FUNCTION__);
        }
    }
    // Restore the in use cookie - if the NSCookieStorage does not have an AC cookie.
    if ([[NSFileManager defaultManager] fileExistsAtPath:self.inUseFilePath] &&
        !self.currentInUseCookie) {
        NSHTTPCookie *inUseCookie = [NSKeyedUnarchiver unarchiveObjectWithFile:self.inUseFilePath];
        if ([inUseCookie isKindOfClass:[NSHTTPCookie class]]) {
            [self setACCookie:inUseCookie
                       ForURL:[NSURL URLWithString:inUseCookie.domain]];
            DDLogDebug(@"%s: in use", __PRETTY_FUNCTION__);
        }
    }
}

- (NSURL *)storageURLForCookie:(NSHTTPCookie *)cookie preferredURL:(NSURL *)url {
    if (!cookie) {
        return nil;
    }
    NSURL *candidate = url;
    if (!candidate.host.length) {
        candidate = nil;
    }
    NSString *cookieHost = cookie.domain.lowercaseString;
    if ([cookieHost hasPrefix:@"."]) {
        cookieHost = [cookieHost substringFromIndex:1];
    }
    if (candidate && cookieHost.length) {
        NSString *requestHost = candidate.host.lowercaseString;
        BOOL matches = [requestHost isEqualToString:cookieHost] ||
            [requestHost hasSuffix:[@"." stringByAppendingString:cookieHost]];
        if (!matches) {
            candidate = nil;
        }
    }
    if (!candidate && cookieHost.length) {
        NSString *scheme = cookie.isSecure ? @"https" : @"http";
        candidate = [NSURL URLWithString:[NSString stringWithFormat:@"%@://%@", scheme, cookieHost]];
    }
    if (!candidate.host.length) {
        candidate = [NSURL URLWithString:[settingCentre activeHost]];
    }
    return candidate.host.length ? candidate : nil;
}

#pragma mark - czzURLDownloaderDelegate
- (void)downloadOf:(NSURL *)url successed:(BOOL)successed result:(NSData *)downloadedData {
    NSString *result = [[NSString alloc] initWithData:downloadedData encoding:NSUTF8StringEncoding];
    if (successed && [result containsString:@"ok"]) {
        DDLogDebug(@"I ate a cookie!");
    } else {
        DDLogDebug(@"can't find a cookie to eat!");
    }

}

#pragma mark - Getters

- (NSString *)cookieFolder {
    NSString *cookieFolder = [[czzAppDelegate documentFolder] stringByAppendingPathComponent:@"Cookies"];
    return cookieFolder;
}

- (NSString *)archiveFilePath {
    NSString *archiveFilePath = [self.cookieFolder stringByAppendingPathComponent:COOKIES_ARCHIVE_FILE];
    return archiveFilePath;
}

- (NSString *)inUseFilePath {
    NSString *inUseFilePath = [self.cookieFolder stringByAppendingPathComponent:IN_USE_COOKIE_FILE];
    return inUseFilePath;
}

- (NSMutableArray *)acCookies {
    NSMutableArray *acCookies = [NSMutableArray new];
    NSArray *cookies = [self.cookieStorage cookies];
    for (NSHTTPCookie *cookie in cookies) {
        if ([cookie.name.lowercaseString isEqualToString:cookieName.lowercaseString]) {
            [acCookies addObject:cookie];
        }
    }
    DDLogDebug(@"Currently have %ld ac cookies", (long)acCookies.count);
    return acCookies;
}

- (NSHTTPCookieStorage *)cookieStorage {
    [NSHTTPCookieStorage sharedHTTPCookieStorage].cookieAcceptPolicy = NSHTTPCookieAcceptPolicyAlways;
    return [NSHTTPCookieStorage sharedHTTPCookieStorage];
}

+ (instancetype)sharedInstance
{
    // structure used to test whether the block has completed or not
    static dispatch_once_t p = 0;
    
    // initialize sharedObject as nil (first call only)
    __strong static id _sharedObject = nil;
    
    // executes a block object once and only once for the lifetime of an application
    dispatch_once(&p, ^{
        _sharedObject = [[self alloc] init];
    });
    
    // returns the same object each time
    return _sharedObject;
}

@end
