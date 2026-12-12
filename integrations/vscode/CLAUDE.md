# CLAUDE.md

Guidance for Claude Code when working on ␣⌘ Space Command for VS Code, the extension in `integrations/vscode/` of the Space Command repo. Run the commands below from this folder. The root `CLAUDE.md` covers the Mac app and the sessions; `integrations/README.md` holds the rules every integration keeps; the design is `docs/design/vscode-command.md`, recorded by the commander.

## Build commands

```bash
npm install      # install dependencies
npm run dev      # watch mode (rebuilds dist/extension.js on change)
npm run build    # type check, then a production bundle into dist/
npm test         # vitest
npm run vsix     # build, test, and package dist/space-command-<version>.vsix (scripts/install.sh --package)
npm run package  # the release zip, dist/space-command-vscode-<version>.zip and its .sha256 (scripts/package.sh)
scripts/install.sh  # all that, then install the .vsix into each of code, cursor and codium found on the PATH
```

`scripts/package.sh` makes the zip space-command.ca serves: a `space-command-vscode/` folder holding the `.vsix` and `INSTALL.txt` (from `scripts/INSTALL.txt`, its `{{VERSION}}` filled in), plus a `.sha256`. It refuses when `package.json`, `src/version.ts` and the top `CHANGELOG.md` entry differ, or when the extension's source or `integrations/shared/src` has uncommitted changes (`--allow-dirty` overrides), and prints the zip's path as its last line; `-o DIR` writes somewhere else. The commander uses it to publish, into `docs/help/downloads/`. Keep `scripts/INSTALL.txt`'s list of commands, and the README's Installing steps, in step with each release.

The bundle is `dist/extension.js`, built by esbuild with `vscode` left external. Bruce tests it locally with `scripts/install.sh` (it doesn't ship anywhere yet: no Marketplace or Open VSX). Installing changes his editors, so leave the install to him, and running an Extension Development Host shows a window: ask Bruce first (root `CLAUDE.md` › Coordinate before taking focus).

## Architecture

The extension helps you write Space Command's `#todo`, `#idea` and `#principle` lines, and switches to and from Space Command at a line. Space Command does the finding, tracking and writing back, so there's no index, no sidebar and no scanning.

- **Activation**: on the first Markdown file (`onLanguage:markdown`). Nothing runs on activation but registering commands and providers.
- **Settings**: under Space Command in VS Code's Settings: `spaceCommand.clickBoxes` and `spaceCommand.tagColours` (both on by default), and `spaceCommand.dateFormat` (the plugin's presets).
- **Rules**: the tag rules are `integrations/shared/src/` (`tags.ts`, `levels.ts`, `taskFiles.ts`, `blocks.ts`, `blockOps.ts`, `lineOps.ts`, `landing.ts`, `mentions.ts`), shared with Space Command for Obsidian and imported by relative path (`../../shared/src/lineOps`). The space-command obsidian helper owns that folder: message it before changing anything there, change it only with shared's tests and both integrations' tests passing, and bump this version when it changes (`integrations/shared/README.md`). This extension wraps the rules in VS Code's API and adds none of its own. `npm install` installs shared's dependencies too, and `npm test` runs both suites.
- **Writes**: every write answers a command, a click or a key, and goes through one `TextEditor.edit` (or one `WorkspaceEdit` across files), so a single undo reverses it. Lines are read with `lineAt`, so a CRLF file's endings are kept. Nothing is written outside the workspace.
- **Runs on the Mac's side** (`extensionKind: ui`), so in a remote window Open in Space Command still reaches the Mac's `open`.

### Source files (`src/`)

