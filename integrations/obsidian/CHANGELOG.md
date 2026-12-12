# Changelog

All notable changes to ␣⌘ Space Command for Obsidian. History from before 1.0.0, when the plugin was Warped Command, is in [CHANGELOG-ARCHIVE.md](CHANGELOG-ARCHIVE.md).

## [1.5.0] - 2026-12-12

### Added

- Snooze until…, in the command palette: Tomorrow, In a Week, In a Month,
  Pick a Date… or No Date, as in Space Command's Snooze menu. It writes
  `#snooze/2026-12-20` (or `#snooze` for No Date), replacing a snooze tag
  already on the line. The same day again says "Already snoozed until
  2026-12-20."

### Changed

- Toggle snooze snoozes until tomorrow, writing `#snooze/<tomorrow>`, as
  Space Command's S does. Turning it off works only while the line is
  still snoozed: once its day has come, it says "It isn't snoozed." and
  the dated tag stays as the record.
- A line under a snoozed heading, or in a snoozed note, says "Its heading
  is snoozed." when you snooze or unsnooze it; change the heading's tag
  instead.
- A dated snooze is drawn as a snooze chip until its day comes, then as an
  ordinary tag. Heading progress and the chips are drawn again when the
  day turns.

## [1.4.5] - 2026-12-10

### Fixed

- A checkbox inside a code block is code, not a task: ticking it or typing
  `x` into it no longer changes its `#todo` to `#todone`.
- A dated snooze, such as `#snooze/2026-12-20`, reads as a snooze until the
  start of that day, as in Space Command 0.171.0. Once the day comes, the
  item sorts and counts as awake, Toggle snooze snoozes it again with a
  plain `#snooze`, and the dated tag otherwise stays as a record.
- Turning the plugin off and on again no longer leaves extra watchers on
  the team note behind.
- Tab lock no longer writes messages to Obsidian's developer console.

## [1.4.4] - 2026-10-29

### Fixed

- In a `#triage` note, a bullet nested under another is a note on it, not
  a line to sort, as in Space Command 0.141.0. A line ending in "→" and a
  plan's name, such as "→ Beta requests", reads as sorted.

## [1.4.3] - 2026-10-29

### Changed

- `#triage` is a tag, as in Space Command 0.140.0. It marks lines to sort
  in Space Command into Plan, Later or Drop. Tag it on a heading for the
  lines under it, or on a line of its own or the note's `#` title for the
  whole note, plain bullets included.
- `#triage` is offered as you type `#`, and its chip is green.
- Press Enter at the end of a `#triage` heading and you get a plain bullet,
  not a checkbox.
- Mark done, the box and the other tag commands leave triage lines alone,
  since Space Command writes where each one went. A line with its own
  `#todo` is still a task. In `PLAN.md`, `TODO.md` and the other task
  files, `#triage` isn't read.

## [1.4.2] - 2026-10-28

### Fixed

- In `PLAN.md`, `TODO.md`, `BUGS.md`, `TESTING.md` and Space Command's
  other task files, which count every box as an item, **Mark done** works
  on an untagged checkbox: it ticks the box and adds no tag. A tag command
  on a selection there takes the untagged boxes too.

## [1.4.1] - 2026-10-28

### Changed

- Nothing changes in use. The tag rules now come from code shared with
  Space Command's other editor plugins, so they read and write tags the
  same way.

## [1.4.0] - 2026-10-26

### Added

- Tags on a heading or a whole note now count, as in Space Command
  0.116.1. `#p0`–`#p4` and `#snooze` on a heading cover the items in its
  section, and on the note's `#` title or a line of only tags, the whole
  note. Sort and the `2/5` progress count them, and an item's own tag
  still wins.
- A line of only `#todo`, `#idea` or `#principle`, or the same tag on
  the note's `#` title, makes each checkbox line in the note, and each line
  starting `TODO`, an item. Tag commands
  on a selection take them, Move TODO to another file adds the tag so
  they stay items, and any heading with checkboxes in such a note sorts.
