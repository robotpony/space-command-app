# Design

UX principles, palette, and mocks for Space Command. Mocks are static HTML in `mocks/`; open them in a browser. Git history is the record of how they evolved.

## Mocks

- `mocks/space-command-ux.html`: palette and colour roles, the dockable panel, the tray popover, project detail, posts, item actions (complete, priority, snooze, focus, refused and interrupted writes), Settings, and About, each in dark and light. The page opens with the value prop for reviewers and ends with a "How this got made" summary (prompts, sessions, tokens, versions), refreshed on each update.

## Decided so far

- **Palette:** warm charcoal (Base `#292520`, Surface `#322d27`, Overlay `#3c3731`, Text `#e5c7a9`) with a derived warm-paper light mode. Light mode keeps the same hues, darkened for contrast.
- **Colour roles:** accents carry meaning, never decoration.
  - Leaf: `#focus` only, once per screen (glow on the focus card).
  - Terracotta: `#p0`, errors, refused writes.
  - Clay: `#p1`.
  - Amber: `#p2`, stale projects, doc drift.
  - Moss: done, progress, healthy.
  - Oak: quiet "ok" states, published posts.
  - Sage: the ␣⌘ mark, `#idea`, app suggestions and inferences, focus rings.
- **No off-palette brand colour.** The mark is white `␣⌘` on Sage, in SF Mono.
- **Type:** SF Pro for UI, SF Mono for file names and the mark. No serif.
- **Focus is most important.** When a scope has a `#focus` item, its focus card is the first thing under the header (panel, popover, project detail). No `#focus`, no card. A focus item isn't repeated in the lists below.
- **Search is hidden until ⌘F.** It slides in under the header and Esc puts it away. Every view has it (scoped to that view), and none shows it at rest.
- **Panel:** opens on a "Today" scope, grouped by project. Focus card, then a thin progress line ("3 / 9": progress through what's in scope, not tied to the day), then project groups with a health dot and name. Sections show their source file in mono; clicking it opens the file. No counts or summary footer: you can see the items.
- **Don't restate what's visible.** No counts, labels, or summaries for things already on screen.
- **Show, don't hide.** The dockable panel has no disclosure triangles or collapsed groups; everything in scope is visible. If hiding is needed later, it comes in another form (scope, search, snooze), not rollups.
- **Suggestions** (e.g. "looks like a project") are dashed Sage cards. Click to see why the app thinks so and the choices (Not Now, Treat as Project).
- **Quiet at rest, detail on click.** A status row is one short phrase. Clicking it expands it in place to show the evidence and the choices as plain Sage text links. No buttons at rest. Right-click offers the same choices directly. Writes (like Mark reviewed) are never a single accidental click on the row itself. The focus card follows the same pattern: just the task at rest, its project and source on click.
- **Solid charcoal, not Liquid Glass.** The panel and popover are opaque. It should feel like an anchor, not a toy.
- **Tray popover:** a flat glance across all projects: focus, the next few items by priority, and one "needs a look" health row. No footer: counts live in the panel, and the panel hotkey lives in Settings. The menu-bar badge counts `#p0` only.
- **One item shape everywhere.** The task text takes the full width, tags sit inline at the end of the text, and context (project, source) goes on a faint line underneath, never in a side column.
- **Show, don't tell. Reduce visual noise.** Make the thing itself the control instead of adding a labelled button, and let colour and shape carry state instead of explanatory text. Before adding a button, label, or caption, check whether the element can carry it, or whether it belongs in ⓘ or a right-click menu.
- **Project detail:** the header is just ‹ back, the project name, and ⓘ. Clicking the name opens the project in its resolved editor; right-click offers Open in…, Open With, Show in Finder, and Project Info. The project's focus card comes first, then health on a raised card (its own background). Its ⌘F search covers just this project, which can hold hundreds of tasks. Health is shown as short phrases: "Active" (Moss), "README.md may be out of date" (Amber), "No LICENSE or CHANGELOG.md" (Sage). Each expands on click (see above). Tasks group by where they live: `PLAN.md` phases with progress (current phase's items listed), task files by section, then "Tagged #tag" items from elsewhere with their source underneath.
- **The top section stands out.** Focus has its glow; the most important card below it gets the raised background; everything else sits on the plain surface.
- **Daily view vs. setup details.** Metadata you need once (folder path, why it was detected, where files open, why a tag is linked) lives in the ⓘ popover, not in the header or footer. A tag link is still visible in the view through the "Tagged #tag" section heading.
- **Posts:** the Posts tab covers every Hugo site you've turned on, one card per site: Drafts, then the 3 most recent posts (a setting), with a quiet More for older ones. Each post is its title over `section (3 days ago)`. A Sage dot means draft, an Oak dot means published; no labels. Clicking a post shows its opening section (the intro, in italics), not front-matter, plus Read, Preview and Publish (drafts) or Read and View on site (published). Preview starts `hugo server -D` for that site through the command-line helper (if it isn't already running) and opens the post's local URL; the server stops on quit. Each site header also has a tape-deck control beside **+**: a faint ▶ starts that site's server without picking a post. While it comes up the dot pulses quickly; then the port shows in Sage beside a slowly pulsing dot (`● :1313`; still under Reduce Motion), with ■ to stop. Clicking the port opens the preview. **+** on a site header starts a post in place: a title, then "Create in" with the site's sections (from `archetypes/`). Nothing else at rest: no path, no date (it's set to the creation time and shown on the post afterwards). The one real button is Create draft.
- **Post detail (Read):** the post as it reads, rendered, not as Markdown: intro, images, headings, lists. Front-matter is shown as what it is: the status dot and the date, with no repeated title. The title opens the file in your editor; a globe icon opens the live page for published posts; ⓘ holds the file path and other front-matter. Unpublish lives in the right-click menu.
- **Front-matter is never shown as Markdown** in views.
- **Single file or folder (new posts):** follows the section's habit, so mixed sites just work. Clicking "Create in" reveals the file it will make and a Folder / Single file switch for this post. The site's ⓘ holds the default ("Match each section", always folders, always single files) and the Recent count. After creation, the path lives in the post's ⓘ.
- **Button order (Apple HIG).** The primary action is trailing (far right) and is the default. Cancel, or the dismiss choice, sits immediately to its left. Alternatives go further left. Choice rows are right-aligned in the same order, with the primary in Sage and the rest dim. Labels are specific verbs for the outcome (Publish, Create Draft, Mark Reviewed), never OK.
- **Clipboard tab:** the fifth tab, set apart from the four file views by a divider, with no scope menu and no search (it holds a handful of rows). The focus card still leads. Rows are the last few text copies, newest first: the copy itself (two lines, mono when it looks like code or terminal output), then its age and, in Sage, what the app noticed ("Hard-wrapped Markdown", "Shell prompts", "Rich text with a link"). Details in `ARCHITECTURE.md`.
- **Clipboard row, opened:** transform chips for this copy only, with the suggested one already on, then the result in a preview with a Sage edge. Clicking the preview shows the original. Nothing changes until Copy, which writes plain, HTML and rich text at once. Markdown and Plain are either-or; clean-up transforms combine with either. Verbatim (line art, terminal output, code examples) keeps every space and character, so it excludes Unwrap, Plain and Typography. Add as Item (the alternative, left of Copy) turns the copy into a `#todo` or `#idea` in the file used last; clicking the file picks another.
- **Clipboard without access:** when macOS asks before apps read the clipboard, a dashed Sage card says "⌘V to bring in your new copy". The tab never reads on its own.
- **Dates are friendly and configurable.** Default format is `Sep 4th, 2026` (abbreviated month, ordinal day, year). A date is shown one way, never both: relative inside a window (`3 days ago`, `2 weeks ago`), absolute outside it (`posts (Sep 14th, 2026)`). Same rule in lists and detail views. The setting is "Relative within N days" (default 30) or "Always absolute". Clicking a date toggles it between the two forms (click to reveal, like everything else). Settings offers a few presets: `Sep 4th, 2026` (default), `4 September 2026`, `2026-09-04`, and the system format. Front-matter dates are shown as what they mean ("Reviewed Sep 4th, 2026"), never as `updated: 2026-09-04`. Ordinal suffixes need `NumberFormatter`'s `.ordinal` style (English only); other locales fall back to the system format.
- **Click to reveal.** Anything abbreviated or summarised (a relative date, a status phrase, a focus card's source) shows its full form when clicked, and clicking again puts it back. Hover is never the only way to see something.
- **Item actions: the box is the control.** Clicking it completes the item (`[x]` or `#todone`, matching the source). Completed items stay in place, struck through, until you leave the view, so undoing a misclick takes one more click. ⌘Z undoes the last write while the panel is key. No toast or "Undo" bar.
- **Row actions on click.** An expanded item shows a tier strip (`p0`–`p4`) and Snooze and Focus, with Focus trailing as the primary action. Clicking a tier sets it, and clicking the current tier clears it. Nothing restates the source: the section heading already shows the file, and clicking it opens the file.
- **Snooze hides.** A snoozed item leaves Today and the tray. It stays in project detail, dimmed, and is unsnoozed from its row.
- **Moving focus asks first.** It's the only item action that confirms, because it changes two lines (possibly in two files). The confirmation names the item it replaces. Both lines are journalled as one change, so ⌘Z undoes both.
- **Refused writes are shown on the row, in Terracotta.** "No longer in TODO.md. Nothing was changed." with Open TODO.md. If an item matches several lines, the row lists them by line number and section to pick from, plus Cancel.
- **Keys are taught by the right-click menu**, not shown on rows: Space completes, 0–4 set priority, F focuses, S snoozes, Return opens. Arrow keys move between items.
- **Interrupted writes:** on launch, an unfinished journal entry shows as a Terracotta card under the focus card: "TODO.md may be half-written", then Open TODO.md, Keep File, and Restore Original.
- **Settings is the native window.** Toolbar tabs (General, Folders, Open In, Tasks, Posts, Shortcuts, Advanced) with plain grouped rows, system greys, and Sage as the accent. It doesn't use the charcoal palette: it's system UI. Inferred values are marked in Sage ("Detected" beside the code editor), and a hotkey suggestion is a Sage "Use ⌃⌥Space" beside an empty recorder. Nothing is bound until it's clicked.
- **Folders tab:** granted roots as a list (+/−). A root with a `.spacecommand.toml` shows it in Sage; clicking it opens the file. Evicted cloud files are counted in Amber. Selecting a root shows its ignored folders (+/−), saved in its `.spacecommand.toml`; a root without one says that adding an ignore creates it. Submodules found in `.gitmodules` show as a Sage "Ignore" suggestion. Nothing else: Folders is about which folders, and what each one skips.
- **Advanced tab:** what you set once. "Ignored in every folder" (dot folders, `node_modules`, `.build`, `DerivedData`) and the Honour `.gitignore` switch; Hidden, where suggestions, ignored health checks and unlinked tags can be brought back; the command-line helper (installed or not, with Install…); and Rebuild Index, since the index is a disposable cache.
- **General › Health:** "Docs may be out of date" after N days of activity (default 30), the doc-drift threshold.
- **Shortcuts › Clipboard:** a recorder for each of the five transforms (Unwrap, Markdown, Plain, Verbatim, Typography), all unbound. Each also appears in the Services menu. Up for review: some may not earn a hotkey.
- **Preview command:** Posts › Defaults holds it (`hugo server -D`), and a site's ⓘ can override it.
- **About is the app's own window**, in its palette: the mark, name, version (click to copy), a one-line privacy promise, What's New from the top CHANGELOG entry, links (Website, Changelog, Privacy), and Acknowledgements as one line that opens in place. Settings and About are reached from the menu bar icon's right-click menu. ⌘, also opens Settings.
- **Adding folders:** onboarding grants the first roots, and Settings › Folders manages them afterwards. Dropping a folder on the panel or the menu bar icon adds it too (a drop grants sandbox access). The open panel starts at `~`. The app can't look around the home folder before access is granted, so it can't pre-suggest `~/projects`.
- **Simple over clever.** Search may be enough filtering; add more only when it isn't.

## Next

The work queue lives in `PLAN.md` at the repo root.

## Open

- Live URLs for View on site: built from the site's `baseURL` and permalink config, without running `hugo`. Needs checking against real sites.

