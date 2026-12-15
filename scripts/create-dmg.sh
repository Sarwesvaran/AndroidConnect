#!/bin/bash
# Developer-install disk image, not notarized. The input app is never modified.
set -euo pipefail
[[ $# == 2 && -d "$1" ]] || { echo 'Usage: create-dmg.sh /path/to/app /path/to/output.dmg'; exit 2; }
APP="$1"; OUT="$2"
[[ "$OUT" == *.dmg ]] || { echo 'Output must end in .dmg'; exit 2; }
/usr/bin/codesign --verify --deep --strict "$APP"
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/ac-dmg.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
mkdir "$STAGE/image"
/usr/bin/ditto --norsrc --noextattr "$APP" "$STAGE/image/Android Connect.app"
ln -s /Applications "$STAGE/image/Applications"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cp "$ROOT/INSTALL_NEW_MAC.md" "$STAGE/image/Read Me.txt"
# Clean the staged copy without changing the signed payload.
/usr/bin/xattr -cr "$STAGE/image/Android Connect.app"
/usr/bin/codesign --verify --deep --strict "$STAGE/image/Android Connect.app"
/usr/bin/hdiutil create -volname 'Android Connect' -srcfolder "$STAGE/image" -format UDZO -ov "$STAGE/install.dmg"
/usr/bin/hdiutil verify "$STAGE/install.dmg"
mkdir -p "$(dirname "$OUT")"
mv -f "$STAGE/install.dmg" "$OUT"
echo "Created $OUT"
