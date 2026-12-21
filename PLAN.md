# Plan

Functionality first. Build the major components underneath, then a first usable slice, then the app one tab at a time in priority order, then finish: teaser site, onboarding, docs, testing, review, and the launch site.

- **Components (phases 2–6):** the engine and the shell, built without designing any tab's features. A phase is done when its tests pass, not when something shows on screen.
- **First light (phase 7):** a wide, rough slice through the engine and the shell on real folders, to test assumptions end to end before the tabs are finished.
- **Tabs (phases 8–13):** each tab is a vertical slice, built from its mock through to the parts of Settings it needs. A tab ships when it works against real folders. A tab whose design is incomplete starts with a mock. Each tab gets a solid pass, one at a time; only complex or less important items are deferred, and they're picked as we go rather than planned ahead (2026-10-16).
- **Finishing (phases 14–16):** the teaser site, onboarding and the docs, done.
- **To launch (phases 17–23):** in order of work: wrap-up, playtest, before 1.0, beta, review, launch site, with the paid launch moved to version 2 (2026-12-08) (Phase 20 moved ahead of Phase 19 on 2026-11-18, the user; both kept their numbers, as Phase 11 did). Each phase finishes before the next starts, so the user can test Space Command against this file. Phases 24 · Next features and 25 · Small features are discussed and mocked beside them, built as each item is decided.
- **Version 1 is free (the user, 2026-12-08).** No keys or limits. **Beta date: 2026-12-08 (the user, 2026-12-07).** The first free build ships before the MCP work starts. The beta no longer waits for the hand tests or accessibility; they run beside it and before 1.0. Phase 20's other items finish before the first build is posted (the user, 2026-12-08). The must-do list is Phase 19's "For 2026-12-08" below, and `TODO.md` › Blocking the beta.

## Path to release

Where things stand on 2026-12-08, at 0.172.x: version 1 is free, every feature planned for it is built, and Phase 20 is done. 
1. The first free beta (Phase 19): the release blockers below, the dry run and smoke test, a narrow outward security check, then `tools/release.sh` and the site deployed.
2. Beside the beta, before 1.0: the beta's bugs and minor features (Phase 26), the hand tests triaged and run (Phase 18), accessibility, then the whole-app review (Phase 21).
3. 1.0, and the launch site (Phase 23).
4. Downloads on GitHub Releases (Phase 27).
5. Version 2, with the MCP server.

## Between the beta and 1.0

Each line points to its phase, where the items live.

- Phase 26: the beta's bugs and minor features, starting with snooze dates in the integrations.
- Phase 18: the long playtest on real roots, and `BUGS.md` › Open empty at the end, with T230 and T241 passed.
- Phase 21: accessibility, the whole-app code and security review, every inference visible and overridable, and release readiness.
- Phase 23: the full site, the teaser for four tabs, the download link for 1.0, `/changelog/` by release, lighter screenshots, and links in.

## Phases 1–16 · Built

Every phase from design to docs, squashed to a line each (in full with `git show 4c1c40a4:PLAN.md`, and in git history before that). Phase 11 kept its number when it moved after the teaser site, so references to it still hold.

- [x] Phase 1 · Design: architecture, palette and colour roles, every view mocked in dark and light, the scope menu, the menu bar dot, the affordance floor, the ␣⌘ icon, and type (SF Pro Rounded, SF Mono).
- [x] Phase 2 · Platform spikes (outcomes in `docs/architecture.md`, code in `spikes/`): both builds notarized, folder bookmarks, FSEvents replay, Sparkle, running `hugo`, clipboard privacy, the menu bar dot, editor URL schemes. Re-test clipboard privacy on each macOS update.
- [x] Phase 3 · Core: `SpaceCommandCore`, its parsers, custom task formats, mutations and the anchor cascade.
- [x] Phase 4 · Index: `SpaceCommandIndex`, with the GRDB store, FSEvents, the scanner, projects, tag links and health.
- [x] Phase 5 · Writer: per-file serial writes in place, refusals, undo from the journal, crash recovery.
- [x] Phase 6 · App shell (0.6.0–0.32.2): both builds, the menu bar mark, the dockable panel, tabs and scopes, search, Settings and About.
- [x] Phase 7 · First light (0.9.0–0.11.4): a rough slice on real folders, used for a few days.
- [x] Phase 8 · Tasks tab (0.26.0–0.64.0), Phase 9 · Ideas (0.18.0–0.24.0), Phase 10 · Focus (0.12.0–0.65.0; `docs/design/focus.md`), Phase 12 · Projects (0.18.0–0.33.0), Phase 13 · Clipboard tab (0.35.0–0.71.0; `docs/design/clipboard.md`), and Phase 11 · Posts tab (0.31.0–0.117.0; `docs/design/posts.md`).
- [x] Small work, by area (0.34.0–0.131.1): chunks 1–17 of small features and fixes across every tab, each with a playtest and a help pass, and every question up to 85 answered.
- [x] Phase 14 · Teaser site, Phase 15 · Onboarding (0.95.0–0.100.3; `docs/design/settings.md` › Onboarding) and Phase 16 · Docs (the user guide in `docs/help/`, the privacy policy). The README for users is left for Phase 23.

