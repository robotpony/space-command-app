#!/usr/bin/env bash
# Build the app as it stands and run it, replacing a copy of either build that's already running.
#
#   tools/debug.sh          the direct build (SpaceCommand), Debug
#   tools/debug.sh store    the sandboxed build (SpaceCommandStore)
#   tools/debug.sh [store] -- <flags…>
#                           either, launched with those Debug flags (say
#                           --trace-windows --dark); its stderr goes to
#                           .build/debug.log
#   tools/debug.sh release [store] [-- <flags…>]
#                           either build in the Release configuration, on your
#                           real folders, built locally (signed, never notarized),
#                           into .build/xcode-release so it never mixes with
#                           Debug's products. Debug-only flags (--snapshot,
#                           --store, --grant, --trace-windows and the rest in
#                           CLAUDE.md) don't exist in Release and are ignored.
#   tools/debug.sh test [--folder <path>] [--quit | --beside]
#                           the direct build on a throwaway index, settings and
#                           folder configs (.build/test-run, cleared each run with
#                           --reset-all; each folder's .spacecommand.toml is its own
#                           in .build/test-run/config), so the welcome opens and your
#                           folders, their ignores and your settings are left
#                           alone; --folder grants that folder instead, skipping the
#                           welcome. It won't stop a running copy unless --quit says
#                           so; --beside runs next to it.
#
# Regenerates the Xcode project from project.yml first, so new files are
# picked up. Builds into .build/xcode.
set -euo pipefail

cd "$(dirname "$0")/.."

MODE="${1:-direct}"
# A leading -- is the direct build with app flags.
if [[ "$MODE" == "--" ]]; then MODE=direct; set -- direct "$@"; fi
CONFIG=Debug
DERIVED=.build/xcode
if [[ "$MODE" == "release" ]]; then
  CONFIG=Release
  DERIVED=.build/xcode-release
  shift
  if [[ "${1:-}" == "store" ]]; then MODE=store; else MODE=direct; set -- direct "$@"; fi
fi
case "$MODE" in
  direct|test) SCHEME=SpaceCommand;  APP="Space Command" ;;
  store)  SCHEME=SpaceCommandStore; APP="Space Command Store" ;;
  *) echo "usage: tools/debug.sh [release] [direct|store] [-- <flags…>] | tools/debug.sh [test [--folder <path>] [--quit|--beside]]" >&2; exit 1 ;;
esac
shift || true

# Test runs: a scratch index beside the build; its settings live in the
# test preferences domain that --store selects.
TEST_STORE="$PWD/.build/test-run/index.sqlite"
FOLDER=""
RUNNING_COPY="stop"
APP_ARGS=()
if [[ "$MODE" != "test" && "${1:-}" == "--" ]]; then
  shift
  APP_ARGS=("$@")
elif [[ "$MODE" != "test" && $# -gt 0 ]]; then
  echo "error: put the app's flags after --, as in tools/debug.sh -- --trace-windows" >&2
  exit 1
fi
if [[ "$MODE" == "test" ]]; then
  RUNNING_COPY="refuse"
  while (( $# )); do
    case "$1" in
      --folder) FOLDER="${2:?--folder needs a path}"; shift 2 ;;
      --quit) RUNNING_COPY="stop"; shift ;;
      --beside) RUNNING_COPY="beside"; shift ;;
      *) echo "error: unknown option $1" >&2; exit 1 ;;
    esac
  done
  if [[ -n "$FOLDER" && ! -d "$FOLDER" ]]; then
    echo "error: $FOLDER isn't a folder." >&2
    exit 1
  fi
  # Before building, so a refusal costs nothing.
  # Your own copy: never a --store run (a test run, a bench or a snapshot).
  if [[ "$RUNNING_COPY" == "refuse" ]] && ps -axo command= | grep -E "Space Command( Store)?\.app/Contents/MacOS/" \
       | grep -v -e "grep" -e "--store" | grep -q .; then
    echo "error: Space Command is running. Pass --quit to stop it first (one copy at a time for hand tests), or --beside to run next to it." >&2
    exit 2
  fi
fi
BUNDLE="$DERIVED/Build/Products/$CONFIG/$APP.app"

