#include <stdatomic.h>
#import "AzaleaGamePointer.h"
#include "jni.h"
#include "AzaleaKeys.h"
#include <time.h>
#include <pthread.h>
#include <string.h>

typedef struct { double x, y; int button; BOOL down; int mods; } PointerMessage;
static pthread_mutex_t mutex = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t pending = PTHREAD_COND_INITIALIZER;
enum { Capacity = 8192 };
static PointerMessage messages[Capacity];
static int first;
#define EVENT(i) messages[(first+(i)) % Capacity]
static int used;
static BOOL ready;
// -1 means this game has no screen API. UIKit then uses the legacy gesture.
static atomic_int screenMode = -1;
static unsigned char held[256];
static int modifiers(void) {
    return held[225] | (held[229]<<1) | (held[224]<<6) | (held[228]<<7) |
           (held[226]<<8) | (held[230]<<9) | (held[227]<<10) | (held[231]<<11);
}
static double px = 0.5, py = 0.5;

@interface AzaleaGamePointer : NSObject <AzaleaPointerSink>
@end
@implementation AzaleaGamePointer
+ (int)creativeScreen {
    return atomic_load(&screenMode);
}
+ (BOOL)acceptsText {
    pthread_mutex_lock(&mutex);
    BOOL active = ready;
    pthread_mutex_unlock(&mutex);
    return active;
}
+ (BOOL)submitX:(double)x y:(double)y button:(int)button down:(BOOL)down {
    pthread_mutex_lock(&mutex);
    if (!ready) { pthread_mutex_unlock(&mutex); return NO; }
    if (button == -1) {
        px = MIN(1.0,MAX(0.0,x));
        py = MIN(1.0,MAX(0.0,y));
        if (used && EVENT(used-1).button == -1) --used;
    }
    if (used == Capacity) {
        first = (first+1) % Capacity;
        --used;
    }
    // -1 absolute position, -2 keyboard, -3 relative look, -4 grab state poll.
    if (button == -6) {
        EVENT(used++) = (PointerMessage){x,y,button,NO,0};
    } else if (button == -5) {
        EVENT(used++) = (PointerMessage){x,0,button,NO,0};
    } else if (button == -2) {
        int scan = AzaleaScan((int)x);
        if (!scan) { pthread_mutex_unlock(&mutex); return NO; }
        if (held[scan] == down) { pthread_mutex_unlock(&mutex); return YES; }
        held[scan] = down;
        EVENT(used++) = (PointerMessage){scan,AzaleaKeycode((int)x,scan),button,down,modifiers()};
    } else if (button == -3) {
        if (used && EVENT(used-1).button == -3) {
            x += EVENT(--used).x;
            y += EVENT(used).y;
        }
        EVENT(used++) = (PointerMessage){x,y,button,NO,modifiers()};
    } else {
        EVENT(used++) = (PointerMessage){px,py,button,down,modifiers()};
    }
    pthread_cond_signal(&pending);
    pthread_mutex_unlock(&mutex);
    return YES;
}
+ (int)mergeKeys:(unsigned char *)keys count:(int)n {
    pthread_mutex_lock(&mutex);
    for (int i=0; i<n && i<256; ++i) keys[i] |= held[i];
    int mods = modifiers();
    pthread_mutex_unlock(&mutex);
    return mods;
}
+ (void)releaseKeys {
    for (int k=32; k<=348; ++k) {
        int scan = AzaleaScan(k);
        if (!scan) continue;
        pthread_mutex_lock(&mutex);
        BOOL down = held[scan];
        pthread_mutex_unlock(&mutex);
        if (down) [self submitX:k y:0 button:-2 down:NO];
    }
}
@end

JNIEXPORT void JNICALL Java_net_kdt_patchjna_AzaleaPointer_creative(JNIEnv *env, jclass cls, jint mode) {
    atomic_store(&screenMode, mode);
}

JNIEXPORT void JNICALL Java_net_kdt_patchjna_AzaleaPointer_grab(JNIEnv *env, jclass cls, jboolean value) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:@"AzaleaGrab" object:@(value != 0)];
    });
}

JNIEXPORT void JNICALL Java_net_kdt_patchjna_AzaleaPointer_enable(JNIEnv *env, jclass cls, jboolean value) {
    pthread_mutex_lock(&mutex);
    memset(held,0,sizeof(held));
    ready = value;
    atomic_store(&screenMode, -1);
    used = 0;
    pthread_mutex_unlock(&mutex);
}

JNIEXPORT void JNICALL Java_net_kdt_patchjna_AzaleaPointer_take(JNIEnv *env, jclass cls, jdoubleArray output) {
    pthread_mutex_lock(&mutex);
    struct timespec timeout = {0, 100000000};
    while (!used && pthread_cond_timedwait_relative_np(&pending, &mutex, &timeout) == 0) {}
    if (!used) {
        pthread_mutex_unlock(&mutex);
        jdouble idle[] = {0,0,-4,0,0};
        (*env)->SetDoubleArrayRegion(env,output,0,5,idle);
        return;
    }
    PointerMessage event = EVENT(0);
    first = (first+1) % Capacity;
    --used;
    pthread_mutex_unlock(&mutex);
    jdouble values[] = {event.x,event.y,event.button,event.down,event.mods};
    (*env)->SetDoubleArrayRegion(env,output,0,5,values);
}