- **Mark done** on a `TODO` line with no box strikes it through.

### Changed

- A kind tag on the note's `#` title, like `# Groceries #todo`, now
  covers the whole note rather than opening a list under the title.
  Plain bullets under it are no longer items, and the title itself isn't
  one. A later `#` heading, or a `##` or deeper one, still works as a
  tagged heading.

## [1.3.0] - 2026-10-25

### Changed

- Toggle focus on a tagged heading, like `### Release #todo`, now adds
  or removes `#focus` on the heading itself, so the whole section is the
  focus, as with Space Command's Focus Section. Items you finish under it
  drop out of the focus, with no `#focus` left behind on done lines. It
  used to tag each item under the heading. Existing `#focus` tags on
  items stay as they are.
- Toggle focus on a note's `#` title heading makes the whole note the
  focus, as Space Command now reads it.

## [1.2.0] - 2026-10-25

### Added

- Site links in a Hugo vault. A link by site path, like
  `[a post](/blog/2025/a-post/)`, now opens the page Hugo builds at that
  path, even when the page is a bundle's `index.md` or has its own `slug`,
  `url` or `aliases`. A path to a file under `static/` opens that file.
  Hover preview, backlinks and the graph follow the same links.
- Clicking a site path that has no page shows a notice instead of making
  an empty note at the vault's root. Turn both off with "Resolve site
  links".

## [1.1.3] - 2026-10-22

### Changed

- Wikilinks and embeds (`[[…]]`, `![[…]]`) are skipped whole, as in Space
  Command (its question 26), so a same-note heading link like
  `[[#Setup]]` isn't read as a tag.

## [1.1.2] - 2026-10-22

### Changed

- A tag now starts right after `(` or `[` too, as in Space Command (its
  question 25): "(#todo find link)" and "[#todo GAP: …]" in prose are
  tasks, and "(#p1)" is a priority, so tag commands and checkbox sync see
  them. `(#123)` still isn't a tag. Typing `#` after `(` or `[` offers tags,
  but not after `[[`, where Obsidian's heading links start.
- Tags and `@handle`s in a link's target or an image (`[x](#setup)`,
  `![alt #todo](a.png)`) are skipped, as Space Command skips them. A link's
  text still counts.

## [1.1.1] - 2026-10-20

### Fixed

