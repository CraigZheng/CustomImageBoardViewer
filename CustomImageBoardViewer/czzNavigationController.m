//
//  czzNavigationController.m
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 17/11/2014.
//  Copyright (c) 2014 Craig. All rights reserved.
//

#import "czzNavigationController.h"
#import "czzHomeViewController.h"
#import "czzNavigationManager.h"
#import "czzSettingsCentre.h"
#import "czzFavouriteManagerViewController.h"
#import "czzForumsViewController.h"
#import "UINavigationController+Util.h"
#import "CustomImageBoardViewer-Swift.h"

@interface czzNavigationController () <UINavigationControllerDelegate, czzNavigationManagerDelegate>
@end

@implementation czzNavigationController

- (void)viewDidLoad {
    [super viewDidLoad];
    // Do any additional setup after loading the view.
    NavigationManager.delegate = self;
    self.delegate = NavigationManager;
    [SlideNavigationController sharedInstance].leftMenu = self.leftViewController;
    [SlideNavigationController sharedInstance].enableSwipeGesture = YES;
    [SlideNavigationController sharedInstance].panGestureSideOffset = 0;
    [self applyAppearance];
}

#pragma mark - Getters

- (UINavigationController *)leftViewController {
    if (!_leftViewController) {
        czzForumsViewController *forumsViewController = [[czzForumsViewController alloc] initWithStyle:UITableViewStylePlain];
        CustomAppearanceNavigationController *navigationController = [[CustomAppearanceNavigationController alloc] initWithRootViewController:forumsViewController];
        navigationController.definesPresentationContext = YES;
        navigationController.restorationIdentifier = @"left_side_view_controller";
        navigationController.toolbarHidden = YES;
        navigationController.view.backgroundColor = [CIVPalette surface];
        navigationController.edgesForExtendedLayout = UIRectEdgeNone;
        _leftViewController = navigationController;
    }
    return _leftViewController;
}

#pragma mark - czzNavigationManagerDelegate
-(void)navigationManager:(czzNavigationManager *)manager wantsToPopToViewController:(UIViewController *)viewController animated:(BOOL)animated {
    [self popToViewController:viewController animated:animated];
}

-(void)navigationManager:(czzNavigationManager *)manager wantsToPopViewControllerAnimated:(BOOL)animated {
    [self popViewControllerAnimated:animated];
}

-(void)navigationManager:(czzNavigationManager *)manager wantsToPushViewController:(UIViewController *)viewController animated:(BOOL)animated{
    [self pushViewController:viewController animated:animated];
}

- (void)navigationManager:(czzNavigationManager *)manager wantsToSetViewController:(NSArray *)viewControllers animated:(BOOL)animated {
    [self setViewControllers:viewControllers animated:animated];
}


+ (instancetype)new {
    // The home screen is the root of the main navigation stack.
    czzNavigationController *navigationController = [[czzNavigationController alloc] init];
    navigationController.definesPresentationContext = YES;
    navigationController.restorationIdentifier = @"home_navigation_controller";
    navigationController.toolbarHidden = NO;
    // Set the root after -setup has registered the singleton, so loading the
    // home screen can reach SlideNavigationController.sharedInstance.
    [navigationController setViewControllers:@[[czzHomeViewController new]]];
    return navigationController;
}
@end
