# The server: instructions, tools and recipes

What the server says to a session (its instructions, tool descriptions and prompts) and how the help presents it. Part of the [MCP server's design](README.md).

## The tool set

Not drafted yet; the last step before the build (`architecture.md` › Build plan, phase 1). It's drafted from [`use-cases.md`](use-cases.md) and [`requirements.md`](requirements.md), not guessed, since every tool's schema costs context in every session. Few broad tools or many narrow ones is still open.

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

How the help page and the server's prompts present the MCP (`brief.md` › Decided › How we present it). Each heading is an outcome. Each recipe gives the prompt to paste, the slash command the server ships for it, and what it reads and changes. The prompts start from the user's own (`use-cases.md` › Example prompts by use case), so they read the way the user types. Slash command names are placeholders until the tool set is settled; Claude Code puts the plugin's name in front (`/space-command:next`). Tags in a prompt are written as the user would type them.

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

8. The server's instructions: the formats, the Q&A rules and the conventions list (Conventions the instructions teach).
9. Tool descriptions and prompts, kept in step with the recipes page as one list.

**For developers** (coder): `integrations/claude-code/README.md` and its changelog, `CHANGELOG.md` entries, `CLAUDE.md`'s build notes for the launch switch and the relay's scripted test, and hand tests in `TESTING.md` for each phase.

**The demo world gets seeded completions (the user, 2026-12-07).** The completions log starts empty, so `tools/demo-world.sh` seeds a few weeks of finished items, dated relative to the run, and "recap my week" works as a Try these first recipe on the demo world.