## Phase 17 · Wrap-up

Finish what's open cleanly, with nothing half-built, so the playtest starts from a settled build (the user, 2026-10-19; no deadline).

- [x] Done (squashed; 0.131.2–0.137.0; in full with `git show 4c1c40a4:PLAN.md`): a post's buttons and menus, Edit on the Open button, Posts listing every project's writing, Squash in Today, Focus the failed tests, the filter bar setting, the Settings wording pass, and Settings › Integrations.
- [x] Motion review in the running app with the user (T70), last, once every other open item and bug is closed (`docs/design/motion.md`)

## Phase 18 · Playtest

Weeks of use on real folders, testing Space Command against this plan. Each test is one line in `TESTING.md`, ticked or failed in Show › Tests, with its steps under the same number in `TESTING-STEPS.md`; a failure goes in `BUGS.md` as one line with its T-number, and the coder fixes it before the phase ends.

- [x] Done (squashed): Local testing; Long playtest on real roots across all tabs, under way (the user, 2026-11-05). Work through `docs/design/playtest.md`, and log findings in `BUGS.md`; the Writer under real editors saving at once (1941569; T113 passed 2026-10-29), the help pass to 0.150.0 (d624ae43, deploy-2026-11-05), and VS Code updates on demand with `tools/vscode-update.sh` (T155 passed 2026-11-05; 184e2d10); `BUGS.md` › Open is empty at the phase's end

## Phase 20 · Before 1.0

What the 1.0 build needs: fewer settings, no Debug-only scaffolding, and speed and accessibility checked. It finishes before the first beta build is posted (the user, 2026-12-08), except accessibility, which moves to after the beta (Phase 21).

- [x] Done (squashed; in full with `git show 4c1c40a4:PLAN.md` and `git show 48b207c3:PLAN.md`): the Debug-only usage log (question 86), the index's background benchmark, within budget (`tools/bench.sh`), search under a second a keystroke (question 60), and Settings rationalized in 0.155.0–0.155.1 (T191; `docs/design/settings.md` › The review).
- [x] Remove the usage log entirely before the 1.0 release, code and stored counts alike (question 86; checked in Phase 21 · Review); gone in 0.169.2, its 34 counts judged too few to keep (the user, 2026-11-19)
- [x] Remove the copy log entirely before release, code and log file alike (`App/Sources/CopyLog.swift` and its call in `ClipboardController.check`; `docs/design/clipboard.md` › The copy log); gone in 0.171.7, its file deleted at launch (Bruce, 2026-12-08)
- [x] Performance: idle CPU, first scan and relaunch replay are within budget (the background benchmark). Left:
  - [x] Done (squashed): search at scale, off the main thread and accepted for 1.0 at 19–65 ms a keystroke on 4,000 items, in 0.155.2–0.155.5 (T192; `docs/design/tasks.md` › Search at scale, timed; rerun with `tools/search-bench.sh`)
  - [x] Debug lag (seen 2026-10-18): compare with `/debug-release` on the same folders; if it stays, profile in Instruments and log it in `BUGS.md`. Search, the main case, is fast in Release. Offscreen on 2026-11-19, Debug without the optimizer built lists 2–4× slower but within a frame (`tools/ui-timing.sh --onone`: 3.8 ms at the 95th percentile on 4,000 items), and a search keystroke settled no slower than the optimized build's; complete (the user, 2026-12-08), with no hands-on comparison.
  - [x] UI timing: signposts around the list build, search filtering and the completion hold, and a scripted run under `xctrace` on the demo world, with budgets set from the first runs; in 0.169.3, `tools/ui-timing.sh` on the demo world and 4,000 items, all within budget (list build 1.7 ms and search build 0.9 ms at the 95th percentile on 4,000 items, a hold 0.65 s in place and 1.03 s when its row moves). Each tick builds the list about 50 times during its hold, cheap at this size.

