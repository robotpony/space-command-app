#!/bin/bash
# Samples the running Space Command while VS Code installs an update, to see
# what its main thread waits on (BUGS.md, T155). It waits for VS Code's
# updater (ShipIt) to log "Beginning installation", then samples for the
# install and the relaunch's verification. Read-only: it never launches,
# activates or quits anything.
#
#   tools/hang-watch.sh            wait for the next VS Code install, then sample
#   tools/hang-watch.sh now        sample now (e.g. while the panel beachballs)
#   tools/hang-watch.sh [now] --seconds <n>   sample for n seconds (90 by default)
#
# Samples land in .build/hang/. `sample` attaches to Debug builds (/debug);
# a Release or notarized build needs `sudo spindump` instead.
set -euo pipefail
cd "$(dirname "$0")/.."

mode=wait
seconds=90
while [ $# -gt 0 ]; do
    case "$1" in
        now) mode=now ;;
        --seconds) seconds="$2"; shift ;;
        *) echo "usage: tools/hang-watch.sh [now] [--seconds n]" >&2; exit 64 ;;
    esac
    shift
done

log="$HOME/Library/Caches/com.microsoft.VSCode.ShipIt/ShipIt_stderr.log"
mkdir -p .build/hang

if [ "$mode" = wait ]; then
    [ -f "$log" ] || { echo "No VS Code updater log at $log" >&2; exit 1; }
    echo "Waiting for VS Code to begin installing an update (Code › Restart to Update)…"
    # Not a pipe: under pipefail, tail's SIGPIPE once grep stops would end the script.
    grep -m 1 -q "Beginning installation" < <(tail -n 0 -F "$log" 2>/dev/null)
fi

# Your copy, never a test run beside it (`--store`, from /debug-test --beside).
pid=""
for p in $(pgrep -x "Space Command" || true); do
    case " $(ps -o args= -p "$p" 2>/dev/null) " in *" --store "*) continue ;; esac
    pid=$p; break
done
[ -n "$pid" ] || { echo "Space Command isn't running (a test run doesn't count)." >&2; exit 1; }
stamp=".build/hang/$(date +%Y-%m-%d-%H%M%S)"
out="$stamp-sample.txt"

# How long it's run and what it holds, so a long-running copy's growth can be
# told from an outside app's install: compare with a freshly launched copy.
stats() {
    echo "== $1, $(date '+%Y-%m-%d %H:%M:%S')"
    ps -o etime=,lstart= -p "$pid" | sed 's/^ */running for /'
    footprint "$pid" 2>/dev/null | grep -E "phys_footprint" || true
    echo "open files: $(lsof -p "$pid" 2>/dev/null | wc -l | tr -d ' ')"
    echo "threads: $(ps -M -p "$pid" | tail -n +2 | wc -l | tr -d ' ')"
    echo "VS Code updater running: $(pgrep -q ShipIt && echo yes || echo no)"
}
stats "before" > "$stamp-stats.txt"

echo "Sampling Space Command (pid $pid) for ${seconds}s into $out"
sample "$pid" "$seconds" 10 -mayDie -file "$out" >/dev/null 2>&1
stats "after" >> "$stamp-stats.txt"
echo "Done: $out, with $stamp-stats.txt"
