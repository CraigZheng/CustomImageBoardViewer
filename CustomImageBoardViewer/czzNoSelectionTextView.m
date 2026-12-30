//
//  czzNoSelectionTextView.m
//  CustomImageBoardViewer
//
//  Created by Craig on 31/12/2013.
//  Copyright (c) 2013 Craig. All rights reserved.
//

#import "czzNoSelectionTextView.h"
#import "czzThread.h"

@interface czzNoSelectionTextView ()
- (BOOL)containsLinkAtPoint:(CGPoint)point;
- (BOOL)containsSpoilerAtPoint:(CGPoint)point;
@end

@implementation czzNoSelectionTextView

- (BOOL)canBecomeFirstResponder {
    return NO;
}

- (BOOL)canPerformAction:(SEL)action withSender:(id)sender {
    return NO;
}

- (UIMenu *)editMenuForTextInRange:(NSRange)range suggestedActions:(NSArray<UIMenuElement *> *)suggestedActions API_AVAILABLE(ios(16.0)) {
    return [UIMenu menuWithChildren:@[]];
}

/// Only claim touches that land on a link or spoiler; everything else falls through to the cell/table.
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    if (![super pointInside:point withEvent:event]) {
        return NO;
    }
    return [self containsLinkAtPoint:point] || [self containsSpoilerAtPoint:point];
}

/// Uses UITextInput APIs only — avoids accessing layoutManager/textStorage, which forces TextKit 1 mode.
- (NSInteger)characterIndexAtPoint:(CGPoint)point {
    NSAttributedString *text = self.attributedText;
    if (text.length == 0) {
        return NSNotFound;
    }

    UITextPosition *position = [self closestPositionToPoint:point];
    if (!position) {
        return NSNotFound;
    }

    UITextPosition *next = [self positionFromPosition:position offset:1] ?: position;
    UITextRange *characterRange = [self textRangeFromPosition:position toPosition:next];
    CGRect glyphRect = [self firstRectForRange:characterRange];
    if (CGRectIsNull(glyphRect) || CGRectIsEmpty(glyphRect)) {
        glyphRect = [self caretRectForPosition:position];
    }
    if (!CGRectContainsPoint(CGRectInset(glyphRect, -4.0, -4.0), point)) {
        return NSNotFound;
    }

    NSInteger index = [self offsetFromPosition:self.beginningOfDocument toPosition:position];
    if (index < 0 || index >= (NSInteger)text.length) {
        return NSNotFound;
    }
    return index;
}

- (BOOL)containsLinkAtPoint:(CGPoint)point {
    NSInteger index = [self characterIndexAtPoint:point];
    if (index == NSNotFound) {
        return NO;
    }
    return [self.attributedText attribute:NSLinkAttributeName atIndex:(NSUInteger)index effectiveRange:NULL] != nil;
}

- (BOOL)containsSpoilerAtPoint:(CGPoint)point {
    NSInteger index = [self characterIndexAtPoint:point];
    if (index == NSNotFound) {
        return NO;
    }
    NSDictionary<NSAttributedStringKey, id> *attributes = [self.attributedText attributesAtIndex:(NSUInteger)index effectiveRange:NULL];
    if (attributes[kCZThreadSpoilerAttributeName]) {
        return YES;
    }
    id foreground = attributes[NSForegroundColorAttributeName];
    id background = attributes[NSBackgroundColorAttributeName];
    return [foreground isKindOfClass:[UIColor class]] &&
        [background isKindOfClass:[UIColor class]] &&
        [foreground isEqual:background] &&
        CGColorGetAlpha(((UIColor *)foreground).CGColor) > 0.01;
}

@end
