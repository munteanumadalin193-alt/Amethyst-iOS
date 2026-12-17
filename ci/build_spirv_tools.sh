#!/bin/bash
# Build the full SPIRV-Tools C interface used by LWJGL's shader validator.
set -euo pipefail
out="$PWD/Natives/build/spirv-tools-ios"
mkdir -p "$out"
cd "$out"
fetch_source() {
    local repo="$1" rev="$2"
    if [[ ! -d "$repo-$rev" ]]; then
        curl -fsSL --retry 3 "https://codeload.github.com/KhronosGroup/$repo/tar.gz/$rev" -o "$repo.tar.gz"
        tar xzf "$repo.tar.gz"
    fi
}
tools=233e5476792e94b8db96db8e6680e3d543537e91
headers=7944ae8122329d77f6618b5984bd95335828eb1a
fetch_source SPIRV-Tools "$tools"
fetch_source SPIRV-Headers "$headers"
grep -q "$headers" "SPIRV-Tools-$tools/DEPS"
cmake -S "SPIRV-Tools-$tools" -B build \
    -DSPIRV-Headers_SOURCE_DIR="$out/SPIRV-Headers-$headers" \
    -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_ARCHITECTURES=arm64 \
    -DCMAKE_OSX_SYSROOT=iphoneos -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0 \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_FLAGS_RELEASE="-O2 -DNDEBUG" \
    -DSPIRV_SKIP_EXECUTABLES=ON -DSPIRV_SKIP_TESTS=ON -DSPIRV_WERROR=OFF
cmake --build build --target SPIRV-Tools-shared --parallel "$(sysctl -n hw.ncpu)"
cp build/source/libSPIRV-Tools-shared.dylib libSPIRVTools.dylib
install_name_tool -id @rpath/libSPIRVTools.dylib libSPIRVTools.dylib
cat "SPIRV-Tools-$tools/LICENSE" "SPIRV-Headers-$headers/LICENSE" > SPIRV-Licenses.txt
