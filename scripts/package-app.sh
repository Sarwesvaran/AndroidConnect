#!/bin/bash
# Package an existing Xcode Release build. Local ad-hoc signing only.
set -euo pipefail
if [[ -f "$PWD/project.yml" && -d "$PWD/build/Derived" ]]; then
  ROOT="$PWD"
else
  ROOT="$(cd "$(dirname "$0")/.." && pwd)"
fi
cd "$ROOT"
PRODUCTS="build/Derived/Build/Products/Release"
APP="$PRODUCTS/Android Connect.app"
[[ -f "$APP/Contents/MacOS/Android Connect" ]] || { echo 'Compiled application missing; run scripts/build.sh first.' >&2; exit 1; }
mkdir -p dist
STAGE=$(mktemp -d "${TMPDIR:-/tmp}/android-connect-package.XXXXXX")
trap 'rm -rf "$STAGE"' EXIT
OUT="$STAGE/Android Connect.app"
echo 'Packaging compiled app without Finder metadata...'
/usr/bin/ditto --norsrc --noextattr "$APP" "$OUT"
FRAMEWORK="$OUT/Contents/Frameworks/Sparkle.framework"
SOURCE="$PRODUCTS/Sparkle.framework"
# Prefer a fresh framework from SwiftPM, retaining upstream nested signatures.
if [[ -f "$SOURCE/Sparkle" ]]; then
  mkdir -p "$OUT/Contents/Frameworks"
  rm -rf "$FRAMEWORK"
  /usr/bin/ditto --norsrc --noextattr "$SOURCE" "$FRAMEWORK"
elif [[ ! -f "$FRAMEWORK/Sparkle" ]]; then
  echo "Sparkle framework missing: $SOURCE" >&2; exit 1
fi
HELPER="$OUT/Contents/Resources/mtp-helper"
MONITOR="$OUT/Contents/MacOS/usb-monitor"
AGENT="$OUT/Contents/Library/LaunchAgents/com.sarvstechnologies.androidconnect.usb-monitor.plist"
[[ -x "$HELPER" && -x "$MONITOR" && -f "$AGENT" && -f "$FRAMEWORK/Sparkle" ]] || { echo 'Required MTP helper or Sparkle framework missing.' >&2; exit 1; }
# Apple QA1940: clear resource forks and Finder info from the generated bundle.
/usr/bin/xattr -cr "$OUT"
echo 'Signing nested code and application (local development)...'
/usr/bin/codesign --force --sign - "$HELPER"
/usr/bin/codesign --force --sign - "$MONITOR"
if ! /usr/bin/codesign --verify --deep --strict "$FRAMEWORK"; then
  /usr/bin/codesign --force --sign - "$FRAMEWORK"
fi
/usr/bin/codesign --verify --deep --strict --verbose=2 "$FRAMEWORK"
# Local ad-hoc build only: no hardened runtime / library validation.
# Production Developer ID builds must use hardened runtime and proper signing.
/usr/bin/codesign --force --options 0 --sign - "$OUT"
/usr/bin/codesign --verify --deep --strict --verbose=2 "$OUT"
/usr/bin/ditto -c -k --norsrc --keepParent "$OUT" "$STAGE/AndroidConnect-macOS.zip"
# Replace old output only after successful signing and archive creation.
rm -rf 'dist/Android Connect.app'
/usr/bin/ditto --norsrc --noextattr "$OUT" 'dist/Android Connect.app'
mv -f "$STAGE/AndroidConnect-macOS.zip" dist/AndroidConnect-macOS.zip
# Finder metadata can be added when copying into the project directory.
/usr/bin/xattr -cr 'dist/Android Connect.app'
/usr/bin/codesign --verify --deep --strict --verbose=2 'dist/Android Connect.app'
/usr/bin/otool -L 'dist/Android Connect.app/Contents/MacOS/Android Connect'
printf '\nBuilt: %s/dist/Android Connect.app\n' "$PWD"
