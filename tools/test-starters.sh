#!/usr/bin/env bash
# Real starter blogs for the playtest folder, made once with each tool's own
# generator into a cache (.build/test-starters/), so ▶ Preview can be tried
# against the real thing (T225). tools/test-folder.sh copies the cache into
# ~/projects/test on every reset (jekyll-real, hexo-real, eleventy-real,
# astro-real), as APFS clones, so a reset is fresh, quick and offline.
#
# Making them downloads each tool's packages and runs their install scripts,
# so it only happens when you ask:
#
#   tools/test-starters.sh            make the ones missing from the cache
#   tools/test-starters.sh refresh    make them all again
#   tools/test-starters.sh copy <dir> copy the cache into <dir> (test-folder.sh's step)
#
# A tool that isn't installed is skipped, and said so.
set -euo pipefail

cd "$(dirname "$0")/.."
CACHE="$PWD/.build/test-starters"
NAMES=(jekyll-real hexo-real eleventy-real astro-real)

# Commits use a fixed name, as test-folder.sh's do.
export GIT_AUTHOR_NAME="Playtest" GIT_AUTHOR_EMAIL="playtest@example.org"
export GIT_COMMITTER_NAME="Playtest" GIT_COMMITTER_EMAIL="playtest@example.org"

# What each needs, and the line saying how to get it.
needs() {
  case "$1" in
    jekyll-real) command -v jekyll >/dev/null && command -v bundle >/dev/null || { echo "needs Jekyll: gem install jekyll bundler"; return 1; } ;;
    hexo-real|eleventy-real|astro-real) command -v npx >/dev/null && command -v npm >/dev/null || { echo "needs Node: brew install node"; return 1; } ;;
  esac
  if [[ $1 == eleventy-real ]] && ! command -v git >/dev/null; then echo "needs git"; return 1; fi
}

# Made in a scratch folder; the cached copy is replaced only once the new
# one is made, so a refresh offline keeps what's there.
make_one() {
  local name="$1" tmp ok=1
  tmp="$(mktemp -d "$CACHE/.making-XXXXXX")"
  echo "Making ${name}…"
  case "$name" in
    jekyll-real)
      (cd "$tmp" && jekyll new site >/dev/null) || ok=0 ;;
    hexo-real)
      (cd "$tmp" && npx --yes hexo-cli init site >/dev/null) || ok=0 ;;
    eleventy-real)
      { git clone --quiet --depth 1 https://github.com/11ty/eleventy-base-blog.git "$tmp/site" \
        && rm -rf "$tmp/site/.git" \
        && (cd "$tmp/site" && npm install --silent >/dev/null); } || ok=0 ;;
    astro-real)
      (cd "$tmp" && npm create --yes astro@latest -- site --template blog --install --no-git --skip-houston --yes >/dev/null) || ok=0 ;;
  esac
  if [[ $ok == 0 || ! -d "$tmp/site" ]]; then
    rm -rf "$tmp"
    return 1
  fi
  rm -rf "${CACHE:?}/$name"
  mv "$tmp/site" "$CACHE/$name"
  rm -rf "$tmp"
  echo "Made $name."
}

build() {
  local refresh="$1" failed=0
  mkdir -p "$CACHE"
  for name in "${NAMES[@]}"; do
    if [[ -d "$CACHE/$name" && $refresh == 0 ]]; then echo "Have $name."; continue; fi
    if ! why="$(needs "$name")"; then echo "Skipped $name: $why."; continue; fi
    if ! make_one "$name"; then
      echo "Couldn't make $name; see the output above.$([[ -d $CACHE/$name ]] && echo " The copy made before is kept.")" >&2
      failed=1
    fi
  done
  return $failed
}

# Into the playtest folder: a clone of each cached starter, made a repo, so
# it's a project as the other cases are. Prints a line per starter.
copy() {
  local dest="$1"
  for name in "${NAMES[@]}"; do
    if [[ ! -d "$CACHE/$name" ]]; then
      echo "No $name: run tools/test-starters.sh to make it."
      continue
    fi
    cp -cR "$CACHE/$name" "$dest/$name" 2>/dev/null || cp -R "$CACHE/$name" "$dest/$name"
    git -C "$dest/$name" init -q
    git -C "$dest/$name" add -A
    git -C "$dest/$name" commit -qm "The starter, as made" || true
    echo "Copied $name."
  done
}

case "${1:-}" in
  "") build 0 ;;
  refresh) build 1 ;;
  copy) copy "${2:?usage: tools/test-starters.sh copy <dir>}" ;;
  *) echo "usage: tools/test-starters.sh [refresh | copy <dir>]" >&2; exit 2 ;;
esac
