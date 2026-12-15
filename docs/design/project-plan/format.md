# Project plan: the PROJECT.md format

The file's shape: its sections, how a swimlane names its sources, and how milestones tie to the work. A draft, to be ironed out over a few sessions. Part of [`project-plan/`](README.md).

## The draft

Four parts, in order:

1. **The title and a paragraph:** what the project is and what it's aiming for now (the story `PLAN.md`'s preamble tells today).
2. **`## Milestones`:** one checkbox line each, with a date if it has one, and the epics or lanes it needs. Ticked when it's reached.
3. **`## Swimlanes`:** one `###` per lane, with its sources and its own tasks.
4. Probably no `## Epics`: `PLAN.md`'s phases already are the epics.

## A swimlane, as Bruce sketched it (2026-12-14)

```markdown
## Swimlanes

### Inbound  #todo

- [ ] First inbound task

### Bugs `~/bugs.md` #todo

Plus all of:

- [ ] Another bug

### Next swimlane `~/somefile.md`
```

How this reads under the tag rules already in place:

- A `###` under `## Swimlanes` is a lane. Its heading's `` `#todo` `` covers the checkbox lines under it, as any tagged section does today.
- A file in backticks on the heading is a source: the lane holds that file's items, plus any written under the heading ("Plus all of:").
- A lane with no file holds only its own items (Inbound). A lane with a file and nothing under it holds only the file's items.

## The sample (round 1)

This repo's plan as of 2026-12-14, cut down, as `mocks/project-plan.html` shows it. It's kept in a fenced block, not as a file of its own, so Space Command doesn't read its tags as this repo's tasks.

```markdown
# Space Command

A native macOS sidebar that reads the plain Markdown a project already keeps. Version 1 is free, and in beta since 2026-12-08. Aiming now for 1.0: the beta’s fixes, the hand tests run, accessibility and the whole-app review, then the launch site.

## Milestones

- [x] Beta · 2026-12-08 · Phase 17, Phase 20, Phase 19
- [x] Downloads on GitHub · 2026-12-12 · Phase 27
- [ ] 1.0 · Phase 26, Phase 18, Phase 21, Phase 23, Bugs, Tests
- [ ] 2.0 · Phase 24

## Swimlanes

### Inbound #todo

- [ ] Redraw the agent map once the lanes settle
- [ ] Point CLAUDE.md › Sessions at these swimlanes #p2
- [ ] Try a PROJECT.md on w42

### Epics `PLAN.md`

### Site and help `PLAN.md › Phase 23` #todo

Plus all of:

- [ ] Retake the help shots for 0.175

### Bugs `BUGS.md` #todo

Plus all of:

- [ ] A bug report form for GitHub Issues

### Tests `TESTING.md`
```

Choices the sample makes, all open below: relative paths; a lane can take one heading of a file (`PLAN.md › Phase 23`); a milestone names a phase by the words before its "·".

## Milestones need more (Bruce, 2026-12-14, on round 1)

A one-line bullet per milestone is too thin. Likely a heading per milestone, with a paragraph and other data, the fields to be worked out (a target or reached date, what it needs, what done means). Round 2 drafts the form.

Round 2 drafts three forms (`mocks/project-plan-r2.html`): a `###` per milestone with a goal paragraph and optional Target, Reached, Needs and Done when, written as **A** a metadata line, **B** a short field list (recommended; plain bullets, so nothing reads as a task), or **C** exit boxes. Boxes under an untagged heading aren't tasks today, since `PROJECT.md` isn't a known task file; they would be if it became one (round 2, question 4).

## Round 2's answers on milestones (Bruce, 2026-12-14)

- **A milestone is a `###` under `## Milestones` with a goal paragraph** (question 1).
- **Its fields are Target, Reached, Needs, Done when, and an owner**, all optional (question 2: as drafted, plus Owner).
- **Form C: done-when as exit boxes** (question 3), not the recommended field list. The boxes are the milestone's own work, ticked like any task.
- **`PROJECT.md` is a known task file**, so its boxes need no `` `#todo` `` (question 4). C's exit boxes count as tasks.
- **Reached is a date the app offers to write (Mark Reached), never written unasked** (question 5).
- **TOML, as Hugo uses it, if more metadata is needed** (Bruce, 2026-12-14). Where it goes is open: one front matter block at the file's top with a table per milestone, or a small fenced `toml` block under each milestone's heading.

## TOML for milestone fields, to explore (Bruce, 2026-12-14)

A suggestion, not a decision: a milestone may have a few very specific fields that aren't plain content, and TOML reads well and is easy to edit. Bruce leans to a small block at the heading level, beside its milestone, but a block for the whole file is valid too; round 3 shows both. It may not be the right way; it's worth exploring.

Round 3 compares them (`mocks/project-plan-r3.html`): both TOML versions hold `owner`, `target`, `reached` and `needs`, with the goal and exit boxes kept as Markdown. Per heading keeps fields beside their prose, Mark Reached writes one line inside its own milestone, edits merge best, and a bad line breaks one milestone only; the cost is a few small code blocks. Front matter puts fields far from their headings, writes at the top, conflicts more, and one bad line stops the whole block; `+++` TOML shows as plain text in GitHub and Obsidian. No TOML reads easiest but gives the app no dates or lists it can trust.

## Round 3's answers (Bruce, 2026-12-14)

