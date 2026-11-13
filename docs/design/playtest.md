# Playtest checklist

Decisions to try in the running app before they're settled. Tick one once it's been tried, and note what changed. Findings that are bugs go in `BUGS.md`; design changes go in the [design log](README.md), in the file for their area.

## 0.65.1–0.65.3 (2026-10-18)

Moved to `TESTING.md` (T2–T5, 2026-10-19), the user's hand-test list.

## 0.73 (2026-10-19)

- [ ] The latest copy in Today: does a line under the focus card save enough trips to Clipboard to be worth a busier Today? Keep the switch on for a while, then decide its default (question 2). The switch moves to General › Projects, beside Quiet (2026-11-05, question 145).
- [ ] Unindent in Flush by default: check nested lists from editors don't lose structure you wanted (question 4).

## Ready since the tabs

- [ ] Live URLs for View on site: built from the site's `baseURL` and permalink config, without running `hugo`. Check them against real sites.
- [x] "Review Complete" on project review: renamed Hide (2026-10-17). Nothing better came up.
- [ ] Menu bar click default: does a click on the mark more often want the tray's Today drop-down or the panel? The answer sets the default for the click setting (Phase 24 in `PLAN.md`). Waits for the tray, which is out of scope for now (Phase 24).
- [ ] Clipboard hotkeys: which transforms get a default, and whether ⌘V should paste the barest form (plain).
- [ ] `#focus` chips on rows: shown again since focus went per group (2026-10-17). Does the chip help find a group's other focus items, or is it noise beside the card?
- [ ] Today's focus ranking: yesterday's focus, priority, and group activity. Check the order picks what you'd pick.
- [ ] The once-a-day focus prompt: helpful or nagging, per group and in Today.
- [x] (Superseded in 0.150.0: Projects is no longer a tab, and the title's picker chooses the project on every tab, T130, T131.) Projects tab scope menu: All projects, then each granted folder as a filter on the board. Too verbose, or does it match how you lay out your folders?

## Ready now

- [ ] Tagged for another project (0.44.0, 0.44.1): in a scratch file in project A, add a `#todo` tagged with project B's name. In A's group the row should be read-only, its text in Dim: the box doesn't tick, there's no tier strip, and a click or Return goes to Tasks › B with the row selected. In B it's an ordinary row. Is the Dim text enough to tell it's tracked elsewhere? Then add `#focus` to the line: it should lead B's card (and Today's, if B ranks first), and A's card should leave it out. Then `git status` and revert.

- [ ] Undo refused out of view (0.43.1): in a scratch file in git, complete a task from the panel, edit that line in your editor, switch to another tab (try Clipboard), then press ⌘Z. The panel should jump to the row and show the refusal there. Try a Publish undo on Posts the same way. Does the jump feel abrupt or lose your place? If so, try showing the refusal where you are, naming the file, with a way to go to the row. Then `git status` and revert.

- [ ] The line picker (0.43.0): make two identical task lines with identical neighbours in a scratch file in git, then complete one from the panel. Do the "Line 12 · Methods" choices tell the lines apart? Then `git status` and revert.

- [x] (Superseded in 0.79.0 and 0.155.0: the style is picked in the chip's menu rather than stepped, and Settings' style checkboxes went.) Markdown styles (0.42.0): step the chip through its four styles on a rich copy and on copied Markdown. Are the names clear, and is the order right for how often you'd use each? Does the remembered style surprise you on a later copy?

- [ ] Save as Reference (0.41.0): save a copy in a project with no `REFERENCE.md` (it asks first), then another; save one from All copies (it asks which project); click a Saved item to copy it; ⌘Z a save. Then `git status` the project.

- [ ] Clipboard by project (0.40.0): copy with a project in view, then switch scopes. Does tying a copy to the scope in view match how you work, or do copies land in the wrong project?

- [ ] The menu bar's `#p0` dot (0.39.0). First finding (2026-10-18): the dot itself is good, but at launch it isn't clear what it refers to; see `panel.md` and `PLAN.md` (a Today block, and a switch to turn it off). Still to check: add a `#p0`, check the dot appears; finish or snooze it, check the dot clears. Also look at the mark under Increase Contrast, Reduce Transparency and a tinted wallpaper (Phase 20).

- [ ] Tab hover (0.38.1): is the icon brightening enough to tell where you are, with no background?

