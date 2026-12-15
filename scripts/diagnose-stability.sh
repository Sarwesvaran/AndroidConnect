#!/bin/bash
# Read-only checks; does not register services, change permissions or publish releases.
set -u
APP="${1:-/Applications/Android Connect.app}"
INFO="$APP/Contents/Info.plist"
LABEL=com.sarvstechnologies.androidconnect.usb-monitor
[[ -f "$INFO" ]] || { echo "App missing: $APP"; exit 1; }
echo '=== Installed version and code signature ==='
/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$INFO"
/usr/bin/codesign --verify --deep --strict --verbose=2 "$APP" 2>&1
echo '=== Background agent ==='
/bin/launchctl print "gui/$(id -u)/$LABEL" 2>&1 | head -65
STATUS="$HOME/Library/Application Support/AndroidConnect/usb-monitor-status.txt"
[[ ! -f "$STATUS" ]] || cat "$STATUS"
echo '=== Passive USB probe ==='
"$APP/Contents/MacOS/usb-monitor" --probe 2>&1
echo '=== Update feed (no GitHub credentials used) ==='
FEED=$(/usr/libexec/PlistBuddy -c 'Print :SUFeedURL' "$INFO")
TMP=$(mktemp); trap 'rm -f "$TMP"' EXIT
curl -L --max-time 20 -sS -o "$TMP" -w 'HTTP %{http_code}\n' "$FEED"
if /usr/bin/xmllint --noout "$TMP" 2>/dev/null; then
  /usr/bin/xmllint --xpath 'string(/rss/channel/item/title)' "$TMP" 2>/dev/null; echo
else echo 'Response is not valid XML.'; fi
echo '=== Recent monitor / Sparkle errors ==='
/usr/bin/log show --last 10m --style compact --predicate '(process == "usb-monitor") OR (process == "Android Connect" AND (eventMessage CONTAINS[c] "Sparkle" OR eventMessage CONTAINS[c] "appcast"))' 2>/dev/null | tail -45
