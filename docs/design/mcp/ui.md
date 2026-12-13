# UI

What changes in the app for the MCP server. Part of the [MCP server's design](README.md). No mocks yet; each surface below gets one in `docs/design/mocks/` before it's built, and this file splits by surface when they do.

## Send to Agent

Decided (the user, 2026-12-07; use case 13):

- A task is right-clicked in the panel, then Send to Agent, then a session picked by name.
- The list offers only sessions running now: the task's own project first, other projects under a More item.
- While the agent has it, the task shows "with <agent>", kept by the app and never written to the file.
- When the agent reports it done, the task is ticked and listed as completed by that agent.
- "Completed by <agent>" is a label, shown in recap too, with no step to accept or reopen it in version 2 (the user, 2026-12-12, question 224).
- A task stuck "with <agent>" comes back through a Take Back action. Once the engine can tell a session has ended, the task is released on its own (question 225).

## Questions and review requests

Decided (the user, 2026-12-07; use cases 1 and 14):

- Review requests and an agent's questions are one group, shown under their project and at the top of Today.
- A review request's file or link opens only when the user clicks it.
- The user answers in place and sends the answers back, as Send to Session does.
- A request stays until it's marked complete, by the agent or by the user's tick. Its written form is in [`brief.md`](brief.md) › Review requests: the written form.
- A connected session's questions show only under their project and at the top of Today. The Clipboard tab keeps the questions the Stop hook copies from sessions that aren't connected (the user, 2026-12-12, question 220).
- The agent is named in a request's line as a hyphenated slug of its session name (`@space-command-commander`), a mention, never a tag. A project with no `TODO.md` gets one, with `## Review`, on its first request (questions 221–222).
- The answers to a review request reach the agent as an answer drop on its next prompt, as other answers do; the answers written under the request in the file are the lasting record (question 223).

## Settings

Decided 2026-12-07 (the user), unless marked proposed.

| Setting | Where | Notes |
|---|---|---|
| Sessions may write | Settings › Integrations › Claude Code, kept by the engine | So every session follows one value; this replaced "in the MCP's own config". Default open, from playtesting. Proposed: with writes off, the write tools aren't registered ([`architecture.md`](architecture.md)) |
| Engine and sessions | Settings › Integrations › Claude Code, beside the plugin's status | Shows whether the engine is running, and which sessions are connected (the list Send to Agent offers). When the engine is off, it points to System Settings › Login Items, where its launch agent is switched |
| Review file | A line per folder in `.spacecommand.toml`, `TODO.md` by default | No Settings UI until someone asks |

Left out on purpose: which folders sessions see (they see every granted folder), how long the completions log is kept (all of it; it's small), and per-session permissions. The engine's launch switch is a Debug flag, not a setting.

## Mocks needed

1. Send to Agent: the context menu with its session list and More, and a task shown "with <agent>" and "completed by <agent>".
2. The questions and review group, under a project and at the top of Today, with a review request open and answered.
3. Settings › Integrations › Claude Code with the writes switch, the engine's state and the connected sessions.
