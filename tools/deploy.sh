#!/usr/bin/env bash
# Build and deploy the space-command.ca site with rsync.
# The home page's source is docs/design/mocks/teaser-site.html, staged as index.html
# in .build/site/; the other pages keep their names. The icons they link go
# beside them, and the site ships from there.
#
#   tools/deploy.sh            build, check, deploy, tag the deploy and push the tag
#   tools/deploy.sh build      stage .build/site/ only, from the working tree
#   tools/deploy.sh check      sanity-check the current .build/site/
#   tools/deploy.sh dry-run    build, check, show what rsync would change
#
# A deploy (and a dry run) builds from a clean worktree of HEAD, so it ships
# only committed files, and uncommitted work in this checkout doesn't block it.
#
# Reads [deploy] host / remote_path from tools/config.toml (gitignored).
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$PWD"

# Where the site's sources are read from: this checkout, or a deploy's
# worktree of HEAD (from_head).
SRC="."
# A deploy's worktree of HEAD, removed when the script exits.
WORKTREE=".build/deploy-worktree"

SOURCE="docs/design/mocks/teaser-site.html"
# Further pages, staged under their own names. 404.html is the host's ErrorDocument (.htaccess).
PAGES=(docs/design/mocks/privacy.html docs/design/mocks/404.html docs/design/mocks/find-my-key.html)
# Pages staged as <name>/index.html, for an address with no .html (/pricing/).
DIR_PAGES=(docs/design/mocks/pricing.html)
# Files the pages link (and favicon.ico, which browsers fetch on their own), copied beside it.
ASSETS=(docs/design/mocks/favicon.svg docs/design/mocks/favicon-32.png docs/design/mocks/apple-touch-icon.png docs/design/mocks/favicon.ico)
# The image a shared link shows (og:image), staged as social.png.
SOCIAL=marketing/palette-social-dark.png
# Apache settings for the host (the www redirect), staged as .htaccess.
HTACCESS=docs/design/mocks/.htaccess
# The panel's screenshots (tools/screenshots.sh), staged as shots/.
SHOTS="docs/design/mocks/shots"
# The help docs, staged as help/<topic>/index.html by tools/help-pages.
HELP="docs/help"
# The UX mocks, staged as they are under mocks/, for sharing a link: nothing links
# there, it's left out of the sitemap, and its own .htaccess asks search engines not to index it.
MOCKS="docs/design/mocks"
# Files the host keeps in the site folder. rsync --delete leaves excluded files alone,
# so DreamHost's diagnostics (.dh-diag) and its stock favicon.gif survive every deploy.
HOST_FILES=(.dh-diag favicon.gif)
# What tools/release.sh uploads, Sparkle's feed and the builds it points at,
# left alone the same way, so a deploy never takes a beta's update away.
RELEASE_FILES=(appcast.xml releases)
OUT=".build/site"
CONFIG="tools/config.toml"

# One run at a time: a deploy, a dry run and /preview's build all stage
# .build/site, and a deploy builds in its worktree, so a second run (another
# session's) waits for the first rather than removing them under it.
LOCK=".build/deploy.lock"

# Removes this run's worktree and lock when the script exits.
cleanup() {
  if [[ -n "${MADE_WORKTREE:-}" ]]; then git -C "$ROOT" worktree remove --force "$WORKTREE" 2>/dev/null || true; fi
  if [[ -n "${LOCKED:-}" ]]; then rm -rf "$ROOT/$LOCK"; fi
}

# Takes the lock, waiting up to ten minutes. A lock whose run has gone
# (its pid no longer running) is taken over.
lock() {
  mkdir -p .build
  local waited=0 pid
  until mkdir "$LOCK" 2>/dev/null; do
    pid="$(cat "$LOCK/pid" 2>/dev/null || true)"
    if [[ -n "$pid" ]] && ! kill -0 "$pid" 2>/dev/null; then
      rm -rf "$LOCK"
      continue
    fi
    if (( waited == 0 )); then echo "Waiting for another deploy or build (pid ${pid:-starting}) to finish…"; fi
    if (( waited >= 600 )); then
      echo "error: $LOCK is still held after ten minutes; remove it if no deploy is running." >&2
      exit 1
    fi
    sleep 1
    waited=$((waited + 1))
  done
  echo $$ > "$LOCK/pid"
  LOCKED=1
  trap cleanup EXIT
}

usage() {
  sed -n '6,9p' "$0" | sed 's/^# \{0,1\}//'
}

# Builds from a worktree of HEAD rather than this checkout. Refuses when HEAD
# isn't on origin, since the deploy's tag names it.
from_head() {
  git fetch -q origin
  if ! git branch -r --contains HEAD | grep -q .; then
    echo "error: HEAD ($(git rev-parse --short HEAD)) isn't pushed; push it before deploying." >&2
    exit 1
  fi
  git worktree remove --force "$WORKTREE" 2>/dev/null || rm -rf "$WORKTREE"
  git worktree prune
  git worktree add -q --detach "$WORKTREE" HEAD
  MADE_WORKTREE=1
  SRC="$WORKTREE"
  echo "Building from a clean worktree of HEAD ($(git rev-parse --short HEAD))."
}

