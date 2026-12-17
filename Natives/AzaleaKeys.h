#pragma once
// GLFW control layout values to SDL3 USB scancodes.
static inline int AzaleaScan(int key) {
    if (key >= 65 && key <= 90) return key - 65 + 4;
    if (key >= 49 && key <= 57) return key - 49 + 30;
    if (key >= 290 && key <= 301) return key - 290 + 58;
    if (key >= 302 && key <= 313) return key - 302 + 104;
    if (key >= 321 && key <= 329) return key - 321 + 89;
    if (key >= 340 && key <= 347) {
        const int mods[] = {225,224,226,227,229,228,230,231};
        return mods[key-340];
    }
    if (key >= 256 && key <= 269) {
        const int nav[] = {41,40,43,42,73,76,79,80,81,82,75,78,74,77};
        return nav[key-256];
    }
    switch (key) {
        case 32:return 44; case 39:return 52; case 44:return 54;
        case 45:return 45; case 46:return 55; case 47:return 56;
        case 48:return 39; case 59:return 51; case 61:return 46;
        case 91:return 47; case 92:return 49; case 93:return 48;
        case 96:return 53; case 280:return 57; case 281:return 71;
        case 282:return 83; case 283:return 70; case 284:return 72;
        case 320:return 98; case 330:return 99; case 331:return 84;
        case 332:return 85; case 333:return 86; case 334:return 87;
        case 335:return 88; case 336:return 103; case 348:return 118;
        default:return 0;
    }
}
static inline int AzaleaKeycode(int key, int scan) {
    if (key >= 65 && key <= 90) return key+32;
    if (key >= 32 && key <= 96) return key;
    switch (key) {
        case 256:return 27; case 257:return 13; case 258:return 9;
        case 259:return 8; case 261:return 127;
        default:return 0x40000000 | scan;
    }
}
