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
#   1. unzips a fresh copy into .build/vscode-update/run/, with a
#      code-portable-data folder beside it (its own settings, with updates on),
#      and a copy of the Space Command extension, so it's set up like yours;
#   2. backs up ~/Library/Caches/com.microsoft.VSCode.ShipIt, which the copy
#      shares with your VS Code, since the updater keys it by bundle ID;
#   3. starts tools/hang-watch.sh, which waits for "Beginning installation";
#   4. opens the copy behind the app in front (open -g) and waits, up to 10
#      minutes, for its update to download;
#   5. quits the copy, by its own process, so the update installs, then opens
#      it again, so macOS verifies the new build, while the sample runs;
#   6. cleans up: quits the copy, removes it from Launch Services (or Open In
#      could pick it, sharing your VS Code's bundle ID), deletes it and
#      restores the updater's cache.
# Samples land in .build/hang/. Nothing synthetic is clicked or typed.
set -euo pipefail
cd "$(dirname "$0")/.."

base=".build/vscode-update"
run="$PWD/$base/run"
app="$run/Visual Studio Code.app"
shipit="$HOME/Library/Caches/com.microsoft.VSCode.ShipIt"
backup="$PWD/$base/shipit-backup"
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
version="${2:-1.144.0}"
zip="$base/VSCode-$version-darwin-arm64.zip"

copy_pids() { pgrep -f "$app/Contents/MacOS/" || true; }

clean() {
    local pids; pids=$(copy_pids)
    if [ -n "$pids" ]; then
        kill $pids 2>/dev/null || true
        for _ in $(seq 50); do [ -z "$(copy_pids)" ] && break; sleep 0.2; done
        pids=$(copy_pids); [ -z "$pids" ] || kill -9 $pids 2>/dev/null || true
    fi
    [ -d "$app" ] && "$lsregister" -u "$app" 2>/dev/null || true
    rm -rf "$run"
    if [ -d "$backup" ]; then
        rm -rf "$shipit" && cp -Rp "$backup" "$shipit" && rm -rf "$backup"
        echo "Restored $shipit"
    fi
    echo "Cleaned up: the copy is gone and unregistered."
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
    portable="$run/code-portable-data"
    mkdir -p "$portable/user-data/User" "$portable/extensions"
    printf '{\n  "update.mode": "default",\n  "workbench.startupEditor": "none",\n  "telemetry.telemetryLevel": "off"\n}\n' \
        > "$portable/user-data/User/settings.json"
    for ext in "$HOME"/.vscode/extensions/space-command.space-command-*; do
        [ -d "$ext" ] && cp -Rp "$ext" "$portable/extensions/"
    done

    rm -rf "$backup"; [ -d "$shipit" ] && cp -Rp "$shipit" "$backup"
    state="$shipit/ShipItState.plist"
    log="$shipit/ShipIt_stderr.log"
    lines=$(wc -l < "$log" 2>/dev/null || echo 0)
    before=$(stat -f %m "$state" 2>/dev/null || echo 0)

    tools/hang-watch.sh &
    watcher=$!

    echo "Opening the copy (VS Code $(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")) behind what's in front…"
    open -g -n "$app"
    echo "Waiting for its update to download (up to 10 minutes)…"
    ready=no
    for _ in $(seq 300); do
        now=$(stat -f %m "$state" 2>/dev/null || echo 0)
        if [ "$now" != "$before" ]; then ready=yes; break; fi
        sleep 2
    done
    if [ $ready = no ]; then
        echo "No update was readied in 10 minutes, so nothing was sampled." >&2
        kill $watcher 2>/dev/null || true
        exit 1
    fi
    echo "Update ready. Quitting the copy so it installs…"
    pids=$(copy_pids); [ -z "$pids" ] || kill $pids
    # Only this run's lines: the log keeps every earlier install.
    for _ in $(seq 300); do tail -n +"$((lines + 1))" "$log" 2>/dev/null | grep -q "Installation completed successfully" && break; sleep 0.2; done
    echo "Opening the updated copy, so macOS verifies it…"
    open -g -n "$app"
    wait $watcher || true
    echo "Done. Samples are in .build/hang/."
    ;;
*)
    sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'
    exit 64
    ;;
esac
