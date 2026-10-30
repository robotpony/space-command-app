# Testing

Hand checks for the user, done offline at their own pace, with results recorded here for later sessions. Each test has its own number (T1, T2, …), apart from the question numbers, so the two never collide.

How to run a test:

1. Run `/reset-tests` to rebuild `~/projects/test`.
2. Run `/debug` to build and launch the app on your folders.
3. Follow the test's steps.
4. Write what happened on its Result line, and tick it.

A finding that's a bug goes in `BUGS.md`. A design question goes to the commander. Decisions to try out over time stay in `docs/design/playtest.md`.

After any test that writes (ticks, snoozes, focus), run `git status` in the folders you touched, and revert what you don't want.

### Hand tests `#todo`

- [x] Passed (squashed; steps and results with `git show 4751670:TESTING.md`): T17 Settings' long lists scroll; T28 The `#p0` Dock badge; T34 Window buttons; T91 Desktops, full-screen apps, and a show over one; T94 A flush docked panel, its height, and Keep panel in front; T97 The menu bar mark's click takes the keyboard; T98 Settings like About; T99 Tasks in HTML comments read without the comment's marks; T100 The panel's thin stripe, and a docked top that joins the menu bar; T101 Ticking a task in a post's HTML comment takes it out; T102 The panel's stripe at 6 pt; T105 Settings opens without a blink. Then (steps with `git show 82cb6bf1:TESTING.md`): T74 A post edited elsewhere; T88 Full-screen Spaces left to macOS (only with the setting off, now the one behaviour, 0.110.0).
- [ ] T1. Focus queue (0.65.0; was question 41). Uses `focus-queue/` in the playtest folder.
    1. Focus an item in a group that already has a focus.
    2. Check that the row offers Focus Now · Cancel · Focus Next, with Focus Next as the primary (Return).
    3. Try each of the three.
    4. Tick off the front item.
    5. Check that the offer is the item queued behind it.
    Result:
- [ ] T2. Dragging the panel (0.65.1; was question 43).
    1. Drag the panel to the middle of the screen and let go.
    2. Click the desktop: the panel should stay where it is.
    3. Drag it near a screen edge and let go: it should dock.
    4. Hide and show it: does a floating panel keep its spot? Note whether you'd want it to.
    Result:
- [ ] T3. Queued focus rows in Today (0.65.2; was question 43).
    1. Open Today in a group with more than one `#focus`.
    2. Check that the queued items show as rows with the `#focus` chip, and that only the card's item is missing from the list.
    Result:
- [ ] T4. The pinned focus card (0.65.2).
    1. Scroll a long list in Today.
    2. Check that it reads well scrolling under the pinned focus card and progress line.
    3. Check that a tall card's hard bottom edge looks right (question 42 kept the hard edge).
    Result:
- [ ] T5. Pause after a completion (0.65.3; was question 43).
    1. Tick an item that moves when it's done, such as the focus card's item or a `BUGS.md` report.
    2. Watch it pause, fade out, and fade back in.
    3. Does about 0.6 s feel right? Do the rows around it hold still?
    Result:
- [ ] T6. Unsnooze (0.69.1). This writes to the file.
    1. Snooze an item with S.
    2. Find it with ⌘F, since snoozed rows show only in search.
    3. Check that its choice reads Unsnooze, and use it.
    4. Snooze it again with S, then press S again to unsnooze it.
    5. Run `git status` in its folder.
    Result:
- [ ] T7. Quiet Mode (0.69.0).
    1. Turn on Quiet Mode from the ⋮.
    2. Check that inactive projects fold into "Quiet (N)" in the scope menu, the All projects board and All tasks.
    3. Check that the menu bar's `#p0` dot is hidden.
    4. Search with ⌘F, and check that it still finds items in quiet projects.
    5. Turn it off from the menu bar mark's right-click menu.
    Result:
- [ ] T8. The scope follows you between tabs (0.68.0).
    1. Pick a project with a Hugo site on Tasks.
    2. Switch to Posts: it should show that site.
    3. Switch to Clipboard: it should show that project.
    4. Pick a project with no site, then switch to Posts: it should show All sites.
    Result:
- [ ] T9. Show submenus and second clicks (0.68.0).
    1. Click the open Tasks tab: it should step through Tasks and Ideas, Tasks, Ideas.
    2. Click the open Posts tab: it should step through Drafts and Published, Drafts, Published.
    3. Check each scope menu's Show submenu: it should match the tab, with the current choice checked.
    Result:
- [ ] T10. Show fewer animations (0.69.0).
    1. Turn it on in Settings › General › Appearance.
    2. Tick an item and switch tabs: motion should cut or fade rather than slide.
    Result:
- [ ] T11. Copied links (0.71.0). Uses `~/projects/test/clipboard/links.txt`.
    1. Open the panel on Clipboard.
    2. Copy the link with tracking from `links.txt`.
    3. Check that the row shows it without `utm_` and the like, with its host after the age.
    4. Open the row and click Open: it should open in your browser, cleaned.
    5. Turn Clean Link off and check that the row shows the link as copied.
    6. Copy a file path from `links.txt`, open the row, and click Open: it should open in your editor.
    7. Copy a paragraph with a link in it, open the row, and click the link: it should open, not switch to the original.
    Result:
- [ ] T12. The usage log counts (0.71.2, Debug only).
    1. Run `/debug`.
    2. Pick a few menu items, a row choice and a Clipboard chip.
    3. Quit it, then run `"…/Space Command" --usage` from the built app.
    4. Check that what you picked is listed.
    Result:
- [ ] T13. Today by line (0.71.3). This writes to the file. Uses `~/projects/test/today-by-line/PLAN.md`.
    1. Open Tasks on Today: none of the file's five tasks should show.
    2. Add one new task line to the file by hand, and save.
    3. Check that only that line shows in Today.
    4. On your real folders, check that Today is now short: focus, `#p0`, `#p1`, and the last two days' lines.
    Result:
- [ ] T14. A Claude Code copy gets Unwrap and Unindent (0.70.1). Your copy running at 15:00 launched at 11:20, before this fix.
    1. Run `/debug`, so the running copy is 0.71.3.
    2. Open the panel on Clipboard.
    3. Copy a numbered list with wrapped lines from a Claude Code reply in the terminal.
    4. Open the row: Unindent and Unwrap should be on, ahead of Markdown.
    5. Check that the preview has no hard wraps or leading spaces.
    Result: offscreen on 0.79.0 (commander, 2026-10-20, a fixture shaped like a Claude Code reply): "Hard-wrapped text", Reflow and Unindent on ahead of Plain, the preview at the margin with each item on one line. Still to check by hand from a real terminal copy.
- [ ] T15. The Obsidian links (0.72.0). Uses `~/projects/test/obsidian-links/`; its README line has the exact links.
    1. Run one of the README's `open "spacecommand://reveal?…"` lines in Terminal.
    2. Check that the panel shows on Tasks, scoped to that project, with the matching task selected.
    3. Run the link for the two tasks that share their text, and check it picks the one under the named heading.
    4. Copy the plugin into the vault and turn it on in Obsidian.
    5. Open one of the vault's tasks from Space Command: Obsidian should open the note at that task.
    6. From the plugin, jump back to Space Command: the panel should show that task.
    7. With a second vault open in its own Obsidian window, open a task in the test vault from Space Command: it should open in the test vault's window, not the other one.
    Result: step 5 passed on 0.93.2 (the user, 2026-10-21, after the "Vault not found" fix); the other steps not yet run.
