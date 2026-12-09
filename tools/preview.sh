#!/usr/bin/env bash
# Serve the space-command.ca site with Hugo, with live reload, and open it in Chrome.
# Port 1320, from the shared dev port list across the sites, beside a preview on 1313.
# `tools/preview.sh v2` previews the one-page site (site/config/v2/) instead, and
# `--no-open` serves without opening a Chrome tab (for a session, which mustn't take focus).
set -euo pipefail

cd "$(dirname "$0")/.."

ENV_ARGS=()
OPEN=1
LABEL=""
for arg in "$@"; do
  case "$arg" in
    v2) ENV_ARGS=(--environment v2); LABEL=" (v2)" ;;
    --no-open) OPEN="" ;;
    *) echo "error: unknown argument '$arg' (expected v2 and/or --no-open)" >&2; exit 1 ;;
  esac
done

PORT=1320
URL="http://localhost:$PORT/"

(cd site && ../tools/check-hugo.sh)

# Restart, don't reuse: a server left running keeps stale templates and config.
# Stop our own server already on the port (a hugo or http.server working in this
# checkout); leave anything else alone.
for pid in $(lsof -ti tcp:$PORT -sTCP:LISTEN 2>/dev/null || true); do
  cwd=$(lsof -a -p "$pid" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p')
  if ps -o command= -p "$pid" 2>/dev/null | grep -qE 'http\.server|hugo' && [[ "$cwd" == "$PWD"* ]]; then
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

if [[ -n "$OPEN" ]]; then open_browser & fi

echo "Previewing site/$LABEL at $URL (Ctrl-C to stop; edits reload)."
# --renderToMemory: a plain hugo server writes to its destination, which could ship
# local URLs. --disableFastRender: full rebuilds, so a page is never stale.
cd site
exec hugo server ${ENV_ARGS[@]+"${ENV_ARGS[@]}"} --renderToMemory --disableFastRender --bind 127.0.0.1 --port "$PORT" --baseURL "$URL"
