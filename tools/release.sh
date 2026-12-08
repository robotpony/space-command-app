#!/usr/bin/env bash
# Build a beta of Space Command and publish it to Sparkle's beta channel.
#
#   tools/release.sh            build, notarize, staple, zip, sign into the appcast, upload, tag
#   tools/release.sh dry-run    build, sign and zip, write the appcast locally; nothing notarized or uploaded
#
# A release builds from a clean worktree of HEAD, so it ships only committed
# files, and refuses when HEAD isn't pushed. The build is a clean Release
# build of the SpaceCommand scheme, signed with Developer ID, stamped as a
# beta (SC_BETA, SC_BUILD_DATE), with the commit count as its build number,
# since Sparkle compares those. Licensing is off in version 1 (Licensing.on),
# so a beta never expires and needs no key; the stamp only puts it on
# Sparkle's beta channel.
# After the build, Sparkle's nested helpers, the framework and the app are
# re-signed inside out with Developer ID and a secure timestamp, and verify
# checks each one; a notarization that isn't Accepted prints its log and stops.
#
# Notarizing uses the "space-command" notarytool keychain profile; the appcast
# is signed with the "space-command" EdDSA key in the login Keychain, by the
# Sparkle tools of this build (so they match project.yml's Sparkle). The zip
# goes to releases/ on the site and the appcast to appcast.xml, as an item on
# the beta channel (sparkle:channel="beta"), beside the feed's other items.
#
# Reads [deploy] host / remote_path from tools/config.toml (gitignored).
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$PWD"

MODE="${1:-release}"
case "$MODE" in
  release|dry-run) ;;
  *) sed -n '4,5p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac

SITE_URL="https://space-command.ca"
FEED_URL="$SITE_URL/appcast.xml"
CHANNEL="beta"
WORKTREE=".build/release-worktree"
OUT="$ROOT/.build/release"
DERIVED="$OUT/derived"
ARCHIVES="$OUT/archives"
CONFIG="tools/config.toml"
LOCK=".build/release.lock"

cleanup() {
  if [[ -n "${MADE_WORKTREE:-}" ]]; then git -C "$ROOT" worktree remove --force "$WORKTREE" 2>/dev/null || true; fi
  if [[ -n "${LOCKED:-}" ]]; then rm -rf "$ROOT/$LOCK"; fi
}

# One release at a time. A lock whose run has gone is taken over.
lock() {
  mkdir -p .build
  local pid
  until mkdir "$LOCK" 2>/dev/null; do
    pid="$(cat "$LOCK/pid" 2>/dev/null || true)"
    if [[ -n "$pid" ]] && ! kill -0 "$pid" 2>/dev/null; then rm -rf "$LOCK"; continue; fi
    echo "error: another release (pid ${pid:-starting}) is running." >&2
    exit 1
  done
  echo $$ > "$LOCK/pid"
  LOCKED=1
  trap cleanup EXIT
}

# The system python3 can be older than 3.11 and lack tomllib; prefer one
# that has it, and stop loudly when there's none.
find_python() {
  for candidate in python3.15 python3.14 python3.13 python3.12 python3.11 python3; do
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
    echo "error: $CONFIG not found; copy tools/config.toml.example and fill in [deploy]." >&2
    exit 1
  fi
  PYTHON=$(find_python) || exit 1
  read_field() {
    "$PYTHON" -c "
import tomllib
with open('$CONFIG', 'rb') as f:
    print(tomllib.load(f).get('deploy', {}).get('$1', ''))
"
  }
  HOST=$(read_field host) || { echo "error: couldn't read $CONFIG" >&2; exit 1; }
  REMOTE_PATH=$(read_field remote_path) || { echo "error: couldn't read $CONFIG" >&2; exit 1; }
  if [[ -z "$HOST" || -z "$REMOTE_PATH" ]]; then
    echo "error: [deploy] host and remote_path must both be set in $CONFIG" >&2
    exit 1
  fi
}

# A worktree of HEAD, once HEAD is on origin.
from_head() {
  git fetch -q origin
  if ! git branch -r --contains HEAD | grep -q .; then
    echo "error: HEAD ($(git rev-parse --short HEAD)) isn't pushed; push it before releasing." >&2
    exit 1
  fi
  git worktree remove --force "$WORKTREE" 2>/dev/null || rm -rf "$WORKTREE"
  git worktree prune
  git worktree add -q --detach "$WORKTREE" HEAD
  MADE_WORKTREE=1
  echo "== Building from a clean worktree of HEAD ($(git rev-parse --short HEAD))"
}

