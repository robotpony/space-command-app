# CLAUDE.md

Guidance for Claude Code when working on ␣⌘ Space Command for VS Code, the extension in `integrations/vscode/` of the Space Command repo. Run the commands below from this folder. The root `CLAUDE.md` covers the Mac app and the sessions; `integrations/README.md` holds the rules every integration keeps; the design is `docs/design/vscode-command.md`, recorded by the commander.

## Build commands

```bash
npm install      # install dependencies
npm run dev      # watch mode (rebuilds dist/extension.js on change)
npm run build    # type check, then a production bundle into dist/
npm test         # vitest
npm run package  # build, test, and package dist/space-command-<version>.vsix (scripts/install.sh --package)
scripts/install.sh  # all that, then install the .vsix into each of code, cursor and codium found on the PATH
```

The bundle is `dist/extension.js`, built by esbuild with `vscode` left external. Bruce tests it locally with `scripts/install.sh` (it doesn't ship anywhere yet: no Marketplace or Open VSX). Installing changes his editors, so leave the install to him, and running an Extension Development Host shows a window: ask Bruce first (root `CLAUDE.md` › Coordinate before taking focus).

## Architecture

The extension helps you write Space Command's `#todo`, `#idea` and `#principle` lines, and switches to and from Space Command at a line. Space Command does the finding, tracking and writing back, so there's no index, no sidebar and no scanning.

- **Activation**: on the first Markdown file (`onLanguage:markdown`). Nothing runs on activation but registering commands and providers.
- **Rules**: the tag rules come from the pure modules Space Command for Obsidian already has (`tags.ts`, `levels.ts`, `taskFiles.ts`, `blocks.ts`, `blockOps.ts`, `lineOps.ts`, `landing.ts`, `mentions.ts`). They're moving to `integrations/shared/`, owned by the obsidian helper; until that's done, don't copy or edit them. This extension wraps them in VS Code's API and adds no tag rules of its own.
- **Writes**: every write answers a command, a click or a key, and goes through one `WorkspaceEdit`, so a single undo reverses it. Nothing is written outside the workspace.

### Source files (`src/`)

| File | Purpose |
|------|---------|
| `extension.ts` | `activate`: registers commands and providers. |
| `version.ts` | `VERSION`, kept in step with `package.json` (a test checks). |

## Conventions

- **Space Command's rules win.** A tag write that differs from Space Command's is a bug. Rule questions go to the space-command commander, never a local call.
- **Pure where possible.** Logic takes `string[]` lines and 0-based line numbers, with no `vscode` types, so tests feed it plain strings. Only the thin adapter files import `vscode`.
- **User-facing text** (command titles, messages, README): Canadian spelling, the serial comma, plain words, and no programmer words. Commands sit under the "Space Command" category.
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
