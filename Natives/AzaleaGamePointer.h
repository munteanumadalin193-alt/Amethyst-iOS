#import <Foundation/Foundation.h>
// Loaded by the Java agent. Resolve the queue at runtime so legacy games
// don't need the extra library or a running Java input thread.
@protocol AzaleaPointerSink
+ (BOOL)submitX:(double)x y:(double)y button:(int)button down:(BOOL)down;
@end

static inline BOOL AzaleaSubmit(double x, double y, int button, BOOL down) {
    Class<AzaleaPointerSink> sink = (Class<AzaleaPointerSink>)NSClassFromString(@"AzaleaGamePointer");
    return [sink submitX:x y:y button:button down:down];
}