build() {
  rm -rf "$OUT"
  mkdir -p "$OUT"
  cp "$SRC/$SOURCE" "$OUT/index.html"
  local file
  for file in "${PAGES[@]}" "${ASSETS[@]}"; do cp "$SRC/$file" "$OUT/"; done
  for file in "${DIR_PAGES[@]}"; do mkdir -p "$OUT/$(basename "$file" .html)"; cp "$SRC/$file" "$OUT/$(basename "$file" .html)/index.html"; done
  cp "$SRC/$HTACCESS" "$OUT/.htaccess"
  cp "$SRC/$SOCIAL" "$OUT/social.png"
  mkdir -p "$OUT/shots"
  cp "$SRC/$SHOTS"/*.png "$OUT/shots/"
  echo "Staged $SOURCE as $OUT/index.html, with $((${#PAGES[@]} + ${#DIR_PAGES[@]})) more pages, ${#ASSETS[@]} icons and $(ls "$OUT/shots" | wc -l | tr -d ' ') shots."
  if compgen -G "$SRC/$HELP/*.md" >/dev/null; then
    (cd "$SRC" && HELP_VENV="$ROOT/.build/help-venv" tools/help-pages "$ROOT/$OUT/help")
    # Their screenshots (tools/screenshots.sh help), as help/shots/.
    if compgen -G "$SRC/$HELP/shots/*.png" >/dev/null; then
      mkdir -p "$OUT/help/shots"
      cp "$SRC/$HELP/shots"/*.png "$OUT/help/shots/"
    fi
    # Files the help links to download (the Obsidian plugin's zip), as help/downloads/.
    if compgen -G "$SRC/$HELP/downloads/*" >/dev/null; then
      mkdir -p "$OUT/help/downloads"
      cp "$SRC/$HELP/downloads"/* "$OUT/help/downloads/"
    fi
  fi
  mkdir -p "$OUT/mocks"
  rsync -a --exclude=.htaccess "$SRC/$MOCKS/" "$OUT/mocks/"
  printf '# Unlinked mocks: kept out of search results.\nHeader set X-Robots-Tag "noindex, nofollow"\n# /mocks/ opens the index of every mock.\nDirectoryIndex space-command-ux.html\n' > "$OUT/mocks/.htaccess"
  echo "Staged $MOCKS as $OUT/mocks/, $(find "$OUT/mocks" -name '*.html' | wc -l | tr -d ' ') pages."
  # CHANGELOG.md, staged as changelog/index.html, for About's Changelog link.
  (cd "$SRC" && HELP_VENV="$ROOT/.build/help-venv" tools/help-pages --changelog "$ROOT/$OUT/changelog")
  sitemap
  stamp
}

# The site's address, for the sitemap.
SITE_URL="https://space-command.ca"

# robots.txt and sitemap.xml, from the staged pages: every page but the 404, each
# with lastmod from its source's last commit (today when it isn't committed yet).
sitemap() {
  local page path source lastmod
  {
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
    while IFS= read -r page; do
      path="${page#"$OUT"/}"
      case "$path" in
        404.html|mocks/*) continue ;;
        index.html) source="$SOURCE"; path="" ;;
        changelog/index.html) source="CHANGELOG.md"; path="changelog/" ;;
        help/index.html) source="$HELP/index.md"; path="help/" ;;
        help/*/index.html) path="${path%index.html}"; source="$HELP/$(basename "$path").md" ;;
        */index.html) path="${path%index.html}"; source="docs/design/mocks/$(basename "$path").html" ;;
        *.html) source="docs/design/mocks/$path" ;;
        *) continue ;;
      esac
      lastmod=$(git -C "$SRC" log -1 --format=%cs -- "$source" 2>/dev/null || true)
      echo "  <url><loc>$SITE_URL/$path</loc><lastmod>${lastmod:-$(date +%F)}</lastmod></url>"
    done < <(cd "$OUT" && find . -name '*.html' | sed 's#^\./#'"$OUT"'/#' | sort)
    echo '</urlset>'
  } > "$OUT/sitemap.xml"
  printf 'User-agent: *\nAllow: /\n\nSitemap: %s/sitemap.xml\n' "$SITE_URL" > "$OUT/robots.txt"
  echo "Wrote robots.txt and sitemap.xml, $(grep -c '<loc>' "$OUT/sitemap.xml") pages."
}

# The host tells browsers to keep images for 30 days, so a changed icon or shot would
# stay stale. Every page's links to them get ?v=<the file's hash>: a new file, a new URL.
stamp() {
  local file name hash
  for file in "$OUT"/*.svg "$OUT"/*.png "$OUT"/*.ico "$OUT"/shots/*.png "$OUT"/help/shots/*.png; do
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
  # Help pages and the changelog link from the site's root (/favicon.svg, /help/keys/); each must ship.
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
    done < <(find "$OUT/help" "$OUT/changelog" -name index.html)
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
  for f in "${HOST_FILES[@]}" "${RELEASE_FILES[@]}"; do flags+=(--exclude="/$f"); done
  read_target
  if [[ "${1:-}" == "--dry-run" ]]; then
    echo "Dry run: $OUT/ -> ${HOST}:${REMOTE_PATH} (nothing will be changed)"
    rsync "${flags[@]}" --dry-run "$OUT/" "${HOST}:${REMOTE_PATH}/"
    echo "Dry run complete."
    return
  fi
  # Each deploy is tagged deploy-YYYY-MM-DD (-2, -3 for later ones that day),
  # naming the HEAD it was built from (from_head).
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
  all)     lock; from_head; build; check; deploy ;;
  build)   lock; build ;;
  check)   lock; check ;;
  dry-run) lock; from_head; build; check; deploy --dry-run ;;
  -h|--help|help) usage ;;
  *) echo "error: unknown command '$1'" >&2; usage >&2; exit 1 ;;
esac
