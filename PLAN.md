# Plan

Functionality first. Build the major components underneath, then a first usable slice, then the app one tab at a time in priority order, then finish: teaser site, onboarding, docs, testing, review, and the launch site.

- **Components (phases 2–6):** the engine and the shell, built without designing any tab's features. A phase is done when its tests pass, not when something shows on screen.
- **First light (phase 7):** a wide, rough slice through the engine and the shell on real folders, to test assumptions end to end before the tabs are finished.
- **Tabs (phases 8–13):** each tab is a vertical slice, built from its mock through to the parts of Settings it needs. A tab ships when it works against real folders. A tab whose design is incomplete starts with a mock. Each tab gets a solid pass, one at a time; only complex or less important items are deferred, and they're picked as we go rather than planned ahead (2026-10-16).
- **Finishing (phases 14–16):** the teaser site, onboarding and the docs, done.
- **To launch (phases 17–23, set 2026-10-27):** in order of work: wrap-up, playtest, beta, before 1.0, review, paid launch, launch site. Each phase finishes before the next starts, so the user can test Space Command against this file. Renumbered from the old finishing phases on 2026-10-27: the old 17 · Testing split into 18 · Playtest and 20 · Before 1.0, the old 18 · Licensing into 19 · Beta and 22 · Paid launch, the old 19 · Review is 21, and the old 20 · Launch site is 23.

Phases are `##` headings with checkboxes, so Space Command can read this file itself. Design decisions live in `docs/design/` (the design log, one file per area), and architecture in `docs/architecture.md`.

## Phase 1 · Design

- [x] Design done (squashed; details in git history and `docs/design/`): architecture, palette and colour roles, every view mocked in dark and light, the scope menu, the menu bar dot, the affordance floor, the real ␣⌘ icon in the mocks, and type (SF Pro Rounded for the UI, SF Mono for files, picked 2026-10-16).

## Phase 2 · Platform spikes

- [x] Platform spikes done (squashed; outcomes in `docs/architecture.md`, code in `spikes/`): sandboxed and Developer ID builds (notarized), folder grants with bookmarks, FSEvents replay, Sparkle updates, running `hugo`, clipboard privacy, the menu bar dot, and the editor URL schemes. Re-test clipboard privacy on each macOS update.

## Phase 3 · Core

- [x] `SpaceCommandCore` done (squashed): the package scaffold, fixtures, the snapshot diff against warped-command, the model, tag extraction with code-block safety, the parsers, custom task formats, mutations, and the anchor cascade.

## Phase 4 · Index

- [x] `SpaceCommandIndex` done (squashed): the GRDB store, root access, the FSEvents watcher, the scanner with its ignores, projects and suggestions, tag linking, health, and Rebuild Index. `sc-snapshot` emits projects for the repo-side diff.

## Phase 5 · Writer

- [x] The Writer done (squashed): per-file serial writes in place, encodings and line endings kept, refusals, undo from the journal (two-line changes as one), crash recovery, file creation, and adversarial tests.

## Phase 6 · App shell

`SpaceCommandApp`: the frame every tab plugs into.

- [x] App shell done (squashed; 0.6.0–0.32.2 in `CHANGELOG.md`): the direct and sandboxed builds, the menu bar mark and its menu, the dockable panel, the tab bar and scope menu, ⌘F search, the shared row pieces, opening files, Settings and About; then hiding the panel, three tabs (0.18.0), remembered tabs, scopes, width and focus cards, Reset Panel State, per-project editor overrides, one running copy at a time, About's "Recently added", the panel's bottom-edge fade, and the Tasks tab's second click.

## Phase 7 · First light

- [x] First light done (squashed; 0.9.0–0.11.4): a wide, rough slice on real folders (the read path, grouped items, complete with ⌘Z, priority and snooze, the focus card, refusals, the interrupted-write card, Today), used for a few days, with Today's definition checked against real use.

## Phase 8 · Tasks tab

- [x] Tasks tab done (squashed; 0.26.0–0.64.0): the progress line, the tier strip, the keyboard, Add Task with its section picker and Add Task Here, roll-off, ⌘F search across scopes, project names that go to their scope, the ‹ back to Today or All tasks, and a playtest on real folders.

## Phase 9 · Ideas

- [x] Ideas done (squashed; 0.18.0–0.24.0): shown in Tasks' groups behind the Ideas filter, unclaimed tags in groups of their own, tasks before ideas, and Make a Task, Let Go, priority and Snooze through the Writer.

## Phase 10 · Focus

