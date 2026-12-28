//
//  czzThread.m
//  CustomImageBoardViewer
//
//  Created by Craig on 27/09/13.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import "czzThread.h"
#import "SMXMLDocument.h"
#import "GTMNSString+HTML.h"
#import "czzBlacklist.h"
#import "czzBlacklistEntity.h"
#import "czzImageCacheManager.h"
#import "NSString+HTML.h"
#import "czzSettingsCentre.h"
#import "czzURLDownloader.h"
#import "NSDictionary+Util.h"
#import "czzAPIClient.h"
#import "UIApplication+Util.h"
#import "CustomImageBoardViewer-Swift.h"

NSString * const kCZThreadSpoilerAttributeName = @"czzThreadSpoiler";

@interface czzThread()
@end

@implementation czzThread

-(id)init {
    self = [super init];
    if (self) {
        self.replyToList = [NSMutableArray new];
    }
    return self;
}

-(instancetype)initWithThreadID:(NSInteger)threadID {
    NSString *threadURLString = [[settingCentre quote_thread_host] stringByReplacingOccurrencesOfString:kThreadID withString:[NSString stringWithFormat:@"%ld", (long)threadID]];
    __block czzThread *thread;
    NSURL *primaryURL = [NSURL URLWithString:threadURLString];
    NSArray<NSURL *> *candidates = primaryURL ? @[primaryURL] : @[];
    NSURL *backupURL = [czzAPIClient backupURLForPrimaryURL:primaryURL];
    if (backupURL) {
        candidates = [candidates arrayByAddingObject:backupURL];
    }
    for (NSURL *candidate in candidates) {
        [czzURLDownloader sendSynchronousRequestWithURL:candidate completionHandler:^(BOOL success, NSData *downloadedData, NSError *error) {
            if (!success || thread) {
                return;
            }
            NSError *validationError = nil;
            id rawJson = [czzAPIClient JSONObjectFromData:downloadedData HTTPStatus:200 isNull:NULL error:&validationError];
            if (!validationError && [rawJson isKindOfClass:[NSDictionary class]]) {
                thread = [[czzThread alloc] initWithJSONDictionary:rawJson];
            }
        }];
        if (thread) {
            break;
        }
    }
    
    return thread;
}

+ (NSURLSessionDataTask *)fetchThreadWithID:(NSInteger)threadID
                                 completion:(void (^)(czzThread *thread, NSError *error))completion {
    return [self fetchThreadWithID:threadID
                           session:[NSURLSession sharedSession]
                        completion:completion];
}

