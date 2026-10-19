# Design log

UX principles, palette, and mocks for Space Command. Mocks are static HTML in `mocks/`; open them in a browser. Git history is the record of how they evolved.

## Mocks

- `mocks/type-alternates.html`: the font tuning pass. The sketch's panel, tray and refused rows in five typeface pairings side by side, sizes unchanged, built from the sketch's own stylesheet and templates. Open it in Safari: Chrome can't reach SF Mono or SF Pro Rounded, so there the mocks' file names have always been Menlo.
- `mocks/space-command-ux.html`: palette and colour roles, the dockable panel, project detail, posts, item actions (complete, priority, snooze, focus, refused and interrupted writes), Settings, and About, each in dark and light, plus Ideas, the Projects board, and onboarding. Designs set aside for now (the tray popover, 2026-10-16) sit under "Out of scope for now" near the end. The page opens with the value prop for reviewers and ends with a "How this got made" summary (prompts, sessions, tokens, versions), refreshed on each update.
- `playtest.md`: the checklist of decisions to try in the running app, ticked as each one is tried.
- `mocks/header-alternates.html`: the panel header at its real width in four layouts, with the room left for the scope name (B was picked, 2026-10-17).
- `mocks/tab-merge.html`: fewer tabs, live: today's five, four with Ideas as a filter in Tasks, and three with Projects in Tasks too (a playtest, 2026-10-17).
- `mocks/markdown-forms.html`: the Markdown chip's forms (headings, bullets, emphasis, links), live: A, a forms line under the chips whose values step on click, or B, the chip cycling named styles.
- `mocks/posts-published.html`: published posts set apart from drafts, before and after (a hollow Sage ring for a draft, a filled Oak dot for published, "Recent" renamed "Published"), at the 0.36.2 type scale.
- `mocks/licence.html`: licensing, proposed 2026-10-19: Settings › Licence (Demo, Licensed, Beta), the email's link, the demo's limit in three candidates (B, five projects, recommended), About's line, the buy, thank-you and Find My Key pages, and beta banners. Design in `licensing/proposal.md`.
- `mocks/privacy.html`: the site's privacy page, deployed beside the teaser.
- `mocks/app-icon.html`: four app icon directions for the Dock and ⌘-Tab (Sage, Charcoal, Charcoal with the stripe, the docked panel), each at 256 down to 16 px and in light and dark switcher strips (2026-10-18); B, Charcoal, chosen the same day. Round 2 (after the Dock looked wrong): B2 bigger and balanced, B3 warm charcoal with a Sage glow, B4 Paper. Chosen: B2 in dark, B4 in light. `mark-light.svg` and `mark-dark.svg` beside it are the two marks; `favicon.svg` switches between them with the system.
- `mocks/teaser-site.html`: the teaser page for space-command.ca, linked from the sketch's Teaser site section, and the page `/deploy` ships. `favicon.svg`, `favicon-32.png`, `apple-touch-icon.png` and `favicon.ico` (16, 32 and 48px) beside it are the site's icons: the ␣⌘ mark as the app icon draws it, Paper in light mode and Charcoal in dark (white on Sage until 2026-10-18), drawn as paths; the PNG and ICO fallbacks, which can't switch, are Charcoal.

## Areas

One file per area, so each stays short enough to read whole:

- [`panel.md`](panel.md): the panel's shell, header, tabs, scope menu, search and hiding
- [`focus.md`](focus.md): the focus card, the daily prompt, and moving and finishing a focus
- [`tasks.md`](tasks.md): the Tasks tab, Today, rows and item actions
- [`ideas.md`](ideas.md), [`posts.md`](posts.md), [`projects.md`](projects.md), [`clipboard.md`](clipboard.md): the other tabs
- [`settings.md`](settings.md): Settings, About, adding folders, onboarding and updates
- [`writes.md`](writes.md): refused and interrupted writes, with the wording for each refusal
- [`motion.md`](motion.md): motion rules and moments
- [`site.md`](site.md): the teaser site and privacy page
- [`playtest.md`](playtest.md): decisions to try in the running app
- [`licensing/`](licensing/README.md): buying, the licence key, the demo's limit and beta builds (Phase 18): the proposal in `licensing/proposal.md`, its build order in `licensing/plan.md`
- [`obsidian-command.md`](obsidian-command.md): the optional Obsidian helper, cut down from warped-command
- [`warped-command-snapshot.md`](warped-command-snapshot.md): diffing against warped-command (retired 2026-10-19)

