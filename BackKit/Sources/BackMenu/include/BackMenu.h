#pragma once
#import <AppKit/AppKit.h>

NS_INLINE NSImage * _Nullable BKMenuTemplate(NSString * _Nonnull svg, NSString * _Nonnull name) {
    NSImage *image = [[NSImage alloc] initWithData:[svg dataUsingEncoding:NSUTF8StringEncoding]];
    image.size = NSMakeSize(18, 18);
    image.template = YES;
    image.accessibilityDescription = name;
    return image;
}