+ (NSURLSessionDataTask *)fetchThreadWithID:(NSInteger)threadID
                                    session:(NSURLSession *)session
                                 completion:(void (^)(czzThread *thread, NSError *error))completion {
    void (^finish)(czzThread *, NSError *) = ^(czzThread *thread, NSError *error) {
        if (!completion) {
            return;
        }
        if ([NSThread isMainThread]) {
            completion(thread, error);
        } else {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(thread, error);
            });
        }
    };
    if (threadID <= 0) {
        NSError *error = [NSError errorWithDomain:czzAPIErrorDomain
                                             code:czzAPIErrorCodeInvalidJSON
                                         userInfo:@{NSLocalizedDescriptionKey: @"无效的串号"}];
        finish(nil, error);
        return nil;
    }
    NSString *threadURLString = [[settingCentre quote_thread_host]
        stringByReplacingOccurrencesOfString:kThreadID
                                  withString:[NSString stringWithFormat:@"%ld", (long)threadID]];
    NSURL *primaryURL = [NSURL URLWithString:threadURLString];
    if (!primaryURL) {
        NSError *error = [NSError errorWithDomain:czzAPIErrorDomain
                                             code:czzAPIErrorCodeInvalidJSON
                                         userInfo:@{NSLocalizedDescriptionKey: @"引用地址无效"}];
        finish(nil, error);
        return nil;
    }
    NSURLComponents *primaryComponents = [NSURLComponents componentsWithURL:primaryURL resolvingAgainstBaseURL:NO];
    NSMutableArray<NSURLQueryItem *> *queryItems = [NSMutableArray arrayWithArray:primaryComponents.queryItems ?: @[]];
    BOOL hasAppID = NO;
    BOOL hasVersion = NO;
    for (NSURLQueryItem *item in queryItems) {
        if ([item.name isEqualToString:@"appID"]) hasAppID = YES;
        if ([item.name isEqualToString:@"version"]) hasVersion = YES;
    }
    if (!hasAppID) {
        NSString *appID = [UIApplication appId];
        if (appID.length) {
            [queryItems addObject:[NSURLQueryItem queryItemWithName:@"appID" value:appID]];
        }
    }
    if (!hasVersion) {
        NSString *version = [UIApplication bundleVersion];
        if (version.length) {
            [queryItems addObject:[NSURLQueryItem queryItemWithName:@"version" value:version]];
        }
    }
    primaryComponents.queryItems = queryItems.count ? queryItems : nil;
    if (primaryComponents.URL) {
        primaryURL = primaryComponents.URL;
    }
    NSMutableArray<NSURL *> *candidates = [NSMutableArray arrayWithObject:primaryURL];
    NSURL *backupURL = [czzAPIClient backupURLForPrimaryURL:primaryURL];
    if (backupURL && ![backupURL.absoluteString isEqualToString:primaryURL.absoluteString]) {
        [candidates addObject:backupURL];
    }
    NSURLSession *activeSession = session ?: [NSURLSession sharedSession];
    __block void (^attempt)(NSUInteger) = nil;
    __block NSURLSessionDataTask *currentTask = nil;
    attempt = ^(NSUInteger index) {
        if (index >= candidates.count) {
            NSError *error = [NSError errorWithDomain:czzAPIErrorDomain
                                                 code:czzAPIErrorCodeNetwork
                                             userInfo:@{NSLocalizedDescriptionKey: @"加载失败"}];
            finish(nil, error);
            attempt = nil;
            return;
        }
        NSURL *url = candidates[index];
        NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url
                                                               cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                           timeoutInterval:20];
        request.HTTPMethod = @"GET";
        request.HTTPShouldHandleCookies = YES;
        [request setValue:@"zh-CN,zh;q=0.9" forHTTPHeaderField:@"Accept-Language"];
        currentTask = [activeSession dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *networkError) {
            NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]]
                ? [(NSHTTPURLResponse *)response statusCode] : 0;
            if (networkError && !([networkError.domain isEqualToString:NSURLErrorDomain] &&
                                  networkError.code == NSURLErrorCancelled) &&
                index + 1 < candidates.count) {
                attempt(index + 1);
                return;
            }
            if (!networkError && (status == 0 || status >= 500) && index + 1 < candidates.count) {
                attempt(index + 1);
                return;
            }
            if (networkError) {
                finish(nil, networkError);
                attempt = nil;
                return;
            }
            NSError *validationError = nil;
            id json = [czzAPIClient JSONObjectFromData:data HTTPStatus:status isNull:NULL error:&validationError];
            if (validationError) {
                finish(nil, validationError);
                attempt = nil;
                return;
            }
            if (![json isKindOfClass:[NSDictionary class]]) {
                NSError *error = [NSError errorWithDomain:czzAPIErrorDomain
                                                     code:czzAPIErrorCodeInvalidJSON
                                                 userInfo:@{NSLocalizedDescriptionKey: @"引用内容格式错误"}];
                finish(nil, error);
                attempt = nil;
                return;
            }
            czzThread *thread = [[czzThread alloc] initWithJSONDictionary:json];
            if (!thread) {
                NSError *error = [NSError errorWithDomain:czzAPIErrorDomain
                                                     code:czzAPIErrorCodeInvalidJSON
                                                 userInfo:@{NSLocalizedDescriptionKey: @"引用内容解析失败"}];
                finish(nil, error);
            } else {
                finish(thread, nil);
            }
            attempt = nil;
        }];
        [currentTask resume];
    };
    attempt(0);
    return currentTask;
}

