//
//  czzTimelineSettingsViewController.h
//  CustomImageBoardViewer
//
//  Timeline notice and source-forum filter, pushed from the left menu.
//

#import <UIKit/UIKit.h>

@class czzHomeViewManager;

@interface czzTimelineSettingsViewController : UITableViewController
@property (strong, nonatomic) czzHomeViewManager *homeViewManager;

- (NSDictionary<NSNumber *, NSString *> *)sourceForumNames;
- (NSArray<NSNumber *> *)sortedSourceForumIDs;
- (void)reloadContent;
- (void)loadMissingTimelineDataIfNeeded;
- (void)selectSourceForumFilterID:(NSInteger)filterID;
- (IBAction)openTimelineAction:(id)sender;

@end
