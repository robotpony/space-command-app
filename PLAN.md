# Plan

Functionality first. Build the major components underneath, then a first usable slice, then the app one tab at a time in priority order, then finish: teaser site, onboarding, docs, testing, review, and the launch site.

- **Components (phases 2–6):** the engine and the shell, built without designing any tab's features. A phase is done when its tests pass, not when something shows on screen.
- **First light (phase 7):** a wide, rough slice through the engine and the shell on real folders, to test assumptions end to end before the tabs are finished.
- **Tabs (phases 8–13):** each tab is a vertical slice, built from its mock through to the parts of Settings it needs. A tab ships when it works against real folders. A tab whose design is incomplete starts with a mock. Each tab gets a solid pass, one at a time; only complex or less important items are deferred, and they're picked as we go rather than planned ahead (2026-10-16).
- **Finishing (phases 14–20):** in launch order.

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

## Small work, by area

Smaller features and open bugs from Phases 6–13, gathered by area (2026-10-17) so each group can be built and tested together. Bigger features stay in their phases. Playtests stay in their phases and in `docs/design/playtest.md`.

- [x] Done (squashed; 0.34.0–0.101.1, details in `CHANGELOG.md`, the design log and git history). The order of work ran as chunks 1–17 (2026-10-19), each built by the coder with a playtest after: the Tasks list fixes, Clipboard's long copies, Unindent and Unwrap, the Tabs and scope menus with their Show submenus, About and Settings fixes, Quiet Mode, the HIG menu pass, Snooze toggling, live submodule refresh, Today's p0 card with the dot's tooltip and switch, Claude Code copies, the Debug usage log, Today judging tasks by their line, the Obsidian reveal link, plan phases that open in place, tags in alt text and links skipped, and the Settings › Hugo Sites tab. The help followed each chunk (help at 0.72.1, deployed in f2df52b, tag deploy-2026-10-19-6). Then: Show by kind or by file (0.76.0), "No health signals yet" (0.76.1), Obsidian's fallback and its download link in Settings (0.77.0), Settings › Tasks' task files (0.78.0), the Clipboard naming pass and its chips on one line (0.79.0), the tile's trash and Q&A (0.81.0–0.84.0), Q&A's pencil (0.83.2), the menu bar icon setting (0.82.0), the stoplights (0.86.0), the Settings regroup (0.87.0), one-entry-a-line ignores (0.100.0), Add Task with room (0.101.1), and tags kept in a row's text where written, `#todo` included (0.106.0–0.106.1, question 40, T79). Every question waiting on the user up to question 85 is answered and recorded there.

**Wrapping up (the user, 2026-10-19).** Not a deadline: the user will say when it's close. Finish the open items below cleanly, with nothing half-built, so a few weeks of playtesting can start from a settled build. No rush: the user can wait a few weeks to release, which may be simpler once back at the home office (question 74).

Open (commander and user, not the coder yet):

- [ ] Motion: the design log's rules in one place (system springs, Reduce Motion fallbacks), then review its proposed rows in the running app with the user and settle each one. Decided from the descriptions (the user, 2026-10-20, questions 95–101; `docs/design/motion.md`), sent to the coder; a look in the running app once built. Rules (the `Motion` enum, `Palette.swift`) and 95–100 built in 0.83.3. The rest built in 0.101.0 (101, file-change arrivals, leaving a view, idea ring to box; the pulse was in 0.91.0). Left: the review in the app with the user (T70), last: once every other open item and bug is closed (the user, 2026-10-22, question 13)
- [x] Copies are squashed like finished tasks (the user, 2026-10-25; `docs/design/clipboard.md` › Squash replaces Clear): each copy rolls off after the squash delay, the ⋮'s Clear Clipboard History becomes a matching Squash item, and the Squash done items setting is reworded to cover copies. Decided (questions 94–97): copies' own delay (the next day by default); the newest, an opened tile and an unanswered Q&A copy stay; Squash Copies; one Squash group in Settings › General. Sent to the coder
- [ ] Revisit the activity sparklines (the user, 2026-10-21): the board's bars and the health card's "Active today" row. Today they're always eight weekly bars, and quiet weeks are 2 pt Overlay stubs that vanish on the card, so a young project shows one bar and it isn't clear what the line is. Let the span follow the project's age, picked automatically: 1 week (daily bars), 1 month (weekly), 3 months (weekly or fortnightly), so early progress shows while a project is new and ongoing progress once it's older. Open points: what each span's bars count, whether a light week still shows beside a busy one (a square-root scale), how quiet slots show (Faint rather than Overlay), and how the span is labelled (the tooltip, "Activity, last 8 weeks", at least). Mock first. Replaces questions 73–74.
- [ ] Review the panel's type sizes, once onboarding's is done (the user, 2026-10-22): the same check against Settings' 14 pt, row by row.

