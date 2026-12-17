// Input adapter for LWJGL. Resolve window IDs and sizes on the game's SDL thread.
#import <Foundation/Foundation.h>
#include <pthread.h>
#include <math.h>
#include <string.h>
#include "AzaleaMouse.h"

extern bool SDL_PollEvent(void *);
extern int SDL_PeepEvents(void *, int, int, uint32_t, uint32_t);
extern bool SDL_WaitEventTimeout(void *, int);
extern uint32_t SDL_GetMouseState(float *, float *);
extern uint32_t SDL_GetGlobalMouseState(float *, float *);
extern void *SDL_GetKeyboardFocus(void);
extern void *SDL_GetMouseFocus(void);
extern void **SDL_GetWindows(int *);
extern void SDL_free(void *);
extern uint32_t SDL_GetWindowID(void *);
extern uint64_t SDL_GetWindowFlags(void *);
extern bool SDL_GetWindowSize(void *, int *, int *);
extern uint64_t SDL_GetTicksNS(void);

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static AzaleaPointer cursor, delivered;
static AzaleaSDLEvent queue[256];
static int count;
static bool active;
static bool enqueue(void *raw) {
    AzaleaSDLEvent event = *(AzaleaSDLEvent *)raw;
    if (event.motion.type == 0x400 && count && queue[count-1].motion.type == 0x400) {
        event.motion.xrel += queue[count-1].motion.xrel;
        event.motion.yrel += queue[count-1].motion.yrel;
        --count;
    }
    if (count == 256) {
        // Retain the most recent state even if the game stopped polling.
        memmove(queue, queue+1, 255 * sizeof(*queue));
        --count;
    }
    queue[count++] = event;
    return true;
}

__attribute__((constructor)) static void startInput(void) {
    @autoreleasepool {
        [NSNotificationCenter.defaultCenter addObserverForName:@"dev.munteanu.azalea.pointer"
            object:nil queue:nil usingBlock:^(NSNotification *note) {
            NSDictionary *input = note.userInfo;
            pthread_mutex_lock(&lock);
            if (input[@"wheel"]) {
                AzaleaSDLEvent e = {0};
                e.wheel.type = 0x403;
                e.wheel.x = [input[@"x"] floatValue];
                e.wheel.y = [input[@"y"] floatValue];
                e.wheel.integerX = (int)e.wheel.x;
                e.wheel.integerY = (int)e.wheel.y;
                enqueue(&e);
            } else if (input[@"button"]) {
                AzaleaButton(&cursor, enqueue, 1, [input[@"button"] intValue], [input[@"down"] boolValue]);
            } else {
                AzaleaMotion(&cursor, enqueue, 1, [input[@"x"] floatValue], [input[@"y"] floatValue],
                             [input[@"relative"] boolValue]);
            }
            pthread_mutex_unlock(&lock);
        }];
        NSLog(@"[AzaleaInput] SDL reader ready");
    }
}

static void *gameWindow(void) {
    void *w = SDL_GetKeyboardFocus();
    if (w && !(SDL_GetWindowFlags(w) & 0x48)) return w;
    w = SDL_GetMouseFocus();
    if (w && !(SDL_GetWindowFlags(w) & 0x48)) return w;
    int n = 0;
    void **list = SDL_GetWindows(&n);
    if (!list) return NULL;
    int64_t best = -1;
    w = NULL;
    for (int i = 0; i < n; i++) {
        int x = 0, y = 0;
        if (!SDL_GetWindowSize(list[i], &x, &y)) continue;
        int64_t score = (int64_t)x * y;
        if (!(SDL_GetWindowFlags(list[i]) & 0x48)) score += (1LL << 48);
        if (score > best) { best = score; w = list[i]; }
    }
    SDL_free(list);
    return w;
}