- **No TOML** (question 1). A milestone's fields are a plain `- Key: value` list under its heading, against the mock's recommendation of a block per heading. TOML stays a thought for later, if fields outgrow the list.
- **All four fields** (question 2): Owner, Target, Reached and Needs, as that list. Dates are written ISO (`2026-12-14`) so the app can read them; a value it can't read is shown as written, never guessed.
- **An owner is a person or an agent mention** (question 3), and **lanes get an owner too**, as a mention on the lane's heading (question 4), matching the commander's lanes.
- **Lane headings drop `` `#todo` ``** (question 5), since `PROJECT.md` is a known task file.

## The format so far (after round 3)

What's decided, in one sample. Owners are illustrative; 1.0's target is invented.

```markdown
# Space Command

A native macOS sidebar that reads the plain Markdown a project already keeps. Version 1 is free, and in beta since 2026-12-08. Aiming now for 1.0.

## Milestones

### Beta

The first free build, downloadable with no key, signup or expiry.

- Owner: Bruce
- Target: 2026-12-08
- Reached: 2026-12-08
- Needs: Phase 17, Phase 20, Phase 19

- [x] A notarized build shipped by tools/release.sh
- [x] The download page live

### 1.0

The first release that isn't a beta: the beta's fixes, the hand tests run, accessibility and the whole-app review, then the launch site.

- Owner: Bruce
- Target: 2027-01-15
- Needs: Phase 26, Phase 18, Phase 21, Phase 23, Bugs, Tests

- [ ] BUGS.md › Open is empty
- [ ] Every hand test passed on one build
- [ ] Accessibility and the whole-app review done
- [ ] The launch site live, with /changelog/ by release

### 2.0

The MCP server, so Claude Code sessions read and write the plan through Space Command.

- Owner: @space-command-app
- Needs: Phase 24

- [ ] The MCP server ships in the plugin
- [ ] Recap and Send to Agent work on the demo world

## Swimlanes

### Inbound @space-command-commander

- [ ] Redraw the agent map once the lanes settle

### Epics `PLAN.md`

### Site and help `PLAN.md › Phase 23` @space-command-web

- [ ] Retake the help shots for 0.175

### Bugs `BUGS.md` @space-command-qa

- [ ] A bug report form for GitHub Issues

### Tests `TESTING.md`
```

How it reads: a milestone's plain bullets are its fields (never tasks, having no box); its boxes are its exit list, counted in its progress; Mark Reached adds `- Reached: <date>`. A lane's heading carries its source in backticks and its owner as a mention; its boxes are its own tasks beside the source's.

## Answers after the commander's review (Bruce, 2026-12-14)

Numbered as asked in the session; 1-7 are still open.

- **`CLAUDE.md` › Sessions stays the source for agents' lanes**; the starter fills in lane owners from it (8).
- **`PROJECT.md` holds the milestones where it exists**, and `PLAN.md`'s path section becomes a one-line pointer (9).
- **A lane's own tasks are ones with no other home, or simply more tasks** beside its source's (10). Nothing is written twice.
- **Exit boxes are outcomes only**, with the work left to Needs; this may change (11).
- **Needs and lane sources match a phase on its number alone** ("Phase 23"), so a rename doesn't break them; yes, for now (13).
- **Owner is still to be decided, ideally a person, a lane or an agent** (12). Bruce's test for it: if agents pull and update their own work, how is that managed?
  - *The commander's proposal, not decided:* the file keeps the lasting owner, always written `@name`, where the name is a person (`@bruce`), a lane (`@qa`) or a lasting session (`@space-command-commander`). Who has a task right now is a claim, kept by the engine as the MCP already plans ("with <agent>", Take Back), never written to the file. An agent is briefed with its lane's name, asks for that lane's next open item, claims it, and ticks it. The MCP's `find` would need a lane or owner filter, and a claim would need to carry the lane's name, since background agents may share their commander's connection (to check).

## Open

From round 1's questions (`mocks/project-plan.html`, numbered for that round), each with the mock's recommendation:

- **Paths (1):** a plain relative path is the project's (`BUGS.md`); `~/` means home, as everywhere else. Bruce's sketch used `~/bugs.md`, probably meaning the project's root. Recommended: relative for the project.
- **Sources (2):** whole files and a single heading now; folders (`docs/help/`) and tags later. Recommended: yes.
- **One item in two lanes (3):** the narrower source wins (a lane on `PLAN.md › Phase 23` takes it from a lane on `PLAN.md`), and a tag never moves a line. Recommended: yes.
- **Milestones and the work (4):** A, a milestone lists its epics and lanes; B, items carry a tag like `` `#milestone/1.0` `` (after `` `#snooze/<date>` ``). Recommended: A.
- **Epics across lanes (5):** an epic sits whole in one lane. Recommended: one lane.
- **Ticking a milestone (9):** the user ticks it; the app offers once everything it names is done, and never ticks it itself. Recommended: yes.
- **Parking lots (12):** `PLAN.md` › Future and › 2.0 candidates are parking lots, not epics. Recommended: yes.
- **The starter (13):** offered once per project with two or more task files; Not Now holds it back until another task file appears. Recommended: yes.
- **Where TOML goes (round 2; set aside by round 3's No TOML):** front matter for the whole file (`+++` … `+++`, a `[milestones."1.0"]` table each, as Hugo reads it), or a fenced `toml` block under each heading, kept beside its milestone. Code-block safety means tags inside either are never items.
- **Owner:** a name, an agent (`@space-command-app`, as round 8 of the MCP writes agents), or both? Does a lane get an owner too?
