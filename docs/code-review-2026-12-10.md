# Code review, 2026-12-10

A whole-repo review after the repo went public on GitHub: standard Swift use, security, performance and tidiness. It covers the Swift package and app, the Obsidian, VS Code and Claude Code integrations, `tools/`, `.claude/` and `spikes/`.

## Summary

The code is in good shape for a public repo. Nothing is high severity for users, no secrets are committed, the writer is careful, and Swift 6 concurrency and Observation are used consistently. The findings worth acting on soon are:

1. **`tools/release.sh` fails on every default (GitHub) release** before it builds (CR-1).
2. Two parser bugs in Core, one of which damages a heading when a bug is reopened (CR-2, CR-3).
3. A handful of index and app issues: a lost quit-time event ID, main-thread image work, preview servers that outlive the app (CR-4 to CR-8).

Security findings are listed separately and kept out of this public file until they're fixed (see Security, below).

## Method

Seven read-only reviewers each took one area: security across the repo, `SpaceCommandCore`, `SpaceCommandIndex`, the eight largest app files, the other 39 app files with `project.yml` and the plists, the TypeScript integrations, and the scripts, plugin and spikes. Each checked its findings against the code. The Core reviewer timed the parser findings with a throwaway probe package outside the repo. I re-read the code behind every high and medium item below; the ones marked *plausible* weren't confirmed by running anything.

Nothing was built, launched or changed during the review.

## Security

Held back from this file while unfixed; Bruce has the list. None is high severity. One medium item concerns links in scanned Markdown; the rest are low or informational (hygiene for a public repo, a preview bind address to check, and checked-in Claude Code settings).

## Fix soon

| ID | Area | Finding | Where | Lane |
|---|---|---|---|---|
| CR-1 | tools | `check_gh` uses `$VERSION` before `build` sets it, so `set -u` stops every GitHub release right after the lock. `dry-run` and `--site-zips` return early, which hid it. Read the version from `HEAD:project.yml` before `check_gh`. | `tools/release.sh:319`, `:442`, `:149` | coder |
| CR-2 | Core | Status words match as substrings: "Unresolved", "not fixed", "Undone" read as closed, "Reopened" as open. Match whole words, and treat a leading "un" or "not" as negation. | `Parsers/TaskFileParsers.swift:23-28` | coder |
| CR-3 | Core | Reopen's `RESOLVED` regex is unanchored and case-insensitive, so reopening `## Issue: Unresolved crash` writes `## Issue: Un crash`. Remove only the trailing marker that complete appended. | `Mutations/Mutator.swift:146` | coder |
| CR-4 | Core | `InlineMarkdown.spans` is quadratic: each `h` copies the rest of the line to test for `http`, and each `[`, `` ` ``, `*` scans to the line's end. A 40 KB line took 10.8 s (Release). It runs on the main thread per row. Compare in place and precompute closers, as `TagExtractor` does. | `Text/InlineMarkdown.swift:76-151` | coder |
| CR-5 | Index | The event ID saved at quit is never written: `close` removes the root from `live` before `saveState`, which then returns early. Quiet roots replay days of history on launch. Save first, but skip when `needsWalk` holds the root. | `IndexService.swift:337-344`, `:454` | coder |
| CR-6 | Index | Saving a file's done items is quadratic, with a JSON encode per comparison (a 2,000-item changelog costs about 4 million encodes). Build a key-to-item map once. | `Store/Store.swift:478` | coder |
| CR-7 | App | Clipboard images (TIFF/HEIC up to 200 MB) are decoded, hashed, written and thumbnailed on the main actor. Move it to a detached task. | `ClipMedia.swift:175-233`, `Clipboard.swift:597` | coder |
| CR-8 | App | Quitting sends SIGTERM and schedules SIGKILL 2 s later, but the app exits first, so slow servers (`bundle exec`, node children) keep their ports. The next launch checks only the top pid. Run servers in their own process group and wait before replying to terminate. | `ServerProcesses.swift:25`, `:75-83`, `SpaceCommandApp.swift:504` | coder |
| CR-9 | Integrations | Clicking or typing into a box inside a fenced code block in VS Code or Obsidian flips it and writes the done tag, against the code-block rule. Skip fenced lines; add fence tests. | `shared/src/tags.ts:500`, `vscode/src/boxes.ts:29-50`, `obsidian/src/CheckboxSyncExtension.ts:29-55` | vscoder, obsidian helper |
| CR-10 | Integrations | The 2026-12-07 shared change (dated `#snooze`) shipped without a version bump in either integration, and the tests weren't run. Spent dated snoozes also unsnooze in the integrations, where the app refuses. Commit `78ad9af3`. | `shared/src/tags.ts:52-56`, `:562` | vscoder, obsidian helper; rule question to commander |

