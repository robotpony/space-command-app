#!/usr/bin/env bash
# Build and deploy the space-command.ca site with rsync.
# Hugo builds site/ into .build/site/, and the site ships from there. site/hugo.toml
# mounts the sources from where they live: docs/help/, CHANGELOG.md and docs/design/mocks/.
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

# The home page's and the help docs' sources, for the sitemap's dates: the home page's
# sections (made from the designer's mock by tools/site-v2-sync.py) and release.toml.
SOURCE=(site/layouts/_partials/home site/data/release.toml)
HELP="docs/help"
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

# Removes a lock whose run has gone. Two waiters can both find it stale, so the
# takeover is itself guarded (mkdir is atomic) and re-reads the pid inside: the
# second waiter then finds the first's new lock (or none) and leaves it alone.
# A guard older than a minute was left by a run that died mid-takeover.
take_over() {
  local stale="$1" guard="$LOCK.takeover"
  if [[ -n "$(find "$guard" -maxdepth 0 -mmin +1 2>/dev/null)" ]]; then rmdir "$guard" 2>/dev/null || true; fi
  mkdir "$guard" 2>/dev/null || return 0
  if [[ "$(cat "$LOCK/pid" 2>/dev/null || true)" == "$stale" ]]; then rm -rf "$LOCK"; fi
  rmdir "$guard"
}

# Takes the lock, waiting up to ten minutes. A lock whose run has gone
# (its pid no longer running) is taken over.
lock() {
  mkdir -p .build
  local waited=0 pid
  until mkdir "$LOCK" 2>/dev/null; do
    pid="$(cat "$LOCK/pid" 2>/dev/null || true)"
    if [[ -n "$pid" ]] && ! kill -0 "$pid" 2>/dev/null; then
      take_over "$pid"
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
# HEAD is read once, into BUILT, so the tag and version.txt name the commit that
# was built even if another session commits while the deploy runs.
from_head() {
  BUILT="$(git rev-parse HEAD)"
  git fetch -q origin
  if ! git branch -r --contains "$BUILT" | grep -q .; then
    echo "error: HEAD ($(git rev-parse --short "$BUILT")) isn't pushed; push it before deploying." >&2
    exit 1
  fi
  git worktree remove --force "$WORKTREE" 2>/dev/null || rm -rf "$WORKTREE"
  git worktree prune
  git worktree add -q --detach "$WORKTREE" "$BUILT"
  MADE_WORKTREE=1
  SRC="$WORKTREE"
  echo "Building from a clean worktree of HEAD ($(git rev-parse --short "$BUILT"))."
}

build() {
  rm -rf "$OUT"
  mkdir -p "$OUT"
  # No --minify: it can drop attribute quotes, which stamp() and check() match on.
  (cd "$SRC/site" && "$ROOT/tools/check-hugo.sh" && hugo --quiet --noBuildLock --cleanDestinationDir --destination "$ROOT/$OUT")
  echo "Built site/ into $OUT, $(find "$OUT" -name '*.html' -not -path "$OUT/mocks/*" | wc -l | tr -d ' ') pages and $(find "$OUT/mocks" -name '*.html' | wc -l | tr -d ' ') mocks."
  sitemap
  stamp
}

# The site's address, for the sitemap.
SITE_URL="https://space-command.ca"

# robots.txt and sitemap.xml, from the staged pages: every page but the 404, each
# with lastmod from its source's last commit (today when it isn't committed yet).
sitemap() {
  local page path lastmod
  local -a source
  {
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
    while IFS= read -r page; do
      path="${page#"$OUT"/}"
      case "$path" in
        404.html|mocks/*) continue ;;
        index.html) source=("${SOURCE[@]}"); path="" ;;
        changelog/index.html) source=(CHANGELOG.md); path="changelog/" ;;
        help/index.html) source=("$HELP/index.md"); path="help/" ;;
        help/*/index.html) path="${path%index.html}"; source=("$HELP/$(basename "$path").md") ;;
        */index.html) path="${path%index.html}"; source=("docs/design/mocks/$(basename "$path").html") ;;
        *.html) source=("docs/design/mocks/$path") ;;
        *) continue ;;
      esac
      lastmod=$(git -C "$SRC" log -1 --format=%cs -- "${source[@]}" 2>/dev/null || true)
      echo "  <url><loc>$SITE_URL/$path</loc><lastmod>${lastmod:-$(date +%F)}</lastmod></url>"
    done < <(cd "$OUT" && find . -name '*.html' | sed 's#^\./#'"$OUT"'/#' | sort)
    echo '</urlset>'
  } > "$OUT/sitemap.xml"
  printf 'User-agent: *\nAllow: /\n\nSitemap: %s/sitemap.xml\n' "$SITE_URL" > "$OUT/robots.txt"
  echo "Wrote robots.txt and sitemap.xml, $(grep -c '<loc>' "$OUT/sitemap.xml") pages."
}

