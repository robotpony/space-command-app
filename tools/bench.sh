#!/usr/bin/env bash
# The index's background benchmark (Tests/SpaceCommandIndexTests/PerformanceTests.swift) in Debug, then Release:
# the first scan of 200 demo-world repos, idle CPU once scanned, one changed file, and search's filter on 1k and
# 4k items (SC_PERF_SIZES=1,4,100 adds 100k, which takes minutes). Release holds the budgets;
# Debug only prints its times, for the comparison.
#
#   tools/bench.sh            both
#   tools/bench.sh release    Release only
set -euo pipefail

cd "$(dirname "$0")/.."

run() {
  echo "== $1"
  if [[ "$1" == debug ]]; then
    SC_PERF=1 swift test --filter PerformanceTests 2>&1 | grep -E '\[bench\]|✘|error:|Test run with' || true
  else
    swift test -c release --filter PerformanceTests 2>&1 | grep -E '\[bench\]|✘|error:|Test run with' || true
  fi
}

[[ "${1:-}" == release ]] || run debug
run release
