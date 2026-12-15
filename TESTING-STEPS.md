# Testing steps

The steps behind each test in [`TESTING.md`](TESTING.md), in the same order, under the same number. Tick and fail tests there; this file has no boxes, so it stays out of the task lists.

How to run a test:

1. Run `/reset-tests` to rebuild `~/projects/test`.
2. Run `/debug` to build and launch the app on your folders.
3. Follow the steps below.
4. In Space Command's Show › Tests, click the test's box: passed, then failed. If there's something to say, add an indented `Result:` line under the test in `TESTING.md`.

A finding that's a bug goes in `BUGS.md`. A design question goes to the commander. Decisions to try out over time stay in `docs/design/playtest.md`.

After any test that writes (ticks, snoozes, focus), run `git status` in the folders you touched, and revert what you don't want.

Some older steps have drifted since they were written (a setting moved, a row now the edit card): follow what the step means, and note the drift in a `Result:` line.

## Reading and writing files

### T288. Clicking a failed test box goes on to not run

Since 0.175.3 (fails before the fix). Run `/reset-tests`, then `/debug`, and test on your own copy. Uses `~/projects/test/test-rounds/` (its `TESTING.md` has T2 and T3 already failed, T4 not run).

1. In test-rounds' scope, pick Show › Tests. Click T4's box: passed, `[x]`. Click again: failed, `[ ] … #fail`.
2. Click it once more. It should go back to not run, `[ ]` with no `#fail`, and the tally follows. Today it goes to passed, so only a hand edit or ⌥-click clears it.
3. Keep clicking: not run, passed, failed, not run, going round with no way to get stuck.
4. Click T3's box (`[!]`): it goes to not run too, and the file's `[!]` becomes `[ ]`.
5. ⌘Z after each click puts the line back, and ⌥-click still fails a test in one go, or clears a fail.

### T274. Callout tasks, numbered boxes, and a folder renamed while closed

Since 0.173.8. Run `/reset-tests`, then `/debug`. Uses a scratch note and `TODO.md` in `~/projects/test`.

1. In the note, write a heading tagged `#todo`, then `> [!tip]` and `> - [ ] Water plants` under it. Tasks lists Water plants; tick it, and the file reads `> - [x] Water plants`.
2. Add `> ` + three backticks, `> - Example #todo`, and a closing `> ` + three backticks. Example isn't listed.
3. In `TODO.md`, write `1. [ ] First` and `2. Just a step`. First is listed; Just a step isn't.
4. Quit Space Command. Rename `~/projects/test` to `~/projects/test-moved`, add a task line to a file in it, and run `/debug` again. The new task is listed. Quit, rename it back, and run `/debug`.

### T271. A watched folder that can't be read keeps its tasks

Since 0.173.5. Run `/debug-test --folder ~/projects/test` (a fresh index and settings).

1. Note a finished task on Today (it shows with its finished date).
2. Run `chmod 000 ~/projects/test/<a subfolder holding that task's file>`. Wait a few seconds: the task is still listed.
3. Run `chmod 755` on it again. The task is still there, with the same finished date.
4. While it runs, rename `~/projects/test` to `~/projects/test-away` and wait a few seconds: test's tasks are still listed.
5. Rename it back. Its tasks are still there, and finished ones keep their dates.

### T270. Squash waits for an open item nested under a done one

Since 0.173.3. Run `/reset-tests`, then `/debug`. Uses a scratch `PLAN.md` in `~/projects/test`.

1. Write a phase with `- [x] A`, then an indented `- Still to do` with a `#todo` tag under it, then `- [x] B`. Tasks shows the phase without Squash Phase.
2. Tick the nested task. Squash Phase is offered; its preview reads `Done (squashed): A; B`.
3. Add a second phase with two earlier squashed lines, each with its own note (`Done (squashed; 0.1; in full with \`git show a:PLAN.md\`): a`), plus `- [x] c`. Its preview keeps both notes, in order.
4. In `TESTING.md`, tag a test line with `#fail` and then `#todo`, and tick it in Show › Tests. The box is ticked, the fail tag gone and the todo tag reads todone; the app keeps running.

### T173. Every in-place write uses the edit card

Since 0.145.0. Uses `edit-card/`, `edit-card-no-todo/` and `hugo-site/`.

1. In `edit-card`'s scope, click the group's +: a card reads "New task in TODO.md › Top of file ▾", the field has the keyboard, and the faint line says where it goes. Click the destination: the sections and Top of file. Pick Errands: the faint line follows.
2. Type a long task: the field wraps and grows. Return: it's written under Errands and the card closes. +, type, ⌘Return: written, and the card stays for the next. Esc closes it.
3. In `edit-card-no-todo`'s scope, + then type and Return: the faint line asks "edit-card-no-todo has no TODO.md. Create it, with this task?" and the verb reads Create TODO.md. Cancel goes back to the text.
4. In `hugo-site`'s scope on Posts, + on Drafts: "New post in hugo-site › posts ▾", "Makes content/posts/….md as a draft, with hugo new." Type an existing post's title: the field rings Amber, the line says it's already there, and Return does nothing.
5. On a post's detail, + on its tasks: "New task in <post> › Top of the post ▾", then Add Task.
6. On Clipboard in `edit-card`'s scope, copy a line, then Add as Item: "New task in … › TODO.md ▾", Task | Idea on the foot's left; pick Idea and the verb reads Add Idea. Save as Reference: "Save in edit-card › REFERENCE.md", what it adds, and Create REFERENCE.md since there's none yet. In All copies with two folders, the destination picks the folder.
7. On Tasks in `edit-card`, TESTING.md's New Round: "New round of TESTING.md", the version from CHANGELOG.md (0.2.0) in the field, Clear Result lines and the failure to log, then New Round. ⌘Z puts it back.
8. Throughout: are the card's sizes, the field's growth and the faint line easy to read? Note what to tune.

### T136. ⌘Z undoes in order, squashes included

Since 0.130.1. Run `/debug`, and open Tasks on a project with finished rows.

1. Right-click a section and pick Squash Done: the notice reads "Squashed N done tasks".
2. Tick an open task.
3. Press ⌘Z: the tick comes undone, and the squashed rows stay away. The notice is still there.
4. Press ⌘Z again: the squashed rows come back, and the notice goes.
5. Squash Done again, then tick a task, then click the notice's Undo: the squashed rows come back, and the tick stays.
6. On Clipboard, Squash Clipboard Copies, then remove one copy from its right-click menu. Press ⌘Z: that copy comes back first. Press ⌘Z again: the squashed copies come back, and the notice goes.

### T172. Squash a finished phase

Since 0.145.0. Uses `squash-phase/`.

1. In `squash-phase`'s scope on Tasks, open Phase 2 · Build and tick "Tidy the last screen": the phase's count reads "Squash…" in Sage.
2. Click Squash…: a card opens under the phase line, "Squash Phase 2 · Build into one line", with "Done (squashed): Make the first pass; Wire up the second pass; Check it against the sketch; Tidy the last screen" to edit, "Replaces 4 done lines in PLAN.md. The heading and its text stay." and Cancel · Squash. Nothing is written yet.
3. Esc: the card closes and `git -C ~/projects/test/squash-phase diff` is empty. Open it again, edit the line, then press Return: PLAN.md has one ticked line with your text where "Make the first pass" was; "Built in small steps." and the heading stay. "Squashed Phase 2 · Build into one line" shows with Undo.
4. The notice's Undo: the four lines are back. Squash again, then ⌘Z: the same, and the notice goes.
5. Open "✓ 1 phase done", right-click Phase 1 · Sketch › Squash Phase…: the line starts "Done (squashed): the first sketches; a name; Rough out the panel; Pick the colours". Squash: "Try it on paper" and its note go with their parent. Right-click it again: no Squash Phase… (one done line left).
6. Phase 3 · Ship, with open tasks, has no Squash… and no Squash Phase….

### T135. The squash notice

Since 0.130.0. Run `/debug`. Set Settings › Tasks › Clear finished items to 5 minutes for steps 1–3.

1. Tick two tasks on Tasks, then wait five minutes with the panel open. When they roll off, a line above the list reads "Squashed 2 done tasks", with Undo and ✕, and a small ring that empties over a minute. After the minute, the line goes.
2. Tick a task, then hide the panel for more than five minutes. Open it: the notice shows, with its ring full, and starts its minute now.
3. While a notice shows, hover over it: the ring stops. Move away: it runs on.
4. Right-click a section with finished rows and pick Squash Done: "Squashed N done tasks". Click Undo: the rows come back and the line goes.
5. Squash Done again, then press ⌘Z: the same. Squash twice within the minute: the count adds up, and the ring starts full again.
6. On Clipboard, ⋮ › Squash Clipboard Copies: "Squashed N copies". Press ⌘Z: they come back.
7. Set Settings › General's squash for copies short, and wait: "Squashed N old copies" shows on Clipboard. Undo brings them back.
8. Squash Done on Tasks, then open Posts and come back within the minute: the notice is still there. Click ✕: it goes, and the rows stay squashed.
9. With Reduce Motion on (or Show fewer animations), the line fades in rather than sliding.

### T158. A whole file to triage, an unnumbered plan, and filing a copy

Since 0.141.0. Uses `triage-file/`.

1. In `triage-file`'s scope, `requests.md`'s "A pause button", "Laps" and "Themes" each have Plan · Later · Drop. The note under the first and the prose don't.
2. Plan "A pause button": PLAN.md gains "## Requests" after Release, before Future, with no "Phase 1 ·". The line ends "→ Requests".
3. Plan "Laps": it joins "## Requests".
4. ⋮ › Squash Done: the notice reads "Squashed 2 sorted lines".
5. Open `copy-unfiled.txt`, select all and copy. Open its tile: the foot reads "Not filed under a project yet, for Plan and Later:" with File Under….
6. File Under… › triage-file, then Plan item 1: PLAN.md gains "## Unfiled requests".
7. Remove another copy (its trash), then ⌘Z: the copy comes back. ⌘Z again: the Plan is taken back.
8. Pick Plan on item 1 again, then ⌘Z with no copy removed since: the Plan is taken back, and no old copy comes back.
9. Run `git -C ~/projects/test/triage-file checkout .` to start over.

### T156. Triage lists, from a file and from a copy

Since 0.140.0. Uses `triage/` in the playtest folder.

1. On Tasks, in `triage`'s scope, find "Requests from the beta": each line has Plan · Later · Drop under it, and no box.
2. Pick Plan on "Settings search finds a pane's notes": PLAN.md gains "## Phase 2 · Requests from the beta" after Phase 1, with the line in it, and IDEAS.md's line ends "→ Phase 2". The row folds to one Faint line.
3. ⌘Z: both files are as they were.
4. Plan it again, then Plan "Drag a task between projects": it joins Phase 2.
5. Click the folded line, then Later: it moves under Future, and its record reads "→ Future".
6. Drop "Colour themes beyond light and dark": the line is struck through, and PLAN.md is untouched.
7. Open `triage/copy.txt`, select all and copy. On Clipboard, the tile reads "Beta requests" and "3 to sort", with the dot.
8. Open it: each item shows its reason, and item 1's Plan is outlined in Sage but not picked.
9. Plan item 1, Later item 2, Drop item 3: PLAN.md gains "## Phase 3 · Beta requests", and the tile reads "All sorted".
10. Copy Summary, then paste: "1. Plan", "2. Later", "3. Drop".
11. Run `git -C ~/projects/test/triage checkout .` to start over.

### T115. A heading's project tag covers its section

Since 0.120.0. Run `/reset-tests`, then `/debug`. Uses `tag-levels/sections.md`, whose "## For the group" heading carries `#focus-a-group`.

