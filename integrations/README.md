# Integrations

Pieces of Space Command that you add to another app: you download one, it runs inside that app, and Space Command's Settings › Integrations says where it's on. Space Command itself does the finding, tracking and writing back; an integration helps you write tasks where you already are, and switches you to and from Space Command at a line.

| Folder | What | Status | Design |
|---|---|---|---|
| [`claude-code/`](claude-code/) | ␣⌘ Space Command for Claude Code, a plugin: the copy-questions Stop hook, the your-edits SessionStart hook (`sc writes`), answers sent from the app (`sc answers`) and `/space-command:agent-map` | 0.3.4 (the zip on the site is 0.3.3), a zip from space-command.ca (`docs/help/downloads/`), made by `claude-code/tools/package.sh`; or add this repo as a marketplace (`.claude-plugin/marketplace.json`) | [`claude.md`](../docs/design/claude.md) › The plugin |
| [`obsidian/`](obsidian/) | ␣⌘ Space Command for Obsidian, a plugin | 1.4.5 (the zip on the site is 1.4.4), shipped as a zip from space-command.ca | [`obsidian-command.md`](../docs/design/obsidian-command.md) |
| [`shared/`](shared/) | The tag rules both use: eight pure modules, `types.ts`, and their tests, with no Obsidian or VS Code imports | Moved from the plugin 2026-10-28 (1584ca4c); owned by the obsidian helper | [`shared/README.md`](shared/README.md) |
| [`vscode/`](vscode/) | ␣⌘ Space Command for VS Code (and Cursor, VSCodium), an extension | 0.11.2 (the zip on the site is 0.11.1), early testers from a zip on space-command.ca (`docs/help/downloads/`) | [`vscode-command.md`](../docs/design/vscode-command.md) |

## What every integration keeps to

- **One copy of the rules.** Both integrations import `shared/`. A change there needs both test suites passing and the other session told; a tag-rule change goes to the commander first.
- **Space Command's tag rules win.** Completing, reopening, priority, focus, snooze, and where a tag starts all follow the root `CLAUDE.md` › Tag system and the app's own code. Rule questions go to the commander.
- **No index.** A command reads the open document when it runs. Nothing scans on load or on change.
- **No background writes.** Every write answers an editor action (a click, a key, a command) and goes through the editor's own edit, so undo works.
- **Nothing outside the workspace or vault**, and no front matter.
- **The way back.** Open in Space Command sends `spacecommand://reveal?path=…&line=…&text=…`; Space Command opens the file at its line through Settings › Open In.
- **Its own session, folder, CLAUDE.md, tests, CHANGELOG and version.** Changes to the app go through the coder.

## Requests

Settings › Integrations › Request an Integration… opens a mail to support@space-command.ca. Requests are weighed in PLAN.md › Future.
