#!/usr/bin/env bash
# Build a beta of Space Command and publish it to Sparkle's beta channel.
#
#   tools/release.sh            build, notarize, staple, zip, sign into the appcast, upload, tag
#   tools/release.sh dry-run    build, sign and zip, write the appcast locally; nothing notarized or uploaded
#   … --site-zips               the zips to space-command.ca/releases/ as before, not GitHub Releases
#
# The zip and its checksum go on a GitHub Release (robotpony/space-command-app),
# for the beta-<version> tag, marked pre-release, with the release notes as its
# description; the feed's new item and release.toml point there. The feed
# itself stays at space-command.ca/appcast.xml (docs/design/releases.md). This
# needs `gh` signed in with rights to publish releases; it's checked before the
# build. --site-zips keeps the old path until the first GitHub release is
# tested, so a bad download redirect isn't a dead end.
#
# A release builds from a clean worktree of HEAD, so it ships only committed
# files, and refuses when HEAD isn't pushed. The build is a clean Release
# build of the SpaceCommand scheme, signed with Developer ID, stamped as a
# beta (SC_BETA, SC_BUILD_DATE), with the commit count as its build number,
# since Sparkle compares those. A beta never expires and needs no key; the
# stamp only puts it on Sparkle's beta channel.
# After the build, Sparkle's nested helpers, the framework and the app are
# re-signed inside out with Developer ID and a secure timestamp, and verify
# checks each one; a notarization that isn't Accepted prints its log and stops.
#
# Notarizing uses the "space-command" notarytool keychain profile; the appcast
# is signed with the "space-command" EdDSA key in the login Keychain, by the
# Sparkle tools of this build (so they match project.yml's Sparkle). The zip
# goes to GitHub Releases (or releases/ on the site) and the appcast to appcast.xml, as an item on
# the beta channel (sparkle:channel="beta"), beside the feed's other items.
#
# Beside the zip goes Space-Command-<version>.zip.sha256 ("<hash>  <name>",
# as the plugin zips have). A release then writes site/data/release.toml
# (version, channel, url, size, sha256, date), which the home page's download
# button reads, and commits and pushes it; the site shows it at its next
# deploy. The release notes are every CHANGELOG.md entry since the feed's
# newest version (the top entry when there's no feed).
#
# Reads [deploy] host / remote_path from tools/config.toml (gitignored).
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$PWD"

MODE="release"
ZIPS="github"
for arg in "$@"; do
  case "$arg" in
    release|dry-run) MODE="$arg" ;;
    --site-zips) ZIPS="site" ;;
    *) sed -n '4,6p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
  esac
done

SITE_URL="https://space-command.ca"
REPO="robotpony/space-command-app"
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

# Removes a lock whose run has gone. Two runs can both find it stale, so the
# takeover is itself guarded (mkdir is atomic) and re-reads the pid inside,
# as deploy.sh's is. A guard older than a minute was left by a run that died.
take_over() {
  local stale="$1" guard="$LOCK.takeover"
  if [[ -n "$(find "$guard" -maxdepth 0 -mmin +1 2>/dev/null)" ]]; then rmdir "$guard" 2>/dev/null || true; fi
  mkdir "$guard" 2>/dev/null || return 0
  if [[ "$(cat "$LOCK/pid" 2>/dev/null || true)" == "$stale" ]]; then rm -rf "$LOCK"; fi
  rmdir "$guard"
}

# One release at a time. A lock whose run has gone is taken over.
lock() {
  mkdir -p .build
  local pid
  until mkdir "$LOCK" 2>/dev/null; do
    pid="$(cat "$LOCK/pid" 2>/dev/null || true)"
    if [[ -n "$pid" ]] && ! kill -0 "$pid" 2>/dev/null; then take_over "$pid"; continue; fi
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
  # Read once: the build number, the worktree and the tag all name this
  # commit, even if another session commits while the release runs.
  REV=$(git rev-parse HEAD)
  git worktree add -q --detach "$WORKTREE" "$REV"
  MADE_WORKTREE=1
  echo "== Building from a clean worktree of HEAD (${REV:0:8})"
}

# The version of the commit being built, from the worktree, before check_gh
# needs it and build uses it.
read_version() {
  VERSION=$(sed -n 's/^ *MARKETING_VERSION: "\(.*\)"/\1/p' "$WORKTREE/project.yml")
  local core
  core=$(sed -n 's/^ *public static let version = "\(.*\)"/\1/p' "$WORKTREE/Sources/SpaceCommandCore/SpaceCommandCore.swift")
  if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "error: project.yml's MARKETING_VERSION ('$VERSION') isn't major.minor.patch." >&2
    exit 1
  fi
  if [[ "$core" != "$VERSION" ]]; then
    echo "error: SpaceCommandCore.version ($core) doesn't match MARKETING_VERSION ($VERSION)." >&2
    exit 1
  fi
}

