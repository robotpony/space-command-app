#!/usr/bin/env bash
# UI timing (PLAN.md › Phase 20): records the panel's signposts (App/Sources/Timing.swift) under xctrace in a
# scripted run, then prints each interval's count, median, 95th percentile and longest against its budget.
# Two worlds: the demo world, and the 4,000-item world tools/search-bench.sh makes. Each gets two runs: Tasks
# search typed and deleted (--search-bench), then three ticks with a pause after each (--press), which write to
# a fresh copy of the world in .build/ui-timing/. The app is the Debug configuration built with Release's
# optimizer into .build/xcode-bench, as for tools/search-bench.sh. Offscreen: it never takes focus.
#
#   tools/ui-timing.sh              both worlds
#   tools/ui-timing.sh demo|4k      one world
#   tools/ui-timing.sh --no-build   either, without rebuilding
#
# Exits 1 when a budget is over. The traces stay in .build/ui-timing/ for Instruments.
set -euo pipefail

cd "$(dirname "$0")/.."

# Budgets, in ms at the 95th percentile, set from the first runs (2026-11-19).
# A list or search build fits in a frame (16 ms) or stays under search's 50 ms. A completion's hold is 0.6 s
# by design, plus the write's read-back, plus 0.45 s when its row moves (docs/design/motion.md).
budgets=(--budget "List build=16" --budget "Search build=50" --budget "Completion hold=1200")

build=1
worlds=()
for arg in "$@"; do
  case "$arg" in
    --no-build) build=0 ;;
    demo|4k) worlds+=("$arg") ;;
    *) echo "usage: tools/ui-timing.sh [demo|4k] [--no-build]" >&2; exit 2 ;;
  esac
done
[[ ${#worlds[@]} -gt 0 ]] || worlds=(demo 4k)

if [[ $build == 1 ]]; then
  xcodegen generate >/dev/null
  xcodebuild -project SpaceCommand.xcodeproj -scheme SpaceCommand -configuration Debug -derivedDataPath .build/xcode-bench \
    SWIFT_OPTIMIZATION_LEVEL=-O SWIFT_COMPILATION_MODE=wholemodule build 2>&1 | grep -E "error:|BUILD" || true
fi
bundle="$PWD/.build/xcode-bench/Build/Products/Debug/Space Command.app"
app="$bundle/Contents/MacOS/Space Command"
[[ -x "$app" ]] || { echo "No bench build at $app" >&2; exit 1; }

out="$PWD/.build/ui-timing"
mkdir -p "$out"
status=0
for world in "${worlds[@]}"; do
  dir="$out/$world"
  rm -rf "$dir"
  mkdir -p "$dir"
  case "$world" in
    demo) tools/demo-world.sh "$dir/world" >/dev/null ;;
    4k)
      [[ -d .build/search-bench/w4k ]] || python3 -I tools/search_world.py .build/search-bench/w4k 40 100
      cp -R .build/search-bench/w4k "$dir/world" ;;
  esac
  exports=()
  for run in search tick; do
    case "$run" in
      search) flags=(--search-bench "s,se,sea,sear,searc,search,searc,sear,sea,se,s" --bench-runs 2) ;;
      tick) flags=(--press "down:1,space:1,wait:40,down:2,space:1,wait:40,down:1,space:1,wait:40" --snapshot "$dir/tick.png") ;;
    esac
    rm -rf "$dir/s.sqlite"* "$dir/cfg"
    xcrun xctrace record --instrument os_signpost --output "$dir/$run.trace" --launch -- "$app" \
      --store "$dir/s.sqlite" --reset-all --config-dir "$dir/cfg" --grant "$dir/world" \
      --tab tasks --panel-size 380x900 "${flags[@]}" >/dev/null 2>&1
    # xctrace can launch another copy with the same bundle id; only this build has these signposts.
    if ! xcrun xctrace export --input "$dir/$run.trace" --toc | grep -qF "path=\"$bundle\""; then
      echo "The $run run in $world didn't record $bundle" >&2; exit 1
    fi
    xcrun xctrace export --input "$dir/$run.trace" \
      --xpath '/trace-toc/run/data/table[@schema="OSSignpostIntervals"]' > "$dir/$run.xml"
    exports+=("$dir/$run.xml")
  done
  echo "== $world"
  python3 -I tools/ui_timing.py "${exports[@]}" "${budgets[@]}" || status=1
done
exit $status
