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

- [x] Done (squashed; 0.34.0–0.75.4, details in `CHANGELOG.md`, the design log and git history). The order of work ran as chunks 1–17 (2026-10-19), each built by the coder with a playtest after: the Tasks list fixes, Clipboard's long copies, Unindent and Unwrap, the Tabs and scope menus with their Show submenus, About and Settings fixes, Quiet Mode, the HIG menu pass, Snooze toggling, live submodule refresh, Today's p0 card with the dot's tooltip and switch, Claude Code copies, the Debug usage log, Today judging tasks by their line, the Obsidian reveal link, plan phases that open in place, tags in alt text and links skipped, and the Settings › Hugo Sites tab. The help followed each chunk (help at 0.72.1, deployed in f2df52b, tag deploy-2026-10-19-6). Every question waiting on the user up to question 85 is answered and recorded there.

**Wrapping up (the user, 2026-10-19).** Not a deadline: the user will say when it's close. Finish the open items below cleanly, with nothing half-built, so a few weeks of playtesting can start from a settled build. No rush: the user can wait a few weeks to release, which may be simpler once back at the home office (question 74).

Held for a mock or a check first (commander and user, not the coder yet):

- [x] Menu bar icon setting: Monochrome, Colour, Hidden (only with app mode or a hotkey); mock the Colour glyph first (user suggestion 2026-10-18, `BUGS.md`). Mocked 2026-10-20 (`docs/design/mocks/menubar-colour.html`, `panel.md`); decided 2026-10-20 (questions 80–84), sent to the coder; the Dock badge's scope is question 94 Built in 0.82.0
- [x] Settings › General and Settings › Clipboard have grown too long to take in (the user, 2026-10-20, `BUGS.md`). Think it through, then mock it: what each page holds now, what's rarely changed, and whether to regroup (sections with headers, a new tab such as Appearance or Menu Bar, or an Advanced fold) so each page reads at a glance in a normal Settings window without scrolling far. Re-check the tab order and menu-order rules after. Commander and user first, then the coder. Mocked 2026-10-20 (`docs/design/mocks/settings-regroup.html`, `settings.md` › Settings regroup; B recommended). Decided 2026-10-20: B (questions 6–9), sent to the coder. Built in 0.87.0
- [x] Stoplights on the panel, red and green, on by default as an experiment (the user, 2026-10-20, questions 10–12): red hides, green floats or docks. Mocked (`docs/design/mocks/stoplights.html`, `docs/design/panel.md` › Stoplights); decided 2026-10-20 (questions 14–18: always shown, green floats or docks, "Window buttons", no badge beside them), sent to the coder. Built in 0.86.0, passed T34
- [ ] Motion: the design log's rules in one place (system springs, Reduce Motion fallbacks), then review its proposed rows in the running app with the user and settle each one. Decided from the descriptions (the user, 2026-10-20, questions 95–101; `docs/design/motion.md`), sent to the coder; a look in the running app once built. Rules (the `Motion` enum, `Palette.swift`) and 95–100 built in 0.83.3. The rest built in 0.101.0 (101, file-change arrivals, leaving a view, idea ring to box; the pulse was in 0.91.0). Left: the review in the app with the user (T70), last: once every other open item and bug is closed (the user, 2026-10-22, question 13)
- [x] 0.78.0: Settings › Tasks: task files and their shapes, in this release (the user, 2026-10-19, question 26). Spec proposed 2026-10-20 (`docs/design/settings.md` › Settings › Tasks › Task files); the well-known switches are app-wide (question 50); mocked in `docs/design/mocks/task-files.html` and approved, sent to the coder 2026-10-20 (questions 51–57); it was "needs a short spec first, from the commander (`docs/design/settings.md` › Small Settings items)": edit the root `.spacecommand.toml`'s `[[tasks]]` formats, or pick which well-known files count
- [ ] Revisit the activity sparklines (the user, 2026-10-21): the board's bars and the health card's "Active today" row. Today they're always eight weekly bars, and quiet weeks are 2 pt Overlay stubs that vanish on the card, so a young project shows one bar and it isn't clear what the line is. Let the span follow the project's age, picked automatically: 1 week (daily bars), 1 month (weekly), 3 months (weekly or fortnightly), so early progress shows while a project is new and ongoing progress once it's older. Open points: what each span's bars count, whether a light week still shows beside a busy one (a square-root scale), how quiet slots show (Faint rather than Overlay), and how the span is labelled (the tooltip, "Activity, last 8 weeks", at least). Mock first. Replaces questions 73–74.
- [x] `.spacecommand.toml` lists each ignore on its own line (the user, 2026-10-22): today the app writes `ignore = ["a", "b", …]` on one long line, hard to read or edit in vim. Write a multi-line array, one entry a line, keeping a hand-written file's layout where it can (`ConfigEditor.swift`). Built in 0.100.0
- [ ] Review the panel's type sizes, once onboarding's is done (the user, 2026-10-22): the same check against Settings' 14 pt, row by row.
- [x] Add task needs room (the user, 2026-10-22): the + row is tight and its field feels small, short of padding. Decided (the user, 2026-10-22, question 7): Return adds the task and closes the row, ⌘Return adds it and opens a fresh row, Esc cancels; the field takes the system's text field at its standard size, padded like the rows around it. Mock it first. Mocked (`mocks/add-task-room.html`); decided B, the destination inside the field, no band (questions 10–11); sent to the coder 2026-10-22. Built in 0.101.1

