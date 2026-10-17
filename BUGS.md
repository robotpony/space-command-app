# Bugs

Working log for issues found in testing. An entry starts under `## Open` with the context: what was found, why it matters, a fix idea, and the files involved. When it's fixed, it moves to `## Fixed`, trimmed to the date, the version, and one line on what changed. The full write-up belongs in `CHANGELOG.md`.

Keep the `## Open` and `## Fixed` headings as they are. They double as completion markers for Space Command's own task-file parser.

## Open

- **Posts › a site card's bottom corners are square (2026-10-17, 0.31.0).** The site card's top corners are rounded but its bottom edge ends square under the last row (seen in one site, under Mozza burger sauce). Every card should round all four corners, as Tasks' cards do. Files: the Posts card view.

- **Posts › a site leads with Today's focus, not the site's (2026-10-17, 0.31.0).** Switching Posts to not-a-chef kept Today's top focus on the card. A site is a project, so its scope should lead with that project's focus card (its focus, offer or daily prompt), as Tasks › not-a-chef does; All sites and Clipboard keep Today's card. `docs/design/focus.md` says a tab with no scope of its own shows Today's card; a site is a scope. Files: the Posts view and `FocusCard` in `App/Sources/Tasks.swift`.

## Fixed

- 2026-10-17 (0.29.1): The ⓘ on a project's health card sat 4 pt right of the + and the sections' →. All three now end at the same 12 pt inset.
- 2026-10-17 (0.23.1): Rows showed raw Markdown. Bold, italic and code spans now render, with their markers hidden.
- 2026-10-17 (0.21.1): A second click on the panel's ␣⌘ mark closes About instead of showing it again.
- 2026-10-17 (0.13.2): The panel stayed in front of full-screen apps. It now follows you across desktops but stays off a full-screen app's Space.
- 2026-10-17 (0.13.0): A vault named like a project was missing from the scope menu. Names two scopes share are now told apart, a vault by "(vault)" and others by their folder.
- 2026-10-17 (0.12.2): A second ⌘F puts search away, as Esc does.
- 2026-10-16 (0.10.1): A folder granted twice (through Debug `--grant` with a reused store) showed every item twice. The index now returns the existing root.
- 2026-10-16 (0.9.1): The panel no longer stays above every other window. It comes to the front when shown, other windows can cover it, and clicking the mark brings a covered panel forward.
