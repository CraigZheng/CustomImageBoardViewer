//
//  czzNoSelectionTextView.h
//  CustomImageBoardViewer
//
//  Created by Craig on 31/12/2013.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import <UIKit/UIKit.h>

@interface czzNoSelectionTextView : UITextView

// Returns the character index under a point, or NSNotFound when the point is
// not on a rendered glyph.
- (NSInteger)characterIndexAtPoint:(CGPoint)point;

@end
