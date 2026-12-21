# Requirements

The MCP server's requirements, compiled from the decisions in this folder (2026-12-07, updated 2026-12-12 from questions 209–232, and 2026-12-20 for consistency). MUST, SHOULD and MAY are used as in RFC 2119. Each points to the file that records its decision; a requirement marked proposed isn't decided yet. Part of the [MCP server's design](README.md).

## Access

- **A1.** The server MUST serve only the direct build, on the user's own Mac. (brief)
- **A2.** A session MUST see every folder the user granted. (brief)
- **A3.** The session's own project, the git folder it runs in, MUST be the default for "here", and SHOULD lead every answer. (brief)
- **A5.** The server MUST NOT expose clipboard history. (brief)
- **A6.** What the server reads MUST NOT leave the Mac. (brief › How we present it)

## Reads

- **R1.** The server MUST serve focus and Today, a project's tasks, plan phases, hand tests and failed tests, and bugs. (brief)
- **R2.** Posts, drafts and project health MUST be left out of the first tool set. (brief › First tool set)
- **R3.** Finding items MUST take text and filters: project, kind, file, phase or section, open or done, priority, snoozed or not, and a hand test's state. (use case 3)
- **R4.** Every read MUST apply Space Command's tag rules: code blocks, aliases, and the line, block and file levels. (use case 3)
- **R5.** Every item returned MUST carry its handle. A single item SHOULD come with its file, section and the spec it points to. (use cases 3 and 8)
- **R6.** "What's next" MUST cover the current phase and its open items, open bugs, untested hand tests, the focus and recent panel edits. (use case 2)
- **R7.** The current phase MUST be the focused phase if there is one, otherwise the first phase with open items, and the answer MUST say which rule chose it. (server › The tool set)
- **R8.** Bugs, tests and ideas MUST be filters on items, not tools of their own. (brief › How agents work with project files)

## Handles

- **H1.** An item's handle MUST be its Core `Anchor`, serialized as one opaque string, with the line as a hint. (architecture › Item handles)
- **H2.** A write MUST go ahead when the handle finds exactly one line in the file, wherever it has moved, and MUST be refused when it matches none or several. It MUST NOT guess. (architecture)
- **H3.** Every write MUST return the handles it changed. (architecture)
- **H4.** Sections and phases MUST have handles too, so they can be read, squashed and moved without listing their items. (architecture › Section and phase handles)

## Questions

- **Q1.** A session MUST be able to post a batch of numbered questions, with their answer shapes. (use case 1)
- **Q2.** Posting MUST NOT hold the session waiting; answers MUST arrive on its next prompt. (brief)
- **Q3.** Answers MUST come back by question number. (use case 1)
- **Q4.** Plain questions, with nothing to review, MUST NOT be written to the project's files. (brief › Review requests: the written form)
- **Q5.** A connected session's questions MUST show under their project and at the top of Today, not in the Clipboard tab. (ui)
- **Q6.** The copy-questions Stop hook MUST skip sessions connected to the server; `sc answers` and Send to Session MUST keep working for those that aren't. (brief › Today's hooks)

## Writes

- **W1.** Every file write MUST go through the engine's verified writer and its write log, recording whether the panel or which session made it. (architecture)
- **W2.** Sessions MUST be able to write only while Settings › Integrations › Claude Code allows it. (ui › Settings)
- **W3.** With writes off, the write tools SHOULD NOT be registered. Proposed. (architecture)
- **W4.** The server MUST be able to complete and reopen an item; add an item to a file and section, in that file's format, with a priority; squash a phase or section; move an item or phase; carry open items into a new file; pass or fail a hand test with a note; and set priority, snooze and focus. (use cases 4 to 9, 11)
- **W5.** Adding an item MUST look for a near match first. When one exists, it MUST write nothing and return the matches, so the session can ask the user. (server › The tool set)
- **W6.** The server MUST NOT offer undo. The panel's ⌘Z MUST undo only the panel's own writes. (architecture)
- **W7.** A state change MUST take several handles in one call, and MUST report a result for each, not all or nothing. (server › The tool set)
- **W8.** Version 2 MUST know only the generic file shapes. A project's own rules (a bug moved to › Fixed, a test's steps file) MUST be left to the agent's file edits. (brief › How agents work with project files)