Focus isn't a tab: it's the card that leads every view. The tray is out of scope for now (see Future).

- [x] Focus done (squashed; 0.12.0–0.65.0): the card on every tab and scope, focus per group, the daily prompt, the offer of the next focus, a focus set today leading its card, and focusing adding to the queue (Focus Now · Cancel · Focus Next; `docs/design/focus.md`).

## Phase 12 · Projects

- [x] Projects done (squashed; 0.18.0–0.33.0): nested repos as projects, someone else's repo, the All projects board with weekly bars and news, "Since Oct 8th" as one line on the health and plan card, and Project ⓘ.

## Phase 13 · Clipboard tab

- [x] Clipboard tab done (squashed; 0.35.0–0.71.0; `docs/design/clipboard.md`): watching while the panel is open, access behaviour, detection and transforms, rich Copy, Add as Item, Services and hotkeys, the Slack transform, the project scope with Save as Reference, the Markdown chip's styles, and Open and Clean Link for a copied URL.

## Phase 11 · Posts tab

Moved after the teaser site (the user, 2026-10-20): the Posts tab's later work waits until then, keeping its number so references to Phase 11 still hold.

- [x] Done (squashed; 0.31.0–0.117.0; `docs/design/posts.md`): config-folder detection, Show Posts per site, All sites and one site, rows with the section and the draft's note, click to expand, double-click to open, Publish and Unpublish, sites that are projects shown without asking, and the one-site header. Then Preview, the tape deck on each site header running `hugo server -D -F` (0.91.0; future-dated posts since 0.101.1); New post (0.92.0); Post detail (Read) dropped for the expanded row (question 31); the year row on one line (0.101.2, T72); tasks in a post and a post (any file) as the focus by a bare `#focus` line (0.102.0, T73); New post's row redesigned in Add Task's shape, the path under the field (0.102.3, T75); `#focus` in a post's title (0.103.0, T76); Preview on Tasks, on the focus card, the site's group header while running and its project card (0.105.0, T78, questions 32–34); a post's detail as a scope of its own, `<site> Post` in the header, the title and Preview on the card's first line, the front matter in the card (0.104.0–0.107.2, T77, T81, T83, questions 35–38, 41); and a post's focus ending on Publish or by the user, with Publish and End Focus (0.107.0, T82, question 42); a post's focus card opening its detail (0.107.3, T84, question 44); tasks kept in HTML comments, read without the comment's marks and deleted when ticked, with ⌘Z (0.112.4–0.112.6, T99, T101); and live drafts, a third mark for a draft built in `public/` (0.117.0, `mocks/live-drafts.html`).

## Small work, by area

Smaller features and fixes from Phases 6–13 and the wrap-up, gathered by area (2026-10-17) so each group could be built and tested together.

- [x] Done (squashed; 0.34.0–0.114.0, details in `CHANGELOG.md`, the design log and git history). The order of work ran as chunks 1–17 (2026-10-19), each built by the coder with a playtest after: the Tasks list fixes, Clipboard's long copies, Unindent and Unwrap, the Tabs and scope menus with their Show submenus, About and Settings fixes, Quiet Mode, the HIG menu pass, Snooze toggling, live submodule refresh, Today's p0 card with the dot's tooltip and switch, Claude Code copies, the Debug usage log, Today judging tasks by their line, the Obsidian reveal link, plan phases that open in place, tags in alt text and links skipped, and the Settings › Hugo Sites tab. The help followed each chunk (help at 0.72.1, deployed in f2df52b, tag deploy-2026-10-19-6). Then: Show by kind or by file (0.76.0), "No health signals yet" (0.76.1), Obsidian's fallback and its download link in Settings (0.77.0), Settings › Tasks' task files (0.78.0), the Clipboard naming pass and its chips on one line (0.79.0), the tile's trash and Q&A (0.81.0–0.84.0), Q&A's pencil (0.83.2), the menu bar icon setting (0.82.0), the stoplights (0.86.0), the Settings regroup (0.87.0), one-entry-a-line ignores (0.100.0), Add Task with room (0.101.1), and tags kept in a row's text where written, `#todo` included (0.106.0–0.106.1, question 40, T79). Since: copies squashed like finished tasks, with Squash Copies and their own delay (0.114.0, questions 94–97). Then, from the wrap-up list: activity bars that follow a project's age (0.122.0, questions 17–21, T118), the panel's type sizes reviewed against Settings and following the system text size (0.122.1, questions 22–24, T119), and tab places with the filter bar, search in it on every tab, Clipboard search included (0.123.0–0.124.4, questions 25–33, T121–T126). Then, on 2026-10-27: site details that fold out, with per-site settings in Settings › Hugo Sites (0.125.0, T127); the open focus card stopping at half the panel (0.125.1, T128); Copy on everything that can be focused (0.126.0, T129); Projects' filter bar, All naming the tab and search alone (0.128.0, T131–T132); the squash notice and ⌘Z in order (0.130.0–0.131.1, T135–T136, T138); and Reopen where you left it (0.131.0, T137). Every question waiting on the user up to question 85 is answered and recorded there.