build() {
  VERSION=$(sed -n 's/^ *MARKETING_VERSION: "\(.*\)"/\1/p' "$WORKTREE/project.yml")
  BUILD=$(git rev-list --count HEAD)
  BUILT_ON=$(date +%F)
  echo "== Space Command $VERSION ($BUILD), beta built $BUILT_ON"
  (cd "$WORKTREE" && xcodegen generate --quiet)
  # Clean every time: an incremental build after a failed one can leave a
  # Sparkle.cstemp in the framework that breaks its seal (docs/architecture.md).
  rm -rf "$DERIVED"
  xcodebuild -project "$WORKTREE/SpaceCommand.xcodeproj" -scheme SpaceCommand -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath "$DERIVED" clean build -quiet \
    SC_BETA=YES SC_BUILD_DATE="$BUILT_ON" CURRENT_PROJECT_VERSION="$BUILD" 2>&1 | grep -v IDERunDestination || true
  APP="$DERIVED/Build/Products/Release/Space Command.app"
  if [[ ! -d "$APP" ]]; then
    echo "error: the build failed; run it again without -quiet to see why." >&2
    exit 1
  fi
}

# Sparkle's nested helpers, inside out: Xcode re-signs the embedded
# framework but leaves these with Sparkle's own signature, which
# notarization refuses (no Developer ID, no secure timestamp; 0.172.0's
# first real run). Each is the framework's Versions/B/ path.
SPARKLE_HELPERS=(XPCServices/Installer.xpc XPCServices/Downloader.xpc Autoupdate Updater.app)

# Re-signs Sparkle's helpers, the framework, then the app, with the app's
# own Developer ID Application identity, the hardened runtime and a secure
# timestamp, following Sparkle's "Sandboxing and code signing" docs.
# Downloader.xpc and the app keep their entitlements.
resign() {
  echo "== Re-signing Sparkle inside out"
  local identity sparkle="$APP/Contents/Frameworks/Sparkle.framework"
  identity=$(codesign -dvv "$APP" 2>&1 | sed -n 's/^Authority=\(Developer ID Application: .*\)$/\1/p' | head -1)
  if [[ -z "$identity" ]]; then
    echo "error: the app isn't signed with a Developer ID Application identity, so its helpers can't be." >&2
    exit 1
  fi
  # By its hash: two certificates with one name (a renewal) make the name
  # ambiguous to codesign.
  local hash
  hash=$(security find-identity -v -p codesigning | grep -F "\"$identity\"" | awk '{print $2}' | head -1)
  if [[ -z "$hash" ]]; then
    echo "error: $identity isn't in the keychain." >&2
    exit 1
  fi
  local helper flags
  for helper in "${SPARKLE_HELPERS[@]}"; do
    flags=(-f -s "$hash" -o runtime --timestamp)
    [[ "$helper" == XPCServices/Downloader.xpc ]] && flags+=(--preserve-metadata=entitlements)
    codesign "${flags[@]}" "$sparkle/Versions/B/$helper"
  done
  codesign -f -s "$hash" -o runtime --timestamp "$sparkle"
  codesign -f -s "$hash" -o runtime --timestamp --preserve-metadata=entitlements "$APP"
  echo "Signed with $identity"
}

