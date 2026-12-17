#import "AzaleaGamePointer.h"
#include "jni.h"
#include <pthread.h>
#include <string.h>

typedef struct { double x, y; int button; BOOL down; } PointerMessage;
static pthread_mutex_t mutex = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t pending = PTHREAD_COND_INITIALIZER;
static PointerMessage messages[256];
static int used;
static BOOL ready;
static double px = 0.5, py = 0.5;

@interface AzaleaGamePointer : NSObject <AzaleaPointerSink>
@end
@implementation AzaleaGamePointer
+ (BOOL)submitX:(double)x y:(double)y button:(int)button down:(BOOL)down {
    pthread_mutex_lock(&mutex);
    if (!ready) { pthread_mutex_unlock(&mutex); return NO; }
    if (button < 0) {
        px = MIN(1.0,MAX(0.0,x));
        py = MIN(1.0,MAX(0.0,y));
        if (used && messages[used-1].button < 0) --used;
    }
    if (used == 256) {
        memmove(messages,messages+1,255*sizeof(*messages));
        --used;
    }
    messages[used++] = (PointerMessage){px,py,button,down};
    pthread_cond_signal(&pending);
    pthread_mutex_unlock(&mutex);
    return YES;
}
@end

JNIEXPORT void JNICALL Java_net_kdt_patchjna_AzaleaPointer_enable(JNIEnv *env, jclass cls, jboolean value) {
    pthread_mutex_lock(&mutex);
    ready = value;
    used = 0;
    pthread_mutex_unlock(&mutex);
}

JNIEXPORT void JNICALL Java_net_kdt_patchjna_AzaleaPointer_take(JNIEnv *env, jclass cls, jdoubleArray output) {
    pthread_mutex_lock(&mutex);
    while (!used) pthread_cond_wait(&pending, &mutex);
    PointerMessage event = messages[0];
    memmove(messages,messages+1,(--used)*sizeof(*messages));
    pthread_mutex_unlock(&mutex);
    jdouble values[] = {event.x,event.y,event.button,event.down};
    (*env)->SetDoubleArrayRegion(env,output,0,4,values);
}
