# Azalea input and runtime port

## Baseline and evidence

The branch starts at `main` (`f98c413`) and includes its descendant `azalea-ios` (`5c7cadd`) before the port. The 27 existing commits include direct 26.4 mouse delivery, SDL integration, held keys, relative look and committed text. Use `git diff 5c7cadd..HEAD` to see only the port. Keep the app, agent and native libraries from the same build.

The reference ZIP contains 1,459 decompiled Java files. `xyz/flarial/azalea/BuildConfig.java` identifies build 10000020, beta 0.20. The archive includes Kotlin metadata and decompiler stubs. It contains no companion client JAR, shader assets or Android app resources. No complete list of differences from a specific upstream PojavLauncher revision can be inferred from this archive.

| Reference code | iOS implementation and limits |
| --- | --- |
| `AzaleaClientButton`, `MainActivity` | Right Shift (344) from the game menu or an optional floating controller icon. Drag to save a relative position. The floating control hides outside gameplay. |
| `AzaleaClientMod`, `AzaleaClientBuilds`, `LaunchCatalog`, `AzaleaOptiFine` | Android adds version-specific mod files via Fabric or loader arguments. Their implementations are absent. The iOS shortcut requires a compatible installed mod. This port does not install those builds or their OptiFine dependencies. |
| Hitbox and HUD search | No hitbox renderer, color settings or keystroke HUD implementation located. The iOS Hitboxes action sends the default F3+B sequence. Minecraft owns rendering and state. Remapped keys and mods can change this. The 26.4 keyboard handler uses the debug modifier and the default hitbox scancode is 5 (B). |
| Native overlay additions | Sprint and Sneak hold the default Ctrl and Shift bindings. Use Minecraft's Hold mode. Zoom magnifies the game surface 2× while grabbed. Keystrokes shows WASD, Space, Shift and Ctrl only. Metal FPS HUD uses the existing Metal developer HUD on supported surfaces with iOS 16 or later. Perspective sends F5 and Debug screen sends F3. |
| `FlajavaQuickSettings`, `ControlWorkspaceUiKt`, `FlajavaGamepadMapperActivity` | The existing Settings and custom control editor remain available for resolution, gestures, sensitivity, gyro and layouts. The Android editor, keyboard panning and every Android setting have not been recreated. |
| `skins/SkinApi`, `SkinsModel`, `FlajavaSkinsKt` | The Skin & cape menu supports classic/slim PNG upload, skin reset, owned cape activation and removal via Minecraft Services. This edits the signed-in profile. There is no pixel editor, public texture browser or 3D preview. |
| `InGUIEventProcessor`, `InGameEventProcessor`, `TapDetector`, `PointerTracker`, `LeftClickGesture`, `RightClickGesture`, `Scroller` | Native recognizers, fractional scroll accumulation, source-specific holds and sequenced release timers. The reference uses multi-touch scrolling. One-finger vertical scrolling is an iOS extension. The direct agent checks for the Creative inventory when the screen API is available. Older versions use a vertical pan in direct menu mode. Two fingers still work in virtual mouse mode. |
| `Gamepad`, `GamepadJoystick`, `TouchCharInput` | Radial deadzone, frame-time clamp and neutralization on disconnect. Hardware characters reach the existing Unicode bridge. UIKit keeps first-responder ownership for editing, IME composition and paste. |
| `LauncherActivityKt`, `RuntimeChoices`, `NewJREUtil` | Open a default row in Manage Java Runtimes to see version-compatible downloads even with no external JRE. The profile picker retains version IDs and the default entry. The URLs serve iOS ARM64 builds. |
| `MicrosoftBackgroundLogin`, `FlajavaMicrosoftActivity` | Form POST, state check, token rotation fallback, XSTS error handling, validated response shapes, non-destructive keychain updates and recovery from failed sign-in. No account policy changes. |
| `DiscoverModsModel`, `ProfileModsModel`, `ModpackModel`, `ProfileUpdateChecker` | Android discovery, profile updating and modpack UI are outside the in-game menu. Existing iOS installers remain in place. |

## Files and execution

