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

- [x] App shell done (squashed; 0.6.0–0.18.2 in `CHANGELOG.md`): the direct and sandboxed builds, the menu bar mark and its menu, the dockable panel (non-activating, at the normal window level, off full-screen Spaces), the tray shell, palette tokens, the tab bar and scope menu, ⌘F search, the shared row pieces, the header ⋮ and badge, opening files (resolution order, profiles, the root's `editor` key, Open With), Settings (General, Folders, Open In, Advanced), and About, with a blurb that follows the site's hero. Since then: hiding the panel (double-click, ⌘M, ⌘W, Hide Panel atop the ⋮), the header tune-up (380 pt, 24×28 tabs, the ⋮ 18 pt in), three tabs (Tasks with Ideas and Projects inside it, Posts, Clipboard; 0.18.0), the panel remembering its tab, scopes and open focus cards, Reset Panel State with Debug `--reset-state` and `--reset-all`, the focus offer and its follow-ups, the focus card on every tab, and stale projects reading "Quiet since".
- [x] Per-project editor overrides, with Project ⓘ (Phase 12) (0.20.0, 0.22.0)
- [x] One running copy at a time, so two copies never index or write the same folders at once (2026-10-17). A second launch brings the running copy's panel forward and quits. It covers both builds, since the direct (`ca.space-command.SpaceCommand`) and Store (`….store`) builds have different bundle IDs but share your folders. Debug runs with `--store` are exempt, so test runs can sit beside the dogfooding copy
- [x] Settings › Folders sorted by folder path, case-insensitive (2026-10-17, for now)
- [x] Remember the panel's width across launches
- [x] About's What's New shows features, not tweaks (0.24.1) (2026-10-17). Today it lists the top `CHANGELOG.md` entry's items, whatever they are, so after a patch it reads "The panel's ⋮ sits a little further in". Draw it from `### Added` items instead, reaching back through recent entries until it has up to four, titled "Recently added". When no recent entry has Added items, fall back to the top entry's items, titled "What's new in <version>", as now (decided 2026-10-17)
- [x] A fade at the panel's bottom edge where a long card is cut off (`docs/design/panel.md`) (0.32.1)
- [x] A click on the open Tasks tab cycles Tasks and Ideas, Tasks, Ideas (`docs/design/panel.md`) (0.32.2)

## Phase 7 · First light

Something usable on real folders as early as possible, to test assumptions end to end: scanning, the read path, writes, undo and refusals. Wide and deliberately rough; the tab phases fill in around it. It writes to real files, so start with folders in git. Two steps, with a `/clear` between them (decided 2026-10-16).

- [x] Built (squashed; 0.9.0–0.11.4): step 1, by project: the read path, real items grouped by project, complete with ⌘Z, priority and snooze from the right-click menu, the focus card and moving focus, refusals on the row, the interrupted-write card, and opening an item at its line. Step 2, Today: `#focus`, `#p0`, `#p1`, and items in files changed in the last two days, grouped by project, snoozed items left out. Since then, from use: vaults get their own group (0.11.3), and a section's file is a → that opens it (0.11.4). The docs follow the phase renumbering.
- [x] Use it for a few days on real folders; log findings in `BUGS.md` and `docs/design/playtest.md` #focus
- [x] Check the definition of Today against real use

Not in this phase: Ideas (Phase 9), projects beyond groups in Tasks (Phase 12), the tray's content, keyboard, the tier strip, the line picker, roll-off, Settings › Tasks.

## Phase 8 · Tasks tab

Fills in the Tasks tab around Phase 7's slice.

- [x] Progress line, and the scope menu's polish (0.28.0)
- [x] Tier strip on the row (0.28.0)
- [x] Keyboard: arrows, Space, 0–4, F, S, Return; taught by the right-click menu (0.26.0)
- [x] A + on each group line adds a task: a row at the group's top, Return writes `- [ ] text #todo` to the project's `TODO.md` (asking before creating it); lined up with the sections' →; no + yet on vault or loose-folder groups without a TODO.md (deferred); plus Settings › Tasks › "Add new tasks to" (default `TODO.md`) (decided 2026-10-17, `docs/design/mocks/add-task.html`) (0.29.0)
- [x] Add Task picks the section: "to PLAN.md › Methods ▾" under the field, a menu of "Top of file" then the file's `##` headings; the line goes after the section's last open task; defaults to the last section used in that file; right-click a section line for Add Task Here (decided 2026-10-17, see `docs/design/tasks.md`) (0.30.0)
- [x] Add Task Here on a tagged `###` section adds the task inside that section, after its last open item, as a plain `- [ ]` checkbox (the heading carries the tag); file-name sections keep the file's default (decided 2026-10-17, see `docs/design/tasks.md`) (0.30.1)
- [x] Roll-off: every list keeps items first seen done today or yesterday, then drops them; done-before-first-read items never show (0.27.0). Decided 2026-10-17: the same rule in project scopes, rather than keeping all done there
- [x] ⌘F filters Today, All tasks and project scopes (0.64.0; before it, the field opened there but filtered nothing): the scope's projects at any age (past roll-off, Squash Done and snooze); matching text, tags, `@handles`, section headings and file names; results in the usual groups with the match highlighted in Sage, the highlight also on Posts and the All projects board; and the keyboard handoff from `BUGS.md` (decided 2026-10-18, question 27; see Search on Tasks in `docs/design/tasks.md`) #focus
- [x] A group line's project name goes to that project's scope on a single click: underlined on hover, plus Go to Project in the group line's right-click menu (decided 2026-10-18, question 24) (0.59.0)
- [x] In a project scope, a ‹ before the title leads back to the list scope you came from, Today or All tasks; the title stays the scope picker (decided 2026-10-18, question 25, then option b) (0.60.0)
- [x] Playtest on real folders. Try the one-day roll-off delay (see `docs/design/playtest.md`). #focus

## Phase 9 · Ideas

Ideas live in Tasks behind its Ideas filter since 0.18.0, with Sage rings in their groups.

- [x] Designed, and shown in Tasks' groups (0.18.0)
- [x] A tag no project claims gets its own group, for tasks and ideas alike; within a group, tasks first, then ideas, each ordered by priority, section, then date (decided 2026-10-17, Principles › Tasks before ideas; 0.24.0)
- [x] Make a Task (`#idea` to `#todo` in place), Let Go, priority, and Snooze through the Writer (0.24.0; the tier strip comes with Phase 8)

## Phase 10 · Focus

Focus isn't a tab: it's the card that leads every view. This phase makes it real everywhere. The tray is out of scope for now (2026-10-16): testing happens in the panel, and the tray comes back later (see Future).

- [x] Focus done (squashed; 0.12.0–0.17.0): the card on every tab and scope, source on click, focus per group with its ranking, Today and All tasks leading with the top focus, the daily no-focus prompt, and the offer of the next focus on completion (see `docs/design/focus.md`)
- [x] A focus set today leads its group's card, ahead of priority (`docs/design/focus.md`; to try)
- [x] Focusing adds to the queue (0.65.0): with a focus already in the group, the row's card offers Focus Now · Cancel · Focus Next (primary) instead of the "Replaces …" confirmation; one write, nothing untagged (headings included), the placement kept app-side (decided 2026-10-18, questions 4 and 5; `docs/design/focus.md`)

## Phase 11 · Posts tab

First slice (decided 2026-10-17): see your drafts and posts, and click one to edit it in your editor. That's enough to review the cookbook's drafts (`~/writing/not-a-chef`) and get basic productivity going; Preview comes next, and until then you run `hugo server` yourself.

- [x] Detection also finds a config folder: `config/_default/hugo.*` (or `config.*` there), as the cookbook uses. Today it's missed.
- [x] Turned on per site: the Posts tab offers each detected site ("Show posts") and shows nothing for a site until you accept
- [x] All sites: drafts, then the most recent posts (Recent count, 3), with More
- [x] One site: drafts, then by year, newest first, ⌘F within the site
- [x] Rows: title over the section and date. The section is the post's last folder (`technique-essays`, not `essays/technique-essays`). A draft with a `working_on:` note shows the note instead.
- [x] A click opens the post in your editor (the usual resolution order). Publish and Unpublish sit in the right-click menu, through the Writer. (0.31.0)

Then, after the first slice in use (decided 2026-10-17, `docs/design/posts.md`):

- [x] A draft's note (and the intro when a post expands) at 12 pt, not the 10.5 pt meta size (`docs/design/README.md` › Prose is read)
- [x] Sites that are projects show their posts without asking; only nested Hugo sites keep the Show Posts card
- [x] A click expands a post (intro, full note, date, folder, Open, Publish on drafts); a double-click opens it
- [x] One site's header: the name opens the live site, an ⓘ holds the site's details; Preview and + join it later
- [x] Double-click opens the file on every row, Tasks included (playtest)

Later:

- [ ] Preview: tape-deck control, `hugo server -D` run by the app (it says how to install `hugo` when it can't find it), port and pulsing dot, ■ to stop, stop on quit #focus
- [ ] Post detail: rendered post, status dot and date, front-matter in ⓘ
- [ ] New post: sections from `archetypes/`, single file or folder by section habit, Create draft through the Writer

## Phase 12 · Projects

Projects live in Tasks since 0.18.0: All projects is the board, and each project is a scope.

- [x] Nested repos are projects (now; found in not-a-chef, 2026-10-17): a submodule or nested clone gets its own scope, group and focus card, and leaves the parent's group (`docs/architecture.md` › Projects) (0.33.0)
- [x] Someone else's nested repo: remote owner or local commits decide; health checks off; the ⓘ says why and can flip it (0.33.0)
- [x] Designed as project review; the first board (busiest first, health dot, current phase or "Quiet since") and project scopes with health and plan progress (0.18.0–0.18.1)
- [x] All projects board: the eight weekly bars and the news by the name (0.21.0)
- [x] All projects board: "Since Oct 8th", once a row click's job is decided (2026-10-17) (0.23.0)
- [x] Since you last looked: a board row switches to the project's scope, which leads with "Since Oct 8th" (done, new, health flags) until Review Complete, kept app-side (decided 2026-10-17) (0.23.0)
- [x] Since as one line: the top row of the health and plan card ("Since Oct 8th · 5 done · 2 new · 1 flag", new flags in Amber, Hide), opening in place on a click; the scope runs focus, progress line, health card, tasks; Open Project goes; Review Complete is renamed Hide (decided 2026-10-17, `docs/design/mocks/since-row.html`) (0.28.1)
- [x] Project ⓘ on the project's health and plan card, plus Project Info in the name's right-click menu (decided 2026-10-17, `docs/design/projects.md`)

## Phase 13 · Clipboard tab

Next after the Posts marks (2026-10-17, the user): the project scope, then Save as Reference and the Markdown forms once their designs are settled.

- [x] Watching while the panel is open: `changeCount`, history in memory only, concealed and transient types never read (0.35.0)
- [x] Access behaviour: rows on their own when allowed, the ⌘V card otherwise (0.35.0)
- [x] Detection and suggested transform (0.35.0)
- [x] Transforms: Unwrap and clean-up, Markdown or Plain, Verbatim, Typography (0.35.0)
- [x] Copy writes plain, HTML and rich text at once (0.35.0)
- [x] Add as Item into the last-used file through the Writer (0.35.0)
- [x] Services menu entries and Settings › Shortcuts › Clipboard: every transform can take a hotkey. Default the obvious ones after playtesting; ⌘V may paste the barest form (plain) by default. (0.36.0: all unbound)
- [x] Consider: a Slack transform, from warped-command's Copy as Slack Markdown (headings to bold, `**` to `*`, links to `<url|text>`, overruled: links stay `[text](url)`). Slack's own format is poor enough that this was handy daily. Also consider its Notion clean-up (strips wiki links, embeds and tags). Both are dropped from obsidian-command (2026-10-17). (0.36.0; links kept as `[text](url)`, the user's call, 2026-10-17)
- [x] Clipboard scoped to a project (2026-10-17): the Clipboard tab gets a scope menu like Tasks and Posts, with All first. A copy belongs to the scope selected when it's copied, and a project scope is where saves go (decided 2026-10-17). Common text (references, snippets) is saved for that project and shown in its scope. Builds on Save as Reference (Phase 13); `docs/design/clipboard.md` The scope menu and copies by scope are built (0.40.0); saves built in 0.41.0. (0.41.0)
- [x] Save as Reference, to keep a clipboard item to look up again (e.g. a list of agents). History stays in memory, so a saved item becomes a Markdown file in a folder you choose, written through the Writer. Decided 2026-10-17: it appends a `##` section to the project's `REFERENCE.md` (the name is a setting), asks which project in All, and the project's scope lists saved items as Saved above its history (`docs/design/clipboard.md`). (0.41.0)
- [x] A click on the Markdown chip cycles named styles (Markdown, Bold headings, Stars, Plain links), each setting headings, bullets, emphasis and links; the chip names the style and the preview follows; remembered for the next copy (B from `mocks/markdown-forms.html`, picked 2026-10-17); `docs/design/clipboard.md` (0.42.0)
- [x] A copied URL offers to open it (user request 2026-10-19, `docs/design/clipboard.md` › Copied URLs): a copy that's one URL gets Open in its action row; links inside a longer copy are clickable in its opened preview. Decided 2026-10-19: Open is the primary for a URL copy; links in a longer copy's preview are clickable; a Clean Link chip takes out tracking parameters (questions 87–88) (0.71.0)

## Small work, by area

Smaller features and open bugs from Phases 6–12, gathered by area (2026-10-17) so each group can be built and tested together. Bigger features stay in their phases: Preview, New post and Post detail (Phase 11), and the Clipboard tab (Phase 13). Playtests stay in their phases and in `docs/design/playtest.md`.

**Order of work (2026-10-19).** Today's open bugs and suggestions go to the coder in chunks, grouped by the code they touch, with a playtest after each (or after a few, the user's call 2026-10-19):

1. Done in 0.66.0. Tasks list fixes: a section left empty by the focus card drops out; the focus card's header row takes the card's click; wiki links render; Settings › Tasks › Clear finished items (the same roll-off code).
2. Done in 0.67.0. Clipboard (moved up 2026-10-19, the user's call): a long copy's preview scrolls rather than stopping at 12 lines; say plainly, on the tab, that it lists only copies made while the panel is open; hard-wrapped terminal lists get Unwrap (`isHardWrapped`); Unindent chip; bold lines read as headings; plain text in SF Mono; then Settings › Clipboard, last, since it gets a switch for each new chip. Plus, first, the focus card's item shown in its own section too (`BUGS.md`, Tasks).
3. Tabs and scope menus, built now and playtested together with chunks 1 and 2 (question 57, 2026-10-19; this replaces waiting on the playtest), starting with a Clipboard follow-up: Unindent gets a Services entry and a hotkey, and is applied by default when there's an indent to take out, with Settings › Clipboard › "Unindent by default" (on). Then: search on Tasks hides the other cards while there's a query (question 40); the Tasks Show submenu; the Posts tab's second click and its Show submenu (same pattern); the scope follows you between tabs (`PanelState`). The HIG menu pass follows, once these menus have settled.
4. About and Settings: "Sites not treated like projects"; About's links leave it open; About's blurb left-aligned; activity bars on the health card.
5. Quiet Mode (questions 58–63, 2026-10-19): ⋮ and menu bar mark toggle plus a hotkey slot, off by default; quiet projects (past the stale threshold, except `#focus`/`#p0` and the current scope) fold into "Quiet (N)" in every scope and site menu, the All projects board and All tasks (`docs/design/projects.md`). After chunk 3, since it touches the same menus, and before the HIG menu pass.

6. Done in 0.69.1–0.69.2, except the HIG flags (questions 78–85). HIG menu pass and the submodule refresh (question 72, 2026-10-19): the HIG pass on every choice (Panel and menu bar, below), now that chunks 3 and 5 have settled the menus; then Snooze toggling (Unsnooze, and S on a snoozed item), then a submodule's git facts refreshing live (both `BUGS.md`).

8. The `#p0` card and the HIG flags (questions 75–85, 2026-10-19): a p0 card in Today, the mark's tooltip, the Settings switch for the dot; Keep File as the interrupted-write card's primary, Edit › Find, Focus after Complete, Open With sorted A–Z, View on Site in a post's menu, Add Task Here on a group line.

9. Copies from Claude Code in the Clipboard tab (2026-10-19, the user's screenshot, `BUGS.md`): Unwrap for terminal-wrapped lists with hanging indents, Unindent when any mode has an indent to take out, bold runs kept whole from terminal RTF.
10. Done in 0.71.0 and 0.71.2. Copied URLs and the usage log (questions 86–88, 2026-10-19): Open as the URL copy's primary, Clean Link, clickable links in previews (Phase 13); then the Debug-only usage log (Phase 17).
11. Done in 0.71.3. Today judges tasks by their line, not their file (question 94, 2026-10-19; `docs/design/tasks.md` › Today runs a dozen pages): a task counts as recent when its line was first seen or changed in the last two days, as ideas already are, so one edit to a busy `PLAN.md` no longer brings every task in it. Lines already there at a file's first read stay old. The budget waits for a mock.
12. Done in 0.72.0. The Obsidian links, Space Command's side (question 95, 2026-10-19; whether it ships at launch is decided later): `spacecommand://reveal` shows the panel on the file's project with the item selected, and vault notes open through the plugin's `obsidian://space-command` at the line when the plugin is installed (id `warped-todo` or `space-command`), else `obsidian://open`. The contract is in `docs/design/obsidian-command.md` › The two URLs, as built in the plugin.

13. Done in 0.72.1. Clipboard tidy (the user, 2026-10-19, `docs/design/clipboard.md` › Unindent tidies the ends): Unindent also trims blank lines and whitespace at the clip's start and end, and trailing spaces on each line, and is offered when there's any to trim. Then T14's result, if a Claude Code copy still gets no Unwrap or Unindent on 0.71.3.
14. Done in 0.73.0. Clipboard and onboarding answers (questions 1, 2, 4, 5, the user, 2026-10-19; `docs/design/clipboard.md` › Watching with the panel closed, decided): Settings › Clipboard › "Keep copies while the panel is closed", off, working only with Allow in Paste from Other Apps, with a reminder to allow; Today shows the latest copy as one line under the focus card, with a Settings › Clipboard switch (on, to playtest whether the saved trip to the tab beats a quieter Today); Unindent's mode is a setting, Flush by default; adding a folder opens its project once scanned, or Today when the folder holds several projects (Settings › Folders' +, onboarding, a folder promoted to a project). Docs that say "while the panel is open" change with the first.
15. Done in 0.73.2. Unwrap spaces its blocks (the user, 2026-10-19, questions 4 and 5; `docs/design/clipboard.md` › Unwrap spaces its blocks): Unwrap puts one blank line between blocks (paragraphs, headings, a list as a whole, quotes, tables, fences) where there isn't one, never between list items or inside a fence. It's part of Unwrap, on by default, with no new mode or switch, and only for copies with clear blocks: never line art, aligned text, Verbatim or a fence's contents.
16. Done in 0.74.0. Plan phases open in place (questions 15–17, the user, 2026-10-19; `docs/design/tasks.md` › Any phase opens in place): a click on any phase line opens it to list its open items; an open phase's + (on hover) opens Add Task with that phase picked; many can be open at once, kept app-side per project.
17. Done in 0.75.0. Tags in alt text and links, and Settings › Hugo Sites (questions 18–20, the user, 2026-10-19; `BUGS.md`, `docs/design/settings.md` › A Hugo Sites tab): the parser skips tags in an image's alt text and in link targets, as in code; the microsites switch and its list move to a new Hugo Sites tab, renamed, with the note that their files are still read.

Held for a mock or a check first (commander and user, not the coder yet): the Colour menu bar glyph, and the motion review. All three stay in this release and may land before the playtest (question 74).

**Wrapping up (the user, 2026-10-19).** Not a deadline: the user will say when it's close. Aim to finish chunk 6, the three held items, and today's small items cleanly, with nothing half-built, so a few weeks of playtesting can start from a settled build. No rush: the user can wait a few weeks to release, which may be simpler once back at the home office (question 74).

**Help updated for chunks 4 and 5** (done 2026-10-19 in b873de6, help at 0.69.0; deployed with the new content and 0.69.1–0.69.2 in f646984, tag deploy-2026-10-19-3; one docs pass for the whole release, the user's call, question 69):
- 0.68.0: Unindent by default, in Services and with a hotkey; search hides the other cards; the Show submenus; Posts' second click; the scope follows you between tabs; finished plan phases fold into one line.
- 0.68.1: Clipboard's lines read "Text copied to the clipboard…".
- 0.68.2 (chunk 4): "Sites not treated like projects"; About's links leave it open; activity bars on the health card.
- 0.69.0 (chunk 5): Quiet Mode (the ⋮ and mark-menu toggles, Settings › General switch, Shortcuts slot; Quiet (N) in the scope and site menus, the All projects board and All tasks; the hidden `#p0` dot; search still finds everything); Show fewer animations.
- 0.69.1 (chunk 6): Unsnooze, and S toggles (snoozed rows show only in search); a site's two menus are one; Open With's separator; Add Task's create-file question gets Cancel. (In the help, deployed 2026-10-19, f646984.)
- 0.69.2: a submodule's activity refreshes live (nothing user-facing to document).
- 0.69.3 and 0.70.0 (chunk 8): the row, post and group-line menus in HIG order, Edit › Find in app mode, Today's p0 card, the mark's tooltip, the dot's Settings › General switch, a heading's `#p0` in notes files only. (In the help at 0.70.0, f53d45b; not deployed yet.)
- 0.70.1 (chunk 9): a terminal copy with bold (Claude Code's) gets Unwrap and Unindent, and its bold holds together. (In the help at 0.70.1; deployed with 0.72.1.)
- 0.71.0 (chunk 10): a copied link or path gets Open (the primary); Clean Link, on by default, with its Settings › Clipboard switch, hotkey, editable list and Services entry; links in an opened copy's preview are clickable. (In the help at 0.72.1, deployed in f2df52b, tag deploy-2026-10-19-6.)
- 0.71.1 and 0.71.2: Debug-only screenshot flags and the usage log (nothing user-facing to document).
- 0.71.3 (chunk 11): Today shows tasks whose line is new or changed in the last two days, not every task in a recently changed file. (In the help at 0.72.1, deployed in f2df52b, tag deploy-2026-10-19-6.)
- 0.72.0 (chunk 12): `spacecommand://reveal` shows the panel on a file's item; vault notes open through the plugin's `obsidian://space-command` link when the plugin is installed and on. (In the help at 0.72.1, deployed in f2df52b, tag deploy-2026-10-19-6.)
- 0.72.1 (chunk 13): Unindent also trims blank lines at a clip's ends and trailing spaces on each line, and is offered (hint "Spaces at the ends") when that's all there is. (In the help at 0.72.1, deployed in f2df52b, tag deploy-2026-10-19-6.)

**Waiting on the user** (2026-10-18; numbers are the open questions', so they can be answered by number)

- [x] 29. A download link in the setup help at launch: yes (2026-10-18; Phase 20)
- [x] 39. Focus card: show the queue count ("1 of 5"): yes, to try (2026-10-18; Rows and writes)
- [x] 40. Search on Tasks (0.64.0): hide the other cards while there's a query, leaving the focus card and the results: yes (2026-10-19; in chunk 2 of the order of work)
- [x] 41 (the focus queue) and 43 (0.65.1–0.65.3): moved to `TESTING.md` as T1–T5 (2026-10-19), with tests of their own numbers so they don't collide with questions; the user works through them offline
- [x] 42. The pinned focus card, capped at a third of the panel, keeps its hard cut rather than a fade: yes (2026-10-19)
- [x] Answered 2026-10-18, recorded in `BUGS.md`: 44 (a section left empty by the focus card drops out), 45 (the Show submenu follows the HIG: Tasks and Ideas, Tasks, Ideas), 46 (performance: log only for now), 47 ("Sites not treated like projects"), 48 (withdrawn: the site's text isn't centred), 49 (Unindent is its own chip), 50 (a bold line becomes a heading one below the copy's highest, else `##`), 51 (a Clipboard tab in Settings), 52 (switches hide chips only), 53 (shortcut recorders move to that tab), 54 (Unindent keeps lists' nesting), 55 (no match across tabs shows the tab's All), 56 (clear finished: 1, 3, 15 or 60 minutes, end of day, next day)
- [x] Playtests, all passed (2026-10-18): 30 (the Tips page's clicks), 35 (plan bars line up), 36 (long rows fold), 37 (the first clipboard alert lists the app, and its deep link lands on Paste from Other Apps), 41 (the gap at the top when scrolled)
- [x] Answered 2026-10-19: 75 (the `#p0` dot: A, a p0 card in Today), 76 (a tooltip on the mark: yes, to try), 77 (the card's items stay in their groups too: yes), 78 (the interrupted-write card: Keep File is the primary), 79 (Search moves to Edit › Find, as the HIG has it), 80 (Priority keeps `#p0` first), 81 (Focus moves up after Complete), 82 (Clear Clipboard History stays in the ⋮'s second group), 83 (Open With's other apps A–Z), 84 (View on Site in a post's right-click menu), 85 (Add Task Here on a group line's right-click menu)

**Panel and menu bar**

- [x] `tools/deploy.sh` deploys from a temporary clean worktree at HEAD, so other sessions' uncommitted app work in the shared checkout doesn't block a site deploy; it still ships only committed files (2026-10-17, content session; moved up 2026-10-18, after three deploys waited on app work) (25f1b14)
- [x] A faint ring stands in for the health dot on a menu row that has none (someone else's repo like blowfish, or a site that isn't a project), so rows line up (decided 2026-10-18, `docs/design/projects.md`) (0.63.3)
- [x] App icon: the Dock and ⌘-Tab show the generic icon since app mode (0.61.0); B, Charcoal, chosen 2026-10-18 from `docs/design/mocks/app-icon.html`: warm charcoal, ␣ in Sage, ⌘ in cream Text (next, decided 2026-10-18; directions in `docs/design/mocks/app-icon.html`) (0.61.3)
- [x] One type scale on every tab: Title 16, Body 13, Prose 12, Control 12 medium, Meta 11, mono a step under; Clipboard's spacing opened up (decided 2026-10-17, `docs/design/README.md`) (0.36.2)
- [x] Panel hotkey, unbound, with the recorder (0.37.0)
- [x] Settings › General: "Keep panel in front", off by default, for people who do want it pinned (2026-10-17) (0.38.0)
- [x] Tab bar hover: brighten the hovered tab's icon (no background highlight) (0.38.1)
- [x] Menu bar mark as one image (the glyph in the label colour), with a Terracotta dot when any `#p0` exists (0.39.0; the image was built in 0.4.0, the dot now follows #p0)
- [x] App icon round 2: B2 Charcoal in dark, B4 Paper in light, the mark bigger and balanced, the glass turned down; About and the panel badge follow the appearance (decided 2026-10-18, `docs/design/panel.md`). Then re-draw the teaser's shots, which show the old Sage badge (0.61.8)
- [x] Microsites skip fixture-shaped sites (`exampleSite`, `tests/`, `test/`, `testdata/`, `fixtures/`, sites inside a theme), shown in Hidden, the list editable in Settings › Folders and per folder in `.spacecommand.toml`; the scope menu indents nested projects under their parent (decided 2026-10-18, `docs/design/projects.md`) (0.62.0)
- [x] Promotions can be undone: Stop Treating as Project in a promoted project's right-click menu and ⓘ, and ⌘Z right after; Posts' site menu indents nested sites (decided 2026-10-18, `docs/design/projects.md`) (0.63.0)
- [x] Settings tabs fit their content instead of scrolling: the window resizes per tab, lists keep their own scroll (decided 2026-10-18, `docs/design/settings.md`) (0.63.1)
- [x] Code review of today's work (0.61.0 to 0.63.x, from 9a73ce1), once the Settings sizing patch lands: security (file access, writes, the undo stack, deploy scripts), sanity and safety (the click and activation handling, promotions, detection rules). Findings go to `BUGS.md` and the coder (queued 2026-10-18; the whole-app review stays in Phase 19) (done 2026-10-18; ten candidates in `BUGS.md`)
- [x] Plan group: finished phases fold into "✓ N phases done" at the top, opening in place; a newly finished phase waits out the Clear finished items delay first (decided 2026-10-19, question 64, `docs/design/tasks.md`; chunk 1 follow-up, the user's screenshot) (0.68.0)
- [x] Plan group: every phase line opens in place on a click, listing its open items as the current phase does; an open phase shows a + on hover that opens Add Task with that phase picked; many phases can be open at once (playtest decides), each kept open app-side per project; the current phase starts open and can be folded (the user, 2026-10-19, questions 15–17, `docs/design/tasks.md`; chunk 16) (0.74.0)
- [x] Quiet Mode: fold inactive projects into "Quiet (N)" across menus, the board and All tasks, and hide the menu bar's `#p0` dot; toggle in the ⋮, the mark's menu and Settings › General under Appearance (decided 2026-10-19, `docs/design/projects.md`; chunk 5) (0.69.0)
- [x] Settings › General › Appearance: "Show fewer animations", off by default; on, the app uses its Reduce Motion fallbacks whatever the system setting says (decided 2026-10-19, question 66, `docs/design/motion.md`). Beside Quiet Mode's switch (0.69.0)
- [ ] The `#p0` dot needs explaining (user feedback 2026-10-18; decided 2026-10-19, questions 75–77, `docs/design/panel.md`: a p0 card in Today under the focus card and progress, the rows kept in their groups, a tooltip on the mark, and the Settings › General › Appearance switch): at launch nothing says what it refers to, and a red dot that points at nothing annoys people. Mock first: Today may get its own block for `#p0` items, so the panel answers the dot. Plus the Settings › General switch to turn the dot off, which the design log promised but wasn't built
- [x] Nested projects are named by their path from the parent project: "w42/themes/w42", not "w42 (in w42)", in the Tasks scope menu and the Posts site menu (user feedback 2026-10-18, `docs/design/tasks.md`) (0.61.1)
- [x] App mode: "Show in Dock and app switcher" in Settings › General, on by default for now, so ⌘-Tab finds the app; a real main menu; opening the panel brings the app forward; no traffic lights (decided 2026-10-18, `docs/design/panel.md`) (0.61.0)
- [x] The panel jumps back to its edge after a drag: decide on mouse-up, snap only near an edge, otherwise stay put (user report 2026-10-18, `BUGS.md`, `docs/design/panel.md` › Dragging the panel) (0.65.1)
- [x] About window 500 pt wide, up from 380 (user feedback 2026-10-18, `BUGS.md`) (0.65.1)
- [x] Pin the focus card (or prompt, or offer) and the progress line under the header, so only the list scrolls (user feedback 2026-10-18, `docs/design/focus.md`) (0.65.2)
- [x] The scope follows you between tabs: one current place, carried across; no match shows the tab's All (user feedback 2026-10-18, `BUGS.md`) (0.68.0)
- [x] Show submenu in the Tasks scope menu (Tasks and Ideas, Tasks, Ideas) in place of the two filter checks; re-check the whole menu against the HIG (user feedback 2026-10-18, `BUGS.md`) (0.68.0; the HIG re-check goes with the HIG pass below)
- [ ] Menu bar icon setting: Monochrome, Colour, Hidden (only with app mode or a hotkey); mock the Colour glyph first (user suggestion 2026-10-18, `BUGS.md`)
- [x] Dock and ⌘-Tab icon follow light and dark mode: parked 2026-10-19, macOS doesn't change Finder's either
- [ ] Motion: the design log's rules in one place (system springs, Reduce Motion fallbacks), then review its proposed rows in the running app with the user and settle each one
- [ ] HIG pass on every choice (asked 2026-10-18): each menu (the ⋮, the menu bar mark's right-click, the scope menus, every row's, group line's and section's right-click menu, Open With, the main menu in app mode) ordered by use and grouped with separators, with destructive items last; and each row of buttons (the focus card's choices, the offer, the daily prompt, Add Task, confirmations, sheets and alerts, Settings) with the primary trailing, Cancel beside it, alternatives further left, and specific verbs, never OK. List what's out of order, fix it, and note any case where the HIG and the app's own rules disagree, for the user to settle Audit done and clear cases fixed (0.69.1); flags settled 2026-10-19 (questions 78–85, see Waiting on the user); built in chunk 8.

**Rows and writes**

- [x] The line picker for ambiguous matches (0.43.0)
- [x] An undo refused out of view switches to the row's view and shows the refusal there (it beeps for now) (0.43.1)
- [x] Tagged for another project: editable in the tagged project, read-only where the line lives (done state shown), and a click there switches to the tagged project with the item in view (`docs/architecture.md` › Projects) (0.44.0)
- [x] Tagged for another project, follow-up: the read-only row's text is Dim, and a `#focus` line tagged for another project is B's focus, not A's (`docs/architecture.md` › Projects) (0.44.1)
- [x] Squash Done: roll off finished rows now, app-side, from a section or group line's right-click menu (that block) and the header ⋮ (the whole list); ⌘Z brings them back (decided 2026-10-17, `docs/design/tasks.md` › Squash Done) (0.45.0)
- [x] Focus raises its block: the focused task's section leads its group, and its group leads Today and All tasks; ordering only, back in place when the focus goes (decided 2026-10-17, `docs/design/focus.md`) (0.45.0)
- [x] Focus card cuts long text to two lines like a row, click to show it all (user feedback 2026-10-18, `docs/design/focus.md`) (0.61.2)
- [x] The focus offer card folds long text to two lines like the focus card, click to show it all (decided 2026-10-18, `docs/design/focus.md`) (0.61.4)
- [x] Focus card shows its queue (0.65.0): "1 of 5" when more `#focus` items wait behind it in the same scope; nothing with only one (decided 2026-10-18, question 39, to try; `docs/design/focus.md`)
- [x] Queued focus items stay as rows in Today with their `#focus` chip; only the card's item leaves the list (user feedback 2026-10-18, `BUGS.md`, `docs/design/focus.md`) (0.65.1)
- [x] A completed item that moves pauses in place (~0.6s), fades out, and fades in at its new spot; the rows around it hold still (user feedback 2026-10-18, `docs/design/motion.md`) (0.65.3)
- [x] Clicks anywhere on the focus card, header row included, act like clicks on its text (user report 2026-10-18, `BUGS.md`)
- [x] A section left empty by the focus card's item drops out (question 44, `BUGS.md`)
- [x] Settings › Tasks, "Clear finished items": 1, 3, 15 or 60 minutes, end of day, next day (default) (user suggestion 2026-10-18, `BUGS.md`)
- [x] Wiki links in rows: `[[note]]` shows as its text, like a Markdown link (`BUGS.md`)
- [x] Mentions: gather `@handle`s from collected tasks into the index (no team file), then design how they show (`docs/design/tasks.md` › Mentions) (gathered in 0.45.4; a chip on the row in 0.46.0)

**Projects: what's detected**

- [x] Test folders: a one-time "Leave test folders out?" suggestion, written to `.spacecommand.toml` on Yes (0.34.0; the minimal ignore editor, adding entries only)
- [x] Posts: one Show Posts card per nested site, only in its project's scope; no card for a site with no posts (`docs/design/posts.md`) (0.34.0)
- [x] Granted folders that are themselves a repo or vault count as projects, with scope entries (repos already did; vaults 0.49.0)
- [x] Vaults as projects in the index: vaults join `snapshot.projects`, so the Projects tab, health and momentum include them (decided 2026-10-17; only Tasks treats them as projects as of 0.13.0) (0.49.0)
- [x] Tag clashes: the pick-a-project suggestion leads with the project inferred from scope (0.50.0)

- [x] Example folders join test folders in the leave-out card: `exampleSite/` and `examples/`, with the card's wording naming what it found (decided 2026-10-17, `docs/architecture.md` › Projects) (0.35.0)

Open bug: a submodule's git facts refresh only on the next full walk, not live (`BUGS.md`).

**Projects: review**

- [x] Health rows that expand to evidence and choices; Mark Reviewed through the Writer (0.53.0)
- [x] Suggestions: Treat as Project and Not Now; tag-link chips with unlink and redirect; Hidden in Settings › Advanced brings them back (0.54.0)
- [x] Project detail: focus card, health card, `PLAN.md` phases with progress, task files by section, "Tagged #tag" sections (0.55.0)
- [x] Activity bars on the health card's "Active today" row (user suggestion 2026-10-18, `BUGS.md`) (0.68.2)

**Posts**

- [x] Published posts set apart from drafts: a hollow Sage ring (10 pt) for a draft, a filled Oak dot for published, "Recent" renamed "Published" (signed off 2026-10-17, `mocks/posts-published.html`) (0.39.1)
- [x] The year row in one site (0.47.0)
- [x] View on site: the URL from `baseURL` plus the post's path, honouring `slug:`/`url:` (both real sites use `slug:` and no permalinks); the button shows only when the page exists in the site's `public/`, since not-a-chef publishes drafts (decided 2026-10-18, question 23; `docs/design/posts.md`) (0.59.0)
- [x] A second click on the Posts tab steps through Drafts and published, Drafts, Published; Show submenu to match (user suggestion 2026-10-18, `BUGS.md`) (0.68.0)

**Settings**

- [x] Settings › Folders: per-root ignores written to `.spacecommand.toml`, submodule suggestions, and the offer to follow symlinked folders (per link; a target outside the grant is a new grant) (ignores and submodules in 0.48.0; symlinks 0.51.0)
- [ ] Settings › Tasks: task files and their shapes
- [x] Settings: "Treat microsites as projects" (off by default) (0.52.0)
- [x] Settings › Hugo Sites, a new tab (the user, 2026-10-19, questions 19–20, `docs/design/settings.md`): "Treat microsites as projects" and its list move there from Folders, as "Treat Hugo sites inside a project as projects" and "Never treat these as Hugo sites", with a note that their files are still read and a folder's ignores skip files; later the tab takes the Preview command, post defaults and the per-site ⓘ (this replaces the Settings › Posts item) (chunk 17) (0.75.0)
- [x] The "Ignored in <folder>" header reads oddly for a folder with a short or plain name ("Ignored in me", the user, 2026-10-19, question 21). Decided (question 21, A): it names the selected folder as a folder: "Ignored in", a folder glyph, then the folder's path as the list above shows it (`~/writing/me`), so it reads as the selected folder's ignores (`docs/design/settings.md`) (0.75.1); "Symlinked folders in <folder>" follows it (question 22)
- [x] A setting for the draft note's front-matter field (0.56.0, in the site's ⓘ). `working_on:` is our own habit, not a Hugo convention, so other sites will name it differently or not have one.
- [x] "Not sites" becomes "Sites not treated like projects" (question 47, `BUGS.md`) (0.68.2)
- [x] About: a link no longer hides the window; the blurb left-aligned at the card's width (user reports 2026-10-18, `BUGS.md`) (0.68.2)

**Clipboard**

- [x] Unindent chip with three modes: common indent, ignore the first line, flush everything; lists keep their nesting in the first two (questions 49, 54, `BUGS.md`)
- [x] Markdown styles read a wholly bold line as a heading (question 50, `BUGS.md`)
- [x] Plain-text copies in SF Mono, row and preview (user suggestion 2026-10-18, `BUGS.md`)
- [x] Settings › Clipboard, a new tab: a switch per transform (chips only), a check per Markdown style, and the shortcut recorders moved in from Shortcuts (questions 51–53, `BUGS.md`)
- [x] Unwrap spaces its blocks, by default, for copies with clear blocks (questions 4 and 5, 2026-10-19; chunk 15)
- [ ] Naming pass on Clipboard's terms and modes (the user, 2026-10-19): with Unwrap now spacing blocks too, "Unwrap" may become "Auto wrap" or similar. Review every chip and mode name together (Unwrap, Unindent and its three modes, Strip prompts, Verbatim, Typography, Clean Link, Markdown styles), plus Settings › Clipboard, Services and the help, before 1.0. Commander and user first, then the coder

## Phase 14 · Teaser site

- [x] Teaser done (squashed): designed, deployed to space-command.ca with `/preview` and `/deploy`, `favicon.ico` shipped with the host's `.dh-diag` and `favicon.gif` left alone, Follow along pointing at the Space Command series on warpedvisions.org (`/blog/space-command/`, not live yet) with its feed beside it, and the palette's social image (source and PNGs in `marketing/`, exported by `tools/social-png.sh`)
- [ ] Publish the series' first post on warpedvisions.org after the warped updates (the link 404s until then)
- [ ] Changelog page at `/changelog/`, built from `CHANGELOG.md`, and a Privacy page at `/privacy/` matching the promise in About (the full policy is Phase 16). About links to both.
- [ ] More teaser-line variants for the palette image (2026-10-17, content session)
- [x] Swap the mock panel for real screenshots (live 2026-10-17, deploy-2026-10-17-3; see Real screenshots in `docs/design/site.md`). Until then the mock panel's spacing is approximate: tightening the page's line height (2026-10-16) shifted it a little, and that's accepted rather than tuned.
  - [x] Decided (2026-10-17): light and dark shots, following the page's theme; the shots cycle on their own and the tabs in them are clickable too
  - [x] Debug `--clipboard-fixture <file>` fills the Clipboard tab from JSON and never reads the real clipboard (0.35.0)
  - [x] `--snapshot` draws at the backing scale (2x on Retina, 760 px wide) with the panel's 18 pt corners and hairline, transparent outside; no shadow, and the panel is solid Base, not glass
  - [x] Debug `--panel-size` fixes the panel's frame (0.34.0); the shots use 380x660
  - [x] Built as mocked: Today, All projects (its phase line reads "4. Translation · 0 of 3", not the mock's "4 of 9"), a project's health and plan card, Posts with Drafts and Recent. Clipboard isn't built.
  - [x] Fresh `--reset-all` store: the focus card follows the files, the focus offer never shows, the width is the 380 pt default. The daily prompt shows in a scope with tasks and no focus, so the demo world carries a `#focus` (Today's shot shows one anyway).
  - [x] `tools/demo-world.sh` and its templates in `marketing/demo-world/`, dates relative to the run
  - [x] `tools/screenshots.sh` (2026-10-17): builds the Debug app without touching a running copy, rebuilds the demo world, and draws Today, All projects, sourdough-book and Posts in light and dark at `--panel-size 380x720` from a throwaway store. Not run yet: it launches a test copy, which needs the user's OK.
  - [x] Coder: a Debug `--light` flag, the mirror of `--dark`, so a light shot comes out light while the system is in dark mode (the script already passes it) (0.35.0)
  - [x] `tools/deploy.sh` stages `shots/` (46ad701)
  - [x] Today, All projects, sourdough-book and Posts are `<picture>` shots, with clickable tabs (46ad701)
  - [x] Clipboard's shot, from `marketing/demo-world/clipboard.json` through `--clipboard-fixture`; all five views are shots now
  - [x] Coder: retire `--sample` (`SampleContent.swift`), which the demo world supersedes (0.36.1)
  - [x] Before deploying (2026-10-17): retake every shot once the new type scale lands and the user has tested it, and make the panel 3–4 cm shorter on the page (about 110–150 px), so it fits its area
  - [x] Deployed with the user's OK (deploy-2026-10-17-3)
  - [x] Today showed no ideas: deliberate, since ideas already there at a file's first read never count as new (`docs/design/tasks.md` › Today). The demo world tags an idea `#p1` to show one.
- [x] The teaser's mock panel still shows five tabs: change it to Tasks, Posts and Clipboard, matching 0.18.0 (content session)

## Phase 15 · Onboarding

Waits until the tabs have been playtested.

- [x] Designed: the first run is mocked
- [ ] Welcome window: folders, what was found (Hugo sites, suggestions), hotkey and Open at login
- [ ] Tour note, offered and written through the Writer, never recreated
- [ ] Later, after review: consider onboarding inside the panel

## Phase 16 · Docs

- [x] Docs reorganised into `docs/` (squashed; 2026-10-17): the design log split by area under `docs/design/`, `docs/architecture.md`, task files left at the root, every path updated
- [x] Help screenshots from the demo world (content session, 34f8319): `tools/screenshots.sh help`, the `--help-shots` overlay in `marketing/demo-world/help/`, and `![alt](shot:<name>)` in a help page; Focus and calm has its first two, and the rest wait on three Debug flags asked of the coder (`--quiet-mode`, `--finish-focus`, `--snapshot-part focus`)
- [ ] User guide: tags, task files and shapes, `.spacecommand.toml`, custom formats, updates, and following symlinked folders (offered per link, never on its own)
- [ ] Privacy policy, matching the promise in About
- [ ] README rewritten for users, and `CHANGELOG.md` brought up to date

## Phase 17 · Testing

- [ ] Usage log, Debug only (decided 2026-10-19, question 86): count each menu item, row choice and button the user picks, app-side (Application Support, never in a repo, never sent), with a Debug flag to print the counts; built only under `#if DEBUG`, so release builds have none of it. Used to back decisions like the row menu's order (question 81)
- [ ] Remove the usage log entirely before the 1.0 release, code and stored counts alike (question 86; check in Phase 19 · Review)
- [ ] Long playtest on real roots across all tabs. Work through `docs/design/playtest.md`, and log findings in `BUGS.md`.
- [ ] Performance: idle CPU, first scan of about 200 repos, relaunch replay. Expanded 2026-10-18, after the user saw occasional lag in the Debug build:
  - First, compare with a Release build on the same folders: if the lag goes, it's mostly the Debug build's unoptimized Swift (SwiftUI diffing, parsing and GRDB run several times slower at `-Onone`); if it stays, profile it in Instruments (Time Profiler, SwiftUI, Hangs) and log what's found in `BUGS.md`.
  - Background: a `swift test` benchmark that scans a generated tree (the demo world scaled up toward 200 repos) and fails past a time budget, run in Release (`swift test -c release`); plus a check that idle CPU stays near zero once the scan is done (FSEvents only, no polling), and that one file change rescans only its file.
  - UI: signposts around the list build, search filtering and the completion hold, and a scripted run (scroll, search, tick, switch scope) under `xctrace` on the demo world, reporting hitches and main-thread time; budgets set from the first runs.
- [ ] Accessibility: VoiceOver, keyboard-only use, Reduce Motion, light mode contrast, and the menu bar mark under Increase Contrast, Reduce Transparency and tinted wallpapers
- [ ] Writer under real editors saving at the same time (Obsidian, VS Code, iA Writer)

## Phase 18 · Licensing

The alternative to the App Store: a licence key bought from space-command.ca and entered in Settings. Keep it as standard as possible, so it works the way people expect from other indie Mac apps. The demo is limited in scope, not time, and it's kind: the app is useful without a licence, nothing is ever locked or lost, and it doesn't nag (see Principles in `docs/architecture.md`). The research items are for the agent and the user alike. The design and its build order live in `docs/design/licensing/` (`proposal.md` for the whole proposal, `plan.md` for the step detail, and `README.md` as the folder's guide), owned by the "space-command license agent" session; its proposals (2026-10-19) wait on the user's answers. That session builds the licence library itself, not only its design (the user, 2026-10-19, question 2). The user approved the approach and the plan (2026-10-19: "approach looks good, plan looks good"), covering `proposal.md` and `plan.md`; the proposal's questions stay open except 12, which that session settled by building `SpaceCommandLicence` and `sc-licence` itself. **Build deferred** (2026-10-19): nothing here starts until the user restarts Phase 18. The build starts fresh from `plan.md` step 2: the license session's two uncompiled drafts were removed at the user's request (2026-10-19) and are in `~/.Trash/SpaceCommandLicence-drafts-2026-10-19` if wanted.

- [ ] Answer the licensing proposal's open questions (1–11; `docs/design/licensing/proposal.md`, with the mock `docs/design/mocks/licence.html`). The approach and plan are approved (2026-10-19)
- [ ] Research: how indie Mac apps sell direct today. Compare merchants of record (Paddle, Lemon Squeezy, FastSpring) and Stripe with its tax add-on, for a Canadian seller: sales tax and VAT, fees, built-in licence keys, webhooks, refunds, and the checkout's look.
- [ ] Research: the key and how it's checked. Hybrid, with offline as the base: a key signed with Ed25519 (name, email, edition, date) that the app checks with the public key it ships with, and needs no network. On top of that, an optional online check, and what it would add (refunded or shared keys, a device count) against the cost to "Nothing leaves this Mac". Any failure or no network falls back to the offline check, never to demo.
- [ ] Research: the demo's limit. Candidates: one folder, a few projects, or one tab's worth of features. It must leave the app useful, and reaching it must never hide or lock anything already shown.
- [ ] Pricing details, within the direction (one-time, $10 for one person and $50 for a team, decided 2026-10-16): the currency, what a key covers (major versions, number of Macs), a team's size, and whether education or kid pricing happens
- [ ] Design: mock Settings › Licence (paste a key, who it's licensed to, Buy…, Find My Key), and how the demo's limit shows where you reach it, in the app's voice. Mocked (proposed, 2026-10-19): `docs/design/mocks/licence.html`
- [ ] Licence mechanism: verify the key, store it, unlock at once with no relaunch. Sandbox-compatible, and kept apart from a future App Store build, which wouldn't use keys.
- [ ] Buy page on space-command.ca: checkout, the key on the thank-you page and by email, and Find My Key for a lost one. Where keys are signed (the merchant's own keys, or a small webhook holding the private key) follows from the research. The site is static today.
- [ ] Tests: valid, tampered and wrong-product keys, a key from a later version, and the demo limit
- [ ] Beta mode (future, 2026-10-17): a beta build lasts 30 days, then asks for a newer one. Leaning: count from the build date stamped into the app (not first launch, so reinstalling doesn't reset it), and have Sparkle's beta feed offer the newer build well before the end. Decided 2026-10-17: an expired beta goes read-only, still showing everything, with a banner offering the update; the warning starts 3 days before; betas need a special beta key, so the beta also tests how keys work

## Phase 19 · Review

- [ ] Code review and security review of the whole app (deferred here, decided 2026-10-18; today's work had its own review)
- [ ] Every inference visible and overridable, nothing written without the user's say
- [ ] Licensing: the key check and the buy page in the security review
- [ ] Doc pass on what the app reads (the user, 2026-10-19, question 6): since 0.73.0's "Keep copies while the panel is closed", the privacy page (`docs/design/mocks/privacy.html`) and the teaser's "Nothing leaves your Mac" line say the clipboard is read only while the panel is open. Reword both ("while the panel is open, or all the time if you turn that on"), with About's blurb if it follows, and deploy
- [ ] Name check: keeping "Space Command" (decided 2026-10-17). A cursory search found no live project or mark it would disrupt: the namesakes are US Space Command, a Python satellite tool (`space-command` on PyPI) and old games; a "SpaceCommand" desktop manager has no repo or download behind it; the one USPTO "SPACE COMMAND" record (Zenith, Reg. No. 1337635, likely the TV remote) was cancelled in 2006. Left before 1.0 or an App Store listing: a direct search of USPTO (tmsearch.uspto.gov) and CIPO for live "space command" marks in classes 9 and 42
- [ ] Release readiness: Developer ID signing, notarization, the Sparkle appcast, update checks opt-in through Sparkle's first-run question, sending only the version (`SUEnableSystemProfiling` off), privacy manifest, the privacy page (`docs/design/mocks/privacy.html`; signed off and live at space-command.ca/privacy.html, deploy-2026-10-17), screenshots (real ones replace the teaser's HTML panel, Phase 14), download page copy

## Phase 20 · Launch site

- [ ] Grow the teaser into the full site: features, screenshots, docs, privacy policy
- [ ] Add the download link, on the site and in the setup help (`docs/help/setup.md`, decided 2026-10-18, question 29), and move the appcast to `https://space-command.ca/appcast.xml`. Back up the Sparkle EdDSA key first.

**Search and sharing (reviewed 2026-10-18; to settle with the user once the www redirect is tested)**

- [x] `www.space-command.ca` redirects to `space-command.ca` with a 301 (`docs/design/mocks/.htaccess`, shipped by `tools/deploy.sh`)
- [ ] Canonical links on the home page and `privacy.html` (the help pages have them)
- [ ] `robots.txt` and `sitemap.xml`, generated by `tools/deploy.sh` from the staged pages, with `lastmod` from git; `version.txt` kept out
- [ ] A more specific home page title than "Space Command", e.g. "Space Command: a Mac sidebar for your Markdown projects and TODOs" (under ~60 characters), and "macOS" and "Markdown" early in the description
- [ ] Open Graph and Twitter tags on the home page and the help template, with the palette's social image (`marketing/`) as an absolute `og:image` and `twitter:card=summary`
- [ ] JSON-LD: a `WebSite` block naming the site now; a `SoftwareApplication` block (macOS 26, price under `offers`) at launch
- [ ] Google Search Console and Bing Webmaster Tools: verify the domain by DNS TXT and submit the sitemap (the user's accounts)
- [ ] A 404 page in the site's style, kept as a 404 status (`ErrorDocument`), plus `AddDefaultCharset UTF-8`
- [ ] Lighter screenshots: WebP in the existing `<picture>`, `loading="lazy"` below the fold, and a long cache for `shots/` and the icons (now `max-age=600`)
- [ ] Help descriptions written per doc (front matter), falling back to the first sentence, not the first paragraph cut with "…"
- [ ] Links in: the warpedvisions.org series and the repo's README link the site; at launch, AlternativeTo and MacUpdate listings

## Helper · obsidian-command

An optional download for Obsidian: warped-command cut down to authoring help (tags, dates, checklists), replacing `warped-todo` in place. Design in `docs/design/obsidian-command.md`. Not on the launch path.

- [x] Settle the keep/drop list against the code (approved 2026-10-19, `obsidian-command.md` › Approved plan)
- [x] Fork this plan into the warped-command repo for an agent working there (its `PLAN.md`, 2026-10-19)
- [ ] Space Command side: a `spacecommand://reveal?path=&line=&text=` URL scheme that shows the panel on the file's project with the item selected (or the file's tasks); and opening vault notes through the plugin's `obsidian://space-command` handler, at the line, when the plugin is installed (`obsidian-command.md` › Approved plan)
- [ ] Strip what Space Command does: sidebars, scanning, focus, projects, posts, the converters
- [ ] Match Space Command's tag rules: `#todone` with no date stamp, no `#moved` or `#today`
- [ ] Release zip and install instructions, one step per line
- [ ] Teaser site: a page for the optional download, and a link from Space Command's Settings › Advanced

## Future

Ideas past launch, not yet scheduled.

**Claude-friendly features** (a group, the user's call 2026-10-19): Space Command working well beside Claude Code sessions in the same repos.

- [ ] Stretch: links in an opened copy's preview underline on hover, which needs an AppKit text view for the preview (question 6, the user, 2026-10-19: start without).
- [ ] Search the clipboard history (the user, 2026-10-19, queued for later).
- [ ] Images and files on the Clipboard tab (the user, 2026-10-19, queued for later): today only text is listed.
- [ ] Questions from a session, answered in the panel (idea, 2026-10-19). A Claude session copies its open questions with `pbcopy`, in a form Space Command recognises (a first line marking them as questions, then one numbered question per line, each with its recommendation). The Clipboard tab shows them as a card: each question a row, with quick answers where the shape is clear (Yes · No, A · B) and a field for anything else. Copy Answers puts "1. yes\n2. B" on the clipboard to paste back into the session. Nothing is sent anywhere on its own. Decided 2026-10-19: the clipboard round trip first; the user would like an optional way to send answers straight to the session later ("it would be amazing"), so design one: a file the session reads, or a message to it. Open: the marker's exact form. Needs the long-copy scroll fix first (`BUGS.md`).
- [ ] Claude knows the user's own edits made in Space Command (idea, 2026-10-19). The user tracks progress in the app, so ticking a box or adding a task writes `PLAN.md`, `BUGS.md` or `TODO.md`, and a Claude session then finds uncommitted changes it didn't make and doesn't know whether it may commit them. Space Command already keeps an undo journal of every write; let a session read it, so it can tell "the user ticked this in Space Command" from "another session is mid-edit". Decided 2026-10-19 (question 70): the app keeps a log of its writes app-side, never in the repo; a small command prints the recent ones for the current folder (`sc writes --since 1h`), and nothing when there are none; a Claude Code hook runs it at session start (or before each prompt), so a session sees "the user ticked 2 boxes in PLAN.md 10 minutes ago" at no cost when nothing changed. An MCP server comes later, if questions-in-the-panel and the reveal link need a session to talk back to the app. Until it's built, a `CLAUDE.md` rule covers this repo.
- [ ] The `spacecommand://reveal` link, shared with obsidian-command (Helper phase), so a session can point the user at an item in the panel

**Other ideas**

- [ ] See the focus queue: the whole queue in order, from the card's "1 of N" (a click opens it), with each item's project and a way to reorder (Focus Now, Focus Next). Mock first (user request 2026-10-18, `docs/design/focus.md`)
- [ ] Tray popover, out of scope since 2026-10-16: focus, the next few items by priority, one "needs a look" health row, and the header ⋮. Its design stays in `docs/design/panel.md`.
- [ ] Tray only: a setting that makes the tray popover the app's only window, with no panel
- [ ] Once the tray is back, a setting for what a left-click on the menu bar mark opens: the panel (as now) or the tray's Today drop-down. Playtesting decides the default (see `docs/design/playtest.md`)
- [ ] Today shows a limited set: tasks judged by their line, not their file (chunk 11); a budget with a few rows per group and "N more"; Squash Done makes room for the next (user request 2026-10-19; `docs/design/tasks.md` › Today runs a dozen pages; mock first, questions 92–94)
- [ ] Review Settings as a whole: each tab's size, how settings are grouped and which tab they sit on, and the language of every label and note (user request 2026-10-19)
- [ ] Rename a project: a name option when adding a folder (and later in Settings › Folders), so a project shows under a name other than its folder's (`warped-space-command` as `space-command`), without renaming the folder. The name is kept app-side, both `#tag`s are read (the old as an alias), new tags use the new name, and files are never rewritten (decided 2026-10-18)
