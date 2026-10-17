# Bugs

Working log for issues found in testing. An entry starts under `## Open` with the context: what was found, why it matters, a fix idea, and the files involved. When it's fixed, it moves to `## Fixed`, trimmed to the date, the version, and one line on what changed. The full write-up belongs in `CHANGELOG.md`.

Keep the `## Open` and `## Fixed` headings as they are. They double as completion markers for Space Command's own task-file parser.

## Open

### The panel stays above every other window

Found 2026-10-16 (0.9.0). The panel sits at the floating window level, so it stays over every app's windows the whole time it's shown, even after you click into another app. It should come to the front when it's shown, then let other windows cover it like an ordinary window.

- Why it matters: a panel that's always on top hides whatever it overlaps. For a sidebar left open all day, that pushes people to close it.
- Fix idea: show it at the normal level and order it front on show (the hotkey, the menu bar mark, Show Panel). Check that it stays non-activating, that the tray and About still work alongside it, and whether clicking the mark when the panel is covered should bring it forward rather than hide it.
- Files: `App/Sources/DockPanel.swift` (`panel.level = .floating`), `App/Sources/StatusItem.swift`

## Fixed

_None yet._
