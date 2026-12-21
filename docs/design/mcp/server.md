# The server: instructions, tools and recipes

What the server says to a session (its instructions, tool descriptions and prompts) and how the help presents it. Part of the [MCP server's design](README.md).

## The tool set

Drafted 2026-12-12 by the commander, from the decisions in round 8 (`../claude.md`, questions 209–229). Approved by the user the same day, with the three points below settled (round 9, questions 230–232). Tool names are placeholders; from a plugin, Claude Code shows them as `mcp__plugin_space-command_space-command__status` and so on ([`research.md`](research.md) › What Claude Code allows).

### What a session acts on

Three things, each with a handle:

- **Items**: tasks, ideas, principles, bugs, `` `#triage` `` items and hand tests. A bug is an item of kind bug; a hand test is an item with a test state (not run, pass, fail). They're filters, not tools of their own.
- **Sections**: a heading and what's under it. A plan's phases are sections.
- **Files**: named by path, for carrying items into a new file, and as a filter.

A handle is an opaque string the server returns (an item's or heading's Core `Anchor`, with its line as a hint; `architecture.md`). A session passes it back unchanged. A write whose handle no longer finds exactly one line is refused with the reason, and the session reads again.

"Here" is the session's own project, the git folder it runs in. Every tool takes `project`: omitted, it's here; `all` is every granted folder, here first; a name or path is that project.

### The tools

Seven, four reading and three writing. With writes off in Settings, the three write tools aren't registered (requirement W3, proposed), and `status` says writes are off.

| Tool | Takes | Returns | Use cases |
|---|---|---|---|
| `status` | `project` | The current phase (the focused phase, else the first with open items, and which rule chose it) with its open items; open bugs; untested and failed hand tests; the focus; edits made from the panel lately; anything waiting on this session: tasks sent to it and answers to its questions | 2, 13 |
| `find` | `text`; filters `project`, `kind`, `file`, `section`, `status` (open, done), `priority`, `snoozed`, `test` (not run, pass, fail); `sections` (return matching sections instead of items); `limit` | Items, or sections, each with its handle, text, kind, status, priority, project, file, line and section | 3, 8 |
| `read` | `handle` | An item: its lines as written, file, section, the lines around it, and the links and paths it points to (its spec). A section: its heading, its items with handles, and counts open and done | 7, 8 |
| `ask` | `questions` (each: number, text, and an answer shape: yes or no, a choice with its options, or free text); `about` (a handle, optional) | That they're posted. Answers arrive on the session's next prompt (`sc answers`), by number | 1 |
| `update` | `changes`: a list, each a `handle` and one of complete, reopen, priority (`#p0`–`#p4` or none), snooze (until a date, or none), unsnooze, focus, unfocus, pass, fail, untested; pass and fail take a `note` | A result per change: the new handle, or refused with why (missing, ambiguous, doesn't apply, writes off) | 4, 7, 9 |
| `add` | `kind` (task, idea, bug, test); `text`; `project`, `file`, `section` and `priority`, all optional; `confirm` | The new item's handle and where it went. If a near match exists and `confirm` isn't set, nothing is written and the matches come back, so the session asks the user | 6, 7 |
| `reorganize` | `action`: squash (a section or file's done items), move (an item or section, before or after a handle, or into a file), or carry (a file or section's open items into another file); the handles and target | The handles changed, as one logged write per file | 5 |

What Core has, checked against the code on 2026-12-20: `update` maps to `Mutation` (complete, reopen, setPriority, snooze, focus, setTest), squash to `PhaseSquash` (a phase, not yet any section or file), and `find` and `status` start from the index's queries. `add` starts from `NewTask`, which writes tasks only: placing bugs, ideas and tests, and the near-match check, are new. So are `reorganize`'s move and carry: `BlockMover` only moves a `###` bug between open and fixed sections. Section handles are new too, since an `Anchor` names an item's line.

Later phases add `review` (a file or link, a title and its questions, written as a `` `#review` `` task; phase 5) and `recap` (a period and project, read from the completions log; phase 6). A task sent from the panel needs no tool of its own: it shows in `status`, and the agent ticks it with `update`.

### Where `add` puts things

Version 2 follows the generic file shapes only (question 213). Decided (the user, 2026-12-12, question 230):

| Kind | Goes to | With no such file |
|---|---|---|
| bug | `BUGS.md` (or `ISSUES.md`), in its first section of open items | Asks to create `BUGS.md` |
| task | `TODO.md`, or the current phase in `PLAN.md` when the session names a phase | Asks to create `TODO.md` |
| idea | `IDEAS.md`, else `TODO.md` tagged `` `#idea` `` | Goes to `TODO.md` |
| test | `TESTING.md`, under the section named | Asks to create `TESTING.md` |

`file` and `section` override it. A project's own rules (a test's steps in `TESTING-STEPS.md`, a fixed bug moved to › Fixed with its version) aren't the server's: the agent makes those edits itself, following the project's `CLAUDE.md`.

### Instructions and prompts

The instructions stay short, since they load into every session (question 217), and Claude Code cuts them at 4,096 characters:

1. What Space Command is, and that "here" is the session's git folder.
2. Call `status` when starting work or asked what's next.
3. Use `find` instead of `grep` on task files: it applies the tag rules (code blocks, aliases, line, section and file levels).
4. Change task state (tick, priority, focus, a test's result, a new item) only through the tools; write prose (specs, rewording) as file edits; never both for one change (question 212).
5. Tick an item once its work is done or its test has passed, without being asked.
6. Ask the user questions through `ask`, following the Q&A rules, and carry on.
7. The conventions list (below).
8. Read the `formats` prompt before writing a new task file or a project's first plan.

Prompts: `formats` (Space Command's file formats and tag rules in full, read on demand), and one per recipe below.

### Results past a limit, and every project

- **`find` doesn't page (the user, 2026-12-12, question 231).** Past `limit`, it says how many more matched, and the session narrows the search.
- **`status` across projects (question 232).** With `all`, it summarizes only the projects with something waiting (open items in a current phase, failed tests, sent tasks, answers), here first.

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

How the help page and the server's prompts present the MCP (`brief.md` › Decided › How we present it). Each heading is an outcome. Each recipe gives the prompt to paste, the slash command the server ships for it, and what it reads and changes. The prompts start from the user's own (`use-cases.md` › Example prompts by use case), so they read the way the user types. Slash command names are placeholders until the tool set is settled; the `/space-command:next` form is a plugin skill's; an MCP prompt's is `/mcp__…__next` ([`questions.md`](questions.md), question 2). Tags in a prompt are written as the user would type them.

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

`/space-command:ask`. Reads: your answers, once you've answered in the panel. Changes: nothing in your files; the questions appear under the project and at the top of Today, to answer in place.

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

`/space-command:squash`. Reads: finished items by phase or section. Changes: folds a phase's finished items into one "Done (squashed)" line, moves items and phases, and carries open items into a new file, as one logged write per file.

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

`/space-command:setup`. Reads: the `formats` prompt. Changes: the new file. This replaces the briefs the commander sends other projects' sessions today (use case 10).

### Learn how it works

```
how does snooze work? is there a place to see snoozed tasks?
```

No slash command: the server's instructions explain the app, and the session answers from them, with what's snoozed in this project. Changes: nothing.


## Documentation

What the MCP needs written, and who writes it (proposed, 2026-12-07).

**Help and site** (content session):

1. The recipes page, sorted by outcome, with Try these first and the privacy statement (`brief.md` › Decided › How we present it).
2. A reference of the tools, the only place they're listed.
3. Setup: the plugin zip's steps grow to cover the server, the Login Items approval and checking it's connected.
4. Send to Agent and review requests, in the Tasks and Today help, since they're panel features.
5. The `` `#review` `` tag in the tag help, and the review-file line for `.spacecommand.toml`.
6. Troubleshooting: the engine isn't running, a write refused because its line changed, writes off.
7. The privacy page names the engine process and the completions log, beside `hooks.jsonl` and `questions.jsonl`.

**In the product** (drafted by the MCP session, built by the coder):

8. The server's instructions (the Q&A rules and the conventions list), and the `formats` prompt with the file formats in full.
9. Tool descriptions and prompts, kept in step with the recipes page as one list.

**For developers** (coder): `integrations/claude-code/README.md` and its changelog, `CHANGELOG.md` entries, `CLAUDE.md`'s build notes for the launch switch and the relay's scripted test, and hand tests in `TESTING.md` for each phase.

**The demo world gets seeded completions (the user, 2026-12-07).** The completions log starts empty, so `tools/demo-world.sh` seeds a few weeks of finished items, dated relative to the run, and "recap my week" works as a Try these first recipe on the demo world.

