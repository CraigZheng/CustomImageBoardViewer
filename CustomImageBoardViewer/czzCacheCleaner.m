//
//  czzCacheCleaner.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 10/10/2015.
//  Copyright © 2015 Craig. All rights reserved.
//

#import "czzCacheCleaner.h"

#import "NSFileManager+Util.h"
#import "ProgressOverlay.h"
#import "czzAppDelegate.h"
#import "czzSettingsCentre.h"

@interface czzCacheCleaner ()
@property (strong, nonatomic) NSMutableArray *toBeDeletedFileURLs;
@property (strong, nonatomic) NSDate *dateOfLastClean;
@end

@implementation czzCacheCleaner

-(instancetype)init {
    self = [super init];
    if (self) {
        if (settingCentre.userDefShouldCleanCaches) {
            self.dateOfLastClean = [[NSUserDefaults standardUserDefaults] objectForKey:[czzCacheCleaner kDateOfLastClean]];
            [self checkAndClean];
        }
    }
    return self;
}

-(void)checkAndClean {
    NSArray *cacheFolders = @[[czzAppDelegate imageFolder], [czzAppDelegate thumbnailFolder]];

    NSDateComponents *components = [[NSDateComponents alloc] init];
    components.month = -1; // 1 month eariler.

    NSDate *aMonthAgo = [[[NSCalendar alloc] initWithCalendarIdentifier:NSGregorianCalendar] dateByAddingComponents:components toDate:[NSDate new] options:0];
    
    // 1 month has passed since last time I cleaned.
    if (!self.dateOfLastClean || [self.dateOfLastClean compare:aMonthAgo] == NSOrderedAscending) {
        NSDateFormatter *debugDateFormatter = [NSDateFormatter new];
        debugDateFormatter.dateFormat = @"yyyy-MM-dd";
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_BACKGROUND, 0), ^{
            self.toBeDeletedFileURLs = [NSMutableArray new];
            for (NSString *folderPath in cacheFolders) {
                for (NSURL *fileURL in [[NSFileManager defaultManager] contentsOfDirectoryAtURL:[NSURL fileURLWithPath:folderPath] includingPropertiesForKeys:@[NSURLContentModificationDateKey] options:0 error:nil]) {
                    NSDate *fileCreationDate;
                    [fileURL getResourceValue:&fileCreationDate forKey:NSURLContentModificationDateKey error:nil];
                    if ([fileCreationDate compare:aMonthAgo] == NSOrderedAscending) {
                        [self.toBeDeletedFileURLs addObject:fileURL];
                    }
                }
            }
            // Notify user in the main thread.
            dispatch_async(dispatch_get_main_queue(), ^{
                if (self.toBeDeletedFileURLs.count) {
                    [self showConfirmCleanAlert];
                }
            });
        });
    }
   
}

-(void)showConfirmCleanAlert {
    UIAlertController *alertController = [UIAlertController alertControllerWithTitle:@"每月自动清理缓存"
                                                                            message:[NSString stringWithFormat:@"%lu个文件已经相当老，是否删除？", self.toBeDeletedFileURLs.count]
                                                                     preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) weakSelf = self;
    [alertController addAction:[UIAlertAction actionWithTitle:@"否" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
        // Nothing was deleted, so record the deferral without claiming a
        // deletion. The follow-up is presented by showInfoMessage:, which
        // waits for this alert to finish dismissing.
        [weakSelf recordCleanDate];
        [weakSelf showInfoMessage:@"下次自动检查将会在一个月之后，你也可以在设置中关闭自动检查，或者手动清空缓存。"];
    }]];
    [alertController addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [weakSelf deleteOldFiles];
    }]];
    [[UIApplication topViewController] presentViewController:alertController animated:YES completion:nil];
}

-(void)showInfoMessage:(NSString *)message {
    UIAlertController *alertController = [UIAlertController alertControllerWithTitle:nil
                                                                            message:message
                                                                     preferredStyle:UIAlertControllerStyleAlert];
    [alertController addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentAlertWhenPossible:alertController];
}

// UIAlertController silently drops a presentation requested while another
// alert is still on screen or dismissing. Defer once so the follow-up lands
// after the previous alert has gone.
-(void)presentAlertWhenPossible:(UIAlertController *)alertController {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        UIViewController *presenter = [UIApplication topViewController];
        [presenter presentViewController:alertController animated:YES completion:nil];
    });
}

-(void)deleteOldFiles {
    ProgressOverlay *progressHub = [ProgressOverlay showDeterminateInView:NavigationManager.delegate.view];
    __weak typeof(self) weakSelf = self;
    __block NSInteger deletedFileCount = 0;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_BACKGROUND, 0), ^{
        for (NSURL *fileURL in weakSelf.toBeDeletedFileURLs) {
            [[NSFileManager defaultManager] removeItemAtURL:fileURL error:nil];
            deletedFileCount ++;
            dispatch_async(dispatch_get_main_queue(), ^{
                progressHub.progress = (float)deletedFileCount / (float)weakSelf.toBeDeletedFileURLs.count;
                progressHub.statusText = [NSString stringWithFormat:@"%ld/%lu files deleted...", (long)deletedFileCount, (unsigned long)weakSelf.toBeDeletedFileURLs.count];
                if (deletedFileCount >= (NSInteger)weakSelf.toBeDeletedFileURLs.count) {
                    [progressHub hideAnimated:YES];
                    [weakSelf cleanCompleted];
                    return;
                }
            });
        }
    });
}

-(void)recordCleanDate {
    self.dateOfLastClean = [NSDate new];
    [[NSUserDefaults standardUserDefaults] setObject:self.dateOfLastClean
                                              forKey:[czzCacheCleaner kDateOfLastClean]];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

-(void)cleanCompleted {
    NSUInteger deletedCount = self.toBeDeletedFileURLs.count;
    [self recordCleanDate];
    if (deletedCount) {
        [self showInfoMessage:[NSString stringWithFormat:@"删除了%lu个文件", (long)deletedCount]];
    }
    self.toBeDeletedFileURLs = [NSMutableArray new];
}

+(NSString*)kDateOfLastClean {
    return @"kDateOfLastClean";
}

+(instancetype)sharedInstance {
    static id sharedInstance;
    static dispatch_once_t once_token;
    dispatch_once(&once_token, ^{
        sharedInstance = [self new];
    });
    return sharedInstance;
}
@end
