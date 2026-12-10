#!/bin/bash
# Makes a VS Code update happen on demand, so the panel's beachball during one
# can be sampled (BUGS.md, T155). An older VS Code runs from a scratch folder
# in portable mode, updates itself, and tools/hang-watch.sh samples the running
# Space Command meanwhile. Your own VS Code in /Applications, its settings and
# its extensions are never touched.
#
#   tools/vscode-update.sh fetch [version]   download an older build once (1.144.0 by default), into .build/vscode-update/
#   tools/vscode-update.sh run               the whole run; ask the user first (see below)
#   tools/vscode-update.sh clean             quit the copy, unregister it, restore the updater's cache
#
# `run` shows VS Code windows and needs your own VS Code quit first (it refuses
# otherwise, and never quits it for you). Over about 5 minutes it:
#   1. unzips a fresh copy into .build/vscode-update/run/, with its portable
#      data in ~/.sc-vsu (its own settings, with updates on, and a copy of the
#      Space Command extension, so it's set up like yours). The data can't sit
#      beside the app: VS Code puts its IPC socket there, and from .build the
#      socket's path is over macOS's 103 characters, so the copy quits at launch
#      with "listen EINVAL";
#   2. backs up ~/Library/Caches/com.microsoft.VSCode.ShipIt, which the copy
#      shares with your VS Code, since the updater keys it by bundle ID;
#   3. starts tools/hang-watch.sh, which waits for "Beginning installation";
#   4. opens the copy behind the app in front (open -g) and waits, up to 10
#      minutes, for its update to download ("update#setState ready" in its
#      main.log, or a change to ShipItState.plist);
#   5. quits the copy, by its own process, so the update installs, then opens
#      it again, so macOS verifies the new build, while the sample runs;
#   6. cleans up: quits the copy, removes it from Launch Services (or Open In
#      could pick it, sharing your VS Code's bundle ID), restores the updater's
#      cache and deletes the copy. Once ShipIt has updated it, macOS won't let a
#      script delete the .app (Permission denied); clean then says where it is,
#      to trash in Finder.
# Samples land in .build/hang/. Nothing synthetic is clicked or typed.
set -euo pipefail
cd "$(dirname "$0")/.."

base=".build/vscode-update"
run="$PWD/$base/run"
app="$run/Visual Studio Code.app"
# Short on purpose: VS Code's IPC socket goes in here (see step 1 above).
portable="$HOME/.sc-vsu"
shipit="$HOME/Library/Caches/com.microsoft.VSCode.ShipIt"
backup="$PWD/$base/shipit-backup"
# Left when there was no cache to back up: clean then removes the one the
# run made, rather than leaving it behind.
absent="$PWD/$base/shipit-absent"
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
version="${2:-1.144.0}"
zip="$base/VSCode-$version-darwin-arm64.zip"

copy_pids() { pgrep -f "$app/Contents/MacOS/" || true; }

# hang-watch and what it started (tail, grep, sample): killing the script
# alone leaves them running.
stop_watcher() {
    [ -n "${watcher:-}" ] || return 0
    local kids; kids=$(pgrep -P "$watcher" 2>/dev/null || true)
    for kid in $kids; do pkill -P "$kid" 2>/dev/null || true; done
    kill $kids "$watcher" 2>/dev/null || true
    watcher=""
}

clean() {
    stop_watcher
    local pids; pids=$(copy_pids)
    if [ -n "$pids" ]; then
        kill $pids 2>/dev/null || true
        for _ in $(seq 50); do [ -z "$(copy_pids)" ] && break; sleep 0.2; done
        pids=$(copy_pids); [ -z "$pids" ] || kill -9 $pids 2>/dev/null || true
    fi
    if [ -d "$app" ]; then
        "$lsregister" -u "$app" 2>/dev/null || true
        echo "Unregistered the copy from Launch Services."
    fi
    if [ -d "$backup" ]; then
        rm -rf "$shipit" && cp -Rp "$backup" "$shipit" && rm -rf "$backup"
        echo "Restored $shipit"
    elif [ -e "$absent" ]; then
        rm -rf "$shipit" "$absent"
        echo "Removed $shipit, which the run made."
    fi
    rm -rf "$portable" 2>/dev/null || true
    [ -d "$portable" ] && echo "Couldn't remove $portable; trash it by hand." >&2
    if rm -rf "$run" 2>/dev/null; then
        echo "Cleaned up: the copy is gone."
    else
        echo "The copy is unregistered but macOS wouldn't let it be deleted (an updated app is protected)." >&2
        echo "Trash it by hand in Finder: $run" >&2
    fi
    return 0
}

