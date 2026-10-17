#!/usr/bin/env bash
# Export the palette's social image, dark and light, as 1080×1080 PNGs beside its source.
# Uses headless Chrome, so the page draws in the system's SF Pro Rounded.
set -euo pipefail

cd "$(dirname "$0")/.."

SOURCE="docs/design/mocks/palette-social.html"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
URL="file://$PWD/$SOURCE"

for theme in dark light; do
  out="${SOURCE%.html}-$theme.png"
  "$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
    --window-size=1080,1080 --screenshot="$PWD/$out" "$URL?$theme" 2>/dev/null
  echo "Wrote $out"
done
