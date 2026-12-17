#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>

// SDL3 public event layout. SDL_PushEvent reads all 128 bytes.
typedef union {
    struct {
        uint32_t type, reserved;
        uint64_t timestamp;
        uint32_t windowID, which, state;
        float x, y, xrel, yrel;
    } motion;
    struct {
        uint32_t type, reserved;
        uint64_t timestamp;
        uint32_t windowID, which;
        uint8_t button, down, clicks, padding;
        float x, y;
    } button;
    struct {
        uint32_t type, reserved;
        uint64_t timestamp;
        uint32_t windowID, which;
        float x, y;
        uint32_t direction;
        float mouseX, mouseY;
        int32_t integerX, integerY;
    } wheel;
    uint64_t alignment;
    uint8_t padding[128];
} AzaleaSDLEvent;

_Static_assert(sizeof(AzaleaSDLEvent) == 128, "SDL event size");
_Static_assert(offsetof(AzaleaSDLEvent, motion.x) == 28, "SDL motion coordinates");
_Static_assert(offsetof(AzaleaSDLEvent, button.x) == 28, "SDL button coordinates");

typedef struct {
    float x, y;
    uint32_t mask;
} AzaleaPointer;

typedef bool (*AzaleaPush)(void *);

static inline bool AzaleaMotion(AzaleaPointer *p, AzaleaPush push, uint32_t id,
                                float x, float y, bool relative) {
    if (!id || !push) return false;
    AzaleaSDLEvent e = {0};
    e.motion.type = 0x400;
    e.motion.windowID = id;
    e.motion.state = p->mask;
    e.motion.xrel = relative ? x : x - p->x;
    e.motion.yrel = relative ? y : y - p->y;
    p->x = relative ? p->x + x : x;
    p->y = relative ? p->y + y : y;
    e.motion.x = p->x;
    e.motion.y = p->y;
    return push(&e);
}

static inline bool AzaleaButton(AzaleaPointer *p, AzaleaPush push, uint32_t id,
                                 int button, bool down) {
    if (!id || !push || button < 0 || button > 7) return false;
    // Minecraft hit-tests the last motion event, even when a button carries x/y.
    if (down) AzaleaMotion(p, push, id, p->x, p->y, false);
    AzaleaSDLEvent e = {0};
    e.button.type = down ? 0x401 : 0x402;
    e.button.windowID = id;
    e.button.button = button == 1 ? 3 : button == 2 ? 2 : button + 1;
    e.button.down = down;
    e.button.clicks = 1;
    e.button.x = p->x;
    e.button.y = p->y;
    uint32_t bit = 1u << (e.button.button - 1);
    if (!push(&e)) return false;
    p->mask = down ? (p->mask | bit) : (p->mask & ~bit);
    return true;
}