case "${1:-}" in
fetch)
    mkdir -p "$base"
    if [ -f "$zip" ]; then echo "Already have $zip"; exit 0; fi
    echo "Downloading VS Code ${version}…"
    curl -fL --progress-bar -o "$zip.part" "https://update.code.visualstudio.com/$version/darwin-arm64/stable"
    mv "$zip.part" "$zip"
    echo "Wrote $zip"
    ;;
clean)
    clean
    ;;
run)
    zip=$(ls "$base"/VSCode-*-darwin-arm64.zip 2>/dev/null | head -1 || true)
    [ -n "$zip" ] || { echo "Run tools/vscode-update.sh fetch first." >&2; exit 1; }
    if pgrep -f "/Applications/Visual Studio Code.app/Contents/MacOS/" >/dev/null; then
        echo "Your VS Code is running. Quit it first; this never quits it for you." >&2; exit 1
    fi
    pgrep -x "Space Command" >/dev/null || { echo "Space Command isn't running." >&2; exit 1; }
    [ -z "$(copy_pids)" ] || { echo "A copy is already running: tools/vscode-update.sh clean" >&2; exit 1; }
    trap clean EXIT

    rm -rf "$run"; mkdir -p "$run"
    ditto -x -k "$zip" "$run"
    rm -rf "$portable"
    mkdir -p "$portable/user-data/User" "$portable/extensions"
    printf '{\n  "update.mode": "default",\n  "workbench.startupEditor": "none",\n  "telemetry.telemetryLevel": "off"\n}\n' \
        > "$portable/user-data/User/settings.json"
    for ext in "$HOME"/.vscode/extensions/space-command.space-command-*; do
        [ -d "$ext" ] && cp -Rp "$ext" "$portable/extensions/"
    done

    # A backup or marker still here is from a run that wasn't cleaned up:
    # overwriting it would lose the real cache.
    if [ -d "$backup" ] || [ -e "$absent" ]; then
        echo "A previous run's updater cache backup is still in $base; run: tools/vscode-update.sh clean" >&2
        exit 1
    fi
    if [ -d "$shipit" ]; then cp -Rp "$shipit" "$backup"; else touch "$absent"; fi
    state="$shipit/ShipItState.plist"
    log="$shipit/ShipIt_stderr.log"
    lines=$(wc -l < "$log" 2>/dev/null || echo 0)
    before=$(stat -f %m "$state" 2>/dev/null || echo 0)

    tools/hang-watch.sh &
    watcher=$!

    echo "Opening the copy (VS Code $(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")) behind what's in front…"
    open -g -n --env VSCODE_PORTABLE="$portable" "$app"
    sleep 5
    [ -n "$(copy_pids)" ] || { echo "The copy quit at launch. Try it by hand: VSCODE_PORTABLE=$portable \"$app/Contents/MacOS/Code\" --verbose" >&2; stop_watcher; exit 1; }
    echo "Waiting for its update to download (up to 10 minutes)…"
    ready=no
    for _ in $(seq 300); do
        if grep -qs "update#setState ready" "$portable"/user-data/logs/*/main.log; then ready=yes; break; fi
        now=$(stat -f %m "$state" 2>/dev/null || echo 0)
        if [ "$now" != "$before" ]; then ready=yes; break; fi
        sleep 2
    done
    if [ $ready = no ]; then
        echo "No update was readied in 10 minutes, so nothing was sampled." >&2
        stop_watcher
        exit 1
    fi
    echo "Update ready. Quitting the copy so it installs…"
    pids=$(copy_pids); [ -z "$pids" ] || kill $pids
    # Only this run's lines: the log keeps every earlier install.
    for _ in $(seq 300); do tail -n +"$((lines + 1))" "$log" 2>/dev/null | grep -q "Installation completed successfully" && break; sleep 0.2; done
    echo "Opening the updated copy, so macOS verifies it…"
    open -g -n --env VSCODE_PORTABLE="$portable" "$app"
    wait $watcher || true
    watcher=""
    echo "Done. Samples are in .build/hang/."
    ;;
*)
    sed -n '2,33p' "$0" | sed 's/^# \{0,1\}//'
    exit 64
    ;;
esac
