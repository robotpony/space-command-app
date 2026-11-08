# Bugs

Working log for issues found in testing. An entry under `## Open` is short, since it shows as a task in Space Command (the focus card included): one line with the bug in bold, the version, who found it and when, and the T-number in `TESTING.md` that checks it. The conditions and steps that show the bug go under that number in `TESTING-STEPS.md`; diagnosis, suspects and files go in the messages sent to the coder and in commit messages (the user, 2026-10-27, question 43). When it's fixed, it moves to `## Fixed`, trimmed to the date, the version, and one line on what changed. The full write-up belongs in `CHANGELOG.md`.

Keep the `## Open` and `## Fixed` headings as they are. They double as completion markers for Space Command's own task-file parser.

## Open

Grouped by what's next, then in area order within each group.


## Fixed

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
- 2026-11-03 (0.150.2, c3fc0e32): the tour couldn't be finished once its task was snoozed; an open snoozed task now counts as finished. T57.
- 2026-11-03 (0.150.2, c3fc0e32): the tour's idea line never showed, and its struck-through line never counted; the tour's file is now `Tour.md`, where the idea shows and the struck line reads as done. T57.
- 2026-11-03 (0.150.2, c3fc0e32): Tour done showed during search, in other projects and on Today; it now shows on Tasks only, on All or the tour's project. T57.
- 2026-11-03 (0.148.0, ddb41ea3): Preview didn't say when a site and the installed Hugo disagree; its popover now names what Hugo removed, with the pages using it. T182.
- 2026-11-03 (0.147.2, 2a5aa879): the focus detail showed nothing when ▶ failed; it now has the same line and Details. T181.
- 2026-11-03 (0.147.1, 95f49d6a): starting several sites at once could give them the same port, and all but one failed; each now claims its port as it starts. T180.
- 2026-11-03 (0.147.1, 95f49d6a): a post's detail showed nothing when ▶ failed; it now has the site card's line and Details. T179.
- 2026-11-03 (0.146.2, 1528f510): Preview's log couldn't explain every failed start; it now records finding Hugo, a failed launch and how the server ended, and keeps earlier attempts. T177 passed (the user, 2026-11-03).
- 2026-11-03 (0.147.0, cca511ca): Preview's four-line error note cut off the cause and Show Log on a long error; the card now has one line naming the cause, and Details opens a popover with every error, Copy and Add as Task. A slow login shell no longer reads as Hugo missing, and a broken config now offers Posts Help rather than Preview Settings. T178 passed (the user, 2026-11-03).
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
