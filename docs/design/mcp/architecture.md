# Architecture

How the MCP server is built: the engine process it talks to, how items are named, what's logged, and the order of the build. Part of the [MCP server's design](README.md). The app-wide record is `docs/architecture.md` › One engine process, kept by the commander.

## Decided

- **Swift, on the engine.** One source of truth for the tag rules.
- **One engine process.** The engine (today's `SpaceCommandCore` and `SpaceCommandIndex`) runs as its own background process. It scans, watches, and does every write, with the undo journal and the write log. The app becomes a window onto it, and each session's MCP copy (Claude Code starts one per session) is a thin relay to it. Built in two steps: first the engine as its own process serving reads, then writes once that holds up.
- **App-held state moves into the engine.** Settings and app-kept focus, the write log and the list of granted folders, stored where the engine owns them. There's no compatibility to keep yet.
- **Item handles: Core's `Anchor` (the user, 2026-12-12, question 210).** A handle is the item's `Anchor` (its path, normalized text, the heading above it and a hash of its neighbouring lines), serialized as one opaque string, with the line as a hint. This replaces the path, line and text hash decided on 2026-12-07; the rule stays the same, and Core's `Locator` already keeps it: a write finds the line wherever it moved, and is refused, never guessed, when it finds none or several. Every write returns the handles it changed, so a session never reads again just to learn where its own edit landed.
- **Section and phase handles (the user, 2026-12-12, question 211).** A heading gets a handle the same way, so a session can read, squash or move a section or phase without listing its items.
- **A lasting log of completions (the user, 2026-12-07).** The engine keeps a record of every item finished, with when and by whom (the panel, or which session), outside the disposable index and past the write log's week and any squash. Recap reads it, so "this month" works. The demo world seeds a few weeks of it ([`server.md`](server.md) › Documentation).
- **Undo is per context.** The panel's ⌘Z undoes the panel's writes. An MCP undo may never be useful, so none is planned. Every MCP write is still logged, with the session that made it.
- **Built on main, behind a switch (the user, 2026-12-07).** The engine is first split out of the app into its own package target, running in-process, with nothing a user would notice; that lands on main in small commits. The separate engine process then goes on main behind a launch switch, with the app running the engine in-process by default until the process holds up. No long-lived branch: every session shares this checkout, and a branch would fall behind a codebase that changes daily. The switch is a Debug flag, not a user setting.
- **The engine's shape (the user, 2026-12-12, question 228).** A launch agent registered with `SMAppService`, reached over XPC. It shows in System Settings › Login Items, where the user can switch it off ([`ui.md`](ui.md) › Settings).
- **How the relay ships (question 228).** The relay binary lives in the app bundle and the plugin points at it, so the plugin zip carries no binary to sign and the relay always matches the engine's version.
- **Running sessions (the user, 2026-12-12, question 229).** The sessions the app knows are the relays connected to the engine, each alive while connected, named from what the SessionStart hook passes. Send to Agent and Settings' connected-sessions list both read it.
- **Recap starts with the log (the user, 2026-12-12, question 226).** The engine doesn't read git history for work finished before the completions log began; a session that has git can read it itself, as the recap recipe says.

## Proposed

- **Who may talk to the engine.** Its local connection refuses any caller it doesn't trust.
- **With writes off.** The write tools aren't registered at all, which also saves their schema's context.
- **What "file writes" covers.** Posting questions writes nothing to a file, so it comes in the reads step. Send to agent and review requests write; they wait for the writes step.
- **How it's tested.** A scripted MCP run against the relay on the demo world, beside `swift test` on the engine.

## Open

- **What happens when the engine isn't running.** How the relay answers a session then, and how the app starts or waits for it.
- **Where a session's name comes from.** `hooks.jsonl` has each session's id and folder but not its name; the SessionStart hook has to pass one the relay can match (question 229). Claude Code documents no session id or name for an MCP server, so the match needs a spike ([`research.md`](research.md) › What Claude Code allows).
- **Which agent called.** Background agents share their session's connection, so the relay sees one caller for a commander and all its lanes ([`questions.md`](questions.md), question 1).
- **Folder access.** Whether a launch agent can read the folders the user granted the app, or macOS asks again. Not tested.
- **When the app is missing or has moved.** The plugin points at a binary in the app bundle; how it finds the app, and what a session sees when it can't.
- **The project plan.** Lanes, owners and claims (`../project-plan/format.md`) could add a lane filter to `find` and a claim to `update`. Nothing here depends on them until that format is decided.

## Build plan (proposed, 2026-12-07)

From a review of the spec (the user, 2026-12-07). Phases 2 and 3 land on main, the process behind a launch switch (Decided › Built on main).

1. **Finish the spec** (MCP session, then the commander). The tool set, the open items that block a build, and the engine's shape. Done 2026-12-12: the tool set approved, the engine's shape decided; what's still Open above can be settled during phases 2 and 3.
2. **Split out the engine** (coder, nothing a user would notice). A new `SpaceCommandEngine` package target, running in the app's process. Into it go what the engine needs that lives in the app today: writes, squash and the write log (`App/Sources/Library.swift`, `WriteLog.swift`), app-kept focus and prompts (`UserDefaults` in `Tasks.swift`), settings (`Preferences.swift`, and `UserDefaults` across the app), the question log, answer drops and focus file (`QuestionLog.swift`, `AnswerDrops.swift`, `FocusFileWriter.swift`), and Posts' squashed drafts. Plus the read queries "what's next" and "find" need, and the completions log. One API that the app and the relay both call, tested with `swift test`, then a full hand-test pass.
3. **The engine process, reads and questions.** The app becomes a client behind the switch. The relay serves the instructions, the prompts, the read tools and posting questions, and the copy-questions Stop hook starts skipping connected sessions (question 219).
4. **File writes.** Tick and reopen, add an item, squash and move, pass or fail a test, priority and focus. The writes setting, and each write logged with the session that made it.
5. **The agent loop.** Send to agent, review requests and `` `#review` `` across Core and the shared integrations; how a sent task reaches the agent's next prompt (through `sc answers`, or beside it) is settled here.
6. **Recap and presentation.** Recap on the completions log, the help's recipes and the site page.
