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
# Read the intended version before building so tag failures are caught early.
EXPECTED_VERSION="$(awk '/^[[:space:]]*MARKETING_VERSION:/ {print $2; exit}' project.yml)"
[[ "$EXPECTED_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Invalid project version.'; exit 1; }
TAG="v$EXPECTED_VERSION"
if [[ "$MODE" == '--draft' ]]; then
  command -v gh >/dev/null; gh auth status
  [[ "$(gh repo view "$REPO" --json visibility --jq .visibility)" == PUBLIC ]] || { echo 'Sparkle feed requires a public repository.'; exit 1; }
  [[ -z "$(git status --porcelain)" ]] || { echo 'Commit your configured source before release.'; git status --short; exit 1; }
  HEAD_COMMIT="$(git rev-parse HEAD)"
  LOCAL_TAG="$(git rev-parse --verify "$TAG^{commit}" 2>/dev/null || true)"
  [[ "$LOCAL_TAG" == "$HEAD_COMMIT" ]] || { echo "Create local tag $TAG at HEAD first."; exit 1; }
  # GitHub's commit endpoint dereferences annotated as well as lightweight tags.
  REMOTE_COMMIT="$(gh api "repos/$REPO/commits/$TAG" --jq .sha 2>/dev/null || true)"
  [[ "$REMOTE_COMMIT" == "$HEAD_COMMIT" ]] || { echo "Push tag $TAG to $REPO and verify that it points to HEAD."; exit 1; }
  if gh release view "$TAG" --repo "$REPO" >/dev/null 2>&1; then
    echo "Release $TAG already exists. Review it; do not overwrite a published release."
    exit 1
  fi
fi
./scripts/build.sh
# Validate the exact archived app in an isolated local staging directory.
# Do not use the Finder-visible dist copy for release verification or DMG creation.
RELEASE_STAGE="$(mktemp -d /private/tmp/android-connect-release.XXXXXX)"
trap 'rm -rf "$RELEASE_STAGE"' EXIT
/usr/bin/ditto --norsrc --noextattr dist/AndroidConnect-macOS.zip "$RELEASE_STAGE/AndroidConnect-macOS.zip"
/usr/bin/ditto -x -k --norsrc "$RELEASE_STAGE/AndroidConnect-macOS.zip" "$RELEASE_STAGE/unpacked"
APP="$RELEASE_STAGE/unpacked/Android Connect.app"
/usr/bin/xattr -cr "$APP"
INFO="$APP/Contents/Info.plist"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$INFO")"; BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$INFO")"
[[ "$VERSION" == "$EXPECTED_VERSION" ]] || { echo "Built version differs from project version"; exit 1; }
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$BUILD" =~ ^[0-9]+$ ]] || exit 1
[[ "$(/usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' "$INFO")" == "$KEY" ]] || exit 1
[[ "$(/usr/bin/lipo -archs "$APP/Contents/MacOS/Android Connect")" == arm64 ]] || { echo 'Wrong app architecture'; exit 1; }
[[ "$(/usr/bin/lipo -archs "$APP/Contents/Resources/mtp-helper")" == arm64 ]] || { echo 'Wrong helper architecture'; exit 1; }
/usr/bin/codesign --verify --deep --strict "$APP"
DIR="dist/release/v$VERSION"; mkdir -p "$DIR"
ARCHIVE="$DIR/AndroidConnect-$VERSION-arm64.zip"
cp "$RELEASE_STAGE/AndroidConnect-macOS.zip" "$ARCHIVE"
"$TOOLS/sign_update" "$ARCHIVE" > "$DIR/signature.txt"
python3 scripts/create-appcast.py "$REPO" "$ARCHIVE" "$DIR/signature.txt" RELEASE_NOTES.md "$DIR/appcast.xml"
SIG="$(python3 - "$DIR/signature.txt" <<'PY'
import re,sys
print(re.search(r'sparkle:edSignature="([A-Za-z0-9+/=]+)"',open(sys.argv[1]).read())[1])
PY
)"
xcrun swift scripts/verify-release-signature.swift "$ARCHIVE" "$KEY" "$SIG"
DMG="$DIR/AndroidConnect-$VERSION-arm64.dmg"
./scripts/create-dmg.sh "$APP" "$DMG"
(cd "$DIR"; shasum -a 256 "$(basename "$ARCHIVE")" "$(basename "$DMG")" appcast.xml > SHA256SUMS.txt)
echo "Release assets ready in $DIR"
if [[ "$MODE" == '--draft' ]]; then
  # Require an explicitly pushed tag matching this checkout; never overwrite a release.
  [[ "$(git rev-parse "v$VERSION^{commit}")" == "$(git rev-parse HEAD)" ]] || { echo 'Tag must point to this commit.'; exit 1; }
  gh release create "v$VERSION" --repo "$REPO" --verify-tag --draft --title "Android Connect v$VERSION" --notes-file RELEASE_NOTES.md "$ARCHIVE" "$DMG" "$DIR/appcast.xml" "$DIR/SHA256SUMS.txt"
  echo "Review draft: https://github.com/$REPO/releases/tag/v$VERSION"
  echo "Publish as Latest for the end-to-end update test; see RELEASE_GUIDE.md."
fi
