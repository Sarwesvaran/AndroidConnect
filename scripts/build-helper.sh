#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
DEST="$1"
mkdir -p "$DEST"
# Homebrew libraries are runtime prerequisites in the development build.
export PKG_CONFIG_PATH="$(brew --prefix libmtp)/lib/pkgconfig:$(brew --prefix libusb)/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
# shellcheck disable=SC2046
clang -O2 -Wall -Wextra "$ROOT/Helper/mtp.c" $(pkg-config --cflags --libs libmtp) -o "$DEST/mtp-helper"
/usr/bin/xattr -c "$DEST/mtp-helper"
# Final signing is performed by package-app.sh.
