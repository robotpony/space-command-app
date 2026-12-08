# Architecture

How the MCP server is built: the engine process it talks to, how items are named, what's logged, and the order of the build. Part of the [MCP server's design](README.md). The app-wide record is `docs/architecture.md` › One engine process, kept by the commander.

## Decided

- **Swift, on the engine.** One source of truth for the tag rules.
- **One engine process.** The engine (today's `SpaceCommandCore` and `SpaceCommandIndex`) runs as its own background process. It scans, watches, and does every write, with the undo journal and the write log. The app becomes a window onto it, and each session's MCP copy (Claude Code starts one per session) is a thin relay to it. Built in two steps: first the engine as its own process serving reads, then writes once that holds up.
- **App-held state moves into the engine.** Settings and app-kept focus, the write log, the licence check and the list of granted folders, stored where the engine owns them. There's no compatibility to keep yet.
- **Item handles.** A compound key of path, line and a short hash of the line's text. The hash is the item's identity and the line is a hint (the user, 2026-12-07). If the line moved but its text matches exactly one line in the file, the write goes to that line; if it matches none or several, the write is refused, never guessed. Every write returns the handles it changed, so a session never reads again just to learn where its own edit landed.
- **A lasting log of completions (the user, 2026-12-07).** The engine keeps a record of every item finished, with when and by whom (the panel, or which session), outside the disposable index and past the write log's week and any squash. Recap reads it, so "this month" works. The demo world seeds a few weeks of it ([`server.md`](server.md) › Documentation).
- **Undo is per context.** The panel's ⌘Z undoes the panel's writes. An MCP undo may never be useful, so none is planned. Every MCP write is still logged, with the session that made it.
- **Built on main, behind a switch (the user, 2026-12-07).** The engine is first split out of the app into its own package target, running in-process, with nothing a user would notice; that lands on main in small commits. The separate engine process then goes on main behind a launch switch, with the app running the engine in-process by default until the process holds up. No long-lived branch: every session shares this checkout, and a branch would fall behind a codebase that changes daily. The switch is a Debug flag, not a user setting.

## Proposed

- **The engine's shape.** A launch agent registered with `SMAppService`, reached over XPC. It shows in System Settings › Login Items, where the user can switch it off ([`ui.md`](ui.md) › Settings).
- **How the relay ships.** The relay binary lives in the app bundle and the plugin points at it, so the plugin zip carries no binary to sign and the relay always matches the engine's version.
- **Who may talk to the engine.** Its local connection refuses any caller it doesn't trust.
- **With writes off.** The write tools aren't registered at all, which also saves their schema's context.
- **What "file writes" covers.** Posting questions writes nothing to a file, so it comes in the reads step. Send to agent and review requests write; they wait for the writes step.
- **How it's tested.** A scripted MCP run against the relay on the demo world, beside `swift test` on the engine.

## Open

- **The engine process's shape.** How it starts and stays alive, and what happens when it's not running. The proposal above is the starting point.
- **How the app knows running sessions.** `hooks.jsonl` has each session's id and folder but not its name, and nothing says when a session ends. Send to Agent and the connected-sessions list both need it.
- **Recap before the log began.** Whether a recap also reads git history for what was finished before the completions log existed.

## Build plan (proposed, 2026-12-07)

From a review of the spec (the user, 2026-12-07). Phases 2 and 3 land on main, the process behind a launch switch (Decided › Built on main).

1. **Finish the spec** (MCP session, then the commander). The tool set, the open items that block a build, and the engine's shape.
2. **Split out the engine** (coder, nothing a user would notice). A new `SpaceCommandEngine` package target, running in the app's process. Into it go what the engine needs that lives in the app today: writes, squash and the write log (`App/Sources/Library.swift`, `WriteLog.swift`), app-kept focus and prompts (`UserDefaults` in `Tasks.swift`), settings (`Preferences.swift`, and `UserDefaults` across the app), the question log, answer drops and focus file (`QuestionLog.swift`, `AnswerDrops.swift`, `FocusFileWriter.swift`), the licence check (`Licensing.swift`), and Posts' squashed drafts. Plus the read queries "what's next" and "find" need, and the completions log. One API that the app and the relay both call, tested with `swift test`, then a full hand-test pass.
3. **The engine process, reads and questions.** The app becomes a client behind the switch. The relay serves the instructions, the prompts, the read tools and posting questions.
4. **File writes.** Tick and reopen, add an item, squash and move, pass or fail a test, priority and focus. The writes setting, and each write logged with the session that made it.
5. **The agent loop.** Send to agent, review requests and `` `#review` `` across Core and the shared integrations; the Stop hook and `sc answers` adapted or retired.
6. **Recap and presentation.** Recap on the completions log, the help's recipes and the site page.
