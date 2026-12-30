//
//  czzWeakReferenceDelegate.m
//  CustomImageBoardViewer
//
//  Created by Craig on 30/09/2015.
//  Copyright © 2015 Craig. All rights reserved.
//

#import "czzWeakReferenceDelegate.h"

@implementation czzWeakReferenceDelegate

#pragma mark - Getters
-(BOOL)isValid {
    return self.delegate != nil;
}

// Use the wrapper's own identity. Objects stored in a hashed collection must
// keep a stable hash, but the weakly referenced delegate can be deallocated
// or change its hash while the wrapper remains in the collection.

+(instancetype)weakReferenceDelegate:(id)delegate {
    czzWeakReferenceDelegate *weakReferenceDelegate = [czzWeakReferenceDelegate new];
    weakReferenceDelegate.delegate = delegate;
    
    return weakReferenceDelegate;
}

@end
