#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
DEST="$1"
mkdir -p "$DEST"
# Homebrew libraries are runtime prerequisites in the development build.
export PKG_CONFIG_PATH="$(brew --prefix libmtp)/lib/pkgconfig:$(brew --prefix libusb)/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
# shellcheck disable=SC2046
clang -O2 -Wall -Wextra "$ROOT/Helper/mtp.c" $(pkg-config --cflags --libs libmtp libusb-1.0) -o "$DEST/mtp-helper"
/usr/bin/xattr -c "$DEST/mtp-helper"
# Final signing is performed by package-app.sh.

# Build the passive per-user USB monitor and place its SMAppService LaunchAgent
# inside the app bundle (not in the source directory or system Library).
CONTENTS="$(dirname "$DEST")"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Library/LaunchAgents"
xcrun swiftc -swift-version 5 -O -target "$(uname -m)-apple-macos13.0" \
  -framework AppKit -framework IOKit "$ROOT/Monitor/USBMonitor.swift" \
  -o "$CONTENTS/MacOS/usb-monitor"
cp "$ROOT/Monitor/com.sarvstechnologies.androidconnect.usb-monitor.plist" "$CONTENTS/Library/LaunchAgents/"
/usr/bin/xattr -c "$CONTENTS/MacOS/usb-monitor"
