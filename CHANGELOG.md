# Changelog

Space Command's changes, newest first. Versions are `major.minor.patch`, pre-1.0.

## 0.1.0 — 2026-10-16

### Added

- `SpaceCommandCore`, the pure Swift core, as a Swift package with Swift Testing tests and a fixture corpus.
- Tags: found at the start of a line or after a space, never inside fenced code, inline code or front-matter. `#123`, URL fragments and wiki-link headings aren't tags. The vocabulary includes plural aliases (`#todos`, `#ideas`, ...) and `#principle`.
- Parsers for every task source: tagged headings and the items under them, tagged lines (strike-through counts as done), `PLAN.md` phases, `checkbox-list` and `header-report` task files, front-matter (YAML and TOML), and custom formats from `.spacecommand.toml` (a glob to a shape, or a regex with named groups).
- Mutations as text in, text out: complete and reopen, priority, snooze, focus, Make a Task, and the `draft:` and `reviewed:` front-matter keys. Completing writes no date. Line endings, the BOM and the final newline are kept exactly.
- Anchors and the location cascade: same text under the same heading, same text anywhere, same neighbours, then a tie-break or a refusal with the candidates.
- The model: `Item`, `Project`, `Anchor`, `HealthSignal`.
- `sc-snapshot` and `tools/snapshot-diff.py`, to compare Core's reading of a folder with warped-command's.
