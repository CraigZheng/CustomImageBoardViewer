//
//  czzThreadViewCellFooterView.h
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 3/10/2015.
//  Copyright © 2015 Craig. All rights reserved.
//

#import <UIKit/UIKit.h>
#import "czzThread.h"

@interface czzThreadViewCellFooterView : UIView

@property (strong, nonatomic) czzThread *thread;
@property (assign, readonly) BOOL isHidden;
// Forum/timeline cards show the remaining reply preview; reply cells do not.
@property (assign, nonatomic) BOOL showRemainingReplies;
@end
