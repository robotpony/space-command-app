# Bugs

Working log for issues found in testing. An entry starts under `## Open` with the context: what was found, why it matters, a fix idea, and the files involved. When it's fixed, it moves to `## Fixed`, trimmed to the date, the version, and one line on what changed. The full write-up belongs in `CHANGELOG.md`.

Keep the `## Open` and `## Fixed` headings as they are. They double as completion markers for Space Command's own task-file parser.

## Open

- **Settings opens behind other windows (0.52.2).** Opening Settings can leave it behind the frontmost app's windows, so it looks like nothing happened. The user found it while playtesting; the route used (the menu bar menu, ⌘, or the panel's "Open Settings…") isn't recorded. Fix idea: activate the app and order the window front when it shows, as 0.8.5 did for About, and check every route that opens it. Files: `App/Sources/SpaceCommandApp.swift`, `App/Sources/Settings.swift`, `App/Sources/StatusItem.swift`.
- **Settings' title updates late after a tab switch (0.52.2).** The window is titled with its current tab (0.8.4), but after you switch tabs the old title stays for a moment before it changes. It's a small thing, but the window reads as lagging. Fix idea: set the title in the same update as the tab selection, not after it. Files: `App/Sources/Settings.swift`.
- **A submodule's git facts don't refresh live (0.33.0).** A commit in a submodule (fugu inside not-a-chef) writes to the parent's `.git/modules/fugu/`, not the submodule's folder, so the FSEvents watch on fugu doesn't see it. Its last commit and activity update only on the next full walk, so the board can show it as quieter than it is. Fix idea: map events under `.git/modules/<path>/` to the submodule at `<path>`. Files: `Sources/SpaceCommandIndex/GitReader.swift`, `IndexService.swift`.

## Fixed

- 2026-10-18 (0.50.1): The menu bar icon opened the panel only on the desktop the app started on (seemingly after sleep). Joining every desktop made the panel count as visible everywhere, so a click elsewhere only brought it forward where it was. A click now checks the panel is on this desktop and display, and otherwise brings it here; the Spaces behaviour is also set afresh on wake and on display changes.
- 2026-10-17 (0.36.3): The focus card differed on Clipboard. Its open state was kept per scope, and Clipboard always shows Today's card, so it could disagree with Tasks and Posts. The card now has one open state, kept across launches, so it looks the same on every tab.
- 2026-10-17 (0.36.1): Markdown links showed raw in rows. `[text](url)`, `<url>` and bare URLs now show as their text, underlined, with the URL in a tooltip, and a click on one opens it.
- 2026-10-17 (0.31.2): Posts › a site led with Today's focus. It now leads with that project's own focus card, as Tasks does.
- 2026-10-17 (0.29.1): The ⓘ on a project's health card sat 4 pt right of the + and the sections' →. All three now end at the same 12 pt inset.
- 2026-10-17 (0.23.1): Rows showed raw Markdown. Bold, italic and code spans now render, with their markers hidden.
- 2026-10-17 (0.21.1): A second click on the panel's ␣⌘ mark closes About instead of showing it again.
- 2026-10-17 (0.13.2): The panel stayed in front of full-screen apps. It now follows you across desktops but stays off a full-screen app's Space.
- 2026-10-17 (0.13.0): A vault named like a project was missing from the scope menu. Names two scopes share are now told apart, a vault by "(vault)" and others by their folder.
- 2026-10-17 (0.12.2): A second ⌘F puts search away, as Esc does.
- 2026-10-16 (0.10.1): A folder granted twice (through Debug `--grant` with a reused store) showed every item twice. The index now returns the existing root.
- 2026-10-16 (0.9.1): The panel no longer stays above every other window. It comes to the front when shown, other windows can cover it, and clicking the mark brings a covered panel forward.
