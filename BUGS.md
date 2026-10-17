# Bugs

Working log for issues found in testing. An entry starts under `## Open` with the context: what was found, why it matters, a fix idea, and the files involved. When it's fixed, it moves to `## Fixed`, trimmed to the date, the version, and one line on what changed. The full write-up belongs in `CHANGELOG.md`.

Keep the `## Open` and `## Fixed` headings as they are. They double as completion markers for Space Command's own task-file parser.

## Open

_None._

## Fixed

- 2026-10-16 (0.9.1): The panel no longer stays above every other window. It comes to the front when shown, other windows can cover it, and clicking the mark brings a covered panel forward.