- [x] (Superseded in 0.93.0 and 0.111.0: a docked panel always stays in front, and the setting is Never, When docked or Always; T94 passed.) Keep panel in front (0.38.0): turn it on, then work in other apps for a while. Does a floating panel help, or get in the way of full-screen and dialogs?

- [ ] Panel hotkey (0.37.0): set one in Settings › General › Panel (the Shortcuts tab went in 0.87.0) and press it from another app, with the panel in front, covered, and hidden.

- [ ] The type scale (0.36.2): Body 13, Control 12, Meta 11 on every tab. Does it read better than before? Are tag chips at 12 too big beside the row's text, and are the FOCUS, DONE and NEW labels right at 11 bold?

- [ ] Links in rows (0.36.1): a click on a link's text opens it, and a click elsewhere on the row shows its actions. Check the link wins every time, including on a wrapped link.

- [ ] Clipboard's Services entries and hotkeys (0.36.0): try a few from other apps, and set one or two hotkeys. Also try Format for Slack and Clean Up for Notion on real notes.

- [ ] Clipboard with real copies (0.35.0): the macOS access prompt path without Allow, the once-only card and its Open System Settings link (the Paste pane's deep link is unverified), and whether each suggested transform is the one you'd pick.

- [ ] Clipboard's Copy (0.35.0): paste the HTML and RTF into Mail and Notes, a Verbatim block included, and the Markdown into an editor.

- [ ] Leave-out card (0.34.0, 0.35.0): fugu offers exampleSite/. Does Leave Out read clearly, and does ⌘Z undo it? Then `git status` the project for the `.spacecommand.toml` it wrote. (Leave Out reads Ignore since 0.166.0.)

- [x] (Superseded in 0.123.0 by tab places and the filter bar, T121–T125.) A second click on the Tasks tab cycles Tasks and Ideas, Tasks, Ideas (0.32.2). Is the order right, and is it easy to tell which state you're in from the title?

- [ ] Double-click opens (0.32.0): on tasks and ideas, the first click shows the row's actions for a moment and the second closes them as the file opens. Is the flash fine, or should a single click wait briefly? Snapshots can't click. (The expanded post and Site Info went in 0.162.0 and 0.125.0.)

- [ ] Asking before creating TODO.md: does the question help, or should + just create it?

- [ ] "Since Oct 8th · files changed": news with nothing to count still gets a line and Hide, so the board name can be cleared (0.28.1). Does it read well, or is it noise?

- [ ] Tracked flags: once Add Task covers a missing file, should the flag stay as "tracked in TODO.md" or go away until the task is done? Ask again after trying it (2026-10-17).

- [ ] Roll-off, as built (0.27.0): finished items stay in every list (Today, All tasks, each project) while they were first seen done today or yesterday, then drop out; older done work is found through ⌘F and the Since card. Check the delay feels right; if not, try a few days, the end of the next working day, or the project's own pace.

- [ ] Finished rows from yesterday: should they sink to the bottom of their section, or stay in place? Undecided; needs more playtesting. As built (0.27.0), they stay in place, struck through.

- [ ] Progress line in project scopes: kept (decided 2026-10-17). It sits under the focus card, above the health and `PLAN.md` card. Check whether the two bars read clearly together, and adjust the order, spacing or styling if they don't.

- [x] A click on an open task shows its actions (the tier strip), not the file. Confirmed 2026-10-17: it tests well. Return, the right-click menu's Open and the section's → still open the file.

- [ ] The daily focus prompt on every tab (Select your `#focus`, 0.143.0): the user wants to encourage as much focus as possible, so check it helps rather than nags.

- [ ] Finishing a focus offers the next one: is the candidate order right (another `#focus` in the group, the next-ranked focus elsewhere, then the next item in the list), and is one offer enough?

- [x] (Superseded in 0.127.0 by Today and Projects as tabs, T130.) Three tabs (Tasks, Posts, Clipboard; built 0.18.0): check them in daily use, including the Tasks menu's spacing against the native `NSMenu`, and whether Today's ideas rule (`#p0`/`#p1` plus ideas first seen in the last two days) picks the right ones. The decision and its history are in `panel.md`.

- [ ] Clicking the menu bar mark while the panel is open hides the panel. (The tray half waits for the tray, Phase 24.)

- [ ] Inline edits as one card (decided 2026-10-30, `tasks.md` › Inline edits share one card): heavy use of Add Task, New post, Add as Item and Squash Phase, tuning the card's height, the field's growth, focus on open, the destination menu, and Return, ⌘Return and Esc, until adding feels as quick as the one-line row did.