## Phase 19 · Beta

**Version 1 is free, with no limits (the user, 2026-12-08; `docs/architecture.md` › Platform).** The first builds are 0.x betas of version 1 on Sparkle's `beta` channel, downloaded from space-command.ca/download/ with no key, signup or expiry. Open source under MIT from 2026-12-12 (the user, `docs/architecture.md` › Platform). Bugs and ideas go to GitHub Issues and Discussions on the public repo, `robotpony/space-command-app`.

**Ships once Phase 20 is done (the user, 2026-12-08).** In order:

1. ~~Updates moved to Settings › General~~ (0.172.1), and betas asking before update checks, as release builds do (the user, 2026-12-08; the coder).
2. The Developer ID Application certificate in the login Keychain, its `.p12` backed up, and the `space-command` notarytool profile checked (Bruce; the item below).
3. `tools/release.sh dry-run`, then a smoke test of that build on a test index: the welcome, every project followed with no key, Sparkle's first-run question and an update check.
4. A narrow security check of what faces outward: the feed over HTTPS with its EdDSA signature, `SUEnableSystemProfiling` off, and the download page (the rest of Phase 21 stays before 1.0).
5. Go live and ship: the release on /download/, the site deployed, and the first build announced.

- [x] Done (squashed): `tools/release.sh`, into the `beta` channel; the feed's address, `https://space-command.ca/appcast.xml`, in the app and the script, with the EdDSA key backed up (the file appears with the first release); The beta page written (f1039399, not deployed); The download page; `LICENSE` rewritten as free to use, not open source; A Developer ID Application certificate for team `7J49PFSP65` in the login Keychain, its `.p12` backed up (the user, from 2026-11-20); The first beta
- [x] Go live: the first release's download URL on /download/, then the site deployed, linked from the teaser and the README

## Phase 26 · Beta fixes

Bugs and minor features found during the beta, built before 1.0 (the user, 2026-12-08). Each is one line: a bug points to its `BUGS.md` entry, a feature to its design-log entry. A feature too big for a line goes to Phase 24 or 25 instead.

- [x] Squash Phase folds an open item into the done line: not a fold, a tick 10 s before; the squash now keeps an earlier note (0.172.6; `BUGS.md` › Fixed, T266)
- [x] Snooze dates in Space Command for Obsidian (1.5.0, d9cc45bb) and for VS Code (0.12.0, 523c7ea8), through the shared tag rules (moved from Phase 25; `docs/design/tasks.md` › Snooze dates in the integrations)
- [ ] The panel stays in front with Keep panel in front set to Never: a reasoned fix in 0.175.3 (a7e3f901), ticked once Bruce's T282 passes (`BUGS.md`, T282)
- [x] A tagged heading's section shows as two groups of the same name (0.175.3, a7e3f901; `BUGS.md` › Fixed, T284)

## Phase 21 · Review

- [ ] Accessibility, after the beta (moved from Phase 20, the user, 2026-12-08): VoiceOver, keyboard-only use, Reduce Motion, light mode contrast (meta's 11 pt Faint lines first, question 24), the panel at larger system text sizes, and the menu bar mark under Increase Contrast, Reduce Transparency and tinted wallpapers
- [ ] Code review and security review of the whole app (deferred here, decided 2026-10-18; planned 2026-11-11 in `docs/design/review.md`)
- [ ] Every inference visible and overridable, nothing written without the user's say
- [x] Done (squashed): the doc pass on what the app reads (question 6): the privacy page and the teaser's "Nothing leaves your Mac" line cover "Keep copies while the panel is closed" (3264d7e, deploy-2026-10-21-3)
- [x] Name check before 1.0 or an App Store listing: USPTO and CIPO searched for live "space command" marks in classes 9 and 42, and the name is clear (done weeks before 2026-11-19, the user; `docs/design/site.md` › Name check)
- [ ] Release readiness: Developer ID signing, notarization, the Sparkle appcast, update checks opt-in through Sparkle's first-run question, sending only the version (`SUEnableSystemProfiling` off), privacy manifest, the privacy page (`docs/design/mocks/privacy.html`; signed off and live at space-command.ca/privacy.html, deploy-2026-10-17), screenshots (real ones replace the teaser's HTML panel, Phase 14), download page copy

