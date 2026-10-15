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
- [ ] Clipboard tools (discuss first): likely needs its own view (before/after preview, pick a transform, copy), not just the hotkey, Services menu, and Settings rows. Decide its place in the panel and what it configures.
- [ ] Review Settings: walk the six tabs against real use, and trim or regroup.
- [ ] Ideas view

## Phase 2 · Build

- [ ] Scaffold `SpaceCommandCore`: parsers and a fixture corpus informed by warped-command's tests. Add build and test commands to `CLAUDE.md`.
- [ ] Playtest

## Phase 3 · Brochure site

- [ ] Teaser: value prop and early screenshots. The value prop at the top of the UX sketch is the starting draft.
- [ ] Add the App Store link at launch

## Phase 4 · Onboarding

- [ ] First folder grant, first scan, first suggestions, hotkey suggestion
