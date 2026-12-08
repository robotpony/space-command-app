# UI

What changes in the app for the MCP server. Part of the [MCP server's design](README.md). No mocks yet; each surface below gets one in `docs/design/mocks/` before it's built, and this file splits by surface when they do.

## Send to Agent

Decided (the user, 2026-12-07; use case 13):

- A task is right-clicked in the panel, then Send to Agent, then a session picked by name.
- The list offers only sessions running now: the task's own project first, other projects under a More item.
- While the agent has it, the task shows "with <agent>", kept by the app and never written to the file.
- When the agent reports it done, the task is ticked and listed as completed by that agent.

Open:

- Whether "completed by <agent>" is only a label, or a list to review, where the user accepts each one or reopens it.
- A task stuck "with <agent>": if the agent's session ends, or its tick is refused, the task needs a way back, a timeout, a Take Back action, or both.

## Questions and review requests

Decided (the user, 2026-12-07; use cases 1 and 14):

- Review requests and an agent's questions are one group, shown under their project and at the top of Today.
- A review request's file or link opens only when the user clicks it.
- The user answers in place and sends the answers back, as Send to Session does.
- A request stays until it's marked complete, by the agent or by the user's tick. Its written form is in [`brief.md`](brief.md) › Review requests: the written form.

Open:

- Where a session's questions show: the Answer recipe ([`server.md`](server.md) › Recipes) puts them in the Clipboard tab, while the decision above groups them under their project and at the top of Today. One place, or both.
- `@agent` in a request's line: session names have spaces ("space-command commander"), so it needs another form, and its place in the tag rules.
- What happens in a project with no `TODO.md`.
- How the agent gets the answers written under its request: reading the file again, or an answer drop.

## Settings

Decided 2026-12-07 (the user), unless marked proposed.

| Setting | Where | Notes |
|---|---|---|
| Sessions may write | Settings › Integrations › Claude Code, kept by the engine | So every session follows one value; this replaced "in the MCP's own config". Default open, from playtesting. Proposed: with writes off, the write tools aren't registered ([`architecture.md`](architecture.md)) |
| Engine and sessions | Settings › Integrations › Claude Code, beside the plugin's status | Shows whether the engine is running, and which sessions are connected (the list Send to Agent offers). When the engine is off, it points to System Settings › Login Items, where its launch agent is switched |
| Review file | A line per folder in `.spacecommand.toml`, `TODO.md` by default | No Settings UI until someone asks |
| Licence | The app's | A demo sees its one project; not a setting |

Left out on purpose: which folders sessions see (they see every granted folder), how long the completions log is kept (all of it; it's small), and per-session permissions. The engine's launch switch is a Debug flag, not a setting.

## Mocks needed

1. Send to Agent: the context menu with its session list and More, and a task shown "with <agent>" and "completed by <agent>".
2. The questions and review group, under a project and at the top of Today, with a review request open and answered.
3. Settings › Integrations › Claude Code with the writes switch, the engine's state and the connected sessions.
