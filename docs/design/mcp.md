# The MCP server

An MCP server that lets Claude Code sessions read and change what Space Command knows: projects, items, focus, plans, tests, bugs, posts and health. Part of the [design log](README.md). The decisions so far came from the user on 2026-12-04, recorded question by question in [`claude.md`](claude.md) › An MCP server and its rounds 2 and 3; round 5 (2026-12-07) adds the recap and how the MCP is presented. This file gathers them and is the brief for the MCP session.

## Summary

Space Command reaches Claude Code today through files and hooks: the copy-questions Stop hook, Send to Session, `sc writes` and `sc answers` (`claude.md`). Every one of them waits for the session's next prompt, and none teaches a session how Space Command's files work. The user relies on a session that knows this codebase to instruct the others. Other users have no such session. The MCP server carries that knowledge in its instructions, tools and prompts, and connects sessions to Space Command's model directly.

## Decided

- **Why.** Two problems: the clipboard round trip for questions is clumsy, and nothing teaches an outside LLM how to work with Space Command efficiently.
- **Client.** Claude Code first. Other MCP clients may come later, with their own requirements.
- **Complete, not minimal.** Instructions, tool descriptions and prompts (slash commands) together. "Space Command" means commanding what you do and get done, which has several ways in.
- **Reads first, writes soon after.** A connected app should be able to act. Reads cover focus and Today, a project's tasks, plan phases, tests and failed tests, bugs, posts and drafts, and project health. Clipboard history is never exposed.
- **Questions move to the MCP.** A session posts its questions through the server. Whether it then waits for the answer or gets it on its next prompt is open.
- **Item handles.** A compound key of path, line and a short hash of the line's text. A write against a changed line is refused, never guessed. Refined (the user, 2026-12-07, review question 2): the hash is the item's identity and the line is a hint. If the line moved but its text matches exactly one line in the file, the write goes to that line; if it matches none or several, the write is refused. Every write returns the handles it changed, so a session never reads again just to learn where its own edit landed.
- **Every granted folder, the session's own project first (the user, 2026-12-07, review question 1).** A session sees every folder the user granted, as the recipes assume ("every open `#p0`, in every project"). Its own project, the git folder it runs in, is the default for "here" and leads every answer, so a question is answered with that project's context first and the rest after.
- **Answers arrive on the next prompt (the user, 2026-12-07, review question 4).** A session posts its questions and carries on; the answers reach it on its next prompt, as Send to Session's do now. No tool call holds the session waiting.
- **A lasting log of completions (the user, 2026-12-07, review question 3).** The engine keeps a record of every item finished, with when and by whom (the panel, or which session), outside the disposable index and past the write log's week and any squash. Recap reads it, so "this month" works.
- **Built on main, behind a switch (the user, 2026-12-07, review question 5).** The engine is first split out of the app into its own package target, running in-process, with nothing a user would notice; that lands on main in small commits. The separate engine process then goes on main behind a launch switch, with the app running the engine in-process by default until the process holds up. No long-lived branch: every session shares this checkout, and a branch would fall behind a codebase that changes daily. Build plan, below.
- **Writing is a setting** in Settings › Integrations › Claude Code, kept by the engine, so every session follows one value (the user, 2026-12-07; it was to be in the MCP's own config, which would need a hand-edited Claude Code file and let two sessions disagree). Playtesting decides its default and details. Settings, below.
- **Licence.** The same as the app: a demo sees its one project.
- **Ships in the plugin.** Space Command for Claude Code bundles it, beside the hooks.
- **Direct build only.** Sandbox compatibility is dropped (`docs/architecture.md` › Platform).
- **Swift, on the engine.** One source of truth for the tag rules.
- **One engine process.** The engine (today's `SpaceCommandCore` and `SpaceCommandIndex`) runs as its own background process. It scans, watches, and does every write, with the undo journal and the write log. The app becomes a window onto it, and each session's MCP copy (Claude Code starts one per session) is a thin relay to it. Built in two steps: first the engine as its own process serving reads, then writes once that holds up.
- **App-held state moves into the engine.** Settings and app-kept focus, the write log, the licence check and the list of granted folders, stored where the engine owns them. There's no compatibility to keep yet.
- **Undo is per context.** The panel's ⌘Z undoes the panel's writes. An MCP undo may never be useful, so none is planned. Every MCP write is still logged.
- **Recap (the user, 2026-12-07).** A session can recap finished work over a period (a week by default), across projects or for one: items finished, posts published, and what's still open beside them. It's use case 12. It came from reviewing Powerplant's MCP recipes page (https://usepowerplant.com/docs/mcp-recipes/), not from the transcripts: a search of the user's prompts found none asking for a recap, so it's in on the user's call.
- **Send to agent (the user, 2026-12-07; use case 13).** A task is right-clicked in the panel and sent to a named agent. It reaches the agent on the agent's next prompt, as Send to Session's answers do; channels wait until the feature lands properly in Claude Code, out of research preview. The list offers only sessions running now: the task's own project first, other projects under a More item. Queueing a task for a session that isn't running ("sleeper agents") is a later feature, tracked in `PLAN.md` › 2.0 candidates. While the agent has it, the panel shows the task as "with <agent>", kept by the app and never written to the file. When the agent reports it done, Space Command ticks it and lists it as completed by that agent. Questions the agent posts on it go to the panel as any session's do.
- **Review requests (the user, 2026-12-07; use case 14).** An agent can send the user a mock, post draft, screenshot or doc to review, with its questions. Review requests and an agent's questions are one group, shown under their project and at the top of Today. Each request is written into the project's files as a task, since everything is tracked in plain text and the system must stay useful without the app. The task carries the request, the agent's name and the file or link, the three things the user loses today across projects. The file opens only when the user clicks it. The request stays until it's marked complete, by the agent through the server or by the user's own tick. The server's instructions also teach agents Space Command's conventions for asking, showing and framing mocks and files.
- **Review requests: the written form (the user, 2026-12-07).** A review request goes in the project's `TODO.md`, under a `## Review` heading. Each folder can name a different file with a line in its `.spacecommand.toml`, with no Settings UI until someone asks for one (the user, 2026-12-07). It uses a new reserved tag, `` `#review` ``, a task kind that ticks with its checkbox (`CLAUDE.md` › Tag system, decided, not built). The request is one line, `- [ ] Review … #review @agent [file](path)`, with the agent's questions as indented lines under it and the user's answers written beneath each question. An agent's plain questions, with nothing to review, are never written as tasks: they stay app-side, as ␣⌘ Questions copies are now. The commander's list of conventions for asking, showing and framing mocks and files is the seed for the server's instructions (Conventions the instructions teach, below).
- **How we present it (the user, 2026-12-07, from the same review).** The help and the site present the MCP as recipes, sorted by the outcome the user wants, never by tool name; tools are listed only in a reference. Each recipe is a prompt in the user's own words that can be pasted as is, and the server also ships it as a prompt (a slash command), so the page and the slash commands are one list kept in step. Under each recipe, one line says what it reads and what it changes, so writes are never a surprise. The page opens with a few recipes to try first, which work on the demo world. It states plainly that everything stays on the Mac, that clipboard history is never exposed and that a demo sees one project, and it admits that results depend on how a project keeps its files. The draft list is in Recipes, below.

## Open

- **The tool set.** Few broad tools or many narrow ones. To be settled from use cases, not guessed. Every tool's schema costs context in every session.
- **Send to agent: reviewing agents' work.** Whether "completed by <agent>" is only a label, or a list to review, where the user accepts each one or reopens it.
- **Send to agent: how the app knows running sessions.** `hooks.jsonl` has each session's id and folder but not its name, and nothing says when a session ends.
- **Where a recap's finish times come from.** Settled for new work by Decided › A lasting log of completions. Open: whether a recap also reads git history for what was finished before the log began.
- **The engine process's shape.** How it starts and stays alive (a launch agent or started on demand), how the app and relays talk to it, and what happens when it's not running. Proposed: a launch agent registered with `SMAppService`, reached over XPC.
- **Where a session's questions show (review, 2026-12-07).** The Answer recipe puts them in the Clipboard tab; Decided › Review requests groups them under their project and at the top of Today. One place, or both.
- **What "file writes" covers (review, 2026-12-07).** Posting questions writes nothing to a file, so it can come in the reads step. Send to agent and review requests write; they wait for the writes step.
- **Send to agent: a task stuck "with <agent>" (review, 2026-12-07).** If the agent's session ends, or its tick is refused, the task needs a way back: a timeout, a Take Back action, or both.
- **Review requests: the details (review, 2026-12-07).** Session names have spaces ("space-command commander"), so `@agent` needs another form, and its place in the tag rules. `` `#review` `` is a reserved tag, so it reaches `integrations/shared/` and the Obsidian and VS Code integrations too. What happens in a project with no `TODO.md`. How the agent gets the answers written under its request: reading the file again, or an answer drop.
- **Today's hooks once the server is in (review, 2026-12-07).** A session that posts questions through the server would still have them copied by the Stop hook. What becomes of the copy-questions hook, `sc answers` and Send to Session.
- **With writes off (review, 2026-12-07).** Proposed: the write tools aren't registered at all, which also saves their schema's context.
- **Who may talk to the engine (review, 2026-12-07).** Its local connection refuses any caller it doesn't trust.
- **How the relay ships (review, 2026-12-07).** Proposed: the relay binary lives in the app bundle and the plugin points at it, so the plugin zip carries no binary to sign and the relay always matches the engine's version.
- **How it's tested (review, 2026-12-07).** Proposed: a scripted MCP run against the relay on the demo world, beside `swift test` on the engine.
- **Posts, drafts and health in the first version (review, 2026-12-07).** Use case 11 has no evidence, and every tool's schema costs context in every session. Proposed: left out of the first tool set.

## Research first

Before proposing tools, the MCP session studies how sessions already work with Space Command's files. Claude Code's transcripts are the source: `~/.claude/projects/<folder>/*.jsonl`, one per session, with prompts, tool calls and edits. Retention was raised to 365 days on 2026-12-04 (`cleanupPeriodDays` in `~/.claude/settings.json`), so nothing more ages out.

1. Ask the user which projects' transcripts are in scope before reading any.
2. Look for how sessions work with Space Command's files: edits to `PLAN.md`, `TODO.md`, `BUGS.md`, `TESTING.md` and design logs; tag use (`` `#todo` ``, `` `#p0` ``, `` `#snooze` `` and the rest); squashes and ticks; questions asked and how answers came back; places the user corrected a session's format or wording; repeated instructions about Space Command that a server could carry instead.
3. Write up patterns, counts and short paraphrased examples, never the transcripts' content. Raw notes stay out of the repo (`.build/` or the session's scratchpad).
4. Name the gaps the transcripts can't answer. Only those get new logging, added to the plugin later.

Transcripts hold everything the user and every session said. Reading them stays on this Mac, and nothing from them goes to an outside service.

## Research findings (2026-12-05)

Answering a session's numbered questions is the biggest use by far. It takes a quarter of everything the user types to a session, in every project. Next come asking where things stand, tidying plans, and recording finished work. Sessions write task files with ad-hoc Python and `sed`, with nothing checking the line hasn't changed. Space Command's formats reach other projects only when the commander sends a session a long brief. The hooks that exist today (`sc writes`, `sc answers`) left no trace in any transcript.

### Method

- **Scope:** every project with transcripts, approved by the user on 2026-12-04. That's 114 sessions in 12 projects, from 2026-11-02 (the oldest left) to 2026-12-05, plus their subagents. 564 prompts the user typed, in 79 sessions, after leaving out slash commands, compaction summaries and messages between sessions. This session's own transcript is left out.
- **How:** local Python scripts read the JSONL. They count tool calls on task files (Edit and Write, plus Bash commands sorted into reads, writes and git), sort the user's prompts into use cases by pattern, count numbered questions in replies, and map messages between sessions. I read the matched snippets to check the patterns and paraphrase them. The scripts and counts are in `.build/mcp-research/` (ignored); nothing from the transcripts left this Mac.
- **Limits:** pattern matching undercounts, since a prompt that asks for two things in plain words may match neither. Treat the counts as a ranking, not as exact figures. Two projects dominate: thwarter and Space Command hold 311 of the 564 prompts and most of the tool calls. One month is all the history there is, since older transcripts aged out before retention was raised.

### What the transcripts show

**1. Questions and answers are the main loop.** 147 of 564 prompts (26%) answer numbered questions, in 44 sessions across all 9 projects with prompts. Sessions asked 313 numbered questions in 129 replies, and another 168 through `AskUserQuestion` (76 calls, 59 of them in thwarter). Answers come back typed into the chat as "N. answer", often mixed with a new request in the same prompt. The friction is consistent. The user had to say "re-ask" or "re-state" when a session summarized its questions instead of asking them plainly (5 times), answered a question that had already been settled, and asked to take one topic out of a mixed batch because it distracted from the rest. The answer files that Send to Session delivers never appear in a transcript (point 7).

**2. "What's next?" opens a session's work.** 21 prompts in 18 sessions across 5 projects ask where things stand, what's next or what's left, often with "squash" or "summarize" in the same breath. Sessions answer by reading the files. In Space Command, 28 of 51 sessions read `PLAN.md` from the shell, 26 read `TESTING.md` and 22 read `BUGS.md`. In thwarter, 13 of 16 sessions read `PLAN.md`. Most of those reads are `grep`, `sed -n` or `head` for the current phase and its open boxes, which the index already knows.

**3. Squash and tidy.** 15 prompts in 14 sessions across 5 projects ask a session to squash finished work, clean up a plan or TODOs, or move items between phases. Another 8 prompts in 3 projects reorganize a plan ("move phase 19 after phase 20", "move shelved items out of the plan"). Sessions do this with Python scripts that rewrite whole sections.

**4. Recording finished work.** Sessions tick their own items without being asked: 61 ticks found (13 through Edit, 48 through Bash), plus a habit in 2 projects of telling the commander "the PLAN line is ticked" in a message between sessions. Of the 712 Bash commands that write a task file, 227 of those short enough to classify are inline Python doing `str.replace` on a line, and 60 are `sed -i`. Only about 99 writes to `PLAN.md`, `BUGS.md`, `TODO.md` or `TESTING.md` went through the Edit and Write tools. None of them checks that the line is still the one the session read, which is what Space Command's Writer exists to do.

**5. Filing bugs and tasks from the conversation.** 15 prompts in 6 projects ask a session to file a bug or add a task ("add to bug list", "bug to track:", "let's add a task about snoozed items"), often from a screenshot. Sessions also file bugs unprompted while testing. In warped-cards each new bug was a Python splice into `BUGS.md` › Open, followed by a commit, one per bug. `BUGS.md` priority changes appear 7 times in Space Command.

**6. Hand tests.** 13 prompts in 3 projects report test results by number ("T190 checks out", "T237 confirmed fixed", "T155 go"), and a few ask what's next to test. In Space Command, sessions wrote `TESTING.md` 63 times and `TESTING-STEPS.md` 60 times from the shell, keeping the one-line rule by hand.

**7. Today's hooks are silent.** No transcript holds output from `sc writes` or `sc answers`. The only matches are the coder testing `sc` by hand on 2026-11-03 and 2026-11-04. Either nothing was written or answered in the hour before those sessions started, or the hooks ran with empty output, which Claude Code doesn't record. The transcripts can't tell which (gap 1).

**8. Handing one item to a session.** 4 prompts paste a "␣⌘ Copy" of a task into a session ("let's work on this:", "what's this TODO refer to?"), and 6 more point a session at an item or phase ("let's work on bugs in order", "proceed to phase 25"). The pasted copy carries the text and folder, but not the file, line or the spec it points to.

**9. Teaching sessions the formats.** The commander sent Space Command's rules to sessions in other projects (job-search-tools and thwarter at least), as briefs of up to 4.8 KB. They covered `TODO.md`'s format (location, headings per role, ranking, completions, what to avoid), the Q&A format (9 rules: number straight through, one question per line ending in "?", answer shapes, one batch per reply), committing the user's own edits with yours, and this repo's commit and docs conventions. Subagent briefs restate the `CLAUDE.md` rules ("tags in prose go in backticks") at the top of each prompt. This repeated teaching is what the server's instructions and prompts should carry.

**10. Little or no evidence.** Snooze came up 3 times, all in one Space Command session, as questions about how it works. Focus and priority came up 10 times in 2 projects. Posts, drafts and project health never came up as something a session reads or changes, though they're in the decided reads. The user asking a session how a Space Command feature works (snooze, twice) is a small sign that the server should explain the app as well as act on it.

### Use cases, ranked

Ranked by how often each occurs, weighted by how many projects it spans.

| # | Use case | Evidence | Reads | Writes |
|---|---|---|---|---|
| 1 | Ask the user questions and get the answers back | 147 prompts, 44 sessions, 9 projects; 481 questions asked | Answers for this session, by question number | Post a batch of questions, with answer shapes |
| 2 | Find out where things stand and what's next | 21 prompts, 18 sessions, 5 projects; plan reads in most sessions | Current phase and its open items, open bugs, untested hand tests, focus, recent panel edits | None |
| 3 | Find items: search with filters | Added by the user (2026-12-05); 335 shell reads of task files in 9 projects (`grep`, `sed -n`, `head`), 17 greps for tags in 4 projects, 4 "list open bugs" prompts | Items matching text, filtered by project, kind, file, phase or section, open or done, priority and snooze, each with its handle | None |
| 4 | Record finished work | 61 ticks, 712 shell writes to task files | The item by handle | Complete or reopen an item by handle |
| 5 | Squash, tidy and reorganize a plan | 23 prompts, 6 projects | Done items by phase or section | Squash a phase or section, move an item or phase, carry open items into a new file |
| 6 | File a bug, task or idea | 15 prompts, 6 projects, plus bugs filed unprompted | Where items of that kind go in this project | Add an item to a file and section, in that file's format, with priority |
| 7 | Run and record hand tests | 13 prompts, 3 projects; 123 shell writes to the test files | Next tests to run, a test's steps | Pass or fail a test, with a result note; add a test |
| 8 | Hand a session one item | 10 prompts, 3 projects | An item by handle, with its file, section and spec pointer | None |
| 9 | Set priority or focus | 10 prompts, 2 projects; 7 priority edits | Focus, `#p0` items | Set priority, set focus |
| 10 | Learn Space Command's formats and rules | Briefs to at least 2 other projects; subagent preambles | The rules, as instructions and prompts, not as a tool | None |
| 11 | Snooze, posts, drafts, health | 3 snooze prompts; none for the rest | Decided reads, kept but last | Snooze; publish (later) |
| 13 | Send a task to a named agent, and hear back | Added by the user (2026-12-07). 918 messages between sessions in 82 sessions across 10 projects, about 100 handing over work and about 420 reporting it done (rough patterns); the commanders do this by hand today. Use case 8's 10 prompts are its manual form | Sessions the user can send to, by name and folder; for the agent, the item it was sent, with its handle, file, section and spec pointer | Panel: send the item to the agent. Agent: tick it done (use case 4) or post questions on it (use case 1) |
| 14 | Review what an agent sends back: a mock, with questions | Added by the user (2026-12-07). 24 prompts in 16 sessions across 6 projects are about mocks, many about finding or seeing one ("where's the mock?", "did you show the mocks?", "can you show me the mocks automatically?", a mock that didn't load from a session's scratchpad); 139 replies name a mock, in 33 sessions across 8 projects. One prompt asks for lists as a static page with a choice and a reason per row, to copy back | Panel: what's waiting for review, each with its file or link and its questions | Agent: send something for review (a file or link, a title, its questions). Panel: answers go back to the agent |
| 12 | Recap finished work over a period | Added by the user (2026-12-07); no prompts in the transcripts. Closest is carrying last month's open items into a new log (use case 5) | Items finished in the period, by project, with when; posts published; what's still open in the same phases | None |

Use case 1 is the clipboard round trip the user called clumsy, and 10 is the teaching nothing does today: the two problems in Decided › Why. Use case 2 is what `sc writes` began to cover. Use case 3 is the read most of the others rest on: a session finds an item before it ticks, moves, prioritizes or hands it on, and today it does that with `grep` on the files, without Space Command's tag rules (code blocks, aliases, file and heading levels). Use case 12 sits outside the ranking, since the user added it without transcript evidence.

Use case 13 may be the main one (the user, 2026-12-07). It closes a loop the others only cover in parts. The user right-clicks a task in the panel and sends it to a named agent. The agent gets the item with its handle and spec pointer (8), works it, and either tells Space Command it's done, which ticks it (4), or posts questions on it, which land in the panel to answer (1). Today the commander sessions run this loop by hand: a brief goes out, "built, ticked, pushed" comes back, and the user follows it in the chat. It's listed above 12 because the message counts back it.

Use case 14 is 13 in reverse (the user, 2026-12-07): an agent sends the user something to review. Today a mock arrives as a path in the chat, beside numbered questions. The user has to find the reply, open the file (or ask for it to be shown), answer the questions by number, and send the answers back. With the server, the agent sends a review request: the file or link, a title, and its questions. It's written as a task, waits under its project and at the top of Today, and the user opens it, answers in place, and sends the answers back as Send to Session does. It stays until the agent marks it complete. Mocks are the first case; post drafts, screenshots and docs fit the same shape (Decided › Review requests).

### Gaps the transcripts can't answer

1. Whether `sc writes` and `sc answers` run and print nothing, or never run. Claude Code doesn't record empty hook output.
2. How the user answers: in the Clipboard tab's Q&A card then Copy Answers, with Send to Session, or by typing into the chat. A pasted answer and a typed one look the same.
3. How often the user ticks or edits from the panel during a session. `writes.jsonl` keeps only a week, and the transcripts don't see it.
4. How long questions wait for answers, and how many are never answered.
5. Sessions in projects without the plugin, or on another Mac.

Decided 2026-12-05 (the user): the plugin logs every `sc writes` and `sc answers` run, empty ones included (gap 1), and the app counts how each questions copy is answered: Copy Answers, Send to Session, or not at all (gap 2). The tool set is drafted from the current data now, without waiting for that logging. Built in app 0.170.7 and plugin 0.3.1 (96a59eaa): `hooks.jsonl` and `questions.jsonl` in `~/Library/Application Support/Space Command/`, 30 days each, which also give wait times (gap 4). Fields: `claude.md` › Research logs, as built.

## Conventions the instructions teach

The seed for the server's instructions, from the commander's briefs to other sessions (finding 9). The user agreed to it on 2026-12-07. The examples name this repo's paths; the instructions will word them for any project.

- Read the project's `CLAUDE.md` for its own mock folder, preview script and port before assuming this repo's layout.
- A mock is one self-contained HTML file in the project's mocks folder (here `docs/design/mocks/`), one per question or feature. Its top comment holds the round history, and its lede says what's decided and what's asked. It shows light and dark, and draws panels at their real size.
- Send a link served by the project's own preview (here `tools/preview-mocks.sh`, on that site's port from `~/.claude/rules/site-ports.md`). Never send a `file://` path or a scratchpad path. Never start a server on another site's port.
- Anything that shows a window or takes focus waits for the user's go-ahead. Offscreen snapshots don't need it.
- Screenshots go in the project's build folder or a session scratchpad, never the Desktop or Downloads.
- Questions are numbered, one per number, and each stands on its own without referring to another. Give a recommendation for each, and say where the answers will be recorded.
- A tag meant as a word in prose goes in backticks (`` `#todo` ``), never bare.
- When the user decides, record it in the design log before building, and mark the mock Decided.

