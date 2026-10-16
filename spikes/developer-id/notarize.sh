#!/usr/bin/env bash
# Spike: a Developer ID build that's notarized, stapled, and opens cleanly after a download.
#
#   spikes/developer-id/notarize.sh [spike folder]    (default: spikes/hugo)
#
# Builds the spike's app in Release with the Developer ID identity, the hardened runtime
# and a secure timestamp, submits it with the "space-command" notarytool profile (see
# ARCHITECTURE.md), staples the ticket, then marks a copy as downloaded and asks
# Gatekeeper about it.
set -euo pipefail

cd "$(dirname "$0")/../.."
SPIKE="${1:-spikes/hugo}"
PROJECT=$(ls -d "$SPIKE"/*.xcodeproj)
SCHEME=$(basename "$PROJECT" .xcodeproj)
OUT="$SPIKE/.build/developer-id"
APP="$OUT/Build/Products/Release/$SCHEME.app"
ZIP="$OUT/$SCHEME.zip"

echo "== Build $SCHEME (Release, Developer ID)"
xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath "$OUT" build -quiet \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="Developer ID Application" \
  ENABLE_HARDENED_RUNTIME=YES OTHER_CODE_SIGN_FLAGS=--timestamp \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO 2>&1 | grep -v IDERunDestination || true

echo "== Signature"
codesign --verify --deep --strict --verbose=2 "$APP"
codesign -dvv "$APP" 2>&1 | grep -E "^Authority=Developer|^Timestamp|flags=|TeamIdentifier"
codesign -d --entitlements - "$APP" 2>&1 | grep -q get-task-allow && { echo "error: get-task-allow is set"; exit 1; } || echo "no get-task-allow"
lipo -archs "$APP/Contents/MacOS/$SCHEME"

echo "== Before notarizing"
spctl --assess --type execute --verbose=2 "$APP" 2>&1 || true

echo "== Notarize"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
time xcrun notarytool submit "$ZIP" --keychain-profile space-command --wait

echo "== Staple"
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"

echo "== As a download"
# Zip the stapled app as it would be served, unzip it with a quarantine mark like a browser
# leaves, then ask Gatekeeper the question it asks on first open.
DL="$OUT/download"
rm -rf "$DL" && mkdir -p "$DL"
ditto -c -k --keepParent "$APP" "$DL/$SCHEME.zip"
xattr -w com.apple.quarantine "0081;$(printf %x "$(date +%s)");Safari;" "$DL/$SCHEME.zip"
ditto -x -k "$DL/$SCHEME.zip" "$DL"
xattr -w com.apple.quarantine "0081;$(printf %x "$(date +%s)");Safari;" "$DL/$SCHEME.app"
xattr -p com.apple.quarantine "$DL/$SCHEME.app"
spctl --assess --type execute --verbose=4 "$DL/$SCHEME.app"
syspolicy_check distribution "$DL/$SCHEME.app" 2>&1 | tail -5 || true
