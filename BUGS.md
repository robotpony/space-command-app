# Bugs

Working log for issues found in testing. An entry starts under `## Open` with the context: what was found, why it matters, a fix idea, and the files involved. When it's fixed, it moves to `## Fixed`, trimmed to the date, the version, and one line on what changed. The full write-up belongs in `CHANGELOG.md`.

Keep the `## Open` and `## Fixed` headings as they are. They double as completion markers for Space Command's own task-file parser.

## Open

In area order: the panel and its menus, Tasks and focus, projects, Clipboard, then About and Settings.

- **The menu bar mark has one look, and can't be hidden (0.65.3, suggestion).** It's a template glyph in the menu bar's label colour (`docs/design/panel.md` › The menu bar mark stays as it is), always shown. The user (2026-10-18): offer a coloured version, and maybe a choice of two or three, as some apps do, or let it be turned off. Fix idea: Settings › General, "Menu bar icon": **Monochrome** (as now, the default), **Colour** (␣ in Sage and ⌘ in the label colour, no tile or border to start, so it sits like the other glyphs), and **Hidden**. Hidden needs another way in, so offer it only while app mode is on (Dock and ⌘-Tab) or a panel hotkey is set, and say so beside it. The `#p0` dot stays in every visible style. Mock the Colour glyph at menu bar size, in light and dark menu bars and on tinted wallpapers, before building. Files: the status item in `App/`, `Preferences`, `docs/design/panel.md`, `settings.md`.
- **Settings › Clipboard scrolls (0.73.0).** Found by the user, 2026-10-19. The tab's form is taller than the window's cap, so the whole tab scrolls, which the fit-to-content rule (`docs/design/settings.md`, 0.63.1) was meant to stop. Its two lists, Chips (a toggle per transform) and Markdown styles, take their full height, and 0.73.0 added three more rows below them. Fix: put each of those lists in `CappedList`, as the folder list, Not sites, and Hidden already are, so each grows with its rows to a set height (220 pt, like the others) and then scrolls inside itself. The user wants the same everywhere (standing rule, 2026-10-19): any list in Settings that can grow, whether by the user's data or by new features (transforms, styles, editors), is capped. Check the other tabs for any list that isn't capped. Files: `App/Sources/ClipboardTools.swift` (`ClipboardSettings`), `App/Sources/Settings.swift` (`CappedList`, which is `private` today), `docs/design/settings.md`.

## Fixed

- 2026-10-19 (0.70.1): A Claude Code copy got no Unwrap or Unindent, and its bold split word by word. Hard-wrapped rich text now gets Unwrap and Unindent ahead of Markdown, and bold runs split only by spaces merge.
- 2026-10-18 (no change, 0.63.4): code review candidates (2)/(3), menus closing as they open after an app switch, and (7), Settings shrinking to an inner list, were checked and didn't happen: a first click with Finder in front opens the menu and it stays open, and Advanced fits the whole tab with only its Hidden list scrolling.

- 2026-10-19 (0.69.2): A submodule's last commit and activity waited for the next full walk; an event under the parent's `.git/modules/<name>/` now maps to the submodule at `<name>` (a module renamed in `.gitmodules` still waits).
- 2026-10-19 (0.69.1): Snooze didn't toggle; a snoozed item offers Unsnooze, and S toggles both ways. An item snoozed only by its `###` heading offers neither.

- 2026-10-19 (0.68.0): The scope didn't follow you between tabs; there's now one current place, carried across, and a tab with no match shows its All (question 55).
- 2026-10-19 (0.68.0): The scope menu's Tasks/Ideas checks read like a broken toggle; a Show submenu offers Tasks and Ideas, Tasks, Ideas (question 45).
- 2026-10-19 (0.68.0): A second click on the Posts tab did nothing; it steps through Drafts and Published, Drafts, Published, with the same Show submenu.