verify() {
  echo "== Signature"
  codesign --verify --deep --strict --verbose=2 "$APP"
  codesign -dvv "$APP" 2>&1 | grep -E "^Authority=Developer ID|^TeamIdentifier" || { echo "error: not signed with Developer ID" >&2; exit 1; }
  # Every nested helper, the framework and the app: Developer ID and a
  # secure timestamp, or notarization refuses it.
  local sparkle="$APP/Contents/Frameworks/Sparkle.framework" part details
  for part in "${SPARKLE_HELPERS[@]/#/$sparkle/Versions/B/}" "$sparkle" "$APP"; do
    details=$(codesign -dvv "$part" 2>&1)
    if ! grep -q "^Authority=Developer ID Application" <<<"$details" || ! grep -q "^Timestamp=" <<<"$details"; then
      echo "error: ${part#"$APP/"} lacks a Developer ID signature or a secure timestamp" >&2
      exit 1
    fi
    echo "ok: $([[ "$part" == "$APP" ]] && basename "$APP" || echo "${part#"$APP/"}")"
  done
  if codesign -d --entitlements - "$APP" 2>&1 | grep -q get-task-allow; then
    echo "error: get-task-allow is set" >&2
    exit 1
  fi
  local plist="$APP/Contents/Info.plist"
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :SCBeta' "$plist")" == "YES" ]] || { echo "error: not stamped as a beta" >&2; exit 1; }
  echo "Beta built $(/usr/libexec/PlistBuddy -c 'Print :SCBuildDate' "$plist"), version $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist") ($(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$plist"))"
}

notarize() {
  echo "== Notarize (a minute or so)"
  local zip="$OUT/notarize.zip"
  rm -f "$zip"
  ditto -c -k --keepParent "$APP" "$zip"
  # submit --wait exits 0 on Invalid too, so the status decides.
  local result id status
  result=$(xcrun notarytool submit "$zip" --keychain-profile space-command --wait --output-format json)
  rm -f "$zip"
  id=$(plutil -extract id raw -o - - <<<"$result" 2>/dev/null || true)
  status=$(plutil -extract status raw -o - - <<<"$result" 2>/dev/null || true)
  echo "Submission ${id:-?}: ${status:-no status}"
  if [[ "$status" != "Accepted" ]]; then
    echo "error: notarization wasn't accepted. Its log:" >&2
    [[ -n "$id" ]] && xcrun notarytool log "$id" --keychain-profile space-command >&2
    [[ -z "$id" ]] && echo "$result" >&2
    exit 1
  fi
  echo "== Staple"
  xcrun stapler staple "$APP"
  xcrun stapler validate "$APP"
  spctl --assess --type execute --verbose=2 "$APP"
}

# The zip, its release notes (CHANGELOG.md's top entry), and the feed with
# the new item on the beta channel, all in $ARCHIVES.
appcast() {
  echo "== Appcast"
  rm -rf "$ARCHIVES"
  mkdir -p "$ARCHIVES"
  local name="Space-Command-$VERSION"
  ditto -c -k --keepParent "$APP" "$ARCHIVES/$name.zip"
  awk '/^## /{n++} n==1 && !/^## /' "$WORKTREE/CHANGELOG.md" > "$ARCHIVES/$name.md"
  # The live feed, so its other items stay; a first release starts one.
  if curl -fsS "$FEED_URL" -o "$ARCHIVES/appcast.xml" 2>/dev/null; then
    echo "Adding to the live feed ($(grep -c '<item>' "$ARCHIVES/appcast.xml") items)."
  else
    rm -f "$ARCHIVES/appcast.xml"
    echo "No live feed at $FEED_URL; starting one."
  fi
  "$DERIVED/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_appcast" \
    --account space-command --channel "$CHANNEL" \
    --download-url-prefix "$SITE_URL/releases/" --embed-release-notes \
    --maximum-deltas 0 --maximum-versions 0 "$ARCHIVES"
  grep -q "sparkle:channel>$CHANNEL<" "$ARCHIVES/appcast.xml" || { echo "error: the new item isn't on the $CHANNEL channel" >&2; exit 1; }
  echo "Wrote $ARCHIVES/appcast.xml and $name.zip"
}

# The zip first, then the feed that points at it. Never --delete: the site's
# own files are deploy.sh's, and it leaves these two alone.
upload() {
  read_target
  local flags=(-avz)
  if [[ "$MODE" == "dry-run" ]]; then
    flags+=(--dry-run)
    echo "== Upload (dry run: nothing is sent)"
  else
    echo "== Upload to ${HOST}:${REMOTE_PATH}"
  fi
  rsync "${flags[@]}" "$ARCHIVES/Space-Command-$VERSION.zip" "${HOST}:${REMOTE_PATH}/releases/"
  rsync "${flags[@]}" "$ARCHIVES/appcast.xml" "${HOST}:${REMOTE_PATH}/appcast.xml"
}

tag() {
  local tag="beta-$VERSION"
  if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
    echo "Tag $tag already exists; left as it is."
    return
  fi
  git tag "$tag"
  git push -q origin "refs/tags/$tag" && echo "Tagged $tag and pushed the tag." \
    || echo "warning: tagged $tag, but pushing it failed; run: git push origin refs/tags/$tag" >&2
}

lock
from_head
build
resign
verify
if [[ "$MODE" == "dry-run" ]]; then
  echo "== Notarize: skipped in a dry run"
else
  notarize
fi
appcast
upload
if [[ "$MODE" == "release" ]]; then
  tag
  echo "Released Space Command $VERSION ($BUILD) to the $CHANNEL channel."
else
  echo "Dry run complete: $ARCHIVES holds what a release would upload (unnotarized)."
fi
