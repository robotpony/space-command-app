# Plan

The work queue for ␣⌘ Space Command for VS Code. Design: `docs/design/vscode-command.md`.

## Phase 1 · Start

- [x] Scaffold: package.json, esbuild, vitest, CLAUDE.md, README, CHANGELOG, this plan (0.1.0)
- [ ] Shared rules: import the pure modules from `integrations/shared/` once the obsidian helper has moved them

## Phase 2 · Tag commands

- [ ] Mark done and Reopen, Focus, Snooze, P0–P4, Remove priority, Make task from idea, in the palette and the editor's menu
- [ ] Each acts on the cursor line, a selection, or a tagged heading's lines, as one undo step

## Phase 3 · The way back

- [ ] Open in Space Command at the cursor's line (`spacecommand://reveal`)

## Phase 4 · Suggestions

- [ ] `#` completions: Space Command's vocabulary with hints, then the open file's tags
- [ ] `@` completions: dates, `@me`, and handles in the open file

## Phase 5 · Headings

- [ ] Progress (done of total) over a tagged heading
- [ ] Sort and Complete all over a tagged heading

## Phase 6 · Moving and adding

- [ ] Quick Add TODO
- [ ] Move TODO to another file in the workspace, as one undo step across both files

## Open

- [ ] Box and tag sync when you tick a box by hand: needs a design call through the commander, since VS Code has no way to join the two edits before they land
- [ ] Where it ships, its publisher and id, and its first public version: Bruce, through the commander