# The host tells browsers to keep images for 30 days, so a changed icon or shot would
# stay stale. Every page's links to them get ?v=<the file's hash>: a new file, a new URL.
# Files Hugo fingerprinted (a hash or _hu_ in the name, the home page's shots) already
# change URL when they change, and .htaccess lets browsers keep them a year, so they're skipped.
stamp() {
  local file name hash
  for file in "$OUT"/*.svg "$OUT"/*.png "$OUT"/*.ico "$OUT"/shots/*.png "$OUT"/help/shots/*.png; do
    [[ -e "$file" ]] || continue
    name="${file#"$OUT"/}"
    [[ "$name" =~ \.[0-9a-f]{32,64}\.[a-z0-9]+$|_hu_ ]] && continue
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
  # A mock may show a localhost address as part of its design.
  hits=$(grep -rlE --include='*.html' --exclude-dir=mocks 'localhost|127\.0\.0\.1' "$OUT" 2>/dev/null || true)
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
  # The home page's download card: the section every old download link redirects to
  # (site/static/.htaccess), and its button pointing at release.toml's zip.
  if ! grep -q 'id="download"' "$OUT/index.html"; then
    echo "error: index.html has no id=\"download\"; /download/ and the other redirects would land nowhere." >&2
    exit 1
  fi
  local zip
  zip=$(sed -nE 's/^url *= *"([^"]+)".*/\1/p' "$SRC/site/data/release.toml")
  if [[ -z "$zip" ]] || ! grep -qF "href=\"$zip\"" "$OUT/index.html"; then
    echo "error: index.html doesn't link release.toml's zip (${zip:-no url})." >&2
    exit 1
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
  # naming the commit it was built from (BUILT, from from_head).
  local tag="deploy-$(date +%F)" n=1
  while git rev-parse -q --verify "refs/tags/$tag" >/dev/null; do
    n=$((n + 1))
    tag="deploy-$(date +%F)-$n"
  done
  printf '%s %s\n' "$tag" "$(git rev-parse --short "$BUILT")" > "$OUT/version.txt"
  echo "Deploying $OUT/ -> ${HOST}:${REMOTE_PATH} as $tag"
  rsync "${flags[@]}" "$OUT/" "${HOST}:${REMOTE_PATH}/"
  git tag "$tag" "$BUILT"
  # Push only this tag, so stray local tags stay local. A failed push (offline)
  # doesn't undo the deploy: it's live, so say so and how to retry.
  if git push -q origin "refs/tags/$tag"; then
    echo "Deploy complete; tagged $tag and pushed the tag."
  else
    echo "Deploy complete; tagged $tag, but pushing the tag failed (retry with 'git push origin $tag')." >&2
  fi
  # What's live should now say this deploy's tag.
  local live
  live=$(curl -fsS --max-time 15 "$SITE_URL/version.txt?t=$(date +%s)" 2>/dev/null || true)
  if [[ "$live" == "$tag "* ]]; then
    echo "Live: $live"
  else
    echo "warning: the live version.txt says '${live:-nothing}', not $tag." >&2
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