- 2026-10-19 (0.68.2): Clicking a link in About (Website, Help, Changelog, Privacy) closed it, since it closes like a popover when it loses the keyboard; after a link it now stays open behind the browser until Esc, ⌘W or its button.
- 2026-10-19 (0.68.2): About's blurb was a narrow centred column; it's left-aligned at the Recently added card's width, sharing its left edge.
- 2026-10-19 (0.68.2): Settings › Folders' "Not sites" reads "Sites not treated like projects" (question 47); the `not_sites` key is unchanged.
- 2026-10-19 (0.68.2): The health card's "Active today" row shows the board's eight-week activity bars, on the project's own scale.

- 2026-10-19 (0.67.0): The focus card's item was missing from its own section; it's a row there too, with its `#focus` chip.
- 2026-10-19 (0.67.0): A long copy stopped at 12 lines; the opened preview now scrolls through all of it.
- 2026-10-19 (0.67.0): The Clipboard tab didn't say it watches only while the panel is open; a line under the list and the empty state say so.
- 2026-10-19 (0.67.0): A hard-wrapped list from the terminal got no Unwrap; it does now, and an Unindent chip (common, after the first line, flush) takes out the indent.
- 2026-10-19 (0.67.0): A wholly bold line is read as a heading by the Markdown styles.
- 2026-10-19 (0.67.0): Plain-text copies show in SF Mono.
- 2026-10-19 (0.67.0): Settings › Clipboard turns chips and Markdown styles off, with the transforms' hotkeys beside them.
- 2026-10-19 (no change): The Dock and ⌘-Tab icon didn't follow light and dark mode. Not a bug: on this Mac, Finder's own icon doesn't change either, with the mode or with the icon style set to Dark. Parked; the user cares about the icons inside the app.
- 2026-10-19 (0.66.0): Settings › Tasks › Clear finished items: after 1, 3 or 15 minutes, an hour, the end of the day, or the next day (the default, as before).
- 2026-10-19 (0.66.0): Wiki links showed raw. `[[note]]`, `[[note|alias]]` and `[[note#heading]]` show as their text, a link when the name matches one note in the root; embeds are hidden.
- 2026-10-19 (0.66.0): Clicks on the focus card's header row did nothing; the whole card now takes the click, the offer card too.
- 2026-10-19 (0.66.0): A section whose only item was on the focus card showed as an empty heading; it drops out now.
- 2026-10-19 (0.65.4): After a night, a left-click on the menu bar mark did nothing until the panel was hidden another way (seen since about 2026-10-17). "In front" meant the panel had the keyboard, which goes stale after sleep, so every click only brought an uncovered panel forward. The mark and the hotkey now decide from what's on screen. Not reproduced: confirmed only once a night passes on 0.65.4.
- 2026-10-18 (0.65.1): The About window was cramped at 380 pt; it's 500 pt now, with the blurb keeping its narrower measure.
- 2026-10-18 (0.65.1): A dragged panel jumped back to its edge a while later, when a stray move event (activation, a click elsewhere) docked it. The drop is now decided once, when the button comes up (watched, since the window server moves the panel and the app never sees the mouse-up): within about 40 pt of the left or right edge it docks, anywhere else it stays, and later moves never dock it.
- 2026-10-18 (0.65.1): Queued focus items vanished from Today, which dropped every open focus but the card's. They're rows again, with their `#focus` chip, whatever their age.
- 2026-10-18 (0.64.0): With search open, picking a result and pressing F typed an "f" into the field (S, Space, 0–4 and Return too). A click on a result, or ↓ from the field, now gives the list the keyboard with search left open, so the row keys act on the row; a click in the field or ⌘F hands it back, and Esc goes to the field first, then closes search.
- 2026-10-18 (0.63.5): In app mode, the first tap on a card or row after switching apps did nothing (the focus card, Clipboard and Posts rows: SwiftUI's `onTapGesture`; Buttons and checkboxes were fine). The window server activated the app mid-click, which cancelled the tap. Keeping the panel non-activating fixed the taps, but macOS then wouldn't activate the app at all, so app mode lost its menus. The panel now holds a click that activates the app and replays it whole once the app is active (0.5 s at most), and drops a mouse-up with no mouse-down of its own, the window server's doubled one. Checked with Finder frontmost, in both modes: the focus card, a row checkbox and a group's +, About's badge, and the scope and ⋮ menus.
- 2026-10-18 (0.63.4), from the code review: (1) a site inside a nested project was named from that project's short name ("fugu/exampleSite"), so on Posts it sorted and indented under the wrong site; it's now named from the project's full name ("not-a-chef/themes/fugu/exampleSite"). (4, in part) a click that activated the app in app mode delivered its mouse-up twice; the panel now activates the app after the mouse-up, which ends the doubling at its source, so ClickTarget's guard is gone. (5) Esc could fold the saved focus card state with no card on screen; it now folds only a card or offer you can see. (6) a promotion in an unavailable folder offered a Stop that did nothing; Stop now shows only for an app-side promotion in an available folder. (8) the menus worked out each row's depth by listing every scope again; it's once per menu now. (9) a Not sites change re-detected every folder with microsites off. (10) Not sites globs were rebuilt for every Hugo folder, and the combined list in two places. Also from checking (7): Hidden's rows in their scrolling list had lost the form's trailing buttons.
- 2026-10-18 (0.62.3): About showed, then hid, on the first click of the ␣⌘ badge after launch or after switching apps. A click that activates the app delivered its mouse-up twice (traced with `--trace-windows`: two mouse-ups 5 ms apart), so the badge opened About and then closed it. A click target now acts only on the first mouse-up after its own mouse-down. Checked in app mode and menu bar mode with Finder frontmost.
- 2026-10-18 (0.56.1): Clipboard › Unwrap left leading spaces on an indented paragraph when another line sat at the margin, since it stripped only the indent every line shared. Each paragraph now starts at the margin. List items, quotes and fenced code keep their lines, and so does a block indented four spaces throughout, as Markdown reads code.
- 2026-10-18 (0.52.3): Settings could open behind other windows. Every route (the menu bar menu, ⌘, and Open Settings… in the panel) activates the app, which macOS may decline for a menu bar app; the window is now also put in front regardless, as About is.
- 2026-10-18 (0.52.3): Settings' title changed a moment after a tab switch. It's now set as the tab is picked, in the same update.
- 2026-10-18 (0.50.1): The menu bar icon opened the panel only on the desktop the app started on (seemingly after sleep). Joining every desktop made the panel count as visible everywhere, so a click elsewhere only brought it forward where it was. A click now checks the panel is on this desktop and display, and otherwise brings it here; the Spaces behaviour is also set afresh on wake and on display changes.
- 2026-10-17 (0.36.3): The focus card differed on Clipboard. Its open state was kept per scope, and Clipboard always shows Today's card, so it could disagree with Tasks and Posts. The card now has one open state, kept across launches, so it looks the same on every tab.
- 2026-10-17 (0.36.1): Markdown links showed raw in rows. `[text](url)`, `<url>` and bare URLs now show as their text, underlined, with the URL in a tooltip, and a click on one opens it.
- 2026-10-17 (0.31.2): Posts › a site led with Today's focus. It now leads with that project's own focus card, as Tasks does.
- 2026-10-17 (0.29.1): The ⓘ on a project's health card sat 4 pt right of the + and the sections' →. All three now end at the same 12 pt inset.
- 2026-10-17 (0.23.1): Rows showed raw Markdown. Bold, italic and code spans now render, with their markers hidden.
- 2026-10-17 (0.21.1): A second click on the panel's ␣⌘ mark closes About instead of showing it again.
- 2026-10-17 (0.13.2): The panel stayed in front of full-screen apps. It now follows you across desktops but stays off a full-screen app's Space.
- 2026-10-17 (0.13.0): A vault named like a project was missing from the scope menu. Names two scopes share are now told apart, a vault by "(vault)" and others by their folder.
- 2026-10-17 (0.12.2): A second ⌘F puts search away, as Esc does.
- 2026-10-16 (0.10.1): A folder granted twice (through Debug `--grant` with a reused store) showed every item twice. The index now returns the existing root.
- 2026-10-16 (0.9.1): The panel no longer stays above every other window. It comes to the front when shown, other windows can cover it, and clicking the mark brings a covered panel forward.