## Correctness, lower priority

- **CR-11, Index:** another app's rename-save between the Writer's check and its write is overwritten and can't be undone. Open once, read and write through one descriptor, compare inodes after. Microsecond window. `Writer.swift:238-245`, `FileIO.swift:20-31`.
- **CR-12, Index (plausible):** a root moved or unmounted while running stays stale until relaunch, since `retryUnavailable` skips roots still in `live`. `IndexService.swift:365-390`.
- **CR-13, Index:** undo of a removal recreates the file at 0644, losing mode, Finder tags and creation date; `fsync` without `F_FULLFSYNC` doesn't reach the drive. `Writer.swift:317`, `FileIO.swift:37`.
- **CR-14, Index:** `RootWatcher` passes itself to FSEvents unretained with an unlocked `stream`; it's safe only because callers always `stop()` first. Retain through the context, or use a `Mutex`. `Watcher.swift:10-82`.
- **CR-15, Core:** a Settings image rule with `..` places images outside the site folder; learned rules already refuse it. `Clipboard/PostImages.swift:134-177`.
- **CR-16, Core:** `Mutator` calls `Date()` through `Item.isSnoozed`, so a dated snooze test can flip at midnight. Pass `now` and the calendar in. `Model/Item.swift:144`.
- **CR-17, App:** four files honour `--store` in Release (the index ignores it there), so writes and answers go to a path the plugin doesn't read. One `#if DEBUG` helper. `AnswerDrops.swift:11`, `WriteLog.swift:17`, `FocusFileWriter.swift:14`, `QuestionLog.swift:29`.
- **CR-18, App:** Launch at login is read only at init, so a change in System Settings, or `.requiresApproval`, shows wrongly until relaunch. `Preferences.swift:385`.
- **CR-19, App:** Tasks' list body writes UserDefaults, schedules timers and mutates arrival state while rendering. Move change detection to the snapshot refresh. `Tasks.swift:415-466`, `:644-680`.
- **CR-20, App:** controls built on `ClickTarget` (the ⋮ menu, scope title, clipboard chips) have no accessibility action, so VoiceOver can't press them; `Chip` always announces "selected". `PanelView.swift:1004-1017`, `:1253`, `Clipboard.swift:2501`.
- **CR-21, Obsidian:** Team note vault listeners aren't registered with the plugin, so they pile up across disable and enable. `TeamManager.ts:106-122`.
- **CR-22, tools:** `vscode-update.sh` doesn't remove a ShipIt cache it created when none existed before. `tools/vscode-update.sh:72-119`.
- **CR-23, Claude Code plugin:** `sc` re-raises unexpected errors, so one malformed timestamp fails every SessionStart; bare `python3` can pop the Command Line Tools dialog on each hook. `scripts/sc:101-102`, `:223-225`, `hooks/hooks.json`.
- **CR-24, repo:** `.claude/settings.json` runs hooks by relative path, so after a `cd` one resolves to the Obsidian copy and the other errors on every call. Use `"$CLAUDE_PROJECT_DIR"`.

## Performance

