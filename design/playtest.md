# Playtest checklist

Decisions to try in the running app before they're settled. Tick one once it's been tried, and note what changed. Findings that are bugs go in `BUGS.md`; design changes go in `README.md` here.

## Waiting on the tabs

- [ ] Undo refusal out of view: the app switches to the row's view. If the jump feels abrupt or loses your place, try showing the refusal where you are, naming the file, with a way to go to the row. Needs the Tasks tab (Phase 7).
- [ ] Roll-off after a day: finished items fade from Today and the tray a day after they're first seen done. If that's wrong, try a few days, the end of the next working day, or the project's own pace.
- [ ] Live URLs for View on site: built from the site's `baseURL` and permalink config, without running `hugo`. Check them against real sites. Needs the Posts tab (Phase 11).
- [ ] "Review Complete" on project review: check that the name reads well. Needs the Projects tab (Phase 12).
- [ ] Menu bar click default: does a click on the mark more often want the tray's Today drop-down or the panel? The answer sets the default for the click setting (Future in `PLAN.md`). Waits for the tray, which is out of scope for now (Future in `PLAN.md`).
- [ ] Clipboard hotkeys: which transforms get a default, and whether ⌘V should paste the barest form (plain). Needs the Clipboard tab (Phase 13).

## Ready now

- [ ] Clicking the menu bar mark while the panel is open hides the panel; the next click opens the tray.