## Phase 23 · Launch site

- [x] Grow the teaser into the full site: the one-page home (features, shots, download, FAQ), help, changelog, and the privacy and 404 pages on the theme (checked by the commander, 2026-12-12)
- [x] ~~Teaser for four tabs~~: dropped, the teaser was replaced by the one-page home, whose shots come from `tools/screenshots.sh` (the commander, 2026-12-12)
- [x] Done (squashed): help for custom task formats (`docs/help/tasks.md`), hugo-warped-product's shapes and type sizes as tokens with "Built in Canada" (5d09b46f), and space-command.ca built with Hugo (ba6939e7), first deployed as deploy-2026-11-05 (`docs/design/site.md` › Hugo conversion). The teaser, privacy, 404 and download pages are still whole HTML files (pricing and find-my-key came down 2026-12-08), not on the theme.
- [ ] hugo-warped-product: its own repo once a second brochure site would share it, not before (the user, 2026-11-18; `docs/design/site.md` › Hugo conversion) #snooze
- [x] The download link in the setup help (`docs/help/setup.md`, question 29; 8aba9c6b, 2026-12-12)
- [x] The series on warpedvisions.org, live at /projects/space-command/ with its feed, where the teaser's Follow along and feed links point (c8e5b2d6, checked 2026-11-09)
- [x] README rewritten for users, as a short public summary with links (9a5a7cfa, f9c5fbc7, 2026-12-08) (`CHANGELOG.md` is kept current with every build since 2026-10-24)


**Search and sharing (reviewed 2026-10-18; to settle with the user once the www redirect is tested)**

- [x] Done (squashed; 3264d7e, deploy-2026-10-21-3): the www redirect, canonical links, `robots.txt` and `sitemap.xml`, page titles and descriptions, Open Graph and Twitter tags, `WebSite` JSON-LD (`SoftwareApplication` waits for launch), a 404 page, and help descriptions per doc.
- [ ] At launch, `/changelog/` lists releases rather than builds (`docs/changelog-style.md`)
- [x] Google Search Console: domain verified by DNS TXT and the sitemap submitted (the user, 2026-11-18). Bing Webmaster Tools skipped as unimportant (the user, 2026-11-18); if wanted later, import the site from Search Console.
- [x] Lighter screenshots: WebP at 1x and 2x, lazy below the fold, a year's cache for fingerprinted files and 30 days for the rest (`site/layouts/_partials/shot.html`, `site/static/.htaccess`; checked 2026-12-12)
- [ ] Links in: the README links the site (0dbb5201); at launch, AlternativeTo and MacUpdate listings

## Phase 27 · Downloads on GitHub Releases

The app's zips move to GitHub Releases; the update feed stays on space-command.ca (the user, 2026-12-09; before the MCP). Spec in `docs/design/releases.md`.

- [x] Check first: `gh` signed in with release rights, and Sparkle following GitHub's download redirect (`spikes/sparkle/run.sh --redirect` passed, run by Bruce 2026-12-12; `docs/design/releases.md` › Open)
- [x] `release.sh` uploads the zip and `.sha256` to a pre-release on the `beta-<version>` tag, with the CHANGELOG notes, and points the feed's new items and `release.toml` at it (`docs/design/releases.md` › 1–4)
- [x] Old `/releases/*.zip` links keep working: `deploy.sh`'s `--delete` leaves `releases/` and `appcast.xml` on the host (checked by the website dev at 14cdef47, 2026-12-09; `docs/design/releases.md` › 5)
- [x] The privacy page names GitHub for downloads and updates (14cdef47; `docs/design/releases.md` › 6)

## Helper · obsidian-command

An optional download for Obsidian: warped-command cut down to authoring help (tags, dates, checklists), replacing `warped-todo` in place. Named ␣⌘ Space Command for Obsidian (id `space-command`) since its 1.0.0, in `integrations/obsidian/` in this repo since 2026-10-20 (folded in with `git subtree`; its own `integrations/obsidian/CLAUDE.md` covers building it). Version 1.1.0 is published at space-command.ca/help/obsidian/. Design in `docs/design/obsidian-command.md`. Not on the launch path.

