#!/bin/bash
set -uo pipefail
cd "$(dirname "$0")/.."
HELPER="dist/Android Connect.app/Contents/Resources/mtp-helper"
if [[ ! -x "$HELPER" ]]; then echo "Build Android Connect 0.1.6 first."; exit 1; fi
mkdir -p build
{
  echo '=== Architecture ==='; uname -m
  echo '=== Linked libraries ==='; otool -L "$HELPER"
  echo '=== Single session: storage + repeated root listing + subfolder ==='
  python3 scripts/probe-session.py "$HELPER"
} 2>&1 | tee build/usb.log
exit "${PIPESTATUS[0]}"
