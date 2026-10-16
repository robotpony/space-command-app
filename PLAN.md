# Plan

Functionality first. The brochure starts as a teaser, and onboarding waits until the app has been playtested, just before the full launch.

Phases are `##` headings with checkboxes, so Space Command can read this file itself. Design decisions live in `design/README.md`, and architecture in `ARCHITECTURE.md`.

## Phase 1 · Design

- [x] Architecture decisions (`ARCHITECTURE.md`)
- [x] Palette and colour roles
- [x] Dockable panel and tray popover
- [x] Project detail
- [x] Posts, post detail, and new-post composer
- [x] Item actions: complete, priority, snooze, focus, refused and interrupted writes
- [x] Settings and About
- [x] Value prop at the top of the UX sketch
- [x] Clipboard tools: discussed; decisions in `ARCHITECTURE.md`
- [x] Clipboard tab mock: rows for recent copies, before/after preview, suggested transform, capture to `#todo` / `#idea`
- [x] Review Settings: added per-folder and global ignores, Preview, and the command-line helper; moved set-once settings to a new Advanced tab.
- [x] Scope menu: options per tab, Today defined, one-site Posts view
- [ ] Ideas view

## Phase 2 · Build

- [ ] Scaffold `SpaceCommandCore`: parsers and a fixture corpus informed by warped-command's tests. Add build and test commands to `CLAUDE.md`.
- [ ] Verify the editor URL schemes marked "to verify" in `ARCHITECTURE.md` against each editor's current docs.
- [ ] Test the Clipboard tab on a signed build with `EnablePasteboardPrivacyDeveloperPreview` on: both the allowed path and the ⌘V fallback.
- [ ] Prototype the command-line helper on a signed, sandboxed build: install through the save panel, run `hugo server -D`, find `hugo` on the login shell `PATH`.
- [ ] Playtest

## Phase 3 · Brochure site

- [ ] Teaser: value prop and early screenshots. The value prop at the top of the UX sketch is the starting draft.
- [ ] Add the App Store link at launch

## Phase 4 · Onboarding

- [ ] First folder grant, first scan, first suggestions, hotkey suggestion
