# Writing the changelog

`CHANGELOG.md` is published word for word at space-command.ca/changelog/, so it's written for people who use Space Command, not for us (the user, 2026-10-24). Each entry says what changed for them. Where the change came from and how it's built go in the commit message.

## What goes where

| Goes in | What |
| --- | --- |
| `CHANGELOG.md` | What a user sees, does, or has to redo |
| The commit message | Who asked (the user, the commander), question and T-numbers, `BUGS.md` and `docs/design/` references, how it's built, Debug flags, `tools/`, tests |
| `CLAUDE.md` | Debug flags and developer tools, as now |

## The rules

1. **No provenance.** No "(the user, via the commander, question 14)", T-numbers, `BUGS.md`, or `docs/design/` paths. They go in the commit message.
2. **No developer-only work.** Debug flags, `tools/` scripts, tests, `sc-*` tools, and usage counting stay out. A build with nothing a user would notice gets no entry at all; its version and what it did go in the commit message. The version still bumps, so the top entry can be older than the build (the user, 2026-10-24).
3. **Lead with what the user sees or does.** The first sentence is the change, as they'd meet it. Leave out how it works (window levels, watchers, caches, which view redraws).
4. **A fix names what went wrong for the user,** not its cause: "Squash Done on Today needed a second press", not "the budget's held-back rows refilled the freed slots".
5. **Always say what carries over.** A renamed or moved setting, a new default, a saved choice mapped to a new one, or anything the user has to redo.
6. **Use the names on screen,** as the help pages do: Settings › Tasks › Squash done items, Squash Done, the ⋮. Link the help topic when there is one: `[Finished tasks](/help/tasks/#finished-tasks)`.
7. **Short.** One or two sentences, about 40 words at most. Use sub-bullets only for three or more parts, each led by a short bold label.
8. **Only the minutiae that matter.** A spacing, colour, or wording tweak gets one short line, or joins a "Smaller changes" line with others from the same build.

## Example

Before (0.110.0):

> Settings › General › Show over full-screen apps (the user, via the commander, questions 9–12, T88; docs/design/panel.md › Full-screen apps: set once, left to macOS). The panel lives on your desktops. Its Spaces behaviour is set once at launch and left to macOS, which keeps it off full-screen apps' Spaces with no flash and no late return. Gone with it: the watch on every Space change …

After:

> ### Removed
> - Settings › General › Show over full-screen apps. The panel now stays off full-screen apps.
>
> ### Changed
> - Opening the panel over a full-screen app (the hotkey, the menu bar mark, or Show Panel) shows it there until you move to another Space or hide it.

## Sections and versions

These are unchanged: `### Added`, `### Changed`, `### Fixed` and `### Removed`, with the versioning rules in `CLAUDE.md` › Versioning. Once the app is released on the site, the page lists releases rather than builds, and changes undone before a release are merged into where they ended up.
