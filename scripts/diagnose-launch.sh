#!/bin/bash
set -uo pipefail
cd "$(dirname "$0")/.."
APP="dist/Android Connect.app"
EXE="$APP/Contents/MacOS/Android Connect"
[[ -x "$EXE" ]] || { echo "Missing executable: $EXE"; exit 1; }
mkdir -p build
{
  /usr/bin/sw_vers
  /usr/bin/file "$EXE"
  /usr/bin/codesign -dv --verbose=4 "$APP" 2>&1
  /usr/bin/codesign --verify --deep --strict --verbose=2 "$APP" 2>&1
  /usr/bin/otool -L "$EXE"
  /usr/bin/otool -l "$EXE" | grep -A2 LC_RPATH
  ls -l "$APP/Contents/Frameworks/Sparkle.framework/Sparkle"
  echo "Launching executable directly; close app to finish if successful."
  "$EXE"
} 2>&1 | tee build/launch.log
