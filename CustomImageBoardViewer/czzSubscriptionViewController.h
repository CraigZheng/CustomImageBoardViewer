//
//  czzSubscriptionViewController.h
//  CustomImageBoardViewer
//

#import <UIKit/UIKit.h>

@interface czzSubscriptionViewController : UITableViewController
+ (UIImage *)QRCodeImageForString:(NSString *)string;
// First page containing an unread reply for a thread whose last seen count is
// lastSeenReplyCount (page = floor(lastSeen / repliesPerPage) + 1).
+ (NSInteger)firstUnreadPageForLastSeenReplyCount:(NSInteger)lastSeenReplyCount;
@end
