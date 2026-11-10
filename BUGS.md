# Bugs

Working log for issues found in testing. An entry under `## Open` is short, since it shows as a task in Space Command (the focus card included): one line with the bug in bold, the version, who found it and when, and the T-number in `TESTING.md` that checks it. The conditions and steps that show the bug go under that number in `TESTING-STEPS.md`; diagnosis, suspects and files go in the messages sent to the coder and in commit messages (the user, 2026-10-27, question 43). When it's fixed, it moves to `## Fixed`, trimmed to the date, the version, and one line on what changed. The full write-up belongs in `CHANGELOG.md`.

Keep the `## Open` and `## Fixed` headings as they are. They double as completion markers for Space Command's own task-file parser.

## Open

Grouped by what's next, then in area order within each group.


## Fixed

- 2026-11-10 (0.163.5, 205eb2d7): a project's focus detail listed its tasks flat; it now draws them as its Tasks view does, the plan by phase with its bars and folds. T230.
- 2026-11-10 (no app change): a fugu test fixture's `# ` comment lines headed a group on Tasks; fugu now ignores `tests/sites/` (the user's call: the fixture, not the heading rules). T231.
- 2026-11-07 (0.163.1, 53c4ba57): the stoplights were near-black on the header while the panel wasn't key; they now draw as grey dots that read in dark and light, and colour on hover. T226.
- 2026-11-07 (0.161.2, 6ad22d55): while catching up at launch, no tab says there's nothing here, and a project's empty note sits below its card. T218.
- 2026-11-07 (0.157.1, 987a5f4a): the focus detail's card has the focus card's whole menu, so Copy, Go to Project and Open are on both. T205.
- 2026-11-06 (0.156.3, 7465a5bf): the project picker's activity bars end in one column with the ✓, and every row shows eight slots. T198.
- 2026-11-06 (0.156.2, 6660db0a): at launch the panel shows last launch's lists, dimmed, under "Catching up · N folders", or "Reading N folders…" with no index yet, and asks for a folder only when none is granted. T197.
- 2026-11-05 (0.156.1, 1ca6e7e7): a blog hidden inside a project called itself a Hugo site on its card; it now reads "news is a blog inside kitchen-notes", with a line that fits a blog. T193.
- 2026-11-05 (0.154.4, 7bc676f4): the panel beachballed opening a file until VS Code showed it, longest while VS Code updated; files now open off the main thread, with no beachball during a real update (tried by hand, sampled idle). T155.
- 2026-11-05 (0.153.5, 1c092241): the panel dragged only from the header's gap; its margins, the filter bar's blank space and a list's end drag it too (tried by hand). T185.
- 2026-11-05 (0.154.3, 9e21d616): the panel wouldn't resize from its top edge; flattening the stripe gives it back to the panel, and a drag from the stripe or just under it resizes (tried by hand). T43.
- 2026-11-05 (0.154.2, e0d44dfb): links in Today's `#p0` block didn't underline on hover; links in every row and on the focus card are now Sage and underline on hover (tried by hand). T189.
- 2026-11-05 (0.154.1, 237409ce): a panel dragged past the screen's bottom sprang back up; its top now stays where it's dropped and it shortens to fit (tried by hand). T43.
- 2026-10-29 to 2026-11-03 (0.142.2–0.150.2, squashed): 17 fixes, from Preview starting a second Hugo server beside one already running (0.142.2) to the tour that couldn't be finished once its task was snoozed (0.150.2). Each is in `CHANGELOG.md` under its version, and in full with `git show ec326a0c:BUGS.md`; T168, T177 and T178 passed, and the ones still to confirm (T57, T161, T162, T165, T170, T171, T174, T176, T179–T182) have their case in `TESTING.md`.
- 2026-10-27 to 2026-10-28 (0.102.2–0.139.1, squashed): 8 fixes, from a post edited in Obsidian not updating its row (0.102.2) to Preview opening another Hugo server on :1313 (0.139.1). Each is in `CHANGELOG.md` under its version, and in full with `git show f8637cb4:BUGS.md`; T74, T144, T151 and T154 passed, and T138's case is in `TESTING.md`.
- 2026-10-23 to 2026-10-26 (0.104.0–0.121.2, squashed): 17 fixes, from an HTML comment showing as a post's intro (0.104.0) to Q&A splitting a wrapped question into headings (0.121.2). Each is in `CHANGELOG.md` under its version, and in full with `git show 4b45d87:BUGS.md`; the ones still to confirm (T80, T85, T92, T93, T104, T106, T108, T117) have their case in `TESTING.md`.
- 2026-10-16 to 2026-10-22 (0.9.1–0.100.7, squashed): 81 fixes, from the panel staying above every window (0.9.1) to the panel flashing on a full-screen app's Space (0.100.7). Each is in `CHANGELOG.md` under its version, and in full with `git show 4751670:BUGS.md`; the ones still to confirm have their case in `TESTING.md`.