## Phase 14 · Teaser site

- [x] Teaser done (squashed): designed, deployed to space-command.ca with `/preview` and `/deploy`, the icons and the host's own files handled, Follow along pointing at the Space Command series on warpedvisions.org, the palette's social image, real light and dark screenshots from the demo world (`tools/demo-world.sh`, `tools/screenshots.sh`, live deploy-2026-10-17-3), three tabs in the shots, the privacy page live at `/privacy.html`, and `/changelog/` built from `CHANGELOG.md` (2026-10-21). Filed here too: rows and Today keep file order (0.88.1, 0.88.3) and Show in Dock's dropped Settings window and badge (0.88.2, passed T28). Left for the launch site: the series' first post and more teaser-line variants (Phase 23).

## Phase 15 · Onboarding

- [x] Done (squashed; 0.95.0–0.100.3; `docs/design/settings.md` › Onboarding): the first run mocked; the welcome window, E (folders, defaults, the count, a key away; question 67), a bare window like About, offering two ways in (a folder of projects, or projects one at a time); Settings › Folders listing each folder's projects to review and leave out, grouped by parent folder with Leave Out for the group (question 71, T58); the tour project with its Tour done card (0.95.0); the first scan's wait with its progress line, tips that wrap and a More tips link; onboarding's type at Settings' sizes; Settings as a sidebar of panes at one window size, ignores edited in place, followed symlinks in Watched folders, glyph tooltips, bolder sidebar icons and no disclosure triangles (0.97.0–0.99.3); Settings › Licence saying what the build is (0.100.0); the scope menu's Show under the fixed options (0.100.2, T68); and the one focus rule, every window of ours activating the app first in both modes (0.100.3, to confirm in T69).

## Phase 16 · Docs

- [x] Done (squashed): docs reorganised into `docs/` (2026-10-17: the design log by area, `docs/architecture.md`, task files at the root), and help screenshots from the demo world (content session, 34f8319: `tools/screenshots.sh help`, the `--help-shots` overlay, `![alt](shot:<name>)`); the user guide, covered by `docs/help/` (question 29); and the privacy policy, live at space-command.ca/privacy.html since deploy-2026-10-17 (question 28). Left for the launch site: help for custom task formats and the README for users (Phase 23).

## Phase 17 · Wrap-up

Finish what's open cleanly, with nothing half-built, so the playtest starts from a settled build (the user, 2026-10-19; no deadline).

