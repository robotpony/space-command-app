# Bugs

Working log for issues found in testing. An entry under `## Open` is short, since it shows as a task in Space Command (the focus card included): one line with the bug in bold, the version, who found it and when, and the T-number in `TESTING.md` that checks it. The conditions and steps that show the bug go under that number in `TESTING-STEPS.md`; diagnosis, suspects and files go in the messages sent to the coder and in commit messages (the user, 2026-10-27, question 43). When it's fixed, it moves to `## Fixed`, trimmed to the date, the version, and one line on what changed. The full write-up belongs in `CHANGELOG.md`.

Keep the `## Open` and `## Fixed` headings as they are. They double as completion markers for Space Command's own task-file parser.

## Open

Grouped by what's next, then in area order within each group.



## Fixed

- 2026-12-09 (0.173.7, 4fce6b92): from the code review: the selection follows its task when lines shift, and keys act on the list as drawn during a completion hold; the several-lines-match picker refuses if its line changed; section focus and New Task pick the nearest duplicate heading and refuse a tie; ⌘Z in Settings undoes only Settings' own writes; ⌘5, a double ⌘Z and a Hebrew calendar no longer crash. T273.
- 2026-12-09 (0.173.6, 511ba315): from the code review: Unpublish on TOML front matter with a table writes `draft` at the top, and a table's keys no longer read as the post's; changing a front matter value keeps its comment and no indented key goes; New Round keeps each line's own line ending; adding to a config list after a commented entry writes valid TOML; the Notion transform leaves URLs, inline code and tag-like words alone. T272.
- 2026-12-09 (0.173.5, 5cc83653): from the code review: a granted folder that's renamed, ejected or can't be read keeps its tasks and its done and idea history, rather than reading as empty; an unreadable subfolder keeps what was known under it; and a folder that fails to open is retried. T271.
- 2026-12-09 (0.173.4, 273b562e): from the code review: completing a task in a post keeps an HTML comment beside it; a disk error mid-write puts the file back, or asks as after a crash; a change across several files writes before it removes, and one left half done asks for each file. Covered by automated tests, no hand test.
- 2026-12-09 (0.173.3, 990e046f): from the code review: completing a line tagged `#fail` and `#todo` no longer crashes; Squash Phase refuses while any open item sits in its range, rather than deleting it, and keeps every earlier squash's note whole, brackets included. T270.
- 2026-12-09 (0.173.2, 077845e4): from the code review: update checks were never asked about, since launch wrote Sparkle's unset answer back as off; launch now only reads it, and existing installs are asked once on their next launch. T269; T244 to re-run on a Release build.
- 2026-12-09 (0.173.1, a8416b59): from the 2026-12-08 code review: Preview quotes the values it adds for the shell, and a Hexo preview listens only on 127.0.0.1; the clipboard's waiting tile clears on every change and never reads a concealed or transient copy; Copy for Claude uses `/tmp/space-command` only as a private folder of the user's own. T267, T268.
- 2026-12-08 (0.172.6, 40fc8050): Squash Phase keeps an earlier squash's note (its `git show` pointer) in the new done line. The reported fold of an open item was a tick from the app 10 s before the squash; the squash refuses while any box is open. T266.
- 2026-12-07 (0.171.1–0.171.5, 0202bbb1, 93a52ec3): clipboard copies roll off after 5 minutes by default, the newest plain copy too; session notifications, open copies and a project's questions, images and files stay. T263 passed.
- 2026-12-07 (0.171.3, 7dcb32ab): an empty Snoozed choice keeps the focus card and says "Nothing snoozed.", where it read "Reading your folders…".
- 2026-12-07 (0.171.3, 7dcb32ab): the filter bar's ⓧ goes back to All when a choice is on, and hides the bar only from All.
- 2026-11-25 (0.170.4, b5e496cc): a testing guide (headings with no T-numbers and no checkboxes) gives no tests; thwarter's `TESTING.md` no longer shows five not-run tests. T255.
- 2026-11-25 (0.170.3, 69822328): a focused project's count matches its page; the card counted `TESTING.md`'s `##` headings as five not-run tests (thwarter: 38 + 5 = 43), and its box would have passed them. A project's focus now leaves test files out, as the page does, and the page skips tagged headings, as the card did. T252.
- 2026-11-25 (0.170.2, 28019779): a bugs file's section is named after the file (`BUGS.md`, `ISSUES.md`) rather than "Open". T250.
- 2026-11-23 (0.170.0, 4cabe879): the demo keeps its chosen project when a folder is granted again under a new ID; the pick is matched by the folder's path too, and a fallback shows the Amber card. T248.
- 2026-11-13 (0.168.0, 19c136f5): Site info's Live and Preview rows no longer run together while Preview starts. T241.
- 2026-11-12 (0.165.3, 5c365e29): a filter on Tasks no longer changes Today, its p0 card, a picked project or the picker's Today list; each tab keeps its own. T237.
- 2026-11-12 (no app change): Let Go in All tasks · Ideas works as designed; a let-go idea stays struck in its view until roll-off, as a finished task does (the user: the p0 card hiding rows at once, fixed in 0.165.2, was the difference). T235.
- 2026-11-12 (0.165.2, b13df713): one completion sequence for every tick (box, then strike, then hold; a row leaving its view fades), on the p0 card, the focus details and a post's tasks too; Let Go's hold in All tasks · Ideas works as designed (entry above). T235.
- 2026-11-12 (0.165.2, b13df713): the p0 card's rows are task rows, with hover, selection, keys and the action row; the project and file show on an opened row. T236.
- 2026-11-10 (0.163.5, 6f60521d): a project's focus detail listed its tasks flat; it now draws them as its Tasks view does, the plan by phase with its bars and folds. T230.
- 2026-11-10 (no app change): a fugu test fixture's `# ` comment lines headed a group on Tasks; fugu now ignores `tests/sites/` (the user's call: the fixture, not the heading rules). T231.
- 2026-11-05 to 2026-11-07 (0.153.5–0.163.1, squashed): 10 fixes, from the panel dragging only from the header's gap (0.153.5) to the stoplights near-black while the panel wasn't key (0.163.1). Each is in `CHANGELOG.md` under its version, and in full with `git show fc4451cd:BUGS.md`; T155, T185, T197, T198, T205 and T226 passed, and T43, T189, T193 and T218 have their case in `TESTING.md`.
- 2026-10-29 to 2026-11-03 (0.142.2–0.150.2, squashed): 17 fixes, from Preview starting a second Hugo server beside one already running (0.142.2) to the tour that couldn't be finished once its task was snoozed (0.150.2). Each is in `CHANGELOG.md` under its version, and in full with `git show c8e5b2d6:BUGS.md`; T168, T177 and T178 passed, and the ones still to confirm (T57, T162, T165, T170, T171, T174, T176, T179–T182) have their case in `TESTING.md`.
- 2026-10-27 to 2026-10-28 (0.102.2–0.139.1, squashed): 8 fixes, from a post edited in Obsidian not updating its row (0.102.2) to Preview opening another Hugo server on :1313 (0.139.1). Each is in `CHANGELOG.md` under its version, and in full with `git show 8b004e21:BUGS.md`; T74, T144, T151 and T154 passed, and T138's case is in `TESTING.md`.
- 2026-10-23 to 2026-10-26 (0.104.0–0.121.2, squashed): 17 fixes, from an HTML comment showing as a post's intro (0.104.0) to Q&A splitting a wrapped question into headings (0.121.2). Each is in `CHANGELOG.md` under its version, and in full with `git show 797ee74:BUGS.md`; T104 passed, T92, T93 and T108 were superseded (`TESTING-STEPS.md` › Retired), and T80, T85, T106 and T117 have their case in `TESTING.md`.
- 2026-10-16 to 2026-10-22 (0.9.1–0.100.7, squashed): 81 fixes, from the panel staying above every window (0.9.1) to the panel flashing on a full-screen app's Space (0.100.7). Each is in `CHANGELOG.md` under its version, and in full with `git show 4751670:BUGS.md`; the ones still to confirm have their case in `TESTING.md`.
