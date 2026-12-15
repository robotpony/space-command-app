# Project plan

A plan for a project's work across its files: swimlanes, milestones and epics, read from a `PROJECT.md` that sits on top of the files a project already keeps. Exploratory since 2026-12-14; nothing is decided for the app yet, and the UX is worked out as we go, starting with mocks.

## Why

Space Command already reads `PLAN.md`, `BUGS.md`, `TODO.md` and `TESTING.md`, but only as separate lists. In this repo they've grown into one plan held together by hand:

- `PLAN.md` mixes the story (its preamble, › Path to release), the work (phases) and a parking lot (› Future, › 2.0 candidates).
- Phase numbers are names now, not an order (20 ran before 19; 24 and 25 run beside the rest). The order lives in › Path to release, which is a list of milestones.
- `TODO.md` › Release items repeats `PLAN.md` and drifts from it.
- The commander's lanes (app, web, content, qa…), each owning files, are a second axis that only `CLAUDE.md` knows.

## Decided so far (Bruce, 2026-12-14)

- **Space Command sits on top of standard patterns; it never replaces them.** `PROJECT.md` doesn't take the place of `PLAN.md`, `BUGS.md` or any other file. It names the project's swimlanes and says what comes from where.
- **`PROJECT.md` can also hold its own tasks**, organized by swimlane, beside the files it points to.
- **Milestones are outlined in `PROJECT.md`.**
- **Phases are epics.** A `PLAN.md` phase is a body of work with an end, not a step in a sequence; milestones carry the order.
- **Two views to mock first:** a full window (or an HTML report, since it's wide and large) and a briefer sidebar view. The full view is a big change of scope, so it starts as an exploration.

## A swimlane, as Bruce sketched it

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

## Draft contents of PROJECT.md (to talk over)

1. **The title and a paragraph:** what the project is and what it's aiming for now. This is the story `PLAN.md`'s preamble tells today.
2. **`## Milestones`:** one line each, with a date if it has one, and the epics or lanes it needs (beta, 1.0, 2.0). Ticked when it's reached.
3. **`## Swimlanes`:** as above, one `###` per lane, with its sources and its own tasks.
4. Maybe **`## Epics`**, if epics need a home beyond `PLAN.md`'s phases. Possibly not: the phases already are epics.

With no `PROJECT.md`, nothing changes; the app could offer a starter built from the files it finds (a lane per known task file), as a suggestion.

## Open

- **Paths on a lane:** in the sketch, `~/` probably means the project's root, but everywhere else it means the home folder. A plain relative path (`BUGS.md`) for the project and `~/` for home?
- **Finer sources:** can a lane take part of a file (`PLAN.md` › Phase 26), a folder (`docs/help/`), or a tag (every `` `#web` `` item)?
- **One item in two lanes:** does a lane that pulls in a whole file claim all of it, or can a tag on a line move that line to another lane?
- **Milestones and items:** does a milestone list its epics, or do epics and items name their milestone (a tag like `` `#milestone/1.0` ``, after `` `#snooze/<date>` ``)?
- **Epics across lanes:** does an epic sit inside one lane, or can its items fall in several (Phase 23's site and help work)?
- **The commander's lanes:** could `CLAUDE.md` › Sessions point to `PROJECT.md`'s swimlanes, so agents and the app read the same list?
- **The full view:** a window in the app, or a report page (Preview could serve it)?

## Mocks

- `mocks/project-plan.html` (round 1, 2026-12-14, 2d982cad): a sample `PROJECT.md` for this repo beside the sidebar (a plan card on the project page: the current milestone, then a row per lane), the full view (a window, lanes as rows, cut by milestone or by Now · Next · Later, epics as cards), and the no-`PROJECT.md` case (lanes by file, a starter offered); 13 open questions for this round, waiting on Bruce. `?theme=dark|light`, `?file=none`, `?cut=nnl` open it in a state.
