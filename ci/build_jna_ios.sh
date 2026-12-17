#!/bin/bash
# Build the dispatcher from JNA 5.19.1 sources against the iPhoneOS SDK.
# No desktop binary is shipped. JNA is used under its Apache 2.0 option.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
out="$root/Natives/build"
work="$out/jna-ios"
mkdir -p "$work/headers" "$work/native" "$work/dist"
cd "$work"

rev=1a91122853f6ab6f1fb2a4a284a6cf2ed8af0a4d
while read -r blob path; do
    if [[ ! -f "$path" || "$(git hash-object --no-filters "$path")" != "$blob" ]]; then
        curl -fsSL --retry 3 "https://raw.githubusercontent.com/java-native-access/jna/$rev/$path" -o "$path"
    fi
    [[ "$(git hash-object --no-filters "$path")" == "$blob" ]] || { echo "Invalid JNA source: $path"; exit 1; }
done <<'SOURCES'
7872693315f036270bdf930a6aee5f4eb6c7b8b5 native/callback.c
8a03a643b9671b331436e84328b6699ece291989 native/dispatch.c
aa50231f558df24a3848810a601f39dcc362bd6a native/dispatch.h
8114e422d5642aae14cdc4728e5f120c4b94c23f native/protect.h
9faaa7cc42e03353c5a4a48c280b44fce52a6ac5 native/snprintf.h
575d007b93a9cb2e725d09d95fa60b8e0e40c8c3 dist/jna.jar
f433b1a53f5b830a205fd2df78e2b34974656c7b AL2.0
9d95afbeb58a153669393e633af39b48fd4ca94c LICENSE
SOURCES

jdk="${1:?path to JDK 8}"
"$jdk/bin/javah" -classpath dist/jna.jar -d headers com.sun.jna.Native com.sun.jna.Function

ffi=libffi-3.5.2
curl -fsSL --retry 3 -o ffi.tar.gz "https://github.com/libffi/libffi/releases/download/v3.5.2/$ffi.tar.gz"
echo "f3a3082a23b37c293a4fcd1053147b371f2ff91fa7ea1b2a52e335676bac82dc  ffi.tar.gz" | shasum -a 256 -c -
tar xzf ffi.tar.gz
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
cc="$(xcrun --sdk iphoneos --find clang)"
target="-target arm64-apple-ios14.0 -isysroot $sdk"
(
    cd "$ffi"
    export CC="$cc $target" CFLAGS="-O2 -fPIC" CCAS="$cc $target"
    export CXX="$(xcrun --sdk iphoneos --find clang++) $target"
    export AR="$(xcrun --find ar)" RANLIB="$(xcrun --find ranlib)"
    ./configure --host=aarch64-apple-darwin --disable-shared --enable-static \
        --disable-docs --disable-multi-os-directory --disable-dependency-tracking
    gmake -j4
)
archive="$(find "$work/$ffi" -path '*/.libs/libffi.a' -print | sed -n '1p')"
test -s "$archive"
inc="$(dirname "$(dirname "$archive")")/include"
# JNI ABI and API checksum from JNA's common.xml, independent of the Java package version.
"$cc" -target arm64-apple-ios14.0 -isysroot "$sdk" -O2 -dynamiclib \
    -I"$jdk/include" -I"$jdk/include/darwin" -Iheaders -I"$inc" -I"$ffi/include" \
    -D_REENTRANT -DNO_JAWT -DTARGET_RT_MAC_CFM=0 -DFFI_STATIC_BUILD \
    '-DJNA_JNI_VERSION="7.0.4"' '-DCHECKSUM="5fb98531302accd485c534c452dd952a"' \
    native/dispatch.c native/callback.c "$archive" -framework Foundation \
    -Wl,-install_name,@rpath/libjnidispatch.dylib -o "$out/libjnidispatch.dylib"
xcrun lipo -archs "$out/libjnidispatch.dylib" | grep -w arm64
xcrun vtool -show-build "$out/libjnidispatch.dylib" | grep -E 'platform +IOS$'
xcrun nm -gU "$out/libjnidispatch.dylib" > symbols.txt
grep -F _Java_com_sun_jna_Native_initIDs symbols.txt
grep -F _Java_com_sun_jna_Native_getNativeVersion symbols.txt
cat LICENSE AL2.0 "$ffi/LICENSE" > "$work/JNA-Licenses.txt"
