#!/bin/bash
# No credentials used for the feed; compare with the actual staged appcast.
set -euo pipefail
cd "$(dirname "$0")/.."
REPO="${1:-Sarwesvaran/AndroidConnect}"
VERSION="$(awk '/^[[:space:]]*MARKETING_VERSION:/ {print $2; exit}' project.yml)"
DIR="dist/release/v$VERSION"
[[ -f "$DIR/appcast.xml" ]] || { echo "Missing staged $DIR/appcast.xml"; exit 1; }
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
FEED="https://github.com/$REPO/releases/latest/download/appcast.xml"
echo "Fetching public feed: $FEED"
/usr/bin/curl --fail --silent --show-error --location --max-time 40 "$FEED" -o "$TMP/appcast.xml"
cmp "$DIR/appcast.xml" "$TMP/appcast.xml" || { echo 'Public feed differs from staged feed; check Latest release.'; exit 1; }
ARCHIVE="$(python3 - "$TMP/appcast.xml" <<'PY'
import sys, xml.etree.ElementTree as E
print(E.parse(sys.argv[1]).find('./channel/item/enclosure').attrib['url'])
PY
)"
echo "Downloading signed public archive for verification: $ARCHIVE"
/usr/bin/curl --fail --silent --show-error --location --max-time 600 "$ARCHIVE" -o "$TMP/archive.zip"
cmp "$DIR/AndroidConnect-$VERSION-arm64.zip" "$TMP/archive.zip" || { echo 'Public archive differs from signed local file.'; exit 1; }
echo 'PASS: Public feed and archive match staged release. Now test installation from the older app.'