-(instancetype)initWithParentID:(NSInteger)parentID {
    NSString *threadURLString = [[[settingCentre thread_content_host] stringByReplacingOccurrencesOfString:kParentID withString:[NSString stringWithFormat:@"%ld", (long)parentID]] stringByReplacingOccurrencesOfString:kPageNumber withString:@"1"];
    __block czzThread *thread;
    NSURL *primaryURL = [NSURL URLWithString:threadURLString];
    NSArray<NSURL *> *candidates = primaryURL ? @[primaryURL] : @[];
    NSURL *backupURL = [czzAPIClient backupURLForPrimaryURL:primaryURL];
    if (backupURL) {
        candidates = [candidates arrayByAddingObject:backupURL];
    }
    for (NSURL *candidate in candidates) {
        [czzURLDownloader sendSynchronousRequestWithURL:candidate completionHandler:^(BOOL success, NSData *downloadedData, NSError *error) {
            if (!success || thread) {
                return;
            }
            NSError *validationError = nil;
            id rawJson = [czzAPIClient JSONObjectFromData:downloadedData HTTPStatus:200 isNull:NULL error:&validationError];
            if (!validationError && [rawJson isKindOfClass:[NSDictionary class]]) {
                thread = [[czzThread alloc] initWithJSONDictionary:rawJson];
            }
        }];
        if (thread) {
            break;
        }
    }
    
    return thread;
}

/*
 "id": "185934",
 "img": "2015-03-08/54fbc263e793f",
 "ext": ".jpg",
 "now": "2015-03-08(日)11:30:43",
 "userid": "Xr4haKp",
 "name": "ATM",
 "email": "",
 "title": "无标题",
 "content": "A岛安卓客户端领到假饼干的各位请注意：在手机的应用管理里清除A岛客户端的所有应用数据后重新领取饼干即可<br />\r\n现在限时开放领取饼干，请各位在此串回复领取饼干，禁止另开串，谢谢合作。",
 "admin": "1",
 "remainReplys": 2162,
 "replyCount": "2172",
 "replys":
 */

-(id)initWithJSONDictionary:(NSDictionary *)data {
    if ([data isKindOfClass:[NSDictionary class]]) {
        self = [self init];
        @try {
            self.ID = [[data objectForKey:@"id"] integerValue];
            self.parentID = [data objectForKey:@"parent"] ? [[data objectForKey:@"parent"] integerValue] : self.ID;
            NSDateFormatter *formatter = [NSDateFormatter new];
            formatter.dateFormat = @"yyyy-MM-dd HH:mm:ss";
            id nowValue = [data objectForKey:@"now"];
            NSString *dateString = [nowValue isKindOfClass:[NSString class]] ? nowValue : nil;
            if (dateString.length) {
                dateString = [[NSRegularExpression regularExpressionWithPattern:@"\\(([^\\)]+)\\)"
                                                                         options:NSRegularExpressionCaseInsensitive
                                                                           error:nil] stringByReplacingMatchesInString:dateString options:0 range:NSMakeRange(0, dateString.length) withTemplate:@" "];
                self.postDateTime = [formatter dateFromString:dateString];
            }

            id userHashValue = [data objectForKey:@"user_hash"];
            NSString *rawUserHash = [userHashValue isKindOfClass:[NSString class]] ? userHashValue : nil;
            self.UID = [self renderHTMLToAttributedString:rawUserHash ?: @""].string;
            self.fid = [[data objectForKey:@"fid"] integerValue];
            id nameValue = [data objectForKey:@"name"];
            self.name = [nameValue isKindOfClass:[NSString class]] ? nameValue : nil;
            id emailValue = [data objectForKey:@"email"];
            self.email = [emailValue isKindOfClass:[NSString class]] ? emailValue : nil;
            id titleValue = [data objectForKey:@"title"];
            self.title = [titleValue isKindOfClass:[NSString class]] ? titleValue : nil;
            id contentValue = [data objectForKey:@"content"];
            NSString *contentString = [contentValue isKindOfClass:[NSString class]] ? contentValue : @"";
            self.content = [self renderHTMLToAttributedString:contentString]
                ?: [[NSAttributedString alloc] initWithString:contentString];

            id imgValue = [data objectForKey:@"img"];
            id extValue = [data objectForKey:@"ext"];
            if ([imgValue isKindOfClass:[NSString class]] && [imgValue length] &&
                [extValue isKindOfClass:[NSString class]] && [extValue length]) {
                self.imgSrc = [imgValue stringByAppendingString:extValue];
            }
            self.lock = [[data objectForKey:@"lock"] boolValue];
            self.sage = [[data objectForKey:@"sage"] boolValue];
            self.admin = [[data objectForKey:@"admin"] boolValue];
            id remain = [data objectForKey:@"RemainReplies"]
                ?: [data objectForKey:@"remainReplies"]
                ?: [data objectForKey:@"remainReplys"];
            self.remainReplies = [remain respondsToSelector:@selector(integerValue)] ? [remain integerValue] : 0;
            id hideValue = [data objectForKey:@"Hide"] ?: [data objectForKey:@"hide"];
            self.hidden = [hideValue respondsToSelector:@selector(boolValue)] ? [hideValue boolValue] : NO;
            id statusValue = [data objectForKey:@"status"];
            if ([statusValue isKindOfClass:[NSString class]]) {
                self.status = statusValue;
            } else if ([statusValue respondsToSelector:@selector(stringValue)]) {
                self.status = [statusValue stringValue];
            }
            NSString *rawTitle = [data objectForKey:@"title"];
            BOOL missingFID = [data objectForKey:@"fid"] == nil || [[data objectForKey:@"fid"] isKindOfClass:[NSNull class]];
            self.isTips = (rawUserHash && [rawUserHash isEqualToString:@"Tips"]) ||
                ([rawTitle isKindOfClass:[NSString class]] && [rawTitle isEqualToString:@"Tips"] && missingFID);
            
            self.responseCount = [[data objectForKey:@"ReplyCount"] integerValue];
        }
        @catch (NSException *exception) {
            return nil;
        }
    }
    return self;
}