* `Natives/SurfaceViewController.m`, `.h`, `+Navigation.m` and `+Appearance.m` implement UIKit gestures, shortcuts, HUD and profile actions. `Natives/AZInput.h`, `input/ControllerInput.*`, `input/KeyboardInput.*`, `input_bridge_v3.m` and `utils.h` route events.
* `Natives/AzaleaGamePointer.*` and `JavaApp/src/patchjna_agent/net/kdt/patchjna/AzaleaPointer.java` handle the direct path. Event -6 carries wheel deltas. `Natives/AzaleaMouse.h` and `AzaleaSDL.m` implement the SDL fallback.
* `Natives/MinecraftResourceDownloadTask.m` sends asset indexes to Rust. `AZTransfer.h` runs HTTPS through NSURLSession on worker requests. Up to four workers check and download assets. Verified files are staged beside the destination and renamed. Existing local-account download restrictions remain. Version metadata, libraries and modpacks retain the existing native download manager. SHA verification streams files in Rust.
* `Natives/LauncherPrefManageJREViewController.m` and `LauncherProfileEditorViewController.m` implement runtime selection. One selected runtime downloads and extracts on a background worker. The installer checks pinned SHA-256 values, rejects unsupported versions, skips archive links and verifies Darwin ARM64, major version, JLI and JVM files before publishing. Changed upstream ZIPs require manual pin review. Executing downloaded code depends on the installation method and signing environment.
* `Natives/AccountListViewController.m`, `LauncherNavigationController.m` and `authenticator/MicrosoftAuthenticator.m` handle sign-in and error presentation.

## Rust interface

The release crate is a static library with panic abort. `Natives/amethyst_rust.h` is generated by cbindgen. The legacy Xcode target invokes `ci/xcode-build.sh`, which calls GNU Make. The native target builds the archive before CMake links it into AngelAuraAmethyst. No Rust dynamic library, entitlement or JIT change is required.

| Rust source | Exports | Contract |
| --- | --- | --- |
| `input.rs` | `am_button`, `am_reset_button`, `am_tap_begin`, `am_tap_end`, `am_swipe`, `am_look` | Fixed state, caller-owned tap and swipe structs, no allocation or blocking. |
| `input.rs` | `am_push`, `am_pop` | Bounded multiple-producer, single-consumer GLFW queue. Each poll drains a stable batch for multi-window replay. 1,024 of 16,384 slots are reserved for releases. A full queue returns false. The direct agent and SDL retain separate queues. |
| `assets.rs` | `am_verify`, `am_assets` | Worker-only streaming SHA-1 and SHA-256 and typed JSON asset indexes. Callbacks must remain valid until all workers return. |
| `runtime.rs` | `am_install_java` | Blocking worker-only verified ZIP and tar.xz installation for Java 8, 17, 21 and 25. |

No Rust heap pointer crosses the ABI with transferred ownership. String arguments are borrowed for the duration of each call. C owns all writable event and gesture storage. Rust drops temporary files, buffers and worker resources internally.

## Verification

On a host with Rust, GNU Make, a C compiler and a JDK, run from the repository root.

```sh
rustup target add aarch64-apple-ios aarch64-apple-ios-sim
cargo check --locked --manifest-path rust_core/Cargo.toml
cargo test --locked --manifest-path rust_core/Cargo.toml
bash ci/test_portable.sh
make rust
make rust RUST_TARGET=aarch64-apple-ios-sim
```

On macOS use `gmake`. For the ignored extraction test set `AM_JRE_FIXTURES` to an absolute directory with `8.zip`, `17.zip`, `21.zip` and `25.zip` from the Makefile URLs. Run `cargo test --locked --release --manifest-path rust_core/Cargo.toml -- --ignored`.

For complete packaging follow the README and development workflow. The Apple SDK tests include `ci/test_direct.sh`, `ci/test_game_input.m`, `ci/test_java_runtime.m` and `ci/check_ipa.py`.

### Physical-device acceptance

1. Test 1.21.x, a Fabulously Optimized instance and 26.4. Hold W+A with Shift, rotate, release A then W then Shift. Repeat with touchscreen, hardware keyboard and controller. Verify no unintended movement or crouch changes after backgrounding.
2. Type and paste Unicode and a server address into chat, inventory and mod search fields. Check composition, deletion, Return and cancellation. Confirm every character appears once.
3. Rapidly tap slots, then drag after a long press. Swipe vertically in Creative. Hold right and middle buttons while looking and release each independently. Change grab state during a tap and unplug the controller.
4. Toggle hitboxes twice with default bindings. Verify the movable Right Shift control with a compatible mod. Check Metal HUD support, zoom reset, layer order and rotation on iPhone and iPad.
5. Check slim and bundled runtime lists. Test interruption, corrupt archives and a successful boot. Exercise cancellation, refresh and expired authorization with a test account. Confirm the UI recovers. Check SideStore, AltStore and TrollStore signing and JIT separately.
