# Bugs

Working log for issues found in testing. An entry starts under `## Open` with the context: what was found, why it matters, a fix idea, and the files involved. When it's fixed, it moves to `## Fixed`, trimmed to the date, the version, and one line on what changed. The full write-up belongs in `CHANGELOG.md`.

Keep the `## Open` and `## Fixed` headings as they are. They double as completion markers for Space Command's own task-file parser.

## Open

- **Markdown links show raw in rows (found 2026-10-17, on the cookbook).** A task like "Lentils and oats: [Coconut lentils](http://localhost:1313/recipes/coconut-lentils/) (1:3), …" shows every bracket and URL, so a three-link line wraps to five lines and the words are hard to find. 0.23.1 rendered bold, italic and code spans but not links. Fix idea: show only the link text, styled as a link, with the URL in a hover tooltip; a click on the link text opens the URL (decided 2026-10-17: it's a link, so it goes there); a click anywhere else on the row still shows its actions. Also check `<url>` autolinks and bare URLs. Files: the row's Markdown rendering in `App/Sources/` (from 0.23.1).

- **A submodule's git facts don't refresh live (0.33.0).** A commit in a submodule (fugu inside not-a-chef) writes to the parent's `.git/modules/fugu/`, not the submodule's folder, so the FSEvents watch on fugu doesn't see it. Its last commit and activity update only on the next full walk, so the board can show it as quieter than it is. Fix idea: map events under `.git/modules/<path>/` to the submodule at `<path>`. Files: `Sources/SpaceCommandIndex/GitReader.swift`, `IndexService.swift`.

## Fixed

- 2026-10-17 (0.31.2): Posts › a site led with Today's focus. It now leads with that project's own focus card, as Tasks does.
- 2026-10-17 (0.29.1): The ⓘ on a project's health card sat 4 pt right of the + and the sections' →. All three now end at the same 12 pt inset.
- 2026-10-17 (0.23.1): Rows showed raw Markdown. Bold, italic and code spans now render, with their markers hidden.
- 2026-10-17 (0.21.1): A second click on the panel's ␣⌘ mark closes About instead of showing it again.
- 2026-10-17 (0.13.2): The panel stayed in front of full-screen apps. It now follows you across desktops but stays off a full-screen app's Space.
- 2026-10-17 (0.13.0): A vault named like a project was missing from the scope menu. Names two scopes share are now told apart, a vault by "(vault)" and others by their folder.
- 2026-10-17 (0.12.2): A second ⌘F puts search away, as Esc does.
- 2026-10-16 (0.10.1): A folder granted twice (through Debug `--grant` with a reused store) showed every item twice. The index now returns the existing root.
- 2026-10-16 (0.9.1): The panel no longer stays above every other window. It comes to the front when shown, other windows can cover it, and clicking the mark brings a covered panel forward.
