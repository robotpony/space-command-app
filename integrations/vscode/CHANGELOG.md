# Changelog

## 0.12.0 (2026-12-12)

### Added

- Snooze Until…, in the command palette and the ⌘. quick actions: Tomorrow, In a Week, In a Month, Pick a Date… or No Date, as in Space Command's Snooze menu. It writes `#snooze/2026-12-20` (or `#snooze` for No Date), replacing a snooze tag already on the line. The same day again says "Already snoozed until 2026-12-20."

### Changed

- Toggle Snooze snoozes until tomorrow, writing `#snooze/<tomorrow>`, as Space Command's S does. Turning it off works only while the line is still snoozed: once its day has come, it says "It isn't snoozed." and the dated tag stays as the record.
- A line under a snoozed heading, or in a snoozed file, says "Its heading is snoozed." when you snooze or unsnooze it; change the heading's tag instead.
- A dated snooze is drawn as a dashed snooze chip until its day comes, then as an ordinary tag. The chips and heading progress are drawn again when the day turns.

## 0.11.2 (2026-12-10)

### Fixed

- A box inside a code block is code, not a task: clicking it does nothing (and the hand pointer no longer shows over it), and typing `x` into it leaves its `#todo` alone.
- A dated snooze, such as `#snooze/2026-12-20`, reads as a snooze until the start of that day, as in Space Command 0.171.0. Once the day comes, the item sorts and counts as awake, Toggle Snooze snoozes it again with a plain `#snooze`, and the dated tag otherwise stays as a record.

## 0.11.1 (2026-10-29)

### Fixed

- A line sorted into a plan whose phases have no numbers, ending like `→ Beta requests`, is dimmed too, as Space Command now writes it.
- In a note marked `#triage` as a whole, only the outer bullets are lines to sort; bullets nested under them are notes, as in Space Command. Boxes still count at any depth.

## 0.11.0 (2026-10-29)

### Added

- `#triage` marks lines to sort in Space Command: Plan, Later or Drop. Put it on a heading for the lines under it, or on a line of its own at the top for the whole file. Typing `#` suggests it, and it shows in green.
- Lines you've sorted in Space Command (ending `→ Phase 25` or `→ Future`, or struck through) are dimmed, as done tasks are.
- `#fail`, which marks a failed test in a test file, shows in red.

### Changed

- Mark Done, Reopen, Focus, Snooze and the priorities leave lines to sort alone, as Space Command does. A `#todo` line under a `#triage` heading is still a task.

## 0.10.0 (2026-10-28)

### Added

- Typing `x` into a task's box changes `#todo` to `#todone`, and clearing it changes it back, as clicking the box does. One undo puts back both your typing and the tag.

## 0.9.0 (2026-10-28)

### Added

- Quick Add TODO: on a blank line it starts a new task, and on a line with text it adds `#todo` to the end. It has no key; set one in Keyboard Shortcuts if you like.
- Move TODO to Another File…, in the command palette and the right-click menu: the task, idea or tagged heading you're on, with its sub-items or its whole section, goes to the end of a Markdown file you pick. The files you moved to most recently come first. A task leaving a tagged heading takes the heading's tag with it.

## 0.8.0 (2026-10-28)

### Added

- Suggestions as you type `#`: Space Command's tags first, each with a hint (`#todo` task, `#p1` priority, `#snooze` snooze), then the tags already in the file, most used first.
- Suggestions as you type `@`: `@today`, `@date`, `@tomorrow` and `@yesterday` write the date, then `@me`, then the names on the file's tasks.
- Space Command › Date Format in Settings picks how the date is written, as in the Obsidian plugin.

## 0.7.0 (2026-10-28)

### Added

- The Markdown preview shows tags in Space Command's colours, dims and strikes done tasks, and draws real boxes. Click a box to tick it: the file changes as it would in the editor, and one undo there puts it back. Space Command › Tag Colours turns this off too.

## 0.6.0 (2026-10-28)

### Added

- Tags in Space Command's colours: `#p0` in Terracotta, `#p1` in Clay, `#p2` in Amber, ideas in Sage, a dashed outline for `#snooze`, and every other tag in Dim, each on a soft chip, in light and dark.
- Done tasks are dimmed and struck through, with their tags faded.
- A mark beside the line number for a task in focus (a Leaf ring) or at `#p0` (a Terracotta dot).
- To turn all of it off, clear Space Command › Tag Colours in Settings.

## 0.5.0 (2026-10-28)

### Added

- Click a box to tick it, as in Obsidian. On a task, `#todo` becomes `#todone` with it, and one undo puts both back. The pointer turns to a hand over a box. To turn it off, clear Space Command › Click Boxes in Settings.

## 0.4.1 (2026-10-28)

### Fixed

- In TODO.md, PLAN.md, BUGS.md and other task files, a box with no tag is a task, as Space Command reads it: Mark Done, ⌘↩, ⌘. and selections now work on it. Marking it done ticks the box and adds no tag.

## 0.4.0 (2026-10-28)

### Added

- Heading progress: over a tagged heading, how many of its tasks are done ("3 of 5"), with Sort and Complete All beside it. In TODO.md, PLAN.md and other task files, every heading with boxes under it gets them too.
- Sort Block at Cursor, in the command palette and the right-click menu: open tasks first, then by priority.
- Keys on a task or tagged heading: ⌘↩ marks it done or reopens it, and ⌥⌘F toggles its focus. Everywhere else, the keys do what they always did.

## 0.3.0 (2026-10-28)

### Added

- Quick actions on a task: put the cursor on a task, idea or tagged heading and press ⌘. (or click the lightbulb) for Mark Done or Reopen, Focus, Snooze, a priority, or Make Task from Idea. Only what would change the line is offered, and ⌥⌘. marks it done straight away.

## 0.2.0 (2026-10-28)

### Added

- Tag commands, in the command palette under Space Command and in the editor's right-click menu: Mark Done or Reopen, Toggle Focus, Toggle Snooze, Priority (P0 to P4, or Remove Priority), Convert to Tasks, Make Task from Idea, and Tidy Tags. Each works on the line you're on, on every task in a selection, or on the tasks under a tagged heading, and one undo puts it all back.
- Complete All Under Heading ticks every open task under the tagged heading you're in.
- Open in Space Command shows the line you're on in Space Command.

## 0.1.0 (2026-10-28)

### Added

- The extension's start: it loads with your first Markdown file, and Space Command: Show Version says which version you have. The writing commands come next.