static bool readPointer(void *out, bool consume, uint32_t low, uint32_t high) {
    pthread_mutex_lock(&lock);
    bool pending = count > 0 && queue[0].motion.type >= low && queue[0].motion.type <= high;
    pthread_mutex_unlock(&lock);
    if (!pending) return false;
    void *window = gameWindow();
    int w, h;
    if (!window || !SDL_GetWindowSize(window, &w, &h) || w < 1 || h < 1) return false;
    uint32_t wid = SDL_GetWindowID(window);
    if (!wid) return false;
    if (!out) return true;
    pthread_mutex_lock(&lock);
    if (!count || queue[0].motion.type < low || queue[0].motion.type > high) {
        pthread_mutex_unlock(&lock);
        return false;
    }
    AzaleaSDLEvent event = queue[0];
    if (consume) {
        --count;
        memmove(queue, queue+1, count * sizeof(*queue));
    }
    pthread_mutex_unlock(&lock);
    event.motion.windowID = wid;
    event.motion.timestamp = SDL_GetTicksNS();
    if (event.motion.type == 0x403) {
        event.wheel.mouseX = delivered.x;
        event.wheel.mouseY = delivered.y;
        memcpy(out, &event, sizeof(event));
        return true;
    }
    event.motion.x = fminf(w-1, fmaxf(0, event.motion.x*w));
    event.motion.y = fminf(h-1, fmaxf(0, event.motion.y*h));
    if (event.motion.type == 0x400) {
        event.motion.xrel *= w;
        event.motion.yrel *= h;
    }
    if (consume) {
        delivered.x = event.motion.x;
        delivered.y = event.motion.y;
        if (event.motion.type == 0x400) delivered.mask = event.motion.state;
        else {
            uint32_t bit = 1u << (event.button.button-1);
            if (event.button.down) delivered.mask |= bit;
            else delivered.mask &= ~bit;
            NSLog(@"[AzaleaInput] game read button=%d down=%d window=%u at %.1f,%.1f of %dx%d",
                event.button.button, event.button.down, wid, delivered.x, delivered.y, w, h);
        }
        active = true;
    }
    memcpy(out, &event, sizeof(event));
    return true;
}

bool AZL_PollEvent(void *out) {
    return readPointer(out, true, 0, UINT32_MAX) || SDL_PollEvent(out);
}
int AZL_PeepEvents(void *out, int n, int action, uint32_t low, uint32_t high) {
    if ((action == 1 || action == 2) && (n > 0 || !out) &&
        readPointer(out, action == 2, low, high)) return 1;
    return SDL_PeepEvents(out, n, action, low, high);
}
bool AZL_WaitEventTimeout(void *out, int ms) {
    uint64_t start = SDL_GetTicksNS();
    do {
        if (readPointer(out, true, 0, UINT32_MAX)) return true;
        int wait = ms < 0 ? 12 : ms - (int)((SDL_GetTicksNS()-start)/1000000);
        if (wait <= 0) return SDL_PollEvent(out);
        if (SDL_WaitEventTimeout(out, MIN(wait,12))) return true;
    } while (ms < 0 || (SDL_GetTicksNS()-start)/1000000 < (uint64_t)ms);
    return false;
}
bool AZL_WaitEvent(void *out) { return AZL_WaitEventTimeout(out,-1); }
uint32_t AZL_GetMouseState(float *x, float *y) {
    if (!active) return SDL_GetMouseState(x,y);
    if (x) *x = delivered.x;
    if (y) *y = delivered.y;
    return delivered.mask;
}
uint32_t AZL_GetGlobalMouseState(float *x, float *y) {
    return active ? AZL_GetMouseState(x,y) : SDL_GetGlobalMouseState(x,y);
}
void *AZL_GetMouseFocus(void) { return active ? gameWindow() : SDL_GetMouseFocus(); }

// Minecraft queries held keys when focus changes. Keep SDL's own state intact.
#import "AzaleaGamePointer.h"
extern const unsigned char *SDL_GetKeyboardState(int *);
extern uint16_t SDL_GetModState(void);
const unsigned char *AZL_GetKeyboardState(int *length) {
    static _Thread_local unsigned char combined[512];
    int n = 0;
    const unsigned char *physical = SDL_GetKeyboardState(&n);
    if (length) *length = n;
    if (!physical || n <= 0 || n > 512) return physical;
    memcpy(combined,physical,n);
    Class<AzaleaPointerSink> sink = (Class<AzaleaPointerSink>)NSClassFromString(@"AzaleaGamePointer");
    [sink mergeKeys:combined count:n];
    return combined;
}
uint16_t AZL_GetModState(void) {
    Class<AzaleaPointerSink> sink = (Class<AzaleaPointerSink>)NSClassFromString(@"AzaleaGamePointer");
    return SDL_GetModState() | [sink mergeKeys:NULL count:0];
}
