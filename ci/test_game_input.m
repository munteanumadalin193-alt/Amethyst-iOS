#import "../Natives/AzaleaSDL.m"
#include <assert.h>

static int helper, mainWindow;
static int polls;
bool SDL_PollEvent(void *out) { polls++; return false; }
int SDL_PeepEvents(void *out, int n, int op, uint32_t low, uint32_t high) { return 0; }
bool SDL_WaitEventTimeout(void *out, int ms) { return false; }
uint32_t SDL_GetMouseState(float *x, float *y) { return 0; }
uint32_t SDL_GetGlobalMouseState(float *x, float *y) { return 0; }
void *SDL_GetMouseFocus(void) { return NULL; }
void *SDL_GetKeyboardFocus(void) { return &helper; }
void **SDL_GetWindows(int *n) {
    static void *windows[] = {&helper, &mainWindow};
    *n = 2;
    return windows;
}
void SDL_free(void *p) {}
uint32_t SDL_GetWindowID(void *w) { return w == &helper ? 1 : 2; }
uint64_t SDL_GetWindowFlags(void *w) { return w == &helper ? 8 : 0; }
bool SDL_GetWindowSize(void *win, int *w, int *h) { *w=900; *h=400; return true; }
uint64_t SDL_GetTicksNS(void) { return 123456; }

static void submit(NSDictionary *args) {
    [NSNotificationCenter.defaultCenter postNotificationName:@"dev.munteanu.azalea.pointer" object:nil userInfo:args];
}
int main(void) {
    @autoreleasepool {
        submit(@{@"x":@0.25, @"y":@0.25});
        submit(@{@"x":@0.50, @"y":@0.45});
        submit(@{@"button":@0, @"down":@YES});
        submit(@{@"button":@0, @"down":@NO});
        AzaleaSDLEvent e;
        assert(AZL_PollEvent(NULL));
        assert(AZL_PollEvent(&e) && e.motion.type==0x400);
        assert(e.motion.x==450 && e.motion.y==180 && e.motion.windowID==2);
        assert(AZL_PeepEvents(&e,1,1,0x401,0x402)==1);
        assert(AZL_PollEvent(&e) && e.button.type==0x401 && e.button.down);
        float x, y;
        assert(AZL_GetMouseState(&x,&y)==1 && x==450 && y==180);
        assert(AZL_GetMouseFocus()==&mainWindow);
        assert(AZL_WaitEventTimeout(&e,1) && e.button.type==0x402);
        assert(!AZL_GetMouseState(&x,&y));
        submit(@{@"wheel":@YES, @"x":@0, @"y":@(-2)});
        assert(AZL_PollEvent(&e) && e.wheel.type == 0x403);
        assert(e.wheel.y == -2 && e.wheel.integerY == -2);
        assert(e.wheel.mouseX == 450 && e.wheel.mouseY == 180);
        assert(!AZL_PollEvent(&e) && polls==1);
        puts("Passed SDL game-side input delivery");
    }
}
const unsigned char *SDL_GetKeyboardState(int *n) {
    static unsigned char keyboard[512];
    *n = 512;
    return keyboard;
}
uint16_t SDL_GetModState(void) { return 0; }
