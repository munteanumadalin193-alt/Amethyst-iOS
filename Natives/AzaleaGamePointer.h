#import <Foundation/Foundation.h>
// Loaded by the Java agent. Resolve the queue at runtime so legacy games
// don't need the extra library or a running Java input thread.
@protocol AzaleaPointerSink <NSObject>
+ (BOOL)acceptsText;
+ (int)creativeScreen;
+ (BOOL)submitX:(double)x y:(double)y button:(int)button down:(BOOL)down;
+ (int)mergeKeys:(unsigned char *)keys count:(int)n;
+ (void)releaseKeys;
@end

static inline BOOL AzaleaSubmit(double x, double y, int button, BOOL down) {
    Class<AzaleaPointerSink> sink = (Class<AzaleaPointerSink>)NSClassFromString(@"AzaleaGamePointer");
    return [sink submitX:x y:y button:button down:down];
}

static inline BOOL AzaleaTextReady(void) {
    Class<AzaleaPointerSink> sink = (Class<AzaleaPointerSink>)NSClassFromString(@"AzaleaGamePointer");
    return [sink respondsToSelector:@selector(acceptsText)] && [sink acceptsText];
}

// UIKit delivers UTF-16. Send complete Unicode scalars, never half an emoji.
// Return, tab and delete already travel as key events.
static inline BOOL AzaleaText(NSString *text) {
    if (!AzaleaTextReady()) return NO;
    NSUInteger length = MIN(text.length, (NSUInteger)4096);
    for (NSUInteger i=0; i<length; ++i) {
        unsigned int c = [text characterAtIndex:i];
        if (c>=0xd800 && c<=0xdbff && i+1<length) {
            unsigned int low = [text characterAtIndex:i+1];
            if (low>=0xdc00 && low<=0xdfff) {
                c = 0x10000 + ((c-0xd800)<<10) + low-0xdc00;
                ++i;
            }
        }
        if (c<32 || (c>=127 && c<=159) || (c>=0xd800 && c<=0xdfff)) continue;
        AzaleaSubmit(c,0,-5,NO);
    }
    return YES;
}
