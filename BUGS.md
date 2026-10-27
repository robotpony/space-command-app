# Bugs

Working log for issues found in testing. An entry under `## Open` is short, since it shows as a task in Space Command (the focus card included): one line with the bug in bold, the version, who found it and when, and the T-number in `TESTING.md` that checks it. The conditions and steps that show the bug go in that test case; diagnosis, suspects and files go in the messages sent to the coder and in commit messages (the user, 2026-10-27, question 43). When it's fixed, it moves to `## Fixed`, trimmed to the date, the version, and one line on what changed. The full write-up belongs in `CHANGELOG.md`.

Keep the `## Open` and `## Fixed` headings as they are. They double as completion markers for Space Command's own task-file parser.

## Open

Grouped by what's next, then in area order within each group.

## Fixed`, trimmed to the date, the version, and one line on what changed. The full write-up belongs in `CHANGELOG.md`.

Keep the `## Open` and `## Fixed` headings as they are. They double as completion markers for Space Command's own task-file parser.

## Open

Grouped by what's next, then in area order within each group.

### To diagnose

- [x] **Editing a post in Obsidian doesn't update its row on Posts (0.102.1).** Found by the user, 2026-10-22; after the search work (the user, 2026-10-26, question 99): after saving in Obsidian, the post's row (title, `working_on:`, date, draft state) stays as it was, while its tasks update. So the change reaches the index's items but not the post's own record. Suspects: the front matter is read only on a full scan, or Posts rebuilds only on a task change; Obsidian writes in place, which FSEvents may report differently. Files: the post record's refresh in `Sources/SpaceCommandIndex/`, Posts in `App/Sources/`. **Not reproduced after 0.102.2 (the coder, 2026-10-26, 1f55b4a):** a test saving a post in place twice under the live watcher sees title, date and `working_on:` reach the record within about 350 ms, and the row, detail and info card re-read on each modified-time change. The stale field the user saw was the expanded row's intro (question 15), fixed in 0.102.2. T74 decides (question 107): a pass moves this to Fixed (0.102.2); a fail needs the field, whether the row was folded, expanded or in detail, and the site. #focus

## Fixed

- 2026-10-27 (0.102.2, 1f55b4a): editing a post in Obsidian didn't update its row on Posts; the stale field was the expanded row's intro. Closed by the user from the app; T74 still checks it.
- 2026-10-27 (0.124.4, 87af695b): light-mode snapshots drew some symbols blank (the selected All grid, the box, the list, the doc icon, the header's tabs); the real panel was always right. Flattening those icons fixed the help shots.
- 2026-10-27 (0.121.3, 7144418 and ebfdee1): two refusals said less than designed. A folder that's no longer reachable now offers Open Settings… (none while its drive isn't connected), and "Couldn't save TODO.md." names the file with Open TODO.md.
- 2026-10-27 (0.112.1–0.121.2, question 13): search was too slow a keystroke, about 30 s for the first character (0.110.1). A lazy flat list of lines, drawn one line at a time, the first 200 lines then more as you scroll, brought it to 45–75 ms a keystroke in Release, very good at the user's scale. Timing on 4,000 and 100,000 items stays in `PLAN.md` › Phase 17 › Performance, before release.
- 2026-10-23 to 2026-10-26 (0.104.0–0.121.2, squashed): 17 fixes, from an HTML comment showing as a post's intro (0.104.0) to Q&A splitting a wrapped question into headings (0.121.2). Each is in `CHANGELOG.md` under its version, and in full with `git show 4b45d87:BUGS.md`; the ones still to confirm (T80, T85, T92, T93, T104, T106, T108, T117) have their case in `TESTING.md`.
- 2026-10-16 to 2026-10-22 (0.9.1–0.100.7, squashed): 81 fixes, from the panel staying above every window (0.9.1) to the panel flashing on a full-screen app's Space (0.100.7). Each is in `CHANGELOG.md` under its version, and in full with `git show 4751670:BUGS.md`; the ones still to confirm have their case in `TESTING.md`.
