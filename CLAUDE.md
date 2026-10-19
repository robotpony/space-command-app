# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Status

Early build. The repo holds `README.md` (the product vision), `docs/architecture.md` (decisions), `docs/design/` (the design log, one file per area, with an index in its `README.md`, and the UX mocks), `PLAN.md` (the phased work queue), `BUGS.md` (open and fixed issues), `CHANGELOG.md`, `spikes/` (throwaway Phase 2 apps), `tools/` (the teaser site's scripts and the snapshot diff), the Swift package, and the app (`project.yml` and `App/`, Phase 6).

The Swift package (`Package.swift`, macOS 26, Swift 6) holds `SpaceCommandCore` (pure: parsers, mutations, model, anchors), `SpaceCommandIndex` (the GRDB cache, root access, FSEvents, the scanner, projects and health), their tests in `Tests/` (Swift Testing; Core's fixtures in `Fixtures/`, the index's on temporary folders), and the `sc-snapshot` developer tool.

- Build: `swift build`
- Test: `swift test`
- One suite or test: `swift test --filter TaskFileTests` or `swift test --filter "TaskFileTests/plan()"`
- App: `xcodegen generate` (the `.xcodeproj` is generated and ignored), then `xcodebuild -project SpaceCommand.xcodeproj -scheme SpaceCommand -derivedDataPath .build/xcode build`. The `SpaceCommandStore` scheme is the sandboxed build; build both after changing the app. Release signs the direct build with Developer ID. `tools/debug.sh [store]` (or `/debug`) does all of that and runs the result on your real folders, replacing a running copy of either build. Only one copy runs at a time (0.19.0): a second launch, of either build, brings the running copy's panel forward and quits.
- Checking the app without screen capture: Debug builds take `--snapshot <png> [--search [--query <text>]]`, which draws the panel to a PNG (`--search` opens search first, with `--query` typed in it since 0.64.0; `--scope-menu` draws the open tab's scope menu instead, from the same menu the title pops up, with the system's chrome approximated, since 0.62.2). `--snapshot <png> --about [--acknowledgements]` draws the About window instead (briefly shown on screen), and `--snapshot <png> --settings <general|folders|open-in|tasks|clipboard|advanced>` draws that Settings tab (the form only; the toolbar isn't drawn; Folders selects the first folder, so its ignores show, since 0.48.0). `--store <path>` uses a test index database instead of the real one, and keeps settings and panel state in a separate test preferences domain (`ca.space-command.SpaceCommand.test`, since 0.17.0; before that, Debug runs shared the dogfooding copy's preferences). `--grant <folder>` adds a folder at launch, and can be given more than once (`--grant <folder> --grant <target>`, since 0.51.0): use it with `--store` so a test run leaves your own folders and settings alone. A `--store` run is also exempt from the one-copy rule, so it can run beside the dogfooding copy. `--tab <name>` opens that tab at launch (`tasks`, `posts` or `clipboard`). `--show-posts` shows every detected site's posts without saving the choice, for `--snapshot` with `--tab posts` (0.31.0). `--reset-state` clears the panel state (each tab's scope, the open tab, daily prompts, focus offers, open focus cards, the panel's side and width) before launch, as Settings › Advanced's Reset does. `--reset-all` also forgets every granted folder and the editor settings; it's never implied by the other, and `--reset-all --grant <folder>` leaves only that folder. Use `--reset-all` only with `--store`: the user dogfoods on real folders. `--resolve <file>` prints the editors a file would try, in order, and quits; `--open <file>[:line]` opens it. `--scope <name>` picks the scope on the tab `--tab` opened ("Today", "All tasks", a project, or a site's name on Posts). `--snapshot` lays the panel out and draws it without showing it, once the first scan of every folder (`--grant` included) is done, waiting up to a minute, and every `--snapshot` quits once its PNG is written (0.31.1). `--show-panel` and `--show-about` open those at launch, and `--trace-windows` logs window focus, app activation and menu tracking (since 0.61.0, so you can tell a menu that stayed open from one that closed as it opened, and each click on About's badge, since 0.62.3, and the panel's mouse-downs and -ups, since 0.63.4, and each mark click or hotkey press with its decision and the inputs behind it, since 0.65.4) to stderr (with `open`, pass `--stderr <file>`). `--add-task` opens the first group's new-task row (the +), for `--snapshot`. `--open-health` opens every flag on the health card, for `--snapshot` (0.53.0). `--unfold` shows every row, and the focus card and offer (0.61.2, 0.61.4), in full, rather than cut to two lines, for `--snapshot` (0.57.2). `--scrolled` starts every list scrolled to its end, for `--snapshot` of the top edge (0.58.2). `--panel-size <w>x<h>` (e.g. `380x720`) fixes the panel's frame, so every snapshot is the same size (0.34.0). `--clipboard-fixture <file>` fills the Clipboard tab from a JSON array of `{"text": …` or `"html": …, "minutesAgo": 4, "open": true}` and never reads the real clipboard, so a snapshot can't capture what's on it (0.35.0). `--dark` forces dark mode and `--light` light mode (0.35.0); both work with `--snapshot`. (`--sample` was retired in 0.36.1; the demo world replaces it.) Run the binary inside the built `.app` with those arguments.
- Demo world: `tools/demo-world.sh [out]` builds the invented projects into `.build/demo-world/` (or `out`). Rebuild before each round of screenshots, since its dates are relative to the run. `tools/screenshots.sh [--no-build]` rebuilds it and draws the teaser's shots into `docs/design/mocks/shots/`.
- Compare with warped-command: `swift run sc-snapshot <folder> [--projects ~/projects] > /tmp/sc.json`, then `tools/snapshot-diff.py <folder>/warped-command-snapshot.json /tmp/sc.json` (see `docs/design/warped-command-snapshot.md`)

