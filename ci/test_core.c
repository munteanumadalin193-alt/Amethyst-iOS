#include "../Natives/amethyst_rust.h"
#include "../Natives/AzaleaKeys.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>

int main(void) {
    _Static_assert(sizeof(AmEvent) == 16 && offsetof(AmEvent, a) == 4, "event ABI");
    assert(AzaleaScan(340) == 225 && AzaleaScan(87) == 26);
    assert(AzaleaScan(292) == 60 && AzaleaScan(66) == 5);
    assert(AzaleaKeycode(87, 26) == 'w');
    AmEvent e;
    assert(!am_pop(NULL) && !am_pop(&e));
    const int keys[] = {340, 87, 65, 65, 87, 340};
    for (int i = 0; i < 6; ++i)
        assert(am_push((AmEvent){1005, keys[i], 0, i < 3, i < 5}, i >= 3));
    for (int i = 0; i < 6; ++i) {
        assert(am_pop(&e));
        assert(e.a == keys[i] && e.c == (i < 3) && e.d == (i < 5));
    }
    for (int i=0;i<15360;i++) assert(am_push((AmEvent){.a=i}, false));
    assert(!am_push((AmEvent){0}, false));
    assert(am_push((AmEvent){.a=340,.c=0}, true));
    for (int i=0;i<15360;i++) assert(am_pop(&e) && e.a == i);
    assert(am_pop(&e) && e.a==340 && e.c==0 && !am_pop(&e));
    assert(am_button(1, 3, true));
    assert(!am_button(1, 0, true) && !am_button(1, 0, false));
    assert(am_reset_button(1) && !am_reset_button(1));
    AmSwipe swipe = {0};
    assert(am_swipe(&swipe, 6) == 0 && am_swipe(&swipe, 6) == 1);
    AmDelta look = am_look(1, 0, 1./60);
    assert(fabs(look.x - 18) < 0.0001 && look.y == 0);
    assert(!am_verify(NULL, NULL));
    puts("Passed Rust C ABI, Shift+W+A, release capacity, gestures and key mapping");
}
