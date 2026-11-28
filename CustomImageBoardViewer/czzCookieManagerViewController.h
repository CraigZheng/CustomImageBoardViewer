//
//  czzCookieManagerViewController.h
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 25/01/2015.
//  Copyright (c) 2015 Craig. All rights reserved.
//

#define COOKIE_MANAGER_VIEW_CONTROLLER_STORYBOARD_NAME @"CookieManager"

#define CZZ_COOKIE_MANAGER_VIEW_CONTROLLER_IDENTIFIER @"CZZ_COOKIE_MANAGER_VIEW_CONTROLLER_IDENTIFIER"

#import <UIKit/UIKit.h>

@interface czzCookieManagerViewController : UIViewController

@property (weak, nonatomic) UITableView *cookieManagerTableView;
@property (weak, nonatomic) UISegmentedControl *cookieManagerSegmentControl;

@property (weak, nonatomic) UIBarButtonItem *saveCookieBarButtonItem;

- (IBAction)editAction:(id)sender;
- (IBAction)cookieManagerSegmentControlAction:(id)sender;
- (IBAction)addCookieAction:(id)sender;
@end