Architecture lives in [`../architecture.md`](../architecture.md), and the work queue in `PLAN.md` at the repo root.

## Look

- **Palette:** warm charcoal (Base `#292520`, Surface `#322d27`, Overlay `#3c3731`, Text `#e5c7a9`) with a derived warm-paper light mode. Light mode keeps the same hues, darkened for contrast.
- **Colour roles:** accents carry meaning, never decoration.
  - Leaf: `#focus` only, once per screen (glow on the focus card).
  - Terracotta: `#p0`, errors, refused writes.
  - Clay: `#p1`.
  - Amber: `#p2`, stale projects, doc drift.
  - Moss: done, progress, healthy.
  - Oak: quiet "ok" states, published posts.
  - Sage: the ␣⌘ mark, `#idea`, app suggestions and inferences, focus rings.
- **No off-palette brand colour.** The mark is `␣⌘` as the app icon draws it: Paper in light mode (␣ in Sage `#0d7895`, ⌘ in charcoal) and Charcoal in dark (␣ in Sage `#1398b9`, ⌘ in cream), drawn as paths in `mocks/mark-light.svg` and `mark-dark.svg`, with `mocks/favicon.svg` switching between them with the system (white on Sage until 2026-10-18). Every page and mock shows it through `favicon.svg`, so one file updates them all. Every mock uses that file for the mark, and the menu bar uses its glyph paths alone at 24×14 pt, with ␣ moved 2.5 units closer to ⌘ and lighter strokes (2.6 and 2.0 instead of 3.6 and 2.6), drawn in the label colour with the Terracotta dot beside it as one image.
- **Type:** SF Pro Rounded for UI, SF Mono for file names. No serif. Picked 2026-10-16 from `mocks/type-alternates.html` (B), at the existing sizes; both are system fonts, so nothing is bundled. In the mocks, the app examples use `--app` (SF Pro Rounded) and the page chrome keeps `--ui` (SF Pro). The teaser site tried its headings in SF Pro Rounded and went back to SF Pro (2026-10-16); only its app examples use Rounded.
- **Solid charcoal, not Liquid Glass.** The panel and popover are opaque. It should feel like an anchor, not a toy.
- **Affordances have a floor.** Every control glyph (the ▾ scope chevron, ▶/■ preview, +, −, ‹ back, ⓘ) is drawn at least 12px, in Dim rather than Faint at rest, with a hit area of at least 24×24. The ▾ is a drawn chevron, the same shape everywhere. Native Settings keeps AppKit's own control sizes.

## Terms

- **Terms (decided 2026-10-17).** A *granted folder* (a root in the code, like `~/projects`) is where the app may look; it's not a project but a handy way to add many. A *project* is a repo (git), a vault (an Obsidian project), or a plain collection of files the user marks as one. A granted folder that is itself a repo or vault is a project. *Loose items* are tasks in a granted folder that sit outside every project; they're their own kind of project, since that's how work often starts. Each granted folder's loose items get a Tasks scope entry and a daily focus prompt like any project (decided 2026-10-17). A *group* is how Tasks gathers items: one per project, plus one per granted folder for its loose items. Granted folders never appear in the scope menu.

## Principles

