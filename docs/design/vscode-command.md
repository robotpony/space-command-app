# vscode-command

␣⌘ Space Command for VS Code: an optional extension for writing tasks in VS Code (and Cursor and VSCodium), approximating Space Command for Obsidian ([`obsidian-command.md`](obsidian-command.md)). Space Command does the finding, tracking and writing back, so the extension doesn't scan or show a sidebar. Its code goes in `integrations/vscode/`, built by its own session, as `obsidian/` is; `integrations/README.md` holds the rules every integration keeps.

This file has the decisions so far, oldest first. The session that builds it records its design here, through the commander.

## Decisions (2026-10-28)

- **Why (the user, 2026-10-28, `mocks/settings-integrations.html`).** "VScode may be something we can integrate too, approximating the Obsidian plugin." Agreed, and started the same day with its own session, ahead of the 1.0 the mock had suggested.
- **Mostly reuse.** The plugin's rules live in string-in, string-out modules with no Obsidian or CodeMirror types (`obsidian/src/tags.ts`, `blocks.ts`, `blockOps.ts`, `lineOps.ts`, `landing.ts`, `mentions.ts`), with their tests. The extension wraps the same logic in VS Code's API. How the two share it (one copy both import, or a copy each kept in step) is the first thing to settle; Space Command's rules win either way (`CLAUDE.md` › Tag system).
- **What carries over:** the tag commands (mark done and reopen, focus, snooze, P0–P4, remove priority, idea to task), Quick Add, `#` and `@` suggestions as completions, heading progress and Sort as CodeLens over a tagged heading, Complete all under heading, Move TODO to another file, and Open in Space Command (`spacecommand://reveal?path=…&line=…&text=…`, built for the plugin in 0.72.0).
- **Free already:** Space Command opens a file at its line in VS Code (Settings › Open In), so the way back needs nothing new.
- **Left out:** Obsidian-only features: title and site links (wikilinks), tab lock, the team note, the help note.
- **The same shape as the plugin:** no index (a command reads the open document when it runs), no background writes (every write answers an editor action, through a `WorkspaceEdit` so undo works), nothing written outside the workspace.
- **Where it ships:** the VS Code Marketplace, plus Open VSX for Cursor and VSCodium, or a `.vsix` download from space-command.ca as the Obsidian zip is. To decide with the user.
- **In Space Command:** its row joins Settings › Integrations once it exists ("Space Command for VS Code", where it's on, Get Extension…), as the Obsidian plugin's row does. The pane lists only what's built.