| ID | Finding | Where |
|---|---|---|
| CR-25 | Tasks rebuilds its whole list on every body pass without search (arrow keys, folds); only search is cached. Key the built list by request and snapshot. | `App/Sources/Tasks.swift:327-467`, `:3062` |
| CR-26 | Every FSEvents batch re-derives every project in the root and rewrites their rows, twice for the app's own writes. Refresh only when markers or git change. | `IndexService.swift:377`, `:486-519` |
| CR-27 | `snapshot()` decodes every item, encodes anchor keys and matches items to projects (items × projects) on each change, on the actor. | `IndexService.swift:764-1083` |
| CR-28 | Tags are extracted 4–5 times per candidate line, and lines without `#` take the slow path. A `#` guard in `tags(in:)` is the cheap win. | `Tags/TagExtractor.swift:15`, `Model/ItemText.swift` |
| CR-29 | Main-thread file I/O in views and menus: project info lists its folder three times per render, Integrations lists extension folders per render, Welcome reads plugin JSON per vault, Opener walks to `/`, `PreviewLog` opens its file per line. | `Projects.swift:600-759`, `Settings.swift:456`, `Welcome.swift:432`, `Opener.swift:49-58`, `Preview.swift:579` |
| CR-30 | Formatters and regexes built per call: `FriendlyDate` per row, `LinePattern.regex` with `try!` per access, `appTags` a computed `static var`, `NSRegularExpression` per call. | `Text/FriendlyDate.swift:97`, `Parsers/LinePattern.swift:29-32`, `Clipboard/ClipTransform.swift:243` |
| CR-31 | Path deletes use `substr(...)`, which can't use the index; runs on 5 tables per vanished temp file. | `Store/Store.swift:370` |
| CR-32 | The undo journal keeps full before and after bytes for 200 changes with no size cap. | `Journal.swift`, `Writer.swift:222-227` |
| CR-33 | VS Code and Obsidian reparse the whole document on every keystroke and cursor move, with no debounce. Obsidian title links re-queue the whole vault on any title change and patch core prototypes. | `vscode/src/Decorations.ts:82`, `ItemContext.ts:24`, `obsidian/src/HugoTitleLinks.ts:323-418` |

## Tidiness

### Large files

`Tasks.swift` (6,121 lines), `Settings.swift`, `Clipboard.swift` and `Posts.swift` already have clean `// MARK:` seams. Keep each `@Observable` controller's stored state in one file and move behaviour into extensions; give each large view its own file. The Tasks split proposed: `TasksController+ListBuild`, `+Rounds`, `+Focus`, `+Keys`, `+Adding`, then `TasksView`, `TaskGroupLines`, `TaskRow`, `FocusCard`, `NewTask`, `PlanSection`, `FocusMenus`. Settings splits one file per pane. In the index, `TaskList.build` (about 450 lines) and `IndexService.snapshot` (about 320) would read better with site discovery in its own type.

### Duplication

- `RefusalLine` (Tasks) and `PostRefusal` (Posts) are one view with two controllers.
- Clipboard repeats "write, mark own change, flash for 1.2 s" six times.
- Two login-shell lookups (`Opener.findTools`, `Preview.lookForHugo`) pick the shell differently and only one honours `--login-shell`.
- `release.sh` and `deploy.sh` share lock, worktree and Python lookup code that has drifted (different Python versions tried, the broad-path guard only in deploy). A sourced `tools/lib.sh`.
- The integrations copy the tag vocabulary, box regex and Quick Add instead of importing them from `shared/`, and the copies have drifted.
- `newTasksName` and `referencesName` sanitize identically; the sandbox check is in two files.

### Dead code and stale comments

