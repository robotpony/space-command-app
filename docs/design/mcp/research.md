# Research

How Claude Code sessions already work with Space Command's files, from their transcripts (2026-12-05). The evidence behind [`use-cases.md`](use-cases.md). Part of the [MCP server's design](README.md).

## The plan

Before proposing tools, the MCP session studies how sessions already work with Space Command's files. Claude Code's transcripts are the source: `~/.claude/projects/<folder>/*.jsonl`, one per session, with prompts, tool calls and edits. Retention was raised to 365 days on 2026-12-04 (`cleanupPeriodDays` in `~/.claude/settings.json`), so nothing more ages out.

1. Ask the user which projects' transcripts are in scope before reading any.
2. Look for how sessions work with Space Command's files: edits to `PLAN.md`, `TODO.md`, `BUGS.md`, `TESTING.md` and design logs; tag use (`` `#todo` ``, `` `#p0` ``, `` `#snooze` `` and the rest); squashes and ticks; questions asked and how answers came back; places the user corrected a session's format or wording; repeated instructions about Space Command that a server could carry instead.
3. Write up patterns, counts and short paraphrased examples, never the transcripts' content. Raw notes stay out of the repo (`.build/` or the session's scratchpad).
4. Name the gaps the transcripts can't answer. Only those get new logging, added to the plugin later.

Transcripts hold everything the user and every session said. Reading them stays on this Mac, and nothing from them goes to an outside service.

## Findings (2026-12-05)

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


## Gaps the transcripts can't answer

1. Whether `sc writes` and `sc answers` run and print nothing, or never run. Claude Code doesn't record empty hook output.
2. How the user answers: in the Clipboard tab's Q&A card then Copy Answers, with Send to Session, or by typing into the chat. A pasted answer and a typed one look the same.
3. How often the user ticks or edits from the panel during a session. `writes.jsonl` keeps only a week, and the transcripts don't see it.
4. How long questions wait for answers, and how many are never answered.
5. Sessions in projects without the plugin, or on another Mac.

Decided 2026-12-05 (the user): the plugin logs every `sc writes` and `sc answers` run, empty ones included (gap 1), and the app counts how each questions copy is answered: Copy Answers, Send to Session, or not at all (gap 2). The tool set is drafted from the current data now, without waiting for that logging. Built in app 0.170.7 and plugin 0.3.1 (551cf709): `hooks.jsonl` and `questions.jsonl` in `~/Library/Application Support/Space Command/`, 30 days each, which also give wait times (gap 4). Fields: `claude.md` › Research logs, as built.

## What Claude Code allows (2026-12-20)

Checked by an agent against Claude Code's docs (code.claude.com/docs, mostly `mcp`, `hooks`, `sub-agents` and `channels`). It read them through a summarizing fetch, so check the wording before building on a point.

- **Names.** A plugin's tools are `mcp__plugin_<plugin>_<server>__<tool>`. A plugin skill is `/<plugin>:<skill>`. An MCP prompt is run by typing `/mcp__<server>__<prompt>`; whether a plugin's prompts get a longer name isn't documented.
- **Prompts are for the user to run.** Nothing documents Claude reading one by itself. It can load a plugin skill when it's relevant, and read an MCP resource through a tool.
- **Limits.** A server's instructions are cut at 4,096 characters. With tool search on (the default), only tool names and the instructions load at the start; descriptions load when a tool is looked up.
- **Which session.** An MCP server gets `CLAUDE_PROJECT_DIR`, and no documented session id or name. Hooks get `session_id`, and `session_title` at SessionStart and UserPromptSubmit when a title is set.
- **Which agent.** Subagents share the session's MCP connection. Hooks on their tool calls carry `agent_id` and `agent_type`; nothing documents the server being told.
- **Turning tools on and off.** An interactive session honours `list_changed`, so the write tools can come and go with the setting.
- **Failure.** Restarting a stdio server that exits isn't documented; Reconnect in `/mcp` is the way back.
- **Next prompt.** UserPromptSubmit also fires when a background agent reports back and when another session sends a message, so answers can arrive before the user types.
- **Channels** are still a research preview, and one from our own marketplace needs the development flag.