- [ ] T16. Unindent tidies the ends (0.72.1).
    1. Open the panel on Clipboard.
    2. Copy all of `~/projects/test/clipboard/untidy.txt` (run `/reset-tests` first if it's missing).
    3. Open the row: Unindent should be on, with the hint "Spaces at the ends".
    4. Check that the preview starts at its first line, ends at its last, and has no trailing spaces.
    5. Turn on Verbatim: Unindent should turn off, and every character should be kept.
    Result:
- [ ] T18. Key commands reach the panel however it's shown (0.75.5). Run it with only one copy running: the first check (2026-10-19) ran on a `--store` copy beside your own, so two apps were up. Either use `/debug`, or quit the second copy before you start. Turn on Settings › General › "Show in Dock and app switcher" first.
    1. Click another app's window, so that app is in front.
    2. Click the ␣⌘ mark to open the panel, then press ⌘,: Settings opens. Close it.
    3. Hide the panel with ⌘W. Right-click the mark and pick Show Panel, then press ⌘,: Settings opens.
    4. Hide it again. Press the panel hotkey (if one is set), then press ⌘,: Settings opens.
    5. Hide it, bring it back with ⌘-Tab, and press ⌘,: Settings opens.
    6. Hide it, bring it back from the Dock, and press ⌘,: Settings opens.
    7. Turn "Show in Dock and app switcher" off. Hide the panel, show it from the mark, and press ⌘,: Settings opens, and the app you were in stays in front.
    Result:
- [ ] T19. A plan phase opens and folds as one block (0.75.6). Run `/debug` and test on your own copy.
    1. In this repo's scope, click a phase line under the current one ("Small work, by area").
    2. Check that its items grow down from the line, and nothing is drawn over the lines below.
    3. Click the same line again.
    4. Check that the items fold back up into it, and the lines below rise with the block's edge.
    5. Click "✓ N phases done" to open it, then click it again to fold it: it should move the same way.
    6. Turn on Settings › General › Show fewer animations, and repeat steps 1 to 4: nothing slides, the items fade in, and they fold away at once.
    7. Turn Show fewer animations back off.
    Result:
- [ ] T20. Show by kind or by file (0.76.0). Run `/debug` and test on your own copy.
    1. In this repo's scope, open Show from the title menu.
    2. Check that it reads All, Tasks, Ideas, a line, then Plan, Tests, Bugs, with All checked.
    3. Pick Plan: the title reads "warped-space-command · Plan", and only `PLAN.md` items show, with the phases.
    4. Pick Tests: only `TESTING.md`'s T-numbers show, each once, with no "Hand tests" row.
    5. Pick Bugs: only `BUGS.md` items show, with no plan.
    6. Click the Tasks tab icon: the list goes back to All.
    7. Switch to a project with no `TESTING.md`, and open Show: Tests is greyed out.
    Result:
- [ ] T21. Opening in Obsidian without the plugin, and the Advanced row (0.77.0). Run `/debug` and test on your own copy, with Obsidian as the Markdown editor.
    1. On Posts, open a post in `~/projects/sites/w42`, which has warped-todo 0.59.1: it opens in Obsidian, at its top.
    2. Check that a card at the top of Posts reads "Open notes at their line with Space Command for Obsidian".
    3. Click the card, then Not Now: it goes away.
    4. Open the post again: the card doesn't come back.
    5. Open Settings › Advanced › Space Command for Obsidian: it reads "On in N vaults", with "· 1 needs an update" while w42 has the old plugin.
    6. Click Get Plugin…: the help page opens in your browser.
    7. In a vault with Space Command for Obsidian on, open a task from Tasks: it lands at its line.
    8. Run `git status` in the vaults you used: nothing has changed.
    Result:
- [ ] T22. Settings › Tasks › Task files (0.78.0). Run `/debug` and test on your own copy. It writes to `~/projects/.spacecommand.toml`, so check `git status` or a diff afterwards.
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
    Result:
- [ ] T23. Clipboard names and the Format chip (0.79.0). Run `/reset-tests`, then `/debug`, and test on your own copy. Uses `~/projects/test/clipboard/naming-pass.txt`; its README line has the full steps.
    1. Copy the whole file from an editor and open it on Clipboard: one line of chips, Reflow and Flush on, then Markdown and Smart Quotes.
    2. Click Flush: it reads Unindent, then Unindent ↳, then turns off.
    3. Click Markdown, then click it again: the menu lists Markdown, Plain and Slack, then Markdown Style, then Off.
    4. Pick Stars, copy another Markdown file, and open its menu: Stars is still checked.
    5. In TextEdit › Services, find "Space Command: Reflow" and "Space Command: Smart Quotes".
    Result:
- [ ] T24. A PLAN.md in a new subfolder shows up (questions 12–14). Test on your own copy.
    1. In a granted folder, outside any repo, make a new subfolder with a `PLAN.md` holding a `## Phase 1` and one `- [ ]` task.
    2. Check that it appears in Tasks within a few seconds, without a relaunch.
    Result:
- [ ] T25. Today's budget (0.80.0). Run `/reset-tests`, then `/debug`, and test on your own copy. Uses `~/projects/test/today-budget/`.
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
    Result:
- [ ] T26. Clipboard's trash and Q&A (0.81.1). Run `/debug` and test on your own copy.
    1. Hover a tile: a trash shows at its top right. Click it: the copy goes. Press ⌘Z: it's back.
    2. With the commander's questions on the clipboard (or `~/projects/test/clipboard/questions.txt`), open the tile: it reads "Questions", with Q&A on.
    3. Answer a yes/no and an A/B question with the chips, and one in words in its field.
    4. Click Copy Answers, then paste into the session: one "N. answer" line each, unanswered ones left out.
    5. Check that the Copy Answers copy isn't listed as a new tile.
    Result:
- [ ] T27. The questions dot and the note line (0.83.0). Run `/debug` and test on your own copy.
    1. Switch to Tasks, and have a session copy its questions (or copy `~/projects/test/clipboard/questions.txt`).
    2. Check that the Clipboard tab's icon gets a red dot.
    3. Open Clipboard: the new tile reads "N min ago • Questions", with the dot.
    4. Open the tile: both dots go.
    5. Check that each question's chips and note share one line.
    6. Copy a plain line of text: it gets no dot.
    Result:

- [ ] T29. Q&A's note as a pencil (0.83.2). Run `/reset-tests`, then `/debug`, and test on your own copy. Uses `~/projects/test/clipboard/questions.txt`.
    1. Copy all of questions.txt and open its tile on the Clipboard tab.
    2. Check that questions 1–3 end their chips' line with a Dim pencil, and 4 and 5 keep an open Answer field.
    3. Click 1's pencil: a Note field opens beside the chips, with the keyboard.
    4. Type "soon" and press Return: it folds back to a filled pencil, whose tooltip reads "soon".
    5. Click it again: the note opens to edit. Click elsewhere in the card: it folds back.
    6. Click Copy Answers and paste: question 1 reads "1. …, soon".
    Result:
- [ ] T30. The decided motion rows (0.83.3). Run `/debug` and test on your own copy.
    1. Open a task row, a post, a clip and a health flag: each opens with a short spring.
    2. Turn on Settings › Appearance › Show fewer animations, and open them again: each appears in place, with no movement, and its contents fade in. Turn it back off.
    3. Switch tabs: instant. Pick another scope in the title's menu: the list crossfades.
    4. Make a playtest file read-only (`chmod a-w ~/projects/test/today-by-line/PLAN.md`), then tick one of its tasks in its project's scope: the box's border turns Terracotta beside the reason, with no shake. The next action clears it. Then `chmod u+w` it back.
    5. Focus a different task with F: the card crossfades to it, and the old focus takes its place in its group.
    6. On Clipboard, click a chip: the row changes in place.
    Result:
- [ ] T31. Q&A from a terminal and another agent (0.84.0). Run `/reset-tests`, then `/debug`, and test on your own copy. Uses `~/projects/test/clipboard/terminal-questions.txt` and `agent-questions.md`.
    1. Copy all of terminal-questions.txt and open its tile: it offers Q&A. Turn it on.
    2. Check 107 shows A · B with A picked, and 108 Yes · No with Yes picked, each question in one piece.
    3. Copy all of agent-questions.md, open it and turn Q&A on.
    4. Check the heading reads "Questions for you (in docs/REVIEW.md)", with no `#` marks, and the labels have no asterisks. The tile's own lines start at question 1, so the heading shows once (0.84.1).
    5. Check 1 and 5 have Yes · No, 2 has "Technical leadership" · "Engineering management", and 3, 4 and 6 only an Answer field.
    6. Pick Technical leadership and click Copy Answers: it pastes as "2. Technical leadership".
    7. Copy a list of questions from a Claude Code session in the terminal and check it reads the same way.
    Result:
- [ ] T32. A Claude Code reply as Q&A (0.85.1). Run `/reset-tests`, then `/debug`, and test on your own copy.
    1. Copy all of `~/projects/test/clipboard/claude-reply.txt`, open its tile and turn Q&A on.
    2. Check 14 has A · B with A picked, and 15 and 16 have Yes · No.
    3. Check the intro shows once, as the card's first heading.
    4. In a Claude Code session in the terminal, select a reply holding numbered questions (from its ⏺ line) and copy it.
    5. Check its tile offers Q&A and reads each question whole, wrapped lines included.
    Result:
- [ ] T33. Wide Q&A chips stay in the panel (0.85.2). Run `/debug` and test on your own copy.
    1. Copy a question list with a question like "Go with A (headed groups), B (an Appearance tab, recommended), or C (a More options fold)?" and open its tile.
    2. Check that question gets A · B · C, with B picked.
    3. Check nothing in the panel is cut off on either side: question numbers, the tab bar, the focus card.
    4. Narrow the panel by dragging its edge: chips wrap onto more lines rather than spilling out.
    Result:
- [ ] T35. The Settings regroup (0.87.0). Run `/debug` and test on your own copy.
    1. Open Settings: the tabs read General, Appearance, Folders, Open In, Tasks, Hugo Sites, Clipboard, Advanced. No Shortcuts.
    2. General: Launch at login; Panel (the panel's hotkey, Keep panel in front); Projects (Quiet Mode with its hotkey beside its switch, Stale after, Docs may be out of date); Updates. Your hotkeys are as you set them.
    3. Appearance: Appearance and Show fewer animations; Menu bar and Dock (Menu bar icon, the `#p0` dot, Show in Dock, Window buttons); Dates.
    4. Clipboard: Copies; Chips, one line each, with the description as a tooltip; References.
    5. Click ▸ on Unindent, Markdown and Clean Link: each opens its options under its line, and changing them works as before.
    6. Every tab fits your screen without scrolling.
    Result:
- [ ] T36. ⌘C copies the open tile (0.88.0). Run `/debug` and test on your own copy.
    1. Open a tile on the Clipboard tab, turn a chip on (Reflow, say), and press ⌘C. Paste somewhere: it's the result, as Copy gives it. No new tile appears.
    2. Hover Copy: its tooltip reads "Copy (⌘C)". Right-click the tile: Copy, with ⌘C, then Remove.
    3. Open a question list with Q&A on and no answers: ⌘C does nothing. Answer one, press ⌘C, and paste: the "N. answer" lines, as Copy Answers gives them.
    4. In a note field, select some text and press ⌘C: only the selection is copied.
    5. With Show in Dock on, use Edit › Copy with a tile open: it copies the tile.
    Result:
- [ ] T37. Show in Dock keeps Settings and the badge (0.88.2). Run `/debug` and test on your own copy. Needs an open `#p0` task.
    1. With Show in Dock off, open Settings › Appearance.
    2. Turn on Show in Dock and app switcher: the Dock icon appears, and Settings stays in front.
    3. The Dock icon has the red badge, counting your `#p0` tasks.
    4. Turn it off: the Dock icon goes, and Settings stays in front.
    5. Turn it on again: Settings stays in front, and the badge is back.
    Result:
- [ ] T38. Rows keep their file order (0.88.1). Run `/debug` and test on your own copy.
    1. Open this repo's scope and find `TESTING.md`'s Hand tests: the open ones read in T order (T30, T31, T32 …), not newest first.
    2. Add a new `- [ ] ` line in the middle of a project's `TODO.md`: in the project's scope it shows where you put it, not at the top.
    3. A `#p1` line still sits above the untagged ones, and ideas still come after tasks.
    Result:
- [ ] T39. Today keeps file order too (0.88.3). Run `/debug` and test on your own copy.
    1. Add a new `- [ ] ` line in the middle of a project's `TODO.md`.
    2. On Today, it appears in that project's section where you put it, not at the top.
    3. A `#p1` line still sits above the untagged ones, and ideas still come after tasks.
    4. Today still picks the same rows as before (new lines and top priorities), only their order changed.
    Result:
- [ ] T40. About's close button (0.88.4). Run `/debug` and test on your own copy.
    1. Open About from the menu bar mark's right-click menu: a small red close light, the size of the panel's window buttons, sits at its top-left, under the stripe (0.88.6).
    2. Hover it: its × shows, with the tooltip "Close (Esc)". Click it: About closes.
    3. Open About from the panel's ␣⌘ badge (or the ⋮ menu with Window buttons on), and close it with the light again.
    4. Esc, ⌘W and a click outside still close it. After clicking Website, About stays behind the browser, and the light closes it.
    Result:
- [ ] T41. About over a full-screen app (0.88.5). Run `/debug` and test on your own copy. Make another app full screen (Safari, say) and stay in its Space.
    1. Right-click the ␣⌘ mark and choose About Space Command: About shows over the full-screen app.
    2. Press Esc: it closes. Open it again and press ⌘W: it closes.
    3. Open it again and click the full-screen app: it closes. Open it again and click its red light: it closes.
    4. Show the panel and click its ␣⌘ badge (or ⋮ › About): About shows over the full-screen app, and closes each way as above.
    5. Open About, then swipe to another Space: it closes, and isn't waiting on either Space when you come back.
    Result:
- [ ] T42. Tests stay out of Tasks (0.88.7). Run `/debug` and test on your own copy.
    1. Open this repo's scope with Show › Tasks: no T-rows from `TESTING.md`. `PLAN.md` and `BUGS.md` items are still there.
    2. Show › Ideas: no T-rows either.
    3. Show › All: the T-rows are back, in `TESTING.md`'s section. Show › Tests: only the T-rows.
    4. On All, note the progress line, then tick a T-row: the line doesn't change. Untick it again.
    5. On Today with Show › Tasks, no T-rows show, even ones you just changed.
    Result:
- [ ] T43. Resizing the panel (0.88.8). Run `/debug` and test on your own copy.
    1. Docked: drag the panel's top or bottom edge. When you let go, it's full height again (less its small gap), at the width you dragged it to.
    2. Click the green light to float it. Drag its top edge up to the menu bar: it stays that tall.
    3. Drag its bottom edge down to the Dock: it stays that tall, and stays floating.
    4. Drag it to within a finger's width of a side edge and drop it there, then resize its bottom edge: it keeps the new size and doesn't dock.
    5. Drag it by its header to a side edge and let go: it docks, full height.
    Result:
- [ ] T44. Three-state test boxes (0.89.0). Run `/reset-tests`, then `/debug`, and test on your own copy. Uses `~/projects/test/test-rounds/`.
    1. In test-rounds' scope, pick Show › Tests. Under "Hand tests": a bar, Moss then Terracotta, and "1 passed · 2 failed · 2 to run".
    2. T2 (`#fail`) and T3 (`[!]`) show a Terracotta box with ×, and no `#fail` chip.
    3. Click T4's box three times: passed, then failed, then passed again (0.90.0). After each, the file reads `[x]`, then `[ ] … #fail`, then `[x]` with `#fail` gone, and the tally follows.
    4. ⌥-click T5: failed in one go. ⌥-click again: cleared.
    5. ⌥-click T3's box: cleared, and the file's `[!]` becomes `[ ]`. Click it twice more (pass, fail), then once again: a plain click on a fail passes it, `[x]` (0.90.0).
    6. ⌘Z after a click puts the line back.
    7. Hover a box: its tooltip says what a click and ⌥-click do.
    8. Show › Tasks lists only "Real work, not a test".
    Result:
- [ ] T45. New Round (0.90.0). Run `/reset-tests`, then `/debug`, and test on your own copy. Uses `~/projects/test/test-rounds/`.
    1. In test-rounds' scope, pick Show › Tests. Hover "Hand tests": ↺ shows before →. Right-click the heading: New Round… leads the menu.
    2. Click ↺. A "New round" box opens over the tests: For version 0.90.0, "from CHANGELOG.md"; Clear Result lines ticked; "Log failures in BUGS.md:" with T2 greyed and "already there", and T3 ticked.
    3. Click New Round. `TESTING.md` gets `- <today> · 1 passed, 2 failed (T2, T3), 2 not run · new round for 0.90.0` under its title, set off by blank lines; T1 is unticked; T2 and T3 stay failed; every Result line is empty.
    4. `BUGS.md` gets `- [ ] **T3 failed: Failed with a [!] box.**` after T2's entry, still under `## Open`.
    5. Press ⌘Z: both files are back as they were.
    6. Pass or fail every test: the tally line ends with "New Round…". Open it, untick T3, and Cancel: nothing is written.
    7. Start a second round: its log line goes above the first, beginning "0.90.0:".
    8. Then run a real round on this repo's `TESTING.md`.
    Result:
- [ ] T46. Preview (0.91.0). Run `/reset-tests`, then `/debug`, and test on your own copy. Needs `hugo`. Uses `~/projects/test/preview-site/` and `preview-broken/`.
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
    11. Settings › Hugo Sites › Preview: enter `hugo server --nope` and press Return. ▶ on preview-site fails with "command error: unknown flag: --nope", then Preview Settings… · Show Log. Preview Settings… opens Settings › Hugo Sites.
    12. Clear the field and press Return: it reads `hugo server -D` again. The next ▶ clears the error and starts the server.
    13. Optional, missing `hugo`: run `brew unlink hugo`, then ▶. It says "Preview needs Hugo: brew install hugo", with How to install hugo. Run `brew link hugo`, then ▶ again: the note goes and the server starts.
    14. Start preview-site, then quit the app. `pgrep -fl "hugo server"`: none of the app's servers are left.
    Result:
- [ ] T47. A task focused by its heading is put aside with Snooze (0.91.1). Run `/reset-tests`, then `/debug`, and test on your own copy. Uses `~/projects/test/focus-heading/`.
    1. In focus-heading's scope, right-click the focus card's "Ship the heading test". Snooze sits where Remove Focus would be, with no second Snooze lower down (0.91.1).
    2. Pick Snooze. The line in `TODO.md` gains `#snooze`, the `## Goals` heading is unchanged, and "Then the next goal" takes the focus.
    3. Press ⌘Z: "Ship the heading test" is the focus again. Select it and press F: it's snoozed again.
    4. Search for "Ship the heading test", right-click it › Unsnooze: it's the focus again.
    Result:
- [ ] T48. New post (0.92.0). Run `/reset-tests`, then `/debug`, and test on your own copy. Steps 10–11 need `hugo`. Uses `~/projects/test/newpost-mixed/`, `newpost-toml/` and `newpost-archetype/`.
    1. Posts › newpost-mixed: + sits right of ▶ (0.93.1). Click it: a row opens at the top of Drafts with the title field focused, and Create in reads notes · posts.
    2. Type "Crème Brûlée, Again!" and click "Create in": content/notes/creme-brulee-again.md, with Single file picked.
    3. Pick posts: content/posts/creme-brulee-again/index.md, with Folder picked. Pick Single file: …/creme-brulee-again.md.
    4. Press Esc: the row closes.
    5. Click + again, pick notes and type "Already here": the path shows in Terracotta, and Create Draft is greyed.
    6. Type "A new note" and press Return. content/notes/a-new-note.md is made with title "A new note", the date with its offset, and draft: true. It's at the top of Drafts, expanded, and opens in your editor.
    7. ⌘Z: the file is gone.
    8. Make one in posts as a Folder, then ⌘Z: the file and its folder are gone.
    9. Site Info: New posts reads Match each section, with the habits under it. Pick Single files: a new post in posts starts as a single file.
    10. In newpost-archetype, make "From the archetype": it has the archetype's summary and figure, filled by `hugo`, and the title "From the archetype" as typed.
    11. Run `brew unlink hugo`. In newpost-archetype, make another: it has working_on and "Start with the hook.", with no summary and no figure. In newpost-toml, make "A second post": its front-matter is TOML (+++, title = "A second post"). Then run `brew link hugo`.
    12. Click "Stew" in newpost-mixed, then its ⓘ: File, Tags "food, winter", and Slug "stew-night". Bread shows Categories "baking".
    Result:
- [ ] T49. A docked panel always floats; Show over full-screen apps (0.93.0). Run `/debug`, and test on your own copy. You need a second desktop and an app that can go full screen (Safari, say).
    1. Settings › General › Panel: Keep panel in front reads "A floating panel stays over other apps' windows. A docked one always does." Below it, Show over full-screen apps is on.
    2. Turn Keep panel in front off. On Desktop 2, open a Chrome window wide enough to reach the right edge, then show the panel docked on the right.
    3. Switch to Desktop 1 and back to Desktop 2, a few times: the panel stays over Chrome each time, and clicking Chrome doesn't cover it.
    4. Drag the panel away from the edge and let go, so it floats. Click Chrome: Chrome covers the panel.
    5. Turn Keep panel in front on. Click Chrome: the floating panel stays over it. Turn it off again.
    6. Show the panel docked again. Click Chrome: the panel stays over it.
    7. Put Safari in full screen (green button), and switch to its Space: the panel shows over Safari.
    8. Turn Show over full-screen apps off. Switch to a desktop, then back to Safari's Space: no panel. Switch to a desktop: the panel is there again, as you left it.
    9. On Safari's Space, press the panel's hotkey: it shows there, as asked. Hide it, then turn Show over full-screen apps on again and take Safari out of full screen.
    Result:
- [ ] T50. A failed New post gets Preview's way out; + at the header's right end (0.93.1). Run `/reset-tests`, then `/debug`, and test on your own copy. Needs `hugo`. Uses `~/projects/test/newpost-broken/` and `newpost-mixed/`.
    1. Posts › newpost-mixed, stopped: the header reads ▶ then +. Click ▶: it reads ● :1313 ■ then +, with + where it was. Click ■.
    2. In newpost-mixed, click +, type "Made by hugo" and press Return: the draft is made (hugo ran), at the top of Drafts. ⌘Z removes it.
    3. Posts › newpost-broken: click +, type "Will not work" and press Return. Under the row, in Dim: hugo's "failed to parse archetype template…" error, then Posts Help · Show Log.
    4. Click Show Log: Console opens `Preview newpost-broken.log`, headed `hugo new content posts/will-not-work.md`, with the same error.
    5. Click Posts Help: the Posts help opens in your browser.
    6. Change the title: the note goes.
    Result:
- [ ] T51. Settings › Licence and the licence link (0.94.0). Run `/reset-tests`, then `/debug`, then quit that copy, so only the test copy runs. These runs use a test index and the licence library's test keys (`--test-keys`), so your own folders and settings are left alone. The keys below are test keys for "Ada Lovelace": a personal one, `SPACECOMMAND-1-U0MBAQEAAQAAUQsIb3JkLTEwMDEMQWRhIExvdmVsYWNlD2FkYUBleGFtcGxlLmNvbdXtA94WRGSiNoa4DQxePWh1nSGFByUwjBj9jxJ05kKp9gIA9Gz2ZYjQaj8oHxNaQOri36P3wDsDxWILw6Zs1A4`, and a beta one, `SPACECOMMAND-1-U0MBAQMAAQAAUQsPYmV0YS0yMDI2MTAyMS0xDEFkYSBMb3ZlbGFjZQ9hZGFAZXhhbXBsZS5jb20TOhPCGrc9Hp1Z7b84RkLpOSEmzV2EpCOf2Faw2rwc0BgYAHRHAYSKIelStb2v2R-rEqm_Fng4HRVdeWrrXGQE`.
    1. In Terminal, from the repo, run `".build/xcode/Build/Products/Debug/Space Command.app/Contents/MacOS/Space Command" --store /tmp/sc-licence.sqlite --grant ~/projects/test --test-keys --show-panel`. Open Settings › Licence: a key field, with Add Licence greyed.
    2. Paste the personal key with a word changed in the middle: one red line says the key has changed, and Add Licence stays greyed.
    3. Paste the personal key inside a few lines of email text, with a line break in the middle of the key: "Personal · Ada Lovelace" shows, and Add Licence wakes. Click it: the tab reads "Licensed to Ada Lovelace", with Copy Key and Remove Licence…, at once.
    4. Open About: "Licensed to Ada Lovelace" is under the version.
    5. Click Copy Key, and paste it somewhere: only the key, on one line.
    6. Click Remove Licence…: it asks first, with Cancel as the default. Remove it: the key field is back.
    7. In another Terminal, run `open "spacecommand://licence?key=SPACECOMMAND-1-U0MBAQEAAQAAUQsIb3JkLTEwMDEMQWRhIExvdmVsYWNlD2FkYUBleGFtcGxlLmNvbdXtA94WRGSiNoa4DQxePWh1nSGFByUwjBj9jxJ05kKp9gIA9Gz2ZYjQaj8oHxNaQOri36P3wDsDxWILw6Zs1A4"`: Settings › Licence comes forward asking "Add the licence for Ada Lovelace?". Click Cancel: nothing is added. Run it again and click Add Licence.
    8. Quit the test copy, and start it again with the same command: still licensed. Then run `rm /tmp/sc-licence.*` and `/debug` to get back to your own copy.
    Result:
- [ ] T52. A beta without a beta key is read-only (0.94.0). Run `/reset-tests`, then `/debug`, then quit that copy, so only the test copy runs.
    1. Run `rm -f /tmp/sc-licence.licence.txt`, then `".build/xcode/Build/Products/Debug/Space Command.app/Contents/MacOS/Space Command" --store /tmp/sc-licence.sqlite --grant ~/projects/test --test-keys --beta 0 --show-panel`. Under the focus card, on every tab: "This beta needs a beta key." with Add Key….
    2. Tick a task, add a task with +, and press ⌘Z: each is refused in place with "This beta needs a beta key to make changes.", and `git status` in `~/projects/test` shows nothing changed.
    3. Click Add Key…: Settings › Licence says "This beta needs a beta key", over a Beta key field.
    4. Paste the personal key from T51: "That's a licence, not a beta key…", and Add Key stays greyed.
    5. Paste the beta key from T51 and click Add Key: the tab shows "Beta key · Ada Lovelace", "This beta runs until …" (30 days from today) and Check for Updates. The banner goes from the panel at once.
    6. Tick a task: it's written. Revert it in `~/projects/test` with git if you like.
    7. Quit the test copy, run `rm /tmp/sc-licence.*`, then `/debug`.
    Result:
- [ ] T53. A beta's last days, and after it ends (0.94.0). Quit Space Command first, so only the test copy runs. Uses the beta key from T51.
    1. Run `".build/xcode/Build/Products/Debug/Space Command.app/Contents/MacOS/Space Command" --store /tmp/sc-licence.sqlite --grant ~/projects/test --test-keys --beta 28 --licence <beta key> --show-panel`. Under the focus card: "This beta ends <the day after tomorrow's weekday>. Update to keep going." in amber, with Check for Updates. Ticking still works.
    2. Quit it, then run the same with `--beta 30`: "This beta ends today."
    3. Quit it, then run it with `--beta 31`: "This beta has ended. Update to make changes." in red. A tick is refused in place with the same words. Settings › Licence says "This beta ended on …".
    4. Click Check for Updates: Sparkle checks (there's no feed yet, so it says it couldn't, or that you're up to date). Note what it says.
    5. Quit it, run `rm /tmp/sc-licence.*`, then `/debug`.
    Result:
- [ ] T54. The release script's dry run (0.94.0). Needs `tools/config.toml`. It builds and signs with Developer ID, and signs an appcast with the Sparkle key, so macOS may ask for your Keychain password once or twice. It notarizes and uploads nothing.
    1. Run `tools/release.sh dry-run`. It refuses if HEAD isn't pushed, and warns that `LicenceKeys.published` is empty until `sc-licence keygen`'s public key is committed.
    2. Check that it ends with "Dry run complete", and that `.build/release/archives/` holds `Space-Command-<version>.zip`, its `.md` notes, and `appcast.xml` with a `<sparkle:channel>beta</sparkle:channel>` item.
    3. Check that the rsync lines at the end list only the zip (into `releases/`) and `appcast.xml`.
    4. Unzip the zip and run the app inside: it shows the "needs a beta key" banner (no key works until the real public key ships).
    Result:
- [ ] T55. A beta checks for updates on its own (0.94.3). Do it with T54's dry-run build, which is a beta. Its settings are your own copy's, so note the value first and put it back after.
    1. Run `defaults read ca.space-command.SpaceCommand SUEnableAutomaticChecks` and note what it says (0 or 1, or "does not exist").
    2. Quit Space Command, then run `defaults delete ca.space-command.SpaceCommand SUEnableAutomaticChecks`.
    3. Open the app from `.build/release/derived/Build/Products/Release/Space Command.app`. Settings › General › Updates: "Check for updates automatically" is ticked.
    4. Untick it, quit, and open the beta again: it stays unticked.
    5. Quit it, then put your value back with `defaults write ca.space-command.SpaceCommand SUEnableAutomaticChecks -bool NO` (or `YES`, or `defaults delete …` if it didn't exist), and run `/debug`.
    Result:
- [ ] T56. The welcome (0.95.0). Quit Space Command first, so only the test copy runs. It uses a test index and test settings, and adds `~/projects/test` only.
    1. In Terminal, from the repo, run `".build/xcode/Build/Products/Debug/Space Command.app/Contents/MacOS/Space Command" --store /tmp/sc-welcome.sqlite --reset-all`. The welcome opens on step 1, "Choose the folders you work in".
    2. Drop `~/projects/test` from the Finder onto the dashed box: it's listed, and Continue appears. Click Add Folder…: the open panel starts at your home folder. Cancel it.
    3. Continue. Step 2 has the three switches (on, on, off) and the Clipboard line. Turn "Show posts for Hugo sites" off, then click Scan Folders.
    4. Step 3 reads "Reading your folders…", then "Found N projects" with the folder's count, or "That's a lot of projects" past 40. Note which, and whether the count looks right.
    5. If it's the long one, click Review in Settings…: Settings › Folders opens beside the welcome, with the folder selected and its projects listed.
    6. Continue. Step 4: click Use ⌃⌥Space: the shortcut reads ⌃⌥Space, and Hidden joins the Menu bar icon choices. Click Open Space Command: the welcome closes and the panel shows.
    7. On Posts, the playtest folder's sites wait to be shown (Show posts was off). Settings › Hugo Sites shows "Show posts for Hugo sites" off.
    8. Quit, run `rm /tmp/sc-welcome.*`, then `/debug`.
    Result:
- [ ] T57. The tour (0.95.0). Quit Space Command first. Uses a scratch copy of the playtest folder, so nothing of yours is written.
    1. Run `rm -rf /tmp/sc-tour && mkdir /tmp/sc-tour && cp -R ~/projects/test/newpost-mixed /tmp/sc-tour/`.
    2. Run `".build/xcode/Build/Products/Debug/Space Command.app/Contents/MacOS/Space Command" --store /tmp/sc-tour.sqlite --reset-all`. In the welcome, choose `/tmp/sc-tour`, Scan Folders, then on step 3 click Add Tour (In: sc-tour/Space Command Tour/). It reads "Added …". Open Space Command.
    3. Tasks shows the Space Command Tour project with "Try these", and "Your Hugo site" (newpost-mixed is a site). `/tmp/sc-tour/Space Command Tour/TODO.md` matches.
    4. Do each task as it says (tick, p1, focus, snooze, then the site's two), then tick the rest. Once the last box is ticked, a "Tour done." card leads Tasks, with Setting up Space Command (opens the help's setup page), Keep Tour and Remove Tour.
    5. Click Remove Tour: no question (only ticks and tags changed), and the folder goes to the Trash. Press ⌘Z in the panel: it's back.
    6. Add a line of your own to the tour's TODO.md. Right-click the project's name (its scope title) and choose Remove Tour…: it asks, and says something was edited or added. Cancel.
    7. Quit, run `rm -rf /tmp/sc-tour /tmp/sc-tour.*`, then `/debug`.
    Result:
- [ ] T58. Projects in Settings › Folders (0.95.0). Run `/reset-tests`, then `/debug`, and test on your own copy.
    1. Open Settings › Folders: the first folder is selected, and "N projects in …" lists its projects.
    2. Select `~/projects/test` (or add it): click Leave Out on one project. It's added under "Ignored in", the folder's `.spacecommand.toml` has it, and the project leaves the panel.
    3. Press ⌘Z in Settings: it's back, in the list and in the panel.
    4. Note whether the list is useful as a review, and whether Rename should sit beside Leave Out.
    5. Run `git status` in the folder, and revert what you don't want.
    Result:
- [x] T59. Settings takes clicks straight away (0.95.1). Run `/debug`, and test on your own copy, with Show in Dock and app switcher off (the menu bar app).
    1. Click in another app (Safari, say), then open Settings from the menu bar mark's menu.
    2. Settings › General: click Keep panel in front, then Show over full-screen apps. Each turns on with the first click, in Sage, and back off with the next.
    3. Type in a field (Settings › Advanced › + under Ignored in every folder): the text goes in. Press Esc.
    4. Work in Settings for a minute, opening the panel with its hotkey now and then. Note whether Settings ever jumps forward on its own, or loses your clicks.
    5. With nothing granted (a test run, as in T56), the welcome's buttons work on the first click too.
    Result: Passed (the user, 2026-10-29). A narrower full-screen case remains; it needs a more specific test before it can be fixed, and may ship as is.
- [x] T60. `/debug-test` (0.95.2).
    1. Run `/debug-test`. With your copy running, it asks whether to quit it or run beside it. Say quit.
    2. The welcome opens. Rehearse it, but leave Open at login off, and add the tour only to a scratch folder.
    3. Quit the test copy, and run `/debug-test` again: the welcome opens fresh, with nothing remembered.
    4. Quit it, then run `/debug-test` with `--folder ~/projects/test` (after `/reset-tests`): no welcome, and the panel shows the playtest folder.
    5. Quit it and run `/debug`: your own copy is back, with your folders and settings as they were.
    Result: Passed (the user, 2026-10-28: onboarding tested, good for this pass).
- [x] T61. Leave Out and ignores are quick (0.95.4). Run `/reset-tests`, then `/debug`, and test on your own copy.
    1. Settings › Folders, select `~/projects`. Click Leave Out on a project: its row goes at once, the entry shows under "Ignored in" with "Updating…" for a moment, and the panel drops the project within a second.
    2. Select that entry and click −: the project's back in both lists within a second or so.
    3. Leave Out a project inside `!!!projects-to-archive`: the entry reads `\!!!projects-to-archive/<name>/`, and the project goes (before 0.95.4 it stayed).
    4. Click + under Ignored in and pick `!!!projects-to-archive` itself: every project in it goes. Keep it or take it out with −, as you like.
    5. ⌘Z after a Leave Out brings the project back.
    6. Run `git status` and `git diff` in `~/projects` if it's a repo, or check `~/projects/.spacecommand.toml`, and revert what you don't want.
    Result:
- [x] T62. The welcome's window and its first scan (0.96.0). Run `/debug-test` (it asks before quitting your copy).
    1. The welcome has no title bar or close button, and the ␣⌘ mark heads it. Drag it by its background: it moves.
    2. Step through to the key step and back: the mark heads every step.
    3. On step 1, choose a big folder (`~/projects`), then Scan Folders. While it reads, the line under the title counts folders read and projects so far, rising, and a tip changes every six seconds. Note whether the tips read well and the wait feels shorter.
    4. Press Esc: the welcome closes. Quit the test copy, run `/debug-test` again, and press ⌘W on the welcome: it closes too.
    5. Run `/debug` to get your own copy back.
    Result: Passed (the user, 2026-10-28: onboarding tested, good for this pass).
- [x] T63. Settings' sidebar, search and 14 pt (0.97.0). Run `/debug`, and test on your own copy.
    1. Open Settings: a title bar reads Settings, the sidebar lists the panes with coloured icons, and Licence sits apart at the bottom. The pane's name heads the form.
    2. Click through every pane: the window fits each one, keeping its top edge, and nothing is cut off or left with a big gap below. Folders and Tasks especially.
    3. Press ⌘F, type "dock": Appearance stays bright, the other panes dim, and four settings list with "Appearance › Menu bar and Dock". Click one: Appearance opens and search clears. Try "hot" and "ignore". Press Esc in the field: it clears.
    4. Text reads at 14 pt, fields and pop-ups are larger, and switches are their usual size. Note whether 14 pt is right, or 13 or 15 would be better.
    5. System Settings › Accessibility › Display › Text size: make it larger, then quit and reopen Space Command and open Settings. Note whether Settings grew. (macOS may not pass its text size to apps outside its list; say what you see.) Put it back.
    6. Switch to dark mode: the sidebar, panes and search read well.
    Result:
- [x] T64. Settings › Folders: groups, links and editable ignores (0.98.0). Run `/reset-tests`, then `/debug`, and test on your own copy.
    1. Settings › Folders, select `~/projects`. A subfolder with two or more projects (`!!!projects-to-archive/`, `test/grouped/`) is one Sage row with its count, ›, and Leave Out All. Click ›: its projects list under it on a guide line, each with an outlined Leave Out. Every project row has a repo, vault, site or folder glyph.
    2. Click Leave Out All on `test/grouped/`: the row goes at once, "Updating…" shows by the headers for a moment, and `test/grouped/` is added under Ignored in. ⌘Z brings it back.
    3. Under Ignored in, double-click an entry: it becomes a field. Change it and press Return: it's saved where it stood (check the `.spacecommand.toml`). Double-click again and press Esc: nothing changes. ⌘Z puts back your edit.
    4. Click + under Ignored in: Choose Folder… and Add Pattern. Pick Add Pattern, type `*.bak`, press Return: it's added. Select it and click −.
    5. Watched folders: `test/test-project/`'s symlinked folder is offered in Sage under `~/projects`, with Follow. Click Follow and approve: the target joins Watched folders after `~/projects`, with a link glyph and "Followed from …". Select it and click −: it's unfollowed, and the offer is back.
    6. Run `git status` in `~/projects` if it's a repo, or check `~/projects/.spacecommand.toml`, and revert what you don't want.
    Result:
- [x] T65. Today on a first run, and Settings' window (0.99.0).
    1. Run `/debug-test` (it asks before quitting your copy), choose `~/projects` and `~/writing` in the welcome, and open Space Command. Today lists open lines from your most recently changed files, a few per project, with "Little is new yet, so these are from your most recently changed files." above them.
    2. In that test copy, Settings › Folders: Leave Out a project that has lines on Today. They leave Today, and the project leaves All projects and the scope menu. ⌘Z brings it back.
    3. Quit the test copy and run `/debug`. Open Settings: it opens at one size. Click through every pane: the window stays that size, and Clipboard and Tasks scroll inside it. Resize it, close it and open it again: your size is kept.
    4. Settings › Folders: select a watched folder. Its highlight is rounded and inset, with its glyph and text padded inside, not flush. The same in Ignored in.
    5. Click anywhere on a folder of projects' row (not its button): it opens and closes. There's no triangle.
    6. Hover a repo, vault or site glyph in the projects list: its tooltip says what it is.
    7. The sidebar's icons read in their colours.
    8. Advanced and Licence sit at the bottom of the sidebar, under a rule, and stay there as you resize the window (0.99.1). With `/debug store`, Advanced is there alone.
    Result: Passed (the user, 2026-10-28: onboarding tested, good for this pass).
- [ ] T66. A self-contained test run, and the welcome's two ways in (0.99.3).
    1. Copy something (any text). Run `/debug-test` (it asks before quitting your copy). The welcome's first step shows two cards: A folder of projects, and Projects one at a time. Each opens the folder picker. Choose `~/projects`.
    2. Finish the welcome. Settings › Folders › Ignored in for `~/projects` is empty: your own ignores (`sites/w31/` and the rest) don't show.
    3. The Clipboard tab doesn't list what you copied before the test run started. Copy something new: it shows.
    4. Leave Out a project. Then check `~/projects/.spacecommand.toml`: unchanged. The test run's own is in `.build/test-run/config/`.
    5. Quit the test copy and run `/debug-test` again: the welcome is fresh, and Ignored in is empty again.
    6. Run `/debug` for your own copy: your ignores are as they were.
    Result:
- [ ] T67. Alpha, Demo, and ignores a line each (0.100.0).
    1. Run `/debug`. Settings › Licence reads "Alpha", "An early build, for testing. It runs until <14 days from today>, then asks for an update.", with What's New…. Click it: the changelog opens in your browser. About's line under the version reads "Alpha".
    2. In your own copy, Settings › Folders: Leave Out a project in `~/projects/test`. Open `~/projects/.spacecommand.toml` in vim: `ignore = [` then one entry a line, your earlier entries kept as written. Revert it with git, or ⌘Z.
    3. Ask me (or the commander) for snapshots with `--alpha 12` and `--alpha 15` to see the warning and ended banners, and `--test-keys` for Demo; no need to wait two weeks.
    Result:
- [ ] T68. Show in the scope menu (0.100.2). Run `/debug`.
    1. On Tasks, open the scope menu (the title): Today, All tasks and All projects, a separator, Show ▸, a separator, then your projects, with Quiet (N) at the end if Quiet Mode is on.
    2. With many projects (your ~/projects), Show is in reach without scrolling the menu.
    3. On Posts: All sites, then Show ▸ between separators, then your sites.
    4. ⌥⌘1 and ⌥⌘2 still pick the first two options.
    Result:
- [ ] T69. One focus rule (0.100.3). Each step starts with another app in front (Safari, say).
    1. Run `/debug-test` (it asks before quitting your copy). Click "A folder of projects", pick ~/projects: it's selected at once, with no wait. Cancel and try again: still instant.
    2. Finish the welcome. With Settings › General › Show in Dock and app switcher off (menu bar mode), click in Safari, then open the panel with its hotkey: the menu bar shows Space Command's menus, and ⌘, opens Settings.
    3. Click in Safari, then click a task's box in the panel: one click ticks it.
    4. Hide the panel with its hotkey: Safari has the keyboard again.
    5. Open Settings from the ␣⌘ menu with Safari in front: its switches are coloured, and the first click on one lands. The same in About.
    6. Turn Show in Dock and app switcher on and repeat 2 to 5: the same, plus the Dock icon.
    7. If anything opens without taking the keyboard, run with `--trace-windows` and look for "activation refused".
    Result:
- [ ] T70. Motion's open rows (0.101.0). Run `/reset-tests`, then `/debug`.
    1. Open the `motion` project's scope on Tasks. In Terminal, run `~/projects/test/motion/change.sh`. "Oil the shelf once it's dry" fades out and the rows close up. Then "Buy wall anchors" and "Find the stud finder" open in from no height under "Hang the shelf".
    2. Pick Show › All from the title's menu. Click "A pegboard for the tools", then Make a Task: its Sage ring turns into a box.
    3. Set a priority on a row from its menu: the row changes in place, with no fade and no opening.
    4. Turn on Settings › General › Show fewer animations. Run `/reset-tests` and the script again. The row still fades out, the rows jump closed, and the new rows appear in place with a Sage tint that fades. Make a Task changes the ring at once.
    5. Run `/debug-test` (it asks before quitting your copy). In the welcome, each step crossfades into the next. Pick two folders. While "Reading your folders…" shows, each folder appears with its project count as its scan finishes.
    Result:
- [ ] T71. Add Task with room, and Preview's future posts (0.101.1). Run `/debug`.
    1. On Tasks, in a project's scope, click a group's +. The row holds a dashed box and the system's rounded field, with its blue focus ring and the cursor in it. "PLAN.md ▾" (or the group's file) is a chip at the field's right end. There's no key line under it and no band behind the row.
    2. Type a long task: the text scrolls before it reaches the chip and never runs under it.
    3. Click the chip: a menu opens from it, over the list, with the place and file in use checked (0.114.2; before, the choices opened under the field). Pick a section: the chip reads "PLAN.md › <section> ▾", and the cursor is back in the field.
    4. Press Return: the task is written and the row closes. Open it again, type a task, and press ⌘Return: it's written, and the field is empty and ready for the next. Press Esc: the row closes and nothing is written.
    5. In a folder without a TODO.md, the + still asks "has no TODO.md. Create it, with this task?" under the field.
    6. On Posts, ▶ w42's preview. Click Preview on "manifesto-and-what-im-about" (dated 2026-11-24): the post opens rather than a 404.
    Result:
- [ ] T72. The year row on one line (0.101.2). Run `/debug`.
    1. On Posts, pick w42. The years read 2026 2025 … on one line, ending in "…", with no second line.
    2. Click "…": the row opens to every year, wrapping, with Undated and then "less" at the end. Click a year: the list jumps to it.
    3. Click "less": the row folds back to one line.
    4. Widen the panel: more years show before "…". With room for every year, there's no "…".
    Result:
- [ ] T73. Tasks in a post, and a file as the focus (0.102.0). Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › Tasks in a post, then check:
    1. In the expanded post, the tasks' boxes line up with the post's ring, and the gaps above and below the list are even.
    2. On w42, the manifesto draft lists its seven bracketed tasks, each by its bracket's words, and its folded row shows "☐ 7".
    3. A `(#p1)` written in prose now reads as a priority. If a file of yours changes meaning because of this, note it here.
    4. How does a whole file as the focus feel, finishing on its own when its last task is ticked? (The user: "This still feels weird, but we'll playtest.")
    Result:
- [ ] T75. New post's row, redesigned (0.102.3). Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › New post and A failed New post, then check:
    1. The row's field sits in the column, lined up with the post titles under it, and matches Add Task's field on Tasks (height, ring, the chip's place).
    2. Type a long title: the text scrolls before it reaches the chip and never runs under it.
    3. On one of your own sites, + then a title: the path under the field is the one you'd have made by hand.
    4. Does the Amber clash ring read clearly against the system's blue focus ring?
    Result:
- [ ] T76. `#focus` in a post's title (0.103.0). Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › Title focus, then check:
    1. On one of your own drafts, add `#focus` to its title in Obsidian and save: within a second or two it's the focus card, titled without the tag, and its row shows the "focus" chip.
    2. Try a bare title (`title: Sidebars #focus`, no quotes) and a TOML one (`title = "Sidebars #focus"`): both make it the focus.
    3. Finish its last task: the tag leaves the title, and the title's quotes and spacing are as they were.
    4. Does a title's `#focus` feel better or worse than the bare `#focus` line?
    5. (0.103.1) Publish a draft whose title has `#focus` and tasks open: the warning reads "N tasks still open in this post, and its title has `#focus`." Publish Anyway leaves the title as it was.
    Result:
- [ ] T77. A post's detail (0.104.0). Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › Post detail, then check:
    1. On one of your own drafts with tasks, open its detail: the card's folded line reads right, and the sections match the post's `##` headings.
    2. A section's → opens the post at that heading in your editor (Obsidian too, if you use its plugin).
    3. Spacing: the card, the tasks card and the buttons sit as Tasks' project scope does (health card, then group cards). Note anything that looks off.
    4. Quit and relaunch while in a detail: it comes back to the same post. Reset Panel State… takes you to All sites.
    Result:
- [ ] T78. Preview on Tasks (0.105.0). Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › Preview on Tasks, then check:
    1. On one of your own sites, focus a draft and start Preview from the focus card: the port opens the draft's own page.
    2. With a site running, Today's group header shows its deck; is it useful there, or noise? (The user: "cut it back where it's noise.")
    3. Is the focus card's deck (top right, beside "1 of N" when there's a queue) easy to find, and out of the way when you don't want it?
    4. Does the Preview row read well on the health card, between the health flags and the plan?
    Result:
- [ ] T79. Tags stay where they're written (0.106.0). Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › Tags in place, then check:
    1. On your own Today and All tasks, lines read as you wrote them. Note any row that now reads worse.
    2. A row cut to two lines: is the "…" in a sensible place when a chip sits near the cut?
    3. The focus card now shows its own [todo] and [focus] chips. Is that noise there?
    4. On Posts, an expanded draft's bracketed tasks show the whole line, not just the bracket's words. Better or worse for reviewing a draft?
    5. A tag at the very end of a line: should it go back to an end chip, or hide for `#todo`? (Deferred by the user: "we can ignore that to start".)
    Result:
- [ ] T80. Post titles and chip spacing (0.106.1). Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › Tags in place, then check:
    1. On Posts, open a long-titled draft's detail: the card's first line shows the whole title, up to two lines, above "Draft · …".
    2. In `tags-in-place/`, a chip next to "(", "[" or "," has a small gap now. Does 2.5 pt read right at this size, or should it be tighter (1 pt) or wider?
    Result:
- [ ] T81. The post detail's header (0.106.2). Run `/debug`. On Posts, open a draft's detail:
    1. The header reads "<site> Post ▾", and a click opens the scope menu as before.
    2. Narrow the panel as far as it goes: the site name is cut with "…", and "Post" stays.
    Result:
- [ ] T82. A post's focus ends on publish (0.107.0). Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › A post's focus ends on publish, then check:
    1. A focused draft with nothing open stays on the card as "… · no open tasks". Is that the right nudge to publish, or does it need words like "ready to publish"?
    2. Do the warning's three choices read right: Publish As Is, Cancel, Publish and End Focus? (The commander's labels; yours to revise.)
    3. On your own sites, focus a draft and publish it with Publish and End Focus. Then check `git status` in that site.
    Result:
- [ ] T83. Preview on the post detail's card (0.107.1). Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › Post detail, then check:
    1. On one of your own drafts, open its detail: the folded line ends in ▶, with no ⓘ. Start it, and the port opens this post's page.
    2. Clicking ▶, the port or ■ never folds or unfolds the card; clicking the rest of the line still does.
    3. Unfold the card: its front matter rows (Tags, Categories, and so on) read well between Words and Site, or are they too much there?
    4. (0.107.2) The deck sits at the right of the card's title, not on the folded line, which ends in nothing. On a post with a long title, the title wraps beside the deck, never under it.
    Result:
- [ ] T84. A post's focus card (0.107.3). Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › A post's focus card, then check:
    1. On one of your own focused drafts, the card on Tasks has no ▶, and a click on it opens the post's detail on Posts.
    2. ‹ on the detail goes back to where Posts was, not to Tasks. Is that the right way back?
    3. A task's focus card in a site's project still has its ▶, and a click still folds and unfolds it.
    Result: step 2: yes, ‹ back to Posts is right (the user, 2026-10-23).
- [ ] T85. The focus offer says where it's from (0.107.4). Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › An offer says where it's from, then check:
    1. On your own folders, finish a focus on Today: the offer names its project and file, or reads as a file's card.
    2. Does the "project · file:line" line under an offered task read as context, or is it too much on the offer?
    Result:
- [ ] T86. Chips apart, and the offer's file line (0.107.5). Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › An offer says where it's from, then check:
    1. On the offer, and on any row with two tags side by side ("#todo `#focus`"), the chips have a clear gap between them.
    2. The offer's line under a task reads only "TODO.md:4" in its project's scope, and "focus-queue · TODO.md:4" on Today. A click opens the file there.
    3. On your own folders, rows with a tag mid-sentence still read evenly: is the gap beside a chip right, or too wide?
    Result:
- [ ] T87. A bracket against its chip (0.107.6). Run `/reset-tests`, then `/debug`. On Posts, in `post-tasks`, open "Stew night"'s tasks, then check:
    1. In "(`#todo` find the old photo)" and "[`#todo` GAP: …]", the "(" and "[" sit against the chip, about as close as ")" sits to the word before it. Does it read right?
    2. Narrow the panel until a bracket wraps: it goes to the next line with its chip, never alone at a line's end.
    3. Elsewhere ("peak `#todo`", "#todo `#focus`"), the gap beside a chip is as it was.
    Result:
- [ ] T89. A copy goes to the place in view (0.108.0, 0.109.1). Run `/reset-tests`, then `/debug`. Follow `~/projects/test/README.md` › Copies go to the place in view, then check:
    1. On your own folders, open a w42 post on Posts and copy a line from it in your editor: the copy shows in Clipboard's w42 scope.
    2. On Tasks, pick `hugo-site`, then close the panel and copy a line of text from any app: on Clipboard, it's only in All copies, not under hugo-site.
    3. With the panel still closed, run `printf '␣⌘ Copy · in post-tasks\n\nTagged while closed\n' | pbcopy` in Terminal: it's under post-tasks.
    4. With the panel open on `hugo-site`'s Tasks scope, run `printf '␣⌘ Copy · in nowhere\n\nNot filed\n' | pbcopy`: it's only in All copies, not under hugo-site, and its line ends "in nowhere?" in Dim.
    Result:
- [ ] T90. A copy's scope annotation (0.109.0). Run `/reset-tests`, then `/debug`. Open the panel on Today, then in Terminal:
    1. Run `printf '␣⌘ Copy · in HUGO-SITE\n\nFiled by name\n' | pbcopy`. On Clipboard, the copy is under hugo-site (the name matched without its case), and the tile reads only "Filed by name". Click Copy, then paste into a text editor: the ␣⌘ line isn't there.
    2. Run `printf '␣⌘ Copy · in ~/projects/test/post-tasks/content\n\nFiled by path\n' | pbcopy`. It's under post-tasks, the scope that holds that folder.
    3. Run `printf '␣⌘ Copy · in nowhere\n\nNot filed\n' | pbcopy`. It's only in All copies, and its line under the text ends "in nowhere?" in Dim.
    4. On Tasks, pick `repo-with-plan`, then run `printf '␣⌘ Copy · in hugo-site\n\nWins over the tab\n' | pbcopy`. It's under hugo-site, not repo-with-plan.
    5. Run `printf '␣⌘ Questions · commander · 2026-10-23 · in hugo-site\n\n1. Does it file?\n2. Does Q&A still open?\n' | pbcopy`. It's under hugo-site, with its dot and Q&A, and the ␣⌘ line still shows.
    Result:
- [ ] T92. One Squash Done is enough (0.110.1). Run `/reset-tests`, then `/debug`. Uses `~/projects/test/today-budget/`.
    1. Open the panel, wait a moment, then run `~/projects/test/today-budget/fill.sh` (about 20 s).
    2. In Tasks › Today, tick bakery's three shown rows. In an editor, also tick "Fresh task 1 in bakery", which is held back under bakery's "N more".
    3. Choose ⋮ › Squash Done in Today: every finished row goes, and the rows that fill the slots are all open. Open the ⋮ again: Squash Done is greyed out.
    4. Press ⌘Z: all four come back.
    5. Right-click bakery's group line and choose Squash Done: the same four go, and none arrive finished.
    6. Press ⌘Z, then wait five minutes with the panel open (Squash done items is After 5 minutes, the default): the finished rows fade, and only open rows take their slots.
    Result:
- [ ] T93. Squash done items (0.110.1). Run `/debug`.
    1. Open Settings › Tasks: the group reads "Squash Done", its setting "Squash done items", with three choices: After 5 minutes, After 15 minutes and The next day. If you'd never changed it, it reads After 5 minutes; a choice you'd saved stays (or moves to the nearest: 1 or 3 minutes to 5, an hour to 15, end of day to the next day).
    2. In Settings search, type "squash", then "roll off", "automatic", "delay", "clean up" and "clear finished": each finds Squash done items.
    Result:
- [ ] T95. Project info in the project card (0.111.1). Run `/debug`. On Tasks, pick a project that's a site shown on Posts (it has a Preview row), then one that isn't.
    1. The card has no ⓘ. The activity line's sparkline and Preview's ▶ end at the card's right edge, in line with the + below.
    2. The card ends with "› Project info", folded. Click it: Folder, Detected, Opens in (and Project, Whose, Changelog and Tags where they apply) open under it, labels in Faint as on a post's card, each control working as it did in the popover. Click it again: it folds.
    3. Right-click the project's name in the title and choose Project Info: its card's Project info opens. On Clipboard, do the same on a project scope: the panel goes to that project on Tasks, with Project info open.
    Result:
- [ ] T96. No top border docked, and Dock to screen edges (0.112.0). Run `/debug`.
    1. Show the panel docked: no line runs along its top edge, under the menu bar. Drag its top edge down: the border shows along the top again.
    2. Settings › General › Panel has Dock to screen edges, on, above Keep panel in front. In Settings search, type "snap", then "sidebar": each finds it.
    3. With the panel docked, turn it off: the panel stays where it is, now let go. Drag it to an edge and let go: it stays where you dropped it, rounded, without docking.
    4. Hide it and show it: it fades in where you left it. Click the green light: it goes full height where it is (its tooltip reads Full Height).
    5. With Keep panel in front set to When docked, click a window behind the panel: the window covers it, as with Never. Set Always: it stays in front.
    6. Turn Dock to screen edges back on, then hide and show the panel: it's docked again.
    Result:
- [ ] T103. Focus a section or a file (0.113.0). Run `/reset-tests`, then `/debug`.
    1. In `focus-a-block`'s scope, the card shows "Launch", "focus-a-block · notes.md · 2 open tasks" and "Next: Typed by hand", with no box.
    2. Right-click "Before the beta": Focus Section and Focus File lead the menu. Pick Focus Section: Focus Now · Cancel · Focus Next shows under the heading.
    3. Pick Focus Now: the card shows "Before the beta", and its heading gets a `#focus` chip (and `#focus` at the end of its line in TODO.md).
    4. Tick both its tasks: the second tick takes `#focus` off the heading. Press ⌘Z once: both come back.
    5. Under Show › Tests, right-click "Round 2" and pick Focus File, then Focus Next: the file joins the queue, and since 0.115.0 nothing is written to TESTING.md. Pass one test and fail the other: its focus ends, and one ⌘Z brings back the last test and the focus.
    6. Right-click a focused heading: its item reads Remove Focus (Remove Focus from File for a focused file), and picking it takes the tag out.
    Result:
- [ ] T104. A ticked comment task still counts as done (0.113.1). Run `/reset-tests`, then `/debug`.
    1. On Posts, in `post-comment-tasks`, open "Soup" (its title →): the card reads "0 of 3 done".
    2. Tick "find the soup photo": its comment goes from the post, and the card reads "1 of 3 done".
    3. Press ⌘Z: the comment's back, and the card reads "0 of 3 done".
    Result:
- [ ] T106. Questions copied from a terminal offer Q&A (0.113.3). Run `/debug`.
    1. In Terminal, select a Claude Code reply's numbered questions, from its "Questions" line through the last question, and copy it with the panel open.
    2. On Clipboard, the copy's tile shows the Q&A chip. Turn it on: each question shows on the card, with its options as chips.
    3. Copy a plain numbered list that isn't questions (say, three steps from a README): no Q&A chip.
    Result:
- [ ] T107. Copies are squashed (0.114.0). Run `/debug`.
    1. Open Settings › General: a Squash group holds Squash done items and Squash clipboard copies, each with a note. Squash clipboard copies reads The next day. Settings › Tasks has no Squash Done group any more.
    2. In Settings search, type "clipboard history", then "clear finished": each finds its setting under General › Squash.
    3. Set Squash clipboard copies to After 5 minutes. With the panel open, copy three short lines one at a time, then open the first one's tile on Clipboard.
    4. Wait five minutes: the second line goes. The newest copy and the opened tile stay.
    5. Close the opened tile: it goes within a second.
    6. Click the ⋮: Squash Clipboard Copies is where Clear Clipboard History was. Choose it: the list empties, and ⌘V still pastes your last copy.
    7. Press ⌘Z: the copies come back and stay while the panel is open. Set Squash clipboard copies back to The next day.
    Result:
- [ ] T108. Add Task's chip is a menu (0.114.2). Run `/debug`.
    1. In a project with a PLAN.md and a BUGS.md beside its TODO.md (scorekeep, say), click the group's +, then the "TODO.md ▾" chip in the field.
    2. A menu opens from the chip, over the list, with Top of file and the file's sections, then the files. TODO.md is checked, and nothing under the row moves.
    3. Pick PLAN.md: the chip reads PLAN.md, and the cursor is back in the field. Open the menu again: PLAN.md is checked.
    4. Dock the panel at the screen's bottom-right and open a + low in the list: the menu stays on screen.
    5. On Posts, open a post's detail, click Tasks' +, then "Top ▾": the post's sections open as a menu the same way.
    Result:
- [ ] T109. Focus a project or a phase (0.115.0). Run `/reset-tests`, then `/debug`.
    1. On Today, right-click `focus-a-group`'s group line: Focus Project leads the menu. Pick it: the card shows a folder, "focus-a-group", "6 open tasks in 3 files" and "Next: Ship the beta `#p1`". Its group leads Today, and nothing in the folder changes (`git -C ~/projects/test/focus-a-group status` is clean).
    2. Click Next: TODO.md opens at that line. Right-click the card: Go to Project, then Remove Focus.
    3. Quit and relaunch with `/debug`: the project is still the focus. Settings › Advanced › Reset, then look again: it's still the focus.
    4. Right-click the group line: it reads Remove Focus. Pick it: the card goes. Press ⌘Z: it's back.
    5. In `focus-a-group`'s own scope, right-click its name in the title: Focus Project, or Remove Focus, leads that menu too.
    6. In its plan, right-click the "Licensing" phase line: Focus Phase leads the menu. Pick it, then Focus Now. The phase opens beside "Build", which stays open, with a `#focus` chip after its name, and PLAN.md's "## Licensing" heading ends in `#focus`. The card shows "Licensing", "focus-a-group · PLAN.md · 2 open tasks" and "Next: Keys".
    7. Tick both Licensing tasks: the second tick takes `#focus` off the heading. Press ⌘Z once: the task and the tag come back.
    8. Right-click the "notes.md" heading › Focus File: nothing is written to notes.md, and the card shows it. Tick its task: the focus ends. Press ⌘Z once: the task and the focus come back.
    9. On Posts, in `focus-bare-line`, pick Remove Focus on the draft: its `#focus` line goes from the file, as before.
    Result:
- [ ] T110. Tags at file and heading level (0.116.0). Run `/reset-tests`, then `/debug`.
    1. On All tasks, `tag-levels/notes.md`'s two tasks show under `focus-a-group` too, as a tagged line's do: the bare `#focus-a-group #p2` line covers the file. "Urgent" (its own `#p0`) leads "Call the bank" (the file's `#p2`). An inherited priority ranks a task but draws no chip, since the tag isn't on its line.
    2. In `tag-levels`' scope, "Ship the beta" is listed, and under the list, in Faint: "Someday is snoozed · 2 tasks" and "ideas.md is snoozed · 1 task". Click one: its file opens.
    3. `tag-levels/inbox.md` starts with a bare `#todo` line: "Boxed", "TODO: call the plumber" and "TODO fix the gate" are tasks; "Plain bullet" and the prose are not.
    4. Tick "TODO: call the plumber": the line is struck through in the file. Press ⌘Z: the strike goes.
    5. `tag-levels/groceries.md`'s title is `# Groceries #todo` (0.116.1): "Milk", "TODO: eggs" and "#todo call the baker" are tasks, "Groceries" and "Bread" are not, and "Party" (a `##` heading tagged `#todo`) still lists "Cake" and "Candles" under it.
    6. Tick "#todo call the baker": the file reads `#todone call the baker`, with no strike. Press ⌘Z: it's `#todo` again.
    Result:
- [ ] T111. Peek and Skip on the focus card (0.118.0). Run `/reset-tests`, then `/debug`, and open Tasks › `peek-queue`.
    1. The card reads "First up", with ‹ 1 of 4 › on the FOCUS line; ‹ is faint and does nothing.
    2. Click ›: the card shows "Second in line" and "2 of 4", with a dashed edge, no glow and Dim text. Its row in the list is tinted green. Skip · Focus Now sit at the card's foot, Focus Now in green.
    3. Press ⌥→ twice: "4 of 4", and › is faint. Press ⌥←: "3 of 4". Press Esc: back on "First up", the card solid again.
    4. Step to 2 and click Skip: the card returns to "First up". Step through: First up, Third, Fourth, then Second, whose card says "Skipped today" in faint text. Nothing in TODO.md changed.
    5. Step to "Fourth in line" and click Focus Now: it's the front. Step once: "First up" is right behind it. TODO.md is unchanged.
    6. Right-click the card: Skip is first, above the usual menu.
    7. Step to 2, close the panel and open it again: the card is back at the front. Do the same, switching to Today and back.
    8. Step to 3 and tick its box: it's ticked in TODO.md, no "what's next" offer appears, and the card stays at 3 (now the next item). Press ⌘Z.
    9. Tomorrow, Second is back in its usual place.
    Result:
- [ ] T112. A grouped BUGS.md reads as a list (0.118.1). Run `/reset-tests`, then `/debug`, and open Tasks › `bugs-grouped`.
    1. Three open bugs show, one per checkbox, under "Search" and "To fix". No row is named "Search" or "To fix" on its own.
    2. Tick "Search is slow a keystroke": in BUGS.md only its box becomes `[x]`. The Search section stays under ## Open.
    3. Right-click the Search heading › Focus Section: the heading reads `### Search #focus`, where it was, and the card shows Search.
    4. Run `git -C ~/projects/test/bugs-grouped diff`: only those two lines changed. Then run `git -C ~/projects/test/bugs-grouped checkout .`.
    5. In your own copy, look at this repo's BUGS.md on Tasks: its open bugs show one per checkbox, under Search, To diagnose and To fix. Look only; don't tick.
    Result:
- [x] T113. Ticking while a real editor has the file open (0.118.1). Run `/reset-tests`, then `/debug`. Use `~/projects/test/editors/`: obsidian.md in Obsidian (open the `editors` folder as a vault), vscode.md in VS Code, ia-writer.md in iA Writer. Do steps 1–3 once per editor, with the file open in it.
    1. Tick "Tick me while the file is open" in the panel. Does the editor show the tick within a second or two, without asking?
    2. In the editor, type a new line at the end and don't save. Tick "Tick me after typing, before saving" in the panel. What does the editor do: reload and lose your line, keep your line and miss the tick, or ask? Then save in the editor. Is the tick still in the file?
    3. Type another line, save it in the editor, and straight away tick "Tick me just after saving". Are both your line and the tick in the file?
    4. After each editor, run `git -C ~/projects/test/editors diff` and note anything lost.
    Result (per editor, steps 1–3):
- [ ] T114. Agent maps on the Clipboard tab (0.119.0). Run `/debug`, and open the panel on the Clipboard tab.
    1. In any Claude Code session, run `/agent-map`. A tile reads "N sessions in M places", with "Agents" and "from <that session>" under it. It's in All copies, even if a project's scope was in view, and it has no dot.
    2. Open it: each place is a small heading with its path at the right, then its sessions, each with a coloured dot, its short name in bold, "· role", what it works on, and "→ name: what" lines. No chips show.
    3. Click Copy and paste into a note: the text is exactly what `/agent-map` copied, ␣⌘ line included.
    4. (Save and the ★ went in 0.121.0; T116 covers saving a map.)
    Result: Passed (the user, 2026-10-29).
- [ ] T115. A heading's project tag covers its section (0.120.0). Run `/reset-tests`, then `/debug`. Uses `tag-levels/sections.md`, whose "## For the group" heading carries `#focus-a-group`.
    1. Open Tasks › `focus-a-group`: "Write the group's docs" and "Take the screenshots" (under a `###` inside the section) list under Tagged `#focus-a-group`. "Tidy my own notes" doesn't, and "A plain bullet" isn't a task anywhere.
    2. On All tasks, both tasks show in the `focus-a-group` group, and again in `tag-levels`' group.
    3. Open Tasks › `tag-levels`: all three tasks are there, under For the group, Deeper and Mine.
    4. Nothing new is drawn: the heading's chip is the only sign of the tag.
    5. (0.121.1, replaces step 1's grouping.) In `focus-a-group`'s scope, "Write the group's docs" lists under "For the group · tag-levels" and "Take the screenshots" under "Deeper · tag-levels", not under Tagged `#focus-a-group`. A line tagged `#focus-a-group` on its own, elsewhere, still lists under Tagged `#focus-a-group`.
    Result:
- [ ] T116. Save as Reference from All copies (0.121.0). Run `/debug`, and open the panel on the Clipboard tab's All copies. This writes `REFERENCE.md` at the top of a granted folder: delete it afterwards if you don't want it.
    1. Run `/agent-map` in any session, and open its tile. The buttons are Save as Reference and Copy; there's no ★ or Save.
    2. Click Save as Reference. The title reads "Agent map". With one folder granted, the path under it is that folder's `REFERENCE.md` (for example `~/projects/REFERENCE.md`). With several, "Choose a folder" offers them: pick one.
    3. If the file isn't there, it asks "~/projects has no REFERENCE.md. Create it, with this item?" Click Create REFERENCE.md. A Saved card leads All copies, with "Agent map" over "N sessions in M places".
    4. Run `/agent-map` again and save the new copy. The file still has one Agent map section, in the same place, holding the new map. Sections around it are untouched.
    5. Copy something else, open it, and Save as Reference. With several folders, it no longer asks which: it goes to the one you picked. The new item is added at the end.
    6. Open Settings › Clipboard. Under References, All copies save to shows that file (with several folders, a menu, Ask among them). Change it, and the next save from All copies goes there.
    7. Click an item on the Saved card: it reads Copied, and pasting gives its text.
    Result:
- [ ] T117. Questions wrapped by the terminal (0.118.2, 0.121.2). Run `/reset-tests`, then `/debug`, and test on your own copy.
    1. Copy all of `~/projects/test/clipboard/wrapped-questions.txt`, open its tile and turn Q&A on.
    2. Check 18 ends "…and there are 15 today." and has A · B, with A picked.
    3. Check 19 ends "(Yes or no.)" and 20 ends "…and is slow.", each in one piece.
    4. Check "Still open:" is the only heading between the questions.
    5. In a Claude Code session in the terminal, narrow the window until a numbered question wraps, copy the reply, and check its tile reads each question whole.
    Result:
- [ ] T118. Activity bars follow a project's age (0.122.0). Run `/debug`, and open All projects on the Tasks tab.
    1. A project you've worked on for months shows eight weekly bars; one older than 4 months (or a clone of someone else's repo) shows eight fortnightly bars. Hover over the bars: "Activity, last 8 weeks" or "last 16 weeks".
    2. Make a new folder with a file in it, in a granted folder, and `git init` it with one commit. On All projects its bars read "Activity, last 8 days", with seven empty slots and one bar at the right end, in a brighter green than the rest.
    3. A quiet slot shows as a faint stub, not a gap, on the board and on the health card.
    4. Open that new project and look at its health card's "Active today" row: the bars have "8 days" under them in small faint text. Check whether the row sits taller than the rows beside it, and say if it looks wrong.
    5. Compare two busy projects on the board: each one's bars use its own scale, so a quiet project's best week reaches full height too.
    6. Delete the new folder afterwards.
    Result:
- [ ] T119. The panel at a larger system text size (0.122.1). Run `/debug`, and test on your own copy.
    1. System Settings › Accessibility › Display › Text size: make it larger, then quit and reopen Space Command. (macOS may not pass its text size to apps outside its list; say what you see.)
    2. Open the panel: its rows, chips and meta lines are larger, in the same steps as before.
    3. On Tasks, click + on a group: the new-task field and its project chip are larger too, and the text isn't cut off.
    4. Check the focus card's ‹ › and the priority chips on a row's menu: they line up with the larger text.
    5. On Posts, open a site's new-post row: the field and section chip fit the text.
    6. Note whether the panel should be wider at this size.
    7. With the same larger text size, open Settings: check that the panel and Settings have grown by the same amount. Put the text size back.
    Result:
- [ ] T120. All projects in the Tasks tab's click cycle (0.122.2). Run `/debug`, and open the panel on Tasks, Today.
    1. Click the Tasks tab (already open) four times: the title reads "Today · Tasks", "Today · Ideas", then "All projects" with the board.
    2. Click it once more: back to "Today", showing All.
    3. Pick a project from the scope menu, then click the tab four times: it reaches All projects, and the next click goes back to that project, showing All.
    4. Pick All projects from the scope menu, then click the tab: it goes to Today.
    5. Pick Show › Plan, then click the tab: it goes to All first, as before.
    6. Reach All projects by clicking, then switch to Posts and back to Tasks, and click the tab: it goes to Today, not the scope from before.
    Result:
- [ ] T121. Tab places (0.123.0). Run `/debug`, and open the panel on Tasks, Today.
    1. Click the Tasks tab (already open): the title steps Today, All tasks, All projects, then back to Today. Hover over the tab: its tooltip names the next place ("Next: All tasks").
    2. Pick a project from the title's menu, then click the tab: Today, All tasks, All projects, then that project, then Today again.
    3. Open Posts, then click its tab: All sites, then each site in the menu's order, then All sites. With only one site, a click steps between All sites and it.
    4. Open Clipboard, then click its tab: All copies, then each project, then All copies.
    5. From another tab, a click on a tab only switches to it.
    Result:
- [ ] T122. The Show bar and search (0.123.0). Run `/debug`.
    1. Under the header on every tab there's one bar: a magnifier, a thin line, then the choices. It's as tall as the tab buttons.
    2. On Tasks: All, Tasks and Ideas with their names, then Plan, Tests and Bugs as icons. Click Plan: it's named, the title reads "… · Plan", and the list shows PLAN.md's items. One with no such file in view is greyed out.
    3. On All projects, the bar has the magnifier only.
    4. On Posts: All, Drafts and Published. Each one filters the list, and the title follows.
    5. Click the magnifier: the search field opens over the choices with the keyboard in it, and ends with a ⓧ. Type, then click the ⓧ: the search clears and the choices come back. Do it again with ⌘F and Esc.
    6. Switch tabs and back: each tab keeps its own choice.
    Result:
- [ ] T123. Clipboard's Show choices (0.123.0). Run `/debug`, and open Clipboard.
    1. Copy a sentence, a link (https://example.com) and a list of numbered questions.
    2. Q&A lists only the questions; Links only the link (a copied file path counts too); All lists all three.
    3. Search for a word from the sentence: only that copy shows. Search for nothing that matches: "No copies match."
    4. Click Saved: your REFERENCE.md items list here, and the Saved card above the copies is gone. With none, it says how to save one. Search filters them too.
    5. Click a saved item: it reads Copied.
    Result:
- [ ] T124. The title's menu without Show (0.123.1). Run `/debug`.
    1. On Tasks, click the title: Today, All tasks and All projects, a line, then your projects, with Quiet (N) last when Quiet Mode is on. There's no Show.
    2. On Posts and on Clipboard, click the title: All sites (or All copies), a line, then the sites (or projects).
    3. In light and in dark mode, look at the bar's selected choice on Tasks (pick Plan) and on Posts (pick Drafts): its icon is drawn, not blank. Say if it's blank in either.
    Result: 3 resolved (the coder, 2026-10-27, 0.124.4): the blank icon was a snapshot fault, fixed there; the real panel was always right. Steps 1 and 2 still to run.
- [ ] T125. Hiding the filter bar (0.124.0). Run `/debug`, and open the panel on Tasks.
    1. The filter bar shows under the header, with a small faint ⓧ at its right end. Click the ⓧ: the bar goes, and the list moves up.
    2. Pick Ideas from the bar first, then hide it: the title still reads "Today · Ideas". Clicking the Tasks tab still steps through Today, All tasks and All projects.
    3. Press ⌘F: the bar comes back. Press ⌘F again: search opens in it. Press ⌘F a third time: the bar hides.
    4. Show the bar and open search, then press Esc: search closes and the bar stays. Press Esc again: the bar hides.
    5. Quit and reopen with the bar hidden: it's still hidden. Settings › Advanced › Reset: it's back.
    Result:
- [ ] T126. Live on Posts (0.124.0). Run `/debug`, and open Posts. You need a site with a draft that's built into `public/` (run `hugo -D` in it), and one that isn't.
    1. The filter bar reads All, Drafts, Live, Published. Live's icon is a half-filled ring, like a live draft's row.
    2. Click Live: only the built drafts list, under "Live", and the title reads "All sites · Live".
    3. Click Drafts: only the unbuilt drafts list. A built draft isn't here.
    4. Click All: both kinds of draft, and the published posts.
    Result:
- [ ] T127. Site details fold out, and site settings move to Settings (0.125.0). Run `/debug`, and open Posts on one site's own view (pick it from the title's menu).
    1. The site's card header has ▶ and + only, with no ⓘ.
    2. Under the header, one line reads like "› bruce-loves-to-cook.ca · 5 drafts · 2021–2026". Click it: it opens, and the chevron turns down.
    3. Open, it lists Folder (with Show in Finder under it), Config, Content, and Live, with no explanation lines. Click the config file's name: it opens in your editor. Click Live's link: the site opens in your browser.
    4. Click Site settings…: Settings opens on Hugo Sites, scrolled to that site's group.
    5. The group has New posts, Recent, and Draft note. On not-a-chef, New posts' line under it is short, like "Single files everywhere", not a list of every section.
    6. Change New posts to Folders, then make a new post on that site: it's a folder. Set it back.
    7. Click the line again: the details fold back to one line.
    Result:
- [ ] T128. A long focus stops at half the panel (0.125.1). Run `/reset-tests`, then `/debug`, and open Tasks on `long-focus`.
    1. Folded, the card shows two lines ending in "…".
    2. Click the card: it opens, and stops at about half the panel's height. The text fades at its foot. The border, the box, and the source line under the text all show.
    3. Scroll over the card: its text scrolls, not the list under it. At the end, the fade goes.
    4. Click the card again, or press Esc: it folds back to two lines.
    5. Make the panel shorter (drag its bottom edge, or use a smaller screen): the opened card still stops at about half.
    Result:
- [ ] T129. Copy from anything you can focus (0.126.0). Run `/reset-tests`, then `/debug`, and open Tasks on `focus-heading`. Open the Clipboard tab after each copy to check it.
    1. Right-click "Ship the heading test". Copy is in its own group, after Open, Open With and Show in Finder. Pick it: the Clipboard tab shows a copy filed under focus-heading that reads "Ship the heading test", with no box or tags.
    2. Right-click the Goals heading and pick Copy: "Goals", then "- Ship the heading test" and "- Then the next goal". Paste it somewhere: the first line, ␣⌘ Copy, isn't there.
    3. Right-click the project's name and pick Copy: its name, then its open items as a list.
    4. Right-click the focus card and pick Copy: the focus's text.
    5. In a plan with phases, right-click a phase line: Copy sits between Focus Phase and Squash Done. It copies the phase's name and its open items.
    6. On Posts, right-click a draft and pick Copy: its title, then its file's path. Right-click a published post: its title, then its live address.
    7. Check each menu's order: the focus items first, then Open, then Copy, then the rest.
    Result:
- [ ] T130. Today and Projects as tabs, and the project picker (0.127.0). Run `/debug`.
    1. The tabs read Today (a sun), Projects (a folder), Tasks, Posts, Clipboard. ⌘1 to ⌘5 open them in that order. After updating, the panel opens where you were: Today if you were on Tasks' Today, Projects if you were on All projects.
    2. On Today, the title reads All. It lists your focus, `#p0` and `#p1`, and what's new, as Tasks' Today did.
    3. Click the title: a picker opens under it, with a field to type in. It lists All (⌥⌘1), then each folder's projects with their kind (repo, site, vault, folder). Nested projects are indented under their parent.
    4. Type part of a project's name: the list narrows to matches. Press ↓, then Return: that project is picked, and the picker closes. Esc closes it without picking.
    5. With the project picked, open each tab. Today lists only its tasks. Projects shows its page (health, plan, what's new). Tasks lists its tasks under its focus card. Posts shows its site's posts, or "No posts in <name>." for a repo. Clipboard shows its copies.
    6. Open the picker again: Recent lists the projects you've picked, newest first, and they aren't repeated in their folder.
    7. Turn on Quiet Mode: each folder's quiet projects fold into "Quiet (N)" at its foot. Click it to show them.
    8. Press ⌥⌘1: All is picked. On Projects, the board shows every project. Click a row: its page opens, and the title names it.
    9. On Tasks, click the Tasks tab again: the filter bar steps to Tasks, then Ideas, then Plan, Tests and Bugs where they're there, then back to All. On Posts it steps through Drafts, Live, Published and All. On Today and Projects it does nothing.
    10. Right-click the title with a project picked: the project's menu (Open, Project Info) opens.
    11. Settings › Advanced › Reset: the panel opens on Today with All picked.
    Result:
- [ ] T131. Projects' filter bar, All titles, and search alone (0.128.0). Run `/debug`, and press ⌥⌘1 so All is picked.
    1. Open each tab: the title reads All today, All projects, All tasks, All sites, All copies. Click it: the picker's first line reads the same.
    2. On Projects, the filter bar has All (named), then Active, Needs a look, and Quiet as icons. Hover each for its name.
    3. Click Active: only projects active within your stale threshold show, and the title reads "All projects · Active". Quiet shows the rest. Needs a look shows only projects with a flag on their health.
    4. Click the Projects tab again: the bar steps to the next choice, then back to All.
    5. On Today, the bar is a search field reading "Search today", not a lone magnifier. Click it and type: Today narrows. Press Esc: the text clears. Click its ⓧ: the bar hides, and ⌘F brings it back.
    6. Pick a project and open Projects: its page has the same search field, reading "Search projects and folders", and no choices.
    Result:
- [ ] T132. A site that isn't a project files its copies under its parent (0.128.0). You need a Hugo site inside a project folder that isn't a project itself (a `site/` folder in a repo, say).
    1. Copy text that starts with the line "␣⌘ Copy · in <the site's name>".
    2. On Clipboard, pick the project the site sits in: the copy is there.
    3. Open one of the site's posts on Posts, then copy any text: it's filed under the same project.
    Result:
- [ ] T133. Live drafts get their own heading (0.128.1). Run `/debug`, and open Posts with All picked.
    1. On a site with live drafts (not-a-chef), "Live drafts" comes first, with half-filled rings. "Drafts" follows, with empty rings, then Published, or the years in the site's own view.
    2. A site with no live drafts has no "Live drafts" heading, and one with only live drafts has no "Drafts" heading.
    3. Press + on a site: the new-post row opens under "Drafts".
    4. Pick Live in the filter bar: only "Live drafts" shows. Pick Drafts: only "Drafts" shows.
    Result:
- [ ] T134. Today's home (0.129.0). Run `/debug`, open Today, and press ⌥⌘1.
    1. Under the focus card, a line with a page icon names the draft you changed last, with its age. Click it: Posts opens on that post's detail.
    2. Under it, a line with a clipboard icon shows your latest copy. Click it: Clipboard opens with that copy open.
    3. Pick a project with a site (w42, say): the draft line shows that site's draft, or goes when it has none. The copy line shows that project's latest copy, or goes. The focus card shows the project's focus, or asks for one. The `#p0` card lists only its `#p0s`.
    4. Settings › Tasks starts with a Today group: Draft in progress and Latest copy. Turn each off: its line goes from Today. Settings › Clipboard no longer has Latest copy.
    5. Turn on Quiet Mode: both lines go.
    Result:
- [ ] T135. The squash notice (0.130.0). Run `/debug`. Set Settings › Tasks › Clear finished items to 5 minutes for steps 1–3.
    1. Tick two tasks on Tasks, then wait five minutes with the panel open. When they roll off, a line above the list reads "Squashed 2 done tasks", with Undo and ✕, and a small ring that empties over a minute. After the minute, the line goes.
    2. Tick a task, then hide the panel for more than five minutes. Open it: the notice shows, with its ring full, and starts its minute now.
    3. While a notice shows, hover over it: the ring stops. Move away: it runs on.
    4. Right-click a section with finished rows and pick Squash Done: "Squashed N done tasks". Click Undo: the rows come back and the line goes.
    5. Squash Done again, then press ⌘Z: the same. Squash twice within the minute: the count adds up, and the ring starts full again.
    6. On Clipboard, ⋮ › Squash Clipboard Copies: "Squashed N copies". Press ⌘Z: they come back.
    7. Set Settings › General's squash for copies short, and wait: "Squashed N old copies" shows on Clipboard. Undo brings them back.
    8. Squash Done on Tasks, then open Posts and come back within the minute: the notice is still there. Click ✕: it goes, and the rows stay squashed.
    9. With Reduce Motion on (or Show fewer animations), the line fades in rather than sliding.
    Result:
- [ ] T136. ⌘Z undoes in order, squashes included (0.130.1). Run `/debug`, and open Tasks on a project with finished rows.
    1. Right-click a section and pick Squash Done: the notice reads "Squashed N done tasks".
    2. Tick an open task.
    3. Press ⌘Z: the tick comes undone, and the squashed rows stay away. The notice is still there.
    4. Press ⌘Z again: the squashed rows come back, and the notice goes.
    5. Squash Done again, then tick a task, then click the notice's Undo: the squashed rows come back, and the tick stays.
    6. On Clipboard, Squash Clipboard Copies, then remove one copy from its right-click menu. Press ⌘Z: that copy comes back first. Press ⌘Z again: the squashed copies come back, and the notice goes.
    Result:
- [ ] T137. Reopen where you left it (0.131.0). Run `/debug`, and turn on Settings › General › Panel › Reopen where you left it.
    1. Show the panel, docked. Run `/debug` again: the panel comes back shown, docked on the same side, at the same width.
    2. Hide the panel. Run `/debug`: it stays hidden. Click the mark: it shows as usual.
    3. Click the green light to float the panel, and drag it somewhere. Run `/debug`: it comes back floating, where you left it.
    4. With the panel floating on a second display, unplug that display, then run `/debug`: it opens floating on the screen that's there.
    5. Check that it comes back without stealing your typing in another app more than a click on the mark would.
    6. Settings › Advanced › Reset panel state, then run `/debug`: it starts hidden and docked, as it does with the setting off.
    7. Turn the setting off and run `/debug`: launch is as before (hidden, docked).
    Result:
- [ ] T138. Clipboard's squash notice survives a hide (0.131.1). Run `/debug`, and open Clipboard with a few copies.
    1. ⋮ › Squash Clipboard Copies: the notice reads "Squashed N copies".
    2. Within the minute, hide the panel, then show it again: the notice is still there.
    3. Click Undo: the copies come back, and the notice goes.
    4. Squash Clipboard Copies again, hide the panel, wait more than a minute, then show it: the notice has gone, and the copies stay squashed.
    Result:
- [x] T139. A post's Open button reads Edit (0.131.2). Run `/debug`, and open Posts on a site with a draft and a published post.
    1. Click the draft: its buttons read Focus · Edit · Preview · Publish. Click Edit: the post opens in your editor.
    2. Click the published post: Edit · Preview, then View on Site once its page is built.
    3. Open the draft's detail (its title's →): the foot reads Focus · Edit · Publish. Click Edit: the post opens.
    4. Right-click the draft's row, and the detail's header title: both menus still say Open, beside Open With and Show in Finder.
    5. Double-click a post's row: it still opens in your editor.
    Result: Passed (the user, 2026-10-28: "Looks good").
- [x] T140. Show the filter bar by default (0.132.0). Run `/debug`.
    1. Settings › General › Panel: "Show the filter bar by default" is on, with ⌘F beside its switch and "⌘F shows it, ⌘F again searches." under it.
    2. Hide the bar with its ⓧ, quit, and run `/debug` again: the panel starts with the bar shown.
    3. Turn the setting off, quit, and run `/debug`: the bar starts hidden. Press ⌘F: it shows, and stays until you quit, with the setting still off.
    4. Turn the setting on, then ⋮ › Settings… › Advanced › Reset panel state: the bar shows.
    Result: Passed (the user, 2026-10-28: "confirmed").
- [ ] T141. A post's buttons and labels (0.133.0). Run `/debug`, and open Posts on a site with a draft and a published post.
    1. Click the draft: its buttons read Focus · Edit · Preview · Publish, with Publish in Sage, and no ⓘ. Open its detail (its title's →): the foot reads Focus · Edit · Publish, drawn the same way.
    2. Click a published post whose page is built: Edit · Preview · View on site, with View on site in Sage. One not built: Edit · Preview, neither in Sage.
    3. Right-click a post's row, and the detail's header title: both menus read Edit (not Open), then Preview, View on site when built, Open With and Show in Finder.
    4. Settings › General › Squash reads "Squash clipboard copies". On Clipboard, the ⋮ menu reads "Squash Clipboard Copies" in the same place as before.
    Result:
- [ ] T142. Posts lists every project's writing, and the picker's groups (0.133.0). Run `/reset-tests`, then `/debug`, and follow the `writing-vault/` and `writing-repo/` line in `~/projects/test/README.md`. Then:
    1. Open the title's picker. Where a folder's group is led by a project (w42, say), there's no heading above it, and the projects inside it are indented, reading their path inside it ("cdn", "themes/fugu"). A folder that isn't a project (not-a-chef's) keeps its heading.
    2. Type part of an indented project's name: the result shows its full name.
    3. On Posts, step through the filter bar by clicking the Posts tab again: All, Docs, Drafts, Live, Published, then All.
    4. Pick a repo with no README and no docs/, and no site inside: "No posts in <name>."
    Result:
- [ ] T143. All posts, and a note as Today's draft in progress (0.133.1). Run `/reset-tests`, then `/debug`.
    1. On Posts, pick All: the title reads "All posts". Open a post's detail: ‹'s tooltip reads "Back to All posts".
    2. Add a line to `~/projects/test/writing-vault/Chapter 4.md` and save. On Today, with All picked, the "Draft in progress" line names "Chapter 4 · Starters". Click it: the note opens in your editor.
    3. Save a site's draft after that: Today's line names the post, and a click opens its detail on Posts.
    4. Pick writing-vault on Today: the line names its draft; pick a project with no drafts: the line goes.
    Result:
- [x] T144. Snapshot and test runs never take focus (0.133.2). Keep typing in another app throughout.
    1. Run `tools/screenshots.sh --no-build` (a few minutes): your typing never stops landing, and no Space Command window or Dock icon comes forward.
    2. Run `/debug-test`: the welcome comes up behind the app you're typing in, and the keyboard stays there. Click the welcome: it comes forward and works as before.
    Result:
- [x] T145. Squash in Today takes done tasks and old copies together (0.134.0).
    1. Tick two tasks on Today, and copy three bits of text, opening none.
    2. ⋮ on Today reads "Squash in Today", just under Hide Panel. Pick it: the ticked rows go, Clipboard keeps only the newest copy, and one notice reads "Squashed 2 done tasks and 2 old copies".
    3. Undo on the notice: the rows and both copies come back. Squash again, then ⌘Z on Today: both come back again.
    4. Pick a project on Today: the item reads "Squash in <project>", and squashes only that project's done tasks and copies.
    5. With nothing done and only one copy, the item is greyed out.
    Result:
- [x] T146. Focus the failed tests (0.135.0). Run `/reset-tests` first, then pick `failed-tests` on Tasks.
    1. The card shows "Round 3" as the focus. Click T19's box twice, so it fails: the card offers "3 failed tests · T12, T15, T19" with Not Now, Make It the Focus (for T20) and "Focus the 3 Failed Tests" in Sage.
    2. Pick Focus the 3 Failed Tests: the card reads "3 failed tests", "failed-tests · TESTING.md · T12, T15, T19", and Next: T12. TESTING.md has no new `#focus`.
    3. Pass T12 (one click): the card lists T15, T19. Run New Round: the focus stays.
    4. Pass T15 and T19: the focus ends, and the card offers what's next, with no failed-tests choice.
    5. `git -C ~/projects/test/failed-tests checkout .`, then pick Tests in the filter bar: under "Round 3", "Focus the 2 failed tests · T12, T15". Click it: the card shows them. ⌘Z takes it back.
    Result:
- [x] T147. Today's filter bar (0.136.0). Run `/reset-tests` first, and pick `today-filters` in Today's title.
    1. The bar shows search, then All, Top (flag), Drafts (ring), New (sparkle) and Stale (hourglass) with a count beside it. Only the choice that's on is named. Click Today's tab again: it steps to the next choice, and back to All after Stale.
    2. Top: "Ship the release notes `#p1`", with its age at the right. The focus card, if any, still leads.
    3. New: empty ("Nothing new or changed since this morning."). Add a line `- [ ] Fresh one` to today-filters/TODO.md: New lists it with the time.
    4. Stale: "Stale · over 30 days" with Snooze All and Squash Stale, listing the sandbox notes, the Spotlight importer and the release notes, ages in Amber; "Snoozed long" with the glossary; "Failed tests" with T1 and Focus.
    5. Squash Stale on Stale: the rows go, "Squashed 3 stale tasks" with Undo. Undo: they come back. Snooze All: each line gets `#snooze` in TODO.md; ⌘Z takes it all back in one.
    6. Focus on Failed tests: the card shows "1 failed test · T1".
    7. Drafts: every open draft you have, the one edited last first; a click opens it.
    Result:
- [x] T148. Settings' wording and new places (0.136.1–0.136.3). #p0
    1. Settings › General has Launch at login, Panel (5 settings) and Projects: Quiet, Suggest folders that look like projects, Stale after. Quiet's note lists what it hides.
    2. Settings › Tasks › Today ends with Squash done tasks. Settings › Clipboard › Copies ends with Squash clipboard copies. Settings › Advanced has Docs may be out of date under Honour .gitignore.
    3. The last pane reads Licence and Updates, with Check for updates automatically, the version and Check Now under the licence.
    4. Search Settings for "quiet mode", "squash", "rebuild" and "hotkey": each finds its setting in its new place or name.
    5. The ␣⌘ mark's menu and the ⋮ read Quiet, with a check while it's on.
    6. Advanced: Read Again reads every folder; Reset… asks "Reset the panel?".
    Result:
- [x] T149. Settings › Integrations (0.137.0). #p0
    1. Settings' sidebar has Integrations (a puzzle piece) after Open In.
    2. It lists Space Command for Obsidian, saying where it's on (or "Not installed"), with Get Plugin…. Advanced no longer has that row.
    3. Request an Integration… opens a new mail to support@space-command.ca, subject "Integration request", with the version at the foot of the body. Don't send it.
    4. Search Settings for "plugin", "extension" and "integration": each finds the Obsidian row on Integrations.
    Result:
- [x] T150. Space Command for VS Code in Settings › Integrations (0.138.0). #p0
    1. Settings › Integrations has "Space Command for VS Code" under the Obsidian row, with Get Extension….
    2. With the extension in none of VS Code, Cursor or VSCodium, its note reads "Not installed". Install the 0.2.0 zip in VS Code, reopen Settings: "In VS Code".
    3. Install an older build (or rename its folder in ~/.vscode/extensions to …-0.1.0): the note adds "· an update is available".
    4. Get Extension… opens space-command.ca/help/vscode/ in your browser.
    5. Search Settings for "vscode" and "cursor": each finds the row.
    Result:
- [x] T151. Previews don't keep the app busy (0.138.2). #p0
    1. Start two sites' previews (▶), and leave the panel open on Posts with both pulsing dots showing.
    2. In Activity Monitor, Space Command sits near 0–5% CPU, not 40–50%. The dots still pulse.
    3. Run /debug, which restarts the app: in Activity Monitor (or `ps -ax | grep "hugo server"`), the previews it started are gone, none left behind.
    Result:
- [x] T152. Post rows without paths, and the bar on a tab click (0.138.3). #p0
    1. On Posts, open one site's list and click a post: its row has no file path. Its detail (the → or a double-click) still shows it.
    2. Hide the filter bar (⌘F until it goes, or its ⓧ) on Tasks, with All picked. Click the Tasks tab again: it steps to Tasks and the bar comes back.
    3. Hide the bar again, then keep clicking the tab: it steps through the choices with the bar hidden, until it comes round to All. One more click shows it.
    4. Settings › Integrations: with VS Code's extension older than 0.10.0, its note adds "· an update is available".
    Result:
- [x] T153. Today's draft line squashes (0.139.0). #p0
    1. Edit a draft post or note so it shows as Today's "Draft in progress" line, with Settings › General › Squash › Squash clipboard copies on After 5 minutes.
    2. Leave Today open: about 5 minutes after the edit, the line goes on its own. The draft is still on Posts and in Today's Drafts.
    3. Edit the draft again: the line comes back.
    4. With no done tasks and no old copies, ⋮ › Squash in Today isn't greyed out. Pick it: the line goes, and the notice reads "Squashed a draft".
    5. Undo on the notice brings the line back. Squash again, then ⌘Z: it comes back again.
    6. Tick a task, copy two things, then Squash in Today: the notice reads "Squashed 1 done task, 1 old copy, and a draft".
    7. Quit and relaunch (/debug): a squashed draft stays off Today until it's edited. The draft's file is unchanged (`git status`).
    Result:
- [x] T154. Preview opens its own site beside another server on :1313 (0.139.1). #p0
    1. In Terminal, start a different Hugo site on every address: `hugo server --bind 0.0.0.0` in its folder. Leave it running.
    2. In Space Command, press ▶ on another site's Preview.
    3. Open the preview: the page is the site you pressed ▶ on, not the one from Terminal. Its address starts with 127.0.0.1, not localhost.
    4. Stop both servers (■ in the app, Ctrl+C in Terminal).
    Result: Passed (the user, 2026-10-29).
- [ ] T155. Space Command stays responsive while VS Code updates (bug, 0.139.1). `#p4`
    1. In VS Code, wait for an update to be ready (Code › Restart to Update), with Space Command running.
    2. Restart VS Code to install the update.
    3. While it installs and macOS verifies it, open the panel, switch tabs and scroll: no beachball.
    4. Once VS Code is back, open a task in it from the panel: it opens at its line.
    Result:
- [ ] T156. Triage lists, from a file and from a copy (0.140.0). Uses `triage/` in the playtest folder. #p0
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
    Result:
- [ ] T157. Focus, simpler: the slim card, its detail and Tick All (0.140.0). Uses `focus-simpler/`. #p0
    1. In `focus-simpler`'s scope, the card reads "Search at scale", its prose under it in two lines, with a Stack box on the left. No folder icon, count line or ▶.
    2. Click the card: the header reads "focus-simpler · Focus". Below it: the card in full, "PLAN.md · 1 of 4 done" with a bar, the section's tasks, and Remove Focus.
    3. Click "PLAN.md · 1 of 4 done": Project, File (with Show in Finder), Tasks and Since show.
    4. Click the title: PLAN.md opens at the heading.
    5. Click the Stack box: "Tick 3 open tasks and end the focus?" with Cancel · Tick All. Cancel, then click it again and Tick All.
    6. All three are ticked, the heading's `#focus` is gone, the detail goes back, and the card offers what's next.
    7. One ⌘Z puts the ticks and the tag back.
    8. Focus a single task elsewhere and click its card: the same detail, its section around it, its own line outlined.
    9. In the detail, click the header's title: it goes back. Esc does too.
    Result:
- [ ] T158. A whole file to triage, an unnumbered plan, and filing a copy (0.141.0). Uses `triage-file/`. #p0
    1. In `triage-file`'s scope, `requests.md`'s "A pause button", "Laps" and "Themes" each have Plan · Later · Drop. The note under the first and the prose don't.
    2. Plan "A pause button": PLAN.md gains "## Requests" after Release, before Future, with no "Phase 1 ·". The line ends "→ Requests".
    3. Plan "Laps": it joins "## Requests".
    4. ⋮ › Squash Done: the notice reads "Squashed 2 sorted lines".
    5. Open `copy-unfiled.txt`, select all and copy. Open its tile: the foot reads "Not filed under a project yet, for Plan and Later:" with File Under….
    6. File Under… › triage-file, then Plan item 1: PLAN.md gains "## Unfiled requests".
    7. Remove another copy (its trash), then ⌘Z: the copy comes back. ⌘Z again: the Plan is taken back.
    8. Pick Plan on item 1 again, then ⌘Z with no copy removed since: the Plan is taken back, and no old copy comes back.
    9. Run `git -C ~/projects/test/triage-file checkout .` to start over.
    Result:
- [ ] T159. Focus the `#p0s`, from Today's p0 card and the menu bar mark (0.142.0). Uses `focus-p0s/`. #p0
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
    Result:
- [ ] T167. The `#p0s` focus ends when lowered or snoozed, and leaves out tests (0.144.1). Uses `focus-p0s/`. #p0
    1. Kiosk's TESTING.md has "T1. The card reader recovers… `#p0`": the P0 card doesn't list it. Focus the `#p0s` from the P0 card: the focus card reads "2 `#p0` tasks".
    2. Tick both `#p0s` in their files, leaving the test line open: the P0 card goes and the menu bar dot hides. Run the checkouts in step 6, then go on.
    3. Focus the `#p0s` again. Right-click ledger's `#p0` › Priority › P1: the card reads "1 `#p0` task".
    4. Right-click kiosk's `#p0` › Snooze: the focus ends and the card offers what's next, as on a tick. ⌘Z: the `#p0` and the focus are back.
    5. Again with Priority › None on it: the same.
    6. Run `git -C ~/projects/test/focus-p0s/kiosk checkout .` and the same for `ledger`.
    Result:
- [x] T168. The welcome only opens with no folders, and closes on every step (0.144.3). #p0
    1. /debug a few times on your real folders: the welcome never opens; the panel shows your projects.
    2. /debug-test: the welcome opens. On each of its four steps, a ✕ sits at the top right, Dim, named Close on hover.
    3. On the first step, click ✕: the welcome closes and nothing is granted. Right-click the menu bar mark: no folders in Settings › Folders.
    4. /debug-test again. Press Esc: it closes. Again, then ⌘W: it closes.
    5. /debug-test again. Choose a folder, Continue, flip a switch, Continue, then ✕ on the count step: it closes, keeping the folder and the switch as set.
    Result: Passed (the user, 2026-10-29, on 0.144.4).
- [ ] T169. Controls name themselves on hover (0.144.5). #p0
    1. Open a post's detail, then hover the ‹ beside the title: "Back to <where it came from>" shows after the usual delay. The same from a focus's detail.
    2. Hover the title: "Pick a project". Hover a task's box: "Complete (Space)"; a done one: "Reopen (Space)".
    3. Put a task in focus with another already queued, so Focus Now · Cancel · Focus Next shows: Focus Now and Focus Next each say where it goes in the queue.
    4. In the welcome (/debug-test), hover Continue and Back on each step: each says where it goes.
    Result:
- [ ] T170. A file being edited rises in its project and on Today (bug, 0.144.6). #p0
    1. In a project with several task files, none of them with priorities, have a session (or you) add checkbox lines to a file whose name sorts last, such as `review.md`, a few minutes apart.
    2. Open the project's scope on Tasks: its section is among the first after the focus and the Plan, not at the bottom.
    3. On Today, the project's group lists that file's lines ahead of quieter files.
    4. Hover the list while the file changes again: nothing moves under the pointer; the order catches up once the pointer leaves or the panel next shows.
    Result:
- [ ] T172. Squash a finished phase (0.145.0). Uses `squash-phase/`. #p0
    1. In `squash-phase`'s scope on Tasks, open Phase 2 · Build and tick "Tidy the last screen": the phase's count reads "Squash…" in Sage.
    2. Click Squash…: a card opens under the phase line, "Squash Phase 2 · Build into one line", with "Done (squashed): Make the first pass; Wire up the second pass; Check it against the sketch; Tidy the last screen" to edit, "Replaces 4 done lines in PLAN.md. The heading and its text stay." and Cancel · Squash. Nothing is written yet.
    3. Esc: the card closes and `git -C ~/projects/test/squash-phase diff` is empty. Open it again, edit the line, then press Return: PLAN.md has one ticked line with your text where "Make the first pass" was; "Built in small steps." and the heading stay. "Squashed Phase 2 · Build into one line" shows with Undo.
    4. The notice's Undo: the four lines are back. Squash again, then ⌘Z: the same, and the notice goes.
    5. Open "✓ 1 phase done", right-click Phase 1 · Sketch › Squash Phase…: the line starts "Done (squashed): the first sketches; a name; Rough out the panel; Pick the colours". Squash: "Try it on paper" and its note go with their parent. Right-click it again: no Squash Phase… (one done line left).
    6. Phase 3 · Ship, with open tasks, has no Squash… and no Squash Phase….
    Result:
- [ ] T173. Every in-place write uses the edit card (0.145.0). Uses `edit-card/`, `edit-card-no-todo/` and `hugo-site/`. #p0
    1. In `edit-card`'s scope, click the group's +: a card reads "New task in TODO.md › Top of file ▾", the field has the keyboard, and the faint line says where it goes. Click the destination: the sections and Top of file. Pick Errands: the faint line follows.
    2. Type a long task: the field wraps and grows. Return: it's written under Errands and the card closes. +, type, ⌘Return: written, and the card stays for the next. Esc closes it.
    3. In `edit-card-no-todo`'s scope, + then type and Return: the faint line asks "edit-card-no-todo has no TODO.md. Create it, with this task?" and the verb reads Create TODO.md. Cancel goes back to the text.
    4. In `hugo-site`'s scope on Posts, + on Drafts: "New post in hugo-site › posts ▾", "Makes content/posts/….md as a draft, with hugo new." Type an existing post's title: the field rings Amber, the line says it's already there, and Return does nothing.
    5. On a post's detail, + on its tasks: "New task in <post> › Top of the post ▾", then Add Task.
    6. On Clipboard in `edit-card`'s scope, copy a line, then Add as Item: "New task in … › TODO.md ▾", Task | Idea on the foot's left; pick Idea and the verb reads Add Idea. Save as Reference: "Save in edit-card › REFERENCE.md", what it adds, and Create REFERENCE.md since there's none yet. In All copies with two folders, the destination picks the folder.
    7. On Tasks in `edit-card`, TESTING.md's New Round: "New round of TESTING.md", the version from CHANGELOG.md (0.2.0) in the field, Clear Result lines and the failure to log, then New Round. ⌘Z puts it back.
    8. Throughout: are the card's sizes, the field's growth and the faint line easy to read? Note what to tune.
    Result:
- [ ] T171. An open copy's buttons are easy to hit, and a near miss leaves the tile open (bug, 0.144.6). #p0
    1. Open a Q&A copy (a ␣⌘ Questions copy with a few questions). Click a few points just outside Copy and Copy Answers: above, below, between and beside them.
    2. Each near miss leaves the tile open. Each button takes a click anywhere in a 24 pt tall area around its word.
    3. Do the same on a plain text copy's Save as Reference · Add as Item · Copy, and a link's Open.
    Result:
- [ ] T176. A hard-wrapped intro above copied questions reads as one line (bug, 0.146.1). #p0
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
    Result:
- [ ] T175. Claude sessions see your edits from the panel (0.146.0, Space Command for Claude Code 0.2.0). #p0
    1. With the plugin installed, tick a task in this repo's PLAN.md from the panel.
    2. Start a Claude Code session here: its first context says "The user made these edits from Space Command's panel" with "Complete in PLAN.md (line …)".
    3. Undo the tick, then run `python3 integrations/claude-code/scripts/sc writes` in a terminal: it lists both, the undo as "Undo Complete".
    4. In a folder with no edits in the last hour, the command prints nothing.
    Result:
- [ ] T174. Every filter bar names only the choice that's on (bug, 0.145.2). #p0
    1. On each tab (Today, All projects, Tasks, Posts and Clipboard), show the filter bar (⌘F, then Esc): every choice is an icon, and only the one that's on is named, All included. Today's Stale still shows its count beside its icon.
    2. Pick another choice on each: its name shows and All's goes. Hover a choice that's off: its name shows after the usual delay.
    3. With VoiceOver, each choice reads its name.
    4. Make the panel as narrow as it goes: the on choice's name goes last, leaving icons only.
    Result:
- [ ] T160. The title's " · " (0.142.1). #p0
    1. On Tasks, pick a project, then Show › Ideas: the title reads "<project> · Ideas", the name in the title's weight, " · Ideas" Dim and lighter.
    2. Click the focus card: "<project> · Focus". On Posts, open a post's detail: "<site> · Post".
    3. Make the panel narrow, on a project with a long name: the name is cut with "…", and " · Focus" still shows.
    Result:
- [ ] T161. Preview beside a server already running (0.142.1). #p0
    1. In w42, run `tools/preview.sh` (it serves on :1314 with `tools/hugo.preview.toml`).
    2. On Posts, press ▶ on w42: Space Command starts its own server, on a port nothing else holds (0.143.0: an outside server is never used).
    3. With nothing running, ▶ starts a server that renders as `tools/preview.sh` does (the site's preview config, or a per-site command in Settings › Hugo Sites).
    4. A leftover `hugo server` for another site on *:1313 doesn't get opened for this one.
    Result:
- [ ] T162. A post's title change is noticed (0.142.1). #p0
    1. Change a draft's `title:` in its front matter and save.
    2. Posts, the post's detail and Today's draft line show the new title within a moment, without a relaunch.
    Result:
- [ ] T163. Posts' All is named (0.142.3). #p0
    1. On Posts, show the filter bar (⌘F, then Esc): All reads "All" beside its grid icon, as on Tasks and Clipboard. Docs, Drafts, Live and Published are icons, named on hover.
    1a. Pick Drafts: it reads "Drafts" beside its ring while on, and All stays named. The same for Docs, Live and Published (0.144.4).
    2. Open a post's detail: the bar is the same.
    Result: Step 1a passed (the user, 2026-10-29, on 0.144.4); the other steps not yet reported.
- [x] T164. Select your `#focus` picks anything (0.143.0). Uses `repo-with-plan/`. #p0
    1. In `repo-with-plan`'s scope on Tasks, with no focus, the ask reads "What is your focus today?" with Later · Select your `#focus`.
    2. Click Select your `#focus`: the hint reads "Click what to focus on". Hover a phase line: a Leaf outline. Click it: the phase is the focus, as Focus Phase does. ⌘Z.
    3. Again, then click a section's heading: Focus Section. ⌘Z. Again, then click the project's name on its card: the project is the focus. Remove Focus.
    4. Again, then click a task: it's the focus, as before. ⌘Z. Esc while picking stops it.
    5. On Posts, in a site's scope with no focus, Select your `#focus` stays on Posts. Click a draft's row: the post is the focus. Remove Focus.
    6. Right-click menus are unchanged throughout.
    Result:
- [ ] T165. Preview renders to memory and links the address it opens (0.144.0). Uses `preview-site/`. #p0
    1. Settings › Hugo Sites › Preview's command reads `hugo server -D -F --renderToMemory` (a saved `hugo server -D -F` moves to it).
    2. Note `ls preview-site/public 2>/dev/null | wc -l`. On Posts, ▶ on `preview-site`, then open "A draft to preview": the page's links start http://127.0.0.1:<port>/blog/, never localhost.
    3. ■, then `ls preview-site/public` again: no new files.
    4. In w42, the same: `git status public/` shows nothing new.
    5. Set the command to `hugo server -D -p 1400`: ▶ serves on :1400 and its links are http://127.0.0.1:1400/blog/. Clear it.
    Result:
- [ ] T166. A site's preview config is offered once (0.144.0). Uses `preview-config-site/`. #p0
    1. On Posts, ▶ on `preview-config-site`: under its header, "Preview with tools/hugo.preview.toml?" with Not Now · Use It; nothing starts yet.
    2. Use It: the server starts, and its home page reads "Preview config on". Settings › Hugo Sites › preview-config-site's Preview reads `hugo server -D -F --renderToMemory --config hugo.toml,tools/hugo.preview.toml`, and the Projects health card's Preview line shows it.
    3. ■, then ▶: no ask. Clear the site's Preview field in Settings: ▶ still doesn't ask, and the home page reads "Preview config off".
    4. `preview-config-waits/` mounts a missing `vendor/` folder: its ▶ starts without asking. `mkdir -p vendor && touch vendor/x` in it, after Settings › Advanced › Reset: ▶ asks.
    5. In w42, ▶ asks about tools/hugo.preview.toml; Use It previews with /cdn/warped.js. Its tools/preview.sh is never run.
    Result:
