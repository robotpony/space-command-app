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

## Phase 4 · Suggestions

- [ ] `#` completions: Space Command's vocabulary with hints, then the open file's tags
- [ ] `@` completions: dates, `@me`, and handles in the open file

## Phase 5 · Headings

- [ ] Progress (done of total) over a tagged heading
- [ ] Sort and Complete All as CodeLens over a tagged heading

## Phase 6 · Moving and adding

- [ ] Quick Add TODO
- [ ] Move TODO to another file in the workspace, as one undo step across both files

## Open

- [ ] Box and tag sync when you tick a box by hand: needs a design call through the commander, since VS Code has no way to join the two edits before they land
- [ ] Where it ships: Bruce tests locally first (2026-10-28); publisher `space-command`, id `space-command.space-command`, VS Code 1.90 and later, decided
