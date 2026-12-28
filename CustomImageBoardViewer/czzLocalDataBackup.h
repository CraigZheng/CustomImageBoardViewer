//
//  czzLocalDataBackup.h
//  CustomImageBoardViewer
//
//  JSON export/import of local data: subscriptions + profiles, my posts,
//  markers, drafts, favourite forums, read positions, favourites and history.
//

#import <Foundation/Foundation.h>

extern NSString * const czzLocalDataBackupVersion;

@interface czzLocalDataBackup : NSObject

+ (NSString *)exportJSONStringWithError:(NSError **)error;
+ (NSData *)exportDataWithError:(NSError **)error;
+ (BOOL)importJSONString:(NSString *)jsonString error:(NSError **)error;
+ (BOOL)importData:(NSData *)data error:(NSError **)error;
// User-facing warning shown before any JSON backup export.
+ (NSString *)backupSecurityWarning;

@end
