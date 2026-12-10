#!/usr/bin/env bash
# Spike: Sparkle updates from a local feed, build 1 to build 2, without clicks.
#
#   spikes/sparkle/run.sh              the zip served straight
#   spikes/sparkle/run.sh --redirect   the zip behind a 302 to another host, as GitHub Releases
#                                      serves it (redirect_server.py); docs/design/releases.md › Open
#
# Builds 0.0.1 (1) and 0.0.2 (2) with the Developer ID identity, puts 2 in a feed signed
# with the "space-command" EdDSA key from the keychain, serves it on 127.0.0.1 at a free port the system picks,
# installs 1, runs a background check (automatic updates on), quits, and reports the
# version left on disk.
set -euo pipefail
cd "$(dirname "$0")"
REDIRECT=0
[[ "${1:-}" == --redirect ]] && REDIRECT=1

OUT=.build/run
BIN=.build/SourcePackages/artifacts/sparkle/Sparkle/bin
# A free port from the system, never one of the sites' fixed ports
# (~/.claude/rules/site-ports.md); the build bakes it into SUFeedURL.
PORT=$(python3 -I -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
rm -rf "$OUT" && mkdir -p "$OUT/feed" "$OUT/install"
xcodegen generate -q

build() { # version build
  rm -rf .build/Build # a clean build each time; a stale Sparkle.cstemp breaks the framework's seal
  xcodebuild -project SparkleSpike.xcodeproj -scheme SparkleSpike -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath .build build -quiet \
    MARKETING_VERSION="$1" CURRENT_PROJECT_VERSION="$2" SPIKE_PORT="$PORT" > "$OUT/build-$2.log" 2>&1 \
    || { grep -E "error:" "$OUT/build-$2.log" | head; exit 1; }
  ditto .build/Build/Products/Release/SparkleSpike.app "$OUT/v$2/SparkleSpike.app"
}

echo "== Build 1 and 2"
build 0.0.1 1
build 0.0.2 2
for v in 1 2; do codesign --verify --deep --strict "$OUT/v$v/SparkleSpike.app" && echo "v$v: $("$OUT/v$v/SparkleSpike.app/Contents/MacOS/SparkleSpike" --version), signature ok"; done

echo "== Feed"
ditto -c -k --keepParent "$OUT/v2/SparkleSpike.app" "$OUT/feed/SparkleSpike-0.0.2.zip"
"$BIN/generate_appcast" --account space-command --download-url-prefix "http://127.0.0.1:$PORT/" "$OUT/feed"
grep -E "sparkle:version|edSignature|url=" "$OUT/feed/appcast.xml" | sed 's/^ *//' | cut -c1-140

echo "== Serve and update"
if [[ $REDIRECT == 1 ]]; then
  PORT2=$(python3 -I -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
  python3 -I redirect_server.py "$OUT/feed" "$PORT" "$PORT2" > "$OUT/server.log" 2>&1 &
else
  python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$OUT/feed" > "$OUT/server.log" 2>&1 &
fi
SERVER=$!
trap 'kill $SERVER 2>/dev/null' EXIT
sleep 1
ditto "$OUT/v1/SparkleSpike.app" "$OUT/install/SparkleSpike.app"
APP="$PWD/$OUT/install/SparkleSpike.app"
defaults delete ca.space-command.spike.sparkle 2>/dev/null || true
echo "installed: $("$APP/Contents/MacOS/SparkleSpike" --version)"
"$APP/Contents/MacOS/SparkleSpike" --background 8
# Sparkle's installer finishes after the app quits.
for _ in $(seq 1 30); do
  [[ "$("$APP/Contents/MacOS/SparkleSpike" --version 2>/dev/null)" == "0.0.2 (2)" ]] && break
  sleep 1
done
echo "on disk now: $("$APP/Contents/MacOS/SparkleSpike" --version)"
codesign --verify --deep --strict "$APP" && echo "updated app signature ok"
codesign -dvv "$APP" 2>&1 | grep "^Authority=Developer ID Application"
echo "requests served:"; grep -o '"GET [^"]*"' "$OUT/server.log" || true
