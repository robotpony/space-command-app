# Project plan

A plan for a project's work across the files it already keeps: a `PROJECT.md` naming swimlanes and milestones on top of `PLAN.md`, `BUGS.md` and the rest, with a full view and a brief one. Part of the [design log](../README.md). Exploring since 2026-12-14; whether it belongs in Space Command at all is still open, and the format will take a few sessions to iron out (Bruce, 2026-12-14). Tracked in `PLAN.md` › Future.

- [`questions.md`](questions.md): every question waiting on Bruce, in one list. Pick up here.
- [`brief.md`](brief.md): what it is, why, does it fit in Space Command, and what's decided. Start here.
- [`format.md`](format.md): the `PROJECT.md` format: sections, swimlanes and their sources, milestones, and the sample.
- [`views.md`](views.md): the full view and the sidebar view, round by round.
- [`../mocks/project-plan.html`](../mocks/project-plan.html), [`project-plan-r2.html`](../mocks/project-plan-r2.html), [`project-plan-r3.html`](../mocks/project-plan-r3.html), [`project-plan-milestones.html`](../mocks/project-plan-milestones.html) and [`project-plan-r4.html`](../mocks/project-plan-r4.html) (the current one): the mocks by round, each with its round's questions and Copy Answers.

Each file keeps its own decisions and its own Open list. Samples of `PROJECT.md` live in fenced blocks, not as files, so Space Command doesn't read their tags as this repo's tasks.

## Rounds

- **Round 1 (2026-12-14):** Bruce's answers on `PROJECT.md` (sits on top, holds its own tasks by lane, outlines milestones; phases are epics) and his swimlane sketch; the first mock (2d982cad), with 13 questions waiting.
- **Round 1 feedback (2026-12-14):** the mock looks good; milestones need a richer definition (a heading each, with a paragraph and data) and a visual track left to right with progress; try alternatives to lanes as rows.
- **Round 2 (2026-12-14):** milestone forms and a track, and five shapes for the full view (`mocks/project-plan-r2.html`, bc223db2). Answered the same day: milestones as headings with exit boxes, an owner, TOML for more metadata; `PROJECT.md` a known task file; shapes A, C and D kept, C first, and the report perhaps a command.
- **Round 3 (2026-12-14, `mocks/project-plan-r3.html`, 13579712, Share simplified in 467f4fd1):** all three shapes built, C and A as a switch with C first, D as the Share Progress command; TOML for milestone fields at the heading and at the file level, to compare.
- **Round 3 feedback (2026-12-14):** sharing simplified to the system share menu (email as HTML, Save As Markdown), with the view's filters deciding what's shared and no options. Bruce's full review of round 3 to follow.
- **Round 3's answers (2026-12-14):** no TOML (fields as a plain list), all four fields, owners for milestones and lanes (a person or an agent), lane headings without `#todo`, Share in all three places, three filters. `format.md` › The format so far holds the decided sample.
- **Milestones (2026-12-15, `mocks/project-plan-milestones.html`):** a small round on milestones and Today alone: flags, equal columns in Track, a true date scale tried in Lanes, and a panel that shows only now with its context. `views.md` › Milestones on their own.
- **Round 4 (2026-12-15, `mocks/project-plan-r4.html`):** round 3 and the milestones page in one, with the sample `PROJECT.md` brought up to the decided format. The current mock.
