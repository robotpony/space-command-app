# Playtest checklist

Decisions to try in the running app before they're settled. Tick one once it's been tried, and note what changed. Findings that are bugs go in `BUGS.md`; design changes go in the [design log](README.md), in the file for their area.

## Waiting on the tabs

- [ ] Undo refusal out of view: the app switches to the row's view. If the jump feels abrupt or loses your place, try showing the refusal where you are, naming the file, with a way to go to the row. Needs the Tasks tab (Phase 7).
- [ ] Live URLs for View on site: built from the site's `baseURL` and permalink config, without running `hugo`. Check them against real sites. Needs the Posts tab (Phase 11).
- [x] "Review Complete" on project review: renamed Hide (2026-10-17). Nothing better came up.
- [ ] Menu bar click default: does a click on the mark more often want the tray's Today drop-down or the panel? The answer sets the default for the click setting (Future in `PLAN.md`). Waits for the tray, which is out of scope for now (Future in `PLAN.md`).
- [ ] Clipboard hotkeys: which transforms get a default, and whether ⌘V should paste the barest form (plain). Needs the Clipboard tab (Phase 13).
- [ ] `#focus` chips on rows: shown again since focus went per group (2026-10-17). Does the chip help find a group's other focus items, or is it noise beside the card? Needs Phase 10.
- [ ] Today's focus ranking: yesterday's focus, priority, and group activity. Check the order picks what you'd pick. Needs Phase 10.
- [ ] The once-a-day focus prompt: helpful or nagging, per group and in Today. Needs Phase 10.
- [ ] Projects tab scope menu: All projects, then each granted folder as a filter on the board. Too verbose, or does it match how you lay out your folders? Needs Phase 12.

## Ready now

- [ ] Asking before creating TODO.md: does the question help, or should + just create it? Needs the + on group lines (Phase 8).

- [ ] "Since Oct 8th · files changed": news with nothing to count still gets a line and Hide, so the board name can be cleared (0.28.1). Does it read well, or is it noise?

- [ ] Tracked flags: once Add Task covers a missing file, should the flag stay as "tracked in TODO.md" or go away until the task is done? Ask again after trying it (2026-10-17). Needs Add Task on flags.

- [ ] Roll-off, as built (0.27.0): finished items stay in every list (Today, All tasks, each project) while they were first seen done today or yesterday, then drop out; older done work is found through ⌘F and the Since card. Check the delay feels right; if not, try a few days, the end of the next working day, or the project's own pace.

- [ ] Finished rows from yesterday: should they sink to the bottom of their section, or stay in place? Undecided; needs more playtesting. As built (0.27.0), they stay in place, struck through.

- [ ] Progress line in project scopes: kept (decided 2026-10-17). It sits under the focus card, above the health and `PLAN.md` card. Check whether the two bars read clearly together, and adjust the order, spacing or styling if they don't.

- [x] A click on an open task shows its actions (the tier strip), not the file. Confirmed 2026-10-17: it tests well. Return, the right-click menu's Open and the section's → still open the file.

- [ ] The daily focus prompt on every tab (Select a #todo jumps to Tasks › Today): the user wants to encourage as much focus as possible, so check it helps rather than nags.

- [ ] Finishing a focus offers the next one: is the candidate order right (another `#focus` in the group, the next-ranked focus elsewhere, then the next item in the list), and is one offer enough?

- [ ] Three tabs, decided 2026-10-17 and queued for the coder; playtest it in the app once built (spec in `panel.md`). History: fewer tabs (`mocks/tab-merge.html`, 2026-10-17): Ideas as a filter inside Tasks (the scope menu's lower half picks Tasks, Ideas or both), then Projects inside Tasks too (All projects is the board, as a Tasks scope). It would free header room for the scope name. Open questions: where the Projects board's granted-folder filters go, and whether Today's ideas need their own recency rule. The user prefers three tabs (Tasks, Posts, Clipboard) as cleaner (2026-10-17). The Tasks menu carries the old tab icons, to tell groups from filters: the folder on All projects, a health dot on each project, ☑ and the bulb on the Tasks and Ideas filters. Answered 2026-10-17: Ideas is a filter in the scope menu; the board's granted-folder filters go, and ⌘F on the board covers folders; Today and All tasks get icons too (a sun, a list); keep 380 pt with the merge. The mock's menu is only a guide to size: settle its spacing in the app, against a native `NSMenu` with item images. Today's ideas (confirmed 2026-10-17): `#p0`/`#p1` ideas, plus ideas first seen in the last two days, judged by the line, not the file (idea files are running notes); snoozed ideas stay out, and ideas that exist at upgrade count as older. Try the mock first; deferred for the app until playtest.

- [ ] Clicking the menu bar mark while the panel is open hides the panel; the next click opens the tray.