Open:

- [x] Show by kind or by file, 0.76.0 (the user, 2026-10-19, questions 5–7; `docs/design/panel.md` › Show by kind or by file): the Tasks Show submenu becomes All, Tasks, Ideas, then Plan, Tests, Bugs; the tab's second click cycles the first group only; `TESTING.md` read as a well-known task file
- [x] 0.76.1: Health card with a plan but no health signals reads "No health signals yet" rather than an empty body (the user, 2026-10-19, question 24; `docs/design/projects.md` › The health card drops its phase line)
- [x] 0.77.0: Opening a post in Obsidian falls back when the plugin can't take it (`BUGS.md`; decided 2026-10-19, questions 28–29; sent to the coder 2026-10-20, question 15). Its hint links the new download page
- [x] 0.77.0: Settings › Advanced links to the plugin's download page (question 19; with the page above, `Helper · obsidian-command`)
- [x] Naming pass on Clipboard's terms and modes (the user, 2026-10-19): with Unwrap now spacing blocks too, "Unwrap" may become "Auto wrap" or similar. Review every chip and mode name together (Unwrap, Unindent and its three modes, Strip prompts, Verbatim, Typography, Clean Link, Markdown styles), plus Settings › Clipboard, Services and the help, before 1.0. Commander and user first, then the coder. In this release (the user, 2026-10-19, question 27) Decided 2026-10-20 (`docs/design/clipboard.md` › The naming pass; `mocks/clipboard-names.html`), sent to the coder. Built in 0.79.0
- [x] Clipboard's chips fit one line (the user, 2026-10-20): at panel width the row wraps, with Smart Punctuation alone on a second line (Unwrap, Unindent · Flush, Markdown, Plain, Smart Punctuation). Find a scheme that keeps them to one line: shorter names from the naming pass above, modes folded into their chip's menu, or the less-used ones behind a single chip. Mock with the naming pass, since names and fit go together. Built in 0.79.0 as the Format chip; fits one line (the user, 2026-10-20, question 20)
- [x] Clipboard: a trash glyph at each tile's top right, and the Q&A chip for answering a session's numbered questions with Copy Answers (the user, 2026-10-20; `docs/design/clipboard.md` › Remove from the tile, Q&A). Sent to the coder. Built in 0.81.0–0.81.2, and reading terminal copies in 0.84.0
- [x] Q&A's note as a pencil (the user, 2026-10-20): in place of the Note field beside the chips (0.83.0), a pencil glyph that expands into the field when clicked. Decided 2026-10-20 (questions 104–106; `docs/design/clipboard.md` › Q&A's note as a pencil): a written note folds back to a pencil marked as holding text, a question with no chips keeps its field open. Sent to the coder. Built in 0.83.2

## Phase 14 · Teaser site

- [x] Teaser done (squashed): designed, deployed to space-command.ca with `/preview` and `/deploy`, the icons and the host's own files handled, Follow along pointing at the Space Command series on warpedvisions.org, the palette's social image, real light and dark screenshots from the demo world (`tools/demo-world.sh`, `tools/screenshots.sh`, live deploy-2026-10-17-3), three tabs in the shots, and the privacy page live at `/privacy.html`.
- [ ] Publish the series' first post on warpedvisions.org after the warped updates (the link 404s until then)
- [x] Changelog page at `/changelog/`, built from `CHANGELOG.md` by `tools/help-pages --changelog` and staged by `tools/deploy.sh`, with an id per release (`#0-88-3`); About already links it (2026-10-21, not yet deployed)
- [ ] More teaser-line variants for the palette image (2026-10-17, content session)
- [x] Rows keep their file order in a project's sections, priority still first, ideas after tasks (the user, 2026-10-21, questions 6 and 9; `docs/design/tasks.md` › Rows keep their file order). Sent to the coder. Built in 0.88.1, T38
- [x] Today lists its rows in file order too; newness only picks which rows get in (the user, 2026-10-21, question 10). Modes for Today later. Built in 0.88.3, T39
- [x] Show in Dock and app switcher drops the Settings window and the Dock badge (T28, `BUGS.md`). Sent to the coder 2026-10-21. Built in 0.88.2, passed the user's retest (T28, `BUGS.md` › Fixed)

