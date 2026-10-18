#!/usr/bin/env bash
# Build and deploy the space-command.ca site with rsync.
# The home page's source is docs/design/mocks/teaser-site.html, staged as index.html
# in .build/site/; the other pages keep their names. The icons they link go
# beside them, and the site ships from there.
#
#   tools/deploy.sh            build, check, deploy, tag the deploy and push the tag
#   tools/deploy.sh build      stage .build/site/ only
#   tools/deploy.sh check      sanity-check the current .build/site/
#   tools/deploy.sh dry-run    build, check, show what rsync would change
#
# Reads [deploy] host / remote_path from tools/config.toml (gitignored).
set -euo pipefail

cd "$(dirname "$0")/.."

SOURCE="docs/design/mocks/teaser-site.html"
# Further pages, staged under their own names.
PAGES=(docs/design/mocks/privacy.html)
# Files the pages link (and favicon.ico, which browsers fetch on their own), copied beside it.
ASSETS=(docs/design/mocks/favicon.svg docs/design/mocks/favicon-32.png docs/design/mocks/apple-touch-icon.png docs/design/mocks/favicon.ico)
# Apache settings for the host (the www redirect), staged as .htaccess.
HTACCESS=docs/design/mocks/.htaccess
# The panel's screenshots (tools/screenshots.sh), staged as shots/.
SHOTS="docs/design/mocks/shots"
# The help docs, staged as help/<topic>/index.html by tools/help-pages.
HELP="docs/help"
# Files the host keeps in the site folder. rsync --delete leaves excluded files alone,
# so DreamHost's diagnostics (.dh-diag) and its stock favicon.gif survive every deploy.
HOST_FILES=(.dh-diag favicon.gif)
OUT=".build/site"
CONFIG="tools/config.toml"

usage() {
  sed -n '6,9p' "$0" | sed 's/^# \{0,1\}//'
}

build() {
  rm -rf "$OUT"
  mkdir -p "$OUT"
  cp "$SOURCE" "$OUT/index.html"
  cp "${PAGES[@]}" "${ASSETS[@]}" "$OUT/"
  cp "$HTACCESS" "$OUT/.htaccess"
  mkdir -p "$OUT/shots"
  cp "$SHOTS"/*.png "$OUT/shots/"
  echo "Staged $SOURCE as $OUT/index.html, with ${#PAGES[@]} more pages, ${#ASSETS[@]} icons and $(ls "$OUT/shots" | wc -l | tr -d ' ') shots."
  if compgen -G "$HELP/*.md" >/dev/null; then
    tools/help-pages "$OUT/help"
  fi
  stamp
}

# The host tells browsers to keep images for 30 days, so a changed icon or shot would
# stay stale. Every page's links to them get ?v=<the file's hash>: a new file, a new URL.
stamp() {
  local file name hash
  for file in "$OUT"/*.svg "$OUT"/*.png "$OUT"/*.ico "$OUT"/shots/*.png; do
    [[ -e "$file" ]] || continue
    name="${file#"$OUT"/}"
    hash=$(shasum "$file" | cut -c1-8)
    find "$OUT" -name '*.html' -exec sed -i '' -E "s#((href|src|srcset)=\"/?)${name//./\\.}\"#\1${name}?v=${hash}\"#g" {} +
  done
}

# Refuse to ship a page that's missing, empty, or still points at a local server.
check() {
  if [[ ! -s "$OUT/index.html" ]]; then
    echo "error: $OUT/index.html missing or empty; run 'tools/deploy.sh build' first." >&2
    exit 1
  fi
  local hits
  hits=$(grep -rlE --include='*.html' 'localhost|127\.0\.0\.1' "$OUT" 2>/dev/null || true)
  if [[ -n "$hits" ]]; then
    echo "error: the page refers to a local server:" >&2
    echo "$hits" | sed 's/^/  /' >&2
    exit 1
  fi
  # Every icon or page a page links must have shipped with it.
  local page ref
  for page in "$OUT"/*.html; do
    for ref in $(grep -oE '(href|src)="[^":/?]+\.(svg|png|ico|html)(\?v=[0-9a-f]+)?"' "$page" | sed -E 's/^[a-z]+="([^"?]*).*"/\1/'); do
      if [[ ! -s "$OUT/$ref" ]]; then
        echo "error: $(basename "$page") links $ref, but it isn't in $OUT." >&2
        exit 1
      fi
    done
  done
  # Help pages link from the site's root (/favicon.svg, /help/keys/); each must ship.
  if [[ -d "$OUT/help" ]]; then
    while IFS= read -r page; do
      [[ -s "$page" ]] || { echo "error: $page is empty." >&2; exit 1; }
      for ref in $(grep -oE '(href|src)="/[^"#]*"' "$page" | sed -E 's/^[a-z]+="\/(.*)"/\1/'); do
        ref="${ref%%\?*}"
        local target="$OUT/$ref"
        [[ "$ref" == "" || "$ref" == */ ]] && target="$OUT/${ref}index.html"
        if [[ ! -s "$target" ]]; then
          echo "warning: ${page#"$OUT"/} links /$ref, which isn't staged." >&2
        fi
      done
    done < <(find "$OUT/help" -name index.html)
  fi
  echo "Checked $OUT: ok."
}

