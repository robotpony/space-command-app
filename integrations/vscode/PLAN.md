# Plan

The work queue for ␣⌘ Space Command for VS Code. Design: `docs/design/vscode-command.md`.

## Phase 1 · Start

- [x] Scaffold: package.json, esbuild, vitest, CLAUDE.md, README, CHANGELOG, this plan (0.1.0)
- [x] Local install: `scripts/install.sh` packages a .vsix and installs it into each editor found (0.1.0)
- [x] Shared rules: imported from `integrations/shared/` (0.2.0)

## Phase 2 · Tag commands

- [x] Mark Done or Reopen, Toggle Focus, Toggle Snooze, P0–P4, Remove Priority, Convert to Tasks, Make Task from Idea, Tidy Tags, in the palette and the editor's menu (0.2.0)
- [x] Each acts on the cursor line, a selection, or a tagged heading's lines, as one undo step (0.2.0)
- [x] Complete All Under Heading (0.2.0)

## Phase 3 · The way back

- [x] Open in Space Command at the cursor's line (`spacecommand://reveal`, 0.2.0)

## Phase 3b · Interactions (Bruce, 2026-10-28, options 41–50)

- [x] 41 · Quick actions (⌘.) on a task, idea or tagged heading: Mark Done or Reopen, Focus, Snooze, P0–P4, Remove Priority, Make Task from Idea (0.3.0)
- [x] 44 · Keys: ⌘↩ Mark Done or Reopen and ⌥⌘F Focus, bound on item and tagged-heading lines only; Snooze and the priorities unbound (Bruce, 2026-10-28, 7–9) (0.4.0)
- [x] 43 · Clickable boxes: a mouse click that lands inside `[ ]` ticks it, with its tag write; a hand pointer over the box; the Click Boxes setting turns it off (0.5.0)
- [x] 45 · Tag chips in Space Command's colours (`TagChip.colours`), done lines dimmed and struck, focus and `#p0` in the gutter, the Tag Colours setting (0.6.0)
- [x] 46 · Heading progress, "3 of 5" over a tagged heading (0.4.0)
- [x] 50 · Markdown preview: chips, done items, and boxes that tick through a `vscode://space-command.space-command/tick` link (0.7.0)
- Later: 48 · the focus in the status bar, once the app and the extension can talk (a proposal to the commander first)
- Not doing: 42 hover menu, 47 Problems list, 49 a sidebar task list (Space Command is the hub)

## Phase 4 · Suggestions

- [x] `#` completions: Space Command's vocabulary with hints, then the open file's tags (0.8.0)
- [x] `@` completions: dates (the Date Format setting), `@me`, and handles on the open file's task lines (0.8.0)

## Phase 5 · Headings

- [x] Progress (done of total) over a tagged heading (0.4.0)
- [x] Sort and Complete All as CodeLens over a tagged heading, and Sort Block at Cursor (0.4.0)

## Phase 6 · Moving and adding

- [x] Quick Add TODO, unbound (0.9.0)
- [x] Move TODO to Another File… in the workspace, one edit across both files, the target saved unless it had unsaved changes; the last ten targets first (0.9.0)

## Open

- [ ] Box and tag sync when you type `x` into a box: clicking does it (0.5.0); typing still needs a design call through the commander, since VS Code has no way to join the two edits before they land
- [ ] Where it ships: Bruce tests locally first (2026-10-28); publisher `space-command`, id `space-command.space-command`, VS Code 1.90 and later, decided