- **Don't restate what's visible.** No counts, labels, or summaries for things already on screen.
- **Show, don't hide.** The dockable panel has no disclosure triangles or collapsed groups; everything in scope is visible. If hiding is needed later, it comes in another form (scope, search, snooze), not rollups.
- **Suggestions** (e.g. "looks like a project") are dashed Sage cards. Click to see why the app thinks so and the choices (Not Now, Treat as Project).
- **Quiet at rest, detail on click.** A status row is one short phrase. Clicking it expands it in place to show the evidence and the choices as plain Sage text links. No buttons at rest. Right-click offers the same choices directly. Writes (like Mark reviewed) are never a single accidental click on the row itself. The focus card follows the same pattern: just the task at rest, its project and source on click.
- **One item shape everywhere.** The task text takes the full width, tags sit inline as chips where they were written ("Call the #bank about it" keeps its word; trailing tags still end the line; chips wrap with the text and never break inside, keep the text's line height, and wrap together with the word before them; accepted 2026-10-16), and context (project, source) goes on a faint line underneath, never in a side column.
- **Show, don't tell. Reduce visual noise.** Make the thing itself the control instead of adding a labelled button, and let colour and shape carry state instead of explanatory text. Before adding a button, label, or caption, check whether the element can carry it, or whether it belongs in ⓘ or a right-click menu.
- **Measure: 8–12 words a line for ad copy, 12–14 for deeper prose.** Shorter reads choppy; longer reads slowly. Set widths in `ch` to land there, and let `text-wrap:pretty` keep a lone word off the last line.
- **The top section stands out.** Focus has its glow; the most important card below it gets the raised background; everything else sits on the plain surface.
- **Daily view vs. setup details.** Metadata you need once (folder path, why it was detected, where files open, why a tag is linked) lives in the ⓘ popover, not in the header or footer. A tag link is still visible in the view through the "Tagged #tag" section heading.
- **Button order (Apple HIG).** The primary action is trailing (far right) and is the default. Cancel, or the dismiss choice, sits immediately to its left. Alternatives go further left. Choice rows are right-aligned in the same order, with the primary in Sage and the rest dim. Labels are specific verbs for the outcome (Publish, Create Draft, Mark Reviewed), never OK.
- **Menu order (Apple HIG, decided 2026-10-18).** Every menu goes by use and group, never alphabetically: the most-used items first, related items grouped with separators, Settings… in its own group, About and Help together, Quit last (the mark's and ⋮ menus are spelled out in `settings.md` › Menu order). **A choice of one among several** (the Tasks/Ideas filter, Posts' drafts filter) is a group or a submenu (**Show ›**) of mutually exclusive items with the current one checked, never independent checkboxes. The default and most-used choice comes first, the order matches the tab's click cycle, and each label is specific ("Tasks and Ideas", not "Both"). **Standing rule:** whenever a menu gains, loses or renames an item, re-check the whole menu's order and groups against this, rather than slotting the item in. **Settled in the HIG pass (2026-10-19, questions 78–83):** a destructive choice is never the primary (the interrupted-write card's primary is Keep File); Search lives in Edit › Find, as the HIG has it; a priority list keeps its natural order (`#p0` first, None after a separator), since it isn't a default-first choice; Focus sits right after Complete in a row's menu (focus first; to be backed by usage data, question 86); an undoable clear (Clear Clipboard History) may stay with its tab's items rather than last; and a list of names, like Open With's other apps, is sorted A–Z, as the Finder does: "never alphabetical" is about commands.
- **Dates are friendly and configurable.** Default format is `Sep 4th, 2026` (abbreviated month, ordinal day, year). A date is shown one way, never both: relative inside a window (`3 days ago`, `2 weeks ago`), absolute outside it (`posts (Sep 14th, 2026)`). Same rule in lists and detail views. The setting is "Relative within N days" (default 30) or "Always absolute". Clicking a date toggles it between the two forms (click to reveal, like everything else). Settings offers a few presets: `Sep 4th, 2026` (default), `4 September 2026`, `2026-09-04`, and the system format. Front-matter dates are shown as what they mean ("Reviewed Sep 4th, 2026"), never as `updated: 2026-09-04`. Ordinal suffixes need `NumberFormatter`'s `.ordinal` style (English only); other locales fall back to the system format. As built (0.7.0): the window choices are 7, 14, 30, 60 or 90 days, or Always absolute.
- **Click to reveal.** Anything abbreviated or summarised (a relative date, a status phrase, a focus card's source) shows its full form when clicked, and clicking again puts it back. Hover is never the only way to see something. A dotted underline on hover marks what can be revealed (as built, 0.6.1).
- **Dates, as built (0.6.1).** `Sep` is the abbreviation in every English region, though en_CA's own form is `Sept.`. The long form is `4 September 2026` and ISO is `2026-09-04`. Non-English locales fall back to the system's date format for the ordinal style. Relative wording counts by calendar day, so late last night reads as yesterday: today, yesterday, tomorrow, then `3 days ago` and `in 3 days`; weeks under 30 days, months under a year, then years. With the default 30-day window, months and years only appear when an older date is clicked to reveal. Accepted by the user 2026-10-16.
- **Context, then the wider view.** Recent finished work stays visible long enough to give you context, then gets out of the way so the wider view stays readable. Weigh new views against both.
- **Prose is read; metadata is scanned (decided 2026-10-17).** Words someone reads as a sentence (a draft's `working_on:` note, a post's intro) are set at 12 pt, a step under the 13 pt row title, in Dim. Metadata you glance at (section, date, file name) stays at 10.5 pt. Found on Posts, where draft notes at the meta size were hard to read; the same goes for any prose line under a row.
- **One type scale for the panel (decided 2026-10-17, to try).** The panel had drifted to ten UI sizes (9 to 16 pt) and five mono sizes, and Clipboard read small and tight. Five steps now, on every tab: **Title** 16 semibold (the header's scope title); **Body** 13 (every row's main text: tasks, ideas, posts, board names, clipboard copies, the Add as Item field, and the clipboard preview); **Prose** 12 (sentences under a row: draft notes, post intros, health evidence); **Control** 12 medium (chips, text buttons like Add as Item, Copy, Hide, Leave Out, and section labels); **Meta** 11 (ages, dates, file names, kinds), up from 10.5 everywhere. Mono sits one step under the text beside it: 12 by body, 11 by meta. The 9 pt preview label goes, since the Sage edge marks the preview. About keeps its own sizes. Clipboard's spacing opens up with it: rows 8 pt top and bottom, 3 pt from text to meta, chips 8×4 pt padding and 6 pt apart, the preview 12×10 pt padding with lines about 1.35× the size (4 pt extra at 13 pt), and 10 pt between the chips, preview and buttons. The panel grows a little longer everywhere; the bottom fade (0.32.1; 44 pt and reaching the panel's bottom edge since 0.45.1, confirmed on real lists 2026-10-17) covers cut-off cards.
- **The type scale, as built (0.36.2).** `Typeface` has the roles `.title()`, `.body()`, `.prose()`, `.control()` and `.meta()`, plus `.code(byMeta:)` for mono, and the panel has no raw sizes left (About keeps its own). Calls the spec didn't make: small-capitals labels (FOCUS, and the Since list's DONE and NEW) are meta 11 bold, since capitals at 12 medium looked loud; tag chips in rows are control 12; messages under rows (refusals, the focus confirmation, "Create it, with this task?") are prose 12; popovers (Project Info, Site Info) are prose, with meta for context lines. Clipboard's preview lost its "Original" label. To check in use: whether tag chips at 12 are too big beside 13 pt text.
- **Simple over clever.** Search may be enough filtering; add more only when it isn't.

## Open

- Onboarding inside the panel (a Sage card per step) once the app has been reviewed; the welcome window comes first.
- Per-project clipboard: keep saved clips with a project, for reuse later. This reverses a v1 decision (history is in memory only, cleared on quit, and the tab is "not a clipboard manager"), so it needs its own pass: where clips live (app-side or in the repo), what's sensitive, and how a clip finds its project. Future, not v1. #idea
- Double-click a row to open its file: decided 2026-10-17 for every row, to playtest (`tasks.md` › Double-click opens).

- Resizable panel: let the panel's width be dragged from its inner edge, the one away from the screen edge, and remember the width per Mac. A wider panel helps with long task text, post intros and file names. Questions to settle: the minimum width (the header has to fit the scope title, five tabs and the ⋮), whether there's a maximum, and whether the slide-in animation changes. Future (2026-10-16). #idea