# The system python3 can be older than 3.11 and lack tomllib; prefer one that has it.
find_python() {
  for candidate in python3.13 python3.12 python3.11 python3; do
    if command -v "$candidate" >/dev/null 2>&1 && "$candidate" -c 'import tomllib' >/dev/null 2>&1; then
      echo "$candidate"
      return
    fi
  done
  echo "error: no python3 with tomllib (3.11+) found on PATH." >&2
  exit 1
}

read_target() {
  if [[ ! -f "$CONFIG" ]]; then
    echo "error: $CONFIG not found." >&2
    echo "Copy tools/config.toml.example to tools/config.toml and fill in [deploy]." >&2
    exit 1
  fi
  local py
  py=$(find_python)
  read_field() {
    "$py" -c "
import tomllib
with open('$CONFIG', 'rb') as f:
    print(tomllib.load(f).get('deploy', {}).get('$1', ''))
"
  }
  HOST=$(read_field host)
  REMOTE_PATH=$(read_field remote_path)
  if [[ -z "$HOST" || -z "$REMOTE_PATH" ]]; then
    echo "error: [deploy] host and remote_path must both be set in $CONFIG" >&2
    exit 1
  fi
  # rsync --delete empties whatever it's pointed at, so never a home or root folder.
  case "${REMOTE_PATH%/}" in
    ""|"/"|"~"|"."|".."|"\$HOME")
      echo "error: remote_path '$REMOTE_PATH' is too broad to deploy into with --delete." >&2
      exit 1
      ;;
  esac
}

deploy() {
  local flags=(-avz --delete)
  local f
  for f in "${HOST_FILES[@]}"; do flags+=(--exclude="/$f"); done
  read_target
  if [[ "${1:-}" == "--dry-run" ]]; then
    echo "Dry run: $OUT/ -> ${HOST}:${REMOTE_PATH} (nothing will be changed)"
    rsync "${flags[@]}" --dry-run "$OUT/" "${HOST}:${REMOTE_PATH}/"
    echo "Dry run complete."
    return
  fi
  # Each deploy is tagged deploy-YYYY-MM-DD (-2, -3 for later ones that day),
  # so the tag has to match what ships: refuse uncommitted work.
  # Package.resolved is let through when only its originHash or its Sparkle
  # pin changed: Sparkle is Xcode-only, so xcodebuild writes its pin and
  # swift build drops it again, each with its own originHash, with no
  # version change to anything both share.
  local dirty
  dirty="$(git status --porcelain)"
  if [[ "$dirty" == *" M Package.resolved"* ]] &&
     git show HEAD:Package.resolved | python3 -c '
import json, sys
def shared(text):
    data = json.loads(text)
    data.pop("originHash", None)
    data["pins"] = [pin for pin in data.get("pins", []) if pin.get("identity") != "sparkle"]
    return data
sys.exit(0 if shared(sys.stdin.read()) == shared(open(sys.argv[1]).read()) else 1)
' Package.resolved; then
    dirty="$(grep -v '^ M Package.resolved$' <<<"$dirty" || true)"
  fi
  if [[ -n "$dirty" ]]; then
    echo "error: uncommitted changes; commit them before deploying." >&2
    printf '%s\n' "$dirty" >&2
    exit 1
  fi
  local tag="deploy-$(date +%F)" n=1
  while git rev-parse -q --verify "refs/tags/$tag" >/dev/null; do
    n=$((n + 1))
    tag="deploy-$(date +%F)-$n"
  done
  printf '%s %s\n' "$tag" "$(git rev-parse --short HEAD)" > "$OUT/version.txt"
  echo "Deploying $OUT/ -> ${HOST}:${REMOTE_PATH} as $tag"
  rsync "${flags[@]}" "$OUT/" "${HOST}:${REMOTE_PATH}/"
  git tag "$tag"
  # Push only this tag, so stray local tags stay local. A failed push (offline)
  # doesn't undo the deploy: it's live, so say so and how to retry.
  if git push -q origin "refs/tags/$tag"; then
    echo "Deploy complete; tagged $tag and pushed the tag."
  else
    echo "Deploy complete; tagged $tag, but pushing the tag failed (retry with 'git push origin $tag')." >&2
  fi
}

case "${1:-all}" in
  all)     build; check; deploy ;;
  build)   build ;;
  check)   check ;;
  dry-run) build; check; deploy --dry-run ;;
  -h|--help|help) usage ;;
  *) echo "error: unknown command '$1'" >&2; usage >&2; exit 1 ;;
esac
