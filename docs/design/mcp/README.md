# The MCP server

An MCP server that lets Claude Code sessions read and change what Space Command knows, and teaches them how its files work: `PLAN.md` › Phase 24. Part of the [design log](../README.md). Owned by the "space-command mcp" session. Split from the single `mcp.md` on 2026-12-07 (the user).

- [`brief.md`](brief.md): what it is, why, the product decisions, what's still open at that level, and what the MCP session delivers. Start here.
- [`use-cases.md`](use-cases.md): the use cases, ranked, each with the reads and writes it needs, and the user's own prompts behind them.
- [`research.md`](research.md): how sessions work with Space Command's files today, from Claude Code's transcripts, and the gaps they can't answer.
- [`requirements.md`](requirements.md): the requirements list, numbered, in MUST and SHOULD terms, each pointing to the decision behind it.
- [`architecture.md`](architecture.md): the engine process, handles, the completions log, undo, how the relay ships, testing, and the build plan.
- [`server.md`](server.md): what the server says to a session (instructions, tools, prompts), the recipes the help presents, and the documentation it needs.
- [`ui.md`](ui.md): what changes in the app: Send to Agent, the questions and review group, review requests, and Settings › Integrations › Claude Code. One file while it's this small; it splits by surface once mocks start.

Each file records its own decisions as they're made, and keeps its own Open list. The commander records them in `PLAN.md`, `docs/architecture.md` and [`../claude.md`](../claude.md).

## Lane

The MCP session writes this folder and its own research notes. It doesn't edit app code or other design logs, and `PLAN.md` only for its own tracking lines (`CLAUDE.md` › Sessions). Decisions go to the commander to record. Questions about tag rules go to the commander too; Space Command's rules win.