# Stops the user's own running copy of one build: never a --store run (a
# test run, a bench or a snapshot, which sit beside it). Says so if it did.
stop_own_copy() {
  local pids
  pids=$(ps -axo pid=,command= | grep -F "$1.app/Contents/MacOS/" | grep -v -e "grep" -e "--store" | awk '{print $1}')
  [[ -n "$pids" ]] || return 1
  # SIGTERM quits as ⌘Q does (its previews stop too, 0.138.2); wait up to
  # 5 s for it to finish, so the new copy isn't handed over to the old one.
  kill $pids 2>/dev/null || true
  local tries=0
  while kill -0 $pids 2>/dev/null && (( tries < 50 )); do sleep 0.1; tries=$((tries + 1)); done
  kill -0 $pids 2>/dev/null && kill -9 $pids 2>/dev/null
  echo "Stopped the running $1."
  sleep 0.3
}

xcodegen generate --quiet
echo "Building ${SCHEME} (${CONFIG})…"
# Release signs with Developer ID as release.sh does, but without the
# secure timestamp, so it builds offline and quickly; it's never notarized.
SIGNING=()
if [[ "$CONFIG" == "Release" ]]; then SIGNING=(OTHER_CODE_SIGN_FLAGS=); fi
# -skipPackageUpdates: after the first build, resolve packages from the
# cached clones in .build/xcode instead of asking GitHub every time (the
# Package.resolved reset below would otherwise send it there).
# Package.resolved as it was: put back after the build only if it was clean,
# so another session's change to it is never thrown away.
resolved_clean=0
git diff --quiet -- Package.resolved 2>/dev/null && resolved_clean=1
if ! xcodebuild -project SpaceCommand.xcodeproj -scheme "$SCHEME" -configuration "$CONFIG" \
     -derivedDataPath "$DERIVED" -skipPackageUpdates ${SIGNING[@]+"${SIGNING[@]}"} build >.build/xcode-build.log 2>&1; then
  grep -E "error:" .build/xcode-build.log | sort -u >&2 || true
  echo "error: build failed; the full log is .build/xcode-build.log" >&2
  exit 1
fi

# An Xcode build pins Sparkle in the package's Package.resolved; put it back
# so the churn never gets committed, unless it held changes before.
[[ $resolved_clean == 0 ]] || git checkout -q -- Package.resolved 2>/dev/null || true

# Every build of a configuration lands at the same path with the same build number, so
# Icon Services keeps serving the icon it cached for this path. Re-registering
# makes it read the bundle's icon again; the Dock picks it up on its next
# restart (killall Dock).
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$BUNDLE"

if [[ "$MODE" == "test" ]]; then
  # An earlier test run always goes; your own copy only with --quit.
  pkill -f -- "--store $TEST_STORE" 2>/dev/null && { echo "Stopped the earlier test run."; sleep 0.5; } || true
  if [[ "$RUNNING_COPY" == "stop" ]]; then
    for RUNNING in "Space Command" "Space Command Store"; do
      stop_own_copy "$RUNNING" || true
    done
  fi
  mkdir -p "$(dirname "$TEST_STORE")"
  # Its own .spacecommand.toml for each folder, never the folder's, so
  # Leave Out, ignores, follows and formats stay in the test run.
  # --background and open -g: it comes up behind what you're typing in,
  # never taking focus, until you click it (T144).
  ARGS=(--store "$TEST_STORE" --reset-all --config-dir "$(dirname "$TEST_STORE")/config" --background)
  if [[ -n "$FOLDER" ]]; then ARGS+=(--grant "$(cd "$FOLDER" && pwd)"); fi
  # -n: a second instance, since a --store run may sit beside your copy.
  open -g -n "$BUNDLE" --args "${ARGS[@]}"
  echo "Running $BUNDLE as a test run (${FOLDER:-the welcome}), on $TEST_STORE"
  exit 0
fi

# Either build: only one copy runs at a time, so a copy of the other build
# left running would take this launch's place.
for RUNNING in "Space Command" "Space Command Store"; do
  stop_own_copy "$RUNNING" || true
done
if (( ${#APP_ARGS[@]} )); then
  open "$BUNDLE" --stderr "$PWD/.build/debug.log" --args "${APP_ARGS[@]}"
  echo "Running $BUNDLE with ${APP_ARGS[*]}; stderr in .build/debug.log"
else
  open "$BUNDLE"
  echo "Running $BUNDLE"
fi
