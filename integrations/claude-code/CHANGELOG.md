# Changelog

## 0.3.5 — 2026-12-10

### Changed

- The plugin's details give its licence as MIT, as its LICENSE file does.

## 0.3.4 — 2026-12-10

### Changed

- Questions are no longer copied over something you copied while Claude was working. The message at the end of the turn says they weren't copied, and why.

## 0.3.3 — 2026-12-10

### Fixed

- The note of your edits that a session sees at its start quotes each edit's description on one line, shortened when long, so text from your files reads as text.
- Without Python, or without the Command Line Tools, the hooks quietly do nothing, rather than asking to install the tools each time.
- A problem reading Space Command's records no longer makes a session's start report an error.

## 0.3.2 — 2026-12-09

### Fixed

- A numbered list of links, or of commands with a `?` in them, is no longer copied as questions.
- Answers sent from Space Command reach a session started in a subfolder of its project when the session has no name.
- A damaged line in Space Command's record of your edits no longer makes a session's start report an error.
- Checking for answers before each prompt is quicker in long sessions: the session is read only when an answer is waiting.

## 0.3.1 — 2026-12-05

### Changed

- Each time the plugin checks for your edits or your answers, it notes the check in a log on your Mac, beside Space Command's own files, whether or not it found anything. The log holds when it ran, the project folder and the session's id, never what was printed, and keeps 30 days. Nothing is sent anywhere.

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