- Dead: `TextLines.move` (test-only, with a crashing precondition), `Batch.ownPaths` and the `OwnEvent` handling, `RootWatcher.flush`, `TasksController.opensOnePhase`.
- Doc comments on the wrong declaration: `Tasks.swift:4200`, `Preferences.swift:170-176` and `:403-408`, `SpaceCommandApp.swift:420-480`.
- Stale: `project.yml:1-6` and `CLAUDE.md` still say to keep the Store build for the App Store; `Sparkle-Info.plist`'s Phase 19 note; CLAUDE.md's `deploy.sh` paragraph (teaser staging is gone, `tools/site-v2-sync.py` isn't listed); `obsidian/main.ts:253-262`.
- Old repo name `warped-space-command` in `vscode/package.json:11`, `obsidian/CLAUDE.md:3` and its version hook; `integrations/README.md:7` still calls the repo private.

### Swift idiom

- `SpaceCommandCore`'s public surface includes about ten types only the tests use (`CheckboxListParser`, `PlanParser`, `Locator`, `Shell` and others). Tests already use `@testable import`, so these can be `internal`.
- `SearchMemo` and `SnapshotCache` use `NSLock` with `@unchecked Sendable`; `Mutex` (as `ScanProgress` uses) drops the `@unchecked`.
- Force unwraps that a new case would break: `shown.group(groupID)!` (`Tasks.swift:4233`), `symbols[show]!` (`PanelView.swift:1605`).
- Settings wraps every pane in `AnyView`; a `@ViewBuilder` switch keeps identity.
- Focus set with `DispatchQueue.main.async` in `onAppear` (`Clipboard.swift:2154`, `:2312`); `.defaultFocus` is the macOS 26 form.
- UserDefaults keys mix bare names and prefixes (`quietMode`, `clipboard.`, `panel.`, `today.`).
- Obsidian's `tsconfig.json` isn't `strict` (VS Code and shared are); `as any` in `MoveTargetModal.ts` and `utils.ts`.

### Repo hygiene

- `obsidian/main.js` is a committed build output that is now older than its source. Untrack it.
- `docs/help/downloads/` keeps superseded zips, one without a `.sha256`; `docs/help/claude-code.md:15` links the older plugin zip.
- The plugin's `plugin.json` says `"license": "UNLICENSED"`; everything else, including its own `LICENSE`, says MIT.
- `obsidian` is pinned to `latest`, lockfiles are gitignored in `obsidian/` and `shared/`, and `vscode/package-lock.json` still records 0.6.0.
- `spikes/sandbox-app` is obsolete; others cite `ARCHITECTURE.md` and a private rules file.
- No CI and no `SECURITY.md`. A `swift test` workflow on a macOS runner and a contact line would round out the public repo.

## Test gaps

- Status words that only contain a closed word (CR-2, CR-3).
- Long lines through `InlineMarkdown` and `TagExtractor`, with a time bound (CR-4).
- The quit-time event ID, a failed batch leading to a walk, a `needsFullScan` batch, a root moved while running (CR-5, CR-12).
- Journal pruning keeps pending and interrupted entries.
- The rename-between-check-and-write race (CR-11).
- `..` in an image rule (CR-15).
- Boxes inside fences in both integrations (CR-9).

## What's done well

- The Writer: journal committed before any byte is written, `O_NOFOLLOW`, path validation, a refusal when text won't re-encode to the same bytes, crash recovery, undo of only our own lines. 45 writer tests cover crashes, CRLF, BOM, UTF-16 and conflicts.
- `TextLines` keeps each line's own ending, the BOM and a missing final newline. `Locator` never trusts line numbers. `MarkdownDocument` parsed 200,000 lines in 0.27 s.
- Event IDs are tied to the device UUID and taken before a walk; security-scoped access is balanced on every path; migrations are append-only.
- `@Observable` and `@MainActor` throughout, with no `ObservableObject` left; `@ObservationIgnored` used deliberately; typed throws and `Result<_, Refusal>` instead of `try!` on input.
- Every `Process` gets an argument array; values from scanned sites are shell-quoted; the git reader parses `.git` itself rather than running `git`.
- Scripts use `set -euo pipefail`, quote paths, guard every destructive step, and build releases and deploys from a clean worktree of pushed HEAD.

## Fixed

| ID | What | Commit |
|---|---|---|
| Stop hook | Skips the copy when you copied during the turn (plugin 0.3.4) | 21189722 |
| Security | All four held-back findings fixed (app 0.173.14–0.173.15, Claude Code plugin 0.3.3, fixtures); details stay with Bruce | 77b5c5e5, d958c622, 3d8c20f7, 3bae046c, 2cf72d14 |
| CR-1 | `release.sh` reads the version before the GitHub check; the next beta is unblocked | ee219cc7 |
| CR-2, CR-3 | Status words match whole words with negation; Reopen removes only the trailing marker (0.173.17) | a35b7c84 |
| CR-4 | `InlineMarkdown` parses in linear time; 13 pathological 40 KB lines in 0.15 s (0.173.18) | b8d63cd1 |
| CR-5 | The event ID is saved at quit (0.173.19) | ab6fa047 |
| CR-6 | Done items saved through a map built once; 2,000 in 0.17 s, from 2.7 s (0.173.20) | e22db4d6 |
| CR-7 | Clipboard images are converted, hashed, saved and thumbnailed off the main thread (0.173.21; hand test T276) | e914e4c6 |
| CR-8 | Stopping a server signals its process group; quit waits for servers to stop; launch sweeps orphans (0.173.22; hand test T279) | 9b368278 |
| Security | Branches with the signup code deleted from GitHub; Bruce removed the key server and its files from the host. The code stays in main's history (no secret values), by choice | — |
| Repo hygiene | `SECURITY.md` added | this commit |
| CR-11, CR-13 | Edits read and write through one descriptor and check the inode; removals keep mode, dates and xattrs for undo; `F_FULLFSYNC` (0.173.23) | 0.173.23 |
| CR-12 | A root renamed or gone while watched is closed and retried at once (0.173.24) | 0.173.24 |
| CR-14 | The FSEvents stream retains its watcher; stop runs under a lock (0.173.25) | 0.173.25 |
| CR-15 | Image rules with `..` are passed over (0.173.26) | 0.173.26 |
| CR-16 | `Mutator` takes the time and calendar (0.173.27) | 0.173.27 |
| CR-17 | `--store` side files are Debug-only (0.173.28) | 0.173.28 |
| Found in T276 | SIGTERM hung the app instead of quitting, so `tools/debug.sh` always fell back to `kill -9` (0.173.29) | ca2d0db0 |
| CR-18 | Launch at login follows System Settings, with a note while macOS waits for approval (0.173.30; T280) | 96afc235 |
| CR-19, CR-25 | Tasks keeps its last six built lists and does its change bookkeeping only for a fresh build (0.173.31) | ae71512c |
| CR-20 | VoiceOver can press the overlay controls; chips announce "selected" only when on (0.173.32; T281) | 4c008f2a |
| CR-22 | `vscode-update.sh` removes a ShipIt cache it created, and refuses while an old backup remains | 0a94b347 |
| CR-28, CR-30, CR-31 | Lines without `#` skip tag parsing; regexes and formatters built once; folder deletes use the index (0.173.33) | 412a4ba5 |
| CR-32 | The undo journal also caps kept text at 64 MB; the newest change and changes waiting on the user always stay (0.173.33) | 412a4ba5 |
| CR-29 | Views read folders and small files at most every 2 s, not per draw (0.173.34) | 7f7ba91c |
| CR-26 | Projects are worked out again only when folders, markers, site configs or git change (0.173.35) | 92268daa |
| CR-27 | Snapshots reuse unchanged items and look up each file's project; 200 repos 115 ms to 81 ms (0.173.36) | 1e76f91c |
| Tidiness | Dead code, misplaced doc comments, force unwraps, `Mutex` caches, eleven Core types made internal (0.173.37) | 5eb37e6e |
| Decision 1 | Store build retired (0.173.38) | ebd62b8e |
| Repo hygiene | Plugin licence is MIT (plugin 0.3.5) | ed60b695 |
| Duplication | One refusal view for Tasks and Posts (0.173.39); Clipboard's copies share one flash helper (0.173.40); one login-shell lookup (0.173.41); `tools/lib.sh` shared by release and deploy | 1ea02258, 94c01c69, 810ad99c, 25faff0d |
| Large files | Tasks, Settings, Clipboard and Posts views split into their own files; snapshot site discovery is `SiteDiscovery` (0.173.42–0.173.47). TasksController's methods were split into extensions, then put back (0.173.48): the split made 78 private members internal, and Bruce kept the compiler's guard. `TaskList.build` left whole | 3a1577ed, 0852bbc6, 99df3ff4, 0c6359a9, 39692481, d71f0cc0 |
| CR-23 | `sc` logs unexpected errors and exits 0; hooks skip when there's no real `python3` | 3bae046c |
| CR-24 | Hooks run from `$CLAUDE_PROJECT_DIR` | 2cf72d14 |
| CR-9 | Boxes in code fences no longer tick or write tags (Obsidian 1.4.5, VS Code 0.11.2) | 02bc9945 |
| CR-10 | Spent dated snoozes read as awake and refuse Unsnooze in both integrations | 02bc9945 |
| CR-21 | Obsidian's team note listeners go through `registerEvent` | 02bc9945 |
| Tidiness | Old repo name, stale `main.js` untracked, stale comments, `console.log`s, VS Code lockfile, CLAUDE.md's deploy paragraph | f65b4e8a, 02bc9945, 5cabce8d |

## Decisions

Bruce, 2026-12-10:

1. The Store target is retired (`docs/architecture.md` › Platform).
2. VS Code and Obsidian match the app on spent dated snoozes: not snoozed, and Unsnooze refuses (CR-10).
3. The Stop hook keeps copying questions, but skips when you copied anything during the turn, and says so. macOS has no copy times, only a change counter, so "the last few seconds" became "this turn".

## Next steps

The coder has the app, package, tools and plugin items, in the order above, security first. The integration items are with a stand-in for the vscoder and obsidian helper. The commander records each fix here as it lands.
