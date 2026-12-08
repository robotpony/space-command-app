# Code and security review

The plan for Phase 21's first item, "Code review and security review of the whole app", planned 2026-11-11 at 0.163.5, not started yet. It covers about 60,000 lines of our own code: the app (30k), Core (9.5k), Index (7.7k), the licence library and `sc-licence` (0.6k), the signer (0.4k PHP), the three integrations (8.5k TypeScript and Python), and `tools/` (3k shell).

**Version 1 scope (the user, 2026-12-08).** Version 1 is free, with licensing off in the app and the signer offline, so rows e (Licensing) and f (Signer), the licence link in c, and the signups and keys among the assets and inputs move to version 2's review. The licence code still ships, switched off: check that it can't be turned on outside Debug. Phase 21 also holds accessibility, moved from Phase 20; it isn't part of this plan.

## Summary

The work runs in seven steps. Security goes before general code review, and the riskiest surfaces go first: anything that writes the user's files, launches a process, or accepts input from outside the app. Findings go into `BUGS.md` with a severity, the coder fixes them, and each fix gets a second look. The review signs off only after the last code change before the beta. Anything that changes after an area's review gets a short re-check of the diff.

## Steps

1. Baseline: freeze a commit to review, run every test suite, list the dependencies.
2. Threat model: one page on what we protect, from whom, and where input comes in.
3. Security review, surface by surface (below), in order of risk.
4. Code review, module by module (below).
5. Inference audit: every inference visible and overridable, nothing written without the user's say (Phase 21's second item).
6. Triage and fix: findings to `BUGS.md`, fixes by the coder, each one re-checked.
7. Sign-off: a short report here, with what was checked, what was found, what was accepted, and what wasn't covered.

## 1. Baseline

- Tag the reviewed commit (`review-base-<date>`, dated the day the review starts) so every finding cites a version (the user, 2026-11-13, question 187).
- `swift test`, both Xcode schemes, and the integrations' own test runs MUST pass first. A failing suite gets fixed before the review starts.
- Dependencies: GRDB 7.11.1 and Sparkle 2.9.6 (Swift), plus the npm trees in `integrations/vscode` and `integrations/shared`. Check each against known advisories (`npm audit`, the GitHub advisory database for the Swift packages).
- Secrets scan of the whole git history (gitleaks or similar, run locally): keys, tokens, `tools/config.toml`, `signer` secrets.

## 2. Threat model

Assets, roughly in order of harm if lost:

- The user's files under granted roots: corrupted or lost writes, or writes outside a root.
- Clipboard contents: passwords and private text kept on disk or shown where they shouldn't be.
- The signing keys: the licence private key and Sparkle's EdDSA key (both in the login Keychain), and the signer's `secrets.php` and admin token.
- Beta signups on keys.space-command.ca: names and emails.

Where untrusted input comes in:

- File contents in granted roots, including repos the user cloned from strangers (Markdown, front matter, `hugo.toml`, `.spacecommand.toml`, symlinks).
- `spacecommand://` links (reveal, licence), which any web page or app can open.
- The clipboard, HTML and images included.
- Licence keys pasted by the user.
- HTTP requests to the signer.
- The update feed.
- For the integrations: vault and workspace contents, and Claude Code transcripts and project folders.

## 3. Security review

Each surface gets a checklist pass, a read of the code, and a hostile-input test where it's cheap (a crafted fixture folder, a crafted link).

