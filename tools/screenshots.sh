#!/usr/bin/env bash
# Draw the teaser's screenshots from the demo world: each mode the site cycles, light and dark,
# as 2x PNGs in docs/design/mocks/shots/<mode>-<light|dark>.png.
#
#   tools/screenshots.sh              rebuild the demo world and the Debug app, then shoot
#   tools/screenshots.sh --no-build   shoot with the Debug app already built
#
# Every run uses its own throwaway index and the test preferences domain (--store), and grants
# only the demo world, so your folders, settings and running copy are left alone. Nothing is shown:
# --snapshot draws the panel off screen and quits once its PNG is written.
set -euo pipefail

cd "$(dirname "$0")/.."

APP=".build/xcode/Build/Products/Debug/Space Command.app/Contents/MacOS/Space Command"
WORLD="$PWD/.build/demo-world"
OUT="docs/design/mocks/shots"
SIZE="380x660"

if [[ "${1:-}" != "--no-build" ]]; then
  xcodegen generate --quiet
  echo "Building SpaceCommand…"
  if ! xcodebuild -project SpaceCommand.xcodeproj -scheme SpaceCommand -configuration Debug \
       -derivedDataPath .build/xcode -skipPackageUpdates build >.build/xcode-build.log 2>&1; then
    grep -E "error:" .build/xcode-build.log | sort -u >&2 || true
    echo "error: build failed; the full log is .build/xcode-build.log" >&2
    exit 1
  fi
  # As in debug.sh: an Xcode build pins Sparkle in Package.resolved, so put it back.
  git checkout -q -- Package.resolved 2>/dev/null || true
fi

# Built after the app, so "today" is as fresh as it can be.
tools/demo-world.sh "$WORLD"
mkdir -p "$OUT"

# The modes the site cycles, in its order. Clipboard joins once its tab is built (Phase 13).
for mode in today projects project posts; do
  case "$mode" in
    today)    launch=(--tab tasks --scope "Today") ;;
    projects) launch=(--tab tasks --scope "All projects") ;;
    project)  launch=(--tab tasks --scope "sourdough-book") ;;
    posts)    launch=(--tab posts --scope "All sites" --show-posts) ;;
  esac
  # --light is asked of the coder; until it lands, a light shot follows the system's appearance.
  for theme in light dark; do
    store=$(mktemp -d)
    png="$PWD/$OUT/$mode-$theme.png"
    "$APP" --store "$store/index.sqlite" --reset-all --grant "$WORLD" --panel-size "$SIZE" \
      "--$theme" "${launch[@]}" --snapshot "$png" 2>/dev/null
    rm -rf "$store"
    echo "Wrote $OUT/$mode-$theme.png"
  done
done
