#!/bin/bash
set -euo pipefail
cd "$1"
# Link against the same SDL that LWJGL uses. Keep its original entry points
# available for all real platform events and re-export the rest of its API.
sdl="$PWD/libSDL3.dylib"
out="$PWD/libAzaleaSDL.dylib"
install_name_tool -id @loader_path/libSDL3.dylib "$sdl"
ldid -S "$sdl"
xcrun --sdk iphoneos clang -arch arm64 -miphoneos-version-min=14.0 -O2 -dynamiclib \
    -fobjc-arc -framework Foundation -install_name @rpath/libAzaleaSDL.dylib \
    -Wl,-headerpad_max_install_names -Wl,-reexport_library,"$sdl" \
    "$2/Natives/AzaleaSDL.m" -o "$out"
otool -L "$out" | grep -F '@loader_path/libSDL3.dylib'
ldid -S "$out"
