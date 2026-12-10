#!/usr/bin/env bash
# Search at scale (PLAN.md › Phase 20, questions 13, 147, 148): times each keystroke of Tasks search with
# --search-bench on generated worlds of 4,000 and 100,000 items, typing "s" … "search" and deleting back.
# The app is the Debug configuration built with Release's optimizer (-O, whole module) into .build/xcode-bench,
# since --search-bench and --store are Debug flags. The worlds are made once by tools/search_world.py into
# .build/search-bench/ (the 100k world's first scan takes about 40 s). Offscreen: it never takes focus.
#
#   tools/search-bench.sh              both sizes
#   tools/search-bench.sh 4k|100k      one size
#   tools/search-bench.sh --no-build   either, without rebuilding
set -euo pipefail

cd "$(dirname "$0")/.."

build=1
sizes=()
for arg in "$@"; do
  case "$arg" in
    --no-build) build=0 ;;
    4k|100k) sizes+=("$arg") ;;
    *) echo "usage: tools/search-bench.sh [4k|100k] [--no-build]" >&2; exit 2 ;;
  esac
done
[[ ${#sizes[@]} -gt 0 ]] || sizes=(4k 100k)

out=.build/search-bench
mkdir -p "$out"
if [[ $build == 1 ]]; then
  xcodegen generate >/dev/null
  xcodebuild -project SpaceCommand.xcodeproj -scheme SpaceCommand -configuration Debug -derivedDataPath .build/xcode-bench \
    SWIFT_OPTIMIZATION_LEVEL=-O SWIFT_COMPILATION_MODE=wholemodule build >.build/search-bench-build.log 2>&1 \
    || { grep -E "error:" .build/search-bench-build.log | sort -u >&2; echo "error: build failed; the log is .build/search-bench-build.log" >&2; exit 1; }
fi
app=".build/xcode-bench/Build/Products/Debug/Space Command.app/Contents/MacOS/Space Command"
[[ -x "$app" ]] || { echo "No bench build at $app" >&2; exit 1; }

queries="s,se,sea,sear,searc,search,searc,sear,sea,se,s"
for size in "${sizes[@]}"; do
  case "$size" in
    4k) projects=40; lines=100; runs=3 ;;
    100k) projects=500; lines=200; runs=2 ;;
  esac
  world="$out/w$size"
  [[ -d "$world" ]] || python3 -I tools/search_world.py "$world" "$projects" "$lines"
  rm -rf "$out/s$size".* "$out/cfg$size"
  echo "== $size items ($projects projects × $lines lines), run 0 is the warm-up"
  "$app" --store "$PWD/$out/s$size.sqlite" --reset-all --config-dir "$PWD/$out/cfg$size" --grant "$PWD/$world" \
    --tab tasks --panel-size 380x900 --search-bench "$queries" --bench-runs "$runs" 2>&1 | grep "\[search-bench\] run" || true
done
