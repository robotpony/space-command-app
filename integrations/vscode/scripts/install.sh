#!/bin/bash
# Builds the extension into a .vsix and installs it into VS Code, Cursor
# and VSCodium, whichever of their command-line tools are on your PATH.
#
#   scripts/install.sh            build, test, package, then install
#   scripts/install.sh --package  build, test and package only
#
# The .vsix lands in dist/, and its path is the last line printed.
set -euo pipefail
cd "$(dirname "$0")/.."

npm run build
npm test
version=$(node -p 'require("./package.json").version')
vsix="dist/space-command-$version.vsix"
npx vsce package --no-dependencies --out "$vsix"

if [[ "${1:-}" != "--package" ]]; then
  installed=0
  for editor in code cursor codium; do
    if command -v "$editor" >/dev/null; then
      echo "Installing into $editor"
      "$editor" --install-extension "$vsix" --force
      installed=1
    fi
  done
  if [[ $installed == 0 ]]; then
    echo "No code, cursor or codium command found. Install the .vsix from the Extensions view's … menu instead."
  fi
fi
echo "$vsix"