- [x] First: a post's buttons and menus follow the 2026-10-27 decision, which sat under Future and was missed: Edit, Preview, View on site everywhere a post offers them (the expanded row, its right-click menu, the detail's foot and choices; Edit landed on the buttons only in 0.131.2), the expanded row's ⓘ (Post Info, `PostInfoView`) goes, and the row's buttons follow the detail's foot (the user, 2026-10-27 and 2026-10-28; `docs/design/posts.md`). With the coder. Built in 0.133.0 (c54e7479, T141, T142).
- [x] Project picker, step 3 of 3 (the user, 2026-10-27, questions 47–68; `docs/design/panel.md`, `mocks/project-picker.html`): Posts lists every project's writing, a site's posts, a vault's notes (65) and a repo's docs (66), with icon-only choices All, Docs, Drafts, Live, Published, and shows a site nested inside the picked project. With the coder. Steps 1–2 are built: the picker and the tabs Today, Projects, Tasks, Posts, Clipboard (0.127.0, T130), and Today's home (0.129.0, T134). Built in 0.133.0 (c54e7479, T141, T142).
- [x] A post's Open button reads Edit, on the expanded draft and the detail's foot (the user, 2026-10-28, dropped earlier; `docs/design/posts.md`). Built in 0.131.2 (c8ba4d60, T139); help and its shots in a246cf4c, deployed (deploy-2026-10-28).
- [x] A setting for the filter bar (the user, 2026-10-28): "Show the filter bar by default" in Settings › General › Panel, on by default, ⌘F beside it as fixed text; it sets the bar at launch, and ⌘F or ⓧ during a run never changes it (`docs/design/panel.md`). Built in 0.132.0 (9df9967c, T140); Reset panel state follows the setting too.
- [x] The picker's headings: drop the per-project headings that repeat the first row's name; the project's row leads its group, indented rows read their path under it (the user, 2026-10-28, questions 2–4, `docs/design/panel.md`). With the coder. Built in 0.133.0 (c54e7479, T141, T142).
- [x] Focus the failed tests: when a test section or file focus ends with failures, the "what's next" offer adds Focus the N failed tests, a focus on just those, kept across New Round until they all pass (the user, 2026-10-25, questions 64 and 67; `docs/design/focus.md`) Brought into Phase 17 (the user, 2026-10-28, question 13). With the coder; gaps decided (questions 18–22): offered, never automatic, from the what's-next offer and from Tests in the filter bar. Built in 0.135.0 (542de24a, T146).
- [x] Squash on Today takes anything old: done tasks and old clipboard copies, one notice, one Undo (the user, 2026-10-28, question 17; `docs/design/tasks.md`). Built in 0.134.0 (e4a7289c, T145) as "Squash in Today" ("Squash in <project>" with a project picked), in Squash Done's old place under Hide Panel; greyed out when there's nothing to squash.
- [x] Posts with All picked is titled "All posts", not "All sites", now that it lists notes and docs (the user, 2026-10-28, question 14: "writing" is the wrong word, "posts" is closer, to try); and Today's draft in progress counts a vault's or promoted folder's draft, not only a site's (question 15). With the coder. Built in 0.133.1 (22e4c8b0, T143).
- [x] Settings' wording pass, ahead of Phase 20's cuts: every label, note and section heading in Settings read for plain language (no programmer words, specific verbs, one idea a note), proposed by the coder as a table for the user to decide before anything changes; decided in `mocks/settings-wording.html` (yes to all) and built in 0.136.1 (33b7cf49), but for the Quiet Mode rename. Then (the user, 2026-10-28, `mocks/settings-general.html`, yes to all): Quiet Mode becomes Quiet everywhere, All projects' Quiet (N) line unchanged; General slims to 9 by moving Squash done tasks to Tasks › Today, Squash clipboard copies to Clipboard › Copies, Docs may be out of date to Advanced, and Updates into Licence and Updates; and a Debug flag fills New for the help's shot. With the coder; combining, defaulting and cutting settings still waits for the playtest's usage counts (the user, 2026-10-28, question 45). With the coder. Built in 0.136.1–0.136.4 (33b7cf49, 99530761, 307a13e8, 95d94562; T148).
- [x] Settings › Integrations (the user, 2026-10-28, `mocks/settings-integrations.html`, yes to all): a pane after Open In (`puzzlepiece.extension`) holding Space Command for Obsidian, moved from Advanced, and Request an Integration… at its foot, a mail to support@space-command.ca. Hugo stays in Hugo Sites. With the coder. Built in 0.137.0 (287a29cf, T149).
- [ ] Motion: the design log's rules in one place (system springs, Reduce Motion fallbacks), then review its proposed rows in the running app with the user and settle each one. Decided from the descriptions (the user, 2026-10-20, questions 95–101; `docs/design/motion.md`), sent to the coder; a look in the running app once built. Rules (the `Motion` enum, `Palette.swift`) and 95–100 built in 0.83.3. The rest built in 0.101.0 (101, file-change arrivals, leaving a view, idea ring to box; the pulse was in 0.91.0). Left: the review in the app with the user (T70), last: once every other open item and bug is closed (the user, 2026-10-22, question 13)

## Phase 18 · Playtest

Weeks of use on real folders, testing Space Command against this plan. Results go on each test's Result line in `TESTING.md`; a failure goes in `BUGS.md` as one line with its T-number, and the coder fixes it before the phase ends.

- [ ] Hand tests in `TESTING.md`, newest first: T127–T138 (2026-10-27: site details, the focus card, Copy, the picker and tabs, Projects' filters, Live drafts, Today's home, the squash notice, ⌘Z, Reopen where you left it), then the older ones
- [ ] Long playtest on real roots across all tabs. Work through `docs/design/playtest.md`, and log findings in `BUGS.md`.
- [x] Writer under real editors saving at the same time. Offscreen half done (f5b83d2: safe saves, replaced files, undo); the real-editor half, hand test T113 (Obsidian, VS Code, iA Writer), passed (the user, 2026-10-29)
- [ ] `BUGS.md` › Open is empty: every bug the playtest found is fixed and its test passed

