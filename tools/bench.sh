#!/usr/bin/env bash
# The index's background benchmark (Tests/SpaceCommandIndexTests/PerformanceTests.swift) in Debug, then Release:
# the first scan of 200 demo-world repos, idle CPU once scanned, and one changed file. Release holds the budgets;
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