## Phase 11 · Posts tab

Moved after the teaser site (the user, 2026-10-20): the Posts tab's later work waits until then, keeping its number so references to Phase 11 still hold.

- [x] First slice and its follow-ups done (squashed; 0.31.0 on; `docs/design/posts.md`): config-folder detection, Show Posts per site, All sites and one site, rows with the section and the draft's note, click to expand, double-click to open, Publish and Unpublish, sites that are projects shown without asking, and the one-site header.

Later:

Finishing it now (the user, 2026-10-21): Preview first, then New post, each a release with a hand test (questions 31–33; `docs/design/posts.md` › Finishing Phase 11).

- [x] Preview: tape-deck control on every site header, `hugo server -D` run by the app from the login shell's `PATH` (it says how to install `hugo` when it can't find it), the port read from `hugo`'s output, pulsing dot, ■ to stop, Preview on an expanded post, stop on quit, the command in Settings › Hugo Sites. Built in 0.91.0 with question 34's links and log, T46
- [x] New post: + on a site header, sections from the content folders, single file or folder by section habit, `hugo new content` when `hugo` is found, else written by the app through the Writer, ⌘Z removes it; the expanded post's ⓘ with its front-matter. Sent to the coder 2026-10-21 (question 37). Built in 0.92.0, T48
- [x] Post detail (Read): dropped (the user, 2026-10-21, question 31). Preview shows the post rendered; the expanded row is the detail
- [ ] New post's row, redesigned (the user, 2026-10-22): it's tight and awkward as built in 0.92.0. Mock it first.
- [ ] Preview reachable from Tasks (the user, 2026-10-22): starting `hugo server` lives only on Posts, so it takes a tab switch to remember. Ideate where it could sit on Tasks, perhaps near the focus card or a project's active block, then mock.

Posts follow-up (the user, 2026-10-22, playtest while offline):

