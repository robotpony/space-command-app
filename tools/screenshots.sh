#!/usr/bin/env bash
# Draw screenshots from the demo world, light and dark, as 2x PNGs named <shot>-<light|dark>.png:
# the teaser's (each mode the site cycles) in docs/design/mocks/shots/, or the help pages' in
# docs/help/shots/, from the demo world with marketing/demo-world/help/ laid over it.
#
#   tools/screenshots.sh [--no-build]                  the teaser's shots
#   tools/screenshots.sh help [--no-build] [shot…]     the help pages' shots, or only those named
#
# --no-build shoots with the Debug app already built.
#
# Every run uses its own throwaway index and the test preferences domain (--store), and grants
# only the demo world, so your folders, settings and running copy are left alone. Nothing is shown:
# --snapshot draws the panel off screen and quits once its PNG is written.
set -euo pipefail

cd "$(dirname "$0")/.."

APP=".build/xcode/Build/Products/Debug/Space Command.app/Contents/MacOS/Space Command"
SET="teaser"
BUILD=1
ONLY=()
for arg in "$@"; do
  case "$arg" in
    help) SET="help" ;;
    --no-build) BUILD=0 ;;
    *) ONLY+=("$arg") ;;
  esac
done

if [[ $BUILD == 1 ]]; then
  xcodegen generate --quiet
  echo "Building SpaceCommand…"
  if ! xcodebuild -project SpaceCommand.xcodeproj -scheme SpaceCommand -configuration Debug \
       -derivedDataPath .build/xcode -skipPackageUpdates build >.build/xcode-build.log 2>&1; then
    grep -E "error:" .build/xcode-build.log | sort -u >&2 || true
    echo "error: build failed; the full log is .build/xcode-build.log" >&2
    exit 1
  fi
  # As in debug.sh: an Xcode build pins Sparkle in Package.resolved, so put it back.
  git checkout -q -- Package.resolved 2>/dev/null || true
fi

# Each shot: its name, the panel's size, and how to launch it. A help shot can be one part of the
# panel (--snapshot-part), drawn at the panel's width.
if [[ $SET == teaser ]]; then
  WORLD="$PWD/.build/demo-world"
  OUT="docs/design/mocks/shots"
  # The modes the site cycles, in its order.
  SHOTS=(
    "today      380x520 --tab today --floating --hide-bar"
    "projects   380x520 --tab today --show projects --floating --hide-bar"
    "project    380x520 --tab today --scope sourdough-book --floating --hide-bar"
    "tasks      380x520 --tab tasks --scope sourdough-book --floating --hide-bar"
    "posts      380x520 --tab posts --show-posts --floating --hide-bar"
    "clipboard  380x520 --tab clipboard --clipboard-fixture $PWD/marketing/demo-world/clipboard.json --floating --hide-bar"
  )
  WORLD_ARGS=()
  HOME_ARGS=()
