# Debug flags

Debug builds of the app take these flags at launch, for checking the app without screen capture. Pass them with `tools/debug.sh [store] -- <flags…>`, or run the binary inside the built `.app` with them (`.build/xcode/Build/Products/Debug/Space Command.app/Contents/MacOS/Space Command`). Release builds have none of them. Moved here word for word from `CLAUDE.md` on 2026-12-08 (Bruce), grouped by area; add a new flag to its area here.

## Snapshots

Drawing the app to a PNG offscreen, never showing a window or taking focus.

- Debug builds take `--snapshot <png> [--search [--query <text>]]`, which draws the panel to a PNG (`--search` opens search first, with `--query` typed in it since 0.64.0; `--scope-menu` draws the open tab's scope menu instead, from the same menu the title pops up, with the system's chrome approximated, since 0.62.2 (since 0.127.0 the project picker, in a still form); its Show submenu went in 0.123.1).
- `--snapshot` lays the panel out and draws it without showing it, once the first scan of every folder (`--grant` included) is done, waiting up to a minute, and every `--snapshot` quits once its PNG is written (0.31.1).
- `--unfold` shows every row, and the focus card and offer (0.61.2, 0.61.4), in full, rather than cut to two lines, for `--snapshot` (0.57.2), and starts Posts' year row open (0.101.2).
- `--scrolled` starts every list scrolled to its end, for `--snapshot` of the top edge (0.58.2), and Settings' capped lists too (0.75.0).
- `--panel-size <w>x<h>` (e.g. `380x720`) fixes the panel's frame, so every snapshot is the same size (0.34.0).
- `--snapshot-part <part>` writes only one part of the panel, at panel width with a 12 pt margin in its background: `focus` (the focus card, offer or "What is your focus today?" ask, with the progress line under it on Tasks; also the card leading Posts and Clipboard) or `quiet` (the Quiet line on Today's Projects board); with no such part on screen it writes nothing and says so (0.71.1).
- `--floating` with `--snapshot` draws the panel undocked, rounded all round (0.129.1).
- `--inactive-lights` with `--snapshot` draws the stoplights as they look while the panel isn't key, as grey dots, rather than red and green (0.163.1).
- `--mark-png <png>` draws the menu bar mark, Monochrome and Colour, without and with the `#p0` dot, on a light and a dark bar at 4×, then quits (0.82.0).
- `--dark` forces dark mode and `--light` light mode (0.35.0); both work with `--snapshot`.
- `--increase-contrast` draws the palette as Increase Contrast does, Dim as Text and Faint as Dim (0.169.5).
- (`--sample` was retired in 0.36.1; the demo world replaces it.)
- Run the binary inside the built `.app` with those arguments.
- A `--snapshot` or `--search-bench` run can never become the active app, so it never takes focus (0.133.2).

## Test runs

A test index, test folders and test settings, so the user's own are left alone.

- `--store <path>` uses a test index database instead of the real one, and keeps settings and panel state in a separate test preferences domain (`ca.space-command.SpaceCommand.test`, since 0.17.0; before that, Debug runs shared the dogfooding copy's preferences).
- `--grant <folder>` adds a folder at launch, and can be given more than once (`--grant <folder> --grant <target>`, since 0.51.0): use it with `--store` so a test run leaves your own folders and settings alone.
- A `--store` run is also exempt from the one-copy rule, so it can run beside the dogfooding copy.
- `--reset-state` clears the panel state (each tab's scope, the open tab, daily prompts, focus offers, open focus cards, the panel's side and width) before launch, as Settings › Advanced's Reset does.
- `--reset-all` also forgets every granted folder and the editor settings; it's never implied by the other, and `--reset-all --grant <folder>` leaves only that folder.
- Use `--reset-all` only with `--store`: the user dogfoods on real folders.
- `--resolve <file>` prints the editors a file would try, in order, and quits; `--open <file>[:line]` opens it.
- `--treat-blog <folder>` (with `--store` only, more than once) makes that folder a plain Markdown blog in the test index before `--snapshot` draws (0.156.1).
- `--keep-done` (with `--store` only) marks every done line in the test index, sorted triage lines included, as finished a minute ago, so a fresh index lists them rather than rolling them off (0.143.1).
- `--new-lines <n>` marks the n open tasks and ideas in the most recently changed files as first seen today (an hour ago, then 20 minutes apart, never before midnight), in the test index only, for `--tab today --show new` (0.136.4).
- `--config-dir <dir>` reads and writes each granted folder's `.spacecommand.toml` as a file of its own in `<dir>`, named by the folder's path, never the folder's own, so a test run's ignores, follows, promotions, not_sites and formats stay in the test; `--reset-all` empties `<dir>`, and `tools/debug.sh test` passes `.build/test-run/config` (0.99.3).
- With `--store`, what was on the clipboard at launch isn't listed (0.99.3).
- `--background` (Debug; `tools/debug.sh test` passes it and launches with `open -g`) brings its windows up behind the app in front, without activating, until you first click it.

## Panel state

Opening the panel at a given tab, scope, choice, card or focus.

- `--tab <name>` opens that tab at launch (`today`, `tasks`, `posts` or `clipboard`; `--tab projects` went in 0.150.0).
- `--scope <name>` picks the project, on every tab (a project's or site's name, or "All"); before the first scan it's kept and resolved once the scan is in, and `--scope Today` opens that tab and `--scope "All projects"` opens the board on Today (0.127.0, 0.150.0; before that it picked the scope on the tab `--tab` opened).
- `--add-task` opens the first group's new-task row (the +), for `--snapshot`.
- `--focus-detail [<title>]` opens the focus's detail at launch (the card's focus, or the queued focus with that title), and `--unfold` draws its metadata card open; `--tick-focus` draws the Tick All ask on the focus, or on the open detail, without writing (0.140.0).
- `--open-health` opens every flag on the health card, for `--snapshot` (0.53.0).
- `--finish-focus` ticks the focus in the Tasks scope `--scope` opened once the first scan is done, as its box does, and waits for the "what's next" offer before `--snapshot` draws: it writes to the folder, so use it on the demo world (0.71.1).
- `--quiet-mode` turns Quiet Mode on for the run without saving it (0.71.1).
- `--open-phase <name>` opens that phase in every plan, beside the current one, for `--snapshot` (0.74.0).
- `--focus-project <name>` makes that project the focus for the run, without saving it, for `--snapshot` (0.115.0).
- `--focus-p0s` makes every open `#p0` the focus for the run, unsaved (0.142.0).
- `--focus-failed <project>` makes that project's test file's failed tests the focus for the run, unsaved, and `--offer-failed <project>` with `--scope <project>` draws the offer a section of those tests would make on ending (0.135.0).
- `--peek <n>` starts the focus card at the queue's nth item, as ‹ › would, for `--snapshot`; it holds there for the run (0.118.0).
- `--show-file <plan|tests|bugs>` picks Plan, Tests or Bugs in the Tasks tab's Show bar at launch, for `--snapshot` (0.89.0).
- `--show <choice>` picks the open tab's Show bar choice at launch (`all`, `tasks`, `ideas`, `plan`, `tests`, `bugs`; `drafts`, `published`; `qa`, `links`, `saved`), and `--search` works on every tab, Clipboard included (0.123.0); `--show live` picks Posts' Live and `--hide-bar` starts with the filter bar hidden (0.124.0); with `--tab today`, `--show top|drafts|new|stale` picks Today's (0.136.0), and `--show projects` opens the board (0.150.0, when the board's own choices went).
- `--open-project-card` draws a project's card open, for `--snapshot` (0.150.0).
- `--rename-project <name>` opens that project's rename (under its card, or with `--rename-group` in its group, or with `--settings folders` as its row), with `--rename-text <text>` typed in it, for `--snapshot` (0.153.0).
- `--new-round` opens New Round on the first test file, for `--snapshot` (0.90.0).
- `--toggle-phase <name|fold>` opens or folds that phase of the plan in view (or, with `fold`, the "✓ N phases done" line) as its line does, but over 2 s, so a `--snapshot` catches it partway (0.75.6).
- `--reveal <spacecommand://reveal?…>` follows a reveal link as the Obsidian plugin sends it, without showing the panel, for `--snapshot` (0.72.0).
- `--squash-notice <tasks|copies|old-copies|today>:<n>` shows that squash notice at launch with its minute full, for `--snapshot` (0.130.0; `today:<n>`, n done tasks and n old copies, since 0.134.0; `today-draft:<n>`, the same plus a draft, since 0.139.0; `triage:<n>`, n done tasks and n sorted lines, since 0.141.0).
- `--squash-phase <name>` opens Squash Phase's card on that phase, opening its fold if it's there, for `--snapshot` (0.145.0).
- `--obsidian-hint` shows the one-time Space Command for Obsidian card at launch, for `--snapshot` (0.77.0).
- `--press <down|up|space|wait>:<n>,…` (e.g. `--press down:90,up:85`) presses the Tasks list's keys in-process, one every 50 ms, before `--snapshot` draws, and prints the selected row and its line in the list to stderr: the offscreen way to check keyboard scrolling (0.113.6); `space` ticks the selected row (it writes, so use a demo-world copy) and `wait:<n>` presses nothing for n × 50 ms, so a snapshot can land mid-hold or after it (0.165.3).

