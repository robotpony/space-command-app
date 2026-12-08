#!/usr/bin/env bash
# Packages the plugin as a release zip for space-command.ca.
#
#   tools/package.sh [-o DIR] [--allow-dirty]
#
# Writes <DIR>/space-command-claude-code-<version>.zip (default DIR: the
# repo's docs/help/downloads) holding one folder, space-command-claude-code/:
# a local marketplace of its own, the plugin under plugin/ (without its
# README, whose install steps are the repo's), LICENSE (MIT, also at the
# top), and INSTALL.txt
# (tools/INSTALL.txt, with the version filled in). A .sha256 file is written
# beside it. A relative DIR is from the folder you run this in. The repo's .claude-plugin/marketplace.json points at
# ./integrations/claude-code, so it can't go in the zip.
#
# Refuses when .claude-plugin/plugin.json and the top CHANGELOG.md entry
# disagree on the version, or when the plugin has uncommitted changes
# (another session's work in progress shouldn't ship); --allow-dirty
# overrides the second.
#
# The last line of output is the zip's absolute path, so a caller can
# capture it: zip=$(tools/package.sh | tail -1)

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="$ROOT/../../docs/help/downloads"
ALLOW_DIRTY=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        -o|--out) OUT_DIR="$2"; shift 2 ;;
        --allow-dirty) ALLOW_DIRTY=true; shift ;;
        -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $1 (try --help)" >&2; exit 2 ;;
    esac
done

# Before the cd, so a relative -o means the caller's folder.
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"

cd "$ROOT"

VERSION=$(python3 -c "import json; print(json.load(open('.claude-plugin/plugin.json'))['version'])")
LOG_VERSION=$(sed -n 's/^## \([0-9][0-9.]*\).*/\1/p' CHANGELOG.md | head -1)

if [[ "$VERSION" != "$LOG_VERSION" ]]; then
    echo "plugin.json is $VERSION and CHANGELOG.md's top entry is $LOG_VERSION. Make them the same." >&2
    exit 1
fi

if ! $ALLOW_DIRTY; then
    dirty=$(git status --porcelain -- . 2>/dev/null || true)
    if [[ -n "$dirty" ]]; then
        echo "The plugin has uncommitted changes:" >&2
        echo "$dirty" >&2
        echo "Commit them first, or pass --allow-dirty." >&2
        exit 1
    fi
fi

echo "Packaging space-command-claude-code $VERSION" >&2

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
FOLDER="$STAGE/space-command-claude-code"
mkdir -p "$FOLDER/.claude-plugin" "$FOLDER/plugin"
# The plugin alone, not tools/. cp -p keeps the scripts' execute bits.
cp -Rp .claude-plugin hooks scripts skills CHANGELOG.md LICENSE "$FOLDER/plugin/"
# The MIT licence at the top too, beside INSTALL.txt.
cp LICENSE "$FOLDER/"
cat > "$FOLDER/.claude-plugin/marketplace.json" <<JSON
{
  "name": "space-command",
  "owner": {
    "name": "Bruce Alderson"
  },
  "description": "Space Command's plugins for Claude Code.",
  "plugins": [
    {
      "name": "space-command",
      "source": "./plugin",
      "description": "Copies a turn's numbered questions for Space Command's Clipboard tab, tells a session which changes you made from Space Command, and maps your running sessions."
    }
  ]
}
JSON
sed "s/{{VERSION}}/$VERSION/g" tools/INSTALL.txt > "$FOLDER/INSTALL.txt"

ZIP="$OUT_DIR/space-command-claude-code-$VERSION.zip"
rm -f "$ZIP"
# -X drops macOS extra attributes.
(cd "$STAGE" && zip -qrX "$ZIP" space-command-claude-code)
(cd "$OUT_DIR" && shasum -a 256 "$(basename "$ZIP")" > "$(basename "$ZIP").sha256")

echo "Wrote $(unzip -Z1 "$ZIP" | grep -vc '/$') files, sha256 $(cut -d' ' -f1 "$ZIP.sha256")" >&2
echo "$ZIP"
