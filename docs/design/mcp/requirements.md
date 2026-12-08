# Requirements

The MCP server's requirements, compiled from the decisions in this folder (2026-12-07). MUST, SHOULD and MAY are used as in RFC 2119. Each points to the file that records its decision; a requirement marked proposed isn't decided yet. Part of the [MCP server's design](README.md).

## Access

- **A1.** The server MUST serve only the direct build, on the user's own Mac. (brief)
- **A2.** A session MUST see every folder the user granted. (brief)
- **A3.** The session's own project, the git folder it runs in, MUST be the default for "here", and SHOULD lead every answer. (brief)
- **A4.** On a demo licence, the server MUST show only the demo's one project. (brief)
- **A5.** The server MUST NOT expose clipboard history. (brief)
- **A6.** What the server reads MUST NOT leave the Mac. (brief › How we present it)

## Reads

- **R1.** The server MUST serve focus and Today, a project's tasks, plan phases, hand tests and failed tests, and bugs. (brief)
- **R2.** Posts, drafts and project health MAY be left out of the first version. Proposed. (brief › Open)
- **R3.** Finding items MUST take text and filters: project, kind, file, phase or section, open or done, priority, and snoozed or not. (use case 3)
- **R4.** Every read MUST apply Space Command's tag rules: code blocks, aliases, and the line, block and file levels. (use case 3)
- **R5.** Every item returned MUST carry its handle. A single item SHOULD come with its file, section and the spec it points to. (use cases 3 and 8)
- **R6.** "What's next" MUST cover the current phase and its open items, open bugs, untested hand tests, the focus and recent panel edits. (use case 2)

## Handles

- **H1.** A handle MUST be the item's path, line and a short hash of its text. (architecture)
- **H2.** A write MUST go ahead when the hash matches exactly one line in the file, wherever it has moved, and MUST be refused when it matches none or several. It MUST NOT guess. (architecture)
- **H3.** Every write MUST return the handles it changed. (architecture)

## Questions

- **Q1.** A session MUST be able to post a batch of numbered questions, with their answer shapes. (use case 1)
- **Q2.** Posting MUST NOT hold the session waiting; answers MUST arrive on its next prompt. (brief)
- **Q3.** Answers MUST come back by question number. (use case 1)
- **Q4.** Plain questions, with nothing to review, MUST NOT be written to the project's files. (brief › Review requests: the written form)

## Writes

- **W1.** Every file write MUST go through the engine's verified writer and its write log, recording whether the panel or which session made it. (architecture)
- **W2.** Sessions MUST be able to write only while Settings › Integrations › Claude Code allows it. (ui › Settings)
- **W3.** With writes off, the write tools SHOULD NOT be registered. Proposed. (architecture)
- **W4.** The server MUST be able to complete and reopen an item; add an item to a file and section, in that file's format, with a priority; squash a phase or section; move an item or phase; carry open items into a new file; pass or fail a hand test with a note; and set priority and focus. (use cases 4 to 9)
- **W5.** Adding an item SHOULD look for a near match first, and the session SHOULD ask before adding when one exists. (server › Recipes)
- **W6.** The server MUST NOT offer undo. The panel's ⌘Z MUST undo only the panel's own writes. (architecture)

## Completions and recap

- **C1.** The engine MUST keep a lasting log of completions: the item, when, and who finished it. It MUST survive squashes and index rebuilds. (architecture)
- **C2.** Recap MUST cover a period (a week by default), across projects or for one: items finished, posts published, and what's still open beside them. (brief)
- **C3.** The demo world MUST seed a few weeks of completions, dated relative to the run. (server › Documentation)

## Send to agent

- **S1.** The panel MUST offer Send to Agent on a task, listing only running sessions: the task's own project first, others under More. (ui)
- **S2.** A sent task MUST reach the agent on its next prompt. (brief)
- **S3.** While an agent has a task, the panel MUST show it as "with <agent>", kept by the app and never written to the file. (ui)
- **S4.** An agent's done report MUST tick the task and record that agent as the one who finished it. (ui)
- **S5.** Questions an agent posts on a sent task MUST reach the panel as any session's do. (brief)

## Review requests

- **V1.** An agent MUST be able to send a file or link, a title and its questions for review. (use case 14)
- **V2.** A request MUST be written as a checkbox task tagged `` `#review` `` under `## Review` in the project's `TODO.md`, or the file its folder names in `.spacecommand.toml`. (brief › Review requests: the written form)
- **V3.** The request's line MUST carry the agent's name and the file or link, with the questions indented under it and the answers beneath each. (brief › Review requests: the written form)
- **V4.** The file MUST open only when the user clicks it. (ui)
- **V5.** A request MUST stay until it's ticked, by the agent through the server or by the user. (brief)
- **V6.** Review requests and questions MUST be shown together, under their project and at the top of Today. (ui)

## Teaching and presentation

- **T1.** The server's instructions MUST carry Space Command's formats, the Q&A rules and the conventions list. (server › Conventions the instructions teach)
- **T2.** Every recipe MUST also ship as a prompt (a slash command), so the help page and the prompts are one list. (brief › How we present it)
- **T3.** Each recipe MUST say what it reads and what it changes. (brief › How we present it)
- **T4.** Tools MUST be listed only in a reference, never as the way in. (brief › How we present it)

## Settings and status

- **ST1.** The writes switch MUST live in Settings › Integrations › Claude Code and be kept by the engine. (ui › Settings)
- **ST2.** That row MUST show whether the engine is running and which sessions are connected, and point to System Settings › Login Items when the engine is off. (ui › Settings)

## Build

- **B1.** The server MUST be written in Swift, on the engine. (architecture)
- **B2.** One engine process MUST do all scanning, watching and writing; the app and each session's relay MUST be its clients. (architecture)
- **B3.** The state the server needs (settings, app-kept focus, the write log, the licence check, the granted folders) MUST move into the engine. (architecture)
- **B4.** The engine MUST first be split out in-process with no change a user would notice, and the separate process MUST land behind a launch switch on main. (architecture)
- **B5.** The server MUST ship in Space Command for Claude Code. (brief)
