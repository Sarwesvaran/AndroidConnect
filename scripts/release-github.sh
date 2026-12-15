#!/bin/bash
# Build, validate and stage a release. Publish a draft only if --draft is supplied.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# == 2 || ( $# == 3 && "$3" == '--draft' ) ]] || { echo 'Usage: scripts/release-github.sh OWNER/REPO /path/to/Sparkle/bin [--draft]'; exit 2; }
REPO="$1"; TOOLS="$(cd "$2" && pwd)"; MODE="${3:-}"
[[ "$REPO" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || exit 2
[[ "$(uname -m)" == arm64 ]] || { echo 'This release feed is for Apple Silicon only.'; exit 1; }
[[ -x "$TOOLS/sign_update" ]] || { echo 'Sparkle sign_update missing.'; exit 1; }
FEED="$(/usr/libexec/PlistBuddy -c 'Print :SUFeedURL' Config/Info.plist)"
KEY="$(/usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' Config/Info.plist)"
[[ "$FEED" == "https://github.com/$REPO/releases/latest/download/appcast.xml" && -n "$KEY" ]] || { echo 'Run setup-github-updates.sh first.'; exit 1; }
if [[ "$MODE" == '--draft' ]]; then
  command -v gh >/dev/null; gh auth status
  [[ "$(gh repo view "$REPO" --json visibility --jq .visibility)" == PUBLIC ]] || { echo 'Sparkle feed requires a public repository.'; exit 1; }
  [[ -z "$(git status --porcelain)" ]] || { echo 'Commit your configured source before release.'; git status --short; exit 1; }
fi
./scripts/build.sh
APP='dist/Android Connect.app'; INFO="$APP/Contents/Info.plist"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$INFO")"; BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$INFO")"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$BUILD" =~ ^[0-9]+$ ]] || exit 1
[[ "$(/usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' "$INFO")" == "$KEY" ]] || exit 1
[[ "$(/usr/bin/lipo -archs "$APP/Contents/MacOS/Android Connect")" == arm64 ]] || { echo 'Wrong app architecture'; exit 1; }
[[ "$(/usr/bin/lipo -archs "$APP/Contents/Resources/mtp-helper")" == arm64 ]] || { echo 'Wrong helper architecture'; exit 1; }
/usr/bin/codesign --verify --deep --strict "$APP"
DIR="dist/release/v$VERSION"; mkdir -p "$DIR"
ARCHIVE="$DIR/AndroidConnect-$VERSION-arm64.zip"
cp dist/AndroidConnect-macOS.zip "$ARCHIVE"
"$TOOLS/sign_update" "$ARCHIVE" > "$DIR/signature.txt"
python3 scripts/create-appcast.py "$REPO" "$ARCHIVE" "$DIR/signature.txt" RELEASE_NOTES.md "$DIR/appcast.xml"
SIG="$(python3 - "$DIR/signature.txt" <<'PY'
import re,sys
print(re.search(r'sparkle:edSignature="([A-Za-z0-9+/=]+)"',open(sys.argv[1]).read())[1])
PY
)"
xcrun swift scripts/verify-release-signature.swift "$ARCHIVE" "$KEY" "$SIG"
(cd "$DIR"; shasum -a 256 "$(basename "$ARCHIVE")" appcast.xml > SHA256SUMS.txt)
echo "Release assets ready in $DIR"
if [[ "$MODE" == '--draft' ]]; then
  # Require an explicitly pushed tag matching this checkout; never overwrite a release.
  [[ "$(git rev-parse "v$VERSION^{commit}")" == "$(git rev-parse HEAD)" ]] || { echo 'Tag must point to this commit.'; exit 1; }
  gh release create "v$VERSION" --repo "$REPO" --verify-tag --draft --title "Android Connect v$VERSION" --notes-file RELEASE_NOTES.md "$ARCHIVE" "$DIR/appcast.xml" "$DIR/SHA256SUMS.txt"
  echo "Review the draft on GitHub. Publish as Latest only after testing."
fi
