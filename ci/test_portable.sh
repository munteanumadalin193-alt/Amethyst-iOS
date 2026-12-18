#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cargo build --locked --manifest-path rust_core/Cargo.toml --target-dir rust_core/target
libs=(-lm -lpthread -ldl)
if [[ "$(uname)" == Darwin ]]; then libs+=(-framework Security -framework CoreFoundation -liconv); fi
cc -std=c11 -Wall -Werror ci/test_core.c rust_core/target/debug/libamethyst_core.a "${libs[@]}" -o "$work/core"
"$work/core"
cc -std=c11 -Wall -Werror ci/test_mouse.c -o "$work/mouse"
"$work/mouse"
mkdir "$work/classes"
cat >"$work/KeyEvent.java" <<'JAVA'
package net.minecraft.client.input;
public final class KeyEvent {
    public final int scan, mods;
    public KeyEvent(int scan, int code, int mods, boolean repeat) {
        this.scan = scan;
        this.mods = mods;
    }
}
JAVA
javac -d "$work/classes" JavaApp/src/patchjna_agent/net/kdt/patchjna/{AzaleaPointer,AzaleaJoin}.java ci/PointerSmoke.java ci/JoinSmoke.java "$work/KeyEvent.java"
java -cp "$work/classes" net.kdt.patchjna.PointerSmoke
java -cp "$work/classes" net.kdt.patchjna.JoinSmoke