else
  # Under a stand-in home, so the welcome and Settings show the world as ~/projects (--home).
  WORLD="$PWD/.build/help-home/projects"
  OUT="docs/help/shots"
  # In the order setup.md shows them, then tasks.md's, focus.md's, posts.md's, clipboard.md's, and triage.md's.
  SHOTS=(
    "welcome-folders 380x440 --welcome folders"
    "welcome-scanning 380x440 --welcome count --scanning"
    "settings-folders 380x440 --settings folders --settings-size 776x600"
    "settings-folder 380x440 --settings folders --settings-folder projects --settings-size 776x800"
    "rename         380x420 --tab tasks --scope sourdough-book --rename-project sourdough-book --rename-text the-bread-book --floating"
    "tour           380x680 --add-tour --tab tasks --scope Space_Command_Tour --floating"
    "tour-done      380x410 --add-tour --tour-done --tab tasks --floating"
    "add-task       380x460 --tab tasks --scope sourdough-book --add-task --floating"
    "squash-phase   380x660 --tab tasks --scope sourdough-book --squash-phase Outline --floating"
    "focus          380x440 --tab tasks --scope sourdough-book --floating"
    "focus-ask      380x440 --tab tasks --scope kitchen-notes --snapshot-part focus --floating"
    "focus-offer    380x440 --tab tasks --scope sourdough-book --finish-focus --snapshot-part focus --floating"
    "failed-focus   380x440 --tab tasks --scope starter-timer --focus-failed starter-timer --snapshot-part focus --floating"
    "failed-offer   380x440 --tab tasks --scope starter-timer --offer-failed starter-timer --snapshot-part focus --floating"
    "file-focus     380x440 --tab posts --scope crumb-notes.blog --show-posts --snapshot-part focus --floating"
    "p0-focus       380x440 --tab today --focus-p0s --snapshot-part focus --floating"
    "focus-detail   380x560 --tab tasks --scope starter-timer --focus-detail --unfold --floating"
    "section-focus  380x440 --tab tasks --scope starter-timer --snapshot-part focus --floating"
    "tick-all       380x560 --tab tasks --scope starter-timer --focus-detail --tick-focus --floating"
    "today-top      380x440 --tab today --show top --floating"
    "today-new      380x600 --tab today --show new --new-lines 4 --floating"
    "today-stale    380x560 --tab today --show stale --floating"
    "snooze-search  380x360 --tab tasks --scope All_tasks --search --query starter --floating"
    "snoozed        380x670 --tab tasks --scope dotfiles --show snoozed --floating"
    "today-snoozed  380x530 --tab today --show snoozed --floating"
    "quiet          380x420 --tab today --show projects --quiet-mode --floating"
    "site-details   380x600 --tab posts --scope crumb-notes.blog --show-posts --unfold --floating"
    "notes          380x440 --tab posts --scope kitchen-notes --floating"
    "blog           380x640 --tab posts --scope kitchen-notes --treat-blog $WORLD/kitchen-notes/news --scrolled --floating"
    "settings-sites 380x440 --settings hugo-sites --show-posts --settings-size 776x960"
    "settings-sites-never 380x440 --settings hugo-sites --show-posts --unfold --settings-size 776x900"
    "settings-site  380x440 --settings hugo-sites --settings-site crumb-notes.blog --show-posts --settings-size 776x640"
    "settings-integrations 380x440 --settings integrations"
    "preview        380x360 --tab posts --scope crumb-notes.blog --show-posts --preview-state running --floating"
    "new-post       380x520 --tab posts --scope crumb-notes.blog --show-posts --new-post --floating"
    "post-detail    380x560 --tab posts --show-posts --post-detail What_a_starter_actually_is --floating"
    "preview-details 380x980 --tab posts --scope crumb-notes.blog --show-posts --preview-state failed --unfold --floating"
    "preview-drop   380x560 --tab posts --scope crumb-notes.blog --show-posts --preview-state running --unfold --floating"
    "preview-broken 380x560 --tab posts --scope crumb-notes.blog --show-posts --preview-state broken --unfold --floating"
    "preview-tasks  380x440 --tab tasks --scope crumb-notes.blog --open-project-card --show-posts --preview-state running --floating"
    "clipboard-image 380x560 --tab clipboard --scope crumb-notes.blog --show-posts --clipboard-fixture $PWD/marketing/demo-world/clipboard-image.json --floating"
    "clipboard-save-to-post 380x840 --tab clipboard --scope crumb-notes.blog --show-posts --clipboard-fixture $PWD/marketing/demo-world/clipboard-save-to-post.json --floating"
    "clipboard-qa   380x700 --tab clipboard --clipboard-fixture $PWD/marketing/demo-world/clipboard-qa.json --floating"
    "triage-copy    380x520 --tab clipboard --clipboard-fixture $PWD/marketing/demo-world/clipboard-triage.json --floating"
    "triage-decided 380x440 --tab clipboard --clipboard-fixture $PWD/marketing/demo-world/clipboard-triage-decided.json --floating"
    "triage-file    380x800 --tab tasks --scope starter-timer --keep-done --scrolled --floating"
  )
  WORLD_ARGS=(--help-shots)
  HOME_ARGS=(--home "$(dirname "$WORLD")")
  mkdir -p "$(dirname "$WORLD")"
fi

mkdir -p "$OUT"

# Every shot draws licensed, with no Demo badge or demo card: the licence library's test key
# pair (--test-keys) and its personal test key, from the vectors the signer shares.
KEY=$(python3 -c 'import json,sys; print(next(c["input"] for c in json.load(open(sys.argv[1]))["cases"] if c["name"] == "personal"))' \
  Tests/SpaceCommandLicenceTests/vectors.json)
LICENCE_ARGS=(--test-keys --licence "$KEY")

for shot in "${SHOTS[@]}"; do
  read -r name size launch <<<"$shot"
  if (( ${#ONLY[@]} )) && [[ " ${ONLY[*]} " != *" $name "* ]]; then continue; fi
  # Scope names are written with _ for a space, so each shot stays one line.
  read -ra launch <<<"$launch"
  launch=("${launch[@]//_/ }")
  for theme in light dark; do
    # Built after the app, so "today" is as fresh as it can be, and afresh for every shot,
    # since --finish-focus writes its tick to the world.
    tools/demo-world.sh ${WORLD_ARGS[@]+"${WORLD_ARGS[@]}"} "$WORLD" >/dev/null
    store=$(mktemp -d)
    png="$PWD/$OUT/$name-$theme.png"
    # Run directly, never through open: a --snapshot run is never the
    # active app, so the shots never take focus (T144).
    "$APP" --store "$store/index.sqlite" --reset-all --grant "$WORLD" --panel-size "$size" \
      ${HOME_ARGS[@]+"${HOME_ARGS[@]}"} "${LICENCE_ARGS[@]}" "--$theme" "${launch[@]}" --snapshot "$png" 2>/dev/null
    rm -rf "$store"
    echo "Wrote $OUT/$name-$theme.png"
  done
done
