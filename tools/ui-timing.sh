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
#   tools/ui-timing.sh --onone      the plain Debug build (.build/xcode, no optimizer), for Debug lag
#
# Exits 1 when a budget is over. The traces stay in .build/ui-timing/ for Instruments.
set -euo pipefail

cd "$(dirname "$0")/.."

# Budgets, in ms at the 95th percentile, set from the first runs (2026-11-19).
# A list or search build fits in a frame (16 ms) or stays under search's 50 ms. A completion's hold is 0.6 s
# by design, plus the write's read-back, plus 0.45 s when its row moves (docs/design/motion.md).
budgets=(--budget "List build=16" --budget "Search build=50" --budget "Completion hold=1200")

build=1
onone=0
worlds=()
for arg in "$@"; do
  case "$arg" in
    --no-build) build=0 ;;
    --onone) onone=1 ;;
    demo|4k) worlds+=("$arg") ;;
    *) echo "usage: tools/ui-timing.sh [demo|4k] [--no-build] [--onone]" >&2; exit 2 ;;
  esac
done
[[ ${#worlds[@]} -gt 0 ]] || worlds=(demo 4k)

derived=.build/xcode-bench
optimize=(SWIFT_OPTIMIZATION_LEVEL=-O SWIFT_COMPILATION_MODE=wholemodule)
[[ $onone == 0 ]] || { derived=.build/xcode; optimize=(); }
if [[ $build == 1 ]]; then
  xcodegen generate >/dev/null
  xcodebuild -project SpaceCommand.xcodeproj -scheme SpaceCommand -configuration Debug -derivedDataPath "$derived" \
    ${optimize[@]+"${optimize[@]}"} build >.build/ui-timing-build.log 2>&1 \
    || { grep -E "error:" .build/ui-timing-build.log | sort -u >&2; echo "error: build failed; the log is .build/ui-timing-build.log" >&2; exit 1; }
fi
bundle="$PWD/$derived/Build/Products/Debug/Space Command.app"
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
  pids=()
  for run in search tick; do
    case "$run" in
      search) flags=(--search-bench "s,se,sea,sear,searc,search,searc,sear,sea,se,s" --bench-runs 2) ;;
      tick) flags=(--press "down:1,space:1,wait:40,down:2,space:1,wait:40,down:1,space:1,wait:40" --snapshot "$dir/tick.png") ;;
    esac
    rm -rf "$dir/s.sqlite"* "$dir/cfg" "$dir/$run.trace"
    # xctrace's own --launch can start another build with the same bundle id, so this records every
    # process while the script launches this build, and keeps only its signposts.
    xcrun xctrace record --all-processes --instrument os_signpost --output "$dir/$run.trace" > "$dir/$run.log" 2>&1 &
    recorder=$!
    for _ in $(seq 100); do grep -q "Ctrl-C" "$dir/$run.log" && break; sleep 0.1; done
    "$app" --store "$dir/s.sqlite" --reset-all --config-dir "$dir/cfg" --grant "$dir/world" \
      --tab tasks --panel-size 380x900 "${flags[@]}" >/dev/null 2>&1 &
    pid=$!
    wait $pid || true
    kill -INT $recorder
    wait $recorder || true
    xcrun xctrace export --input "$dir/$run.trace" \
      --xpath '/trace-toc/run/data/table[@schema="OSSignpostIntervals"]' > "$dir/$run.xml"
    pids+=(--pid "$pid")
    exports+=("$dir/$run.xml")
  done
  echo "== $world"
  python3 -I tools/ui_timing.py "${exports[@]}" "${pids[@]}" "${budgets[@]}" || status=1
done
exit $status
