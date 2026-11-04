# Changelog

## 0.3.0 — 2026-11-04

### Added

- Answers: when you press Send to Session on a questions copy in Space Command, the session that asked gets your answers before your next prompt to it, or when it starts or resumes (needs Space Command 0.152.0). `sc answers` prints the same in a terminal, and takes them.

## 0.2.0 — 2026-10-30

### Added

- Your edits: when a session starts, it's told which changes in its folder you made from Space Command in the last hour (needs Space Command 0.146.0). Nothing is said when there are none. `sc writes --since 2h` prints the same in a terminal.

## 0.1.0 — 2026-10-30

### Added

- Copy questions: a turn's numbered questions go to the clipboard for Space Command's Clipboard tab, filed under the project.
- `/space-command:agent-map`: a map of every running session, copied for the Clipboard tab.