build() {
  BUILD=$(git rev-list --count "$REV")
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
  # By the hash of the very certificate Xcode signed the app with: two
  # certificates with one name (a renewal) make the name ambiguous.
  local hash certs="$OUT/certs"
  rm -rf "$certs" && mkdir -p "$certs"
  codesign -d --extract-certificates="$certs/cert" "$APP" 2>/dev/null
  hash=$(openssl x509 -inform DER -in "$certs/cert0" -noout -fingerprint -sha1 2>/dev/null | sed 's/.*=//; s/://g')
  rm -rf "$certs"
  if [[ -z "$hash" ]] || ! security find-identity -v -p codesigning | grep -q " $hash "; then
    echo "error: the certificate the app was signed with ($identity, ${hash:-unread}) isn't a valid identity in the keychain." >&2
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
  if ! result=$(xcrun notarytool submit "$zip" --keychain-profile space-command --wait --output-format json 2>&1); then
    rm -f "$zip"
    echo "error: notarytool couldn't submit it:" >&2
    echo "$result" >&2
    exit 1
  fi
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

# The zip and its checksum, its release notes, and the feed with the new
# item on the beta channel, all in $ARCHIVES.
appcast() {
  echo "== Appcast"
  rm -rf "$ARCHIVES"
  mkdir -p "$ARCHIVES"
  local name="Space-Command-$VERSION" code
  ditto -c -k --keepParent "$APP" "$ARCHIVES/$name.zip"
  (cd "$ARCHIVES" && shasum -a 256 "$name.zip" > "$name.zip.sha256")
  # The live feed, so its other items stay. Only a 404 starts a new one: a
  # network or server error would otherwise replace the feed with one item.
  code=$(curl -sS -o "$ARCHIVES/appcast.xml" -w '%{http_code}' "$FEED_URL") || code="none"
  if [[ "$code" == "200" ]]; then
    echo "Adding to the live feed ($(grep -c '<item>' "$ARCHIVES/appcast.xml") items)."
  elif [[ "$code" == "404" ]]; then
    rm -f "$ARCHIVES/appcast.xml"
    echo "No live feed at $FEED_URL; starting one."
  else
    echo "error: couldn't read the live feed at $FEED_URL (HTTP $code); not replacing it." >&2
    exit 1
  fi
  notes > "$ARCHIVES/$name.md"
  "$DERIVED/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_appcast" \
    --account space-command --channel "$CHANNEL" \
    --download-url-prefix "$(zip_prefix)" --embed-release-notes \
    --maximum-deltas 0 --maximum-versions 0 "$ARCHIVES"
  grep -q "sparkle:channel>$CHANNEL<" "$ARCHIVES/appcast.xml" || { echo "error: the new item isn't on the $CHANNEL channel" >&2; exit 1; }
  grep -q "url=\"$(zip_prefix)$name.zip\"" "$ARCHIVES/appcast.xml" || { echo "error: the new item doesn't point at $(zip_prefix)$name.zip" >&2; exit 1; }
  echo "Wrote $ARCHIVES/appcast.xml and $name.zip"
}

# Where the zip is downloaded from: the GitHub Release for this version's
# tag, or the site's releases/ folder with --site-zips.
zip_prefix() {
  if [[ "$ZIPS" == "github" ]]; then
    echo "https://github.com/$REPO/releases/download/beta-$VERSION/"
  else
    echo "$SITE_URL/releases/"
  fi
}

# Once read_version has the version, before building: `gh` signed in, with rights to
# publish on the repo, and no release for this tag yet.
check_gh() {
  [[ "$ZIPS" == "github" && "$MODE" == "release" ]] || return 0
  command -v gh >/dev/null || { echo "error: gh isn't installed (brew install gh), or use --site-zips" >&2; exit 1; }
  gh auth status -h github.com >/dev/null 2>&1 || { echo "error: gh isn't signed in to github.com: run gh auth login" >&2; exit 1; }
  [[ "$(gh api "repos/$REPO" --jq .permissions.push 2>/dev/null)" == "true" ]] \
    || { echo "error: the gh account can't publish releases on $REPO" >&2; exit 1; }
  if gh release view "beta-$VERSION" -R "$REPO" >/dev/null 2>&1; then
    echo "error: a GitHub release for beta-$VERSION already exists; bump the version, or delete it on GitHub first" >&2
    exit 1
  fi
}

# CHANGELOG.md's entries newer than the feed's newest version, so a build
# whose own entry is older (a version with nothing a user would notice)
# still carries everything since the last release; the top entry when
# there's no feed, or the feed already has the newest entry.
notes() {
  local last=""
  if [[ -f "$ARCHIVES/appcast.xml" ]]; then
    last=$(sed -n 's/.*<sparkle:shortVersionString>\(.*\)<\/sparkle:shortVersionString>.*/\1/p' "$ARCHIVES/appcast.xml" \
      | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)
  fi
  awk -v last="$last" '
    # 1 when version a is newer than b (major.minor.patch).
    function newer(a, b,   x, y, i) {
      split(a, x, "."); split(b, y, ".")
      for (i = 1; i <= 3; i++) { if (x[i] + 0 != y[i] + 0) return x[i] + 0 > y[i] + 0 }
      return 0
    }
    /^## [0-9]/ {
      count++
      # The first entry always; then only those newer than the feed.
      if (count > 1 && (last == "" || !newer($2, last))) exit
      entries[count] = $0; next
    }
    count >= 1 { body[count] = body[count] $0 "\n" }
    END {
      for (i = 1; i <= count && entries[i] != ""; i++) {
        if (i > 1 || (count > 1 && entries[2] != "")) printf "%s\n", entries[i]
        printf "%s", body[i]
      }
    }
  ' "$WORKTREE/CHANGELOG.md"
}