//the incoming xml data should be in this format:
/*
 <model>
 <ResponseCount>4</ResponseCount>
 <ID>1490410</ID>
 <UID>JYLQJ5g7</UID>
 <Name>無名</Name>
 <Email/>
 <Title>無題</Title>
 <Content>请回短信，这个没有攻略的么</Content>
 <ImageSrc/>
 <ThImageSrc/>
 <Lock>false</Lock>
 <Sage>false</Sage>
 <PostDateTime>2013-09-26T23:23:04.58</PostDateTime>
 <UpdateDateTime>2013-09-26T23:42:11.103121</UpdateDateTime>
 */


-(NSAttributedString*)renderHTMLToAttributedString:(NSString*)htmlString{
    @try {
        NSString *htmlCopy = [htmlString stringByRemovingPercentEncoding];
        // If cannot remove percent encoding, return the original.
        if (!htmlCopy) {
            htmlCopy = htmlString;
        }
        NSData *htmlData = [htmlCopy dataUsingEncoding:NSUTF8StringEncoding];
        NSMutableAttributedString *renderedString;
        // Make sure renderedString can always be inited properly.
        if (!htmlData) {
            // If there is no data available, just init it with original string or an empty string.
            renderedString = [[NSMutableAttributedString alloc] initWithString:htmlCopy ? htmlCopy : @""];
        } else {
            renderedString = [[NSMutableAttributedString alloc] initWithData: htmlData
                                                                     options:@{NSDocumentTypeDocumentAttribute: NSHTMLTextDocumentType,
                                                                               NSCharacterEncodingDocumentAttribute: @(NSUTF8StringEncoding)}
                                                          documentAttributes:nil error:nil];
        }
        if (renderedString) {
            [self applyMarkupStylingToAttributedString:renderedString];
        }
        
        //fine all >> quoted text
        NSArray *segments = [renderedString.string componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
        for (NSString* segment in segments) {
            if ([segment hasPrefix:@">"]) {
                // Find quoted numbers.
                if ([segment hasPrefix:@">>"]) {
                    NSInteger refNumber  = segment.numericString.integerValue;
                    if (refNumber > 0) {
                        if (!self.replyToList)
                            self.replyToList = [NSMutableArray new];
                        [self.replyToList addObject:[NSNumber numberWithInteger:refNumber]];
                    }
                }
            }
        }
        
        return renderedString;
    }
    @catch (NSException *exception) {
        DDLogDebug(@"%@", exception);
    }
    return [[NSAttributedString alloc] initWithString:htmlString.length ? htmlString : @""];
}

// Server/community markup rendered after HTML parsing:
// - [h]hidden text[/h] spoiler blocks become visually concealed text.
// - server dice results include a <small>[min,max]</small> range, which is
//   styled as a compact bold range next to the rolled number.
- (void)applyMarkupStylingToAttributedString:(NSMutableAttributedString *)attributed {
    if (!attributed.length) {
        return;
    }
    NSRegularExpression *spoiler = [NSRegularExpression regularExpressionWithPattern:@"\\[h\\]([\\s\\S]*?)\\[/h\\]"
                                                                             options:NSRegularExpressionCaseInsensitive
                                                                               error:nil];
    NSArray<NSTextCheckingResult *> *matches = [[spoiler matchesInString:attributed.string
                                                                  options:0
                                                                    range:NSMakeRange(0, attributed.length)] sortedArrayUsingComparator:^NSComparisonResult(NSTextCheckingResult *a, NSTextCheckingResult *b) {
        return a.range.location > b.range.location ? NSOrderedAscending : NSOrderedDescending;
    }];
    UIColor *concealed = [UIColor colorWithWhite:0.12 alpha:1.0];
    for (NSTextCheckingResult *match in matches) {
        if (match.numberOfRanges < 2) {
            continue;
        }
        NSString *inner = [attributed.string substringWithRange:[match rangeAtIndex:1]];
        [attributed replaceCharactersInRange:match.range withString:inner ?: @""];
        if (inner.length) {
            [attributed addAttributes:@{
                NSBackgroundColorAttributeName: concealed,
                NSForegroundColorAttributeName: concealed,
                kCZThreadSpoilerAttributeName: @YES
            } range:NSMakeRange(match.range.location, inner.length)];
        }
    }
    NSRegularExpression *dice = [NSRegularExpression regularExpressionWithPattern:@"\\[\\d+,\\d+\\]" options:0 error:nil];
    UIFont *bold = [UIFont boldSystemFontOfSize:12];
    [dice enumerateMatchesInString:attributed.string options:0 range:NSMakeRange(0, attributed.length) usingBlock:^(NSTextCheckingResult * _Nullable result, NSMatchingFlags flags, BOOL * _Nonnull stop) {
        if (result) {
            [attributed addAttributes:@{
                NSFontAttributeName: bold,
                NSForegroundColorAttributeName: [UIColor darkGrayColor]
            } range:result.range];
        }
    }];
}

#pragma mark - Accessor

// thImgSrc is no longer in use, return self.imgSrc in its getter instead.
- (NSString *)thImgSrc {
    return self.imgSrc;
}

- (NSString *)contentSummary {
    NSString *summary = @"";
    if (self.content.string.length) {
        summary = self.content.string;
    } else if (self.title.length) {
        summary = self.title;
    }
    // Shrink the length of summary down to 15 characters.
    if (summary.length > 15) {
        summary = [NSString stringWithFormat:@"%@...", [summary substringToIndex:12]];
    }
    return summary;
}

#pragma mark - convert to czzWKThread object

-(czzWKThread *)watchKitThread {
    czzWKThread *wkThread = [czzWKThread new];
    wkThread.ID = self.ID;
    wkThread.title = self.title;
    wkThread.name = self.UID;
    wkThread.content = self.content.string;
    wkThread.postDate = self.postDateTime;
    wkThread.thumbnailFile = self.thImgSrc;
    wkThread.imageFile = self.imgSrc;
    
    return wkThread;
}

#pragma mark - isEqual and Hash function, for this class to be used within a NSSet
-(BOOL)isEqual:(id)object{
    if ([object isKindOfClass:self.class]) {
        if ([object hash] == self.hash){
            return YES;
        }
    }
    return NO;
}

//the hash for a thread is its UID and its ID and its post date time
-(NSUInteger)hash{
    return self.UID.hash + self.ID + [self.postDateTime descriptionWithLocale:[NSLocale systemLocale]].hash;
}

#pragma mark - encoding and decoding functions
-(void)encodeWithCoder:(NSCoder*)encoder{
    [encoder encodeInteger:self.responseCount forKey:@"responseCount"];
    [encoder encodeInteger:self.ID forKey:@"ID"];
    [encoder encodeInteger:self.fid forKey:@"fid"];
    [encoder encodeObject:self.UID forKey:@"UID"];
    [encoder encodeObject:self.name forKey:@"name"];
    [encoder encodeObject:self.email forKey:@"email"];
    [encoder encodeObject:self.title forKey:@"title"];
    [encoder encodeObject:self.content forKey:@"content"];
    [encoder encodeObject:self.imgSrc forKey:@"imgSrc"];
    [encoder encodeObject:self.thImgSrc forKey:@"thImgSrc"];
    [encoder encodeBool:self.lock forKey:@"lock"];
    [encoder encodeBool:self.sage forKey:@"sage"];
    [encoder encodeBool:self.admin forKey:@"admin"];
    [encoder encodeInteger:self.remainReplies forKey:@"remainReplies"];
    [encoder encodeBool:self.hidden forKey:@"hidden"];
    [encoder encodeObject:self.status forKey:@"status"];
    [encoder encodeBool:self.isTips forKey:@"isTips"];
    [encoder encodeObject:self.postDateTime forKey:@"postDateTime"];
    [encoder encodeObject:self.updateDateTime forKey:@"updateDateTime"];
    [encoder encodeObject:self.replyToList forKey:@"replyToList"];
}

-(id)initWithCoder:(NSCoder*)decoder{
    self = [czzThread new];
    if (self){
        @try {
            self.responseCount = [decoder decodeIntegerForKey:@"responseCount"];
            self.ID = [decoder decodeIntegerForKey:@"ID"];
            self.UID = [decoder decodeObjectForKey:@"UID"];
            self.fid = [decoder decodeIntegerForKey:@"fid"];
            self.name = [decoder decodeObjectForKey:@"name"];
            self.email = [decoder decodeObjectForKey:@"email"];
            self.title = [decoder decodeObjectForKey:@"title"];
            self.content = [decoder decodeObjectForKey:@"content"];
            self.imgSrc = [decoder decodeObjectForKey:@"imgSrc"];
            self.thImgSrc = [decoder decodeObjectForKey:@"thImgSrc"];
            self.lock = [decoder decodeBoolForKey:@"lock"];
            self.sage = [decoder decodeBoolForKey:@"sage"];
            self.admin = [decoder decodeBoolForKey:@"admin"];
            self.remainReplies = [decoder decodeIntegerForKey:@"remainReplies"];
            self.hidden = [decoder decodeBoolForKey:@"hidden"];
            self.status = [decoder decodeObjectForKey:@"status"];
            self.isTips = [decoder decodeBoolForKey:@"isTips"];
            self.postDateTime = [decoder decodeObjectForKey:@"postDateTime"];
            self.updateDateTime = [decoder decodeObjectForKey:@"updateDateTime"];
            self.replyToList = [decoder decodeObjectForKey:@"replyToList"];
        } @catch (NSException *exception) {
            DLog(@"%@", exception);
            self.responseCount = 0;
            self.ID = 0;
            self.UID = @"0";
            self.name = @"0";
            self.email = @"0";
            self.title = @"0";
            self.content = [[NSAttributedString alloc] initWithString:@"0"];
            self.imgSrc = @"";
            self.thImgSrc = @"";
            self.lock = false;
            self.sage = false;
            self.admin = false;
            self.postDateTime = [NSDate new];
            self.updateDateTime = [NSDate new];
            self.replyToList = [NSMutableArray new];
        }
    }
    return self;
}

-(NSString *)description {
    return [NSString stringWithFormat:@"ID:%ld - UID:%@ - content:%@ - img:%@", (long) self.ID, self.UID, self.content.string, self.imgSrc];
}
@end
