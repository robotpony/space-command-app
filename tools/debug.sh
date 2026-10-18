#!/usr/bin/env bash
# Build the app as it stands and run it, replacing a copy of either build that's already running.
#
#   tools/debug.sh          the direct build (SpaceCommand), Debug
#   tools/debug.sh store    the sandboxed build (SpaceCommandStore)
#
# Regenerates the Xcode project from project.yml first, so new files are
# picked up. Builds into .build/xcode.
set -euo pipefail

cd "$(dirname "$0")/.."

case "${1:-direct}" in
  direct) SCHEME=SpaceCommand;      APP="Space Command" ;;
  store)  SCHEME=SpaceCommandStore; APP="Space Command Store" ;;
  *) echo "usage: tools/debug.sh [direct|store]" >&2; exit 1 ;;
esac
BUNDLE=".build/xcode/Build/Products/Debug/$APP.app"

xcodegen generate --quiet
echo "Building ${SCHEME}…"
# -skipPackageUpdates: after the first build, resolve packages from the
# cached clones in .build/xcode instead of asking GitHub every time (the
# Package.resolved reset below would otherwise send it there).
if ! xcodebuild -project SpaceCommand.xcodeproj -scheme "$SCHEME" -configuration Debug \
     -derivedDataPath .build/xcode -skipPackageUpdates build >.build/xcode-build.log 2>&1; then
  grep -E "error:" .build/xcode-build.log | sort -u >&2 || true
  echo "error: build failed; the full log is .build/xcode-build.log" >&2
  exit 1
fi

# An Xcode build pins Sparkle in the package's Package.resolved; put it back
# so the churn never gets committed.
git checkout -q -- Package.resolved 2>/dev/null || true

# Every Debug build lands at the same path with the same build number, so
# Icon Services keeps serving the icon it cached for this path. Re-registering
# makes it read the bundle's icon again; the Dock picks it up on its next
# restart (killall Dock).
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$BUNDLE"

# Either build: only one copy runs at a time, so a copy of the other build
# left running would take this launch's place.
for RUNNING in "Space Command" "Space Command Store"; do
  if pkill -f "$RUNNING.app/Contents/MacOS/" 2>/dev/null; then
    echo "Stopped the running $RUNNING."
    sleep 0.5
  fi
done
open "$BUNDLE"
echo "Running $BUNDLE"