1. Open Tasks › `focus-a-group`: "Write the group's docs" and "Take the screenshots" (under a `###` inside the section) list under Tagged `#focus-a-group`. "Tidy my own notes" doesn't, and "A plain bullet" isn't a task anywhere.
2. On All tasks, both tasks show in the `focus-a-group` group, and again in `tag-levels`' group.
3. Open Tasks › `tag-levels`: all three tasks are there, under For the group, Deeper and Mine.
4. Nothing new is drawn: the heading's chip is the only sign of the tag.
5. (0.121.1, replaces step 1's grouping.) In `focus-a-group`'s scope, "Write the group's docs" lists under "For the group · tag-levels" and "Take the screenshots" under "Deeper · tag-levels", not under Tagged `#focus-a-group`. A line tagged `#focus-a-group` on its own, elsewhere, still lists under Tagged `#focus-a-group`.

### T112. A grouped BUGS.md reads as a list

Since 0.118.1. Run `/reset-tests`, then `/debug`, and open Tasks › `bugs-grouped`.

1. Three open bugs show, one per checkbox, under "Search" and "To fix". No row is named "Search" or "To fix" on its own.
2. Tick "Search is slow a keystroke": in BUGS.md only its box becomes `[x]`. The Search section stays under ## Open.
3. Right-click the Search heading › Focus Section: the heading reads `### Search #focus`, where it was, and the card shows Search.
4. Run `git -C ~/projects/test/bugs-grouped diff`: only those two lines changed. Then run `git -C ~/projects/test/bugs-grouped checkout .`.
5. In your own copy, look at this repo's BUGS.md on Tasks: its open bugs show one per checkbox, under Search, To diagnose and To fix. Look only; don't tick.

### T110. Tags at file and heading level

Since 0.116.0. Run `/reset-tests`, then `/debug`.

1. On All tasks, `tag-levels/notes.md`'s two tasks show under `focus-a-group` too, as a tagged line's do: the bare `#focus-a-group #p2` line covers the file. "Urgent" (its own `#p0`) leads "Call the bank" (the file's `#p2`). An inherited priority ranks a task but draws no chip, since the tag isn't on its line.
2. In `tag-levels`' scope, "Ship the beta" is listed, and under the list, in Faint: "Someday is snoozed · 2 tasks" and "ideas.md is snoozed · 1 task". Click one: its file opens.
3. `tag-levels/inbox.md` starts with a bare `#todo` line: "Boxed", "TODO: call the plumber" and "TODO fix the gate" are tasks; "Plain bullet" and the prose are not.
4. Tick "TODO: call the plumber": the line is struck through in the file. Press ⌘Z: the strike goes.
5. `tag-levels/groceries.md`'s title is `# Groceries #todo` (0.116.1): "Milk", "TODO: eggs" and "#todo call the baker" are tasks, "Groceries" and "Bread" are not, and "Party" (a `##` heading tagged `#todo`) still lists "Cake" and "Candles" under it.
6. Tick "#todo call the baker": the file reads `#todone call the baker`, with no strike. Press ⌘Z: it's `#todo` again.

### T104. A ticked comment task still counts as done

Since 0.113.1. Run `/reset-tests`, then `/debug`.

1. On Posts, in `post-comment-tasks`, open "Soup" (its title →): the card reads "0 of 3 done".
2. Tick "find the soup photo": its comment goes from the post, and the card reads "1 of 3 done".
3. Press ⌘Z: the comment's back, and the card reads "0 of 3 done".

### T45. New Round

Since 0.90.0. Run `/reset-tests`, then `/debug`, and test on your own copy. Uses `~/projects/test/test-rounds/`.

1. In test-rounds' scope, pick Show › Tests. Hover "Hand tests": ↺ shows before →. Right-click the heading: New Round… leads the menu.
2. Click ↺. A "New round" box opens over the tests: For version 0.90.0, "from CHANGELOG.md"; Clear Result lines ticked; "Log failures in BUGS.md:" with T2 greyed and "already there", and T3 ticked.
3. Click New Round. `TESTING.md` gets `- <today> · 1 passed, 2 failed (T2, T3), 2 not run · new round for 0.90.0` under its title, set off by blank lines; T1 is unticked; T2 and T3 stay failed; every Result line is empty.
4. `BUGS.md` gets `- [ ] **T3 failed: Failed with a [!] box.**` after T2's entry, still under `## Open`.
5. Press ⌘Z: both files are back as they were.
6. Pass or fail every test: the tally line ends with "New Round…". Open it, untick T3, and Cancel: nothing is written.
7. Start a second round: its log line goes above the first, beginning "0.90.0:".
8. Then run a real round on this repo's `TESTING.md`.

### T44. Three-state test boxes

Since 0.89.0. Run `/reset-tests`, then `/debug`, and test on your own copy. Uses `~/projects/test/test-rounds/`.

1. In test-rounds' scope, pick Show › Tests. Under "Hand tests": a bar, Moss then Terracotta, and "1 passed · 2 failed · 2 to run".
2. T2 (`#fail`) and T3 (`[!]`) show a Terracotta box with ×, and no `#fail` chip.
3. Click T4's box three times: passed, then failed, then passed again (0.90.0). After each, the file reads `[x]`, then `[ ] … #fail`, then `[x]` with `#fail` gone, and the tally follows.
4. ⌥-click T5: failed in one go. ⌥-click again: cleared.
5. ⌥-click T3's box: cleared, and the file's `[!]` becomes `[ ]`. Click it twice more (pass, fail), then once again: a plain click on a fail passes it, `[x]` (0.90.0).
6. ⌘Z after a click puts the line back.
7. Hover a box: its tooltip says what a click and ⌥-click do.
8. Show › Tasks lists only "Real work, not a test".

### T42. Tests stay out of Tasks

Since 0.88.7. Run `/debug` and test on your own copy.

1. Open this repo's scope with Show › Tasks: no T-rows from `TESTING.md`. `PLAN.md` and `BUGS.md` items are still there.
2. Show › Ideas: no T-rows either.
3. Show › All: the T-rows are back, in `TESTING.md`'s section. Show › Tests: only the T-rows.
4. On All, note the progress line, then tick a T-row: the line doesn't change. Untick it again.
5. On Today with Show › Tasks, no T-rows show, even ones you just changed.

### T39. Today keeps file order

Since 0.88.3. Run `/debug` and test on your own copy.

1. Add a new `- [ ] ` line in the middle of a project's `TODO.md`.
2. On Today, it appears in that project's section where you put it, not at the top.
3. A `#p1` line still sits above the untagged ones, and ideas still come after tasks.
4. Today still picks the same rows as before (new lines and top priorities), only their order changed.

### T38. Rows keep their file order

Since 0.88.1. Run `/debug` and test on your own copy.

1. Open this repo's scope with Show › Tests: each group's open tests read in the file's order, not by number or newest first.
2. Add a new `- [ ] ` line in the middle of a project's `TODO.md`: in the project's scope it shows where you put it, not at the top.
3. A `#p1` line still sits above the untagged ones, and ideas still come after tasks.

### T24. A PLAN.md in a new subfolder shows up

Since questions 12–14. Test on your own copy.

1. In a granted folder, outside any repo, make a new subfolder with a `PLAN.md` holding a `## Phase 1` and one `- [ ]` task.
2. Check that it appears in Tasks within a few seconds, without a relaunch.

### T22. Settings › Tasks › Task files

Since 0.78.0. Run `/debug` and test on your own copy. It writes to `~/projects/.spacecommand.toml`, so check `git status` or a diff afterwards.

1. Open Settings › Tasks: Well-known files has five rows, each with a count.
2. Turn TODO.md off: its line changes to "Read like any other note…", and once the rescan is done an untagged `TODO.md` checkbox leaves Tasks.
3. Turn TODO.md back on.
4. Check that Your formats starts on the folder holding the project in the panel.
5. Click +, and type a pattern for some of your `.txt` notes: "Matches N files" and the names update as you type.
6. Choose Read as and Items are, then click Add Format: a row appears, and the file gets one `[[tasks]]` table at the end, with nothing else changed.
7. Press ⌘Z: the table is gone again.
8. Select a row and click −: it's removed. Press ⌘Z: it's back.
9. Edit the file by hand to give a table `shape = "checklist"`: its row turns red, with the line.
10. Choose Read as… › Checkbox list on that row: only that line changes.
11. Find a table with a `pattern`: it reads "Custom pattern", and Edit in File… opens the file at it.

### T13. Today lists new lines, not whole files

Since 0.71.3. This writes to the file. Uses `~/projects/test/today-by-line/PLAN.md`.

1. Open Tasks on Today: none of the file's five tasks should show.
2. Add one new task line to the file by hand, and save.
3. Check that only that line shows in Today.
4. On your real folders, check that Today is now short: focus, `#p0`, `#p1`, and the last two days' lines.

### T6. Unsnooze

Since 0.69.1. This writes to the file.

1. Snooze an item with S.
2. Find it with ⌘F, since snoozed rows show only in search.
3. Check that its choice reads Unsnooze, and use it.
4. Snooze it again with S, then press S again to unsnooze it.
5. Run `git status` in its folder.

## First run and the panel

### T282. Keep panel in front's Never lets other windows cover the panel

Since 0.172.3 (fix in 0.175.3, unproven until this passes). Settings › General › Panel › Keep panel in front set to Never; Show in Dock on (app mode). Try it with Dock to screen edges off, then on.

1. Show the panel, then click another app's window that overlaps it: the window comes up over the panel and stays there.
2. With the panel covered, close that app's last window, or quit the app: the panel stays where it is in the stack and doesn't come forward on its own.
3. ⌘-Tab to Space Command, or click its Dock icon: the panel comes forward.
4. With Dock to screen edges on, dock the panel and repeat step 1: the window covers it.
5. Set Keep panel in front to When docked: docked, the panel stays over the other window; let go, the window covers it.
6. Set it to Always: the panel stays over the other window, docked or let go.
7. Back on Never, with four or more desktops: quit Space Command, switch to another desktop, and launch it there. Switch between desktops a few times, hiding and showing the panel with its hotkey on each. On every desktop, clicking an overlapping window covers the panel.
8. On 0.175.3 or later, after a run of the steps above (with a full-screen app joined and left at least once), run `log show --last 10m --predicate 'subsystem == "ca.space-command.SpaceCommand" AND category == "panel"'` (read-only). Look for the new lines "full screen no longer holds: <app> came forward" and "ordered in again". They show the new cleanup ran; a panel that still stays over a window with neither line points at a different cause.

Seen 2026-12-10: the panel stayed over every window, and clicking an overlapping one didn't cover it, until a hide and show cleared it. Bruce suspects launching on a different desktop, or hides and shows mixed with desktop switches, and keeps 4 to 12 desktops with the panel on the right.

If it sticks on 0.173.49 or later, leave the panel showing and run `log show --last 1h --predicate 'subsystem == "ca.space-command.SpaceCommand" AND category == "panel"'` (read-only). A "join full screen" line with no "leave full screen" after it confirms the suspect, the full-screen check firing on an ordinary desktop.

### T281. VoiceOver presses the panel's menus and chips

Since 0.173.32. Turn on VoiceOver (⌘F5) with the panel open.

1. Move to the title (Project: …) and press VO-Space: the project picker opens.
2. Move to the ⋮ (Space Command menu) and press VO-Space: its menu opens.
3. On Clipboard, a chip with a ▾ (a transform with a menu) opens its menu with VO-Space, and is read as selected only when it's on.
4. On Posts, a site's name that isn't in scope shows every post when pressed.

### T280. Launch at login follows System Settings

Since 0.173.30. Run `/debug-release` (a signed build; a Debug build can't register a login item).

1. Turn on Settings › General › Launch at login. Space Command shows in System Settings › General › Login Items.
2. Turn it off there, then click back into Space Command's Settings: the switch is off.
3. Turn it on there, and back in Settings it's on.
4. If macOS asks for approval instead, Settings shows "Waiting for you to allow it…" with Open Login Items…, which opens that pane.

### T234. Watched folders open their own pages

Since 0.165.1, reworded in 0.166.0. `/debug`, your own folders, with at least two watched folders (or `/debug-test` with two `--folder`s).

1. Settings › Folders: Watched folders lists one row per folder: its name, its path under it, and a status line only when there's something to say (Isn't available, files not downloaded, problems in .spacecommand.toml, followed from …). No counts. ".spacecommand.toml" in Sage when it has one, and a › at the end. No row is selected, and there's + under the list but no −.
2. Click a folder: the title after ‹ › reads Folder. The card shows its name in bold, its path under it, then "Obsidian vault · .spacecommand.toml" as far as each applies.
3. Then Projects, with "The projects Space Command found in this folder." under it, Ignored paths, with "Folders and files Space Command never reads, or anything inside them.", and Stop Watching… at the foot. Neither heading has a count or names the folder.
4. Hover a project's eye with a slash: "Ignore this folder". Click it, then press ⌘Z: it comes back, as before. A subfolder of projects has Ignore All, and no count.
5. Click ‹: the list. Click ›: the folder's page again.
6. Right-click a folder's row: Open .spacecommand.toml (when it has one) and Stop Watching….
7. Click Stop Watching… on a folder's page: it asks "Stop watching ~/…?" first. Cancel leaves it as it was.
8. Click Stop Watching… again and confirm: the list is back, without that folder. Add it back with +.
9. A folder watched through a followed link says Stop Following… instead; confirming unfollows the link, and the folder holding it offers Follow again under its row.
10. A symlink not yet followed is still offered, with Follow, under its folder's row in the list.
11. Search for "ignored paths": with one watched folder, its match opens that folder's page; with several, it opens the list.


### T238. A watched folder's name, and a submodule offered once

Since 0.166.0. `/debug`, your own folders, with `~/writing/not-a-chef` watched (its root is a project renamed b❤2c, with a submodule), and a folder that isn't itself a project, like `~/projects`.

1. Open `~/projects`' page and click Rename… on its card. Type a name and press Return: the card and its row in the list show that name, with the path under it.
2. Rename… again and click Use Folder Name: it's back to `projects`.
3. Open not-a-chef's page: the card reads b❤2c, with its kind first in the line under the path (since 0.166.7), like "Git repo · .spacecommand.toml". Projects lists only the projects inside the folder, with no row for the folder itself.
4. Rename… on the card to another name: the panel's picker shows the new name. Rename it back with Use Folder Name: the card and picker follow.
5. On not-a-chef, the submodule that's a project says "submodule" on its project row, and Ignored paths lists only the real entries.
6. In a folder with a submodule that isn't a project, it's offered once, on a line under Ignored paths' + and −, with Ignore.
7. Since 0.166.2: give a folder that holds loose tasks (outside any project) a name with Rename…. On Tasks, under All, those tasks' group takes the new name, and Use Folder Name puts the folder's own back.
8. Since 0.166.7: a folder with no projects inside it reads "No projects inside this folder." under Projects, and a folder that isn't a project itself shows no kind on its card.
9. Since 0.166.8: watch a folder that's a Jekyll, Hexo, Eleventy or Astro site at its top (one of `~/projects/test`'s `*-real` starters): its card reads "Jekyll site" and so on, never "Site inside a project", even when it's a git repo.

### T246. Faint text is readable, and darker under Increase Contrast

Since 0.169.5. `/debug`, your own folders, the panel in light mode first.

1. On Today, the grey hint lines ("Little is new yet…"), a project's status beside its name, and done rows read easily without leaning in, and still look lighter than the task text.
2. Turn on System Settings › Accessibility › Display › Increase Contrast with the panel open. Within a second, those grey lines darken, and the section headings ("Chapter 3 · Starters") turn as dark as task text, with no relaunch.
3. Switch Settings › Appearance to Dark, then Light, with Increase Contrast still on: both stay darkened.
4. Turn Increase Contrast off: the lines go back to step 1's greys, again with no relaunch.

### T269. An "off" from before 0.173.2 is asked about once

Since 0.173.2. Use `/debug-release`, a Release build. Its update settings are your own copy's, so note them first and put them back after.

1. Run `defaults read ca.space-command.SpaceCommand | grep '^ *SU'` and note what it lists.
2. Quit Space Command. Run `defaults write ca.space-command.SpaceCommand SUEnableAutomaticChecks -bool NO`, `defaults write ca.space-command.SpaceCommand SUHasLaunchedBefore -bool YES` and `defaults delete ca.space-command.SpaceCommand SCUpdateQuestionReset` (it may say it doesn't exist).
3. Run `/debug-release`. Sparkle asks whether Space Command should check for updates automatically. Choose Don't Check.
4. Settings › General › Updates › "Check for updates automatically" is unticked. Quit and run `/debug-release` again: no question.
5. Tick the box in Settings, quit, and run `defaults read ca.space-command.SpaceCommand SUEnableAutomaticChecks`: it reads 1. Untick it: it reads 0.
6. Put your values from step 1 back, and run `/debug`.

### T244. A fresh install asks about update checks on its second launch

Since 0.168.6; since 0.172.2 a beta asks too, so T54's dry-run build should behave the same. Use `/debug-release`, a Release build. Its update settings are your own copy's, so note them first and put them back after.

1. Run `defaults read ca.space-command.SpaceCommand | grep '^ *SU'` and note what it lists.
2. Quit Space Command, then run `defaults delete ca.space-command.SpaceCommand SUEnableAutomaticChecks` and `defaults delete ca.space-command.SpaceCommand SUHasLaunchedBefore` (either may say it doesn't exist).
3. Run `/debug-release`. No update question comes up on this first launch.
4. Quit it and run `/debug-release` again. Sparkle asks whether Space Command should check for updates automatically.
5. Choose Don't Check. Settings › General › Updates › "Check for updates automatically" is unticked (on General since 0.172.1). Quit it and run `/debug-release` again: no question.
6. Repeat steps 2 to 4 and choose Check Automatically: the box is ticked.
7. Quit it, put your values from step 1 back with `defaults write ca.space-command.SpaceCommand <key> -bool YES` (or `NO`, or `defaults delete …` for one that wasn't there), and run `/debug`.

### T243. Settings in the panel's colours, dark and light

Since 0.168.2 (the separators in step 2 since 0.168.4, the outline since 0.168.5). `/debug`, your own folders. Open the panel beside Settings to compare.

1. In dark mode, open Settings. The window, sidebar and pane are the panel's warm dark brown, not grey, with a faint hairline between the sidebar and the pane.
2. Each group's rows sit on a slightly lighter warm card with a fine outline round it, like the panel's cards (scroll a long pane, Clipboard or Sites: each outline stays on its card), with a barely-there separator between rows (Settings › Open In › Editors has three), never a dark line. No grey band shows at a group's top, bottom or sides.
3. Labels are the panel's text colour, each row's note and each group's line under its heading are dimmer, and links are Sage.
4. Switches, pickers, fields and buttons look and work as before, tinted Sage, and the selected pane in the sidebar is Sage.
5. Search: the field is a warm fill, and its matches sit on a warm card.
6. Settings › Tasks: click + under Your formats. The sheet is on the same warm background.
7. Switch to light mode (Settings › Appearance › Theme, or the Mac's) and check steps 1 to 6 again: cream window, near-white cards.
8. Click through every pane, General's Updates section too, and a site's and a folder's own page: none is left grey.

### T233. Settings in System Settings' style: ‹ ›, header cards and group headings

Since 0.165.0. `/debug`, your own folders, with at least two sites, and Settings › Sites › Treat sites inside a project as projects on.

1. Open Settings: General's title has ‹ › in a capsule before it, both grey.
2. Every pane starts with a card: its sidebar icon on its tile, its name, a sentence on what it's for, and Learn more… in Sage.
3. Click Learn more… on Tasks: space-command.ca's Tasks help opens in your browser. On Integrations it opens the help's index.
4. Every group on every pane has a heading. The lines that sat under groups are now under their headings, e.g. Tasks › Well-known files' "Read by name in any folder, ignoring case."
5. Click Appearance, then Sites: ‹ is dark. Click ‹: Appearance. Click ‹: General, and ‹ is grey. Click ›: Appearance. Press ⌘] then ⌘[: Sites, then Appearance.
6. Open Sites: Posts, Preview (with "▶ runs the site's own server…" under its heading), Sites inside projects, then Site settings, in that order.
7. Under Treat sites inside a project as projects, "Never treat as sites" is folded, with its count at the right ("5 folders").
8. Click it: it opens, with its explanation, the list, and + and −. Add a name, remove it, and fold it again.
9. Click a site: its name is the title, after ‹ ›, and there's no "‹ Sites" link. Its card names its kind and folder, then New posts (New posts, Images, Draft note) and Preview (Command), then Posts (Recent).
10. Click ‹: the list of sites is back. Click ›: the site's page again.
11. Search for "never": click its match, and Sites opens with Never treat as sites unfolded.
12. While searching, ‹ is dark: click it, and the pane you were on is back.
13. Turn Treat sites inside a project as projects off: Never treat as sites goes with it. Turn it back on.

### T226. The stoplights show in dark mode

Since 0.163.1. `/debug`, your own folders.

1. In dark mode, click another app so the panel isn't key: the red and green lights read as grey dots, clearly visible against the header.
2. Hover them: they colour and show their glyphs, as in any window.
3. Click the panel: they're red and green.
4. Repeat in light mode: the grey dots are visible there too.

### T220. A click on the open tab does nothing

Since 0.162.0. `/debug`, your own folders.

1. On each tab (Today, Tasks, Posts, Clipboard), click its icon while it's open: nothing changes, neither the filter bar's choice nor the project, and its tooltip is just the tab's name.
2. Hide the filter bar (Esc with nothing else open), then click the open tab: the bar stays hidden. ⌘F brings it back with search open.
3. Clicking another tab still switches to it.

### T191. The cut settings are gone, and what they did stays

Since 0.155.0. Run `/debug` and test on your own copy.

1. Settings › General › Panel has no Show the filter bar by default. Hide the filter bar with its ⓧ, quit and relaunch: it's still hidden. Show it with ⌘F, quit and relaunch: it's shown.
2. Settings › General › Projects lists Quiet, then Draft in progress and Latest copy, then Suggest folders and Stale after. Turn Latest copy off: Today's copy line goes. Turn it back on. Settings › Tasks › Today has only Squash done tasks.
3. Settings › Appearance has no Show fewer animations and no Window buttons. The panel's red and green lights are at its top left: red hides it, green floats or docks it, ⌥-green makes a floating panel full height. About is in the ⋮ menu.
4. Turn on System Settings › Accessibility › Display › Reduce motion: hide and show the panel, and it fades instead of sliding. Turn it off again.
5. Settings › Advanced has no Docs may be out of date. A project's health still flags a doc whose reviewed date is more than 30 days behind its activity.
6. Settings › Clipboard › Chips: Markdown has no ▸ and no style checkboxes. Copy rich text, open the Markdown chip's menu: it lists Standard, Bold headings, Stars and Plain links, with the last one you picked ticked.
7. Settings › Sites › Treat Hugo sites inside a project as projects is still there, and your setting is kept. `/debug-test`: the welcome's switch for it starts on.
8. Since 0.155.1: Settings › Appearance › Dates has only Format. Its menu lists each format twice, with "· relative within 30 days" and without, in four groups. Pick "2026-09-04": Posts' dates all read as 2026-09-04, none as "3 days ago". Pick "Sep 4th, 2026 · relative within 30 days" again: recent dates read as "3 days ago".
9. Search Settings for "relative dates": it finds Format. Search for "filter bar", "fewer animations", "window buttons", "docs may be out of date" and "markdown styles": none of them is found. "Latest copy" finds it under General.

### T218. Posts while catching up at launch

Found on 0.161.1, the first launch after an update. Run `/debug` with your real folders granted, with a project that has no posts (b❤2c) picked on Posts.

1. Quit and relaunch with `--hold-read 15` (`tools/debug.sh -- --hold-read 15`). While "Catching up · N folders" shows, Posts shows the project's card and last launch's posts, dimmed, or the wait, never "No posts in <project>".
2. Nothing is drawn over or under the project's card: no text shows through it.
3. Once caught up, a project with no posts says "No posts in <project>" below its card, clear of it.
4. Relaunch without the flag and with a newer build, so the index catches up for longer: the same holds.
5. Since 0.161.2, with `--hold-read 15` again, pick a project with no tasks on Tasks, then Today's Drafts and Stale with it picked: none says "Nothing to do here.", "No drafts." or "Nothing has gone stale." until the catch-up is done.

### T197. The panel waits at launch rather than asking for folders

Since the fix for the launch wait (`docs/design/panel.md` › The panel at launch). Run `/debug` with your real folders granted.

1. Quit and relaunch. Until the lists come in, no tab says "Add a folder", and none offers Open Settings….
2. Relaunch with `--hold-read 15` (`tools/debug.sh -- --hold-read 15`): the panel waits as `mocks/launch-wait.html` shows for the chosen design, on Today, Tasks, Posts and Clipboard alike, then shows the lists.
3. A quick launch (no flag) shows no wait at all, or only a brief one: nothing flashes.
4. `--trace-launch` prints each launch step with its time to `.build/debug.log`. Note which step takes the time.
5. `/debug-test` with no folders: the welcome opens, and the panel's tabs say to add a folder, as before.

### T185. Dragging the panel by its empty space

Since 0.150.5. Run `/debug` and test on your own copy.

1. Drag the panel by each of these, and it moves: the header's gap, the left margin beside a card, the gap between two cards on Tasks, the empty space under the last row of a short list, and the filter bar's blank space (since 0.153.5).
2. Do the same on Posts, Clipboard, the All projects board, and a focus's detail.
3. Drag it from a row, a checkbox and a tab: it doesn't move, and each still takes its click.
4. Drop it near a side edge: it docks. Drop it elsewhere: it floats.
5. Scroll a long list with the trackpad, with the pointer over empty space and over a row, then use ↓ and ↑ to run past the screen: it scrolls and follows the selection as before.
6. Open search and type, then click empty space in the list: the field keeps the keyboard, so typing still goes to search.
7. Run T43: the edges still resize, not move. That's the riskiest part, since the drag space now sits under them.

### T137. Reopen where you left it

Since 0.131.0. Run `/debug`, and turn on Settings › General › Panel › Reopen where you left it.

1. Show the panel, docked. Run `/debug` again: the panel comes back shown, docked on the same side, at the same width.
2. Hide the panel. Run `/debug`: it stays hidden. Click the mark: it shows as usual.
3. Click the green light to float the panel, and drag it somewhere. Run `/debug`: it comes back floating, where you left it.
4. With the panel floating on a second display, unplug that display, then run `/debug`: it opens floating on the screen that's there.
5. Check that it comes back without stealing your typing in another app more than a click on the mark would.
6. Settings › Advanced › Reset panel state, then run `/debug`: it starts hidden and docked, as it does with the setting off.
7. Turn the setting off and run `/debug`: launch is as before (hidden, docked).

### T96. No top border docked, and Dock to screen edges

Since 0.112.0. Run `/debug`.

1. Show the panel docked: no line runs along its top edge, under the menu bar. Drag its top edge down: the border shows along the top again.
2. Settings › General › Panel has Dock to screen edges, on, above Keep panel in front. In Settings search, type "snap", then "sidebar": each finds it.
3. With the panel docked, turn it off: the panel stays where it is, now let go. Drag it to an edge and let go: it stays where you dropped it, rounded, without docking.
4. Hide it and show it: it fades in where you left it. Click the green light: it goes full height where it is (its tooltip reads Full Height).
5. With Keep panel in front set to When docked, click a window behind the panel: the window covers it, as with Never. Set Always: it stays in front.
6. Turn Dock to screen edges back on, then hide and show the panel: it's docked again.

### T69. The panel takes the keyboard and first click from another app

Since 0.100.3. Each step starts with another app in front (Safari, say).

1. Run `/debug-test` (it asks before quitting your copy). Click "A folder of projects", pick ~/projects: it's selected at once, with no wait. Cancel and try again: still instant.
2. Finish the welcome. With Settings › General › Show in Dock and app switcher off (menu bar mode), click in Safari, then open the panel with its hotkey: the menu bar shows Space Command's menus, and ⌘, opens Settings.
3. Click in Safari, then click a task's box in the panel: one click ticks it.
4. Hide the panel with its hotkey: Safari has the keyboard again.
5. Open Settings from the ␣⌘ menu with Safari in front: its switches are coloured, and the first click on one lands. The same in About.
6. Turn Show in Dock and app switcher on and repeat 2 to 5: the same, plus the Dock icon.
7. If anything opens without taking the keyboard, run with `--trace-windows` and look for "activation refused".

### T66. A self-contained test run, and the welcome's two ways in

Since 0.99.3.

1. Copy something (any text). Run `/debug-test` (it asks before quitting your copy). The welcome's first step shows two cards: A folder of projects, and Projects one at a time. Each opens the folder picker. Choose `~/projects`.
2. Finish the welcome. Settings › Folders › Ignored in for `~/projects` is empty: your own ignores (`sites/w31/` and the rest) don't show.
3. The Clipboard tab doesn't list what you copied before the test run started. Copy something new: it shows.
4. Leave Out a project. Then check `~/projects/.spacecommand.toml`: unchanged. The test run's own is in `.build/test-run/config/`.
5. Quit the test copy and run `/debug-test` again: the welcome is fresh, and Ignored in is empty again.
6. Run `/debug` for your own copy: your ignores are as they were.

### T57. The tour

Since 0.95.0, in `Tour.md` since 0.150.2, with its first task to see the file and its Hugo section only with posts on since 0.150.3. Quit Space Command first. Uses a scratch copy of the playtest folder, so nothing of yours is written.

1. Run `rm -rf /tmp/sc-tour && mkdir /tmp/sc-tour && cp -R ~/projects/test/newpost-mixed /tmp/sc-tour/`.
2. Run `".build/xcode/Build/Products/Debug/Space Command.app/Contents/MacOS/Space Command" --store /tmp/sc-tour.sqlite --reset-all`. In the welcome, choose `/tmp/sc-tour`, Scan Folders, then on step 3 click Add Tour (In: sc-tour/Space Command Tour/). It reads "Added …", and the panel opens on the tour beside the welcome. Click Open Space Command.
3. Tasks shows the Space Command Tour project with "Try these", "Your Hugo site" (newpost-mixed is a site) and the idea row, "A thought on any line can be an `#idea`". Progress reads 0 / 7: the struck-through line doesn't show or count. `/tmp/sc-tour/Space Command Tour/Tour.md` matches.
4. Do each task as it says. The first: click the → on the "Try these" line above it, and `Tour.md` opens in your editor. Then tick, p1, focus, snooze, then the site's two, then tick the rest. The snoozed row leaves the list, and you don't need to find it again; ⌘F finds it if you search for "Snooze". Once the last box is ticked, a "Tour done." card shows on the tour's project, with Setting up Space Command (opens the help's setup page), Keep Tour and Remove Tour. The project's card line counts 6 done.
5. Check where the card shows. It's on All tasks too. It's gone during a search, on another project, and on Today.
6. Click Remove Tour: no question (only ticks and tags changed), and the folder goes to the Trash. Press ⌘Z in the panel: it's back, though the card stays gone.
7. Add a line of your own to the tour's `Tour.md`. Right-click the project's name (its scope title) and choose Remove Tour…: it asks, and says something was edited or added. Cancel.
8. Quit, run `rm -rf "/tmp/sc-tour/Space Command Tour" /tmp/sc-tour.sqlite*`, and run step 2's command again. In the welcome, turn off Show posts for sites (Show posts for Hugo sites before 0.161.1). The offer no longer says "and your Hugo site", and after Add Tour the project has no "Your Hugo site" section. Progress reads 0 / 5. Turn the switch back on in Settings › Sites, since it outlasts a reset.
9. Quit, run `rm -rf /tmp/sc-tour /tmp/sc-tour.*`, then `/debug`.

### T43. Resizing the panel

Since 0.88.8. Run `/debug` and test on your own copy.

1. Docked: drag the panel's bottom edge, then dock it again and drag its top edge (the coloured stripe). Each time it floats at the size you dragged it to, with its corners rounded. Dock it again and drag its inner side edge: it stays docked, full height, at the new width. Then drag the side edge against the screen, if you can grab it: it floats at that size. Say if there's no room to grab it. Dock it on the other side and repeat: the sides mirror.
2. Click the green light to float it. Drag its top edge up to the menu bar: it stays that tall.
3. Drag its bottom edge down to the Dock: it stays that tall, and stays floating.
4. Drag it to within a finger's width of a side edge and drop it there, then resize its bottom edge: it keeps the new size and doesn't dock.
5. Drag it by its header to a side edge and let go: it docks, full height.
6. Top edge, docked and floating, once with a window behind the panel and once with none: grab the coloured stripe and drag (since 0.154.3). It resizes, the bottom stays put, and no window behind takes focus. Do the same from the blank margin just under the stripe. Only the very top half-point may still miss.
7. Float it near full height, then drag it down by its header until its bottom is well below the screen, and let go: its top stays where you dropped it, and it shortens so its bottom edge is on screen. Drop a short one lower still: it stops at its minimum height and moves up just enough. Then drag its bottom edge past the screen's bottom and let go: that edge ends on screen. With a second display below this one, a panel let go across the two stays where it is.

### T41. About over a full-screen app

Since 0.88.5. Run `/debug` and test on your own copy. Make another app full screen (Safari, say) and stay in its Space.

1. Right-click the ␣⌘ mark and choose About Space Command: About shows over the full-screen app.
2. Press Esc: it closes. Open it again and press ⌘W: it closes.
3. Open it again and click the full-screen app: it closes. Open it again and click its red light: it closes.
4. Show the panel and click its ␣⌘ badge (or ⋮ › About): About shows over the full-screen app, and closes each way as above.
5. Open About, then swipe to another Space: it closes, and isn't waiting on either Space when you come back.

### T40. About's close button

Since 0.88.4. Run `/debug` and test on your own copy.

1. Open About from the menu bar mark's right-click menu: a small red close light, the size of the panel's window buttons, sits at its top-left, under the stripe (0.88.6).
2. Hover it: its × shows, with the tooltip "Close (Esc)". Click it: About closes.
3. Open About from the panel's ␣⌘ badge (or the ⋮ menu with Window buttons on), and close it with the light again.
4. Esc, ⌘W and a click outside still close it. After clicking Website, About stays behind the browser, and the light closes it.

### T37. Show in Dock keeps Settings and the badge

Since 0.88.2. Run `/debug` and test on your own copy. Needs an open `#p0` task.

1. With Show in Dock off, open Settings › Appearance.
2. Turn on Show in Dock and app switcher: the Dock icon appears, and Settings stays in front.
3. The Dock icon has the red badge, counting your `#p0` tasks.
4. Turn it off: the Dock icon goes, and Settings stays in front.
5. Turn it on again: Settings stays in front, and the badge is back.

### T18. Key commands reach the panel however it is shown

Since 0.75.5. Run it with only one copy running: the first check (2026-10-19) ran on a `--store` copy beside your own, so two apps were up. Either use `/debug`, or quit the second copy before you start. Turn on Settings › General › "Show in Dock and app switcher" first.

1. Click another app's window, so that app is in front.
2. Click the ␣⌘ mark to open the panel, then press ⌘,: Settings opens. Close it.
3. Hide the panel with ⌘W. Right-click the mark and pick Show Panel, then press ⌘,: Settings opens.
4. Hide it again. Press the panel hotkey (if one is set), then press ⌘,: Settings opens.
5. Hide it, bring it back with ⌘-Tab, and press ⌘,: Settings opens.
6. Hide it, bring it back from the Dock, and press ⌘,: Settings opens.
7. Turn "Show in Dock and app switcher" off. Hide the panel, show it from the mark, and press ⌘,: Settings opens, and the app you were in stays in front.

### T2. Dragging the panel floats or docks it

Since 0.65.1; was question 43.

1. Drag the panel to the middle of the screen and let go.
2. Click the desktop: the panel should stay where it is.
3. Drag it near a screen edge and let go: it should dock.
4. Hide and show it: does a floating panel keep its spot? Note whether you'd want it to.

## Today, Tasks and Projects

### T286. Tagged lines count toward a plan's phase, and Squash folds them in

Since 0.175.0. In a test folder that's a project, add a `PLAN.md` with `## Phase 1` over these lines: `- [x] Weigh the flour`, `- Fix the scale` with a task tag, `- ~~Fix the timer~~` with a task tag, `- Clean the bench` with a done tag, and `- Bigger oven someday` with an idea tag. Then run `/debug` and pick the project in Tasks.

1. Phase 1 counts 3 of 4. The idea isn't counted or listed.
2. Under Phase 1, "Fix the scale" is open, and "Fix the timer" and "Clean the bench" are done (show done items).
3. No Squash is offered for Phase 1, since "Fix the scale" is open.
4. Tick "Fix the scale": its tag becomes the done tag in the file, with no box added, and Phase 1 counts 4 of 4.
5. Squash Phase 1: the preview lists Weigh the flour, Fix the scale, Fix the timer and Clean the bench. Squash it: one ticked line replaces the four, and the idea line stays. Press ⌘Z twice.

### T285. A struck-through task with an empty box is done in TODO.md and PLAN.md

Since 0.174.1. In a test folder that's a project, add a `TODO.md` holding `- [ ] ~~Fix the oven timer~~` and `- [ ] Fix ~~the oven~~ timer`, and a `PLAN.md` with `## Phase 1` over the same two lines. Then run `/debug` and pick the project in Tasks.

1. In each file, "Fix the oven timer" reads done (show done items to see it), and "Fix ~~the oven~~ timer" is open.
2. The Plan section's Phase 1 counts 1 of 2.
3. Reopen "Fix the oven timer" from TODO.md: the line becomes `- [ ] Fix the oven timer`, and the row is open. Press ⌘Z.
4. Do the same in PLAN.md: Phase 1 counts 0 of 2 until ⌘Z.

### T284. A tagged heading's checkboxes and tagged lines share one group

Since 0.173.49 (open bug, not new in 0.174.0). In a test folder, add a `notes.md` with this, then run `/debug` and pick that folder in Tasks:

```
# Book notes

### Chapter 3 #todo

- [ ] Rewrite the opening scene
- [ ] Check the timeline

A loose paragraph about pacing #todo

Another paragraph to tighten #todo
```

1. Expect one group titled Chapter 3 with all four tasks, in the file's order. Seen on 0.173.49: two groups, both titled Chapter 3, the checkboxes in the first and the two paragraphs in the second.
2. Tick "A loose paragraph about pacing": it's done in place, and the group stays one. Press ⌘Z.
3. Add a task with the group's +: it goes under Chapter 3 in the file, and the list still shows one group.

### T283. A wrapped task is one task, with the tags on any of its lines

Since 0.174.0. Run `/reset-tests`, then `/debug`, and pick `wrapped-lines` in Tasks. Its `notes.md` is the help's example (Markdown for Space Command › Wrapped lines).

1. Under Chapter 3, expect three tasks: "Finish the chapter on sourdough starters" as one row with its focus chip, then "Retest the rye starter" and "Write the sidebar". "on dead starters" isn't a row.
2. Expect "Finish the chapter on sourdough starters" on the Focus card too.
3. Expect "Buy rye flour", "Order a new proofing basket" with a P1 chip, and "Email the editor" as three separate tasks.
4. Expect "Fix the oven timer bug" done (show done items to see it), and "~~Fix the scale~~ readout" open, its marks shown as written.
5. Set "Order a new proofing basket" to P0: in the file, the P1 tag on its second line becomes P0. Press ⌘Z.
6. Unfocus "Finish the chapter on sourdough starters": the focus tag comes off its second line, and the second line stays. Press ⌘Z.
7. Focus "Order a new proofing basket": the focus tag goes at the end of its second line. Press ⌘Z.
8. Tick "Finish the chapter on sourdough starters": its first line's box gets the x, and its second line is left as it was. Press ⌘Z.
9. Tick "Order a new proofing basket": the task tag on its first line becomes done. Press ⌘Z, then run `git diff --no-index` against a fresh copy, or eyeball the file: nothing else changed.

### T278. Links in task text open only web and mail addresses

Since 0.173.14. In a test folder's `TODO.md`, add these tasks, then run `/debug`:

    - [ ] Read [the guide](https://example.com/guide)
    - [ ] Write to [support](mailto:someone@example.com)
    - [ ] Run [setup](file:///Applications/Calculator.app)
    - [ ] Mount [the share](smb://server/share)
    - [ ] See [[an existing note]]

1. The first two show their link text in Sage, and a click opens the browser or Mail.
2. "setup" and "the share" show as plain text: no colour, no hover underline, nothing in the tooltip, and a click on them selects the row and opens nothing.
3. The wiki link opens its note in its editor, when a note of that name is in the folder.

### T273. The picked row follows its item, and Settings ⌘Z leaves panel ticks alone

Since 0.173.7. Run `/reset-tests`, then `/debug`. Uses a scratch `TODO.md` in `~/projects/test`.

1. Write three open tasks, A, B and C, one a line. On Tasks, pick B with the arrow keys.
2. In an editor, add a new task line above A and save. B is still the picked row. Press Space: B is ticked, not A or the new line.
3. Write two `## Later` headings with a task under each, far apart. Right-click the second's task, Focus Section, then add two lines at the top of the file and do it again on the first: each time, the heading you picked gets the focus tag.
4. Tick a task in the panel, then open Settings and press ⌘Z there. It beeps, and the task stays ticked.
5. In Settings › Folders, add an ignore, then press ⌘Z in Settings: the ignore goes.
6. Press ⌘5 in the panel: nothing happens, and the app keeps running. Press ⌘Z twice quickly after two ticks: both are undone, and it keeps running.

### T287. Squash Phase writes a short form, keeps a nested squash and points to the full text

Since 0.175.1. On this repo's `PLAN.md`, committed and unedited, run `/debug` and pick space-command-app in Tasks.

1. Open Squash on Phase 20 · Before 1.0. Its line starts with one "in full with" that names the two earlier commits and the latest, then lists "Remove the usage log entirely before the 1.0 release, code and stored counts alike", "Performance" and the search-at-scale list from under it. No item ends in a bracketed version or doc link, and no join reads ".;".
2. The card says "Replaces 4 done lines and 2 nested lines in PLAN.md."
3. Open Squash on Phase 25 · Small features: "Wrapped lines", "The copy log" and "Snooze dates" are as short as "A snoozed row's moon in the checkbox's place", with no "(0.171.4, T264)" after it.
4. Edit any line in Phase 25 without committing, then open its Squash again: the note reads "full text not committed yet" instead of naming the latest commit. Undo the edit.
5. Squash Phase 20, check the file, then press ⌘Z: the file is as it was.

### T266. Squash Phase keeps an earlier squash's note, and an open item stops it

Since 0.172.6 (BUGS.md › Squash Phase folds an open item). `/debug`, your own folders. Make a scratch project in `~/projects/test`: a folder `squash-check` with `git init`, and a `PLAN.md` holding a `## Phase 1 · Check` heading, then these four lines: `- [x] Done (squashed; 0.1.0; in full with git show abc123:PLAN.md): a; b`, `- [x] Keychain settled: the key pair`, `- [ ] Go live: the release`, `- [x] Fourth`.

1. On Tasks, scope `squash-check`, show Plan. Phase 1's heading offers no Squash Phase while Go live is open.
2. Tick Go live. Squash Phase is offered: open it. The line reads "Done (squashed; 0.1.0; in full with git show abc123:PLAN.md): a; b; Keychain settled; Go live; Fourth", the earlier note kept.
3. Press Cancel, then untick Go live: the offer goes again.
4. Afterwards, move `~/projects/test/squash-check` to the Trash.

### T265. Every filter bar in one order, Snoozed last

Since 0.172.5. `/debug`, your own folders.

1. On Today, show the filter bar (⌘F, then Esc): All, Drafts, a hairline, Top, New, Stale, a hairline, then Snoozed.
2. On Tasks: All, Tasks, Ideas, a hairline, Plan, Tests, Bugs, a hairline, then Snoozed.
3. On Posts: All, Docs, a hairline, then Drafts, Live, Published. On Clipboard: All, Q&A, Links, a hairline, then Saved.
4. Pick each choice on Today in turn: each still lists what it did before.
5. Drag the panel as narrow as it goes, with Stale picked on Today: the bar still fits on one line, and Stale's name gives way before any icon does.

### T264. A snoozed row's moon sits in the box's place

Since 0.171.4. Run `/reset-tests`, then `/debug`.

1. Pick `snooze-dates` and open Tasks › Snoozed. Every row has the pressed moon where its box would be (an idea's too), and only its day or age at the right.
2. Click the moon on "Send the beta…": it lifts, a box fades in where it was, and the row leaves with "Unsnoozed … Undo". Undo.
3. Select "Write the press note" and press Space: it's completed, though snoozed. ⌘Z. Right-click it: Complete is there and ticks it too. ⌘Z.
4. Pick All and search for `glossary`: its row shows the moon in the box's place too.

### T262. Unsnoozed today leads New

Since 0.171.0. Run `/reset-tests`, then `/debug`.

1. Pick `snooze-dates` and open Today › New. At the top, a Sage "Unsnoozed today" head with a sunrise, then "Price the starter kits" in a faint Sage wash, with a sunrise and "Unsnoozed" where the time would be.
2. Its `#snooze/<today>` chip is drawn solid and Faint, not dashed. So is "Order flour"'s, three days back, but "Order flour" isn't in New: its day wasn't today.
3. On Tasks with `snooze-dates` picked, both are open rows, and the progress line counts them.
4. Edit any other line in `TODO.md` and save: a "Changed today" head now sits under Unsnoozed today, over that line.
5. Tick "Price the starter kits": the line reads `- [x] Price the starter kits #todone #snooze/<today>`, the date kept. ⌘Z.

### T261. Today › Snoozed samples the week, and Stale no longer lists snoozes

Since 0.171.0. Run `/reset-tests`, then `/debug`.

1. Pick `snooze-dates` and open Today. The bar ends with Stale, then the moon (Snoozed).
2. Pick Snoozed: "Waking this week ›" lists "Send the beta…" (tomorrow's weekday) and "Write the press note" (its weekday), not the winter rye, three weeks out, nor Packaging's "Order the boxes", a week out. "Snoozed long ›" reads "no date, over 30 days" and lists "Index the glossary", not the idea.
3. Click "Waking this week ›": Tasks opens on Snoozed, with `snooze-dates` still picked. Back on Today, click "Snoozed long ›": the same.
4. Back on Today › Snoozed, click Squash Stale: "Index the glossary" leaves. ⌘Z brings it back.
5. Pick Stale: no Snoozed long block (Stale has no count on the bar since 0.171.6). Its Stale block's Snooze All opens the Snooze menu; press Esc.

### T260. Tasks › Snoozed lists Waking and No date, and its moon unsnoozes

Since 0.171.0. Run `/reset-tests`, then `/debug`.

1. Pick `snooze-dates` and open Tasks. The bar reads All, Tasks, Ideas, the moon, a rule, then Plan, Tests, Bugs. Pick the moon: the title reads "snooze-dates · Snoozed".
2. "Waking · soonest first" lists the beta (tomorrow's weekday), the press note (its weekday), "Order the boxes" (a week out, its date) and the winter rye (its date), each with a pressed moon after its day. "No date · oldest first" lists "Index the glossary" and the idea, each with its age in Amber.
3. Arrow down from the first row: the selection goes through every Waking row and on into No date.
4. Click the beta's moon: it lifts and fades, the row leaves, and "Unsnoozed Send the beta…" shows at the top with Undo. The line in `TODO.md` has no snooze tag at all. Click Undo: it's back, with its date.
5. Select the winter rye and press S: unsnoozed the same way. ⌘Z.
6. Pick All: none of these rows show, but "Order flour" (spent) and "Price the starter kits" (woken) do. Search for `glossary`: it shows, dimmed, with its moon.

### T259. A dated snooze, and S for a default length

Since 0.171.0. Run `/reset-tests`, then `/debug`.

1. Pick `snooze-dates` and open Tasks › All. Select "Fix the oven timer" and press S: it leaves, and its line ends `#snooze/<tomorrow>`.
2. Click "Label the jars", then Snooze ▾: Tomorrow, In a Week and In a Month, each with its day, Tomorrow marked S, then Pick a Date…, No Date, and "S writes `#snooze/<tomorrow>`" at the foot. Pick In a Week: the line ends `#snooze/<a week out>`.
3. Right-click "Index the glossary" in Snoozed: Unsnooze. In All, right-click a row › Snooze ▸: the same lengths, S on Tomorrow. Pick a Date…: a calendar opens on the row from tomorrow on; pick a day and Snooze: the date is written. Snoozing a line that already has `#snooze` or `#future` replaces that tag, written `#snooze/…`.
4. In Settings › Tasks › Snooze, set Snooze for to 1 Week. Press S on a row: it writes a week out, and the menu now marks In a Week with S. Set No Date: S writes a bare `#snooze`. Set it back to 1 Day.
5. Leave the panel open past midnight (or set the Mac's clock a day ahead): the beta shows again, in Unsnoozed today, with nothing written.

### T255. A testing guide has no tests

Since 0.170.4. Run `/reset-tests`, then `/debug`.

1. Pick `testing-guide` and open Tasks: Show › Tests lists nothing for it, and its card names no `TESTING.md` section.
2. Pick `test-rounds`: Show › Tests lists its tests as before, with the tally.
3. Pick thwarter: Show › Tests lists nothing, and no "five tests not run" anywhere.
4. Pick space-command: Show › Tests lists this repo's `TESTING.md` as before, every area and T-number.

### T254. Tasks with a project picked counts as its page does

Since 0.170.4. Run `/reset-tests`, then `/debug`.

1. Pick `testing-guide` on Today: Next ends in "All 2 tasks →".
2. Open Tasks with it still picked: the line under the card reads "2 open in 1 file" with its bar, with no box and no "0 / 3".
3. Make it the focus (its group line's Focus Project). On Tasks: since 0.170.5 the line goes and the FOCUS card leads with its box and count (T256). Click the box: the Tick All ask. Cancel.
4. Point at the card's box: its tip reads "Tick all 2", the same count.
5. Show › Plan on a project with a `PLAN.md`: the plain "N / M" bar, of the plan only, as before.
6. Remove the focus.

### T253. A project's name opens its page on Today

Since 0.170.4. `/debug`.

1. On Tasks › All tasks, click a project's group name: Today opens with that project picked, its page showing, with no ‹ in the header.
2. Back on All tasks, right-click a group line › Go to Project: the same.
3. On Today with All picked, click a group's name: that project's page.
4. Make a project the focus and right-click its focus card › Go to Project: its page.
5. Pick All in the header's ▾: Today with All again.

### T250. A bugs file's section is named by its file

Since 0.170.2. Run `/reset-tests`, then `/debug`.

1. Pick `test-rounds` and open its card: the bugs section reads `BUGS.md`, beside `TESTING.md`, not "Open".
2. In Tasks with `test-rounds` picked, the same section reads `BUGS.md`.
3. Search for "open": the T2 bug is still found.
4. Pick `bugs-grouped`: its bugs stay under Search and To fix.

### T249. Project info and Site info start open

Since 0.170.1 (folded by default since 0.111.1). Run `/reset-tests`, then `/debug`. Pick a healthy project that isn't a site (one with no flags), then `preview-site`.

1. Open the healthy project's card: Project info is already open under it, with Folder, Detected and Opens in, no second click needed.
2. Pick `preview-site` and open its card: Project info is open there too, under the health rows and Preview.
3. On Posts, pick `preview-site`: Site info is open under its name, with Folder, Config, Live and Preview.
4. Fold Project info on `preview-site`, then switch tabs and projects and come back: it stays folded. Site info on Posts stays open, since it's a fold of its own. Fold Site info and come back: it stays folded too.
5. Right-click `preview-site` in the title and choose Project Info: its card opens with Project info open again.
6. Quit and relaunch with `/debug`: both folds start open again.

### T237. A filter on Tasks leaves Today alone

Since 0.165.3. `tools/debug.sh test --folder .build/demo-world`, or `/debug` on your own folders.

1. On Tasks, pick Ideas in the filter bar. Switch to Today: All today lists tasks and ideas as before, and Today's filter bar shows All.
2. Back on Tasks, Ideas is still picked. Pick Plan, then switch to Today: Today is unchanged again.
3. On Today, open the picker: its Today list names the same projects whatever Tasks' bar is set to.
4. On Today, pick a project: what's next under its card is the same with Ideas or All set on Tasks.
5. Back on Tasks, pick All: Tasks lists everything again.

### T236. The p0 card's rows are task rows

Since 0.165.2. `tools/debug.sh test --folder .build/demo-world` (starter-timer's `PLAN.md` has a `#p0`), or `/debug` with a `#p0` of your own.

1. On Today's All, the P0 card's rows look like the rows in the groups below: no "project · file" line under them. Hover one: it tints as a row does.
2. Press ↓ from the top: the card's row is selected first, then the groups' rows in order. The same item is selected again where it sits in its group, which is a second row on screen, not a jump back.
3. Click a card row: its actions open (the priority strip, Snooze, Focus), with "project · file" above them. Click "project · file": the file opens at its line.
4. Right-click a card row: the same menu as its row in its group. Right-click the card's P0 label: Focus or Remove Focus, as before.
5. With a card row selected, press 1 to make it `#p1`: it leaves the card, and its row in its group shows `#p1`.

### T235. Every tick fills the box, then strikes, then holds

Since 0.165.2. `tools/debug.sh test --folder .build/demo-world`, or `/debug` on your own folders. Watch each tick closely: the box fills at once, the words strike through a beat later, and the row holds about half a second before anything moves.

1. Tick a row on Today with its box, another with Space, and a third with right-click Complete: all three look the same.
2. Tick a `#p0` on the P0 card: it fills, strikes, holds, then fades from the card. Its row in its group stays, struck through.
3. Open a task's focus detail (click the focus card) and tick its box: it fills, strikes and holds, then the detail closes to the card's offer.
4. Open a project's or a section's focus detail and tick a row in it: it fills, strikes, holds, and stays struck.
5. Open a post with tasks on Posts and tick one: it fills, strikes, and stays struck.
6. Let Go of an idea (Space, or its Let Go): it holds, struck, before it leaves.
7. Reopen a ticked row: the box and the strike clear together, at once.
8. Turn on System Settings › Accessibility › Display › Reduce motion and repeat step 2: the same beats.

### T231. A test fixture's comments don't head a group

Since 0.163.5 (no app change: fugu's `.spacecommand.toml` now ignores `tests/sites/`). `/debug`.

1. Pick fugu on Tasks. No group is headed "the anchor as it was. A number or a mid-heading tag stays."
2. No task reads "the-food-log/2026-september/index.html: Stock `#todo` first", and no "Stock first" from the test sites' content either.

### T192. How search feels while you type

Since 0.155.5. Run `/debug` and test on your own copy, then once on the 100,000-item world: quit your copy, run `tools/search-bench.sh 100k --no-build` once so it exists, and launch the bench build on it (`.build/xcode-bench/Build/Products/Debug/Space Command.app/Contents/MacOS/Space Command --store "$PWD/.build/search-bench/s100k.sqlite" --config-dir "$PWD/.build/search-bench/cfg100k" --grant "$PWD/.build/search-bench/w100k"`, from the repo).

1. On All tasks, ⌘F and type one letter: its results show at once.
2. Type a word at your usual speed, then a fast burst of letters: the results follow without stutter, the field never lags behind your typing, and the list settles a moment after you stop.
3. Delete back letter by letter, then hold Delete: the same, and clearing the field brings the full list straight back.
4. Matches are tinted in each row as before, a match on a wrapped line included, and a tag chip the whole query matches is tinted too.
5. On the 100,000-item world, type and delete as in 2 and 3: the field keeps up, and the last results stay on screen until the new ones are ready.
6. Say whether search feels quick enough, and where it doesn't.

### T186. Rename a project

Since 0.151.0; on the panel's card since 0.153.0. Run `tools/debug.sh test --beside --folder <a scratch copy of the demo world>`, so your own names stay as they are.

1. Pick starter-timer and right-click its title: Rename…. The card opens under the project's card, with the name selected and no note. Scroll the list down first and try again: it comes back into view.
2. Type Feeding Timer: the note shows the new tag and that `#starter-timer` still links. Press Return: the title, picker, board and every tab show the new name, and you stay on the project. Esc on another try closes the card and changes nothing.
3. On All tasks, right-click its group's line: Rename…. The same card opens inside the group, and an open new-task row gives way to it.
4. In the picker, type "starter": Feeding Timer is listed.
5. A line tagged `#starter-timer` still shows under it. Add a line tagged `#feeding-timer` to a note elsewhere: it shows there too. `git status` in the folder shows nothing changed by the rename.
6. Copy a task from it: the ␣⌘ line says "in Feeding Timer". Copy the text "␣⌘ Copy · in starter-timer" from a note: it's filed under Feeding Timer, not "in starter-timer?".
7. Press ⌘Z: the name goes back. Rename it again, quit and relaunch without the reset (`--store` with the same path): the name stays.
8. Settings › Folders: its row says "shows as Feeding Timer", with a pencil and an eye with a slash, whose names show on hover. The pencil turns the row into a field with the same note; Return renames, Esc cancels, and Use Folder Name puts the folder's name back. The eye still leaves it out, and the footnote explains it.
9. Rename a project to All tasks: the note says that name is taken in Amber, and Rename stays off. Rename one to a name another project has: the note warns first and Rename works; both show where they are, and a line with that tag asks which it means.
10. Rename it Alpha, then Beta, then Gamma. A line tagged `#beta` still shows under it, and a copy "␣⌘ Copy · in Alpha" files under it. Typing "alpha" in the picker finds it. Rename it back to Beta: the note says it takes back an earlier name, and `#gamma` lines link too.
11. Rename it to a mistyped name, then press ⌘Z. Copy "␣⌘ Copy · in <the mistyped name>": it's unfiled, since an undone name was never a name.
12. Rename another project to Alpha: `#alpha` lines now go to that project, without asking.
13. Open its Project info: Earlier names lists each one. Press × on one: it's gone, and its tag stops linking here. ⌘Z brings it back. A project never renamed has no such row.
14. Add a folder that's a repo with + in Settings › Folders, typing a name under the picker: it shows under that name, and the folder's own name is untouched. Add two at once with a name typed: both use their folders' names.

### T184. A project's card leads every tab

Since 0.150.0. Run `/debug`.

1. Pick a project with a flag on its health. On Today, Tasks, Posts and Clipboard, one line sits under the focus: ›, the health dot, how active it is, and the bars. No progress line or search result pushes in above it.
2. Click the line: the health rows, Preview on a site, and Project info open under it. Switch tabs: it stays open. Pick another project: it's still open. Click the line again: it folds, on every tab.
3. Open the card on a site with a very long Project info (open that fold too) on a short panel: the card stops at about half the panel and scrolls inside.
4. On the card's line, every open flag counts, new or not: `starter-timer`-style "README.md may be out of date" reads "· 1 flag" in Amber, and a project with none shows no count. Done or new tasks since your last Hide read "· 2 new" in Amber too. Open the card and press Hide on the Since row: those go from the line, and the flag count stays until the flag is dealt with. A project quiet past the stale threshold reads "Quiet since…" in Amber, with no flag counted for it.
5. Pick a repo with no posts and open Posts, or a project with no copies and open Clipboard: the card still leads, above the empty note. On Posts, a project picked for its docs leads with its own focus, not another project's.
6. Type in search on any tab: the card goes while results show, and comes back when search closes. Open a post's detail or a focus's detail: the card goes.
7. A project with a test folder to adopt shows that card on Tasks, under the project's card, and not on Today.
8. On a site, Posts' own card still has ▶ and + on its header line.
9. Say whether the card earns its line on Clipboard. It's the first thing to drop if it's noise.

### T183. Today with a project picked shows what's next

Since 0.150.0 (the page's sections, from 0.149.0). Run `/reset-tests`, then `/debug` with `~/projects/test` added. Cases: `project-next` and `project-next-empty`; `hugo-site` for a draft.

1. Pick All projects in the title's picker, then click `project-next` on the board. Under the focus and the project's card, a Next card lists five tasks with "Fix the crash" and its `#p0` first, then "All 7 tasks →". "Hidden hand test" and "Set aside" aren't there.
2. Tick a row: it stays, ticked, and the next task joins under it. The file reads `- [x]`. ⌘Z puts it back.
3. Click a row's words: its actions open as on Tasks. Right-click it: the same menu. ↓ and ↑ move through these rows only, and Space ticks the selected one.
4. Click "All 7 tasks →" (or the count it now shows): Tasks opens with `project-next` still picked and its filter bar on All.
5. Copy something from `project-next` so it's filed there. Today shows the copy as a line, then "1 copy →". Click the line: Clipboard opens with that copy open. Click the link: Clipboard's All with the project still picked.
6. Pick `hugo-site` and edit one of its drafts. Today shows the draft as a line, then "All N drafts →", or "1 draft →". Click the line: its detail on Posts. Click the link: Posts' All with the site still picked, every draft listed.
7. Pick `project-next-empty`: only its card shows, with no empty sections and no links.
8. Turn on Quiet Mode, and turn off Settings' draft and latest copy lines in Today: a picked project's Today still shows them, and All today doesn't.
9. On a project with several `#focus` tasks queued ("1 of 3" on the card), the Next card leaves out only the one showing on the card. Should the queued ones be listed too? Say which you'd want.

### T174. Every filter bar names only the choice that is on

Since 0.145.2.

1. On each tab (Today, All projects, Tasks, Posts and Clipboard), show the filter bar (⌘F, then Esc): every choice is an icon, and only the one that's on is named, All included. Today's Stale has no count beside its icon (since 0.171.6).
2. Pick another choice on each: its name shows and All's goes. Hover a choice that's off: its name shows after the usual delay.
3. With VoiceOver, each choice reads its name.
4. Make the panel as narrow as it goes: the on choice's name goes last, leaving icons only.

### T170. A file being edited rises in its project and on Today

Since 0.144.6.

1. In a project with several task files, none of them with priorities, have a session (or you) add checkbox lines to a file whose name sorts last, such as `review.md`, a few minutes apart.
2. Open the project's scope on Tasks: its section is among the first after the focus and the Plan, not at the bottom.
3. On Today, the project's group lists that file's lines ahead of quieter files.
4. Hover the list while the file changes again: nothing moves under the pointer; the order catches up once the pointer leaves or the panel next shows.

### T169. Controls name themselves on hover

Since 0.144.5.

1. Open a post's detail, then hover the ‹ beside the title: "Back to <where it came from>" shows after the usual delay. The same from a focus's detail.
2. Hover the title: "Pick a project". Hover a task's box: "Complete (Space)"; a done one: "Reopen (Space)".
3. Put a task in focus with another already queued, so Focus Now · Cancel · Focus Next shows: Focus Now and Focus Next each say where it goes in the queue.
4. In the welcome (/debug-test), hover Continue and Back on each step: each says where it goes.

### T160. The title's separator, and long names when narrow

Since 0.142.1.

1. On Tasks, pick a project, then Show › Ideas: the title reads "<project> · Ideas", the name in the title's weight, " · Ideas" Dim and lighter.
2. Click the focus card: "<project> · Focus". On Posts, open a post's detail: "<site> · Post".
3. Make the panel narrow, on a project with a long name: the name is cut with "…", and " · Focus" still shows.

### T134. Today's draft and latest-copy lines

Since 0.129.0. Run `/debug`, open Today, and press ⌥⌘1.

1. Under the focus card, a line with a page icon names the draft you changed last, with its age. Click it: Posts opens on that post's detail.
2. Under it, a line with a clipboard icon shows your latest copy. Click it: Clipboard opens with that copy open.
3. Pick a project with a site (w42, say): the draft line shows that site's draft, or goes when it has none. The copy line shows that project's latest copy, or goes. The focus card shows the project's focus, or asks for one. The `#p0` card lists only its `#p0s`.
4. Settings › Tasks starts with a Today group: Draft in progress and Latest copy. Turn each off: its line goes from Today. Settings › Clipboard no longer has Latest copy.
5. Turn on Quiet Mode: both lines go.

### T131. All projects in the picker, All titles, and Today's search

Since 0.153.4 (the board since 0.150.0). Run `/debug`, and press ⌥⌘1 so All is picked.

1. Open each tab: the title reads All today, All tasks, All posts, All copies. Click it: the picker's first line reads the same, and All projects is the line under it, above Recent.
2. On Today, pick All projects: the title reads "All projects", with no "· Projects" after it. The board lists every project busiest first, each with its dot, status and bars. The bar is search alone, reading "Search projects and folders". Open the picker: the check is on All projects, not All today.
3. Today's bar on All today has no Projects choice. Click the Today tab over and over: it steps through All, Top, Drafts, New, Stale, and back to All, and never opens the board.
4. On the board, hover over the Today tab: it reads "Next: All today". Click it: All today, on its All choice. Open the board again and press ⌥⌘1: All today again.
5. On Tasks, pick All projects: Today opens on the board. Do the same from Posts and from Clipboard, each with a project picked: the project is no longer picked.
6. Open the picker and type `proj`: real projects come first and All projects comes last, so Return picks the first project. Type a word only All projects matches: Return opens the board.
7. Click a row on the board: that project is picked and its Today shows. Press ⌥⌘1: All today, on its All choice.
8. On the board, ⌘F and type: the rows narrow. Arrow keys and Space do nothing here. Click the Today tab: All today shows in full, with the search closed.
9. Quit and reopen on the board: it comes back. Pick a project, quit and reopen: its Today shows, not the board.
10. Active, Needs a look and Quiet are gone. Quiet Mode still folds quiet projects at the board's foot. Say if you miss the three choices.
11. On All today, the bar's search reads "Search today". Type: Today narrows. Press Esc: the text clears. Click the bar's ⓧ: the bar hides, and ⌘F brings it back.

### T198. The picker's activity bars line up on the right

Since 0.156.4 (`docs/design/panel.md` › The picker's bars line up). Run `/debug` with nested projects (a repo with a site inside, a site with a theme inside).

1. Click the title to open the picker. No row names its kind (repo, site, vault, folder).
2. The scope that's on has a ✓ in place of its dot on the left: All's ring, or a project's dot.
3. Pick a project, then open the picker again: the ✓ has moved to that project's row, and its bars are still there.
4. Every project's activity bars end at the same right edge, nested (indented) rows included.
5. Every row has the same number of slots, short histories included.
6. Type in the filter field: each match shows its folder, and the bars still line up.
7. Hover a row: its highlight doesn't move the bars.

### T199. The picker's Today follows All today

Since 0.156.5 (`docs/design/panel.md` › Recent follows Today). Run `/debug` on a day with a focus and enough projects on All today that some fold into "N more in K projects".

1. On All today, note its groups in order, and the projects named under "N more in K projects".
2. Click the title to open the picker. Its first heading after All projects reads "Today", not "Recent".
3. Today lists up to five projects: the focus card's project first, then All today's groups in order, then the folded ones.
4. No tag group or loose folder is listed there, and no listed project repeats in its folder further down.
5. Pick a project from Today, then open the picker again: that project is left out of Today, and the rest keep All today's order, not the order you picked them in.
6. In Settings › Tasks › Today, change what Today shows. Open the picker again: its Today follows All today's new groups.
7. Say whether "Today" reads right as the heading, or "More today" would.

### T130. Four tabs, and the project picker

Since 0.127.0; four tabs since 0.150.0. Run `/debug`.

1. The tabs read Today (a sun), Tasks, Posts, Clipboard. ⌘1 to ⌘4 open them in that order, and the menu bar mark's menu lists the same four. After updating from a build where you were on Projects, the panel opens on Today.
2. On Today, the title reads All. It lists your focus, `#p0` and `#p1`, and what's new, as Tasks' Today did.
3. Click the title: a picker opens under it, with a field to type in. It lists All (⌥⌘1), then each folder's projects with their health dot, kind (repo, site, vault, folder) and activity bars. Nested projects are indented under their parent.
4. Type part of a project's name: the list narrows to matches. Press ↓, then Return: that project is picked, and the picker closes. Esc closes it without picking.
5. With the project picked, open each tab, each led by its card (T184). Today shows what's next (T183). Tasks lists its tasks. Posts shows its site's posts or its docs, or "No posts in <name>." for a repo with neither. Clipboard shows its copies.
6. Open the picker again: its Today lists the projects All today lists (T199), and they aren't repeated in their folder.
7. Turn on Quiet Mode: each folder's quiet projects fold into "Quiet (N)" at its foot. Click it to show them.
8. Press ⌥⌘1: All is picked. On Today, Tasks and Posts, each group's line reads its name, its status (a phase or how long since it was active) and its bars. Narrow the panel: the status gives way first, then the name. Say if that reads badly.
9. Since 0.162.0, clicking the tab that's open does nothing, on every tab (T220). The filter bar's choices and the picker change what it shows.
10. Right-click the title with a project picked: the project's menu (Open, Project Info) opens.
11. Settings › Advanced › Reset: the panel opens on Today with All picked.

### T125. Hiding the filter bar

Since 0.124.0. Run `/debug`, and open the panel on Tasks.

1. The filter bar shows under the header, with a small faint ⓧ at its right end. Click the ⓧ: the bar goes, and the list moves up.
2. Pick Ideas from the bar first, then hide it: the title still reads "Today · Ideas". Clicking the Tasks tab still steps through Today, All tasks and All projects.
3. Press ⌘F: the bar comes back. Press ⌘F again: search opens in it. Press ⌘F a third time: the bar hides.
4. Show the bar and open search, then press Esc: search closes and the bar stays. Press Esc again: the bar hides.
5. Quit and reopen with the bar hidden: it's still hidden. Settings › Advanced › Reset: it's back.

### T118. Activity bars follow a project's age

Since 0.122.0. Run `/debug`, and pick All projects in the title's picker.

1. A project you've worked on for months shows eight weekly bars; one older than 4 months (or a clone of someone else's repo) shows eight fortnightly bars. Hover over the bars: "Activity, last 8 weeks" or "last 16 weeks".
2. Make a new folder with a file in it, in a granted folder, and `git init` it with one commit. On the board its bars read "Activity, last 8 days", with seven empty slots and one bar at the right end, in a brighter green than the rest.
3. A quiet slot shows as a faint stub, not a gap, on the board, on the project's card and in the picker.
4. Pick that new project: its card's line has the same bars. Hover them: "Activity, last 8 days".
5. Compare two busy projects on the board: each one's bars use its own scale, so a quiet project's best week reaches full height too.
6. Delete the new folder afterwards.

### T95. Project info folds out in the project card

Since 0.111.1; in the one-line card since 0.150.0. Run `/debug`. Pick a project that's a site shown on Posts (it has a Preview row), then one that isn't, and open its card (T184).

1. The card has no ⓘ. The line's bars and Preview's ▶ end at the card's right edge, in line with the + below.
2. The card ends with "› Project info", folded. Click it: Folder, Detected, Opens in (and Project, Whose, Changelog and Tags where they apply) open under it, labels in Faint as on a post's card, each control working as it did in the popover. Click it again: it folds.
3. Fold the card. Right-click the project's name in the title and choose Project Info: the card opens with Project info open. Fold the card, and switch tabs: it stays folded. On Clipboard, Project Info goes to that project on Tasks, with the card and Project info open.

### T25. Today caps rows per project, with N more

Since 0.80.0. Run `/reset-tests`, then `/debug`, and test on your own copy. Uses `~/projects/test/today-budget/`.

1. Open the panel and wait a moment, so the five projects are read.
2. Run `~/projects/test/today-budget/fill.sh` (about 20 s).
3. In Tasks › Today, check at most 3 fresh rows per project and 12 in all, with kiln's "Urgent in kiln" on top of its share.
4. Click a project's "N more": the rest lists in place and it reads "Fewer".
5. Click the closing "N more in K projects": its projects list.
6. Switch to All tasks and back: both are folded again.
7. Tick two rows in one project: they stay, struck through, and the progress line counts only what's on screen.
8. Choose ⋮ › Squash Done: the next rows arrive in their place with a Sage tint that fades.
9. Press ⌘Z: the squashed rows come back.
10. On your real folders, check that Today now fits without scrolling far.

### T7. Quiet Mode

Since 0.69.0.

1. Turn on Quiet Mode from the ⋮.
2. Check that inactive projects fold into "Quiet (N)" in the scope menu, the All projects board and All tasks.
3. Check that the menu bar's `#p0` dot is hidden.
4. Search with ⌘F, and check that it still finds items in quiet projects.
5. Turn it off from the menu bar mark's right-click menu.

## Focus

### T256. The focus card stays on top, never in the header

Since 0.170.5. Run `/reset-tests`, then `/debug`.

1. Make `testing-guide` the focus (its group line's Focus Project). On Today with All picked, click the focus card: its page opens, with the FOCUS card at the top, above the project's card. No star after the title.
2. On the page: no box line under the project's card. The card's stacked box does that job: point at it for "Tick all 2", then click it for the Tick All ask, on the card. Cancel. Remove Focus is at the page's foot.
3. Click the card again: nothing changes.
4. Open Tasks with it picked: the same card leads, and no count line under the project's card.
5. Pick `test-rounds`: the card still shows `testing-guide`'s focus, and under the project's card "N open in M files", with no box.
6. Click a section's focus card (focus any section first): its detail shows its own card once, with nothing pinned above it.
7. On Posts, open the focused project's or a focused post's detail: the card stays on top.
8. Remove the focus.

### T252. A focused project's count matches its page

Since 0.170.3. `/debug`, with thwarter as the focus (its group's Focus Project): it has a `TESTING.md`.

1. Remove thwarter's focus for a moment and pick thwarter on Today: note "All N tasks" under Next.
2. Make thwarter the focus again and click its focus card: its page opens, the card on top (since 0.170.5 the card's box replaces the line under the project's card, T256).
3. Point at the card's box: its tip reads "Tick all N", the same N.
4. Show › Tests on thwarter lists nothing: since 0.170.4 its `TESTING.md` is a guide, with no tests (T255).

### T251. A project's focus is its project page

Since 0.170.3. `/debug`, with fugu as the focus (its group's Focus Project), or `starter-timer` in `tools/debug.sh test --folder .build/demo-world`.

1. On Today with All picked, click the focus card: Today picks fugu and shows its page, with no "fugu · Focus" detail. (Since 0.170.5 the header has no star, and the card stays on top, T256.)
2. The FOCUS card leads the page, with its stacked box (since 0.170.5; before that a box line sat under the project's card, T256).
3. Below it, every open task as fugu's Tasks view lists them: `PLAN.md` by phase, the current one open with its bar, the done phases folded, then the other files' sections. No Next card, no "All N tasks →".
4. Tick a task there: it ticks and holds its place a moment, as on Tasks. The arrow keys move through every task.
5. Click the stacked box: "Tick N open tasks in M files and end the focus?" with Cancel and Tick All. Cancel leaves everything as it was.
6. Remove Focus at the page's foot ends the focus: the page goes back to Next and "All N tasks →", and the tasks stay open.
7. Make a section the focus (its heading's Focus Section) and click its card: its detail opens, as before.

### T240. A focused file's last task moves the card on, with no offer

Since 0.166.9. Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › A file's focus moves on, then check:

1. In `file-focus-next`'s scope, tick "Last task in the file": notes.md's `#focus` line goes, and the card shows "Up next" straight away, with no offer.
2. In `file-focus-last`'s scope, tick the same task: the card reads "What is your focus today?", even if you'd already picked a focus today.
3. Ending a single task's focus still offers what's next (`offer-file`'s "Tick me first").
4. ⌘Z each tick: notes.md's `#focus` line and the task's box come back.

### T230. A project's focus detail draws its tasks as Tasks does

Since 0.163.5. `/debug`, with fugu as the focus (its group's Focus Project), or `starter-timer` in `tools/debug.sh test --folder .build/demo-world`.

1. Pick fugu and note its Tasks view: `PLAN.md` by phase, "5. Default design" open with its bar, 6–10 folded with theirs, then the other files' sections.
2. Click the focus card (since 0.170.3 this opens fugu's page, T251, and the page lists the same groups). The detail shows the card, the "N open in M files" line, then the same groups as step 1: the same phases open and folded, the same bars, the same sections.
3. Open a folded phase in the detail: it opens as on Tasks. Tick a task there: it ticks and holds its place a moment, as on Tasks.
4. Focus a section (its heading's Focus Section) and open its detail: its heading and tasks, as before, in one card.
5. Focus a single task and open its detail: its section around it, its own line outlined, as before.

### T167. The `#p0s` focus ends when lowered or snoozed, and leaves out tests

Since 0.144.1. Uses `focus-p0s/`.

1. Kiosk's TESTING.md has "T1. The card reader recovers… `#p0`": the P0 card doesn't list it. Focus the `#p0s` from the P0 card: the focus card reads "2 `#p0` tasks".
2. Tick both `#p0s` in their files, leaving the test line open: the P0 card goes and the menu bar dot hides. Run the checkouts in step 6, then go on.
3. Focus the `#p0s` again. Right-click ledger's `#p0` › Priority › P1: the card reads "1 `#p0` task".
4. Right-click kiosk's `#p0` › Snooze: the focus ends and the card offers what's next, as on a tick. ⌘Z: the `#p0` and the focus are back.
5. Again with Priority › None on it: the same.
6. Run `git -C ~/projects/test/focus-p0s/kiosk checkout .` and the same for `ledger`.

### T159. Focus the `#p0s`, from Today's card and the menu bar mark

Since 0.142.0. Uses `focus-p0s/`.

1. On Tasks › Today, with a focus on the card, right-click the P0 card's label: Focus. Focus Now · Cancel · Focus Next shows under the label.
2. Focus Next: the card stays, and its "1 of N" counts one more. ›: the next is "N `#p0` tasks", with the Terracotta chip.
3. Right-click the P0 card again: Remove Focus. Pick it, then Focus again and Focus Now: the card reads "N `#p0` tasks", with "Next: …" under it and no box.
4. Click the card: the header reads "Today · Focus". Below it: the card in full, "0 of N done" with a bar, the `#p0s` by project, each with its box, then Remove Focus.
5. Click "0 of N done": only Tasks and Since show.
6. Go back. In `focus-p0s/ledger/TODO.md`, change its `#p0` to `#p1` and save: the count drops by one. Add `- [ ] Call the bank #p0` and save: it goes up by one.
7. On All projects, click the card: the header reads "All · Focus".
8. Right-click the menu bar mark: the menu leads with Remove Focus. Pick it: the card goes back to the focus before. Right-click the mark again: Focus the `#p0s` ▸ Focus Now, Focus Next. Pick Focus Now.
9. In the detail, tick each `#p0` one by one. On the last, the detail goes back and the card offers what's next. ⌘Z: the last `#p0` is open again, and so is the focus.
10. Run `git -C ~/projects/test/focus-p0s/kiosk checkout .` and the same for `ledger` to start over.

### T157. The slim focus card, its detail and Tick All

Since 0.140.0. Uses `focus-simpler/`.

1. In `focus-simpler`'s scope, the card reads "Search at scale", its prose under it in two lines, with a Stack box on the left. No folder icon, count line or ▶.
2. Click the card: the header reads "focus-simpler · Focus". Below it: the card in full, "PLAN.md · 1 of 4 done" with a bar, the section's tasks, and Remove Focus.
3. Click "PLAN.md · 1 of 4 done": Project, File (with Show in Finder), Tasks and Since show.
4. Click the title: PLAN.md opens at the heading.
5. Click the Stack box: "Tick 3 open tasks and end the focus?" with Cancel · Tick All. Cancel, then click it again and Tick All.
6. All three are ticked, the heading's `#focus` is gone, the detail goes back, and the card offers what's next.
7. One ⌘Z puts the ticks and the tag back.
8. Focus a single task elsewhere and click its card: the same detail, its section around it, its own line outlined.
9. In the detail, click the header's title: it goes back. Esc does too.

### T128. A long focus stops at half the panel

Since 0.125.1. Run `/reset-tests`, then `/debug`, and open Tasks on `long-focus`.

1. Folded, the card shows two lines ending in "…".
2. Click the card: it opens, and stops at about half the panel's height. The text fades at its foot. The border, the box, and the source line under the text all show.
3. Scroll over the card: its text scrolls, not the list under it. At the end, the fade goes.
4. Click the card again, or press Esc: it folds back to two lines.
5. Make the panel shorter (drag its bottom edge, or use a smaller screen): the opened card still stops at about half.

### T111. Peek and Skip on the focus card

Since 0.118.0. Run `/reset-tests`, then `/debug`, and open Tasks › `peek-queue`.

1. The card reads "First up", with ‹ 1 of 4 › on the FOCUS line; ‹ is faint and does nothing.
2. Click ›: the card shows "Second in line" and "2 of 4", with a dashed edge, no glow and Dim text. Its row in the list is tinted green. Skip · Focus Now sit at the card's foot, Focus Now in green.
3. Press ⌥→ twice: "4 of 4", and › is faint. Press ⌥←: "3 of 4". Press Esc: back on "First up", the card solid again.
4. Step to 2 and click Skip: the card returns to "First up". Step through: First up, Third, Fourth, then Second, whose card says "Skipped today" in faint text. Nothing in TODO.md changed.
5. Step to "Fourth in line" and click Focus Now: it's the front. Step once: "First up" is right behind it. TODO.md is unchanged.
6. Right-click the card: Skip is first, above the usual menu.
7. Step to 2, close the panel and open it again: the card is back at the front. Do the same, switching to Today and back.
8. Step to 3 and tick its box: it's ticked in TODO.md, no "what's next" offer appears, and the card stays at 3 (now the next item). Press ⌘Z.
9. Tomorrow, Second is back in its usual place.

### T205. Copy on the focus card, whatever the focus

Found on 0.157.0. Run `/reset-tests`, then `/debug`.

1. On Today, right-click `focus-a-group`'s group line and choose Focus Project. Right-click the focus card: Copy is there, beside Go to Project and Remove Focus. Choose Copy: the clipboard holds the project's name, then its open tasks as a Markdown list, and the copy shows on Clipboard under focus-a-group.
2. Right-click the card's Next line, then its title: the menu is the same each time.
3. Make a task the focus, then a section, a file, a phase and a post in turn, and for each right-click the card: Copy is there each time and copies what the item's own right-click Copy does.
4. Focus the `#p0`s from Today's card: Copy is there and copies "Top priorities" and the open `#p0`s as a list, or say if it's left out on purpose.
5. Since 0.157.1, click each focus card to open its detail, then right-click the detail's card: the same menu, Skip aside.
6. Remove the focus when done.

### T109. Focus a project or a phase

Since 0.115.0. Run `/reset-tests`, then `/debug`.

1. On Today, right-click `focus-a-group`'s group line: Focus Project leads the menu. Pick it: the card shows a folder, "focus-a-group", "6 open tasks in 3 files" and "Next: Ship the beta `#p1`". Its group leads Today, and nothing in the folder changes (`git -C ~/projects/test/focus-a-group status` is clean).
2. Click Next: TODO.md opens at that line. Right-click the card: Go to Project, then Remove Focus.
3. Quit and relaunch with `/debug`: the project is still the focus. Settings › Advanced › Reset, then look again: it's still the focus.
4. Right-click the group line: it reads Remove Focus. Pick it: the card goes. Press ⌘Z: it's back.
5. In `focus-a-group`'s own scope, right-click its name in the title: Focus Project, or Remove Focus, leads that menu too.
6. In its plan, right-click the "Beta" phase line: Focus Phase leads the menu. Pick it, then Focus Now. The phase opens beside "Build", which stays open, with a `#focus` chip after its name, and PLAN.md's "## Beta" heading ends in `#focus`. The card shows "Beta", "focus-a-group · PLAN.md · 2 open tasks" and "Next: Notarize".
7. Tick both Beta tasks: the second tick takes `#focus` off the heading. Press ⌘Z once: the task and the tag come back.
8. Right-click the "notes.md" heading › Focus File: nothing is written to notes.md, and the card shows it. Tick its task: the focus ends. Press ⌘Z once: the task and the focus come back.
9. On Posts, in `focus-bare-line`, pick Remove Focus on the draft: its `#focus` line goes from the file, as before.

### T103. Focus a section or a file

Since 0.113.0. Run `/reset-tests`, then `/debug`.

1. In `focus-a-block`'s scope, the card shows "Launch", "focus-a-block · notes.md · 2 open tasks" and "Next: Typed by hand", with no box.
2. Right-click "Before the beta": Focus Section and Focus File lead the menu. Pick Focus Section: Focus Now · Cancel · Focus Next shows under the heading.
3. Pick Focus Now: the card shows "Before the beta", and its heading gets a `#focus` chip (and `#focus` at the end of its line in TODO.md).
4. Tick both its tasks: the second tick takes `#focus` off the heading. Press ⌘Z once: both come back.
5. Under Show › Tests, right-click "Round 2" and pick Focus File, then Focus Next: the file joins the queue, and since 0.115.0 nothing is written to TESTING.md. Pass one test and fail the other: its focus ends, and one ⌘Z brings back the last test and the focus.
6. Right-click a focused heading: its item reads Remove Focus (Remove Focus from File for a focused file), and picking it takes the tag out.

### T86. Tag chips have a gap; the offer's file line is short

Since 0.107.5. Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › An offer says where it's from, then check:

1. On the offer, and on any row with two tags side by side ("#todo `#focus`"), the chips have a clear gap between them.
2. The offer's line under a task reads only "TODO.md:4" in its project's scope, and "focus-queue · TODO.md:4" on Today. A click opens the file there.
3. On your own folders, rows with a tag mid-sentence still read evenly: is the gap beside a chip right, or too wide?

### T85. The focus offer says where it came from

Since 0.107.4. Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › An offer says where it's from, then check:

1. On your own folders, finish a focus on Today: the offer names its project and file, or reads as a file's card.
2. Does the "project · file:line" line under an offered task read as context, or is it too much on the offer?

### T84. A post's focus card

Since 0.107.3. Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › A post's focus card, then check:

1. On one of your own focused drafts, the card on Tasks has no ▶, and a click on it opens the post's detail on Posts.
2. ‹ on the detail goes back to where Posts was, not to Tasks. Is that the right way back?
3. A task's focus card in a site's project still has its ▶, and a click still folds and unfolds it.

Earlier result: step 2: yes, ‹ back to Posts is right (the user, 2026-10-23).

### T82. A post's focus ends on publish

Since 0.107.0. Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › A post's focus ends on publish, then check:

1. A focused draft with nothing open stays on the card as "… · no open tasks". Is that the right nudge to publish, or does it need words like "ready to publish"?
2. Do the warning's three choices read right: Publish As Is, Cancel, Publish and End Focus? (The commander's labels; yours to revise.)
3. On your own sites, focus a draft and publish it with Publish and End Focus. Then check `git status` in that site.

### T76. `#focus` in a post's title

Since 0.103.0. Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › Title focus, then check:

1. On one of your own drafts, add `#focus` to its title in Obsidian and save: within a second or two it's the focus card, titled without the tag, and its row shows the "focus" chip.
2. Try a bare title (`title: Sidebars #focus`, no quotes) and a TOML one (`title = "Sidebars #focus"`): both make it the focus.
3. Finish its last task: the tag leaves the title, and the title's quotes and spacing are as they were.
4. Does a title's `#focus` feel better or worse than the bare `#focus` line?
5. (0.103.1) Publish a draft whose title has `#focus` and tasks open: the warning reads "N tasks still open in this post, and its title has `#focus`." Publish Anyway leaves the title as it was.

### T73. Tasks in a post, and a file as the focus

Since 0.102.0. Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › Tasks in a post, then check:

1. Click the post: its detail opens (since 0.162.0, the row no longer expands). Its tasks' boxes line up, and the gaps above and below the list are even.
2. On w42, the manifesto draft lists its seven bracketed tasks, each by its bracket's words, and its folded row shows "☐ 7".
3. A `(#p1)` written in prose now reads as a priority. If a file of yours changes meaning because of this, note it here.
4. How does a whole file as the focus feel, finishing on its own when its last task is ticked? (The user: "This still feels weird, but we'll playtest.")

### T47. A task focused by its heading is put aside with Snooze

Since 0.91.1. Run `/reset-tests`, then `/debug`, and test on your own copy. Uses `~/projects/test/focus-heading/`.

1. In focus-heading's scope, right-click the focus card's "Ship the heading test". Snooze sits where Remove Focus would be, with no second Snooze lower down (0.91.1).
2. Pick Snooze. The line in `TODO.md` gains `#snooze`, the `## Goals` heading is unchanged, and "Then the next goal" takes the focus.
3. Press ⌘Z: "Ship the heading test" is the focus again. Select it and press F: it's snoozed again.
4. Search for "Ship the heading test", right-click it › Unsnooze: it's the focus again.

### T4. Lists scroll cleanly under the pinned focus card

Since 0.65.2.

1. Scroll a long list in Today.
2. Check that it reads well scrolling under the pinned focus card and progress line.
3. Check that a tall card's hard bottom edge looks right (question 42 kept the hard edge).

### T3. Queued focus items show as rows on Today

Since 0.65.2; was question 43.

1. Open Today in a group with more than one `#focus`.
2. Check that the queued items show as rows with the `#focus` chip, and that only the card's item is missing from the list.

### T1. Focusing adds to the queue: Focus Now, Cancel, Focus Next

Since 0.65.0; was question 41. Uses `focus-queue/` in the playtest folder.

1. Focus an item in a group that already has a focus.
2. Check that the row offers Focus Now · Cancel · Focus Next, with Focus Next as the primary (Return).
3. Try each of the three.
4. Tick off the front item.
5. Check that the offer is the item queued behind it.

## Posts and Preview

### T279. Quitting stops every preview server, children too

Since 0.173.22. Needs `/test-starters` run once. Run `/reset-tests`, then `/debug`.

1. Press ▶ on `eleventy-real` and `jekyll-real` (a `bundle exec` server). Once both are up, `pgrep -fl "eleventy|jekyll"` lists them.
2. Quit Space Command from its menu. `pgrep -fl "eleventy|jekyll"` lists nothing, straight after it's gone.
3. Run `/debug` again and press ▶ on both: each starts on its first port, with no "in use" error.

### T277. An Eleventy preview answers only on this Mac

Since 0.173.15. Needs `/test-starters` run once. Run `/reset-tests`, then `/debug`.

1. Press ▶ on `eleventy-real`. Once it's up, run `lsof -nP -iTCP -sTCP:LISTEN | grep node`: its port is on `127.0.0.1`, never `*` or `[::]`.
2. Show Log: it has a line saying the server listens on 127.0.0.1 only.
3. Press ■, then ▶ on `hexo-real` and `jekyll-real` in turn: `lsof` shows each on `127.0.0.1` too.

### T275. Stopping a Preview stops its whole server, and a crash's leftovers go at launch

Since 0.173.9. Needs `/test-starters` run once. Run `/reset-tests`, then `/debug`.

1. Press ▶ on `eleventy-real` (an `npx` server). Once it's up, run `pgrep -fl eleventy`: it lists the server.
2. Press ■. `pgrep -fl eleventy` lists nothing within two seconds.
3. Press ▶ again, then run `kill -9 $(pgrep -x "Space Command")` to stand in for a crash. `pgrep -fl eleventy` still lists the server.
4. Run `/debug`. Within a moment of launch, `pgrep -fl eleventy` lists nothing.
5. With Caps Lock on, press ⌘W with the panel in front: it hides. Press ⌘, : Settings opens.

### T272. Unpublish a TOML post with a [params] table

Since 0.173.6. Needs `hugo`. Run `/reset-tests`, then `/debug`.

1. In a test Hugo site, give a published post TOML front matter: `+++`, `title = "Tables"`, a blank line, `[params]`, `  author = "me"`, `+++`.
2. Unpublish it from Posts. The file now has `draft = true` under the title, above the blank line and `[params]`; `author` is still there.
3. Press ▶: the post is listed only as a draft (it's served with drafts, and `hugo` without `-D` leaves it out).
4. Add ` # for now` after `draft = true` and Publish: the line reads `draft = false # for now`.

### T267. Preview on a Hugo site whose path has a space, and Hexo kept to this Mac

Since 0.173.1. Needs `hugo`. Run `/reset-tests`, then `/debug`.

1. In a test Hugo site's config, set `baseURL = "https://example.org/my blog/"`. Press ▶ on its Posts group.
2. The preview starts and opens `http://127.0.0.1:<port>/my%20blog/` with the site's pages. Show Log's "Running:" line has the `--baseURL` value in single quotes.
3. Put the `baseURL` back. Run `/test-starters` if `hexo-real` isn't there, reset again, and press ▶ on `hexo-real`.
4. Show Log's "Running:" line ends with `-i 127.0.0.1 -p <port>`. From another device on your network, `http://<this Mac's address>:<port>/` doesn't answer.

### T242. Preview opens the site behind the panel, in front, or not at all

Since 0.168.0 (a post's Preview under "Don't open it" since 0.168.1). Needs `hugo`. Run `/reset-tests`, then `/debug`, and pick test on Posts. Have your browser open behind the panel.

1. Open Settings › Sites. Under Preview, "When Preview starts" reads "Open the site in the background", with "Preview on a post always opens its page in front." under it.
2. Type "background" in Settings search: When Preview starts is found.
3. On Posts, click `preview-site`'s ▶. Once it's up, the site loads in your browser, but the browser stays behind and the panel keeps the screen.
4. Stop it. Open the post "A post with a slug" and click its ▶. Once it's up, the browser comes forward on `/blog/posts/renamed/`. Stop it.
5. Set When Preview starts to "Open the site in front". Start `preview-site`: the browser comes forward on the site. Stop it.
6. Set it to "Don't open it". Start `preview-site`: it comes up and nothing opens. Stop it.
7. Still on "Don't open it", open "A post with a slug" and click its ▶: once it's up, the browser comes forward on `/blog/posts/renamed/`. Stop it, and set the choice back to "Open the site in the background".
8. If you had turned off the old "Open the site in your browser when Preview starts" before 0.168.0, the choice reads "Don't open it" the first time you open Settings › Sites.

### T241. Site info's Preview row is its own line while Preview starts

Since 0.168.0. Needs `hugo`. Run `/reset-tests`, then `/debug`, and pick `preview-site` on Posts.

1. Click Site info under its name: Folder, Config, Live and Preview each read as a line of their own, evenly spaced.
2. Click ▶ and watch the Preview row while it reads "Starting…": its label stays level with "Starting…", the gap from Live to Preview matches Config to Live, and "Live" and "Preview" never read as one label.
3. Once it's running, then after you stop it ("Not running"), the spacing stays the same.
4. Start `preview-broken` and open its Site info: the Preview row's label is level with the cause in Terracotta, its own line under Live.

### T232. Preview starts and stops, with its details in the site card

Since 0.167.0, its row since 0.167.1 (was one ▶ with a drop, 0.164.0). Needs `hugo`. Run `/reset-tests`, then `/debug`, and pick test on Posts.

1. `preview-site`'s header has a Dim ▶ at its right; its tooltip is Start Preview.
2. Click it: ▶ becomes ⏹ in Sage, fading about once a second, and nothing else in the header moves.
3. Once it's up, the site opens in your browser at its `/blog/` address, behind the panel (since 0.168.0), and ⏹ fades slowly, about every 3 seconds, with no echo. Its tooltip is Stop Preview.
4. Pick `preview-site` in the title and click Site info under its name: Folder and Config are plain paths, then Live and Preview, each a dot and an address, with a Show Log icon at Preview's right. The ⚙ at Site info's right opens `preview-site`'s page in Settings › Sites.
5. Hover Preview's address: its tooltip has the full address, the command it ran (with `--port`), and "Started at" with the time. Click it: the site opens again. Click the Show Log icon: Console opens the site's log.
6. In `preview-site/layouts/home.html`, delete the closing `}}` of `{{ .Site.Title }}` and save. Within a second or two, an Amber dot shows on ⏹.
7. The Preview row shows, in Amber under the address, "The last change didn't build: layouts/home.html, line 1. Still serving the build before it."
8. Put the `}}` back and save: the Amber dot and the Amber line go by themselves.
9. Click ⏹: the server stops at once, with no confirmation, ▶ is Dim again, and the row reads "Not running", with the command in its tooltip.
10. Click ▶, and click ⏹ again while it's still fading quickly: the start is cancelled and ▶ is Dim.
11. Right-click ▶: Start Preview, a separator, Show Server Details, and Show Log. Start it, then right-click ⏹: Stop Preview, Open Site, a separator, Show Server Details, and Show Log. Try Open Site.
12. Open the post "A post with a slug", then click its ▶: once it's up, the browser opens `/blog/posts/renamed/`.
13. On the post's detail, right-click ⏹ › Show Server Details: Posts switches to `preview-site` with its details open and the Preview row lit for a moment. Click ‹: you're back on the post's detail. Stop the server.
14. On Tasks › All tasks, `preview-site`'s group has the same button. Start it, then right-click › Show Server Details: Posts opens on `preview-site`, the row lit. Click ‹: you're back on All tasks. Stop it there.
15. Back on Posts with All picked, click `preview-broken`'s ▶: it fails, turns ▶ in Terracotta, and Posts switches to `preview-broken` with its details open by themselves. The Preview row has the cause in Terracotta with the Show Log icon at its right, how it ended, each error and its place, Full error, and Posts Help, then Copy and Add as Task, leading.
16. Click Add as Task: the new-task card opens under the header, with the cause as its text. Cancel.
17. Click the Terracotta ▶: it fails again, and this time nothing switches or opens by itself.
18. Settings › Sites: set When Preview starts to "Don't open it". Start `preview-site` again: it comes up and nothing opens. Stop it, and set it back to "Open the site in the background".

### T227. Settings › Sites lists sites, each with its own page

Since 0.163.2 (the heading and the missing Preview row since 0.163.3). `/debug`, your own folders, with at least two sites.

1. Open Settings › Sites: Show posts for sites, Treat sites inside a project as projects and (with it on) Never treat these as sites come first, with no Preview section, then a Site settings group with one row per site, its kind under its name and a › at the end.
2. A site with its own Preview command or image folder says so under its name, e.g. "Hugo · own Preview · own Images"; one with nothing of its own shows just its kind.
3. Click a row: the pane shows "‹ Sites", the site's name as its title, and every row it had before, System and Recent included.
4. Set its Images field, then click ‹ Sites: the list is back, and the row now ends "own Images". Clear the field again.
5. Open a site, then click Sites in the sidebar: the list is back.
6. In Posts, open a site's details and click Site settings…: Settings opens straight on that site's page.
7. Type part of a site's name in Settings search: it's listed by its name, with Sites › Site settings under it; click it and its page opens.
8. Search for "draft note": its match opens the Sites list.
9. Open a Hugo site's page with its Preview field blank: the field's grey prompt is Hugo's command, and the note under Preview reads "Blank runs Hugo's own server."
10. Search for "command": there's no shared Preview › Command match any more.

### T229. ▶ on every site's group and project card, stopped or running

Since 0.163.4. Needs `hugo`. Run `/reset-tests`, then `/debug`, with Settings › Sites › Treat sites inside a project as projects off.

1. On Tasks › All tasks, `preview-no-posts`'s group header has a Dim ▶ at its right, before its +, with nothing running.
2. Click ▶ there: it pulses "starting", then shows `● :1313` and ■, and stays on the header. Click ■: back to ▶, still on the header.
3. On Posts, right-click `preview-hidden` › Hide Posts (or leave it hidden if it already is). Back on All tasks, its group still has ▶, and it starts and stops there.
4. `preview-nested-one`'s group has ▶, and its `:1313` opens the docs site ("Nested docs").
5. `preview-nested-two`'s group has no ▶. `blogs/` (a plain Markdown blog) has none either.
6. Pick `preview-no-posts` from the scope menu: its project card's folded line ends with ▶, after the activity bars, and its groups have none. Click ▶: it starts without opening or folding the card. Click the line elsewhere: the card opens, with no Preview row in it.
7. Break it: in Settings › Sites › `preview-no-posts`, set Preview to `hugo server --nope`, then ▶ on the card: the error line shows under the folded line, with Details. Clear the field again.
8. Turn on Treat sites inside a project as projects: `preview-nested-one/docs` gets its own group with ▶, and `preview-nested-one`'s group has none.

### T228. A Preview command you set before 0.163.3 moves to each Hugo site

Since 0.163.3. Only if you changed Settings › Sites › Preview › Command before 0.163.3; otherwise mark it passed.

1. Before updating, note your shared Preview command and which Hugo sites have their own.
2. Run `/debug` on 0.163.3 and wait for the first scan.
3. Open each Hugo site's page in Settings › Sites: one that had no command of its own now shows your old shared command in its Preview field, and one that had its own keeps it.
4. Press ▶ on one of those sites in Posts: it runs that command.
5. Quit and relaunch: nothing changes, and a Hugo site added later starts blank, running Hugo's own server.

### T225. Preview on each real starter blog

Since 0.163.0. Install the tools you want to try (`gem install jekyll bundler`, and Node for the rest), run `/test-starters` once (it downloads each starter), then `/reset-tests` and `/debug`. Each starter is in `~/projects/test` as `jekyll-real`, `hexo-real`, `eleventy-real` or `astro-real`; one whose tool wasn't installed is missing.

1. Posts lists each real starter as its kind of site, with the starter's own posts.
2. ▶ on each: it pulses "starting", then shows `● :<port>`, and Preview on a post opens its page in the browser, styled by the starter's own layout.
3. Publish and Unpublish a post on each, and New post: the starter's server picks the change up, and the page follows on reload.
4. Quit the app: no server is left (`pgrep -fl "jekyll|hexo|eleventy|astro"`).

### T224. Every kind of site inside a project is a project

Since 0.163.0. Run `/reset-tests`, then `/debug`, in `~/projects/test/sites-in-project/`.

1. Settings › Sites reads "Treat sites inside a project as projects" (on) and "Never treat these as sites". Search Settings for "jekyll": the switch is found.
2. The picker lists sites-in-project, and under it sites-in-project/blog and sites-in-project/companion as projects of their own. Settings › Folders marks both with a globe.
3. Posts lists the blog as a Jekyll site, with Inside, draft and Inside, first, and the companion as an Astro site with Companion note. Neither shows twice, and neither has a Notes list.
4. tests/demo isn't a project: Settings › Advanced › Hidden lists it, and Treat as Project makes it one.
5. Turn the switch off: blog and companion stop being projects, and Posts shows them under sites-in-project, as sites inside it (offered with Show Posts if they wait). Turn it back on.
6. On a plain repo of yours, Treat as Blog on a dated folder inside it: the folder becomes a project of its own. Stop Treating as Blog takes it back.

### T221. A click on a post opens its detail

Since 0.162.0. `/debug`, a site with drafts and published posts.

1. Click a post's row once: its detail opens at once, and ‹ comes back to the list where it was. The row never expands in place.
2. The detail's foot has Focus, Edit, Preview and Publish for a draft, or Edit, Preview and View on site for a published post, as the expanded row did.
3. Double-click a post: it opens in its editor (the detail also opens behind it).
4. Right-click a row: Publish or Unpublish, Focus, Edit, Preview, View on site when built, Open With, Show in Finder and Copy. On a draft with open tasks, or the focus, Publish opens the detail and asks there.
5. With a post's detail open, F makes it the focus, or not.

### T215. Astro sites on Posts

Since 0.161.0. Run `/reset-tests`, then `/debug`, in `~/projects/test/astro-site/` and `astro-two/`.

1. Posts › All sites lists astro-site, its posts from `src/content/blog`, the one collection its `content.config.ts` names.
2. Its draft is Sidebars, revisited, with "the second half" as its note. Its posts are Using MDX (an `.mdx` file) and First post, dated Jul 8th, 2022 from `pubDate: 'Jul 08 2022'`.
3. First post reads Live, since `dist/blog/first-post/index.html` is there. Right-click it: View on site opens https://astro.example/blog/first-post/.
4. All posts offers two cards for astro-two, `src/content/blog` and `src/content/notes`. Treat as Blog on notes: it's listed as a site, and Settings › Sites names its System Astro.
5. Settings › Sites: astro-site's New posts reads `src/content/blog/`, and Preview's grey text is `npx astro dev`.
6. In the demo world with the help overlay, sourdough-book's Posts scope offers its companion site's recipes ("… is an Astro site inside sourdough-book") beside its Jekyll site. Show Posts lists "A starter from scratch" as a draft, with "day five's photos" as its note.

### T216. Publish, Unpublish and New post on Astro

Since 0.161.0. After T215. Watch each file in your editor.

1. Publish Sidebars, revisited: `draft: true` becomes `draft: false`, and its `pubDate` stays. ⌘Z puts it back.
2. Unpublish First post: it gets `draft: true`. ⌘Z puts it back.
3. On astro-two's notes, Unpublish Two: it says the collection has no drafts, so the next build publishes it anyway, and nothing changes.
4. On astro-site, click + and type "Pantry list": the row says it makes `src/content/blog/pantry-list.md` as a draft. Press Return: it has every field Sidebars, revisited has, with the title filled in, today as `pubDate`, `draft: true`, and `description: ""`.
5. On astro-two's notes, the + row says it goes live on the next build, and the new post has no `draft:`.
6. ⌘Z takes each new post away.

### T217. Preview on Astro

Since 0.161.0. After T215. Needs Node, then `npm create astro@latest`'s packages (`npm install astro` in astro-site). Step 1 also works without them.

1. Without Node: ▶ says "Preview needs npx", with `brew install node`.
2. With Astro: ▶ on astro-site pulses "starting", then shows `● :<port>`, its own port rather than 4321 if that's taken. Preview on Sidebars, revisited opens /blog/sidebars-revisited/.
3. Quit the app: `pgrep -fl "astro dev"` shows none of its servers left.

### T212. Eleventy sites on Posts

Since 0.160.0. Run `/reset-tests`, then `/debug`, in `~/projects/test/eleventy-site/` and `eleventy-two/`.

1. Posts › All sites lists eleventy-site, its posts from `content/blog/`, the folder its data file tags `posts`.
2. Its drafts are Sidebars, revisited (with "the second half" as its note) and Held back (`permalink: false`). Its posts are Rye week (a folder post) and First loaf.
3. First loaf reads Live, since `_site/blog/first-loaf/index.html` is there. Right-click it: View on site opens https://eleventy.example/blog/first-loaf/.
4. All posts offers "notes looks like a blog" for `eleventy-site/content/notes`, and two cards for eleventy-two: `src/news` and `src/journal`.
5. Click Treat as Blog on news: it's listed as a site of its own. Settings › Sites names its System Eleventy and has Stop Treating as Blog. Its posts' View on site isn't offered, as the site names no address.
6. Settings › Sites: eleventy-site's System reads Eleventy, New posts reads "Beside the newest post", and Preview's grey text is `npx @11ty/eleventy --serve`.
7. In the demo world with the help overlay, starter-timer's Posts scope offers its docs site's news ("… is an Eleventy site inside starter-timer") beside its Hexo blog. Show Posts lists "What's coming in 0.5" as a draft with "the screenshots" as its note.

### T213. Publish, Unpublish and New post on Eleventy

Since 0.160.0. After T212. Watch each file in your editor.

1. Publish Sidebars, revisited: `draft: true` becomes `draft: false`, and today's date is added as its `date:`. ⌘Z puts it back.
2. Publish Held back: its `permalink: false` line goes, and it keeps its own `date:`. ⌘Z puts it back.
3. Unpublish First loaf: it gets `draft: true`. ⌘Z puts it back.
4. Click + and add "Pantry list": it's written in `content/blog/`, beside the newest post, not inside `rye-week/`. ⌘Z takes it away.

### T214. Preview on Eleventy

Since 0.160.0. After T212. Needs Node, then `npm install` in eleventy-site. Step 1 also works without it.

1. Without Node: ▶ says "Preview needs npx", with `brew install node`.
2. With Node: ▶ on eleventy-site pulses "starting", then shows `● :<port>`, its own port rather than 8080 if that's taken. Preview on First loaf opens /blog/first-loaf/.
3. Quit the app: `pgrep -fl eleventy` shows none of its servers left.

### T206. Jekyll and Hexo sites on Posts

Since 0.158.0. Run `/reset-tests`, then `/debug`, in `~/projects/test/jekyll-site/` and `hexo-site/`.

1. Posts › All sites lists jekyll-site and hexo-site.
2. jekyll-site's drafts are Sidebars, revisited (with "the second half" as its note) and Held back. Its posts are Rye week, First loaf and Soup, newest first. Notes isn't listed.
3. Rye week is dated Oct 20th, from its name.
4. First loaf reads Live, since `_site/2026/10/01/first-loaf.html` is there. Right-click it: View on site opens https://jekyll.example/2026/10/01/first-loaf.html.
5. hexo-site's draft is Stew night, and its post is First loaf, which reads Live. About isn't listed.
6. Settings › Sites: jekyll-site's System reads Jekyll and hexo-site's reads Hexo. New posts reads `_drafts/` and `source/_drafts/`, and Preview's field is blank, with `bundle exec jekyll serve --drafts --future` and `npx hexo server --draft` as its grey text.
7. In `sourdough-book` and `starter-timer` of the demo world with the help overlay (`tools/demo-world.sh --help-shots`), each project's Posts scope offers "site is a Jekyll site inside sourdough-book" and "blog is a Hexo site inside starter-timer".

### T207. Publish and Unpublish on Jekyll and Hexo

Since 0.158.0. After T206. Watch each folder in Finder or your editor as you go.

1. Publish Sidebars, revisited on jekyll-site: the file moves from `_drafts/` to `_posts/<today>-sidebars-revisited.md`, with today's date as its `date:`, and it's listed with the posts.
2. Press ⌘Z: it's back in `_drafts/` as it was, with no `date:`, and nothing is left in `_posts/`.
3. Publish it again, then Unpublish it: it moves back to `_drafts/sidebars-revisited.md`, dropping the date from its name, and keeps its `date:`.
4. Publish Held back: it stays in `_posts/`, and its `published: false` becomes `published: true`.
5. Make Sidebars, revisited the focus from its row, then Publish it, and choose Publish As Is: the focus card follows it to `_posts/`. Unpublish it and remove the focus.
6. Publish Stew night on hexo-site: it moves to `source/_posts/stew-night.md`, and its `stew-night/` folder with `pot.png` moves with it. One ⌘Z puts both back in `source/_drafts/`.
7. Since 0.161.1, Unpublish Soup on jekyll-site: it moves to `food/_drafts/soup.md`, keeping its category folder, and its row still shows food. Publish it: it's back in `food/_posts/`, named by today. Nothing is added to the post.
8. Unpublish First loaf on hexo-site: it moves to `source/_drafts/first-loaf.md`, with its `first-loaf/` folder. ⌘Z puts it back.
9. `git -C ~/projects/test/jekyll-site status` and `git -C ~/projects/test/hexo-site status` show nothing you didn't leave changed.

### T208. New post on Jekyll and Hexo

Since 0.158.0. After T206.

1. On jekyll-site, click + and type "Bread, Again!": the row says it makes `_drafts/bread-again.md`. Press Return: it opens in your editor, with `layout: post` and `title: "Bread, Again!"`, and it's listed as a draft.
2. Type "Sidebars, revisited" in a new row: the field rings Amber, as the file is already there. Press Esc.
3. On hexo-site, add "Pantry list": `source/_drafts/pantry-list.md` has the scaffold's `scaffolded: yes`, with the title filled in.
4. ⌘Z takes each new post away.

### T209. Preview on Jekyll and Hexo

Since 0.158.0. After T206. Needs Jekyll (`gem install jekyll bundler`, then `bundle install` in jekyll-site) and Node (`npm install` in hexo-site). Steps 1 and 2 also work without them.

1. Without Jekyll: ▶ on jekyll-site says "Preview needs bundle", with `gem install bundler` to install it, and Show Log shows the search.
2. Without Node: ▶ on hexo-site says "Preview needs npx", with `brew install node`.
3. With Jekyll: ▶ on jekyll-site pulses "starting", then shows `● :<port>`, not 4000 if another server has it. Click Preview on Sidebars, revisited: its page opens.
4. With Hexo: ▶ on hexo-site starts it on its own port. Preview on Stew night opens its page.
5. Settings › Sites › Preview on jekyll-site: enter `jekyll serve --nope`, press Return, and ▶: it fails with Jekyll's own error. Clear the field: the grey default is back, and the next ▶ starts.
6. Quit the app: `pgrep -fl "jekyll|hexo"` shows none of its servers left.

### T210. Save to Post on Jekyll and Hexo

Since 0.158.0. After T206. Copy `~/projects/test/clipboard/retina-shot.png` in Finder before each step.

1. Save to Post on Sidebars, revisited (jekyll-site): the card says it saves to `assets/images/sidebars-revisited/`, learned from First loaf, with a `/assets/images/sidebars-revisited/…` link.
2. Save to Post on Stew night (hexo-site): it saves into `source/_drafts/stew-night/`, beside `pot.png`, linked by its name alone, since the site keeps post asset folders.
3. Settings › Sites › Images on hexo-site: its note reads "Blank follows its posts: each post's own folder." ⌘Z takes each image away.

### T193. A folder of dated posts becomes a blog

Since 0.156.0. Run `/reset-tests`, then `/debug`, and test on your own copy, in `~/projects/test/blogs/`.

1. Posts › All shows "journal looks like a blog" and "news looks like a blog", and nothing for `daily/`, whose files are named only by date.
2. Open the news card: it says 4 of its 5 Markdown files are dated. Click Not Now: the card goes. Settings › Advanced › Hidden lists `blogs/news`, "Looks like a blog". Click Show Again: the card is back.
3. Click Treat as Blog on news: news is listed on Posts as a site, with Drafts (Sketch, Upcoming, The first post) and its published posts (Links for October, Why stew) by their dates. It has a + (New post, T196) but no ▶ and no View on site. Press ⌘Z: it goes back to a card.
4. Treat journal as a blog: Today, Rye, again, and First loaf, newest first, dated by their names, two from their year folders.
5. Right-click news's name › Hide Posts: All posts offers it back as "news is a blog". Show Posts brings it back. Right-click again: Stop Treating as Blog puts it back to a card.
6. Make `kitchen-notes/news` a blog in the demo world, or any blog inside a project, then Hide Posts: in the project's scope, its card reads "news is a blog inside kitchen-notes", not "a Hugo site".
7. In a vault, or a project folder you made a project, right-click a note in a folder of posts: Treat “folder” as Blog makes that folder a blog, and its posts leave the notes.

### T194. Publish and Unpublish on a blog

Since 0.156.0. After T193, with news a blog. Watch each file in your editor as you go.

1. Publish Upcoming: its `published: false` becomes `published: true`, and it moves to the published posts. ⌘Z puts it back.
2. Publish The first post: `draft: true` becomes `draft: false`, and it keeps its `date: 2025-12-24`.
3. Publish Sketch: its title loses `#draft`, a front matter with today's `date:` is added at the top, and it lists under today.
4. Unpublish Why stew: `draft: true` is added. Unpublish a journal post (no front matter): a front matter with `draft: true` is made. ⌘Z undoes each.
5. Make a post the focus, then Publish it: you're asked first, as on a Hugo site, and Publish and End Focus does both in one ⌘Z.

### T196. New post on a blog

Since 0.156.0. After T193, with news and journal blogs.

1. Click + on news and type "A good stew": the row says it makes `a-good-stew.md` as a draft. Create Post: it's in Drafts, open in your editor, with `title:`, `draft: true` and no `date:`, plus any other fields news's newest post has, empty.
2. Click + on journal and type "Sidebars": it makes today's date and the title, `YYYY-MM-DD-sidebars.md`, beside journal's newest post, since journal names its posts by day.
3. Type a title whose file is already there: the field rings Amber and says so, and Create Post waits.
4. ⌘Z takes the new post away. Nothing is built, and no `hugo` runs.

### T195. Settings › Sites names each site's system

Since 0.156.0. After T193.

1. Settings › Sites (it was Hugo Sites) has a group per site, each starting with System: Hugo for a Hugo site, Markdown blog for news.
2. A blog's group has New posts, Recent and Stop Treating as Blog, with no Draft note or Preview. Stop Treating as Blog there works as on Posts.
3. Name a blog in the granted folder's `.spacecommand.toml`, with its path from there: `blogs = ["test/blogs/journal"]` in `~/projects/.spacecommand.toml` (`/reset-tests` takes `test/` entries out again). Its group says "Kept in .spacecommand.toml", and its right-click menu has a greyed "A Blog in .spacecommand.toml" in place of Stop Treating as Blog.
4. Settings search: "markdown" and "blog" find System and Stop Treating as Blog.

### T182. Preview names what Hugo removed, and the pages using it

Since 0.148.0.

This Mac's Hugo no longer fails on a removed `kind`, so a stand-in `hugo` prints the error. Run `/reset-tests`, then quit, then `tools/debug.sh -- --login-shell ~/projects/test/old-hugo-shell.sh`. On Posts:
1. ▶ on `preview-removed-field`. The card reads "`kind` in front matter was removed in Hugo 0.144", then Details.
2. Details: the hint box says it was removed in Hugo 0.144, that this Mac has Hugo 0.163.0, and that 7 pages use it. Five pages show, then "and 2 more". That shows all seven. `body-only.md` and `in-params.md` aren't listed.
3. Click a page: it opens in your editor at its `kind` line. The site isn't changed: `git status` in it shows nothing new from this.
4. Copy pastes the report with all seven pages under its Hint.
5. Both hints: ▶ on `preview-empty-theme`. It still leads with its theme line, and its Details has the theme's box. The stand-in's error adds the removed-field box too, here with "No page in the site's content sets it".
6. Quit, and run `/debug` to go back to your own shell. ▶ on `preview-broken` shows no such box.

### T181. A focus's detail shows Preview's error

Since 0.147.2.

Run `/reset-tests`, then `/debug`. On Tasks:
1. Make "A post on a broken site" (`preview-broken`) the focus, and open the focus's detail. Open its card's rows, and click ▶ on the Preview row. The error's one line and Details show under that row, at the card's width.
2. Details opens the popover. Add as Task opens the edit card under the line, fitting the card, with the line in its field. Esc cancels it.
3. Focus "A draft to preview" (`preview-site`), with nothing failing: the rows look as they did, with no gap under Preview.

### T180. Previews started together each get their own port

Since 0.147.1.

Run `/reset-tests`, then `/debug`. On Posts, with no preview running:
1. Click ▶ on `preview-site`, `preview-config-site` and one other site that builds, as fast as you can. Each ends on its own port, with no "address already in use" under any. The numbers can skip one another app holds.
2. Click each port: each opens its own site.
3. Click ■ on the first, then ▶ on it again: it starts, on a free port.

### T179. A post's detail shows Preview's error

Since 0.147.1.

Run `/reset-tests`, then `/debug`. On Posts:
1. Open a post on `preview-broken` (click its row, then its title's →), and click ▶ on the detail's title line. The error's one line and Details show under the title.
2. Details opens the popover. Add as Task opens the edit card in the detail, with the line in its field. Esc cancels it.
3. Open a post on `preview-site`, with nothing failing: the card looks as it did, with no extra gap under the title.
4. A site with a preview config (`preview-config-site`): ▶ on a post's detail still asks about the config, once.

### T166. A site's preview config is offered once

Since 0.144.0. Uses `preview-config-site/`.

1. On Posts, ▶ on `preview-config-site`: under its header, "Preview with tools/hugo.preview.toml?" with Not Now · Use It; nothing starts yet.
2. Use It: the server starts, and its home page reads "Preview config on". Settings › Sites › preview-config-site's Preview reads `hugo server -D -F --renderToMemory --config hugo.toml,tools/hugo.preview.toml`, and the Projects health card's Preview line shows it.
3. ■, then ▶: no ask. Clear the site's Preview field in Settings: ▶ still doesn't ask, and the home page reads "Preview config off".
4. `preview-config-waits/` mounts a missing `vendor/` folder: its ▶ starts without asking. `mkdir -p vendor && touch vendor/x` in it, after Settings › Advanced › Reset: ▶ asks.
5. In w42, ▶ asks about tools/hugo.preview.toml; Use It previews with /cdn/warped.js. Its tools/preview.sh is never run.

### T165. Preview renders to memory and links the address it opens

Since 0.144.0. Uses `preview-site/`.

1. Settings › Sites › Preview's command reads `hugo server -D -F --renderToMemory` (a saved `hugo server -D -F` moves to it).
2. Note `ls preview-site/public 2>/dev/null | wc -l`. On Posts, ▶ on `preview-site`, then open "A draft to preview": the page's links start http://127.0.0.1:<port>/blog/, never localhost.
3. ■, then `ls preview-site/public` again: no new files.
4. In w42, the same: `git status public/` shows nothing new.
5. Set the command to `hugo server -D -p 1400`: ▶ serves on :1400 and its links are http://127.0.0.1:1400/blog/. Clear it.

### T162. A post's title change is noticed

Since 0.142.1.

1. Change a draft's `title:` in its front matter and save.
2. Posts, the post's detail and Today's draft line show the new title within a moment, without a relaunch.

### T143. All posts, and a note as Today's draft in progress

Since 0.133.1. Run `/reset-tests`, then `/debug`.

1. On Posts, pick All: the title reads "All posts". Open a post's detail: ‹'s tooltip reads "Back to All posts".
2. Add a line to `~/projects/test/writing-vault/Chapter 4.md` and save. On Today, with All picked, the "Draft in progress" line names "Chapter 4 · Starters". Click it: the note opens in your editor.
3. Save a site's draft after that: Today's line names the post, and a click opens its detail on Posts.
4. Pick writing-vault on Today: the line names its draft; pick a project with no drafts: the line goes.

### T142. Posts lists every project's writing, and the picker's groups

Since 0.133.0. Run `/reset-tests`, then `/debug`, and follow the `writing-vault/` and `writing-repo/` line in `~/projects/test/README.md`. Then:

1. Open the title's picker. Where a folder's group is led by a project (w42, say), there's no heading above it, and the projects inside it are indented, reading their path inside it ("cdn", "themes/fugu"). A folder that isn't a project (not-a-chef's) keeps its heading.
2. Type part of an indented project's name: the result shows its full name.
3. On Posts, click the filter bar's choices in turn: All, Docs, Drafts, Live, Published. (Clicking the Posts tab again did this before 0.162.0; now it does nothing.)
4. Pick a repo with no README and no docs/, and no site inside: "No posts in <name>."

### T141. A post's buttons and labels

Since 0.133.0. Run `/debug`, and open Posts on a site with a draft and a published post.

1. Click the draft: its buttons read Focus · Edit · Preview · Publish, with Publish in Sage, and no ⓘ. Open its detail (its title's →): the foot reads Focus · Edit · Publish, drawn the same way.
2. Click a published post whose page is built: Edit · Preview · View on site, with View on site in Sage. One not built: Edit · Preview, neither in Sage.
3. Right-click a post's row, and the detail's header title: both menus read Edit (not Open), then Preview, View on site when built, Open With and Show in Finder.
4. Settings › General › Squash reads "Squash clipboard copies". On Clipboard, the ⋮ menu reads "Squash Clipboard Copies" in the same place as before.

### T133. Live drafts get their own heading

Since 0.128.1. Run `/debug`, and open Posts with All picked.

1. On a site with live drafts (not-a-chef), "Live drafts" comes first, with half-filled rings. "Drafts" follows, with empty rings, then Published, or the years in the site's own view.
2. A site with no live drafts has no "Live drafts" heading, and one with only live drafts has no "Drafts" heading.
3. Press + on a site: the new-post row opens under "Drafts".
4. Pick Live in the filter bar: only "Live drafts" shows. Pick Drafts: only "Drafts" shows.

### T132. A site that is not a project files its copies under its parent

Since 0.128.0. You need a Hugo site inside a project folder that isn't a project itself (a `site/` folder in a repo, say).

1. Copy text that starts with the line "␣⌘ Copy · in <the site's name>".
2. On Clipboard, pick the project the site sits in: the copy is there.
3. Open one of the site's posts on Posts, then copy any text: it's filed under the same project.

### T127. Site details fold out, and site settings move to Settings

Since 0.125.0. Run `/debug`, and open Posts on one site's own view (pick it from the title's menu).

1. The site's card header has ▶ and + only, with no ⓘ.
2. Under the header, one line reads like "› bruce-loves-to-cook.ca · 5 drafts · 2021–2026". Click it: it opens, and the chevron turns down.
3. Open, it lists Folder (with Show in Finder under it), Config, Content, and Live, with no explanation lines. Click the config file's name: it opens in your editor. Click Live's link: the site opens in your browser.
4. Click Site settings…: Settings opens on Hugo Sites, scrolled to that site's group.
5. The group has New posts, Recent, and Draft note. On not-a-chef, New posts' line under it is short, like "Single files everywhere", not a list of every section.
6. Change New posts to Folders, then make a new post on that site: it's a folder. Set it back.
7. Click the line again: the details fold back to one line.

### T126. Live on Posts

Since 0.124.0. Run `/debug`, and open Posts. You need a site with a draft that's built into `public/` (run `hugo -D` in it), and one that isn't.

1. The filter bar reads All, Drafts, Live, Published. Live's icon is a half-filled ring, like a live draft's row.
2. Click Live: only the built drafts list, under "Live", and the title reads "All sites · Live".
3. Click Drafts: only the unbuilt drafts list. A built draft isn't here.
4. Click All: both kinds of draft, and the published posts.

### T87. A bracket sits against its tag chip

Since 0.107.6. Run `/reset-tests`, then `/debug`. On Posts, in `post-tasks`, open "Stew night"'s tasks, then check:

1. In "(`#todo` find the old photo)" and "[`#todo` GAP: …]", the "(" and "[" sit against the chip, about as close as ")" sits to the word before it. Does it read right?
2. Narrow the panel until a bracket wraps: it goes to the next line with its chip, never alone at a line's end.
3. Elsewhere ("peak `#todo`", "#todo `#focus`"), the gap beside a chip is as it was.

### T83. Preview on the post detail's card

Since 0.107.1. Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › Post detail, then check:

1. On one of your own drafts, open its detail: the folded line ends in ▶, with no ⓘ. Start it, and the port opens this post's page.
2. Clicking ▶, the port or ■ never folds or unfolds the card; clicking the rest of the line still does.
3. Unfold the card: its front matter rows (Tags, Categories, and so on) read well between Words and Site, or are they too much there?
4. (0.107.2) The deck sits at the right of the card's title, not on the folded line, which ends in nothing. On a post with a long title, the title wraps beside the deck, never under it.

### T80. Post titles and chip spacing

Since 0.106.1. Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › Tags in place, then check:

1. On Posts, open a long-titled draft's detail: the card's first line shows the whole title, up to two lines, above "Draft · …".
2. In `tags-in-place/`, a chip next to "(", "[" or "," has a small gap now. Does 2.5 pt read right at this size, or should it be tighter (1 pt) or wider?

### T79. Tags stay where they are written

Since 0.106.0. Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › Tags in place, then check:

1. On your own Today and All tasks, lines read as you wrote them. Note any row that now reads worse.
2. A row cut to two lines: is the "…" in a sensible place when a chip sits near the cut?
3. The focus card now shows its own [todo] and [focus] chips. Is that noise there?
4. On Posts, an expanded draft's bracketed tasks show the whole line, not just the bracket's words. Better or worse for reviewing a draft?
5. A tag at the very end of a line: should it go back to an end chip, or hide for `#todo`? (Deferred by the user: "we can ignore that to start".)

### T77. A post's detail

Since 0.104.0. Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › Post detail, then check:

1. On one of your own drafts with tasks, open its detail: the card's folded line reads right, and the sections match the post's `##` headings.
2. A section's → opens the post at that heading in your editor (Obsidian too, if you use its plugin).
3. Spacing: the card, the tasks card and the buttons sit as Tasks' project scope does (health card, then group cards). Note anything that looks off.
4. Quit and relaunch while in a detail: it comes back to the same post. Reset Panel State… takes you to All sites.

### T72. The year row on one line

Since 0.101.2. Run `/debug`.

1. On Posts, pick w42. The years read 2026 2025 … on one line, ending in "…", with no second line.
2. Click "…": the row opens to every year, wrapping, with Undated and then "less" at the end. Click a year: the list jumps to it.
3. Click "less": the row folds back to one line.
4. Widen the panel: more years show before "…". With room for every year, there's no "…".

### T50. A failed New post gets Preview's way out

Since 0.93.1. Run `/reset-tests`, then `/debug`, and test on your own copy. Needs `hugo`. Uses `~/projects/test/newpost-broken/` and `newpost-mixed/`.

1. Posts › newpost-mixed, stopped: the header reads ▶ then +. Click ▶: it reads ● :1313 ■ then +, with + where it was. Click ■.
2. In newpost-mixed, click +, type "Made by hugo" and press Return: the draft is made (hugo ran), at the top of Drafts. ⌘Z removes it.
3. Posts › newpost-broken: click +, type "Will not work" and press Return. Under the row, in Dim: hugo's "failed to parse archetype template…" error, then Posts Help · Show Log.
4. Click Show Log: Console opens `Preview newpost-broken.log`, headed `hugo new content posts/will-not-work.md`, with the same error.
5. Click Posts Help: the Posts help opens in your browser.
6. Change the title: the note goes.

### T46. Preview starts, opens pages, stops and reports errors

Since 0.91.0. Run `/reset-tests`, then `/debug`, and test on your own copy. Needs `hugo`. Uses `~/projects/test/preview-site/` and `preview-broken/`.

1. Posts › All sites: preview-site's header has ▶ at its right. Click it: the dot pulses fast beside "starting", then `● :<port>` shows in Sage, pulsing slowly, with ■.
2. Click the port: the browser opens http://localhost:<port>/blog/.
3. Right-click the port › Show Log: Console opens "Preview preview-site.log".
4. Click "A draft to preview": Edit · Preview · Publish, with Publish in Sage. Click Preview: …/blog/posts/draft/ opens.
5. Click "A post with a slug": Edit · Preview. Preview opens …/blog/posts/renamed/.
6. Click ■: ▶ comes back. Click Preview on a post while stopped: the server starts, then the post opens.
7. Settings › Appearance › Show fewer animations, on: the dot is still. Turn it off again.
8. Start two sites: each gets its own port.
9. Start preview-site, then right-click its name › Hide Posts. In Terminal, `pgrep -fl "hugo server"`: no preview-site server. Show Posts: the site is back, stopped.
10. ▶ on preview-broken: ▶ comes back, with the template error in Dim under the header, then Posts Help · Show Log. Posts Help opens the help, and Show Log opens the log.
11. Settings › Sites › Preview: enter `hugo server --nope` and press Return. ▶ on preview-site fails with "command error: unknown flag: --nope", then Preview Settings… · Show Log. Preview Settings… opens Settings › Sites.
12. Clear the field and press Return: it reads `hugo server -D` again. The next ▶ clears the error and starts the server.
13. Optional, missing `hugo`: run `brew unlink hugo`, then ▶. It says "Preview needs Hugo: brew install hugo", with How to install hugo. Run `brew link hugo`, then ▶ again: the note goes and the server starts.
14. Start preview-site, then quit the app. `pgrep -fl "hugo server"`: none of the app's servers are left.

## Clipboard and Q&A

### T276. A big image copy lists without a beachball

Since 0.173.21. Run `/debug`, with the Clipboard tab in view.

1. In Preview, open a large photo (a 40-megapixel HEIC or TIFF is ideal), select all and copy. The panel keeps responding to scrolling while the copy is read, and the tile shows a moment later with its thumbnail and size.
2. Copy a PNG screenshot (⌘⇧⌃4): its tile reads Screenshot, with Half Size on.
3. In Finder, copy one image file: its tile shows the file's name and thumbnail.
4. Make the panel show a waiting tile (paste access set to Ask), copy an image, and click the tile: it opens expanded once listed.

### T268. A private copy never fills the waiting tile, and Copy for Claude's folder is yours alone

Since 0.173.1. Needs a password manager that marks its copies private (1Password, or Passwords). Run `/debug`, with Space Command's paste access in System Settings › Privacy & Security › Paste from Other Apps set to Ask.

1. Copy some text in TextEdit. The Clipboard tab shows a waiting tile for it.
2. Without clicking it, copy a password from the password manager. The waiting tile goes.
3. Copy text in TextEdit again, then the password again, then click anything left on the Clipboard tab. No tile shows the password, and History doesn't list it.
4. Run `rm -rf /tmp/space-command`, then Copy for Claude on any image tile. `ls -ld /tmp/space-command` reads `drwx------` with your name.
5. Run `rm -rf /tmp/space-command && ln -s ~/Desktop /tmp/space-command`, then Copy for Claude again: it beeps and writes nothing to the Desktop. Run `rm /tmp/space-command` after.

### T263. Copies squash after 5 minutes, and a project's questions, images and files stay

Since 0.171.5. Run `/debug-test --folder ~/projects/test` (a fresh index and settings).

1. Settings › Clipboard › Squash clipboard copies reads After 5 minutes.
2. With All copies in view, copy one line of text from any app, and nothing else. Wait five minutes with the panel shown: it goes, with the "Squashed 1 old copy" notice, though it was the newest. ⌘V still pastes it.
3. Copy three lines of text, a minute apart. Pick `today-filters` in the panel and copy a fourth line, then copy a screenshot or a file in Finder.
4. Copy a block of questions from a Claude Code session whose ␣⌘ line names a project (or hand-write one, as the Q&A help shows).
5. Wait five minutes with the panel shown: every plain text copy goes, the newest too. The image or file filed under `today-filters` and the questions copy stay, past 20 newer copies too. Open a text copy before its five minutes are up: it stays while it's open.
6. The notice's Undo brings the text copies back. Squash Clipboard Copies in the ⋮ still takes everything in view.
7. In your own copy of the app (`/debug`), a Squash clipboard copies choice you saved before is unchanged.

### T258. The question log counts how each questions copy is answered

Since 0.170.7. Run `/debug`. The log is `~/Library/Application Support/Space Command/questions.jsonl`; open it in a text editor, or `tail -f` it.

1. Have a Claude Code session ask you numbered questions, so a ␣⌘ Questions copy reaches the Clipboard tab. The log gains an `arrived` line with the copy's id, how many questions, the session's folder and its name. No question's text is in it.
2. Answer one and press Copy Answers: a `copy-answers` line with the same id, `answered` 1.
3. Have it ask again, answer, and press Send to Session: a `send-to-session` line. Type a prompt to that session: a `taken` line follows within a few seconds.
4. Have it ask a third time and don't answer: only the `arrived` line is there.
5. Copy plain text with no questions: no line.

### T219. An open image's tile fits the image

Since 0.161.2. Any folders. Take three screenshots: a wide strip of the menu bar (⌘⇧4 across the screen, a few rows tall), an ordinary window, and a tall narrow one (a sidebar).

1. Open each copy on Clipboard. Each picture runs the tile's width, or up to about 320 pt tall for the tall one, with no blank band above or below it.
2. The time, Half Size, JPEG and the buttons sit right under the picture.
3. Opening a tile never moves its picture up: the buttons below only move down.

### T211. Copy for Claude on file and image tiles

Since 0.159.0. Run `/reset-tests`, then `/debug`, on the direct build. Uses `~/projects/test/clipboard/`.

1. Take a screenshot to the clipboard (⇧⌃⌘4). Open its tile: Copy for Claude sits before Copy. Click it: it reads Copied for a moment.
2. Paste into Terminal: one bare path, `/tmp/space-command/screenshot-<today>-<hhmm>.png`, with no `@`. `open` that path: it's the screenshot at half size, as Half Size was on.
3. Turn on JPEG, then Copy for Claude again: a `.jpg` path, with `-2` added if the minute's name is taken.
4. In Finder, copy `Screenshot 2026-11-07 at 2.25.10 PM.png`. Copy for Claude on its tile pastes `/tmp/space-command/screenshot-2026-11-07-at-2.25.10-pm.png`.
5. In Finder, copy `Meeting notes (draft).txt` and `retina-shot.png` together. Copy for Claude pastes two paths, one a line, the first `/tmp/space-command/meeting-notes-draft.txt`.
6. Right-click each tile: Copy for Claude is under Copy, and a file tile's Reveal in Finder and Copy Path follow. A file that's been moved since it was copied doesn't offer Copy for Claude.
7. In a Claude Code session, paste a path and ask it to read the file: it can.
8. Nothing new is in `~/projects/test/clipboard/` (`ls`).
9. Optional: `touch -t 202611010000 /tmp/space-command/*`, then quit and relaunch: the folder is empty.

### T200. Screenshots and images get tiles

Since 0.157.0. Run `/debug` and test on your own copy, with Allow in Paste from Other Apps. Run `/reset-tests` first, then open the panel on Clipboard, in All copies.

1. Press ⌃⇧⌘4 and drag out part of the screen: a tile shows its thumbnail, up to about 110 pt tall, then "just now · Screenshot · 1,600 × 900 · 240 KB" (your sizes).
2. Click it: it opens full width, with Half Size on and JPEG off. Under the thumbnail, the size halves (800 × 450) and the KB drop.
3. Click JPEG: the KB drop again. Click Copy, paste into Preview's File › New from Clipboard: the image is at half size, as a JPEG. Turn both off, Copy, and paste: it's as you copied it.
4. Click Open: it opens in Preview.
5. In Safari, right-click a photo › Copy Image: its tile reads "Image", with "from Safari", and Half Size is off.
6. Copy a paragraph with a picture in it, from Notes or Pages: it's a text copy, as before.
7. Search for `screenshot`: the screenshot's tile stays. Search for `safari`: the photo's tile stays. Show › Links: neither.
8. Hover a tile and click its trash: it goes; ⌘Z brings it back.
9. Copy an image of over 20 MB (a large photo from Photos, or a big TIFF): its tile reads "Too large to keep (34 MB)", with nothing to copy back.
10. Quit and relaunch: the image tiles are gone with the text copies, and `~/Library/Caches/ca.space-command.SpaceCommand/Clipboard Images` is empty.

### T201. Save to Post into a page bundle

Since 0.157.0. Run `/debug` and test on your own copy, after `/reset-tests`. Pick `save-to-post` on Clipboard's scope menu, then take a screenshot.

1. Open the screenshot's tile: Save to Post… sits left of Open and Copy. In a project scope with no site, it isn't offered.
2. Click Save to Post…: the card reads "Save to Sidebars, revisited ▾", with Alt text empty and File name "sidebars-revisited-1".
3. The faint line reads "Saves content/posts/sidebars-revisited/sidebars-revisited-1.png, and copies ![](sidebars-revisited-1.png). ⌘Z removes the file."
4. Type alt text "The panel docked beside a draft": the line's Markdown follows.
5. Click the ▾: "save-to-post drafts", Sidebars, revisited (checked) and On notebooks, most recently edited first. Focus On notebooks from Posts first and it leads the menu.
6. Click Save to Post: the image is in the bundle, and a new tile leads the list: `![The panel docked beside a draft](sidebars-revisited-1.png)`, "just now · from Save to Post". The screenshot's tile reads "✓ in Sidebars, revisited".
7. Paste in the draft: the Markdown is there. Press ⌘Z on the panel: the image file goes, and the ✓ with it.
8. Save to Post again: the name offered is "sidebars-revisited-1" again (the file's gone); save, then open the card again: "sidebars-revisited-2".

### T202. Make It a Folder Post, then one ⌘Z

Since 0.157.0. Run `/debug` and test on your own copy, after `/reset-tests`, in `save-to-post`'s scope on Clipboard.

1. Take a screenshot, open its tile, click Save to Post… and pick On notebooks from the ▾.
2. The card shows Folder post, ticked, at its left. The line reads "Makes on-notebooks.md a folder post, on-notebooks/index.md, saves content/posts/on-notebooks/on-notebooks-1.png beside it, and copies ![](on-notebooks-1.png). ⌘Z puts both back."
3. Untick Folder post: the line reads "Saves static/images/on-notebooks/on-notebooks-1.png, …" with `/images/on-notebooks/on-notebooks-1.png` in the Markdown. Tick it again.
4. Click Save to Post: `content/posts/on-notebooks.md` is now `content/posts/on-notebooks/index.md`, unchanged inside, with the image beside it. Posts still lists On notebooks as a draft.
5. Press ⌘Z once: `on-notebooks.md` is back as it was, and the `on-notebooks/` folder is gone.
6. In `hugo-site`'s scope (single-file posts, no images), Save to Post offers no Folder post, and the line says the image goes in `static/images/<slug>/`. On a Markdown blog, it goes in `images/<slug>/` beside the post, and Folder post is never offered.

### T203. Files copied in Finder

Since 0.157.0. Run `/debug` and test on your own copy, after `/reset-tests`.

1. In Finder, select `~/projects/test/clipboard/retina-shot.png` and press ⌘C: a tile shows the file's icon, "retina-shot.png" and its path, then "File from Finder · 320 × 200 · …".
2. Open it: its thumbnail shows, then Half Size and JPEG, then Save to Post… (in a site's scope or All copies), Copy for Claude and Copy. Since 0.161.1, Reveal in Finder and Copy Path are only on its right-click.
3. Right-click › Reveal in Finder: Finder shows the file. Right-click › Copy Path: the path is on the clipboard as text. Click Copy, then paste in a Finder folder: the file is copied there, as Finder would.
4. Copy a text file and two files at once in Finder: each is a tile; the pair reads "first.txt and 1 more".
5. Move `retina-shot.png` to the Trash: its tile reads "Moved or deleted" in Amber; opened, it has no buttons, and its right-click offers Copy Path but not Reveal in Finder.

### T204. Keep Images and a site's image folder

Since 0.157.0. Run `/debug` and test on your own copy.

1. Settings › Clipboard › Copies has Keep images, on, with "An image over 20 MB isn't kept." under it.
2. Turn it off and take a screenshot: no tile. Copy a file in Finder: its name comes as a text copy, as before. Turn it back on.
3. Settings › Sites, `save-to-post`'s group: Images, blank, with "Blank follows its posts: beside each post." under it. `hugo-site`'s reads "Blank is the default: /images/<slug>/."
4. Type `/img/<slug>` in `hugo-site`'s Images and press Return. Save to Post on `hugo-site`'s draft: the line reads "Saves static/img/in-progress/…, as Settings › Sites says". Clear the field: back to the default.
5. Search Settings for `images`: the Images row and Keep images are found.

### T189. Links underline on hover in an opened copy

Since 0.153.5. Run `/debug` and test on your own copy. Copy some text with two links in it, one long enough to wrap, and open it on Clipboard.

1. Rest the pointer off the links: they're in Sage, with no underline, and the pointer is an arrow.
2. Move over a link: only that link underlines, on both its lines if it wraps, and the pointer is a hand. Move off: the underline goes.
3. Hover past the end of a line, beside a link: nothing underlines.
4. Click a link: it opens, and the preview doesn't switch. Click the text beside it, then the preview's margin: each switches between the result and the original, once.
5. Copy something long enough to scroll inside the preview: it scrolls with the pointer over it, and hover still finds the right link after scrolling.
6. With a tile open, press ⌘C and the list's arrow keys: they work as before. Text in the preview can't be selected, as before.
7. Switch between light and dark: the text and links keep their colours.
8. Since 0.154.2, on Today's `#p0` block, with a task holding a `[text](url)` link and one holding a bare `https://` link long enough to wrap: at rest they're Sage with no underline. Hover one: only it underlines, on both lines if it wraps. Note whether the pointer becomes a hand. Click it: it opens, and the row isn't selected or ticked. Click the words beside it: that's the row's click.
9. Check the same on other rows and the focus card, a line with a search match marked, a done line (faint, with a faint underline), and a wiki link in a vault.

### T187. Send answers to a session

Since 0.152.0, with Space Command for Claude Code 0.3.0 (update the plugin first). Run `/debug` and test on your own copy, with a Claude Code session open in a repo.

1. Have the session ask you numbered questions, so a ␣⌘ Questions copy lands on Clipboard. With nothing answered, Send to Session is disabled.
2. Answer them and press Send to Session: it reads Waiting for Session. Nothing has reached the session yet.
3. Send the session any prompt: it acts on your answers, and the button soon reads Session Has Them. A second prompt doesn't bring them again.
4. Change an answer: the button reads Send to Session again. Send it, then change and send once more before any prompt: the session gets only the last.
5. With two named sessions open in one folder, answer one's questions: only that session gets them.
6. Quit the asking session, send, and resume it: it gets them when it resumes.
7. A copy without a ␣⌘ line (Q&A turned on by hand) has no Send to Session.

### T176. A hard-wrapped intro above copied questions reads as one line

Since 0.146.1.

1. Copy the lines inside the block below, with their indents (the first line flush, the rest two deeper, the questions' wraps seven):

   ```
   The 0.145.0 build (Squash Phase, the shared edit card, and the fix that puts a file
     being edited at the top of its project and Today for an hour):

     122. A tick from the panel changes the file too, so as built its section jumps to the
          top for an hour. Should the app's own changes count as "being edited"? (yes/no; I
          recommend no)

     123. Only the edited files hold still under the pointer. Should everything hold still? (yes/no)
   ```

2. Open the copy on Clipboard and turn on Q&A: the intro is one heading, "…the fix that puts a file being edited at the top of its project and Today for an hour):", with no gap in it.
3. Question 122 reads as one line, ending "(yes/no; I recommend no)", with No outlined.
4. A copy started mid-paragraph ("…ready for you." then an indented "Four things to settle:") still shows two headings.

### T171. An open copy's buttons are easy to hit; a near miss leaves it open

Since 0.144.6.

1. Open a Q&A copy (a ␣⌘ Questions copy with a few questions). Click a few points just outside Copy and Copy Answers: above, below, between and beside them.
2. Each near miss leaves the tile open. Each button takes a click anywhere in a 24 pt tall area around its word.
3. Do the same on a plain text copy's Save as Reference · Add as Item · Copy, and a link's Open.

### T138. Clipboard's squash notice survives a hide

Since 0.131.1. Run `/debug`, and open Clipboard with a few copies.

1. ⋮ › Squash Clipboard Copies: the notice reads "Squashed N copies".
2. Within the minute, hide the panel, then show it again: the notice is still there.
3. Click Undo: the copies come back, and the notice goes.
4. Squash Clipboard Copies again, hide the panel, wait more than a minute, then show it: the notice has gone, and the copies stay squashed.

### T129. Copy from anything you can focus

Since 0.126.0. Run `/reset-tests`, then `/debug`, and open Tasks on `focus-heading`. Open the Clipboard tab after each copy to check it.

1. Right-click "Ship the heading test". Copy is in its own group, after Open, Open With and Show in Finder. Pick it: the Clipboard tab shows a copy filed under focus-heading that reads "Ship the heading test", with no box or tags.
2. Right-click the Goals heading and pick Copy: "Goals", then "- Ship the heading test" and "- Then the next goal". Paste it somewhere: the first line, ␣⌘ Copy, isn't there.
3. Right-click the project's name and pick Copy: its name, then its open items as a list.
4. Right-click the focus card and pick Copy: the focus's text.
5. In a plan with phases, right-click a phase line: Copy sits between Focus Phase and Squash Done. It copies the phase's name and its open items.
6. On Posts, right-click a draft and pick Copy: its title, then its file's path. Right-click a published post: its title, then its live address.
7. Check each menu's order: the focus items first, then Open, then Copy, then the rest.

### T123. Clipboard's Show choices

Since 0.123.0. Run `/debug`, and open Clipboard.

1. Copy a sentence, a link (https://example.com) and a list of numbered questions.
2. Q&A lists only the questions; Links only the link (a copied file path counts too); All lists all three.
3. Search for a word from the sentence: only that copy shows. Search for nothing that matches: "No copies match."
4. Click Saved: your REFERENCE.md items list here, and the Saved card above the copies is gone. With none, it says how to save one. Search filters them too.
5. Click a saved item: it reads Copied.

### T117. Questions wrapped by the terminal

Since 0.118.2, 0.121.2. Run `/reset-tests`, then `/debug`, and test on your own copy.

1. Copy all of `~/projects/test/clipboard/wrapped-questions.txt`, open its tile and turn Q&A on.
2. Check 18 ends "…and there are 15 today." and has A · B, with A picked.
3. Check 19 ends "(Yes or no.)" and 20 ends "…and is slow.", each in one piece.
4. Check "Still open:" is the only heading between the questions.
5. In a Claude Code session in the terminal, narrow the window until a numbered question wraps, copy the reply, and check its tile reads each question whole.

### T116. Save as Reference from All copies

Since 0.121.0. Run `/debug`, and open the panel on the Clipboard tab's All copies. This writes `REFERENCE.md` at the top of a granted folder: delete it afterwards if you don't want it.

1. Run `/agent-map` in any session, and open its tile. The buttons are Save as Reference and Copy; there's no ★ or Save.
2. Click Save as Reference. The title reads "Agent map". With one folder granted, the path under it is that folder's `REFERENCE.md` (for example `~/projects/REFERENCE.md`). With several, "Choose a folder" offers them: pick one.
3. If the file isn't there, it asks "~/projects has no REFERENCE.md. Create it, with this item?" Click Create REFERENCE.md. A Saved card leads All copies, with "Agent map" over "N sessions in M places".
4. Run `/agent-map` again and save the new copy. The file still has one Agent map section, in the same place, holding the new map. Sections around it are untouched.
5. Copy something else, open it, and Save as Reference. With several folders, it no longer asks which: it goes to the one you picked. The new item is added at the end.
6. Open Settings › Clipboard. Under References, All copies save to shows that file (with several folders, a menu, Ask among them). Change it, and the next save from All copies goes there.
7. Click an item on the Saved card: it reads Copied, and pasting gives its text.

### T107. Copies are squashed

Since 0.114.0. Run `/debug`.

1. Open Settings › General: a Squash group holds Squash done items and Squash clipboard copies, each with a note. Squash clipboard copies reads The next day. Settings › Tasks has no Squash Done group any more.
2. In Settings search, type "clipboard history", then "clear finished": each finds its setting under General › Squash.
3. Set Squash clipboard copies to After 5 minutes. With the panel open, copy three short lines one at a time, then open the first one's tile on Clipboard.
4. Wait five minutes: the second line goes. The newest copy and the opened tile stay.
5. Close the opened tile: it goes within a second.
6. Click the ⋮: Squash Clipboard Copies is where Clear Clipboard History was. Choose it: the list empties, and ⌘V still pastes your last copy.
7. Press ⌘Z: the copies come back and stay while the panel is open. Set Squash clipboard copies back to The next day.

### T106. Questions copied from a terminal offer Q&A

Since 0.113.3. Run `/debug`.

1. In Terminal, select a Claude Code reply's numbered questions, from its "Questions" line through the last question, and copy it with the panel open.
2. On Clipboard, the copy's tile shows the Q&A chip. Turn it on: each question shows on the card, with its options as chips.
3. Copy a plain numbered list that isn't questions (say, three steps from a README): no Q&A chip.

### T90. A copy's scope annotation

Since 0.109.0. Run `/reset-tests`, then `/debug`. Open the panel on Today, then in Terminal:

1. Run `printf '␣⌘ Copy · in HUGO-SITE\n\nFiled by name\n' | pbcopy`. On Clipboard, the copy is under hugo-site (the name matched without its case), and the tile reads only "Filed by name". Click Copy, then paste into a text editor: the ␣⌘ line isn't there.
2. Run `printf '␣⌘ Copy · in ~/projects/test/post-tasks/content\n\nFiled by path\n' | pbcopy`. It's under post-tasks, the scope that holds that folder.
3. Run `printf '␣⌘ Copy · in nowhere\n\nNot filed\n' | pbcopy`. It's only in All copies, and its line under the text ends "in nowhere?" in Dim.
4. On Tasks, pick `repo-with-plan`, then run `printf '␣⌘ Copy · in hugo-site\n\nWins over the tab\n' | pbcopy`. It's under hugo-site, not repo-with-plan.
5. Run `printf '␣⌘ Questions · commander · 2026-10-23 · in hugo-site\n\n1. Does it file?\n2. Does Q&A still open?\n' | pbcopy`. It's under hugo-site, with its dot and Q&A, and the ␣⌘ line still shows.

### T89. A copy goes to the place in view

Since 0.108.0, 0.109.1. Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › Copies go to the place in view, then check:

1. On your own folders, open a w42 post on Posts and copy a line from it in your editor: the copy shows in Clipboard's w42 scope.
2. On Tasks, pick `hugo-site`, then close the panel and copy a line of text from any app: on Clipboard, it's only in All copies, not under hugo-site.
3. With the panel still closed, run `printf '␣⌘ Copy · in post-tasks\n\nTagged while closed\n' | pbcopy` in Terminal: it's under post-tasks.
4. With the panel open on `hugo-site`'s Tasks scope, run `printf '␣⌘ Copy · in nowhere\n\nNot filed\n' | pbcopy`: it's only in All copies, not under hugo-site, and its line ends "in nowhere?" in Dim.

### T36. ⌘C copies the open tile

Since 0.88.0. Run `/debug` and test on your own copy.

1. Open a tile on the Clipboard tab, turn a chip on (Reflow, say), and press ⌘C. Paste somewhere: it's the result, as Copy gives it. No new tile appears.
2. Hover Copy: its tooltip reads "Copy (⌘C)". Right-click the tile: Copy, with ⌘C, then Remove.
3. Open a question list with Q&A on and no answers: ⌘C does nothing. Answer one, press ⌘C, and paste: the "N. answer" lines, as Copy Answers gives them.
4. In a note field, select some text and press ⌘C: only the selection is copied.
5. With Show in Dock on, use Edit › Copy with a tile open: it copies the tile.

### T33. Wide Q&A chips stay in the panel

Since 0.85.2. Run `/debug` and test on your own copy.

1. Copy a question list with a question like "Go with A (headed groups), B (an Appearance tab, recommended), or C (a More options fold)?" and open its tile.
2. Check that question gets A · B · C, with B picked.
3. Check nothing in the panel is cut off on either side: question numbers, the tab bar, the focus card.
4. Narrow the panel by dragging its edge: chips wrap onto more lines rather than spilling out.

### T32. A Claude Code reply as Q&A

Since 0.85.1. Run `/reset-tests`, then `/debug`, and test on your own copy.

1. Copy all of `~/projects/test/clipboard/claude-reply.txt`, open its tile and turn Q&A on.
2. Check 14 has A · B with A picked, and 15 and 16 have Yes · No.
3. Check the intro shows once, as the card's first heading.
4. In a Claude Code session in the terminal, select a reply holding numbered questions (from its ⏺ line) and copy it.
5. Check its tile offers Q&A and reads each question whole, wrapped lines included.

### T31. Q&A from a terminal and another agent

Since 0.84.0. Run `/reset-tests`, then `/debug`, and test on your own copy. Uses `~/projects/test/clipboard/terminal-questions.txt` and `agent-questions.md`.

1. Copy all of terminal-questions.txt and open its tile: it offers Q&A. Turn it on.
2. Check 107 shows A · B with A picked, and 108 Yes · No with Yes picked, each question in one piece.
3. Copy all of agent-questions.md, open it and turn Q&A on.
4. Check the heading reads "Questions for you (in docs/REVIEW.md)", with no `#` marks, and the labels have no asterisks. The tile's own lines start at question 1, so the heading shows once (0.84.1).
5. Check 1 and 5 have Yes · No, 2 has "Technical leadership" · "Engineering management", and 3, 4 and 6 only an Answer field.
6. Pick Technical leadership and click Copy Answers: it pastes as "2. Technical leadership".
7. Copy a list of questions from a Claude Code session in the terminal and check it reads the same way.

### T29. Q&A's note opens from a pencil

Since 0.83.2. Run `/reset-tests`, then `/debug`, and test on your own copy. Uses `~/projects/test/clipboard/questions.txt`.

1. Copy all of questions.txt and open its tile on the Clipboard tab.
2. Check that questions 1–3 end their chips' line with a Dim pencil, and 4 and 5 keep an open Answer field.
3. Click 1's pencil: a Note field opens beside the chips, with the keyboard.
4. Type "soon" and press Return: it folds back to a filled pencil, whose tooltip reads "soon".
5. Click it again: the note opens to edit. Click elsewhere in the card: it folds back.
6. Click Copy Answers and paste: question 1 reads "1. …, soon".

### T27. A questions copy gets a dot on the tab and tile

Since 0.83.0. Run `/debug` and test on your own copy.

1. Switch to Tasks, and have a session copy its questions (or copy `~/projects/test/clipboard/questions.txt`).
2. Check that the Clipboard tab's icon gets a red dot.
3. Open Clipboard: the new tile reads "N min ago • Questions", with the dot.
4. Open the tile: both dots go.
5. Check that each question's chips and note share one line.
6. Copy a plain line of text: it gets no dot.

### T26. A copy's trash, and answering with Q&A

Since 0.81.1. Run `/debug` and test on your own copy.

1. Hover a tile: a trash shows at its top right. Click it: the copy goes. Press ⌘Z: it's back.
2. With the commander's questions on the clipboard (or `~/projects/test/clipboard/questions.txt`), open the tile: it reads "Questions", with Q&A on.
3. Answer a yes/no and an A/B question with the chips, and one in words in its field.
4. Click Copy Answers, then paste into the session: one "N. answer" line each, unanswered ones left out.
5. Check that the Copy Answers copy isn't listed as a new tile.

### T23. Clipboard names and the Format chip

Since 0.79.0. Run `/reset-tests`, then `/debug`, and test on your own copy. Uses `~/projects/test/clipboard/naming-pass.txt`; its README line has the full steps.

1. Copy the whole file from an editor and open it on Clipboard: one line of chips, Reflow and Flush on, then Markdown and Smart Quotes.
2. Click Flush: it reads Unindent, then Unindent ↳, then turns off.
3. Click Markdown, then click it again: the menu lists Markdown, Plain and Slack, then Markdown Style, then Off.
4. Pick Stars, copy another Markdown file, and open its menu: Stars is still checked.
5. In TextEdit › Services, find "Space Command: Reflow" and "Space Command: Smart Quotes".

### T16. Unindent tidies the ends

Since 0.72.1.

1. Open the panel on Clipboard.
2. Copy all of `~/projects/test/clipboard/untidy.txt` (run `/reset-tests` first if it's missing).
3. Open the row: Unindent should be on, with the hint "Spaces at the ends".
4. Check that the preview starts at its first line, ends at its last, and has no trailing spaces.
5. Turn on Verbatim: Unindent should turn off, and every character should be kept.

### T14. A Claude Code copy gets Reflow and Unindent

Since 0.70.1.

1. Run `/debug`.
2. Open the panel on Clipboard.
3. Copy a numbered list with wrapped lines from a Claude Code reply in the terminal.
4. Open the row: Unindent and Unwrap should be on, ahead of Markdown.
5. Check that the preview has no hard wraps or leading spaces.

Earlier result: offscreen on 0.79.0 (commander, 2026-10-20, a fixture shaped like a Claude Code reply): "Hard-wrapped text", Reflow and Unindent on ahead of Plain, the preview at the margin with each item on one line. Still to check by hand from a real terminal copy.

### T11. Copied links

Since 0.71.0. Uses `~/projects/test/clipboard/links.txt`.

1. Open the panel on Clipboard.
2. Copy the link with tracking from `links.txt`.
3. Check that the row shows it without `utm_` and the like, with its host after the age.
4. Open the row and click Open: it should open in your browser, cleaned.
5. Turn Clean Link off and check that the row shows the link as copied.
6. Copy a file path from `links.txt`, open the row, and click Open: it should open in your editor.
7. Copy a paragraph with a link in it, open the row, and click the link: it should open, not switch to the original.

## Integrations

### T257. The plugin logs every check, empty ones too

Since plugin 0.3.1, installed from this repo's marketplace (the zip on the site is still 0.3.0). The log is `~/Library/Application Support/Space Command/hooks.jsonl`.

1. Start a new Claude Code session in a project with no recent edits from the panel: the log gains a `writes` line and an `answers` line, both `"hook": "SessionStart"`, `"source": "startup"`, `"printed": false`, with the session's id and the project's git folder.
2. Type a prompt: an `answers` line with `"hook": "UserPromptSubmit"`.
3. Tick a task in that project from the panel, then `/clear`: the `writes` line has `"source": "clear"`, `"printed": true` and `"count": 1`, and the session is told about the edit.
4. Run `sc writes` in Terminal from that project: a line with `"hook": null`.
5. Start a session in your home folder: its lines say `"skipped": "home"`.

### T239. Integrations show a dot and a word

Since 0.166.5. `/debug`, your own folders. Best with Space Command for Obsidian in a vault, the VS Code extension installed, and the Claude Code plugin installed.

1. Settings › Integrations: each row's second line is a dot and a word: Sage "On", Amber "Update available", or a hollow grey "Not installed".
2. Hover each dot: Obsidian's names how many vaults, VS Code's names the editors (and which need the update), Claude Code's names its version.
3. A current integration has Learn More… as a link (since 0.166.6), and it opens its help page. One out of date has Update…, and one not installed has Get Plugin…, Get Extension…, or Download….
4. Claude Code, not installed: Copy Install Steps copies three lines. There's no install note under the row. Since 0.166.6 the first line puts the download in your home folder however it came: with the zip in Downloads (Chrome), it unzips it; with the folder Safari unzipped, it moves it; with neither, it prints "No Space Command for Claude Code download found in Downloads." Try it in your shell (fish) and in zsh.
5. General › Quiet, Clipboard › Squash clipboard copies, and Clipboard › Unindent › Starts at each have an ⓘ after the label. Click it: a popover holds the full note.
6. Settings › Folders: a folder with a problem shows an Amber "Needs a look", with what's wrong in its tooltip. A folder with nothing wrong shows only its name and path.

### T190. Install the Claude Code plugin from its zip

Since 0.154.0. Run `/debug` and test on your own copy. Needs the zip on the site. This replaces your repo install, so afterwards you may want to add this repo's marketplace back.

1. Open Settings › Integrations. The row says Installed, or Not installed, matching `claude plugin list`.
2. Press Download…: the browser downloads the zip. Unzip it, and move `space-command-claude-code` to your home folder.
3. Press Copy Install Steps: it reads Copied for a moment. Remove the plugin and its marketplace if they're there, then paste the commands in Terminal: both succeed.
4. Start a new session in a project: no hook errors show. Have it ask you numbered questions: they reach the Clipboard tab. The Stop hook, which does this, hasn't been seen to run from a zip install: the try had no signed-in session, so no turn finished. The session-start and prompt hooks ran.
5. Reopen Settings › Integrations: the row says Installed.
6. Move the folder somewhere else and run `claude plugin list`: it fails to load, as the row's note warns. Move it back.

### T188. The focus file

Since 0.152.2. Run `/debug` and test on your own copy. In a terminal, run `cat ~/Library/Application\ Support/Space\ Command/focus.json` after each step. VS Code doesn't show it yet.

1. It names Today's focus card: its title without tags, its project and folder, and its file and line.
2. Set a different focus, or press Focus Now on another: the file follows within a second. Skip does too.
3. Focus a whole project, then the `#p0`s: the title reads as the card does, and file and line are the next open task.
4. Finish the last focus so Today has none: the file has only `at`.
5. Rename the focus's project (T186): `project` follows, `folder` doesn't.
6. Quit and relaunch with nothing changed: `at` doesn't change.

### T175. Claude sessions see your edits from the panel

Since 0.146.0, Space Command for Claude Code 0.2.0.

1. With the plugin installed, tick a task in this repo's PLAN.md from the panel.
2. Start a Claude Code session here: its first context says "The user made these edits from Space Command's panel" with "Complete in PLAN.md (line …)".
3. Undo the tick, then run `python3 integrations/claude-code/scripts/sc writes` in a terminal: it lists both, the undo as "Undo Complete".
4. In a folder with no edits in the last hour, the command prints nothing.

### T21. Opening in Obsidian without the plugin

Since 0.77.0. Run `/debug` and test on your own copy, with Obsidian as the Markdown editor.

1. On Posts, open a post in `~/projects/sites/w42`, which has warped-todo 0.59.1: it opens in Obsidian, at its top.
2. Check that a card at the top of Posts reads "Open notes at their line with Space Command for Obsidian".
3. Click the card, then Not Now: it goes away.
4. Open the post again: the card doesn't come back.
5. Open Settings › Advanced › Space Command for Obsidian: it reads "On in N vaults", with "· 1 needs an update" while w42 has the old plugin.
6. Click Get Plugin…: the help page opens in your browser.
7. In a vault with Space Command for Obsidian on, open a task from Tasks: it lands at its line.
8. Run `git status` in the vaults you used: nothing has changed.

### T15. The Obsidian links

Since 0.72.0. Uses `~/projects/test/obsidian-links/`; its README line has the exact links.

1. Run one of the README's `open "spacecommand://reveal?…"` lines in Terminal.
2. Check that the panel shows on Tasks, scoped to that project, with the matching task selected.
3. Run the link for the two tasks that share their text, and check it picks the one under the named heading.
4. Copy the plugin into the vault and turn it on in Obsidian.
5. Open one of the vault's tasks from Space Command: Obsidian should open the note at that task.
6. From the plugin, jump back to Space Command: the panel should show that task.
7. With a second vault open in its own Obsidian window, open a task in the test vault from Space Command: it should open in the test vault's window, not the other one.

Earlier result: step 5 passed on 0.93.2 (the user, 2026-10-21, after the "Vault not found" fix); the other steps not yet run.

## Later, not this pass

### T155. Stays responsive while a file opens, VS Code updating or not

Since 0.154.4. Run `/debug` and test on your own copy.

1. Quit VS Code. In the panel, click a task to open its file: while VS Code starts, the panel keeps scrolling and switching tabs, with no beachball, and VS Code opens the file at its line.
2. With VS Code open, open several tasks quickly: each opens, and the panel never stalls.
3. When VS Code has an update ready (Code › Restart to Update), restart it, then straight away open a task from the panel while it installs and macOS checks it: no beachball, and the file opens once VS Code is back.
4. Open a task from a project set to another editor, and use Open With from a title's menu: both still work.
5. Install or remove an editor while Space Command runs: Settings › Open In lists the change once you reopen it.

`tools/hang-watch.sh` samples Space Command during the next real update; `tools/vscode-update.sh` tries to make one on demand, but its first run (2026-11-05) produced no update.

### T70. Motion: rows fade, open and close up

Since 0.101.0. Run `/reset-tests`, then `/debug`.

1. Open the `motion` project's scope on Tasks. In Terminal, run `~/projects/test/motion/change.sh`. "Oil the shelf once it's dry" fades out and the rows close up. Then "Buy wall anchors" and "Find the stud finder" open in from no height under "Hang the shelf".
2. Pick Show › All from the title's menu. Click "A pegboard for the tools", then Make a Task: its Sage ring turns into a box.
3. Set a priority on a row from its menu: the row changes in place, with no fade and no opening.
4. Turn on Settings › General › Show fewer animations. Run `/reset-tests` and the script again. The row still fades out, the rows jump closed, and the new rows appear in place with a Sage tint that fades. Make a Task changes the ring at once.
5. Run `/debug-test` (it asks before quitting your copy). In the welcome, each step crossfades into the next. Pick two folders. While "Reading your folders…" shows, each folder appears with its project count as its scan finishes.

### T30. Motion: rows open with a spring

Since 0.83.3. Run `/debug` and test on your own copy.

1. Open a task row, a post, a clip and a health flag: each opens with a short spring.
2. Turn on Settings › Appearance › Show fewer animations, and open them again: each appears in place, with no movement, and its contents fade in. Turn it back off.
3. Switch tabs: instant. Pick another scope in the title's menu: the list crossfades.
4. Make a playtest file read-only (`chmod a-w ~/projects/test/today-by-line/PLAN.md`), then tick one of its tasks in its project's scope: the box's border turns Terracotta beside the reason, with no shake. The next action clears it. Then `chmod u+w` it back.
5. Focus a different task with F: the card crossfades to it, and the old focus takes its place in its group.
6. On Clipboard, click a chip: the row changes in place.

### T19. Motion: a plan phase opens and folds as one block

Since 0.75.6. Run `/debug` and test on your own copy.

1. In this repo's scope, click a phase line under the current one ("Small work, by area").
2. Check that its items grow down from the line, and nothing is drawn over the lines below.
3. Click the same line again.
4. Check that the items fold back up into it, and the lines below rise with the block's edge.
5. Click "✓ N phases done" to open it, then click it again to fold it: it should move the same way.
6. Turn on Settings › General › Show fewer animations, and repeat steps 1 to 4: nothing slides, the items fade in, and they fold away at once.
7. Turn Show fewer animations back off.

### T10. Motion: Reduce Motion

Since 0.69.0; the system's setting only since 0.155.0 (Show fewer animations went); the places below since 0.169.4.

1. Turn on Reduce Motion in System Settings › Accessibility › Display.
2. Open search with ⌘F, then close it: the list below moves at once and the bar fades, with no slide.
3. Tick a row that moves (one in a project's `PLAN.md` that goes to Done, say): it holds, fades out, and fades in at its new place, the rows around closing the gap at once.
4. Squash done items so the squash notice shows: it fades in, with nothing sliding down.
5. Remove a copy on Clipboard with its trash: the rows below close up at once.
6. Turn Reduce Motion off and repeat: each moves as before.

### T5. Motion: the pause after a completion

Since 0.65.3; was question 43.

1. Tick an item that moves when it's done, such as the focus card's item or a `BUGS.md` report.
2. Watch it pause, fade out, and fade back in.
3. Does about 0.6 s feel right? Do the rows around it hold still?

### T119. Accessibility: the panel at a larger system text size

Since 0.122.1. Run `/debug`, and test on your own copy.

1. System Settings › Accessibility › Display › Text size: make it larger, then quit and reopen Space Command. (macOS may not pass its text size to apps outside its list; say what you see.)
2. Open the panel: its rows, chips and meta lines are larger, in the same steps as before.
3. On Tasks, click + on a group: the new-task field and its project chip are larger too, and the text isn't cut off.
4. Check the focus card's ‹ › and the priority chips on a row's menu: they line up with the larger text.
5. On Posts, open a site's new-post row: the field and section chip fit the text.
6. Note whether the panel should be wider at this size.
7. With the same larger text size, open Settings: check that the panel and Settings have grown by the same amount. Put the text size back.

### T54. Release: the release script's dry run

Since 0.94.0. Needs `tools/config.toml`. It builds and signs with Developer ID, and signs an appcast with the Sparkle key, so macOS may ask for your Keychain password once or twice. It notarizes and uploads nothing.

1. Run `tools/release.sh dry-run`. It refuses if HEAD isn't pushed.
2. Check that it ends with "Dry run complete", and that `.build/release/archives/` holds `Space-Command-<version>.zip`, its `.md` notes, and `appcast.xml` with a `<sparkle:channel>beta</sparkle:channel>` item.
3. Check that the rsync lines at the end list only the zip (into `releases/`) and `appcast.xml`.
4. Unzip the zip and run the app inside: it opens on your folders, and Settings › General has Updates.

## Retired

Tests that are finished, with where their steps went. No boxes here, so New Round leaves them alone.

- Moved to version 2 (2026-12-08; steps with `git show f0fa07df:TESTING-STEPS.md`): licensing is switched off in version 1, which is free with no limits (0.172.0), so these wait until version 2 turns it back on; a Debug build runs with it on under `--licensing`. T55 A beta checks for updates on its own (since 0.172.2 a version 1 beta asks first, as T244 checks; steps with `git show d5e5429c:TESTING-STEPS.md`); T51 Settings › Licence and the licence link; T52 A beta without a key is the demo; T53 A beta's last days, and after it ends; T245 The demo follows one project; T247 The demo's card and chip; T248 The demo keeps its project when a folder is added again.
- Retired with licensing (2026-12-08; steps with `git show d129aad7:TESTING-STEPS.md`): licensing left main for branch `licensing` in 0.173.0. T67 Licensing: off in version 1, and ignores a line each (passed 2026-12-08).
- Superseded (2026-12-08; steps with `git show f0fa07df:TESTING-STEPS.md`): T12 The usage log counts, since the usage log went in 0.169.2.

- Passed (squashed 2026-11-03; steps and results with `git show d032a82a:TESTING.md`): T178 Preview's error popover, and the empty-theme hint ("passed, looks good", the user, 2026-11-03); T177 Preview's log explains why a server didn't start ("passed, shows good detail", the user, 2026-11-03).
- Superseded (2026-11-25, question 7; steps with `git show 4ace7328:TESTING-STEPS.md`): T222 The focus folds into the header inside it, and T223 The header's focus flashes going inside, since the focus card never folds in 0.170.5 (T256).
- Superseded (2026-11-13, question 185; steps with `git show b6b364d3:TESTING-STEPS.md`): T161 Preview beside a server already running, since Preview no longer reuses a server that's already running.
- Superseded (2026-11-03; steps with `git show d032a82a:TESTING.md`): T163 Posts' All is named, since T174 (0.145.2) names only the choice that's on, All included.
- Passed (squashed; steps and results with `git show 4751670:TESTING.md`): T17 Settings' long lists scroll; T28 The `#p0` Dock badge; T34 Window buttons; T91 Desktops, full-screen apps, and a show over one; T94 A flush docked panel, its height, and Keep panel in front; T97 The menu bar mark's click takes the keyboard; T98 Settings like About; T99 Tasks in HTML comments read without the comment's marks; T100 The panel's thin stripe, and a docked top that joins the menu bar; T101 Ticking a task in a post's HTML comment takes it out; T102 The panel's stripe at 6 pt; T105 Settings opens without a blink. Then (steps with `git show 717e2582:TESTING.md`): T74 A post edited elsewhere; T88 Full-screen Spaces left to macOS (only with the setting off, now the one behaviour, 0.110.0).
- Passed (squashed 2026-10-30; steps and results with `git show 8b004e21:TESTING.md`): T59 Settings takes clicks straight away; T60 `/debug-test`; T61 Leave Out and ignores are quick; T62 The welcome's window and its first scan; T63 Settings' sidebar, search and 14 pt; T64 Settings › Folders: groups, links and editable ignores; T65 Today on a first run, and Settings' window; T113 Ticking while a real editor has the file open; T114 Agent maps on the Clipboard tab; T139 A post's Open button reads Edit; T140 Show the filter bar by default; T144 Snapshot and test runs never take focus; T145 Squash in Today takes done tasks and old copies together; T146 Focus the failed tests; T147 Today's filter bar; T148 Settings' wording and new places; T149 Settings › Integrations; T150 Space Command for VS Code in Settings › Integrations; T151 Previews don't keep the app busy; T152 Post rows without paths, and the bar on a tab click; T153 Today's draft line squashes; T154 Preview opens its own site beside another server on :1313; T164 Select your `#focus` picks anything; T168 The welcome only opens with no folders, and closes on every step.
- Superseded (squashed 2026-10-30, question 87; steps with `git show 8b004e21:TESTING.md`): the app has changed under these, and newer tests cover the ground: T8 The scope follows you between tabs; T9 Show submenus and second clicks; T20 Show by kind or by file; T35 The Settings regroup; T48 New post; T49 A docked panel always floats; Show over full-screen apps; T56 The welcome; T58 Projects in Settings › Folders; T68 Show in the scope menu; T71 Add Task with room, and Preview's future posts; T75 New post's row, redesigned; T78 Preview on Tasks; T81 The post detail's header; T92 One Squash Done is enough; T93 Squash done items; T108 Add Task's chip is a menu; T120 All projects in the Tasks tab's click cycle; T121 Tab places; T122 The Show bar and search; T124 The title's menu without Show.