## Phase 14 · Teaser site

- [x] Teaser done (squashed): designed, deployed to space-command.ca with `/preview` and `/deploy`, the icons and the host's own files handled, Follow along pointing at the Space Command series on warpedvisions.org, the palette's social image, real light and dark screenshots from the demo world (`tools/demo-world.sh`, `tools/screenshots.sh`, live deploy-2026-10-17-3), three tabs in the shots, the privacy page live at `/privacy.html`, and `/changelog/` built from `CHANGELOG.md` (2026-10-21). Filed here too: rows and Today keep file order (0.88.1, 0.88.3) and Show in Dock's dropped Settings window and badge (0.88.2, passed T28).
- [ ] Publish the series' first post on warpedvisions.org after the warped updates (the link 404s until then)
- [ ] More teaser-line variants for the palette image (2026-10-17, content session)

## Phase 11 · Posts tab

Moved after the teaser site (the user, 2026-10-20): the Posts tab's later work waits until then, keeping its number so references to Phase 11 still hold.

- [x] Done (squashed; 0.31.0–0.107.2; `docs/design/posts.md`): config-folder detection, Show Posts per site, All sites and one site, rows with the section and the draft's note, click to expand, double-click to open, Publish and Unpublish, sites that are projects shown without asking, and the one-site header. Then Preview, the tape deck on each site header running `hugo server -D -F` (0.91.0; future-dated posts since 0.101.1); New post (0.92.0); Post detail (Read) dropped for the expanded row (question 31); the year row on one line (0.101.2, T72); tasks in a post and a post (any file) as the focus by a bare `#focus` line (0.102.0, T73); New post's row redesigned in Add Task's shape, the path under the field (0.102.3, T75); `#focus` in a post's title (0.103.0, T76); Preview on Tasks, on the focus card, the site's group header while running and its project card (0.105.0, T78, questions 32–34); a post's detail as a scope of its own, `<site> Post` in the header, the title and Preview on the card's first line, the front matter in the card (0.104.0–0.107.2, T77, T81, T83, questions 35–38, 41); and a post's focus ending on Publish or by the user, with Publish and End Focus (0.107.0, T82, question 42).

Open:

- [x] A post's focus card: a click opens the post's detail, with no Preview on the card (the user, 2026-10-23, question 44; built in 0.107.3, T84)
- [x] Tasks kept in HTML comments (`<!-- #todo … -->`) read without `<!--` and `-->` (the user, 2026-10-24; built in 0.112.4, T99 passed)
- [x] Ticking a task kept in an HTML comment in a post deletes it, ⌘Z restores it (the user, 2026-10-24, via the coder; `docs/design/posts.md`; built in 0.112.6, T101)
- [x] Live drafts: a draft whose page is built in the site's `public/` gets a third mark, the Sage ring with an Oak half dot inside, and "live" on its expanded row (the user, 2026-10-26; `docs/design/posts.md` › Live drafts; `mocks/live-drafts.html`) (0.117.0)

## Phase 15 · Onboarding

