#!/usr/bin/env bash
# Packages the extension as a release zip for space-command.ca.
#
#   scripts/package.sh [-o DIR] [--allow-dirty] [--skip-tests]
#   npm run package -- [options]
#
# Builds and tests, then writes <DIR>/space-command-vscode-<version>.zip
# (default DIR: dist/) holding one folder, space-command-vscode/, with
# space-command-<version>.vsix and INSTALL.txt (scripts/INSTALL.txt, with
# the version filled in). A .sha256 file is written beside it.
#
# Refuses when src/version.ts, package.json and the top CHANGELOG.md entry
# disagree on the version, or when the extension's source or the shared
# rules have uncommitted changes (another session's work in progress
# shouldn't ship); --allow-dirty overrides the second.
#
# The last line of output is the zip's absolute path, so a caller can
# capture it: zip=$(scripts/package.sh | tail -1)

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="$ROOT/dist"
ALLOW_DIRTY=false
SKIP_TESTS=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        -o|--out) OUT_DIR="$2"; shift 2 ;;
        --allow-dirty) ALLOW_DIRTY=true; shift ;;
        --skip-tests) SKIP_TESTS=true; shift ;;
        -h|--help) sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $1 (try --help)" >&2; exit 2 ;;
    esac
done

cd "$ROOT"

VERSION=$(node -p "require('./package.json').version")
CODE_VERSION=$(sed -n 's/^export const VERSION = "\(.*\)";$/\1/p' src/version.ts)
LOG_VERSION=$(sed -n 's/^## \([0-9][0-9.]*\).*/\1/p' CHANGELOG.md | head -1)

if [[ "$VERSION" != "$CODE_VERSION" || "$VERSION" != "$LOG_VERSION" ]]; then
    echo "package.json is $VERSION, src/version.ts is $CODE_VERSION, and CHANGELOG.md's top entry is $LOG_VERSION. Make all three the same." >&2
    exit 1
fi

if ! $ALLOW_DIRTY; then
    dirty=$(git status --porcelain -- src scripts package.json package-lock.json esbuild.config.mjs tsconfig.json .vscodeignore README.md CHANGELOG.md LICENSE ../shared/src ../shared/package.json 2>/dev/null || true)
    if [[ -n "$dirty" ]]; then
        echo "The extension's source has uncommitted changes:" >&2
        echo "$dirty" >&2
        echo "Commit them first, or pass --allow-dirty." >&2
        exit 1
    fi
fi

echo "Packaging space-command-vscode $VERSION" >&2

npm run build >&2
if ! $SKIP_TESTS; then
    npm test >&2
fi

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
FOLDER="$STAGE/space-command-vscode"
mkdir -p "$FOLDER"
npx vsce package --no-dependencies --out "$FOLDER/space-command-$VERSION.vsix" >&2
sed "s/{{VERSION}}/$VERSION/g" scripts/INSTALL.txt > "$FOLDER/INSTALL.txt"

mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"
ZIP="$OUT_DIR/space-command-vscode-$VERSION.zip"
rm -f "$ZIP"
# -X drops macOS extra attributes, so the zip has only the two files.
(cd "$STAGE" && zip -qrX "$ZIP" space-command-vscode)
(cd "$OUT_DIR" && shasum -a 256 "$(basename "$ZIP")" > "$(basename "$ZIP").sha256")

echo "Wrote $(unzip -Z1 "$ZIP" | grep -vc '/$') files, sha256 $(cut -d' ' -f1 "$ZIP.sha256")" >&2
echo "$ZIP"
