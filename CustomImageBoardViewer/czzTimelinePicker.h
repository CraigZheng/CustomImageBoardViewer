//
//  czzTimelinePicker.h
//  CustomImageBoardViewer
//
//  Presents the seven server timelines and lets the reader pick one.
//

#import <UIKit/UIKit.h>

@class czzTimeline;

@interface czzTimelinePicker : NSObject
+ (NSString *)titleForTimeline:(czzTimeline *)timeline;
+ (void)presentFromViewController:(UIViewController *)viewController
                 selectionHandler:(void (^)(czzTimeline *timeline))selectionHandler;
@end
