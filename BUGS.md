# Bugs

Working log for issues found in testing. An entry starts under `## Open` with the context: what was found, why it matters, a fix idea, and the files involved. When it's fixed, it moves to `## Fixed`, trimmed to the date, the version, and one line on what changed. The full write-up belongs in `CHANGELOG.md`.

Keep the `## Open` and `## Fixed` headings as they are. They double as completion markers for Space Command's own task-file parser.

## Open

### A vault named like a project is missing from the scope menu

- **Found:** 2026-10-17, by the coder while building focus per group (0.12.0).
- **Why it matters:** scopes are picked by name, so a vault with the same name as a project is left out, and its focus and prompt can't be reached.
- **Fix idea:** key scopes by group id, not name; show both, with the vault marked as one where the names clash.
- **Files:** the Tasks scope menu and `TaskList` scope resolution.

### ⌘F doesn't put search away

- **Found:** 2026-10-17, by the user. A second ⌘F while search is open should hide it, the way it shows it. Only Esc hides it now.
- **Why it matters:** ⌘F is a toggle elsewhere on the Mac, and reaching for Esc breaks the flow.
- **Fix idea:** make ⌘F toggle search in the panel's key handling. Keep Esc as the second way, as built.
- **Files:** `PanelState.handleKey`, and the search field's `onExitCommand`.

## Fixed

- 2026-10-16 (0.10.1): A folder granted twice (through Debug `--grant` with a reused store) showed every item twice. The index now returns the existing root.
- 2026-10-16 (0.9.1): The panel no longer stays above every other window. It comes to the front when shown, other windows can cover it, and clicking the mark brings a covered panel forward.
