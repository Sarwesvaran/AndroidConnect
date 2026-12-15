#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
for cmd in brew xcodegen pkg-config xcodebuild iconutil; do command -v "$cmd" >/dev/null || { echo "Missing $cmd; see README.md"; exit 1; }; done
brew --prefix libmtp >/dev/null
mkdir -p build/Icon.iconset dist
cp RELEASE_NOTES.md Resources/ReleaseNotes.txt
# Remove macOS metadata from project-owned resource files before Xcode copies them.
/usr/bin/xattr -cr Resources
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" Resources/AppIcon.png --out "build/Icon.iconset/icon_${size}x${size}.png" >/dev/null
  double=$((size*2)); sips -z "$double" "$double" Resources/AppIcon.png --out "build/Icon.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns build/Icon.iconset -o Resources/AppIcon.icns
/usr/bin/xattr -cr Resources
xcodegen generate
xcodebuild -project AndroidConnect.xcodeproj -scheme AndroidConnect -configuration Release \
  -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath build/Derived \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO ENABLE_HARDENED_RUNTIME=NO \
  clean build 2>&1 | tee build/build.log
# Package in a clean staging directory and verify the local signature.
./scripts/package-app.sh 2>&1 | tee build/package.log
