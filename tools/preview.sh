#!/usr/bin/env bash
# Stage the site exactly as it deploys, serve it locally, and open it in Chrome.
# Port 1314, so it can run beside a Hugo preview on 1313.
set -euo pipefail

cd "$(dirname "$0")/.."

PORT=1314
URL="http://localhost:$PORT/"

tools/deploy.sh build
tools/deploy.sh check

# Restart, don't reuse: an earlier preview serves whatever was staged then.
# Stop any of our own static servers already on the port; leave anything else alone.
# Ours is an http.server whose working folder is this checkout (--directory
# doesn't change it), so another project's preview on the port is left alone.
for pid in $(lsof -ti tcp:$PORT -sTCP:LISTEN 2>/dev/null || true); do
  cwd=$(lsof -a -p "$pid" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p')
  if ps -o command= -p "$pid" 2>/dev/null | grep -q 'http.server' && [[ "$cwd" == "$PWD" ]]; then
    echo "Stopping the preview already on :$PORT (pid $pid)."
    kill "$pid"
  else
    echo "error: something else is listening on :$PORT; not touching it." >&2
    exit 1
  fi
done
for _ in $(seq 1 20); do
  lsof -ti tcp:$PORT -sTCP:LISTEN >/dev/null 2>&1 || break
  sleep 0.25
done

open_browser() {
  # Wait for the server to answer before opening a tab. Chrome specifically, since the
  # Claude-in-Chrome extension used to test pages only sees Chrome tabs.
  for _ in $(seq 1 30); do
    if curl -sf -o /dev/null "$URL"; then
      open -a "Google Chrome" "$URL" 2>/dev/null || open "$URL" 2>/dev/null || true
      return
    fi
    sleep 0.5
  done
}

open_browser &

echo "Previewing .build/site at $URL (Ctrl-C to stop; run again after edits)."
exec python3 -m http.server "$PORT" --bind 127.0.0.1 --directory .build/site