## Recipes (draft, 2026-12-07)

How the help page and the server's prompts present the MCP (Decided › How we present it). Each heading is an outcome. Each recipe gives the prompt to paste, the slash command the server ships for it, and what it reads and changes. The prompts start from the user's own (Appendix), so they read the way the user types. Slash command names are placeholders until the tool set is settled; Claude Code puts the plugin's name in front (`/space-command:next`). Tags in a prompt are written as the user would type them.

### Try these first

Four recipes that show the server is connected, on the demo world or your own project, in under a minute.

1. `what's next here?` (Know what's next)
2. `find every open #p0, in every project` (Find anything)
3. `bug: the export button does nothing on an empty list` (File it where it belongs)
4. `recap my week` (Recap your work)

### Answer a session's questions without the clipboard

```
work through phase 8. ask questions before each draft.
```

`/space-command:ask`. Reads: your answers, once you've answered in the panel. Changes: nothing in your files; the questions appear in Space Command's Clipboard tab to answer.

### Know what's next

```
what's next? squash anything finished first, then summarize.
```

`/space-command:next`. Reads: the current phase and its open items, open bugs, untested hand tests, your focus, and what you ticked in the panel lately. Changes: nothing, unless you ask for the squash.

### Find anything

```
are there any food related TODOs, in any project?
```

`/space-command:find`. Reads: items matching the words, narrowed by project, kind, file, phase, priority, open or done, and snoozed or not, with Space Command's tag rules applied (nothing in code blocks counts). Changes: nothing.

### Tick it off

```
all good, track this as complete.
```

No slash command: the server's instructions tell a session to tick an item once its work is done or its test passes. Reads: the item, by its handle. Changes: that one line, its box and tag. If the line changed since the session read it, the write is refused and the session reads it again.

### Tidy a plan

```
squash the plan, then move phase 19 after phase 20.
```

```
carry last month's open tasks and ideas into this month's log. I'll review before committing.
```

`/space-command:squash`. Reads: finished items by phase or section. Changes: removes finished items, moves items and phases, and copies open items into a new file, as one logged write per file.

### File it where it belongs

```
bug: resizing from the top edge shows the resize cursor, but the panel won't size from that edge.
```

`/space-command:file`. Reads: where bugs, tasks and ideas go in this project, and whether something like it is already there. Changes: adds one line to the right file and section, in that file's format, with a priority if you gave one. If a near match exists, the session asks before adding.

### Run a test round

```
what's next to test?
```

```
T190 checks out. T155 fails: the panel still beachballs during the update.
```

`/space-command:test`. Reads: untested and failed hand tests, and a test's steps. Changes: passes or fails a test, with your note as its result.

### Work on one item

```
let's work on this: ␣⌘ Copy · in job-search-tools / …
```

`/space-command:work`. Reads: the item with its file, section and the spec it points to. Changes: nothing until the work is done (then Tick it off).

### Set priority or focus

```
make the sync bug the focus, and drop the export task to #p3.
```

`/space-command:focus`. Reads: your focus and `#p0` items. Changes: the focus (kept by Space Command, or written to a heading or line) and priority tags.

### Send it to an agent

Starts in the panel, not with a prompt: right-click a task, then Send to Agent, then pick the session by name. The agent needs no recipe. The server's instructions tell it to work the item, then report it done or post its questions.

```
anything sent to you from Space Command? work it, then tell Space Command when it's done.
```

Tasks arrive on the agent's next prompt, so the prompt above picks up one that was sent while the session sat idle. Reads: the item sent, with its handle, file, section and spec pointer. Changes: ticks the item when done, or posts questions on it to answer in the panel.

### Recap your work

```
recap my week: what I finished in each project, anything published, and what's still open from it. lead with what mattered most.
```

`/space-command:recap`. Reads: items finished in the period with when they were finished, posts published, and the open items beside them; git history too, if the session has it. Changes: nothing. Asking for "this month" or "this project" narrows it.

### Set up a project the Space Command way

```
build a TODO.md with a ranked list of tasks for me to work through, in Space Command's format.
```

`/space-command:setup`. Reads: the formats, from the server's instructions. Changes: the new file. This replaces the briefs the commander sends other projects' sessions today (use case 10).

### Learn how it works

```
how does snooze work? is there a place to see snoozed tasks?
```

No slash command: the server's instructions explain the app, and the session answers from them, with what's snoozed in this project. Changes: nothing.

## What the MCP session delivers

1. The research write-up, as a section of this file.
2. A list of use cases ranked by how often they occur, each with the reads and writes it needs.
3. A proposed tool set, the server's instructions, and the prompts, drafted from those use cases. The prompts start from Recipes, above.
4. Answers proposed for the open questions above, as numbered questions for the user, one question per number.

Nothing is built until the user approves the tool set. The build goes to the coder (Space Command agent), and the engine split is architecture, recorded in `docs/architecture.md` by the commander.

## Settings

Decided 2026-12-07 (the user), unless marked proposed.

| Setting | Where | Notes |
|---|---|---|
| Sessions may write | Settings › Integrations › Claude Code, kept by the engine | Default open, from playtesting. Proposed: with writes off, the write tools aren't registered (Open) |
| Engine and sessions | Settings › Integrations › Claude Code, beside the plugin's status | Shows whether the engine is running, and which sessions are connected (the list Send to Agent offers). When the engine is off, it points to System Settings › Login Items, where its launch agent is switched |
| Review file | A line per folder in `.spacecommand.toml`, `TODO.md` by default | No Settings UI until someone asks (Decided › Review requests: the written form) |
| Licence | The app's | A demo sees its one project; not a setting |

Left out on purpose: which folders sessions see (they see every granted folder, Decided), how long the completions log is kept (all of it; it's small), and per-session permissions. The launch switch (engine in the app or its own process) is a Debug flag, not a setting.

## Documentation

What the MCP needs written, and who writes it (proposed, 2026-12-07).

**Help and site** (content session):

1. The recipes page, sorted by outcome, with Try these first and the privacy statement (Decided › How we present it).
2. A reference of the tools, the only place they're listed.
3. Setup: the plugin zip's steps grow to cover the server, the Login Items approval and checking it's connected.
4. Send to Agent and review requests, in the Tasks and Today help, since they're panel features.
5. The `` `#review` `` tag in the tag help, and the review-file line for `.spacecommand.toml`.
6. Troubleshooting: the engine isn't running, a write refused because its line changed, writes off.
7. The privacy page names the engine process and the completions log, beside `hooks.jsonl` and `questions.jsonl`.

**In the product** (drafted by the MCP session, built by the coder):

8. The server's instructions: the formats, the Q&A rules and the conventions list (Conventions the instructions teach).
9. Tool descriptions and prompts, kept in step with the recipes page as one list.

**For developers** (coder): `integrations/claude-code/README.md` and its changelog, `CHANGELOG.md` entries, `CLAUDE.md`'s build notes for the launch switch and the relay's scripted test, and hand tests in `TESTING.md` for each phase.

**The demo world gets seeded completions (the user, 2026-12-07).** The completions log starts empty, so `tools/demo-world.sh` seeds a few weeks of finished items, dated relative to the run, and "recap my week" works as a Try these first recipe on the demo world.

## Build plan (proposed, 2026-12-07)

From a review of this file (the user, 2026-12-07). Phases 2 and 3 land on main, the process behind a launch switch (Decided › Built on main).

1. **Finish the spec** (MCP session, then the commander). The tool set, the items in Open that block a build, and the engine's shape.
2. **Split out the engine** (coder, nothing a user would notice). A new `SpaceCommandEngine` package target, running in the app's process. Into it go what the engine needs that lives in the app today: writes, squash and the write log (`App/Sources/Library.swift`, `WriteLog.swift`), app-kept focus and prompts (`UserDefaults` in `Tasks.swift`), settings (`Preferences.swift`, and `UserDefaults` across the app), the question log, answer drops and focus file (`QuestionLog.swift`, `AnswerDrops.swift`, `FocusFileWriter.swift`), the licence check (`Licensing.swift`), and Posts' squashed drafts. Plus the read queries "what's next" and "find" need, and the completions log. One API that the app and the relay both call, tested with `swift test`, then a full hand-test pass.
3. **The engine process, reads and questions.** The app becomes a client behind the switch. The relay serves the instructions, the prompts, the read tools and posting questions.
4. **File writes.** Tick and reopen, add an item, squash and move, pass or fail a test, priority and focus. The writes setting, and each write logged with the session that made it.
5. **The agent loop.** Send to agent, review requests and `` `#review` `` across Core and the shared integrations; the Stop hook and `sc answers` adapted or retired.
6. **Recap and presentation.** Recap on the completions log, the help's recipes and the site page.

## Lane

The MCP session writes this file and its own research notes. It doesn't edit app code, `PLAN.md` or other design logs. Decisions go to the commander to record. Questions about tag rules go to the commander too; Space Command's rules win.

## Appendix: example prompts by use case

The user asked for real prompts behind each use case (2026-12-07), to check that the table's summaries cover them. These are the user's own prompts from the transcripts, trimmed with "…", with people's names and job details left out; replies and session messages aren't quoted. The project is in brackets. Each set ends with what the examples add to the table's row, if anything.

**1. Ask questions and get the answers back.**

- "1. explain / 2. re-ask / 3. re-ask / 4. re-ask … summarizing questions requires re-asking or I don't see the context" [thwarter]
- "Decisions don't list questions clearly, re-state" [thwarter]
- "1. needs more detail / 2. yes / 3. yes, but ask questions before starting each draft / 4. yes" [thwarter]
- "… note: these compound numbered questions are confusing to follow." [Space Command]
- "proceed to finish phase 8. ask questions" [thwarter]
- "mock rule is to show it to human? then re-ask questions" [Not a Chef]

Covered. The examples add two things: the user often asks for questions as part of a task ("ask questions"), and the answers are terse (yes, a letter, "re-ask"), so each question must stand alone when its answer comes back. Both belong in the instructions' Q&A rules.

**2. Where things stand and what's next.**

- "what's next?" (4 times, in Space Command and scorekeep)
- "what's next to test?" [Space Command]
- "what's next, other than testing?" [Space Command]
- "what's next before release?" [Space Command]
- "where are we in our tasks? squash, summarize" [Not a Chef]
- "review the current plan, readme, requirements, and design. let's talk about where this project is, then what's next." [thwarter]

Covered. "What's next" is often paired with a squash (use case 5), so the two prompts may want to be one.

**3. Find items: search with filters.**

- "list open bugs" [warped-cards]
- "review TODO.md and list tasks we can complete" [Space Command]
- "are there any food related TODOs?" [Not a Chef]
- "what test checklist do we need for phase 18?" [Space Command]
- "what's on the list now? What's clearly missing?" [job-search-tools]

Covered. "Food related" is a topic, not a tag, so text search matters as much as the filters.

**4. Record finished work.**

- "All good, track this as complete." [job-search-tools]
- "let's call this fixed. I'll continue to monitor and test." [Space Command]
- "T237 confirmed fixed for all cases" [Space Command]

Covered, with a caveat: only these 3 prompts ask for a tick in words. The 61 ticks mostly came without one, after a session finished work or heard a test passed, so the tool's description, saying when to tick, matters more than a prompt.

**5. Squash, tidy and reorganize a plan.**

- "move phase 19 after phase 20" [Space Command]
- "squash plan, list next possible steps." [thwarter]
- "then update phase 5 objectives: move items out if they fit in a future phase or squash completed items." [thwarter]
- "review all TODOs and consolidate. Let's put together a plan.md if there is not one." [job-search-tools]
- "review progress, plan, bugs: squash, rationalize/review for quality + accuracy, and plan path to release" [Space Command]
- "review last month's log and carry over any incomplete task or research idea. I'll review this list before committing." [Not a Chef]

Mostly covered. The last one isn't: carrying open items from one log into the next (a month's log into the new month) is a move between files, not within a plan. Added to the row's writes as "carry open items into a new file".

**6. File a bug, task or idea.**

- "bug: resizing from the top edge shows the cursor change, but it's not possible to size from that edge. …" [Space Command]
- "add bug: … it should remove their best 2 hands I think." [warped-cards]
- "bug to track: player should be able to zoom and pan the maze to see other players" [warped-cards]
- "Let's add a task for us to create some test worlds, to test the engine and syntax. …" [thwarter]
- "… please add a task to convert the site to hugo …" [scorekeep]

Covered. "bug:" at the start of a prompt is the user's habit, and the instructions should say a session files it without asking where.

**7. Run and record hand tests.**

- "T178 looks good" [Space Command]
- "T155 --> go" [Space Command]
- "1. T190 checks out / 2. will test shortly / 3. next up / 4. roger that" [Space Command]
- "merge this down and I'll playtest tomorrow." [scorekeep]

Covered. Test results often arrive inside numbered answers to questions, so use cases 1 and 7 meet: an answer can pass a test.

**8. Hand a session one item.**

- "let's work on this: ␣⌘ Copy · in job-search-tools / … then ask questions, and outline a document that I can expand on." [job-search-tools]
- "what's this TODO refer to? ␣⌘ Copy · in job-search-tools / …" [job-search-tools]
- "lets work on bugs in order" [Space Command]
- "should we finish phase 5?" [thwarter]

Covered. "What's this TODO refer to?" is the case for returning the item's surroundings and spec pointer with it, which the row already reads.

**9. Set priority or focus.**

- "what's required for this task, and how important is it? …" [Space Command]

Thin. Of the matches I read, most were false positives: an app feature called a focus view, or testing the `#p0` block, so the table's 10 prompts overstate it. The row stands on the 7 priority edits in `BUGS.md` and the user's list of reads (`claude.md`, question 14), not on prompts.

**10. Learn Space Command's formats and rules.**

- "build a TODO.md file with a ranked list of human tasks that I'll work through, check with @"space-command commander" for format instructions (as we'll use space-command to work through it)." [job-search-tools]
- "work on "materials for every application" next, ask questions here (check with @"space-command commander" for question format)" [job-search-tools]
- "note this paste format differs from space command (see @"space-command commander" for details)" [job-search-tools]
- "check with @"space-command agent" for details on git usage and ensure everything is committed. also check about TODO format, and documentation conventions." [thwarter]

Covered. Every example routes through this repo's sessions, which is the teaching the MCP's instructions would replace.

**11. Snooze, posts, drafts, health.**

- "how is snooze supposed to work? is there a place to see snoozed tasks?" [Space Command]
- "how are snoozed items revived and resolved?" [Space Command]
- "commit and publish again, after reviewing the cauli post" [Not a Chef]

Covered. Both snooze prompts ask how the app works, not for a snooze, which supports keeping it last. The post prompt is a site deploy, not a Space Command write.
