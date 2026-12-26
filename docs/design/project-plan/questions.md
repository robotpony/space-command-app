# Project plan: questions

Every question for Bruce, in one list; none is open as of 2026-12-25. Where this differs from an Open list in [`brief.md`](brief.md), [`format.md`](format.md) or [`views.md`](views.md), this one is current. Part of [`project-plan/`](README.md).

To pick this up: answer by number ("1-7 yes" is enough where the recommendation is right). The sample the questions refer to is `format.md` › The format so far, and the current mock is `../mocks/project-plan-r4.html` (`tools/preview-mocks.sh project-plan-r4.html`), which has questions 17-21 in its floating panel as 1-5.

## Open

None. The last round was answered 2026-12-25, below.

## Answered (Bruce, 2026-12-25)

1. **Paths:** does a plain path on a lane heading (`BUGS.md`) mean the project's own file, with `~/` still meaning the home folder? Recommended: yes.
   Answer: Yes. (Bruce, 2026-12-25)
2. **Sources:** can a lane take a whole file or one heading of it (`PLAN.md › Phase 23`) for now, with folders and tags left for later? Recommended: yes.
   Answer: Yes. (Bruce, 2026-12-25)
3. **One item, two lanes:** if one lane takes a whole file and another takes one heading of it, does the lane with the heading get those items? Recommended: yes.
   Answer: Yes. (Bruce, 2026-12-25)
4. **Epics:** does an epic (a `PLAN.md` phase) always sit whole in one lane? Recommended: yes.
   Answer: Yes. (Bruce, 2026-12-25)
5. **Parking lots:** do `PLAN.md` › Future and › 2.0 candidates show as plain lists with no progress, rather than as epics? Recommended: yes.
   Answer: Yes. (Bruce, 2026-12-25)
6. **Not in a lane:** do open items in a file that no lane names get a faint row of their own, offering Add Lane…? Recommended: yes.
   Answer: Yes. (Bruce, 2026-12-25)
7. **The starter:** does the app suggest a `PROJECT.md` once per project with two or more task files, with Not Now holding it back until another task file appears? Recommended: yes.
   Answer: Yes to the rule, but build it last. The format is tried by hand on one project first. (Bruce, 2026-12-25)
12. **Owners and claims:** does the file name a lasting owner (`@` a person, lane or agent), while Space Command tracks who has a task right now? Recommended: yes (`format.md` › Answers after the commander's review has the reasoning). Bruce so far: to be decided, ideally both or either.
    Answer: Both. The file names a lasting owner, and Space Command tracks who has a task now. Claims need an expiry and the engine, so they come after 1.0. (Bruce, 2026-12-25)
14. **Share… from the panel:** does it share whatever view the window last showed? Recommended: yes.
    Answer: Yes, with the view's name in the menu item. (Bruce, 2026-12-25)
15. **Other share targets:** do Messages and Notes get the HTML report, and AirDrop the Markdown file? Recommended: yes.
    Answer: Yes. Check early how Messages shows the report; if it arrives as a bare file, use plain text there. (Bruce, 2026-12-25)
16. **T288, the test box (a bug, not part of the plan):** should a click on a failed test go back to not run, so the box cycles not run, pass, fail, not run? Recommended: yes. It replaces question 27 of 2026-10-21 (`../tasks.md` › Clicks), and the fix waits on this.
    Answer: Yes. The cycle is `TestState.next`; the tooltip in `ItemRow.swift`, the help and the comments citing question 27 change with it. (Bruce, 2026-12-25)

From round 4 of the mock (numbered 1-5 in its panel):

17. **The panel's context:** is the last flag, the next one and "milestone 3 of 4" enough to place 1.0 in the plan? Recommended: enough.
    Answer: Yes, enough. (Bruce, 2026-12-25)
18. **The panel's lanes:** does it list only lanes with work in the current milestone, with the rest in one line? Recommended: yes.
    Answer: Yes. (Bruce, 2026-12-25)
19. **Track's flags:** do they stand at the end of their column, so Today falls inside the current one? Recommended: yes.
    Answer: Yes. (Bruce, 2026-12-25)
20. **Lanes by date:** does Lanes become the dated view, replacing round 3's milestone columns there? Recommended: yes.
    Answer: Yes. (Bruce, 2026-12-25)
21. **Other dated points:** which get a marker in Lanes: none yet, releases, or releases and snooze dates? Recommended: releases.
    Answer: Releases only. (Bruce, 2026-12-25)

Round 4's other choices, all three confirmed (Bruce, 2026-12-25; `views.md` › Round 4): Done since sits below the plan, Lanes switches between Dates and Now · Next · Later, and an epic in Dates is a chip that opens to its tasks.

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
