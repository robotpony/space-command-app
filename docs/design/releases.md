# Releases

How a build gets from `tools/release.sh` to people's Macs. Part of the [design log](README.md).

## Downloads on GitHub Releases (the user, 2026-12-09; Phase 27, before the MCP)

The app's zips move from space-command.ca/releases/ to GitHub Releases on `robotpony/space-command-app`, which has been public since 2026-12-08. The update feed stays on space-command.ca. Specced by the website designer from `tools/release.sh`, at the user's request.

What it gains: download counts, less load on the host, and release notes on GitHub. What it costs: GitHub sits in the download path and sees each downloader's IP address, and every release needs a GitHub sign-in.

1. **Upload (coder).** `release.sh` puts the notarized zip and its `.sha256` on a GitHub Release for the `beta-<version>` tag it already makes, marked pre-release for betas, with `gh release create`. This replaces the rsync to `/releases/`. It needs `gh` signed in, with permission to publish releases, wherever the user runs releases.
2. **The update feed stays (coder).** `appcast.xml` stays at space-command.ca/appcast.xml, since `SUFeedURL` is built into every installed copy and moving it would strand them. Only new items' enclosure URLs change: `generate_appcast`'s `--download-url-prefix` becomes `https://github.com/robotpony/space-command-app/releases/download/beta-<version>/`. EdDSA signing is unchanged.
3. **Release notes (coder).** The GitHub release's description is the notes file `release.sh` already writes from `CHANGELOG.md` (every entry since the feed's newest item), through `--notes-file`. `CHANGELOG.md` stays the only source, and /changelog/ stays on the site, since it covers every version and the help links to its anchors. Each GitHub release may link to its /changelog/ entry.
4. **The site's download (coder).** `release.sh` writes the GitHub asset URL into `site/data/release.toml`'s `url`. The home page needs no change.
5. **Old links (website dev).** Existing `/releases/*.zip` URLs, older feed items among them, keep working: either the old zips stay on the host, or `.htaccess` redirects `/releases/` to GitHub.
6. **The privacy page (content; the commander signs off the wording).** Downloads and updates now come from GitHub, which sees the IP address: one sentence and a link to GitHub's privacy statement. The update check itself still goes to space-command.ca.

The plugin zips in `docs/help/downloads/` may move too; not required.

**Open, checked by the coder before building:**
- Is `gh` signed in, with release rights, where the user releases?
- Does Sparkle follow GitHub's redirect from the release URL to its storage host? One test with a throwaway feed.

**Checked (the coder, 2026-12-09).** `gh` passes: signed in as robotpony with the `repo` scope and admin rights on the repo. The redirect is very likely fine: GitHub answers with one HTTPS 302 to `release-assets.githubusercontent.com`, signed for about an hour, whose 200 names the file in `Content-Disposition`. Sparkle 2's downloader is a plain `NSURLSession` download task, which follows it and names the file from that header. Not yet run end to end, since only the user's keychain has the signing identity and EdDSA key: `spikes/sparkle/run.sh --redirect` (a0311018) serves an update GitHub's way and passes when it ends "on disk now: 0.0.2 (2)". `release.sh` is built meanwhile, behind the dry run, with the old upload kept behind a flag until the first GitHub release is tested.

**Built (7afe7374, 2026-12-09).** `release.sh` checks before building that `gh` is signed in with push rights and that no release exists for the tag; pushes the tag, then `gh release create --verify-tag --prerelease` with the zip, its `.sha256` and the feed's notes plus a link to the version's /changelog/ anchor; uploads the feed only once the zip's GitHub URL answers 200 through the redirect. `--site-zips` keeps the old upload; the dry run prints the tag and `gh` command. The user's order: the spike, `tools/release.sh dry-run`, then `tools/release.sh` (or `--site-zips` if the spike fails). The privacy page names GitHub for downloads and updates (item 6, written by the commander, since the page is a mock of its own and the launch waits on it).

**Proven (2026-12-12).** Bruce ran `spikes/sparkle/run.sh --redirect`: Sparkle fetched the feed, followed the redirect from the release URL to the asset host, installed 0.0.2 on quit, and the updated app's Developer ID signature checked out. The real releases 0.173.49 and 0.175.1 went out through GitHub with `tools/release.sh`. Phase 27 is done; `--site-zips` stays as the fallback.
