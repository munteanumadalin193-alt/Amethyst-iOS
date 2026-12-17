#pragma once
#import "utils.h"
#include "amethyst_rust.h"

typedef enum { AZTap, AZHold, AZControl, AZMouse, AZPad } AZSource;

// UIKit and GameController callbacks run on the main queue. A release only
// reaches Minecraft after the last owner of this button has let go.
static inline void AZButton(AZSource source, int button, BOOL down) {
    if (am_button(button, source, down)) {
        CallbackBridge_nativeSendMouseButton(button, down, 0);
    }
}

static inline void AZReleaseSource(AZSource source) {
    for (int i = 0; i < 8; i++) AZButton(source, i, NO);
}
