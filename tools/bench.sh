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

# Each run's lines; a failed build or test (a budget missed) makes the
# script exit 1 once both have run.
failed=0
run() {
  echo "== $1"
  local log=".build/bench-$1.log" status=0
  mkdir -p .build
  if [[ "$1" == debug ]]; then
    SC_PERF=1 swift test --filter PerformanceTests >"$log" 2>&1 || status=$?
  else
    swift test -c release --filter PerformanceTests >"$log" 2>&1 || status=$?
  fi
  grep -E '\[bench\]|✘|error:|Test run with' "$log" || true
  if [[ $status != 0 ]]; then echo "error: $1 run failed; the log is $log" >&2; failed=1; fi
}

[[ "${1:-}" == release ]] || run debug
run release
exit $failed