| # | Surface | Main code | What to check |
|---|---|---|---|
| a | Writes to user files | `Sources/SpaceCommandIndex/Writer`, `Sources/SpaceCommandCore/Mutations`, `App/Sources/NewPost.swift`, Save to Post | Paths built from titles, slugs or config can't escape the root (`..`, absolute paths, symlinks); writes are verified and atomic; the undo journal can't be pointed elsewhere; behaviour on a file changed mid-write |
| b | Launching processes | `App/Sources/Preview.swift`, `Opener.swift`, `NewPost.swift` | Arguments never pass through a shell with file-derived text; the login-shell lookup (`-l -i -c`) can't be steered by a repo; servers bind to `127.0.0.1`; a site's own config can't run commands we didn't intend (Hugo, Jekyll, Hexo, Eleventy, Astro run project code by design, so the question is whether the user knows that) |
| c | URL scheme | `App/Sources/SpaceCommandApp.swift` and its handlers | A link from a web page can't write, run, or open an arbitrary file; parameters are validated; the licence link only fills a field the user confirms |
| d | Clipboard | `App/Sources/ClipboardTools.swift` and the Clipboard tab | Concealed and transient copies are never read (already handled; confirm every read path goes through that check); where copies, images and files are stored, their file permissions, and how long they're kept; HTML is never rendered with scripts or remote loads |
| e | Licensing | `Sources/SpaceCommandLicence`, `App/Sources/Licensing.swift` | Signature check on every field; tampered, wrong-product and future-version keys fail; `--test-keys`, `--beta`, `--alpha`, `--licence` and every other Debug flag are compiled out of Release (113 `#if DEBUG` blocks to confirm); the buy page (Phase 21's third item, once it exists) |
| f | Signer | `signer/lib/app.php`, `signer/public/` | Admin token compared in constant time; prepared statements only; signup rate limits; email header injection; secrets and the database outside the web root; `.htaccess` denies everything but `index.php`; what's logged |
| g | Updates and distribution | `App/Sparkle-Info.plist`, entitlements, `tools/release.sh` | HTTPS feed with EdDSA signatures; hardened runtime; no `get-task-allow` or stray entitlements in Release; the Store build's entitlements are the minimum; privacy manifest matches what the app reads |
| h | Integrations | `integrations/vscode/src`, `integrations/obsidian/src`, `integrations/shared/src`, `integrations/claude-code/scripts` | VS Code webviews have a strict CSP and escape file text; no command built from file text; the Claude Code hooks (`sc`, `copy-questions.py`) run on every prompt, so they MUST stay read-only, quick and safe with odd paths |
| i | Local data and logs | `Sources/SpaceCommandIndex` (GRDB), `writes.jsonl`, `hooks.jsonl`, `questions.jsonl` (the usage log and `usage.json` went in 0.169.2, the copy log in 0.171.7) | Every SQL statement parameterized; data files readable only by the user; logs don't print file contents or clipboard text without `privacy: .private`; the usage log's removal (Phase 20) |
| j | Site and tools | `tools/deploy.sh`, `signer/deploy.sh`, the teaser | No secrets committed; scripts quote paths; the site loads no third-party scripts beyond what the privacy page says |

## 4. Code review

Ordered by what a bug costs the user. Data loss first, then wrong answers, then polish.

1. Core mutations and the Writer: every edit kind (tick, tag, add, squash, triage) against odd input (CRLF, no trailing newline, tabs, front matter, very long lines, non-UTF-8).
2. Index: FSEvents replay, the scanner, stale bookmarks, moved and deleted roots, a root on a removable volume.
3. Parsers: tag rules against `CLAUDE.md` › Tag system, code-block safety, the blog formats.
4. The app, tab by tab (Today, Tasks, Posts, Clipboard, Settings, the panel itself): Swift 6 concurrency (`@unchecked Sendable`, main-actor hops), force unwraps and `try!`, error paths the user never sees, Debug-only code that leaks into Release.
5. Licence library and `sc-licence`.
6. The integrations, each against its own `CLAUDE.md`.

Simplification and dead code are noted but not fixed during the review, unless they hide a bug.

## How the work is done

- Each surface or module is reviewed on its own, with the code read in full, not sampled. `/code-review high` on a path is a fair first pass for a module; the security surfaces get a read with the checklist above.
- The surfaces in step 3 are independent, so they can run in parallel as separate reviewers if Bruce wants speed over cost. Run one at a time, the review is roughly a week of sessions.
- A finding records: the surface, file and line, what goes wrong and how to trigger it, a severity, and a suggested fix.
- Severity: Critical (data loss, code run from outside, a key leaked), High (a write outside the user's say, a private copy kept or shown), Medium (a wrong result the user could act on), Low (everything else).
- Critical and High MUST be fixed before the beta. Medium SHOULD be. Low goes to `BUGS.md` and waits.

## Open questions

- Timing: `PLAN.md` puts the review at step 7, after the beta. Starting now finds problems earlier, at the cost of re-checking code the playtest changes. The proposal: review now, re-check diffs before sign-off.
- Whether an outside reviewer looks at the signer and licensing before selling opens (Phase 22).
- Whether the Hugo-and-friends risk in 3b (opening a stranger's repo and pressing ▶ runs its code) needs a line in the help or a first-run note.