# The site's download button: site/data/release.toml, as the website dev
# laid it out, committed and pushed on its own.
release_data() {
  local name="Space-Command-$VERSION" file="$ROOT/site/data/release.toml" size sum
  # A dry run leaves the site's copy alone.
  [[ "$MODE" == "release" ]] || file="$ARCHIVES/release.toml"
  size=$(stat -f %z "$ARCHIVES/$name.zip")
  sum=$(awk '{print $1}' "$ARCHIVES/$name.zip.sha256")
  cat > "$file" <<TOML
# The latest release, for the home page's download button, meta line and checksum.
# Written by tools/release.sh at each release.
version = "$VERSION"
channel = "$CHANNEL"
url = "$(zip_prefix)$name.zip"
size = $size   # bytes
sha256 = "$sum"
date = $(date +%F)
TOML
  if [[ "$MODE" == "release" ]]; then
    git -C "$ROOT" commit -q site/data/release.toml -m "Site: release.toml for $VERSION (tools/release.sh)" \
      && git -C "$ROOT" push -q origin HEAD \
      && echo "Committed and pushed site/data/release.toml; the site shows $VERSION at its next deploy." \
      || echo "warning: wrote site/data/release.toml, but couldn't commit or push it; do that by hand." >&2
  else
    echo "Wrote $file (dry run: the site's own is left alone)."
  fi
}

# The zip first, then the feed that points at it. Never --delete: the site's
# own files are deploy.sh's, and it leaves these two alone.
upload() {
  read_target
  local flags=(-avz) name="Space-Command-$VERSION"
  if [[ "$MODE" == "dry-run" ]]; then
    flags+=(--dry-run)
    echo "== Upload (dry run: nothing is sent)"
  else
    echo "== Upload to ${HOST}:${REMOTE_PATH}"
  fi
  if [[ "$ZIPS" == "github" ]]; then
    github_release
  else
    rsync "${flags[@]}" "$ARCHIVES/$name.zip" "$ARCHIVES/$name.zip.sha256" "${HOST}:${REMOTE_PATH}/releases/"
  fi
  rsync "${flags[@]}" "$ARCHIVES/appcast.xml" "${HOST}:${REMOTE_PATH}/appcast.xml"
}

# The GitHub Release: the tag pushed first (it names the release), then the
# zip and checksum as assets, the notes as its description with a link to the
# version's /changelog/ entry. The feed goes up only once the zip downloads
# from the address the feed gives, so no copy is offered an update it can't get.
github_release() {
  local name="Space-Command-$VERSION" notes="$ARCHIVES/github-notes.md" url code
  { cat "$ARCHIVES/$name.md"; printf '\n[Every change, on space-command.ca](%s/changelog/#%s)\n' "$SITE_URL" "${VERSION//./-}"; } > "$notes"
  local create=(gh release create "beta-$VERSION" "$ARCHIVES/$name.zip" "$ARCHIVES/$name.zip.sha256"
                -R "$REPO" --verify-tag --prerelease --title "Space Command $VERSION (beta)" --notes-file "$notes")
  if [[ "$MODE" == "dry-run" ]]; then
    echo "Would tag beta-$VERSION at $REV, push the tag, then run:"
    printf ' %q' "${create[@]}"; echo
    return
  fi
  tag
  "${create[@]}" >/dev/null
  echo "Published the GitHub release beta-$VERSION (pre-release)."
  url="$(zip_prefix)$name.zip"
  code=$(curl -sSL -o /dev/null -w '%{http_code}' "$url") || code="none"
  if [[ "$code" != "200" ]]; then
    echo "error: $url answered $code, so the feed wasn't updated. Check the release on GitHub, then rerun with --site-zips if it can't be fixed." >&2
    exit 1
  fi
}

tag() {
  local tag="beta-$VERSION"
  if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
    echo "Tag $tag already exists; left as it is."
    return
  fi
  git tag "$tag" "$REV"
  git push -q origin "refs/tags/$tag" && echo "Tagged $tag and pushed the tag." \
    || echo "warning: tagged $tag, but pushing it failed; run: git push origin refs/tags/$tag" >&2
}

lock
from_head
read_version
check_gh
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
release_data
if [[ "$MODE" == "release" ]]; then
  tag
  echo "Released Space Command $VERSION ($BUILD) to the $CHANNEL channel."
else
  echo "Dry run complete: $ARCHIVES holds what a release would upload (unnotarized)."
fi
