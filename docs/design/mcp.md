# The MCP server

An MCP server that lets Claude Code sessions read and change what Space Command knows: projects, items, focus, plans, tests, bugs, posts and health. Part of the [design log](README.md). The decisions so far came from the user on 2026-12-04, recorded question by question in [`claude.md`](claude.md) › An MCP server and its rounds 2 and 3. This file gathers them and is the brief for the MCP session.

## Summary

Space Command reaches Claude Code today through files and hooks: the copy-questions Stop hook, Send to Session, `sc writes` and `sc answers` (`claude.md`). Every one of them waits for the session's next prompt, and none teaches a session how Space Command's files work. The user relies on a session that knows this codebase to instruct the others. Other users have no such session. The MCP server carries that knowledge in its instructions, tools and prompts, and connects sessions to Space Command's model directly.

## Decided

- **Why.** Two problems: the clipboard round trip for questions is clumsy, and nothing teaches an outside LLM how to work with Space Command efficiently.
- **Client.** Claude Code first. Other MCP clients may come later, with their own requirements.
- **Complete, not minimal.** Instructions, tool descriptions and prompts (slash commands) together. "Space Command" means commanding what you do and get done, which has several ways in.
- **Reads first, writes soon after.** A connected app should be able to act. Reads cover focus and Today, a project's tasks, plan phases, tests and failed tests, bugs, posts and drafts, and project health. Clipboard history is never exposed.
- **Questions move to the MCP.** A session posts its questions through the server. Whether it then waits for the answer or gets it on its next prompt is open.
- **Item handles.** A compound key of path, line and a short hash of the line's text. A write against a changed line is refused, never guessed.
- **Writing is a setting** in the MCP's config. Playtesting decides its default and details.
- **Licence.** The same as the app: a demo sees its one project.
- **Ships in the plugin.** Space Command for Claude Code bundles it, beside the hooks.
- **Direct build only.** Sandbox compatibility is dropped (`docs/architecture.md` › Platform).
- **Swift, on the engine.** One source of truth for the tag rules.
- **One engine process.** The engine (today's `SpaceCommandCore` and `SpaceCommandIndex`) runs as its own background process. It scans, watches, and does every write, with the undo journal and the write log. The app becomes a window onto it, and each session's MCP copy (Claude Code starts one per session) is a thin relay to it. Built in two steps: first the engine as its own process serving reads, then writes once that holds up.
- **App-held state moves into the engine.** Settings and app-kept focus, the write log, the licence check and the list of granted folders, stored where the engine owns them. There's no compatibility to keep yet.
- **Undo is per context.** The panel's ⌘Z undoes the panel's writes. An MCP undo may never be useful, so none is planned. Every MCP write is still logged.

## Open

- **The tool set.** Few broad tools or many narrow ones. To be settled from use cases, not guessed. Every tool's schema costs context in every session.
- **Which folders a session sees.** Only its own project, or everything the user granted. The server is local to one Mac and one user, so it likely sees what the user sees.
- **Answer timing for questions.** Wait in the tool call (the session is blocked until the user answers) or deliver on the next prompt.
- **The engine process's shape.** How it starts and stays alive (a launch agent or started on demand), how the app and relays talk to it, and what happens when it's not running.

## Research first

Before proposing tools, the MCP session studies how sessions already work with Space Command's files. Claude Code's transcripts are the source: `~/.claude/projects/<folder>/*.jsonl`, one per session, with prompts, tool calls and edits. Retention was raised to 365 days on 2026-12-04 (`cleanupPeriodDays` in `~/.claude/settings.json`), so nothing more ages out.

1. Ask the user which projects' transcripts are in scope before reading any.
2. Look for how sessions work with Space Command's files: edits to `PLAN.md`, `TODO.md`, `BUGS.md`, `TESTING.md` and design logs; tag use (`` `#todo` ``, `` `#p0` ``, `` `#snooze` `` and the rest); squashes and ticks; questions asked and how answers came back; places the user corrected a session's format or wording; repeated instructions about Space Command that a server could carry instead.
3. Write up patterns, counts and short paraphrased examples, never the transcripts' content. Raw notes stay out of the repo (`.build/` or the session's scratchpad).
4. Name the gaps the transcripts can't answer. Only those get new logging, added to the plugin later.

Transcripts hold everything the user and every session said. Reading them stays on this Mac, and nothing from them goes to an outside service.

## What the MCP session delivers

1. The research write-up, as a section of this file.
2. A list of use cases ranked by how often they occur, each with the reads and writes it needs.
3. A proposed tool set, the server's instructions, and the prompts, drafted from those use cases.
4. Answers proposed for the open questions above, as numbered questions for the user, one question per number.

Nothing is built until the user approves the tool set. The build goes to the coder (Space Command agent), and the engine split is architecture, recorded in `docs/architecture.md` by the commander.

## Lane

The MCP session writes this file and its own research notes. It doesn't edit app code, `PLAN.md` or other design logs. Decisions go to the commander to record. Questions about tag rules go to the commander too; Space Command's rules win.
