# Project plan: brief

What a project plan is, why, what's decided, and the first question of all: whether it belongs in Space Command. Part of [`project-plan/`](README.md).

## What it is

A plan for a project's work across the files it already keeps: swimlanes, milestones and epics, named in a `PROJECT.md` that sits on top of `PLAN.md`, `BUGS.md`, `TODO.md`, `TESTING.md` and the rest. A full view shows the whole plan; a briefer one fits the panel.

## Why

Space Command already reads `PLAN.md`, `BUGS.md`, `TODO.md` and `TESTING.md`, but only as separate lists. In this repo they've grown into one plan held together by hand:

- `PLAN.md` mixes the story (its preamble, › Path to release), the work (phases) and a parking lot (› Future, › 2.0 candidates).
- Phase numbers are names now, not an order (20 ran before 19; 24 and 25 run beside the rest). The order lives in › Path to release, which is a list of milestones.
- `TODO.md` › Release items repeats `PLAN.md` and drifts from it.
- The commander's lanes (app, web, content, qa…), each owning files, are a second axis that only `CLAUDE.md` knows.

## Does it fit in Space Command?

Not decided (Bruce, 2026-12-14): there's potential, and it will take a few sessions to iron out the format and parameters before that call. What would make it fit, or not:

- **For:** it's the same files Space Command already reads, with one more on top; the tag rules (line, block, file) already cover a lane heading's tag; the project page is a natural home for the brief view; the MCP could serve "what's next in my lane" to agents.
- **Against, or to watch:** a full window is a big change of scope for a sidebar app; another file to keep is a cost, and only worth it if it replaces hand-kept duplication (like `TODO.md` › Release items) rather than adding to it; most of Bruce's other projects keep only a `PLAN.md`.
- **Other homes, if it doesn't fit:** the format alone, as a convention agents follow (a skill or the MCP's formats prompt); a generated report page rather than a view in the app; a separate tool.

## Decided so far (Bruce, 2026-12-14)

- **Space Command sits on top of standard patterns; it never replaces them.** `PROJECT.md` doesn't take the place of `PLAN.md`, `BUGS.md` or any other file. It names the project's swimlanes and says what comes from where.
- **`PROJECT.md` can also hold its own tasks**, organized by swimlane, beside the files it points to.
- **Milestones are outlined in `PROJECT.md`.**
- **Phases are epics.** A `PLAN.md` phase is a body of work with an end, not a step in a sequence; milestones carry the order.
- **Two views to mock first:** a full window (or an HTML report, since it's wide and large) and a briefer sidebar view. See [`views.md`](views.md).
- **Planning gets its own folder** (this one), since the format will take a few sessions (Bruce, 2026-12-14).

## Open

- Does it fit in Space Command (above)? Decided last, once the format and views have had a few rounds.
- The commander's lanes: could `CLAUDE.md` › Sessions point to `PROJECT.md`'s swimlanes, so agents and the app read the same list? (Round 1, question 6; recommended: yes, later.) This repo would be the first real test.

## From the warped-claude commander (2026-12-14, recommendations, not decided)

Asked at Bruce's request who offers a starter `PROJECT.md`, after reading `format.md` › The format so far (f97faecc):

- **The starter:** Space Command for Claude Code holds the one template and the skill that writes it, since the format moves with the app's parser. `/commander:install` offers it when that plugin is enabled. Nothing is added there until the format settles.
- **Lanes:** `CLAUDE.md` › Sessions stays the source for agents' lanes (which agent owns which files, loaded into every session). Swimlanes group work by source, and only some match a lane. The starter reads Sessions to fill in owners. This runs against the direction in › Open above.
- **Clashes to settle in the format:**
  - Milestones repeat `PLAN.md` › Path in the commander's template: where `PROJECT.md` exists it holds them, and Path becomes a pointer.
  - A lane's own tasks can repeat another file's: a task lives in one file, and a lane holds only tasks with no other home.
  - Exit boxes can repeat phases: keep them to outcomes and leave the work to Needs.
  - An owner like `@space-command-qa` reads as a session, but lanes are background agents: let an owner be a lane's name, with the commander as the address.
  - Match a phase on "Phase 1" alone, so a renamed phase doesn't break Needs or a source.
  - A goal paragraph may end with a decision stamp, "(who, YYYY-MM-DD)".