- Links to the retired `space-command-obsidian` repo now go to
  [space-command.ca/help/obsidian](https://space-command.ca/help/obsidian/):
  Settings' About link (now **Help**), the help note's last link (in help
  notes made from now on; an existing note is never rewritten), and the
  manifest's author link.

## [1.1.0] - 2026-10-20

### Added

- Header sort in Space Command's well-known task files: `PLAN.md`,
  `TODO.md`, `TODOS.md`, `BUGS.md`, `ISSUES.md`, `TESTING.md` and
  `TESTS.md`, by name in any folder, ignoring case. Any heading with a
  checkbox under it gets the sort button, and **Sort block at cursor**
  works there too, since Space Command reads those boxes without tags
  (`TaskFormat.swift`). `IDEAS.md` sorts at the cursor only, as an
  `#idea` heading does.

## [1.0.0] - 2026-10-20

Built on a `space-command` branch, phase by phase; see PLAN.md. Its test
builds carried their own 0.x numbers (Phase 1 is 0.56.0,
Phase 2 is 0.57.0, Phase 3 is 0.57.1, Phase 4 is 0.58.0, Phase 5 is 0.59.0, Phase 6 is 0.60.0, the rename is 1.0.0; 0.59.1 and 0.59.2 are fixes).

### Removed

- The sidebar and everything in it: the TODOs, Ideas, Projects and Posts
  tabs, the tag cloud, Focus Mode, Stats and the About modal, the
  right-click item menu, and the ribbon icon. Commands removed with it:
  Toggle TODO Sidebar, Refresh TODOs, Toggle Projects Tab.
- The vault scanner and its background writes. Nothing rewrites a note on
  change any more: no auto-added `#todone @date`, `#moved` stamps, or
  `#todo` cleanup, and no file-name project tags. Space Command does the
  finding and tracking.
- Projects: the repo scan, project-note sync, PLAN.md summaries, repo-file
  mutations, and the Send selection to project and Sync Projects
  commands. All Node `fs`/`child_process` use goes with it.
- Hugo Posts and New post. Title-based wiki links stay, and now find the
  vault-root Hugo config through the vault adapter instead of Node `fs`.
- The Export scan snapshot command.
- Copy as Slack and Copy as Notion (commands, hotkeys and editor menu
  items). Slack lives on as Space Command's Clipboard transform.
- Settings: Show sidebar by default, Make links clickable, Completion date
  format, Active TODOs limit, Default projects folder, Exclude folders
  from auto-tagging, Priority tags, every Projects and Posts setting,
  Focus Mode's queue limit and persistence, and Default assignee. Dropped
  keys fall out of `data.json` on the next save.
- The background auto-add of unknown `@mentions` to the team note. It's
  written only when you ask (see Added).
- About 2,200 lines of sidebar CSS.

### Changed

- Renamed to ␣⌘ Space Command for Obsidian. The plugin id is now
  `space-command` (was `warped-todo`), so Obsidian treats it as a new plugin
  and settings start fresh. The repo was renamed `space-command-obsidian`
  (since folded into Space Command's repo as `obsidian/`), and CSS
  classes use the `space-command-` prefix.
- `./install.sh` removes the old `warped-todo` folder from each vault and
  switches its entry in `community-plugins.json` to `space-command`.
- The help note is now `Space Command Help.md`, rewritten for writing tasks
  for Space Command instead of the old sidebar.
- Checkbox ↔ tag sync is now a CodeMirror transaction filter, following
  Space Command's write rules (`src/tags.ts`). The tag change rides on
  the toggle in one transaction, so a single undo reverts both. Aliases
  keep their form (`#todos` ↔ `#todones`). No date stamp is written; a
  legacy `@date` directly after `#todone` is dropped on reopen. A box
  under a tagged heading toggles only, struck lines are left alone, and
  idea/principle lines write nothing. Only single-line edits trigger it,
  so opening a file or an external write never does.
- Header sort works from the editor alone (no vault scan). It applies as
  one transaction and orders open before done, then `#focus`,
  `#p0`–`#p4`, unprioritized and snoozed. It sorts each run of list items
  on its own, with sub-items kept under their parent. It no longer
  reverses on a second press.
- Move TODO to another file cuts the line, with its indented sub-items,
  or a tagged heading's whole block, and appends it to the chosen file.
  Nothing is left behind (no `#moved @date`). A child leaving a tagged
  heading gains the heading's kind tag (`#todo`, `#todone`, `#idea` or
  `#principle`). It also works on idea and principle lines.
- Sections follow Space Command's rule: a heading at any level carrying
  an open kind tag starts one, a done heading doesn't, and the next
  heading of any level ends it (`src/blocks.ts`).
- Tags are read Space Command's way (`src/tags.ts`, mirroring its
  `TagExtractor`): a `#` at the start of a line or after a space, so
  `a#b` and URL fragments aren't tags; `#123` is an issue number, not a
  tag; nested tags like `#area/sub` read whole; and tags in code spans
  of any backtick count are skipped. `#principles` reads as a principle.
- A line tagged both `#todo` and `#idea` reads as an idea, as in Space
  Command (idea over principle over task), so Mark done strikes it
  through rather than renaming `#todo`.
- Completion renames every `#todo` on the line and keeps the tag's case
  (`#TODO` → `#TODONE`).
