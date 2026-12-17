#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.cargo/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
exec gmake RUST_TARGET="$1" JOBS="$(sysctl -n hw.ncpu)" dsym package