## Completions and recap

- **C1.** The engine MUST keep a lasting log of completions: the item, when, and who finished it. It MUST survive squashes and index rebuilds. (architecture)
- **C2.** Recap MUST cover a period (a week by default), across projects or for one: items finished, posts published, and what's still open beside them. (brief)
- **C3.** The demo world MUST seed a few weeks of completions, dated relative to the run. (server › Documentation)
- **C4.** Recap MUST NOT read git history; it starts with the completions log. (architecture)

## Send to agent

- **S1.** The panel MUST offer Send to Agent on a task, listing only running sessions: the task's own project first, others under More. (ui)
- **S2.** A sent task MUST reach the agent on its next prompt. (brief)
- **S3.** While an agent has a task, the panel MUST show it as "with <agent>", kept by the app and never written to the file. (ui)
- **S4.** An agent's done report MUST tick the task and record that agent as the one who finished it. (ui)
- **S5.** Questions an agent posts on a sent task MUST reach the panel as any session's do. (brief)
- **S6.** "Completed by <agent>" MUST be a label, also shown in recap, with no accept step in version 2. (ui)
- **S7.** The panel MUST offer Take Back on a task "with <agent>", and SHOULD release it on its own once the engine knows the session ended. (ui)

## Review requests

- **V1.** An agent MUST be able to send a file or link, a title and its questions for review. (use case 14)
- **V2.** A request MUST be written as a checkbox task tagged `` `#review` `` under `## Review` in the project's `TODO.md`, or the file its folder names in `.spacecommand.toml`. With no such file, the first request MUST create it and say so. (brief › Review requests)
- **V3.** The request's line MUST carry the agent's name, as a hyphenated slug mention (`@space-command-commander`), and the file or link, with the questions indented under it and the answers beneath each. (brief › Review requests: the written form)
- **V4.** The file MUST open only when the user clicks it. (ui)
- **V5.** A request MUST stay until it's ticked, by the agent through the server or by the user. (brief)
- **V6.** Review requests and questions MUST be shown together, under their project and at the top of Today. (ui)
- **V7.** Answers to a request MUST reach the agent as an answer drop on its next prompt; the file MUST keep them as the record. (ui)
- **V8.** The Obsidian and VS Code integrations MUST read `` `#review` `` as a task kind. (brief)

## Teaching and presentation

- **T1.** The server MUST teach Space Command's formats, the Q&A rules and the conventions list; T5 says which go in the instructions. (server › Conventions the instructions teach)
- **T2.** Every recipe MUST also ship as a prompt (a slash command), so the help page and the prompts are one list. (brief › How we present it)
- **T3.** Each recipe MUST say what it reads and what it changes. (brief › How we present it)
- **T4.** Tools MUST be listed only in a reference, never as the way in. (brief › How we present it)
- **T5.** The instructions MUST stay short: when to use the tools, the Q&A rules and the conventions. The full file formats MUST be in a prompt read on demand. (server › The tool set)
- **T6.** The instructions MUST tell a connected session to change task state only through the server, keep prose as file edits, and never do both for one change. (brief › How agents work with project files)

## Settings and status

- **ST1.** The writes switch MUST live in Settings › Integrations › Claude Code and be kept by the engine. (ui › Settings)
- **ST2.** That row MUST show whether the engine is running and which sessions are connected, and point to System Settings › Login Items when the engine is off. (ui › Settings)

## Build

- **B1.** The server MUST be written in Swift, on the engine. (architecture)
- **B2.** One engine process MUST do all scanning, watching and writing; the app and each session's relay MUST be its clients. (architecture)
- **B3.** The state the server needs (settings, app-kept focus, the write log, the granted folders) MUST move into the engine. (architecture)
- **B4.** The engine MUST first be split out in-process with no change a user would notice, and the separate process MUST land behind a launch switch on main. (architecture)
- **B5.** The server MUST ship in Space Command for Claude Code. (brief)
- **B6.** The engine MUST be a launch agent registered with `SMAppService`, reached over XPC; the relay binary MUST live in the app bundle. (architecture)
- **B7.** The running sessions MUST be the relays connected to the engine. (architecture)