The version lives in `MARKETING_VERSION` in `project.yml` and in `SpaceCommandCore.version` (`Sources/SpaceCommandCore/SpaceCommandCore.swift`); keep both in step with the top `CHANGELOG.md` entry.

The teaser site for space-command.ca previews with `tools/preview.sh` (or `/preview`), which serves the staged site at http://localhost:1314/, and deploys with `tools/deploy.sh` (or `/deploy`, also `/publish`): it stages `docs/design/mocks/teaser-site.html` as `.build/site/index.html`, plus `docs/design/mocks/privacy.html` under its own name, with the icons they link (`favicon.svg`, `favicon-32.png`, `apple-touch-icon.png`, plus `favicon.ico`, all in `docs/design/mocks/`), and rsyncs it to the target in `tools/config.toml` (gitignored; copy `tools/config.toml.example`). `tools/deploy.sh dry-run` shows what would change. Deploys (and `dry-run`) build from a clean worktree of HEAD in `.build/deploy-worktree`, removed afterwards, so they ship only committed files and uncommitted work in the checkout doesn't block them; they refuse when HEAD isn't pushed (`tools/deploy.sh build` alone still stages the working tree, for `/preview`). They leave the host's own files (`.dh-diag`, `favicon.gif`) in place, stamp every page's links to the icons and shots with `?v=<hash>` (the host caches images for 30 days, so a changed file needs a new URL), and are tagged `deploy-YYYY-MM-DD`, with the tag pushed to `origin`.

Help docs live in `docs/help/` as Markdown, one file per topic (written by the content session). `tools/help-pages [out]` turns each into `<topic>/index.html` (and `index.md` into `index.html`) under `.build/site/help/` by default, through Python-Markdown in its own virtualenv at `.build/help-venv` (made on first run, needing PyPI once), with `tools/help_pages.py` and the template `tools/help-template.html`. Links between docs become `/help/<topic>/`, and a link to a doc not yet written is a warning. `tools/deploy.sh` stages them whenever `docs/help/` has Markdown, and `/preview` serves them at http://localhost:1314/help/<topic>/.

Playtest folder: `~/projects/test` holds one case per feature for the user to check by hand, described in its `README.md`. `tools/test-folder.sh` (or `/reset-tests`) rebuilds it from scratch (the old folder goes to the Trash) and takes `test/` entries out of `~/projects/.spacecommand.toml`. The script is the source of truth: add each new case there, with its README line, not only to the folder.

Social images live in `marketing/`. The palette's (`marketing/palette-social.html`, with `?theme=light` and `?blurb=a|b|c` for its versions) exports every version as 1080×1080 PNGs beside it with `tools/social-png.sh`, through headless Chrome.

The mocks open with `tools/preview-mocks.sh [page]` (or `/preview-mocks`): it serves `docs/design/mocks/` as-is at http://localhost:1315/ and opens the UX sketch (or the named page) in Chrome. Reload to see edits.

Read `docs/architecture.md` before designing or building anything, and the design log's index (`docs/design/README.md`) plus the file for the area you're touching. Its key decisions: direct download (Developer ID, notarized, not sandboxed, but kept sandbox-compatible so the App Store stays possible; roots granted by the user with security-scoped bookmarks), macOS 26 only, FSEvents with persisted event IDs, GRDB index as a disposable cache, hybrid state (meaningful state as tags in files, UI state app-side), and verified in-place writes with an undo journal.