Waits until the tabs have been playtested.

- [x] Done (squashed; 0.95.0–0.100.3; `docs/design/settings.md` › Onboarding): the first run mocked; the welcome window, E (folders, defaults, the count, a key away; question 67), a bare window like About, offering two ways in (a folder of projects, or projects one at a time); Settings › Folders listing each folder's projects to review and leave out, grouped by parent folder with Leave Out for the group (question 71, T58); the tour project with its Tour done card (0.95.0); the first scan's wait with its progress line, tips that wrap and a More tips link; onboarding's type at Settings' sizes; Settings as a sidebar of panes at one window size, ignores edited in place, followed symlinks in Watched folders, glyph tooltips, bolder sidebar icons and no disclosure triangles (0.97.0–0.99.3); Settings › Licence saying what the build is (0.100.0); the scope menu's Show under the fixed options (0.100.2, T68); and the one focus rule, every window of ours activating the app first in both modes (0.100.3, to confirm in T69).
- [ ] Later, after review: consider onboarding inside the panel

## Phase 16 · Docs

- [x] Done (squashed): docs reorganised into `docs/` (2026-10-17: the design log by area, `docs/architecture.md`, task files at the root), and help screenshots from the demo world (content session, 34f8319: `tools/screenshots.sh help`, the `--help-shots` overlay, `![alt](shot:<name>)`); the user guide, covered by `docs/help/` (question 29); and the privacy policy, live at space-command.ca/privacy.html since deploy-2026-10-17 (question 28).
- [ ] Help for custom task formats (Settings › Tasks' + sheet): the one user-guide topic `docs/help/` doesn't cover yet. Content session
- [ ] README rewritten for users, and `CHANGELOG.md` brought up to date

## Phase 17 · Testing

- [x] Usage log, Debug only (0.71.2; decided 2026-10-19, question 86): count each menu item, row choice and button the user picks, app-side (Application Support, never in a repo, never sent), with a Debug flag to print the counts; built only under `#if DEBUG`, so release builds have none of it. Used to back decisions like the row menu's order (question 81)
- [ ] Settings rationalised before 1.0 (the user, 2026-10-21): balanced now after the 0.87.0 regroup, but it keeps growing (Show over full-screen apps is the latest). Review every setting with the usage log's counts: combine, move to a default, or cut; and the language of every label and note (asked 2026-10-19; each pane's size and grouping settled in 0.97.0–0.99.0)
- [ ] Remove the usage log entirely before the 1.0 release, code and stored counts alike (question 86; check in Phase 19 · Review)
- [ ] Long playtest on real roots across all tabs. Work through `docs/design/playtest.md`, and log findings in `BUGS.md`.
- [ ] Performance: idle CPU, first scan of about 200 repos, relaunch replay. The background benchmark and idle check sent to the coder 2026-10-21 (question 39), while the user runs the hand tests. Expanded 2026-10-18, after the user saw occasional lag in the Debug build:
  - First, compare with a Release build on the same folders: if the lag goes, it's mostly the Debug build's unoptimized Swift (SwiftUI diffing, parsing and GRDB run several times slower at `-Onone`); if it stays, profile it in Instruments (Time Profiler, SwiftUI, Hangs) and log what's found in `BUGS.md`.
  - [x] Background: built 2026-10-21 (`Tests/SpaceCommandIndexTests/PerformanceTests.swift`, `tools/bench.sh`), all within budget. First scan of 200 repos (1,320 items): 0.85–0.95 s in Release (budget 3 s), 1.4–1.6 s in Debug. Idle: 0.2–0.5 ms of CPU over 3 s (budget 30 ms), no change notices. One changed file: only its record changes, one path read, no full walk. The index is only about 1.6× slower in Debug, so the Debug lag is more likely SwiftUI at `-Onone`: the UI half below is where to look
  - [ ] Search under a second, every keystroke (the user, 2026-10-24, question 60): 0.112.1 takes about 3 s in Debug and 2.4 s in Release to lay out the first character's ~950 matches on the user's ~1,000 items, "just barely usable". The bar: subsecond for any query on about 4,000 items, in Release and close to it in Debug. Dig in properly: why a row still costs ~2–3 ms to lay out (TaggedText's chips and `ChipRenderer`, the row's other views), drawing only the rows on screen (lazy stacks, keeping arrow-key scrolling to the selection), capping matches per group, and starting from the second character; measure each with the `--snapshot --search --query` timing and Instruments, then pick. `BUGS.md` › Search has the profile so far. Sent to the coder 2026-10-25 (question 69), with the user's calls (questions 72–74): a debounce of about 80 ms is fine on top of a real fix (under 200 ms reads as instant, more so if each keystroke gets faster); every match stays scrollable, with no "N more" cap, since lazy rows draw as you scroll; and plan for 4,000 items while keeping a scan and search of 100,000 reasonably quick, so the filter (0.05 s a keystroke at 1,000 items in Release) needs a plan too. Neither a cap nor a later first character counts as the fix. The coder reports one table of timings (1k, 4k, 100k; Release and Debug) before anything lands, with a 4k benchmark and its budget added to the performance tests. The user's own Release timing (2026-10-25, `/debug-release` on real folders, with the coder's uncommitted work in it): the first character about 4–5 s, each later one about half the one before, each deletion slower again, and rows drawn over each other; "100x too slow". The real target is about 40–50 ms a keystroke on ~1,000 items in Release, typing and deleting alike; 1 s was the ceiling. **0.113.6–0.113.8 (the coder, 2026-10-26, question 89):** the list is drawn lazily as one flat list of lines (0.113.6), then 0.113.8 draws a line's chip backgrounds then all its words in one draw (the biggest gain, pixel-identical), gives each row one shared reference to the list, and matches by file and line. Settled ms on the user's index (Today, 380×900, -O), 0.113.6 → 0.113.8: s 104–122 → 75–105; se 81–88 → 37–59; sea 52–68 → 43–56; back to se 93–104 → 48–67; back to s 111–122 → 60–79. With rows blank a keystroke still costs about 45 ms: the list build is 3–8 ms, once a keystroke; the lazy stack estimating heights and diffing about 1,000 lines' ids about 20%, Core Animation's commit about 10%, hosting layout about 8%, the rest under 1% each. With real rows, text for the ~30 visible rows is about 35%. The coder's next steps, in order: (1) a cheap precomputed id per line; (2) give the stack about the first 200 lines and add the rest as you scroll near the end, every match still reachable (question 73), approved by the user, 2026-10-26, question 98: "fairly standard for Swift apps"; built in 0.114.1 with (1): the first 200 lines, 200 more as the end nears, starting over on a scope, search or Show change, and an arrow key past the laid-out lines adds up to that row plus 50; (3) the list build off the main thread, latest query winning (question 74). Squash Copies goes first, then (1). **0.114.1 (2026-10-26)**, settled ms, 0.113.8 → 0.114.1 ("s" now 820 rows): s 75–105 → 52–75; se 37–59 → 45–58; sea 43–56 → 47–55; back to se 48–67 → 54–63; back to s 60–79 → 62–75. Option 1's gain was within noise. What's left is mostly text layout of the ~30 visible rows; (3) remains. **Acceptable for now (the user, 2026-10-26):** "Performance sounds acceptable now, we re-evaluate before release once coder is complete anything that it needs to wrap that work up." The coder wraps up, then search is timed again before release. Also decided (question 101, yes): arrowing up scrolls the selected row clear of the fade under the pinned card. Built in 0.114.3. **Wrapped up (2f77ed6):** the experiment switches are out; `--search-bench` and `--press` stay for the pre-release timing. Moving the list build off the main thread (3, question 74) waits for that timing, and is done only if a larger index needs it: on the user's index the build is 3–8 ms of each keystroke's 50–75 ms.
  - UI: signposts around the list build, search filtering and the completion hold, and a scripted run (scroll, search, tick, switch scope) under `xctrace` on the demo world, reporting hitches and main-thread time; budgets set from the first runs.
- [ ] Accessibility: VoiceOver, keyboard-only use, Reduce Motion, light mode contrast, and the menu bar mark under Increase Contrast, Reduce Transparency and tinted wallpapers
- [ ] Writer under real editors saving at the same time. Offscreen half done (f5b83d2: safe saves, replaced files, undo); the real-editor half is hand test T113 (Obsidian, VS Code, iA Writer)

## Phase 18 · Licensing

The alternative to the App Store: a licence key bought from space-command.ca and entered in Settings. Keep it as standard as possible, so it works the way people expect from other indie Mac apps. The demo is limited in scope, not time, and it's kind: the app is useful without a licence, nothing is ever locked or lost, and it doesn't nag (see Principles in `docs/architecture.md`). The research items are for the agent and the user alike. The design and its build order live in `docs/design/licensing/` (`proposal.md` for the whole proposal, `plan.md` for the step detail, and `README.md` as the folder's guide), owned by the "space-command license agent" session; its proposals (2026-10-19) wait on the user's answers. That session builds the licence library itself, not only its design (the user, 2026-10-19, question 2). The user approved the approach and the plan (2026-10-19: "approach looks good, plan looks good"), covering `proposal.md` and `plan.md`; the proposal's questions stay open except 12, which that session settled by building `SpaceCommandLicence` and `sc-licence` itself. **Restarted 2026-10-21 for a keyed beta** (the user, through the licence agent; `docs/architecture.md` › A keyed beta first): the build resumes at `plan.md` step 2, with beta keys made by hand; Paddle and the keys.space-command.ca signer (step 5) wait. It was deferred on 2026-10-19 and restarts fresh: the old uncompiled drafts are in `~/.Trash/SpaceCommandLicence-drafts-2026-10-19` if wanted.

Keyed beta, in this order of work:

- [x] Done (squashed; 0.94.0–0.100.0; `docs/design/licensing/`): `SpaceCommandLicence` and `sc-licence` (licence agent, 4c23ba3, 110ae98, 24 tests); the app side, Settings › Licence with Licensed and Beta, beta expiry and the read-only banner (0.94.0, T51–); `tools/release.sh` with `dry-run` (0.94.0, T54); and alpha expiry, 14 days from the build date (0.100.0, `--alpha <days>`). Folded in (question 27, 2026-10-23): the key research (Ed25519, checked offline with the shipped public key), the Settings › Licence mock (`docs/design/mocks/licence.html`), the licence mechanism (verify, store, unlock with no relaunch), and beta expiry (30 days from the build date, read-only after, a beta key needed).
- [ ] The user runs `sc-licence keygen` once, backs the private key up with `export`, and the published public key is committed (the licence agent walks through it)
- [ ] Unlisted beta page on space-command.ca and a tester note (how to install, report by email or Slack): content session
- [ ] Name the Slack channel on warpedvisions.slack.com (`#space-command-beta` proposed)
- [ ] Move the feed to `https://space-command.ca/appcast.xml`, backing up the Sparkle EdDSA key first (needed for the beta)

Paid launch, after the beta (grouped 2026-10-23, question 30):

- [ ] Answer the licensing proposal's open questions (1–11; 10 answered 2026-10-21: a beta without a key is read-only; `docs/design/licensing/proposal.md`, with the mock `docs/design/mocks/licence.html`). The approach and plan are approved (2026-10-19)
- [ ] Research: how indie Mac apps sell direct today. Compare merchants of record (Paddle, Lemon Squeezy, FastSpring) and Stripe with its tax add-on, for a Canadian seller: sales tax and VAT, fees, built-in licence keys, webhooks, refunds, and the checkout's look.
- [ ] Research: the demo's limit. Candidates: one folder, a few projects, or one tab's worth of features. It must leave the app useful, and reaching it must never hide or lock anything already shown.
- [ ] Pricing details, within the direction (one-time, $10 for one person and $50 for a team, decided 2026-10-16): the currency, what a key covers (major versions, number of Macs), a team's size, and whether education or kid pricing happens
- [ ] Updates move to the Licence tab (the user, 2026-10-19, for later): Settings › General's Updates (check automatically, the version, Check Now) join Settings › Licence, as "Licence and Updates" or similar. Both are about which build you have and what it's allowed: a key covers versions, an expired beta asks for an update. The App Store build has neither keys nor Sparkle, so it drops the whole tab rather than parts of General (`docs/design/settings.md` › Updates)
- [ ] Buy page on space-command.ca: checkout, the key on the thank-you page and by email, and Find My Key for a lost one. Where keys are signed (the merchant's own keys, or a small webhook holding the private key) follows from the research. The site is static today. Decided 2026-10-20: keys are signed by one PHP script on its own vhost, keys.space-command.ca, with no database (`docs/architecture.md` › Platform)
- [ ] Tests: valid, tampered and wrong-product keys, a key from a later version, and the demo limit

## Phase 19 · Review

- [ ] Code review and security review of the whole app (deferred here, decided 2026-10-18; today's work had its own review)
- [ ] Every inference visible and overridable, nothing written without the user's say
- [ ] Licensing: the key check and the buy page in the security review
- [x] Doc pass on what the app reads (question 6): the privacy page and the teaser's "Nothing leaves your Mac" line cover "Keep copies while the panel is closed" (b1d242e, deploy-2026-10-21-3)
- [ ] Name check: keeping "Space Command" (decided 2026-10-17). A cursory search found no live project or mark it would disrupt: the namesakes are US Space Command, a Python satellite tool (`space-command` on PyPI) and old games; a "SpaceCommand" desktop manager has no repo or download behind it; the one USPTO "SPACE COMMAND" record (Zenith, Reg. No. 1337635, likely the TV remote) was cancelled in 2006. Left before 1.0 or an App Store listing: a direct search of USPTO (tmsearch.uspto.gov) and CIPO for live "space command" marks in classes 9 and 42
- [ ] Release readiness: Developer ID signing, notarization, the Sparkle appcast, update checks opt-in through Sparkle's first-run question, sending only the version (`SUEnableSystemProfiling` off), privacy manifest, the privacy page (`docs/design/mocks/privacy.html`; signed off and live at space-command.ca/privacy.html, deploy-2026-10-17), screenshots (real ones replace the teaser's HTML panel, Phase 14), download page copy

## Phase 20 · Launch site

- [ ] Grow the teaser into the full site: features, screenshots, docs, privacy policy
- [ ] Add the download link, on the site and in the setup help (`docs/help/setup.md`, decided 2026-10-18, question 29). The appcast's move is Phase 18's, for the beta.

**Search and sharing (reviewed 2026-10-18; to settle with the user once the www redirect is tested)**

- [x] Done (squashed; b1d242e, deploy-2026-10-21-3): the www redirect (301), canonical links, `robots.txt` and `sitemap.xml` from `tools/deploy.sh`, a specific home page title and description, Open Graph and Twitter tags with the social image, a `WebSite` JSON-LD block (`SoftwareApplication` waits for launch), a 404 page in the site's style, and help descriptions per doc.
- [ ] Changelog to releases only (the user, 2026-10-21, question 14): `/changelog/` lists every build while the site is a teaser, and releases only once the app is released on the site. The trim is done early (the user, 2026-10-24, via the content session): entries are written for users now, to `docs/changelog-style.md`, with provenance (questions, `BUGS.md` references, debug flags) in commit messages, so the user can judge the page before launch. Left for launch: listing releases instead of builds
- [ ] Google Search Console and Bing Webmaster Tools: verify the domain by DNS TXT and submit the sitemap (the user's accounts)
- [ ] Lighter screenshots: WebP in the existing `<picture>`, `loading="lazy"` below the fold, and a long cache for `shots/` and the icons (now `max-age=600`)
- [ ] Links in: the warpedvisions.org series and the repo's README link the site; at launch, AlternativeTo and MacUpdate listings

## Helper · obsidian-command

An optional download for Obsidian: warped-command cut down to authoring help (tags, dates, checklists), replacing `warped-todo` in place. Named ␣⌘ Space Command for Obsidian (id `space-command`) since its 1.0.0, in `obsidian/` in this repo since 2026-10-20 (folded in with `git subtree`; its own `obsidian/CLAUDE.md` covers building it). Version 1.1.0 is published at space-command.ca/help/obsidian/. Design in `docs/design/obsidian-command.md`. Not on the launch path.

- [x] Done (squashed; `docs/design/obsidian-command.md`): the keep/drop list settled and forked to the plugin's repo (2026-10-19); Space Command's side, the `spacecommand://reveal` link and opening vault notes through the plugin (0.72.0); the plugin stripped to authoring help with Space Command's tag rules; Space Command for Obsidian 1.0.0 released with its zip and install steps (2026-10-20), its hand tests run (W1–W15, T15); the download page live (deploy-2026-10-20, 1.1.0); and the plugin's repo folded into `obsidian/` with `git subtree` (questions 23, 47, 91).

## Future

Ideas past launch, not yet scheduled.

**Claude-friendly features** (a group, the user's call 2026-10-19): Space Command working well beside Claude Code sessions in the same repos.

- [ ] Stretch: links in an opened copy's preview underline on hover, which needs an AppKit text view for the preview (question 6, the user, 2026-10-19: start without).
- [ ] Q&A for triage lists (the user, 2026-10-21, question 63): a list of leads or items to sort, each "Interested or dismissed?", sits between questions and a CSV of tasks. Q&A handles it today, but a recommendation for named options isn't read, and the shape may want its own tuning. The user is pondering it; nothing sent
- [ ] Search the clipboard history (the user, 2026-10-19, queued for later).
- [ ] Search or filter Today (the user, 2026-10-22): with many projects it runs long.
- [ ] Blogging systems other than Hugo (the user, 2026-10-22): post 1.0; Posts and the welcome's defaults assume Hugo today.
- [ ] Images and files on the Clipboard tab (the user, 2026-10-19, queued for later): today only text is listed.
- [ ] Questions from a session, answered in the panel: sending answers straight to the session (a file it reads, or a message), after the clipboard round trip, which moved to Small work as Q&A (2026-10-20)
- [ ] Send to a running Claude Code session through a channel (the user, 2026-10-22: post 1.0). Channels are Claude Code's documented way for an outside app to push a message into an open session (research preview, https://code.claude.com/docs/en/channels): a small MCP server declares `claude/channel`, listens on localhost, and forwards what the app posts as a `notifications/claude/channel` event. The cross-session sockets the sessions use among themselves aren't a supported entry point for other apps. It would carry Q&A answers (the item above), a task or a copy sent to the session working in that project, and the "user ticked this" notes. Limits to design for: the session must be started with the channel loaded (`--dangerously-load-development-channels` for a custom one, interactive only), needs claude.ai or Console auth, Team and Enterprise admins must allow channels, messages arrive only while the session is open, and the server must check who's sending. Smart, not presumptuous: nothing goes to a session without the user picking it.
- [ ] Claude knows the user's own edits made in Space Command (idea, 2026-10-19). The user tracks progress in the app, so ticking a box or adding a task writes `PLAN.md`, `BUGS.md` or `TODO.md`, and a Claude session then finds uncommitted changes it didn't make and doesn't know whether it may commit them. Space Command already keeps an undo journal of every write; let a session read it, so it can tell "the user ticked this in Space Command" from "another session is mid-edit". Decided 2026-10-19 (question 70): the app keeps a log of its writes app-side, never in the repo; a small command prints the recent ones for the current folder (`sc writes --since 1h`), and nothing when there are none; a Claude Code hook runs it at session start (or before each prompt), so a session sees "the user ticked 2 boxes in PLAN.md 10 minutes ago" at no cost when nothing changed. An MCP server comes later, if questions-in-the-panel and the reveal link need a session to talk back to the app. Until it's built, a `CLAUDE.md` rule covers this repo.
- [ ] A session points the user at an item in the panel, through the `spacecommand://reveal` link (built for obsidian-command in 0.72.0)

**Other ideas**

- [x] Built from here (squashed): resetting a test file for a new round and three-state test boxes (0.89.0–0.90.0, `mocks/test-rounds.html`), and Today's budget, a few rows per group with "N more" (0.80.0).

- [ ] Auto-squash finished phases in a plan file (the user, 2026-10-19, question 4): once a phase is all done, the app offers to fold its done items into one squashed line (`- [x] <Phase> done (squashed; …)`, as `PLAN.md` does by hand), showing the folded text first, written through the Writer, with ⌘Z. Offered, never done on its own (Core principle); playtest decides whether a setting can make it automatic. Mock first

- [x] See the focus queue: the whole queue in order, from the card's "1 of N" (a click opens it), with each item's project and a way to reorder (Focus Now, Focus Next). Mock first (user request 2026-10-18, `docs/design/focus.md`; again 2026-10-21: see the queue, or step through it on the card, "1 of 3" → "2 of 3" and so on, as a carousel. Stepping only changes what the card shows; nothing is written; again 2026-10-26, with skip: mocked in `docs/design/mocks/focus-queue.html`; decided A, ‹ › on the card, plus Skip until tomorrow, `docs/design/focus.md` › Peek and skip; built in 0.118.0, T111)
- [ ] Focus the failed tests: when a test section or file focus ends with failures, the "what's next" offer adds Focus the N failed tests, a focus on just those, kept across New Round until they all pass (the user, 2026-10-25, questions 64 and 67; `docs/design/focus.md`)
- [ ] Focus a group of tasks (built in 0.115.0, T109: Focus Project, Focus Phase, whole-file focus kept by the app; tag levels in 0.116.0, T110, an H1 kind tag file level in 0.116.1 (question 110, B); the user, 2026-10-21; sections and files decided 2026-10-24, questions 50–52, `mocks/focus-a-block.html`; sections and files built in 0.113.0, T103; a project's whole group, and PLAN.md phase lines, mocked 2026-10-25 in `mocks/focus-a-group.html`, questions 76–80): right-click a group's or section's header for Focus, which queues its open tasks as one focus. To settle in a mock: whether it writes `#focus` to the `###` heading (a tagged section's existing heading focus) or to each line, what the card shows for a group, and where a project's group header (not a heading in a file) writes. Mock first, with the queue view above (`docs/design/focus.md`). Whole-file and project focus kept by the app, nothing written, as question 85 decided (0.115.0); the help still describes 0.114.0's written `#focus` line until its next pass. Left: hand tests T109 and T110.
- [ ] Tray popover, out of scope since 2026-10-16: focus, the next few items by priority, one "needs a look" health row, and the header ⋮. Its design stays in `docs/design/panel.md`.
- [ ] Tray only: a setting that makes the tray popover the app's only window, with no panel
- [ ] Once the tray is back, a setting for what a left-click on the menu bar mark opens: the panel (as now) or the tray's Today drop-down. Playtesting decides the default (see `docs/design/playtest.md`)
- [ ] Rename a project: a name option when adding a folder (and later in Settings › Folders), so a project shows under a name other than its folder's (`warped-space-command` as `space-command`), without renaming the folder. The name is kept app-side, both `#tag`s are read (the old as an alias), new tags use the new name, and files are never rewritten (decided 2026-10-18)
