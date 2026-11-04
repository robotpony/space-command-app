#!/usr/bin/env bash
# Serve docs/design/mocks/ locally and open a mock in Chrome (the UX sketch by default).
# Served straight from the folder, so reloading the page shows edits; no restaging.
#
#   tools/preview-mocks.sh                    the UX sketch
#   tools/preview-mocks.sh teaser-site.html   any other file in docs/design/mocks/
#
# Port 1315, beside the site preview on 1320 and Hugo on 1313.
set -euo pipefail

cd "$(dirname "$0")/.."

PORT=1315
PAGE="${1:-space-command-ux.html}"
URL="http://localhost:$PORT/$PAGE"

if [[ ! -f "docs/design/mocks/$PAGE" ]]; then
  echo "error: docs/design/mocks/$PAGE not found. Mocks:" >&2
  ls docs/design/mocks/*.html | sed 's|docs/design/mocks/|  |' >&2
  exit 1
fi

# Restart, don't reuse: stop our own earlier server on the port; leave anything else alone.
# Ours is an http.server whose working folder is this checkout (--directory
# doesn't change it), so another project's preview on the port is left alone.
for pid in $(lsof -ti tcp:$PORT -sTCP:LISTEN 2>/dev/null || true); do
  cwd=$(lsof -a -p "$pid" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p')
  if ps -o command= -p "$pid" 2>/dev/null | grep -q 'http.server' && [[ "$cwd" == "$PWD" ]]; then
    echo "Stopping the mock preview already on :$PORT (pid $pid)."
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
  # Chrome specifically, since the Claude-in-Chrome extension only sees Chrome tabs.
  for _ in $(seq 1 30); do
    if curl -sf -o /dev/null "$URL"; then
      open -a "Google Chrome" "$URL" 2>/dev/null || open "$URL" 2>/dev/null || true
      return
    fi
    sleep 0.5
  done
}

open_browser &

echo "Previewing docs/design/mocks at $URL (Ctrl-C to stop; reload the page after edits)."
exec python3 -m http.server "$PORT" --bind 127.0.0.1 --directory docs/design/mocks