- [x] Done (squashed; `docs/design/obsidian-command.md`): the keep/drop list settled and forked to the plugin's repo (2026-10-19); Space Command's side, the `spacecommand://reveal` link and opening vault notes through the plugin (0.72.0); the plugin stripped to authoring help with Space Command's tag rules; Space Command for Obsidian 1.0.0 released with its zip and install steps (2026-10-20), its hand tests run (W1–W15, T15); the download page live (deploy-2026-10-20, 1.1.0); and the plugin's repo folded into `integrations/obsidian/` with `git subtree` (questions 23, 47, 91).

## Phase 24 · Next features

What was Future, made a phase of its own (the user, 2026-10-29) so each item can be discussed and mocked where needed, starting now, beside the playtest. Each is built once it's decided, and none blocks Phases 18–23. Accessibility isn't here: it's Phase 21, after the beta and before 1.0.

- [x] Done (squashed; 0.80.0–0.161.0; in full with `git show 4c1c40a4:PLAN.md` and `git show 48b207c3:PLAN.md`, steps in `git show 8b004e21:PLAN.md`): triage lists, simpler focus blocks, Focus the `#p0`s, Pick anything, Preview with a site's own config, Squash Phase, the one edit card, Today's filters, test rounds, Today's budget, the focus queue's peek, focusing a group, tag levels, Space Command for VS Code (from 2026-10-28, in its own session), blogs other than Hugo (plain Markdown, Jekyll, Hexo, Eleventy and Astro, 0.156.1–0.161.0; `docs/design/posts.md`), and images and files on the Clipboard tab with Save to Post (0.157.0; `docs/design/clipboard.md`).

