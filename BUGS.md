# Bugs

Working log for issues found in testing. An entry under `## Open` is short, since it shows as a task in Space Command (the focus card included): one line with the bug in bold, the version, who found it and when, and the T-number in `TESTING.md` that checks it. The conditions and steps that show the bug go in that test case; diagnosis, suspects and files go in the messages sent to the coder and in commit messages (the user, 2026-10-27, question 43). When it's fixed, it moves to `## Fixed`, trimmed to the date, the version, and one line on what changed. The full write-up belongs in `CHANGELOG.md`.

Keep the `## Open` and `## Fixed` headings as they are. They double as completion markers for Space Command's own task-file parser.

## Open

Grouped by what's next, then in area order within each group.

- [ ] **Space Command beachballs while VS Code installs an update** (0.139.1; the user, 2026-10-29): the panel stops responding for as long as VS Code takes to install and verify. T155. #p4
- [ ] **Preview's log can't explain every failed start** (0.146.1; the user, 2026-11-03): finding Hugo, a failed launch, and how the server ended leave nothing in it, and each start replaces the last. T177. #p1
- [ ] **Preview's error note cuts off the cause and Show Log on a long error** (0.146.2; the user, 2026-11-03): four lines isn't enough for a template error. Design in `docs/design/mocks/preview-errors.html`; no case yet. #p1
- [ ] **Preview says "brew install hugo" when the shell was only slow** (0.146.2; the coder, 2026-11-03): a lookup that timed out or failed reads as Hugo missing. No case yet. #p3
- [ ] **A broken Hugo config reads as a bad Preview command** (0.146.2; the coder, 2026-11-03): Hugo 0.163 prints its usage then, so the note offers Preview Settings… rather than Posts Help. No case yet. #p3

## Fixed

- 2026-10-30 (0.146.1, 53323e23): Q&A broke a terminal-wrapped line of prose into two paragraphs; it now judges depth on the indents as copied, so a deeper line that reads as a wrap joins the line above. T176.
- 2026-10-30 (0.145.2, 2f3b53f5): the filter bars named their choices differently on each tab; on every tab only the choice that's on is named now, All included. T174.
- 2026-10-30 (0.145.1, 293d161d): an open copy's Copy and Copy Answers were small targets, and a near miss folded the tile; every choice row's words now have 24 pt hit areas, and a click between them leaves the tile open. T171.
- 2026-10-30 (0.145.0, 927c1f65): a file being edited sank to the bottom of its project and Today, sorted by name; a file changed within the hour now leads, after the focus, the Plan and `#p0`, holding still under the pointer. T170.
- 2026-10-29 (0.144.3, 2c306e02): the welcome could open at launch with folders loaded, a race between the index's snapshot and its folders, and had no way out; it now checks the granted folders themselves, and every step has ✕, Esc and ⌘W. T168 passed (the user, 2026-10-29).
- 2026-10-29 (0.144.0, 9d515bea): Preview's server wrote draft pages into the site's `public/` and linked `localhost` while opening `127.0.0.1`; it now serves from memory, with its address set to the one it opens. T165.
- 2026-10-29 (0.142.2, 3516c3d1): a post's detail closed when its title changed, since it was keyed by the old title; it now follows the post. T162.
- 2026-10-29 (0.142.2, 3516c3d1): Preview started its own Hugo server beside one already running for the site; ▶ now shows that server (marked "outside", never stopped by ■), and its own server takes a port free on IPv4 and IPv6. The direct build only. T161.
- 2026-10-27 to 2026-10-28 (0.102.2–0.139.1, squashed): 8 fixes, from a post edited in Obsidian not updating its row (0.102.2) to Preview opening another Hugo server on :1313 (0.139.1). Each is in `CHANGELOG.md` under its version, and in full with `git show f8637cb4:BUGS.md`; T74, T144, T151 and T154 passed, and T138's case is in `TESTING.md`.
- 2026-10-23 to 2026-10-26 (0.104.0–0.121.2, squashed): 17 fixes, from an HTML comment showing as a post's intro (0.104.0) to Q&A splitting a wrapped question into headings (0.121.2). Each is in `CHANGELOG.md` under its version, and in full with `git show 4b45d87:BUGS.md`; the ones still to confirm (T80, T85, T92, T93, T104, T106, T108, T117) have their case in `TESTING.md`.
- 2026-10-16 to 2026-10-22 (0.9.1–0.100.7, squashed): 81 fixes, from the panel staying above every window (0.9.1) to the panel flashing on a full-screen app's Space (0.100.7). Each is in `CHANGELOG.md` under its version, and in full with `git show 4751670:BUGS.md`; the ones still to confirm have their case in `TESTING.md`.
