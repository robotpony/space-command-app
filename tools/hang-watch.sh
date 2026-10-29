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

pid=$(pgrep -x "Space Command" | head -1 || true)
[ -n "$pid" ] || { echo "Space Command isn't running." >&2; exit 1; }
out=".build/hang/$(date +%Y-%m-%d-%H%M%S)-sample.txt"
echo "Sampling Space Command (pid $pid) for ${seconds}s into $out"
sample "$pid" "$seconds" 10 -mayDie -file "$out" >/dev/null 2>&1
echo "Done: $out"