| File | Purpose |
|------|---------|
| `extension.ts` | `activate`: registers commands and providers. |
| `actions.ts` | The tag commands, pure: `ACTIONS` (id, title, rule) and `runAction`, matching the plugin's `TagCommands.ts`; Complete All Under Heading's edit; `quickActions`, the lightbulb's list for a line. |
| `edits.ts` | Pure: a block edit as a line-and-column range in the document's own line ending. |
| `editor.ts` | Small VS Code helpers: the document's lines, its `filePath` (passed to every rule, so task files' untagged boxes count), Markdown check, `notify`. |
| `TagCommands.ts` | Registers the tag commands and Complete All Under Heading, applying `actions.ts` as one edit. |
| `SnoozeUntil.ts` | Snooze Until…: a Quick Pick of Tomorrow, In a Week, In a Month, Pick a Date… (an input box, checked by shared's `pickedDay`) and No Date, then `snoozeUntilAction` in `actions.ts` as one edit. Also offered in the ⌘. list. |
| `DayTurn.ts` | `onDayTurn`: a timer at each local midnight, so the chips and heading progress are drawn again when a dated snooze wakes. |
| `QuickActions.ts` | The lightbulb (⌘.): a code action provider over `quickActions` in `actions.ts`, each a `WorkspaceEdit`. |
| `headings.ts` | Pure: which headings get progress, Sort and Complete All (the plugin's `HeaderSortExtension.ts` rules), and Sort's edit. |
| `HeadingLens.ts` | Progress, Sort and Complete All as CodeLens over those headings; Sort Block at Cursor. |
| `ItemContext.ts` | The `spaceCommand.onItem` context key, true on an item or tagged heading, read as the cursor moves (never writes), so ⌘↩ and ⌥⌘F are bound only there. |
| `boxes.ts` | Pure: a line's box span, whether a click's column is on it, the line after a click (the flip plus `syncCheckboxToggle`'s tag write), and `typedBoxSync`, the tag write after typing inside a box. |
| `BoxClicks.ts` | Click a box to tick it: a mouse selection change landing inside `[ ]` is the click, written as one edit; the hand pointer over boxes; the `spaceCommand.clickBoxes` setting. |
| `itemLooks.ts` | Pure: each tag's chip look by role (the app's `TagChip.colours`), done items' text spans, and the gutter's focus or `#p0` mark. |
| `palette.ts` | Space Command's palette, light and dark, from `App/Sources/Palette.swift` (the help pages' template and `media/preview.css` copy it too): change them together. |
| `Decorations.ts` | Draws `itemLooks.ts` as decorations, with gutter icons from `media/`; the `spaceCommand.tagColours` setting. |
| `previewPlugin.ts` | Pure markdown-it plugin for the preview: chips, done items, and each box as a tick link carrying the file, line and the line's anchor text. Styled by `media/preview.css`. |
| `PreviewTicks.ts` | `extendMarkdownIt` (returned from `activate`), and the URI handler for `vscode://space-command.space-command/tick`: ticks only a file already open in VS Code, on a line whose text still matches, as one edit. |
| `suggest.ts` | Pure: where `#` and `@` start a suggestion (Space Command's tag and mention rules), and what each suggests from the open file; the plugin's date formats without moment.js. |
| `Suggestions.ts` | The completion provider for `#` and `@` in Markdown. |
| `moves.ts` | Pure: Quick Add's line, Move's plan over shared's `cutForMove` and `appendMoved`, and the order files are offered in. |
| `MoveCommands.ts` | Quick Add TODO, and Move TODO to Another File…: a Quick Pick of the workspace's Markdown files (found when it runs), one `WorkspaceEdit` across both files, the target saved unless it already had unsaved changes; the last ten targets kept in `workspaceState`. |
| `TypedBoxes.ts` | Typing into a box: a one-line change inside `[ ]` in the active editor (not undo or redo) gets `typedBoxSync`'s tag write, applied with no undo stop before or after, so it joins the typing's undo step. |
| `AppSwitch.ts` | Open in Space Command: `spacecommand://reveal` with the line's anchor, sent through macOS's `open` (VS Code's `openExternal` re-encodes the query). |
| `version.ts` | `VERSION`, kept in step with `package.json` (a test checks). |

## Conventions

- **Space Command's rules win.** A tag write that differs from Space Command's is a bug. Rule questions go to the space-command commander, never a local call.
- **Pure where possible.** Logic takes `string[]` lines and 0-based line numbers, with no `vscode` types, so tests feed it plain strings. Only the thin adapter files import `vscode`.
- **User-facing text** (command titles, messages, README): Canadian spelling, the serial comma, plain words, and no programmer words. Commands sit under the "Space Command" category.
- **Commands and menus**: each tag command's id and title in `package.json` match `ACTIONS` (a test checks); they show only in Markdown files. A new command goes in both.
- **File names differ by more than case.** macOS's disk ignores case, so `looks.ts` and `Looks.ts` are one file, and writing one overwrites the other: name the pure module and its adapter apart (`itemLooks.ts` and `Decorations.ts`, `moves.ts` and `MoveCommands.ts`).
- **Tests** live in `src/__tests__/`, run by vitest. Hand tests go in `TESTING.md`.

## Versioning

`major.minor.patch`, pre-1.0 (`0.x.y`). Keep `package.json`'s version, `src/version.ts` and the top `CHANGELOG.md` entry in step.

- **patch**: fixes, tweaks to something that exists, refactors, docs.
- **minor**: a capability added or removed (a command, a setting, a provider).
- **major**: never without Bruce asking.

## Commits

- Commit and push to `main` when a task is done. Stage only files in `integrations/vscode/` (or a shared change agreed with the obsidian helper); never `git add -A`, `.` or `commit -a`.
- `git pull` before a task. Never reset, stash, rebase or force-push in this checkout.
- No Claude co-author trailer; the root hook refuses it.
- A change in `git status` you didn't make belongs to another session or to Bruce: leave it.