## Settings, the welcome and About

- `--snapshot <png> --about [--acknowledgements]` draws the About window instead, and `--snapshot <png> --settings <general|appearance|folders|open-in|integrations|tasks|hugo-sites|clipboard|advanced>` draws that Settings tab (since 0.112.3 the whole window, the stripe and close button included; Folders selects the first folder, so its ignores show, since 0.48.0; Appearance since 0.87.0, when Shortcuts went; `--unfold` with `--settings clipboard` opens Unindent's and Clean Link's options, since 0.87.0; Markdown's went in 0.155.0).
- `--add-format [--format-glob <glob>]` with `--snapshot <png> --settings tasks` draws Settings › Tasks' + sheet on its own (a sheet on a window that's never shown isn't drawn) for the first granted folder, prefilled with that glob (0.78.0).
- `--welcome <folders|defaults|count|key>` with `--snapshot` draws the welcome window at that step, with the `--grant` folders as its choice, once they're scanned; for the long count ("That's a lot of projects"), grant a scratch folder of ten demo-world copies too (`for i in $(seq 10); do cp -R .build/demo-world <dir>/w$i; done`).
- `--add-tour` writes the tour into the first `--grant` folder before a `--snapshot` (use a scratch copy), and `--tour-done` shows the Tour done card (0.95.0).
- `--home <dir>` shows paths under `<dir>` as `~/…` in the welcome and Settings, for help shots: grant `<dir>/projects` and it reads `~/projects` (0.95.3).
- `--scanning` with `--welcome count --snapshot` draws the first scan's wait, with the finished scan's counts (0.96.0).
- `--settings-search <text>` with `--settings <tab> --snapshot` draws Settings search's matches, and `--text-size <pt>` stands in for a larger system text size (13 by default), to check Settings' scaling (and the panel's, since 0.122.1) without changing the Mac's setting (0.97.0); since 0.97.0 `--snapshot --settings <tab>` draws the sidebar beside the form, about 780 pt wide, and since 0.112.3 the stripe across the top and the close button too.
- `--unfold` with `--settings folders` opens every project group (0.98.0).
- `--unfold` with `--settings hugo-sites` opens Never treat as sites (0.165.0).
- Since 0.99.0 Settings has one window size, so a `--settings` snapshot of a long pane is cut off: `--settings-size <w>x<h>` draws it at that size without saving it.
- `--settings-site <name>` with `--snapshot <png> --settings hugo-sites` draws that site's own page rather than the list of sites, matching the name without regard to case (0.163.2).
- `--settings-folder <name>` with `--snapshot <png> --settings folders` draws that watched folder's own page rather than the list, matching its path's last component without regard to case, and `--unfold` opens its project groups (0.165.1).

## Clipboard

- `--hover-link` draws the first link hovered in an opened copy's preview (0.153.5, for `--snapshot` with `--clipboard-fixture`) and in each row that has one (0.154.2).
- `--clipboard-fixture <file>` fills the Clipboard tab from a JSON array of `{"text": …` or `"html": …, "minutesAgo": 4, "open": true}`, plus `"answers": {"70": {"choice": "Yes", "note": "…"}}` for a Q&A copy, `"qa": true` to turn Q&A on for a copy without the ␣⌘ marker (0.84.0), and `"hover": true` to draw a tile hovered, with its trash (0.81.0); since 0.157.0 a row also takes `"image": "<png>"`, `"file": "<path>"` or `"tooLarge": <MB>`, with `"screenshot"`, `"source"`, `"half"`, `"jpeg"` and `"savedTo"`, and `"saveToPost": true` on the `"open"` row opens its Save to Post card; a copy whose text starts with the `␣⌘ Triage` marker is a triage copy, `"decided": {"1": "plan", "3": "drop"}` (by item number) draws those rows decided and folded, and `"phase": "Phase 25"` names where a Plan row shows it went (0.140.0); since 0.143.1 a fixture copy is filed by its ␣⌘ line's "in <scope>" once the first scan is in, as a real copy is, or under `"project": "<name>"` (a scope matching nothing shows unfiled; with `--store`, Plan writes to the granted folder, so use a demo-world copy) and never reads the real clipboard, so a snapshot can't capture what's on it (0.35.0).
- `--squash-due` with `--clipboard-fixture` runs the copies' roll-off once on the fixture and prints `[squash] kept|went: <text>` for each copy to stderr (0.171.3, T263; the copy log it also wrote went in 0.171.7).

## Posts and Preview

- `--show-posts` shows every detected site's posts without saving the choice, for `--snapshot` with `--tab posts` (0.31.0).
- `--post-detail <title>` opens that post's detail at launch, as a click on its row does, for `--snapshot`: it looks on every site, ignoring case; use it with `--tab posts`, plus `--scope <site>` when the post isn't a draft or one of a site's three most recent (`--expand-post`, 0.102.1, retired in 0.162.0 with the expanded row), and `--unfold` opens its card (0.104.0).
- `--preview-state <starting|running|failed|missing>` draws every site's Preview deck in that state on :1313 without running anything, for `--snapshot`; `failed` draws a sample site error (0.91.0).
- `--preview-state theme` draws the same error with the empty-theme hint, and `--preview-state broken` a running server with a later edit's rebuild error (the Amber dot on ▶, and the Amber line in its drop) (0.164.0).
- `--preview-state <state> --tab posts --scope <site> --unfold` draws that site's card open with its Preview row in that state (0.167.0; `--preview-details`, which drew 0.164.0's drop, is retired); `--preview-task` opens Add as Task on that site for `--snapshot` (0.147.0).
- `--login-shell <path>` looks for `hugo` through that instead of the user's login shell, so a shell without it, or a slow one, can be tried (0.146.2).
- `--start-preview` presses ▶ on the sites in view (the `--scope` site, or every shown site) once the first scan is done, waits until none is starting (30 s at most), and prints each site's state to stderr before `--snapshot` draws; it really runs `hugo`, and the quit after the snapshot stops it (0.91.0).
- `--new-post` opens the new-post row on the site `--scope` names (or the first shown site), titled "Sidebars, revisited", for `--snapshot` (0.92.0); since 0.102.3 it draws the redesigned row (field, section chip, path under it) and `--unfold` no longer changes it, and `--new-post-title <text>` types that title instead (an existing post's title draws the clash).

## Licensing

- Licensing (0.94.0, direct build only; off in every build since 0.172.0, as version 1 is free, so these apply only with `--licensing`, which turns it on in a Debug build to check version 2's paths): `--beta <days>` runs as a beta built that many days ago (0 fresh, 83 warns, 91 has ended), and its banners show in a plain `--snapshot`; `--licence <key>` runs with that key without saving it; `--test-keys` trusts the licence library's test key pair (the one `vectors.json` is signed with) instead of `LicenceKeys.published`, and since 0.100.0 also stands for licensing being on, so Settings › Licence and About show Demo; `--alpha <days>` runs as an alpha built that many days ago (11 warns, 15 has ended), test run or not (0.100.0; a `/debug` build counts from when its executable was built, and `--store` runs are exempt unless `--alpha` is given); `--licence-link <url>` follows a `spacecommand://licence` link at launch, so `--snapshot <png> --settings licence` draws its confirmation (an invalid key draws the field with its problem); `--settings licence` draws the tab.
- With `--store`, the licence is kept in `<store>.licence.txt`.

## Timing and tracing

- `--show-panel` and `--show-about` open those at launch, and `--trace-windows` logs window focus, app activation and menu tracking (since 0.61.0, so you can tell a menu that stayed open from one that closed as it opened, and each click on About's badge, since 0.62.3, and the panel's mouse-downs and -ups, since 0.63.4, and each mark click or hotkey press with its decision and the inputs behind it, since 0.65.4, and the panel's key and active state after each show and bring-forward, and again 0.5 s later, since 0.75.5, and each Q&A note edit, since 0.85.4, and each change of the active Space, since 0.88.5, and the panel's frame and floating state at each move, drop and live resize, since 0.88.8, and the welcome's folder picker with times (shown, each selection, each folder it moves into, closed), since 0.100.1, and each Space change with the panel's visibility, whether it's on the active Space, and the full-screen reading, at 0, 0.3 and 1 s, since 0.107.7, and each left click that misses the panel, with where it landed, and each mouse-down's place in the panel, since 0.153.1, and each completion's hold from start to end, since 0.165.3) to stderr (with `open`, pass `--stderr <file>`).
- `--hold-read <seconds>` holds the index's first read at launch that long, spread over the folders before each opens, so the launch wait can be seen; a `--snapshot` with it draws at 3.5 s rather than waiting for the read (0.156.2).
- `--trace-launch` writes `[launch]` lines to stderr, each step's time since the process started: index opened, grants read, last launch's lists read, grants resolved, then per folder its config read, kept history or walk (with the reason) and file count, then changelogs, recovery, first snapshot and first draw (0.156.2).
- `--search-bench <q1,q2,…> [--bench-runs n]` types those queries into Tasks search and prints each keystroke's settle time, list build time and view body counts (0.113.3, 0.113.6), kept for timing search before release.
