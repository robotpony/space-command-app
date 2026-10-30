# Bugs

Working log for issues found in testing. An entry under `## Open` is short, since it shows as a task in Space Command (the focus card included): one line with the bug in bold, the version, who found it and when, and the T-number in `TESTING.md` that checks it. The conditions and steps that show the bug go in that test case; diagnosis, suspects and files go in the messages sent to the coder and in commit messages (the user, 2026-10-27, question 43). When it's fixed, it moves to `## Fixed`, trimmed to the date, the version, and one line on what changed. The full write-up belongs in `CHANGELOG.md`.

Keep the `## Open` and `## Fixed` headings as they are. They double as completion markers for Space Command's own task-file parser.

## Open

Grouped by what's next, then in area order within each group.

- [ ] **Q&A leaves a hard-wrapped line of prose broken in two** (0.146.0; the user, 2026-10-30): a heading wrapped by the terminal shows as two paragraphs above the questions, while the questions' own wrapped lines rejoin. T176. #p2
- [ ] **Space Command beachballs while VS Code installs an update** (0.139.1; the user, 2026-10-29): the panel stops responding for as long as VS Code takes to install and verify. T155. #p4

## Fixed

- 2026-10-30 (0.145.2, 2f3b53f5): the filter bars named their choices differently on each tab; on every tab only the choice that's on is named now, All included. T174.
- 2026-10-30 (0.145.1, 293d161d): an open copy's Copy and Copy Answers were small targets, and a near miss folded the tile; every choice row's words now have 24 pt hit areas, and a click between them leaves the tile open. T171.
- 2026-10-30 (0.145.0, 927c1f65): a file being edited sank to the bottom of its project and Today, sorted by name; a file changed within the hour now leads, after the focus, the Plan and `#p0`, holding still under the pointer. T170.
- 2026-10-29 (0.144.3, 2c306e02): the welcome could open at launch with folders loaded, a race between the index's snapshot and its folders, and had no way out; it now checks the granted folders themselves, and every step has ✕, Esc and ⌘W. T168 passed (the user, 2026-10-29).
- 2026-10-29 (0.144.0, 9d515bea): Preview's server wrote draft pages into the site's `public/` and linked `localhost` while opening `127.0.0.1`; it now serves from memory, with its address set to the one it opens. T165.
- 2026-10-29 (0.142.2, 3516c3d1): a post's detail closed when its title changed, since it was keyed by the old title; it now follows the post. T162.
- 2026-10-29 (0.142.2, 3516c3d1): Preview started its own Hugo server beside one already running for the site; ▶ now shows that server (marked "outside", never stopped by ■), and its own server takes a port free on IPv4 and IPv6. The direct build only. T161.
- 2026-10-28 (0.139.1, 41eef6af): Preview could open another Hugo server on :1313; it now opens the address its own server listens on. T154 passed (the user, 2026-10-29).
- 2026-10-28 (0.138.2, 4c914635): about 50% CPU at rest with two Hugo previews running; the preview's pulsing dot redrew every frame, and now the window server runs its ring (31–49% to 0–4% on Posts). `/debug` also left a replaced copy's previews running; the app now quits cleanly when stopped. T151.
- 2026-10-28 (0.133.2, df491837): snapshot runs took focus while the user typed; `--snapshot` and `--search-bench` can no longer become the active app, and `tools/debug.sh test` opens in the background. T144.
- 2026-10-27 (0.131.1, 377527aa): the Clipboard squash notice's Undo did nothing once the panel had been hidden; squashed copies now outlive a hide while their notice is up. Found in the content session's review; T138.
- 2026-10-27 (0.102.2, 1f55b4a): editing a post in Obsidian didn't update its row on Posts; the stale field was the expanded row's intro. T74 passed (the user, 2026-10-27).
- 2026-10-27 (0.124.4, 87af695b): light-mode snapshots drew some symbols blank (the selected All grid, the box, the list, the doc icon, the header's tabs); the real panel was always right. Flattening those icons fixed the help shots.
- 2026-10-27 (0.121.3, 7144418 and ebfdee1): two refusals said less than designed. A folder that's no longer reachable now offers Open Settings… (none while its drive isn't connected), and "Couldn't save TODO.md." names the file with Open TODO.md.
- 2026-10-27 (0.112.1–0.121.2, question 13): search was too slow a keystroke, about 30 s for the first character (0.110.1). A lazy flat list of lines, drawn one line at a time, the first 200 lines then more as you scroll, brought it to 45–75 ms a keystroke in Release, very good at the user's scale. Timing on 4,000 and 100,000 items stays in `PLAN.md` › Phase 20 › Performance, before release.
- 2026-10-23 to 2026-10-26 (0.104.0–0.121.2, squashed): 17 fixes, from an HTML comment showing as a post's intro (0.104.0) to Q&A splitting a wrapped question into headings (0.121.2). Each is in `CHANGELOG.md` under its version, and in full with `git show 4b45d87:BUGS.md`; the ones still to confirm (T80, T85, T92, T93, T104, T106, T108, T117) have their case in `TESTING.md`.
- 2026-10-16 to 2026-10-22 (0.9.1–0.100.7, squashed): 81 fixes, from the panel staying above every window (0.9.1) to the panel flashing on a full-screen app's Space (0.100.7). Each is in `CHANGELOG.md` under its version, and in full with `git show 4751670:BUGS.md`; the ones still to confirm have their case in `TESTING.md`.