**Claude-friendly** (a group, the user's call 2026-10-19): Space Command working well beside Claude Code sessions in the same repos.

- [x] Claude knows the user's own edits made in Space Command (`docs/design/claude.md` › The user's edits) (0.146.0, T175 passed)
- [ ] An MCP server for Claude Code, in the plugin, in six phases: finish the spec, split out the engine, the engine process with reads and questions, file writes, the agent loop, then recap and presentation (`docs/design/mcp/architecture.md` › Build plan); spec done and tool set approved 2026-12-12 (`docs/design/mcp/server.md` › The tool set), next the engine split
- [x] Space Command for Claude Code logs every `sc writes` and `sc answers` run, empty ones included (`docs/design/mcp/research.md` › Gaps the transcripts can't answer) (plugin 0.3.1, T257 passed)
- [x] The app counts how each ␣⌘ Questions copy is answered: Copy Answers, Send to Session, or not at all (`docs/design/mcp/research.md` › Gaps the transcripts can't answer) (0.170.7, T258 passed)

**The tray** (out of scope since 2026-10-16; its design stays in `docs/design/panel.md`)

- [ ] Tray popover: focus, the next few items by priority, one "needs a look" health row, and the header ⋮
- [ ] Tray only: a setting that makes the tray popover the app's only window, with no panel
- [ ] Once the tray is back, a setting for what a left-click on the menu bar mark opens: the panel (as now) or the tray's Today drop-down. Playtesting decides the default (see `docs/design/playtest.md`)

## Phase 25 · Small features

The small, decided items from Phase 24, built beside the local testing (the user, 2026-10-30).

- [x] Done (squashed; 0.147.0–0.168.5; in full with `git show 97873a2b:PLAN.md`, `git show fabcefac:PLAN.md`, `git show 48b207c3:PLAN.md` and `git show c8e5b2d6:PLAN.md`): Projects as a filter, with four tabs (questions 131–134); a project's page showing what's next (0.149.0); renaming a project without its folder (0.151.0–0.153.0); Space Command for Claude Code, plugin 0.3.0 from its zip on the site (T190 passed 2026-11-05); answers sent straight to a session (0.152.0); the `CLAUDE.md` snippet for reveal links (`docs/help/tips.md`); links that underline on hover (0.153.5, T189); Copy for Claude on file and image tiles (0.159.0); no second click on a tab; a click on a post opening its detail (0.162.0); the focus folding into the header, and its flash on entering; the Sites settings covering every kind of site, each with its own page (0.163.2–0.163.3, T227, T228); ▶ on every site's group and project card (0.163.4, T229); Preview's running server as one control (0.164.0, T232; `docs/design/posts.md`); Settings in System Settings' style, with watched folders on pages of their own (0.165.0–0.165.1, T233, T234); and Settings said in fewer words: folder names, Ignored paths, no counts, a line under every group, status as a dot and a word, and no "This folder" row (0.166.0–0.166.8, T238, T239; `docs/design/settings.md` › A folder's page, reworded, and › Settings said in fewer words); Preview as start and stop, Site info and When Preview starts (0.167.0–0.168.1, T232, T241, T242; `docs/design/posts.md` › Preview as start and stop, › Site info, line by line); and Settings in the panel's colours (0.168.2–0.168.5, T243; `docs/design/settings.md` › Window colours).

- [x] Project info and Site info open by default on every card (`docs/design/projects.md` › Project info and Site info open by default) (0.170.1, T249)
- [x] A project's focus is its project page, with the focus's box, Remove Focus and every task by phase (`docs/design/focus.md` › A project's focus is its project page) (0.170.3, T251)
- [x] A click on a project's name opens its project page on Today (`docs/design/tasks.md` › One place for a project) (0.170.4, T253)
- [x] Tasks with a project picked leads with the page's line and count (`docs/design/tasks.md` › One place for a project) (0.170.4, T254)
- [x] The focus card stays on top everywhere, never folded into the header (`docs/design/focus.md` › The focus card stays on top in a project's view, › The focus card never folds) (0.170.5, T256)
- [x] The copy log: Debug builds log every copy, its app, types and text, to find what the password filter misses (`docs/design/clipboard.md` › The copy log) (0.170.6; removed in 0.171.7)
- [x] Snooze dates: `#snooze/<date>`, S for a default length, a Snoozed choice on Tasks and Today, and Unsnoozed today in Today › New (`docs/design/tasks.md` › Snooze dates, rounds 1 and 2; `mocks/snooze-dates.html`) (0.171.0, T259–T262)
- [x] A snoozed row's moon in the checkbox's place (`docs/design/tasks.md` › The moon takes the box's place) (0.171.4, T264)
- [x] One order for every filter bar, Snoozed last (`docs/design/panel.md` › One order for every filter bar) (0.172.5)
- [x] Copies squash after 5 minutes by default; question copies tied to a project, and image or file copies filed under one, stay (`docs/design/clipboard.md` › Copies squash sooner) (0.171.1, T263)
- [x] Wrapped lines: a line indented under a task carries it on, its tags included, as Markdown reads it (`docs/design/tasks.md` › Wrapped lines)
- [x] A strike-through means done in every file, `TODO.md` and `PLAN.md` included (`docs/design/tasks.md` › A strike-through means done everywhere)
- [x] Task-tagged lines count in `PLAN.md`: a boxless `#todo` or `#todone` bullet is a task in its phase (`docs/design/tasks.md` › A strike-through means done everywhere) (0.175.0, T286)

## Future

Ideas not yet in a phase. New ones land here, and move into a phase once the user picks them up.

- [ ] The warpedvisions.org series page links space-command.ca: a post started, stalled (Bruce, 2026-12-12; moved from Phase 23)
- [ ] More teaser-line variants for the palette image (`marketing/palette-social.html`; moved from Phase 23, Bruce, 2026-12-12)
- [ ] Project plan: `PROJECT.md` with swimlanes and milestones over the existing files, a full view and a sidebar view; exploring, mocks first (Bruce, 2026-12-14; `docs/design/project-plan/`)
- [ ] Porting study: Linux first as a headless engine (service, MCP, config tool), Windows later; requirements then design, on the `porting` branch (`docs/design/porting/` there; `docs/architecture.md` › Platform)


## 2.0 candidates

Features to consider for 2.0, not committed and not before 1.0 (the user, 2026-11-03). New ones land here with a pointer to their notes.

- [ ] System Reminders as a special project, read in with completion only (`docs/design/tasks.md` › System Reminders)
- [ ] The current focus in VS Code's status bar: the app writes the file since 0.152.2, the extension's side is unbuilt (moved from Phase 25, the user, 2026-11-05; `docs/design/claude.md` › The focus file)
- [ ] Send to a running Claude Code session through a channel (moved from Phase 24, the user, 2026-11-07; `docs/design/claude.md` › Channels)
- [ ] Sources of truth (facts) served through the MCP (the user, 2026-12-10; `docs/design/mcp/brief.md` › Open)
- [ ] Sleeper agents: Send to Agent queues a task for a session that isn't running, delivered when it next starts (the user, 2026-12-07; `docs/design/mcp/brief.md` › Decided › Send to agent)