- [ ] Tasks in a post (decided 2026-10-22, questions 14, 16, 17; `docs/design/posts.md`; sent to the coder 2026-10-22): while reviewing a post, add its to-dos without switching views. The user's vote: they're written into the post's Markdown as a block (a task list), and show when the post's row is expanded on Posts. Open: where the block sits in the post (end of the body, or an HTML comment so it never publishes), its heading, and whether Hugo renders it. Mock first.
- [ ] A post as the focus (a bare `#focus` line at the body's left margin makes any file the focus, finishing with its last task; questions 15, 18–19, 21–23; sent to the coder 2026-10-22, playtest how it feels): some days the focus is writing, so a post can be made the focus, as a task can. Open: what `#focus` means in a post (front matter, or the tasks block), and what ticking it does (publish, or just clear the focus). Follows the tasks block.
- [x] Posts' year row keeps to one line, the rest behind a "…" (the user, 2026-10-22, screenshot). Sent to the coder. Built in 0.101.2 (T72)
- [ ] A post's detail, like a project's: its to-dos, state and links in one view. Revisits question 31 (Post detail dropped 2026-10-21), now that posts carry tasks. Ideate with the two above.
- [x] Preview misses future-dated posts: `hugo server -D` builds drafts but skips posts dated after today (w42's manifesto-and-what-im-about, dated 2026-11-24, 404s at its URL; restarting doesn't help). Fix idea: run `hugo server -D -F` (`--buildFuture`), since a preview is for unpublished work. Small; for the coder (`Preview.swift`). Sent to the coder 2026-10-22 (question 12). Built in 0.101.1

## Phase 15 · Onboarding

Waits until the tabs have been playtested.

- [x] Designed: the first run is mocked
- [x] Welcome window, E (decided 2026-10-21, question 67; `docs/design/settings.md` › Onboarding): folders, defaults, the count ("That's a lot of projects" with Review in Settings…), a key away (hotkey, menu bar icon, Dock, Open at login). Sent to the coder 2026-10-21 (question 72), for the beta. Built in 0.95.0, with the tour (T56, T57)
- [x] Settings › Folders lists each folder's projects, to review and leave out (question 71); needs playtesting. Sent with the welcome window. Built in 0.95.0 (T58)
- [ ] Tour project (`Space Command Tour/` with `TODO.md`, a Hugo section when a site was found), offered and written through the Writer, never recreated; "Tour done" card with Keep Tour · Remove Tour and the setup help link; Remove Tour… in its right-click menu. Sent with the welcome window
- [ ] Onboarding fixes from the user's first run (2026-10-22), to retest once built. The slow Leave Out, − and ignores are in `BUGS.md`, first.
  - [ ] The welcome as a bare window like About, with no standard title bar, and the app's mark leading every step (today it shows only on the first, at 48 pt).
  - [ ] The first scan's wait ("Reading your folders…" with a spinner) was long enough to write a long message: fill it with tips, a short slideshow or an animation, and show progress (folders read, projects found so far).
  - [ ] Leave Out for a whole parent folder, not only a project (an `archive/` holding many): the projects list groups by parent folder, each with its own Leave Out.
  - [ ] Ignores editable in place: today an entry can only be added with + (a folder picker) and removed with −; double-click to edit the pattern, and + could also take a typed pattern.
  - [ ] Settings wide enough to show every tab: at 520 pt its nine tabs (General to Licence) don't all fit the toolbar. Or a sidebar of panes, as System Settings has (the user, question 1).
  - [ ] Symlinked folders folded into the watched-folders list, marked with their own icon, rather than a section of their own.
- [ ] Settings polish from the user's second round (2026-10-22), to retest once built:
  - [ ] A fixed, larger, resizable Settings window that keeps its size between panes, its form scrolling inside, as System Settings does (reverses 2026-10-18's "each tab fits its content"; the per-pane resize came with a delay).
  - [ ] Project rows' repo, vault and site glyphs get tooltips (and accessibility labels) saying which they are.
  - [ ] Sidebar icons: glyphs a little bolder, so a light colour like Sage reads as colour.
  - [ ] A project group has no disclosure triangle: the whole row toggles, and its folder icon says it opens, keeping the icons aligned (the user, question 8; to playtest).
- [ ] The welcome's first step offers two ways to add (the user, 2026-10-22): a folder of projects, like `~/projects`, adding every repo, vault and site inside at once, or projects one at a time, reading only those. One at a time is called out for anyone who'd rather not filter a big folder afterwards. Both use the same picker, and the choice only frames it.
- [ ] Settings › Licence shows the app's state without a key (the user, 2026-10-22; copy approved, `docs/design/licensing/proposal.md` › Already decided). Alpha while `LicenceKeys.published` is empty: "Alpha", with "An early build, for testing. It runs until Nov 5th, 2026, then asks for an update." (build date plus 14 days, formatted as the Beta row's), a What's New… button opening https://space-command.ca/changelog/ (the user, question 6), and the key field below; About reads "Alpha". Demo once a key is published: "Demo" (not "Demo mode": "mode is a programmer word"), "Follows five projects. A licence follows all of them.", Buy… opening https://space-command.ca/buy/, Find My Key… beside Add Licence; About reads "Demo · follows five projects" in Sage, linking here. A beta with no key keeps 0.94.0's read-only banner. Alpha expiry is in Phase 18.
- [ ] Onboarding's type, reviewed (the user, 2026-10-22, playtest of 0.99.3): every step's text reads small beside Settings' (14 pt, following the system's text size since 0.97.0), the tip card's most of all. Check every font in the welcome against Settings' sizes and bring them up to match.
- [ ] The first-scan tip wraps when it runs long, rather than being cut (the user, 2026-10-22).
- [ ] The first scan's tips get a small link to the help site's tips page, https://space-command.ca/help/tips/ (the user, 2026-10-22, playtest of 0.99.5).
- [ ] The first scan's progress line ("13 folders read · 5 projects so far") gets more space above and below it, apart from the subtitle and the tip card (the user, 2026-10-22).
- [ ] The scope menu's Show submenu moves up, right under the fixed options (Today, All tasks, All projects on Tasks; All sites on Posts), with a separator above and below, ahead of the project list (the user, 2026-10-22, question 4). At the list's end it scrolled off a long menu. Quiet (N) stays at the end of the list.
- [ ] One focus rule (the user, 2026-10-22, question 11; `docs/design/panel.md` › One focus rule): any window that takes the keyboard (panel, Settings, welcome, About, open panels and sheets) activates the app first, in both modes, and the special cases come out (the non-activating panel in menu bar mode, 0.95.1's key-without-active). Fixes, to retest: ⌘, in a Release build before Settings has been opened, and the welcome picker's stall (both in `BUGS.md`). Check every first click with another app in front, in both modes.
- [ ] Later, after review: consider onboarding inside the panel

## Phase 16 · Docs

- [x] Docs reorganised into `docs/` (squashed; 2026-10-17): the design log split by area under `docs/design/`, `docs/architecture.md`, task files left at the root, every path updated
- [x] Help screenshots from the demo world (content session, 34f8319): `tools/screenshots.sh help`, the `--help-shots` overlay in `marketing/demo-world/help/`, and `![alt](shot:<name>)` in a help page; the Debug flags they needed came in 0.71.1
- [ ] User guide: tags, task files and shapes, `.spacecommand.toml`, custom formats, updates, and following symlinked folders (offered per link, never on its own)
- [ ] Privacy policy, matching the promise in About
- [ ] README rewritten for users, and `CHANGELOG.md` brought up to date

## Phase 17 · Testing

- [x] Usage log, Debug only (0.71.2; decided 2026-10-19, question 86): count each menu item, row choice and button the user picks, app-side (Application Support, never in a repo, never sent), with a Debug flag to print the counts; built only under `#if DEBUG`, so release builds have none of it. Used to back decisions like the row menu's order (question 81)
- [ ] Settings rationalised before 1.0 (the user, 2026-10-21): balanced now after the 0.87.0 regroup, but it keeps growing (Show over full-screen apps is the latest). Review every setting with the usage log's counts: combine, move to a default, or cut
- [ ] Remove the usage log entirely before the 1.0 release, code and stored counts alike (question 86; check in Phase 19 · Review)
- [ ] Long playtest on real roots across all tabs. Work through `docs/design/playtest.md`, and log findings in `BUGS.md`.
- [ ] Performance: idle CPU, first scan of about 200 repos, relaunch replay. The background benchmark and idle check sent to the coder 2026-10-21 (question 39), while the user runs the hand tests. Expanded 2026-10-18, after the user saw occasional lag in the Debug build:
  - First, compare with a Release build on the same folders: if the lag goes, it's mostly the Debug build's unoptimized Swift (SwiftUI diffing, parsing and GRDB run several times slower at `-Onone`); if it stays, profile it in Instruments (Time Profiler, SwiftUI, Hangs) and log what's found in `BUGS.md`.
  - [x] Background: built 2026-10-21 (`Tests/SpaceCommandIndexTests/PerformanceTests.swift`, `tools/bench.sh`), all within budget. First scan of 200 repos (1,320 items): 0.85–0.95 s in Release (budget 3 s), 1.4–1.6 s in Debug. Idle: 0.2–0.5 ms of CPU over 3 s (budget 30 ms), no change notices. One changed file: only its record changes, one path read, no full walk. The index is only about 1.6× slower in Debug, so the Debug lag is more likely SwiftUI at `-Onone`: the UI half below is where to look
  - UI: signposts around the list build, search filtering and the completion hold, and a scripted run (scroll, search, tick, switch scope) under `xctrace` on the demo world, reporting hitches and main-thread time; budgets set from the first runs.
- [ ] Accessibility: VoiceOver, keyboard-only use, Reduce Motion, light mode contrast, and the menu bar mark under Increase Contrast, Reduce Transparency and tinted wallpapers
- [ ] Writer under real editors saving at the same time (Obsidian, VS Code, iA Writer)

## Phase 18 · Licensing

The alternative to the App Store: a licence key bought from space-command.ca and entered in Settings. Keep it as standard as possible, so it works the way people expect from other indie Mac apps. The demo is limited in scope, not time, and it's kind: the app is useful without a licence, nothing is ever locked or lost, and it doesn't nag (see Principles in `docs/architecture.md`). The research items are for the agent and the user alike. The design and its build order live in `docs/design/licensing/` (`proposal.md` for the whole proposal, `plan.md` for the step detail, and `README.md` as the folder's guide), owned by the "space-command license agent" session; its proposals (2026-10-19) wait on the user's answers. That session builds the licence library itself, not only its design (the user, 2026-10-19, question 2). The user approved the approach and the plan (2026-10-19: "approach looks good, plan looks good"), covering `proposal.md` and `plan.md`; the proposal's questions stay open except 12, which that session settled by building `SpaceCommandLicence` and `sc-licence` itself. **Restarted 2026-10-21 for a keyed beta** (the user, through the licence agent; `docs/architecture.md` › A keyed beta first): the build resumes at `plan.md` step 2, with beta keys made by hand; Paddle and the keys.space-command.ca signer (step 5) wait. It was deferred on 2026-10-19 and restarts fresh: the old uncompiled drafts are in `~/.Trash/SpaceCommandLicence-drafts-2026-10-19` if wanted.

Keyed beta, in this order of work:

- [x] `SpaceCommandLicence` and `sc-licence` (`plan.md` steps 2–3): licence agent. Built 2026-10-21 (4c23ba3, 110ae98), 24 tests; the app links the library
- [ ] The user runs `sc-licence keygen` once, backs the private key up with `export`, and the published public key is committed (the licence agent walks through it)
- [x] App side: Settings › Licence with Licensed and Beta states, beta expiry (`plan.md` step 6), and read-only with a banner asking for a beta key when there's none: coder, sent 2026-10-21 (question 53). Built in 0.94.0 (T51–T53)
- [x] `tools/release.sh`: clean Release build, notarize, staple, zip, `generate_appcast` into the `beta` channel, upload: coder, sent 2026-10-21 (question 53). Built in 0.94.0, with `dry-run` (T54); the first real run is the user's
- [ ] Alpha expiry (the user, 2026-10-22; minor): an alpha lasts 14 days from its build date, as a beta lasts 30, reusing 0.94.0's expiry. The warning starts 3 days out ("This alpha ends Thursday. Update to keep going."); after, it's read-only, showing everything, with "This alpha has ended. Everything still shows; update to make changes." and the update offer. `/debug` builds expire too, 14 days from their build date, since each rebuild restarts the count (the user, 2026-10-22); `--store` runs are exempt. `--alpha <days>` runs as an alpha built that many days ago, as `--beta <days>` does.
- [ ] Unlisted beta page on space-command.ca and a tester note (how to install, report by email or Slack): content session
- [ ] Name the Slack channel on warpedvisions.slack.com (`#space-command-beta` proposed)
- [ ] Move the feed to `https://space-command.ca/appcast.xml` (Phase 20's item, needed for the beta)

- [ ] Answer the licensing proposal's open questions (1–11; 10 answered 2026-10-21: a beta without a key is read-only; `docs/design/licensing/proposal.md`, with the mock `docs/design/mocks/licence.html`). The approach and plan are approved (2026-10-19)
- [ ] Research: how indie Mac apps sell direct today. Compare merchants of record (Paddle, Lemon Squeezy, FastSpring) and Stripe with its tax add-on, for a Canadian seller: sales tax and VAT, fees, built-in licence keys, webhooks, refunds, and the checkout's look.
- [ ] Research: the key and how it's checked. Hybrid, with offline as the base: a key signed with Ed25519 (name, email, edition, date) that the app checks with the public key it ships with, and needs no network. On top of that, an optional online check, and what it would add (refunded or shared keys, a device count) against the cost to "Nothing leaves this Mac". Any failure or no network falls back to the offline check, never to demo.
- [ ] Research: the demo's limit. Candidates: one folder, a few projects, or one tab's worth of features. It must leave the app useful, and reaching it must never hide or lock anything already shown.
- [ ] Pricing details, within the direction (one-time, $10 for one person and $50 for a team, decided 2026-10-16): the currency, what a key covers (major versions, number of Macs), a team's size, and whether education or kid pricing happens
- [ ] Design: mock Settings › Licence (paste a key, who it's licensed to, Buy…, Find My Key), and how the demo's limit shows where you reach it, in the app's voice. Mocked (proposed, 2026-10-19): `docs/design/mocks/licence.html`
- [ ] Updates move to the Licence tab (the user, 2026-10-19, for later): Settings › General's Updates (check automatically, the version, Check Now) join Settings › Licence, as "Licence and Updates" or similar. Both are about which build you have and what it's allowed: a key covers versions, an expired beta asks for an update. The App Store build has neither keys nor Sparkle, so it drops the whole tab rather than parts of General (`docs/design/settings.md` › Updates)
- [ ] Licence mechanism: verify the key, store it, unlock at once with no relaunch. Sandbox-compatible, and kept apart from a future App Store build, which wouldn't use keys.
- [ ] Buy page on space-command.ca: checkout, the key on the thank-you page and by email, and Find My Key for a lost one. Where keys are signed (the merchant's own keys, or a small webhook holding the private key) follows from the research. The site is static today. Decided 2026-10-20: keys are signed by one PHP script on its own vhost, keys.space-command.ca, with no database (`docs/architecture.md` › Platform)
- [ ] Tests: valid, tampered and wrong-product keys, a key from a later version, and the demo limit
- [ ] Beta mode (future, 2026-10-17): a beta build lasts 30 days, then asks for a newer one. Leaning: count from the build date stamped into the app (not first launch, so reinstalling doesn't reset it), and have Sparkle's beta feed offer the newer build well before the end. Decided 2026-10-17: an expired beta goes read-only, still showing everything, with a banner offering the update; the warning starts 3 days before; betas need a special beta key, so the beta also tests how keys work

## Phase 19 · Review

- [ ] Code review and security review of the whole app (deferred here, decided 2026-10-18; today's work had its own review)
- [ ] Every inference visible and overridable, nothing written without the user's say
- [ ] Licensing: the key check and the buy page in the security review
- [x] Doc pass on what the app reads (the user, 2026-10-19, question 6): since 0.73.0's "Keep copies while the panel is closed", the privacy page (`docs/design/mocks/privacy.html`) and the teaser's "Nothing leaves your Mac" line say the clipboard is read only while the panel is open. Reword both ("while the panel is open, or all the time if you turn that on"), with About's blurb if it follows, and deploy Done in b1d242e (deploy-2026-10-21-3)
- [ ] Name check: keeping "Space Command" (decided 2026-10-17). A cursory search found no live project or mark it would disrupt: the namesakes are US Space Command, a Python satellite tool (`space-command` on PyPI) and old games; a "SpaceCommand" desktop manager has no repo or download behind it; the one USPTO "SPACE COMMAND" record (Zenith, Reg. No. 1337635, likely the TV remote) was cancelled in 2006. Left before 1.0 or an App Store listing: a direct search of USPTO (tmsearch.uspto.gov) and CIPO for live "space command" marks in classes 9 and 42
- [ ] Release readiness: Developer ID signing, notarization, the Sparkle appcast, update checks opt-in through Sparkle's first-run question, sending only the version (`SUEnableSystemProfiling` off), privacy manifest, the privacy page (`docs/design/mocks/privacy.html`; signed off and live at space-command.ca/privacy.html, deploy-2026-10-17), screenshots (real ones replace the teaser's HTML panel, Phase 14), download page copy

## Phase 20 · Launch site

- [ ] Grow the teaser into the full site: features, screenshots, docs, privacy policy
- [ ] Add the download link, on the site and in the setup help (`docs/help/setup.md`, decided 2026-10-18, question 29), and move the appcast to `https://space-command.ca/appcast.xml`. Back up the Sparkle EdDSA key first.

**Search and sharing (reviewed 2026-10-18; to settle with the user once the www redirect is tested)**

- [x] `www.space-command.ca` redirects to `space-command.ca` with a 301 (`docs/design/mocks/.htaccess`, shipped by `tools/deploy.sh`)
- [ ] Changelog to releases only (the user, 2026-10-21, question 14): while the site is a teaser, `/changelog/` lists every build, untrimmed, and goes live with every build so the user can test it. Once the app is released on the site, it lists releases only, and the internal notes (debug flags, `BUGS.md` references) get trimmed then
- [x] Canonical links on the home page and `privacy.html` (the help pages have them) Done in b1d242e (deploy-2026-10-21-3)
- [x] `robots.txt` and `sitemap.xml`, generated by `tools/deploy.sh` from the staged pages, with `lastmod` from git; `version.txt` kept out Done in b1d242e (deploy-2026-10-21-3)
- [x] A more specific home page title than "Space Command", e.g. "Space Command: a Mac sidebar for your Markdown projects and TODOs" (under ~60 characters), and "macOS" and "Markdown" early in the description Done in b1d242e (deploy-2026-10-21-3)
- [x] Open Graph and Twitter tags on the home page and the help template, with the palette's social image (`marketing/`) as an absolute `og:image` and `twitter:card=summary` Done in b1d242e (deploy-2026-10-21-3)
- [x] JSON-LD: a `WebSite` block naming the site now; a `SoftwareApplication` block (macOS 26, price under `offers`) at launch WebSite done in b1d242e; SoftwareApplication still at launch
- [ ] Google Search Console and Bing Webmaster Tools: verify the domain by DNS TXT and submit the sitemap (the user's accounts)
- [x] A 404 page in the site's style, kept as a 404 status (`ErrorDocument`), plus `AddDefaultCharset UTF-8` Done in b1d242e (deploy-2026-10-21-3)
- [ ] Lighter screenshots: WebP in the existing `<picture>`, `loading="lazy"` below the fold, and a long cache for `shots/` and the icons (now `max-age=600`)
- [x] Help descriptions written per doc (front matter), falling back to the first sentence, not the first paragraph cut with "…" Done in b1d242e (deploy-2026-10-21-3)
- [ ] Links in: the warpedvisions.org series and the repo's README link the site; at launch, AlternativeTo and MacUpdate listings

## Helper · obsidian-command

An optional download for Obsidian: warped-command cut down to authoring help (tags, dates, checklists), replacing `warped-todo` in place. Named ␣⌘ Space Command for Obsidian (id `space-command`) since its 1.0.0, in `obsidian/` in this repo since 2026-10-20 (folded in with `git subtree`; its own `obsidian/CLAUDE.md` covers building it). Version 1.1.0 is published at space-command.ca/help/obsidian/. Design in `docs/design/obsidian-command.md`. Not on the launch path.

- [x] Settle the keep/drop list against the code (approved 2026-10-19, `obsidian-command.md` › Approved plan)
- [x] Fork this plan into the warped-command repo for an agent working there (its `PLAN.md`, 2026-10-19)
- [x] Space Command side (0.72.0): a `spacecommand://reveal?path=&line=&text=` URL scheme that shows the panel on the file's project with the item selected (or the file's tasks); and opening vault notes through the plugin's `obsidian://space-command` handler, at the line, when the plugin is installed (`obsidian-command.md` › Approved plan)
- [x] Strip what Space Command does: sidebars, scanning, focus, projects, posts, the converters
- [x] Match Space Command's tag rules: `#todone` with no date stamp, no `#moved` or `#today`
- [x] Release zip and install instructions, one step per line (Space Command for Obsidian 1.0.0, 2026-10-20: `npm run package`, then in the plugin's own repo (branch `space-command` at cc7f305, before the fold), writes `dist/space-command-obsidian-<version>.zip` and its `.sha256`; the steps are in its `README.md`). The user's hand tests (its W1–W15, and T15 here) came before its merge
- [x] The user's hand tests of the plugin (its W1–W15, and T15 here) are run (2026-10-20, question 18)
- [x] Teaser site: a download page on space-command.ca, live 2026-10-20 (tag deploy-2026-10-20, Space Command for Obsidian 1.1.0) (the user, 2026-10-20, questions 17–18): the help topic `docs/help/obsidian.md`, at `/help/obsidian/`, with the zip in `help/downloads/` (the content session), and a link to it from Space Command's Settings › Advanced, in this release (question 19)
- [x] Fold the plugin's repo into this one, working straight on `main` as this repo does (the user, 2026-10-20, question 23): `git subtree` into `obsidian/` with full history (questions 47, 91; 524b3fe, 6395dbb); the old GitHub repo archived and its folder moved to `~/projects/!!!projects-to-archive/` (questions 102–103)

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

- [x] Reset a test file to run it again (the user, 2026-10-20). For `TESTING.md`, `TESTS.md` and `TEST.md` (`TEST.md` isn't a well-known task file yet; add it): an optional Reset, never automatic, that unticks every test so a round can start over. Each reset logs the version it was reset for, so the file shows which versions were tested. The version comes from the project's top `CHANGELOG.md` entry, editable before confirming; the log is one line per round under the title, newest first, set off by blank lines (question 41); one undo puts it all back. New Round also offers to log the round's failures in `BUGS.md` (or `TODO.md` when the project has none), each picked by default, skipping one already logged and still open (the user, 2026-10-20). Clear Result lines is on by default, since a failure's note goes with its bug (question 40). A test keeps its `#fail` until it passes in a later round, even once its bug is fixed (question 45). Mocked in `docs/design/mocks/test-rounds.html`. Built in 0.90.0 as New Round (c578949), to try in T45
- [x] Test checkboxes with more than two states (the user, 2026-10-20): pass, fail, and not run, in test files only. Decided (questions 37–39): a click steps a box through not run, pass and fail, and ⌥-click fails it in one go (or clears a fail); a fail is an open box plus a `#fail` tag; a failed test counts as open in progress and on the health card. Pairs with the reset above. Mocked in `docs/design/mocks/test-rounds.html`. Built in 0.89.0; a click on a fail passes it since 0.90.0 (question 27), to try in T44

- [ ] Auto-squash finished phases in a plan file (the user, 2026-10-19, question 4): once a phase is all done, the app offers to fold its done items into one squashed line (`- [x] <Phase> done (squashed; …)`, as `PLAN.md` does by hand), showing the folded text first, written through the Writer, with ⌘Z. Offered, never done on its own (Core principle); playtest decides whether a setting can make it automatic. Mock first

- [ ] See the focus queue: the whole queue in order, from the card's "1 of N" (a click opens it), with each item's project and a way to reorder (Focus Now, Focus Next). Mock first (user request 2026-10-18, `docs/design/focus.md`; again 2026-10-21: see the queue, or step through it on the card, "1 of 3" → "2 of 3" and so on, as a carousel. Stepping only changes what the card shows; nothing is written)
- [ ] Focus a group of tasks (the user, 2026-10-21): right-click a group's or section's header for Focus, which queues its open tasks as one focus. To settle in a mock: whether it writes `#focus` to the `###` heading (a tagged section's existing heading focus) or to each line, what the card shows for a group, and where a project's group header (not a heading in a file) writes. Mock first, with the queue view above (`docs/design/focus.md`)
- [ ] Tray popover, out of scope since 2026-10-16: focus, the next few items by priority, one "needs a look" health row, and the header ⋮. Its design stays in `docs/design/panel.md`.
- [ ] Tray only: a setting that makes the tray popover the app's only window, with no panel
- [ ] Once the tray is back, a setting for what a left-click on the menu bar mark opens: the panel (as now) or the tray's Today drop-down. Playtesting decides the default (see `docs/design/playtest.md`)
- [x] Today shows a limited set (tasks judged by their line since 0.71.3): a budget with a few rows per group and "N more"; Squash Done makes room for the next (user request 2026-10-19; `docs/design/tasks.md` › Today runs a dozen pages; mock first, questions 92–94) Built in 0.80.0 as Today's budget, T25
- [ ] Review Settings as a whole: each tab's size, how settings are grouped and which tab they sit on, and the language of every label and note (user request 2026-10-19)
- [ ] Rename a project: a name option when adding a folder (and later in Settings › Folders), so a project shows under a name other than its folder's (`warped-space-command` as `space-command`), without renaming the folder. The name is kept app-side, both `#tag`s are read (the old as an alias), new tags use the new name, and files are never rewritten (decided 2026-10-18)
