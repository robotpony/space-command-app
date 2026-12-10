#!/usr/bin/env bash
# Build the demo world, the invented projects the teaser's screenshots show, into .build/demo-world/.
# Templates live in marketing/demo-world/world/ as *.tmpl, so scanning this repo never reads them as tasks or projects.
# Dates are relative to the run: @DAY-N@ in a template (or its name) becomes the day N days ago, @DAY+N@ the day N days
# ahead (@DAY+0@ is today; for dated snoozes, #snooze/@DAY+7@), and marketing/demo-world/manifest
# sets each file's mtime and each repo's commit dates. Rebuild it before every round of screenshots.
#
#   tools/demo-world.sh [out]                the teaser's world
#   tools/demo-world.sh --help-shots [out]   with marketing/demo-world/help/ laid over it, for the help pages' shots
set -euo pipefail

cd "$(dirname "$0")/.."

SOURCE="marketing/demo-world"
MANIFESTS=("$SOURCE/manifest")
OVERLAY=""
if [[ "${1:-}" == "--help-shots" ]]; then
  OVERLAY="$SOURCE/help"
  MANIFESTS+=("$OVERLAY/manifest")
  shift
fi
OUT="${1:-.build/demo-world}"
NOW=$(date +%s)

# N days ago, ten minutes back so "today" stays today.
ago() { echo $((NOW - $1 * 86400 - 600)); }

# It's emptied first, so only a folder under .build/, or one this script
# made before (it holds the marker), is ever removed.
MARK=".space-command-demo-world"
if [[ -e "$OUT" ]]; then
  case "$(cd "$OUT" && pwd -P)/" in
    "$(pwd -P)/.build/"?*) ;;
    *) [[ -f "$OUT/$MARK" ]] || { echo "error: $OUT isn't under .build/ and wasn't made by this script; not removing it." >&2; exit 1; } ;;
  esac
fi
rm -rf "$OUT"
mkdir -p "$OUT"
touch "$OUT/$MARK"
cp -R "$SOURCE/world/." "$OUT/"
[[ -n "$OVERLAY" ]] && cp -R "$OVERLAY/world/." "$OUT/"
find "$OUT" -type f -name '*.tmpl' | while read -r f; do mv "$f" "${f%.tmpl}"; done
# @DAY-N@ in a file name too, for Jekyll's dated posts.
find "$OUT" -type f -name '*@DAY[-+]*' | while read -r f; do
  mv "$f" "$(perl -MPOSIX=strftime -e '$_ = shift; s/\@DAY([-+])(\d+)\@/strftime("%Y-%m-%d", localtime(time + ($1 eq "+" ? 1 : -1) * $2 * 86400))/ge; print' "$f")"
done
find "$OUT" -type f -exec perl -pi -e \
  'BEGIN { use POSIX "strftime" } s/\@DAY([-+])(\d+)\@/strftime("%Y-%m-%d", localtime(time + ($1 eq "+" ? 1 : -1) * $2 * 86400))/ge' {} +
chmod +x "$OUT/dotfiles/install.sh"

git_demo() {
  git -c user.name="Demo Baker" -c user.email=demo@example.com -c commit.gpgsign=false \
      -c core.hooksPath=/dev/null "$@"
}

# Comments and blank lines aside, each line is a directive.
while read -r kind path rest; do
  case "$kind" in
    commits)
      days=$(tr ' ' '\n' <<<"$rest" | sort -rn)
      git_demo -C "$OUT/$path" init -q -b main
      first=1
      for d in $days; do
        stamp="@$(ago "$d") $(date +%z)"
        if [[ $first == 1 ]]; then
          git_demo -C "$OUT/$path" add -A
          GIT_AUTHOR_DATE="$stamp" GIT_COMMITTER_DATE="$stamp" git_demo -C "$OUT/$path" commit -q -m "Start $path"
          first=0
        else
          GIT_AUTHOR_DATE="$stamp" GIT_COMMITTER_DATE="$stamp" git_demo -C "$OUT/$path" commit -q --allow-empty -m "Work on $path"
        fi
      done
      ;;
  esac
done < <(cat "${MANIFESTS[@]}" | grep -v '^\s*\(#\|$\)')

# Mtimes last, after anything that writes files.
while read -r kind path rest; do
  [[ $kind == mtime ]] || continue
  stamp=$(date -r "$(ago "$rest")" +%Y%m%d%H%M.%S)
  find "$OUT/$path" -type f -not -path '*/.git/*' -exec touch -t "$stamp" {} +
done < <(cat "${MANIFESTS[@]}" | grep -v '^\s*\(#\|$\)')

echo "Built the demo world in $OUT"
