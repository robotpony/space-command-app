# Bugs

Working log for issues found in testing. An entry starts under `## Open` with the context: what was found, why it matters, a fix idea, and the files involved. When it's fixed, it moves to `## Fixed`, trimmed to the date, the version, and one line on what changed. The full write-up belongs in `CHANGELOG.md`.

Keep the `## Open` and `## Fixed` headings as they are. They double as completion markers for Space Command's own task-file parser.

## Open

- **Rows show raw Markdown** (2026-10-17). A row's text shows its `**` and backticks as typed, e.g. the About bug below reads "**A second click…**" with literal asterisks, and its file names in backticks. Rows should render inline Markdown: bold, italic, and backtick spans as code in SF Mono, with the markers hidden. Tags and links keep their own handling. Found on the Tasks tab, reading `BUGS.md`'s Open section. Files: the shared row text in `App/Sources/` (wherever a row's title is drawn).

## Fixed

- 2026-10-17 (0.21.1): A second click on the panel's ␣⌘ mark closes About instead of showing it again.
- 2026-10-17 (0.13.2): The panel stayed in front of full-screen apps. It now follows you across desktops but stays off a full-screen app's Space.
- 2026-10-17 (0.13.0): A vault named like a project was missing from the scope menu. Names two scopes share are now told apart, a vault by "(vault)" and others by their folder.
- 2026-10-17 (0.12.2): A second ⌘F puts search away, as Esc does.
- 2026-10-16 (0.10.1): A folder granted twice (through Debug `--grant` with a reused store) showed every item twice. The index now returns the existing root.
- 2026-10-16 (0.9.1): The panel no longer stays above every other window. It comes to the front when shown, other windows can cover it, and clicking the mark brings a covered panel forward.
