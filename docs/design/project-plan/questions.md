# Project plan: questions

Every question waiting on Bruce, as of 2026-12-15, in one list. Where this differs from an Open list in [`brief.md`](brief.md), [`format.md`](format.md) or [`views.md`](views.md), this one is current. Part of [`project-plan/`](README.md).

To pick this up: answer by number ("1-7 yes" is enough where the recommendation is right). The sample the questions refer to is `format.md` › The format so far, and the latest mock is `../mocks/project-plan-r3.html` (`tools/preview-mocks.sh project-plan-r3.html`).

## Open

1. **Paths:** does a plain path on a lane heading (`BUGS.md`) mean the project's own file, with `~/` still meaning the home folder? Recommended: yes.
2. **Sources:** can a lane take a whole file or one heading of it (`PLAN.md › Phase 23`) for now, with folders and tags left for later? Recommended: yes.
3. **One item, two lanes:** if one lane takes a whole file and another takes one heading of it, does the lane with the heading get those items? Recommended: yes.
4. **Epics:** does an epic (a `PLAN.md` phase) always sit whole in one lane? Recommended: yes.
5. **Parking lots:** do `PLAN.md` › Future and › 2.0 candidates show as plain lists with no progress, rather than as epics? Recommended: yes.
6. **Not in a lane:** do open items in a file that no lane names get a faint row of their own, offering Add Lane…? Recommended: yes.
7. **The starter:** does the app suggest a `PROJECT.md` once per project with two or more task files, with Not Now holding it back until another task file appears? Recommended: yes.
12. **Owners and claims:** does the file name a lasting owner (`@` a person, lane or agent), while Space Command tracks who has a task right now? Recommended: yes (`format.md` › Answers after the commander's review has the reasoning). Bruce so far: to be decided, ideally both or either.
14. **Share… from the panel:** does it share whatever view the window last showed? Recommended: yes.
15. **Other share targets:** do Messages and Notes get the HTML report, and AirDrop the Markdown file? Recommended: yes.
16. **T288, the test box (a bug, not part of the plan):** should a click on a failed test go back to not run, so the box cycles not run, pass, fail, not run? Recommended: yes. It replaces question 27 of 2026-10-21 (`../tasks.md` › Clicks), and the fix waits on this.

## Waiting on others

- The warped-claude commander is asking Bruce, in its own session, whether Space Command for Claude Code owns the starter's template and skill, with `/commander:install` offering it (`brief.md` › From the warped-claude commander). Recommended: yes.

## Later

- Does the project plan belong in Space Command at all? Decided last, once the format settles (`brief.md`).

## Answered (Bruce, 2026-12-14)

- **8:** yes, `CLAUDE.md` › Sessions stays the source for agents' lanes.
- **9:** yes, milestones live in `PROJECT.md` where there is one.
- **10:** yes, a lane's own tasks are ones with no other home, or just more tasks.
- **11:** yes, exit boxes are outcomes only, though that may change.
- **13:** yes for now, phases match on their number alone.