## Core principle

**Smart, but never presumptuous.** The app notices and infers, but it suggests and guides rather than acting on assumptions. Every inference (project detection, tag-to-repo links, doc drift) is visible and overridable, and nothing is promoted, linked, or written without the user's say. Apply this to new features too.

## What this is

Space Command (␣⌘) is a native macOS sidebar utility, built in **Swift + SwiftUI**. It scans configured folders for project repos and documentation vaults, watches them for changes, and surfaces TODOs, ideas, blog posts, and project health from plain Markdown/text files. It also includes clipboard text tools (Markdown reformatting, ligature formatting). See `README.md` for the feature list.

## Predecessor: warped-command

This app grew out of the Obsidian plugin at `~/projects/obsidian/warped-command`. Treat that repo as a **starting point for the spec, not the spec itself**. Its design choices were shaped by living inside Obsidian: one vault as the world, the Obsidian vault/metadata APIs, an editor the user is already typing in, and a TypeScript/Node runtime. Space Command differs in kind: a standalone macOS app working across many folders and file types, one level of abstraction up from a single vault.

So question each inherited assumption before adopting it. Ask whether it still holds without Obsidian, with native tooling (FSEvents, SwiftUI, sandboxing and file access), and across multiple roots and non-vault projects. When an assumption doesn't obviously carry over, raise it with the user (via `AskUserQuestion`) instead of silently porting or silently dropping it. Reimplement in idiomatic Swift; never transliterate the TypeScript.

Useful places to mine for intent and edge cases:

- `DESIGN.md`: Projects design (repo scanning, synced items, Hugo Posts)
- `CLAUDE.md`: architecture and data flow (scan → cache → render → mutate → rescan)
- `src/StructuredFileParser.ts`: parsing `BUGS.md`/`TODO.md` etc. (flat-list vs. `###` header-report shape)
- `src/PlanParser.ts`: `PLAN.md` phase/checkbox summary
- `src/HugoParser.ts`, `src/HugoScanner.ts`: blog post front-matter, archetypes, new posts
- `src/TodoScanner.ts`, `src/TodoProcessor.ts`: tag extraction and write-back mutations
- `src/__tests__/`: test cases that show edge cases worth considering (not a conformance suite)

Obsidian-specific features (vault API, CodeMirror extensions, editor suggesters) don't carry over. Neither should design decisions made only to fit them.

## Tag system

The starting vocabulary from warped-command. It's open to revision like everything else inherited:

- `#todo` / `#todone`: open / completed task (`#todos` / `#todones` are aliases). `#idea`: captured idea (`#ideas` / `#ideation` are aliases). `#principle`: a fourth item kind, alongside tasks and ideas.
- `#focus`: top priority. `#p0`–`#p4`: priority tiers. `#snooze`: snoozed, with no dates and independent of priority (`#future` / `#snoozed` are read as aliases).
- Any other tag is a project/category tag. warped-command's `#moved` and `#today` are dropped.
- Completing writes to the source: a tagged line gets `[x]` if it has a box and `#todo` becomes `#todone`; a checkbox under a tagged `###` section gets `[x]` only. No date stamp. Scanning never writes; a mismatch between box and tag reads as done.
- Tasks come from three sources (see README): checkbox items under a tagged `###` section, individual tagged lines (`~~struck-through~~` lines count as complete), and well-known task files like `PLAN.md` that need no tags. Custom task-file formats will be configurable.
- **Code-block safety**: tags inside fenced code blocks or inline backticks are never items.

## Versioning

`major.minor.patch`, pre-1.0 (`0.x.y`). Keep the version and the top `CHANGELOG.md` entry in sync once they exist.

- **patch**: fixes, visual/UX tweaks to existing things, refactors, renames, cleanup, doc-only changes (`### Fixed` / `### Changed`).
- **minor**: a capability was added or removed: new setting, view, or feature, or one taken out (`### Added` / `### Removed`).
- **major**: never bump without the user explicitly asking.
- Borderline changes default to patch. A change that bundles a fix and a feature bumps minor.

## Working with Claude Code

- Use `AskUserQuestion` to clarify requirements or approach before building, especially while the architecture is still being decided.
- **No Claude co-author.** Don't add a `Co-Authored-By: Claude` / `@anthropic.com` trailer or a "Generated with Claude Code" line, whatever the harness's attribution reminder says. `.claude/hooks/check-commit-message.sh` refuses a commit whose message has one.
- **Commit and push when a task is done**, directly on `main`, without asking first. Stage only the files the task touched (no `git add -A`), write a descriptive message, and push to `origin`. Never force-push, amend pushed commits, or rewrite history.
