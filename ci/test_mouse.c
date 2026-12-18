#include "../Natives/AzaleaMouse.h"
#include <assert.h>
#include <stdio.h>
static AzaleaSDLEvent events[16];
static int n;
static bool capture(void *event) {
    events[n++] = *(AzaleaSDLEvent *)event;
    return true;
}
int main(void) {
    AzaleaPointer p = {0};
    assert(!AzaleaButton(&p, capture, 0, 0, true));
    assert(AzaleaMotion(&p, capture, 5, 420, 192, false));
    assert(AzaleaButton(&p, capture, 5, 0, true));
    assert(n == 3 && events[1].motion.type == 0x400);
    assert(events[1].motion.x == 420 && events[1].motion.y == 192);
    assert(events[2].button.type == 0x401 && events[2].button.down);
    assert(events[2].button.windowID == 5 && events[2].button.button == 1);
    assert(events[2].button.x == 420 && events[2].button.y == 192);
    assert(AzaleaMotion(&p, capture, 5, -10, 2, true));
    assert(events[3].motion.state == 1 && events[3].motion.x == 410);
    assert(AzaleaButton(&p, capture, 5, 0, false));
    assert(events[4].button.type == 0x402 && !events[4].button.down && !p.mask);
    assert(AzaleaButton(&p, capture, 5, 1, true));
    assert(events[6].button.button == 3 && p.mask == 4);
    assert(AzaleaButton(&p, capture, 5, 2, true));
    assert(AzaleaMotion(&p, capture, 5, 14, -4, true));
    assert(events[9].motion.state == 6);
    assert(AzaleaButton(&p, capture, 5, 1, false));
    assert(AzaleaMotion(&p, capture, 5, -1, 3, true));
    assert(events[11].motion.state == 2);
    assert(AzaleaButton(&p, capture, 5, 2, false));
    assert(p.mask == 0);
    puts("Passed SDL dragging and simultaneous right/middle holds during camera motion");
}