- `src/tags.ts` now holds the full vocabulary and every write rule the
  editor commands will use: Let Go for ideas and principles (a box is
  checked; a line without one is struck through, tags left outside),
  reopen (unchecks, renames back, unstrikes), set priority, focus,
  snooze (always `#snooze`; unsnooze removes `#future` and `#snoozed`
  too), make task from idea, and convert line to task. New tags go
  before trailing whitespace, so a hard break stays one.
- The header auto-checklist also triggers on `#ideation` headings, and
  ignores tags in code spans.
- The help note no longer says completion writes a date.
- The help note is created only when you ask, from Settings › Help ›
  Create help note (Open help note once it exists). Nothing is created
  or opened on install, and the "help note seen" setting is gone.

### Added

- `npm run package` (`scripts/package.sh`): builds, tests and writes the
  release zip, `dist/space-command-obsidian-<version>.zip`, with a
  `space-command/` folder to drop into a vault's plugins folder, and its
  SHA-256.
- **Sort block at cursor** command, beside the header sort button.
- **Update team note** command: appends the `@handle`s used on the
  vault's task lines that the team note doesn't list yet.
- **Add @handle to team** in the `@` suggest list, offered when the typed
  handle isn't in the team note.
- The `@` suggest list also offers handles seen on the vault's task lines,
  after the team note's own, gathered on the first `@` of the session.
  Mentions follow Space Command's rule: an `@` at line start, after a
  space or after `(`, so emails and `@2026-10-17` aren't handles.
- **Tag commands**, in the command palette and the editor's right-click
  menu, each following Space Command's write rules: Mark done / reopen
  (Let Go for ideas and principles), Toggle focus, Toggle snooze, Set
  priority P0–P4 (a Priority submenu in the right-click menu), Remove
  priority, Convert to tasks, Make task from idea, and Tidy tags. They
  act on the cursor's line, on every item in a selection, or on a
  tagged heading's children when the cursor is on the heading (except
  Mark done, which refuses there and points at Complete all under
  heading). Each run
  is one edit, so one undo. A toggle over several lines goes one way
  for all: on when any line is off.
- **Tidy tags** reorders the trailing run of tags and `@handle`s (kind,
  priority, focus/snooze, project tags, handles) and drops repeats.
  Tags inside the sentence or in code spans stay put; nothing is renamed.
- **Convert to tasks** takes a line or a selected list: `- [ ] … #todo`,
  or plain `- [ ]` under a tagged heading. Lines that are already items
  are left alone.
- **Complete all under heading** completes each open task under the
  tagged heading at the cursor, in one edit. The heading line, ideas,
  principles and done items are left alone.
- **Tag suggest on `#`**: Space Command's tags first, each with a hint
  ("priority", "snooze", "focus"), then the vault's other tags by use.
  It takes over from Obsidian's own tag suggest.
- **Progress on headings**: a read-only "3/7" beside a tagged heading in
  Live Preview, counting its task items the way Space Command does
  (ideas and snoozed items left out; checked, `#todone` or struck is
  done). Items under a heading follow Space Command's rule: checkbox
  items at any depth, plain bullets at the outer level only.
- **Tag colours** from Space Command's palette in Live Preview and
  Reading view: `#p0` Terracotta, `#p1` Clay, `#p2` Amber, `#p3` Dim,
  `#p4` Faint, ideas Sage, snooze on a dashed chip, other tags Dim, and
  tags on checked lines Faint.
- **Open in Space Command**: a command and editor menu item (and an
  optional ribbon icon) that open `spacecommand://reveal` for the note,
  with the cursor's line, its item text and its section heading. A
  setting hides it when Space Command isn't installed.
- **Open at a line from Space Command**: `obsidian://space-command` with
  `vault`, `path` (vault-relative or absolute), a 1-based `line`, and
  optionally `text` and `heading`. It opens the note (reusing a tab that
  shows it), lands on the item and flashes the line. When the item has
  moved, it finds the line whose text matches nearest the given line,
  the heading breaking ties, normalising text the way Space Command's
  anchors do (no list marker, box, tags, date stamps or `~~`).
