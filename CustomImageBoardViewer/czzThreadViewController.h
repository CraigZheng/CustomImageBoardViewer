//
//  czzThreadViewController.h
//  CustomImageBoardViewer
//
//  Created by Craig on 27/09/13.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#define THREAD_VIEW_CONTROLLER_ID @"thread_view_controller"

#import <UIKit/UIKit.h>
#import "czzThread.h"
#import "czzForum.h"
#import "czzThreadTableView.h"


@interface czzThreadViewController : UIViewController

@property (weak, nonatomic) IBOutlet czzThreadTableView *threadTableView;
@property (weak, nonatomic) IBOutlet UIBarButtonItem *starButton;
@property (weak, nonatomic) IBOutlet UIView *onScreenImageManagerViewContainer;
@property (strong, nonatomic) UIBarButtonItem *jumpBarButtonItem;
@property (assign, nonatomic) BOOL shouldRestoreContentOffset;
@property (strong, nonatomic) czzThread *thread;
// Optional initial page (e.g. resume at the first unread page from
// subscriptions). Zero keeps the normal default/restored page behavior.
@property (assign, nonatomic) NSInteger initialPage;


- (IBAction)replyAction:(id)sender;
- (IBAction)starAction:(id)sender;
- (IBAction)jumpAction:(id)sender;
- (IBAction)shareAction:(id)sender;

@end