## Phase 19 · Beta

A keyed beta for a few testers, before any merchant is set up (2026-10-21; `docs/architecture.md` › A keyed beta first), with beta keys made by hand. The licence agent leads the key steps, the content session the page.

- [x] Done (squashed; 0.94.0–0.100.0; `docs/design/licensing/`): `SpaceCommandLicence` and `sc-licence` (licence agent, 4c23ba3, 110ae98, 24 tests); the app side, Settings › Licence with Licensed and Beta, beta expiry and the read-only banner (0.94.0, T51–); `tools/release.sh` with `dry-run` (0.94.0, T54); and alpha expiry, 14 days from the build date (0.100.0, `--alpha <days>`). Folded in (question 27, 2026-10-23): the key research (Ed25519, checked offline with the shipped public key), the Settings › Licence mock (`docs/design/mocks/licence.html`), the licence mechanism (verify, store, unlock with no relaunch), and beta expiry (30 days from the build date, read-only after, a beta key needed).
- [ ] The user runs `sc-licence keygen` once, backs the private key up with `export`, and the published public key is committed (the licence agent walks through it)
- [ ] Name the Slack channel on warpedvisions.slack.com (`#space-command-beta` proposed)
- [ ] Move the feed to `https://space-command.ca/appcast.xml`, backing up the Sparkle EdDSA key first (needed for the beta)
- [ ] Unlisted beta page on space-command.ca and a tester note (how to install, report by email or Slack): content session
- [ ] The first beta: `tools/release.sh` from pushed HEAD (notarized, into Sparkle's `beta` channel, tagged `beta-<version>`), keys issued with `sc-licence issue --edition beta`, and the tester note sent

## Phase 20 · Before 1.0

What the beta's feedback and the 1.0 build need: fewer settings, no Debug-only scaffolding, and speed and accessibility checked.

- [x] Done (squashed): the Debug-only usage log (0.71.2, question 86; `--usage` prints its counts), and the index's background benchmark (2026-10-21, `PerformanceTests.swift`, `tools/bench.sh`, all within budget: 200 repos in under 1 s in Release, idle CPU under 0.5 ms over 3 s, one changed file reads one path), and search under a second a keystroke (0.112.1–0.121.2, question 60: about 30 s for the first character down to 45–75 ms in Release on the user's ~1,000 items).
- [ ] Settings rationalised before 1.0 (the user, 2026-10-21): balanced now after the 0.87.0 regroup, but it keeps growing (Show over full-screen apps is the latest). Review every setting with the usage log's counts: combine, move to a default, or cut (asked 2026-10-19; each pane's size and grouping settled in 0.97.0–0.99.0). The language of every label and note moved to Phase 17 as the wording pass (question 45). Cut candidates from the coder's wording read (2026-10-28): Docs may be out of date (a fixed value?), Window buttons (a niche look), Relative dates folded into Format's picker, and Treat Hugo sites inside a project as projects (the Hidden list's "sites kept inside their project" covers it per site).
- [ ] Remove the usage log entirely before the 1.0 release, code and stored counts alike (question 86; checked in Phase 21 · Review)
- [ ] Performance: idle CPU, first scan and relaunch replay are within budget (the background benchmark, above). Left:
  - Lag seen in Debug (2026-10-18): compare with a Release build (`/debug-release`) on the same folders; if it stays, profile in Instruments (Time Profiler, SwiftUI, Hangs) and log it in `BUGS.md`. Search was the main case, and is fast in Release.
  - [ ] Search at scale, before release (question 13): time it on 4,000 and 100,000 items in Release, typing and deleting alike, against 40–50 ms a keystroke, with `--search-bench`; move the list build off the main thread (question 74) only if a larger index needs it.
  - UI: signposts around the list build, search filtering and the completion hold, and a scripted run (scroll, search, tick, switch scope) under `xctrace` on the demo world, reporting hitches and main-thread time; budgets set from the first runs.
- [ ] Accessibility: VoiceOver, keyboard-only use, Reduce Motion, light mode contrast (meta's 11 pt Faint lines first, question 24), the panel at larger system text sizes, and the menu bar mark under Increase Contrast, Reduce Transparency and tinted wallpapers

## Phase 21 · Review

- [ ] Code review and security review of the whole app (deferred here, decided 2026-10-18; today's work had its own review)
- [ ] Every inference visible and overridable, nothing written without the user's say
- [ ] Licensing: the key check and the buy page in the security review
- [x] Done (squashed): the doc pass on what the app reads (question 6): the privacy page and the teaser's "Nothing leaves your Mac" line cover "Keep copies while the panel is closed" (b1d242e, deploy-2026-10-21-3)
- [ ] Name check: keeping "Space Command" (decided 2026-10-17). A cursory search found no live project or mark it would disrupt: the namesakes are US Space Command, a Python satellite tool (`space-command` on PyPI) and old games; a "SpaceCommand" desktop manager has no repo or download behind it; the one USPTO "SPACE COMMAND" record (Zenith, Reg. No. 1337635, likely the TV remote) was cancelled in 2006. Left before 1.0 or an App Store listing: a direct search of USPTO (tmsearch.uspto.gov) and CIPO for live "space command" marks in classes 9 and 42
- [ ] Release readiness: Developer ID signing, notarization, the Sparkle appcast, update checks opt-in through Sparkle's first-run question, sending only the version (`SUEnableSystemProfiling` off), privacy manifest, the privacy page (`docs/design/mocks/privacy.html`; signed off and live at space-command.ca/privacy.html, deploy-2026-10-17), screenshots (real ones replace the teaser's HTML panel, Phase 14), download page copy

## Phase 22 · Paid launch

The alternative to the App Store: a licence key bought from space-command.ca and entered in Settings, working the way people expect from other indie Mac apps. The demo is limited in scope, not time, and it's kind: the app is useful without a licence, nothing is ever locked or lost, and it doesn't nag (Principles in `docs/architecture.md`). The design and build order live in `docs/design/licensing/` (`proposal.md`, `plan.md`, and its `README.md`), owned by the "space-command license agent" session, which builds the licence library too (question 2). The user approved the approach and plan on 2026-10-19. A keyed beta comes first (2026-10-21; `docs/architecture.md` › A keyed beta first), with beta keys made by hand; Paddle and the keys.space-command.ca signer (`plan.md` step 5) wait.

- [ ] Answer the licensing proposal's open questions (1–11; 10 answered 2026-10-21: a beta without a key is read-only; `docs/design/licensing/proposal.md`, with the mock `docs/design/mocks/licence.html`). The approach and plan are approved (2026-10-19)
- [ ] Research: how indie Mac apps sell direct today. Compare merchants of record (Paddle, Lemon Squeezy, FastSpring) and Stripe with its tax add-on, for a Canadian seller: sales tax and VAT, fees, built-in licence keys, webhooks, refunds, and the checkout's look.
- [x] Research: the demo's limit. Candidates: one folder, a few projects, or one tab's worth of features. It must leave the app useful, and reaching it must never hide or lock anything already shown. Decided: one project (the user, 2026-10-28; five until then, `mocks/licence.html` B).
- [ ] Pricing details, within the direction (one-time, $10 for one person and $50 for a team, decided 2026-10-16): the currency, what a key covers (major versions, number of Macs), a team's size, and whether education or kid pricing happens
- [x] Updates move to the Licence tab, built in 0.136.3 (307a13e8) (brought forward to Phase 17's Settings pass, 2026-10-28) (the user, 2026-10-19, for later): Settings › General's Updates (check automatically, the version, Check Now) join Settings › Licence, as "Licence and Updates" or similar. Both are about which build you have and what it's allowed: a key covers versions, an expired beta asks for an update. The App Store build has neither keys nor Sparkle, so it drops the whole tab rather than parts of General (`docs/design/settings.md` › Updates)
- [ ] Buy page on space-command.ca: checkout, the key on the thank-you page and by email, and Find My Key for a lost one. Where keys are signed (the merchant's own keys, or a small webhook holding the private key) follows from the research. The site is static today. Decided 2026-10-20: keys are signed by one PHP script on its own vhost, keys.space-command.ca, with no database (`docs/architecture.md` › Platform)
- [ ] Tests: valid, tampered and wrong-product keys, a key from a later version, and the demo limit
- [ ] Team keys per email (the user, 2026-10-28): a Team purchase issues a key of its own to each person's email, up to its seat limit, rather than one shared key; `LICENSE` §1 already says so. With the license agent.
- [ ] A BC lawyer reviews `LICENSE`, the terms of sale and the refund policy together, before selling opens, chiefly the warranty and liability clauses and whether the buyer sees the licence before paying (the buy page or checkout links to it) (the user, 2026-10-28, later).

## Phase 23 · Launch site

- [ ] Grow the teaser into the full site: features, screenshots, docs, privacy policy
- [ ] Add the download link, on the site and in the setup help (`docs/help/setup.md`, decided 2026-10-18, question 29). The appcast's move is Phase 19's, for the beta.
- [ ] Publish the series' first post on warpedvisions.org after the warped updates (the link 404s until then)
- [ ] More teaser-line variants for the palette image (2026-10-17, content session)
- [ ] Help for custom task formats (Settings › Tasks' + sheet): the one user-guide topic `docs/help/` doesn't cover yet. Content session
- [ ] README rewritten for users (`CHANGELOG.md` is kept current with every build since 2026-10-24)

**Search and sharing (reviewed 2026-10-18; to settle with the user once the www redirect is tested)**

- [x] Done (squashed; b1d242e, deploy-2026-10-21-3): the www redirect (301), canonical links, `robots.txt` and `sitemap.xml` from `tools/deploy.sh`, a specific home page title and description, Open Graph and Twitter tags with the social image, a `WebSite` JSON-LD block (`SoftwareApplication` waits for launch), a 404 page in the site's style, and help descriptions per doc.
- [ ] Changelog to releases only (the user, 2026-10-21, question 14): `/changelog/` lists every build while the site is a teaser, and releases only once the app is released on the site. The trim is done early (the user, 2026-10-24, via the content session): entries are written for users now, to `docs/changelog-style.md`, with provenance (questions, `BUGS.md` references, debug flags) in commit messages, so the user can judge the page before launch. Left for launch: listing releases instead of builds
- [ ] Google Search Console and Bing Webmaster Tools: verify the domain by DNS TXT and submit the sitemap (the user's accounts)
- [ ] Lighter screenshots: WebP in the existing `<picture>`, `loading="lazy"` below the fold, and a long cache for `shots/` and the icons (now `max-age=600`)
- [ ] Links in: the warpedvisions.org series and the repo's README link the site; at launch, AlternativeTo and MacUpdate listings

## Helper · obsidian-command

An optional download for Obsidian: warped-command cut down to authoring help (tags, dates, checklists), replacing `warped-todo` in place. Named ␣⌘ Space Command for Obsidian (id `space-command`) since its 1.0.0, in `integrations/obsidian/` in this repo since 2026-10-20 (folded in with `git subtree`; its own `integrations/obsidian/CLAUDE.md` covers building it). Version 1.1.0 is published at space-command.ca/help/obsidian/. Design in `docs/design/obsidian-command.md`. Not on the launch path.

- [x] Done (squashed; `docs/design/obsidian-command.md`): the keep/drop list settled and forked to the plugin's repo (2026-10-19); Space Command's side, the `spacecommand://reveal` link and opening vault notes through the plugin (0.72.0); the plugin stripped to authoring help with Space Command's tag rules; Space Command for Obsidian 1.0.0 released with its zip and install steps (2026-10-20), its hand tests run (W1–W15, T15); the download page live (deploy-2026-10-20, 1.1.0); and the plugin's repo folded into `integrations/obsidian/` with `git subtree` (questions 23, 47, 91).

## Future

Ideas past launch, not yet scheduled.

**Claude-friendly features** (a group, the user's call 2026-10-19): Space Command working well beside Claude Code sessions in the same repos.

- [ ] Stretch: links in an opened copy's preview underline on hover, which needs an AppKit text view for the preview (question 6, the user, 2026-10-19: start without).
- [ ] Q&A for triage lists (the user, 2026-10-21, question 63): a list of leads or items to sort, each "Interested or dismissed?", sits between questions and a CSV of tasks. Q&A handles it today, but a recommendation for named options isn't read, and the shape may want its own tuning. The user is pondering it; nothing sent
- [x] Search or filter Today (the user, 2026-10-22): with many projects it runs long. Search came with the filter bar (0.123.0); its choices are decided: All, Top, Drafts, New and Stale, with Stale's Snooze All and Squash Stale (the user, 2026-10-28, questions 23–36; round 3 of `mocks/today-filters.html`, `docs/design/tasks.md` › Today's filters). Built in 0.136.0 (1b6a92a2, T147).
- [ ] Blogging systems other than Hugo (the user, 2026-10-22): post 1.0; Posts and the welcome's defaults assume Hugo today.
- [ ] Images and files on the Clipboard tab (the user, 2026-10-19, queued for later): today only text is listed.
- [ ] Questions from a session, answered in the panel: sending answers straight to the session (a file it reads, or a message), after the clipboard round trip, which moved to Small work as Q&A (2026-10-20)
- [ ] Send to a running Claude Code session through a channel (the user, 2026-10-22: post 1.0). Channels are Claude Code's documented way for an outside app to push a message into an open session (research preview, https://code.claude.com/docs/en/channels): a small MCP server declares `claude/channel`, listens on localhost, and forwards what the app posts as a `notifications/claude/channel` event. The cross-session sockets the sessions use among themselves aren't a supported entry point for other apps. It would carry Q&A answers (the item above), a task or a copy sent to the session working in that project, and the "user ticked this" notes. Limits to design for: the session must be started with the channel loaded (`--dangerously-load-development-channels` for a custom one, interactive only), needs claude.ai or Console auth, Team and Enterprise admins must allow channels, messages arrive only while the session is open, and the server must check who's sending. Smart, not presumptuous: nothing goes to a session without the user picking it.
- [ ] Claude knows the user's own edits made in Space Command (idea, 2026-10-19). The user tracks progress in the app, so ticking a box or adding a task writes `PLAN.md`, `BUGS.md` or `TODO.md`, and a Claude session then finds uncommitted changes it didn't make and doesn't know whether it may commit them. Space Command already keeps an undo journal of every write; let a session read it, so it can tell "the user ticked this in Space Command" from "another session is mid-edit". Decided 2026-10-19 (question 70): the app keeps a log of its writes app-side, never in the repo; a small command prints the recent ones for the current folder (`sc writes --since 1h`), and nothing when there are none; a Claude Code hook runs it at session start (or before each prompt), so a session sees "the user ticked 2 boxes in PLAN.md 10 minutes ago" at no cost when nothing changed. An MCP server comes later, if questions-in-the-panel and the reveal link need a session to talk back to the app. Until it's built, a `CLAUDE.md` rule covers this repo.
- [ ] A session points the user at an item in the panel, through the `spacecommand://reveal` link (built for obsidian-command in 0.72.0)

- [ ] Space Command for VS Code (the user, 2026-10-28, `mocks/settings-integrations.html`): an extension approximating the Obsidian plugin, wrapping its pure modules (`tags.ts`, `blocks.ts`, `blockOps.ts`, `lineOps.ts`, `landing.ts`, `mentions.ts`): the tag commands, Quick Add, `#` and `@` completions, heading progress and Sort as CodeLens, Move TODO, Open in Space Command. Marketplace and Open VSX (Cursor, VSCodium), its own folder (`integrations/vscode/`) and session. Started 2026-10-28 with its own session, ahead of 1.0 (`docs/design/vscode-command.md`). Its row joins Settings › Integrations once it exists. Later (the user, 2026-10-28): the current focus in VS Code's status bar, once the app and the extension can talk, which needs Mac app work.

**Other ideas**

- [ ] Onboarding inside the panel, after review (moved from Phase 15, 2026-10-27)

- [x] Built from here (squashed): resetting a test file for a new round and three-state test boxes (0.89.0–0.90.0, `mocks/test-rounds.html`); Today's budget, a few rows per group with "N more" (0.80.0); the focus queue's peek, ‹ › on the card with Skip until tomorrow (0.118.0, T111, `mocks/focus-queue.html`, `docs/design/focus.md` › Peek and skip); and focusing a group of tasks: sections and files (0.113.0, T103), Focus Project and Focus Phase with whole-file and project focus kept by the app (0.115.0, T109, question 85), and tag levels with an H1 kind tag file level (0.116.0–0.116.1, T110, question 110). Left: hand tests T103, T109–T111.


- [ ] Auto-squash finished phases in a plan file (the user, 2026-10-19, question 4): once a phase is all done, the app offers to fold its done items into one squashed line (`- [x] <Phase> done (squashed; …)`, as `PLAN.md` does by hand), showing the folded text first, written through the Writer, with ⌘Z. Offered, never done on its own (Core principle); playtest decides whether a setting can make it automatic. Mock first

- [ ] Tray popover, out of scope since 2026-10-16: focus, the next few items by priority, one "needs a look" health row, and the header ⋮. Its design stays in `docs/design/panel.md`.
- [ ] Tray only: a setting that makes the tray popover the app's only window, with no panel
- [ ] Once the tray is back, a setting for what a left-click on the menu bar mark opens: the panel (as now) or the tray's Today drop-down. Playtesting decides the default (see `docs/design/playtest.md`)
- [ ] Rename a project: a name option when adding a folder (and later in Settings › Folders), so a project shows under a name other than its folder's (`warped-space-command` as `space-command`), without renaming the folder. The name is kept app-side, both `#tag`s are read (the old as an alias), new tags use the new name, and files are never rewritten (decided 2026-10-18)
