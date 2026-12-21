# Brief

An MCP server that lets Claude Code sessions read and change what Space Command knows: projects, items, focus, plans, tests, bugs, posts and health. Part of the [MCP server's design](README.md). The decisions came from the user from 2026-12-04, recorded question by question in [`../claude.md`](../claude.md) › An MCP server and its rounds; this file gathers the product-level ones.

## Summary

Space Command reaches Claude Code today through files and hooks: the copy-questions Stop hook, Send to Session, `sc writes` and `sc answers` (`../claude.md`). Every one of them waits for the session's next prompt, and none teaches a session how Space Command's files work. The user relies on a session that knows this codebase to instruct the others. Other users have no such session. The MCP server carries that knowledge in its instructions, tools and prompts, and connects sessions to Space Command's model directly.

## Why

Two problems: the clipboard round trip for questions is clumsy, and nothing teaches an outside LLM how to work with Space Command efficiently. They're use cases 1 and 10 in [`use-cases.md`](use-cases.md).

## Decided

- **Client.** Claude Code first. Other MCP clients may come later, with their own requirements.
- **Complete, not minimal.** Instructions, tool descriptions and prompts (slash commands) together. "Space Command" means commanding what you do and get done, which has several ways in.
- **Reads first, writes soon after.** A connected app should be able to act. Reads cover focus and Today, a project's tasks, plan phases, tests and failed tests, and bugs; posts, drafts and project health were on the first list and are out of the first tool set (below). Clipboard history is never exposed.
- **Every granted folder, the session's own project first (the user, 2026-12-07).** A session sees every folder the user granted, as the recipes assume ("every open `#p0`, in every project"). Its own project, the git folder it runs in, is the default for "here" and leads every answer, so a question is answered with that project's context first and the rest after.
- **Questions move to the MCP.** A session posts its questions through the server and carries on; the answers reach it on its next prompt, as Send to Session's do now (the user, 2026-12-07). No tool call holds the session waiting.
- **Writing is a setting** (the user, 2026-12-07). Its place and default are in [`ui.md`](ui.md) › Settings.
- **Ships in the plugin.** Space Command for Claude Code bundles it, beside the hooks.
- **Direct build only.** Sandbox compatibility is dropped (`docs/architecture.md` › Platform).
- **Recap (the user, 2026-12-07).** A session can recap finished work over a period (a week by default), across projects or for one: items finished, posts published, and what's still open beside them. It's use case 12. It came from reviewing Powerplant's MCP recipes page (https://usepowerplant.com/docs/mcp-recipes/), not from the transcripts: a search of the user's prompts found none asking for a recap, so it's in on the user's call. It reads the engine's completions log ([`architecture.md`](architecture.md)).
- **Send to agent (the user, 2026-12-07; use case 13).** A task is sent from the panel to a named agent, running now, and reaches it on the agent's next prompt; channels wait until the feature lands properly in Claude Code, out of research preview. When the agent reports it done, Space Command ticks it and lists it as completed by that agent. Questions the agent posts on it go to the panel as any session's do. Queueing a task for a session that isn't running ("sleeper agents") is a later feature, tracked in `PLAN.md` › 2.0 candidates. How it looks: [`ui.md`](ui.md) › Send to Agent.
- **Review requests (the user, 2026-12-07; use case 14).** An agent can send the user a mock, post draft, screenshot or doc to review, with its questions. Each request is written into the project's files as a task, since everything is tracked in plain text and the system must stay useful without the app. The task carries the request, the agent's name and the file or link, the three things the user loses today across projects. It stays until it's marked complete, by the agent through the server or by the user's own tick. The server's instructions also teach agents Space Command's conventions for asking, showing and framing mocks and files ([`server.md`](server.md) › Conventions the instructions teach).
- **Review requests: the written form (the user, 2026-12-07).** A review request goes in the project's `TODO.md`, under a `## Review` heading. Each folder can name a different file with a line in its `.spacecommand.toml`, with no Settings UI until someone asks for one. It uses a new reserved tag, `` `#review` ``, a task kind that ticks with its checkbox (`CLAUDE.md` › Tag system, decided, not built). The request is one line, `- [ ] Review … #review @agent-name [file](path)`, with the agent's questions as indented lines under it and the user's answers written beneath each question. An agent's plain questions, with nothing to review, are never written as tasks: they stay app-side, as ␣⌘ Questions copies are now.
- **How we present it (the user, 2026-12-07).** The help and the site present the MCP as recipes, sorted by the outcome the user wants, never by tool name; tools are listed only in a reference. Each recipe is a prompt in the user's own words that can be pasted as is, and the server also ships it as a prompt (a slash command), so the page and the slash commands are one list kept in step. Under each recipe, one line says what it reads and what it changes, so writes are never a surprise. The page opens with a few recipes to try first, which work on the demo world. It states plainly that everything stays on the Mac, and that clipboard history is never exposed, and it admits that results depend on how a project keeps its files. The draft list is in [`server.md`](server.md) › Recipes.
- **How agents work with project files (the user, 2026-12-12, questions 209–217).** Items, sections (phases among them) and files are what a session acts on. Bugs, tests and ideas aren't tools of their own: a bug is an item of kind bug, a hand test an item with a test state. The server does what depends on Space Command's rules (finding, state changes, placement, structure); prose, such as writing a spec or rewording a task, stays a file edit, which the app picks up as it does now. A connected session changes task state only through the server, and never both ways for one change. Version 2 knows the generic file shapes only: a project's own rules, such as a fixed bug moving to › Fixed with its version, or a test's steps in a second file, stay the agent's file edits, following the project's `CLAUDE.md`. The tool set is drafted in [`server.md`](server.md) › The tool set.
- **First tool set (the user, 2026-12-12, question 218).** Posts, drafts and project health stay out of it; use case 11 has no evidence, and every tool's schema costs context in every session.
- **Today's hooks (the user, 2026-12-12, question 219).** Once `ask` lands, the copy-questions Stop hook skips sessions connected to the server. `sc answers` stays, as the way answers reach a session on its next prompt. Send to Session stays for sessions that aren't connected.
- **`#review` beyond the app (the user, 2026-12-12, question 227).** It's a reserved tag, so the Obsidian and VS Code integrations read it as a task kind, through `integrations/shared/`, in build phase 5.
- **Review requests: who and where (the user, 2026-12-12, questions 221–222).** The agent is named as a hyphenated slug of its session name (`@space-command-commander`), read as a mention, never a tag. A project with no `TODO.md` gets one, with a `## Review` heading, on its first request, and the write's result says so.

## Open

- **Sources of truth, or facts (the user, 2026-12-10; a future feature, not yet specced).** The MCP serves a project's sources of truth: the files, or the facts in them, that agents should treat as settled. Still to decide: what marks a file or a line as one (a tag, a file name like the vault's `kb/`, a setting), whether a fact is a fifth item kind beside tasks, ideas, principles and `#triage` lists, how an agent reads them (a tool, the server's instructions, a prompt), and how one goes stale.

The other open questions sit with their area: [`architecture.md`](architecture.md), [`ui.md`](ui.md) and [`server.md`](server.md).

## What the spec phase delivered

Done 2026-12-12.

1. The research write-up ([`research.md`](research.md)).
2. A list of use cases ranked by how often they occur, each with the reads and writes it needs ([`use-cases.md`](use-cases.md)).
3. A proposed tool set, the server's instructions, and the prompts, drafted from those use cases ([`server.md`](server.md)). The prompts start from its Recipes.
4. Answers proposed for the open questions, as numbered questions for the user, one question per number.

The user approved the tool set on 2026-12-12 ([`server.md`](server.md) › The tool set; `../claude.md` › round 9). The build goes to the coder (Space Command agent), and the engine split is architecture, recorded in `docs/architecture.md` by the commander.
