# Design

UX principles, palette, and mocks for Space Command. Mocks are static HTML in `mocks/`; open them in a browser. Git history is the record of how they evolved.

## Mocks

- `mocks/type-alternates.html`: the font tuning pass. The sketch's panel, tray and refused rows in five typeface pairings side by side, sizes unchanged, built from the sketch's own stylesheet and templates. Open it in Safari: Chrome can't reach SF Mono or SF Pro Rounded, so there the mocks' file names have always been Menlo.
- `mocks/space-command-ux.html`: palette and colour roles, the dockable panel, the tray popover, project detail, posts, item actions (complete, priority, snooze, focus, refused and interrupted writes), Settings, and About, each in dark and light, plus Ideas, the Projects board, and onboarding. The page opens with the value prop for reviewers and ends with a "How this got made" summary (prompts, sessions, tokens, versions), refreshed on each update.
- `mocks/teaser-site.html`: the teaser page for space-command.ca, linked from the sketch's Teaser site section, and the page `/deploy` ships. `favicon.svg`, `favicon-32.png`, `apple-touch-icon.png` and `favicon.ico` (16, 32 and 48px) beside it are the site's icons: the ␣⌘ mark, white on the bright Sage, drawn as paths.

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
- **No off-palette brand colour.** The mark is white `␣⌘` on Sage, drawn as paths in `mocks/favicon.svg`. Every mock uses that file for the mark, and the menu bar uses its glyph paths alone at 24×14 pt, with ␣ moved 2.5 units closer to ⌘ and lighter strokes (2.6 and 2.0 instead of 3.6 and 2.6), drawn in the label colour with the Terracotta dot beside it as one image.
- **Type:** SF Pro Rounded for UI, SF Mono for file names. No serif. Picked 2026-10-16 from `mocks/type-alternates.html` (B), at the existing sizes; both are system fonts, so nothing is bundled. In the mocks, the app examples use `--app` (SF Pro Rounded) and the page chrome keeps `--ui` (SF Pro). The teaser site tried its headings in SF Pro Rounded and went back to SF Pro (2026-10-16); only its app examples use Rounded.
- **Focus is most important.** When a scope has a `#focus` item, its focus card is the first thing under the header (panel, popover, project detail). No `#focus`, no card. A focus item isn't repeated in the lists below.
- **Search is hidden until ⌘F.** It slides in under the header and Esc puts it away. Every view has it (scoped to that view), and none shows it at rest.
- **Panel:** opens on a "Today" scope, grouped by project. Focus card, then a thin progress line ("3 / 9": progress through what's in scope, not tied to the day), then project groups with a health dot and name. Sections show their source file in mono; clicking it opens the file. No counts or summary footer: you can see the items.
- **Don't restate what's visible.** No counts, labels, or summaries for things already on screen.
- **The title is the scope menu.** Its options depend on the tab, and picking one narrows the tab to it. Tasks: Today, All tasks, then each project. Ideas: All ideas, then each group (a project, an unlinked tag, or a vault). Posts: All sites, then each site. Projects: All projects, then each watched folder. "All" always names what it's all of. The Clipboard tab has none. The first two options get ⌘1 and ⌘2.
- **Tab bar, as built (0.6.0).** The scope menu is a native `NSMenu`, with checkmarks and ⌘1 and ⌘2 shown against the first two options, not a palette-styled menu. Each tab remembers its own scope while the app runs; nothing is persisted. Switching tabs closes search and clears the query. ⌘F does nothing on Clipboard. The tab icons are SF Symbols (`checkmark.square`, `lightbulb`, `doc.text`, `folder`, `clipboard`), not the mock's hand-drawn SVGs. For now the scope menus list only the fixed options (Today, All tasks, All ideas, All sites, All projects); the per-project, per-site and per-folder entries arrive with each tab's content.
- **Today** is your `#focus`, `#p0` and `#p1`, and items in files changed in the last two days. Snoozed items stay out. To be checked in playtesting.
- **Posts scope:** All sites is the summary (each site's drafts, then its 3 most recent posts), so it stays small however big a site gets. One site (from the menu, the site's name, or More) shows every post: drafts, then by year, newest first, each post with its section. Under a year heading, dates drop the year ("Mar 18th"). A row of years at the top jumps through a long archive, and ⌘F searches just that site. The play/stop control and **+** sit on the right of that row.
- **Show, don't hide.** The dockable panel has no disclosure triangles or collapsed groups; everything in scope is visible. If hiding is needed later, it comes in another form (scope, search, snooze), not rollups.
- **Suggestions** (e.g. "looks like a project") are dashed Sage cards. Click to see why the app thinks so and the choices (Not Now, Treat as Project).
- **Quiet at rest, detail on click.** A status row is one short phrase. Clicking it expands it in place to show the evidence and the choices as plain Sage text links. No buttons at rest. Right-click offers the same choices directly. Writes (like Mark reviewed) are never a single accidental click on the row itself. The focus card follows the same pattern: just the task at rest, its project and source on click.
- **Solid charcoal, not Liquid Glass.** The panel and popover are opaque. It should feel like an anchor, not a toy.
- **Tray popover:** a flat glance across all projects: focus, the next few items by priority, and one "needs a look" health row. No footer: counts live in the panel, and the panel hotkey lives in Settings. The menu bar mark gets a small Terracotta dot, centred beside it, when any `#p0` exists. The mark stays a template image that macOS recolours for light, dark and tinted menu bars; the dot is the only colour, and it means `#p0`, as Terracotta does everywhere. No count: a number widens the item, and on notched MacBooks wide items are the first hidden behind the notch. The popover says which items they are. Settings › General has the switch.
- **One item shape everywhere.** The task text takes the full width, tags sit inline at the end of the text, and context (project, source) goes on a faint line underneath, never in a side column.
- **Show, don't tell. Reduce visual noise.** Make the thing itself the control instead of adding a labelled button, and let colour and shape carry state instead of explanatory text. Before adding a button, label, or caption, check whether the element can carry it, or whether it belongs in ⓘ or a right-click menu.
- **Measure: 8–12 words a line for ad copy, 12–14 for deeper prose.** Shorter reads choppy; longer reads slowly. Set widths in `ch` to land there, and let `text-wrap:pretty` keep a lone word off the last line.
- **Project detail:** the header is just ‹ back, the project name, and ⓘ. Clicking the name opens the project in its resolved editor; right-click offers Open in…, Open With, Show in Finder, and Project Info. The project's focus card comes first, then health on a raised card (its own background). Its ⌘F search covers just this project, which can hold hundreds of tasks. Health is shown as short phrases: "Active" (Moss), "README.md may be out of date" (Amber), "No LICENSE or CHANGELOG.md" (Sage). Each expands on click (see above). Tasks group by where they live: `PLAN.md` phases with progress (current phase's items listed), task files by section, then "Tagged #tag" items from elsewhere with their source underneath.
- **The top section stands out.** Focus has its glow; the most important card below it gets the raised background; everything else sits on the plain surface.
- **Daily view vs. setup details.** Metadata you need once (folder path, why it was detected, where files open, why a tag is linked) lives in the ⓘ popover, not in the header or footer. A tag link is still visible in the view through the "Tagged #tag" section heading.
- **Posts:** the Posts tab covers every Hugo site you've turned on, one card per site: Drafts, then the 3 most recent posts (a setting), with a quiet More that opens that site's scope. Each post is its title over `section (3 days ago)`. A Sage dot means draft, an Oak dot means published; no labels. Clicking a post shows its opening section (the intro, in italics), not front-matter, plus Read, Preview and Publish (drafts) or Read and View on site (published). Preview starts `hugo server -D` for that site through the command-line helper (if it isn't already running) and opens the post's local URL; the server stops on quit. Each site header also has a tape-deck control beside **+**: a faint ▶ starts that site's server without picking a post. While it comes up the dot pulses quickly; then the port shows in Sage beside a slowly pulsing dot (`● :1313`; still under Reduce Motion), with ■ to stop. Clicking the port opens the preview. **+** on a site header starts a post in place: a title, then "Create in" with the site's sections (from `archetypes/`). Nothing else at rest: no path, no date (it's set to the creation time and shown on the post afterwards). The one real button is Create draft.
- **Post detail (Read):** the post as it reads, rendered, not as Markdown: intro, images, headings, lists. Front-matter is shown as what it is: the status dot and the date, with no repeated title. The title opens the file in your editor; a globe icon opens the live page for published posts; ⓘ holds the file path and other front-matter. Unpublish lives in the right-click menu.
- **Front-matter is never shown as Markdown** in views.
- **Single file or folder (new posts):** follows the section's habit, so mixed sites just work. Clicking "Create in" reveals the file it will make and a Folder / Single file switch for this post. The site's ⓘ holds the default ("Match each section", always folders, always single files) and the Recent count. After creation, the path lives in the post's ⓘ.
- **Button order (Apple HIG).** The primary action is trailing (far right) and is the default. Cancel, or the dismiss choice, sits immediately to its left. Alternatives go further left. Choice rows are right-aligned in the same order, with the primary in Sage and the rest dim. Labels are specific verbs for the outcome (Publish, Create Draft, Mark Reviewed), never OK.
- **Clipboard tab:** the fifth tab, set apart from the four file views by a divider, with no scope menu and no search (it holds a handful of rows). The focus card still leads. Rows are the last few text copies, newest first: the copy itself (two lines, mono when it looks like code or terminal output), then its age and, in Sage, what the app noticed ("Hard-wrapped Markdown", "Shell prompts", "Rich text with a link"). Details in `ARCHITECTURE.md`.
- **Clipboard row, opened:** transform chips for this copy only, with the suggested one already on, then the result in a preview with a Sage edge. Clicking the preview shows the original. Nothing changes until Copy, which writes plain, HTML and rich text at once. Markdown and Plain are either-or; clean-up transforms combine with either. Verbatim (line art, terminal output, code examples) keeps every space and character, so it excludes Unwrap, Plain and Typography. Add as Item (the alternative, left of Copy) turns the copy into a `#todo` or `#idea` in the file used last; clicking the file picks another.
- **Clipboard without access:** the tab never reads on its own. macOS 26 asks on every read, a ⌘V included, so the first time the tab is opened without access, a dashed Sage card explains it once and offers Always Allow in System Settings (it opens the pane). Until then, the waiting copy shows what kind it is (a link, a number) without being read, and clicking it reads it, with macOS's alert. The card's buttons are Not Now and Open System Settings (primary).
- **Dates are friendly and configurable.** Default format is `Sep 4th, 2026` (abbreviated month, ordinal day, year). A date is shown one way, never both: relative inside a window (`3 days ago`, `2 weeks ago`), absolute outside it (`posts (Sep 14th, 2026)`). Same rule in lists and detail views. The setting is "Relative within N days" (default 30) or "Always absolute". Clicking a date toggles it between the two forms (click to reveal, like everything else). Settings offers a few presets: `Sep 4th, 2026` (default), `4 September 2026`, `2026-09-04`, and the system format. Front-matter dates are shown as what they mean ("Reviewed Sep 4th, 2026"), never as `updated: 2026-09-04`. Ordinal suffixes need `NumberFormatter`'s `.ordinal` style (English only); other locales fall back to the system format.
- **Click to reveal.** Anything abbreviated or summarised (a relative date, a status phrase, a focus card's source) shows its full form when clicked, and clicking again puts it back. Hover is never the only way to see something.
- **A tagged heading is a label, not an item you tick.** A `###` heading with checkbox items under it shows as a quiet label (its title and tags) over its items, with no box: it's done only when all its items are, and a box you can't click would mislead. A priority on the heading shows on the label. When the items are all done, the label strikes through with them and stays until you leave the view. Bold sub-headings inside the section and plain bullets nested under an item are notes, so neither gets a row.
- **Context, then the wider view.** Recent finished work stays visible long enough to give you context, then gets out of the way so the wider view stays readable. Weigh new views against both.
- **Roll-off.** Finished items fade out of the views after a delay, and a tagged section fades once all its items have. The app notes when it first saw each item done (app-side, per Mac) and counts the delay from then; nothing is written to the file. Rolled-off items leave Today and the tray but stay in the project's own view and in ⌘F search. Items already done when the app first reads them (every existing `#todone` on first launch) roll off at once, so Today and the tray start clean. The delay is open (below).
- **Done isn't a current priority.** A finished item or label keeps its priority chip, as a reminder of what it was, but the chip loses its colour.
- **Item actions: the box is the control.** Clicking it completes the item in the source: a tagged line gets `[x]` if it has a box and `#todo` becomes `#todone`; a checkbox under a tagged `###` section gets `[x]` only; a `BUGS.md` report moves to the end of `## Fixed`. No date stamp, and no strike-through is added. Letting go of an idea ticks its box, or strikes it through if it has none. Completed items stay in place, struck through, until you leave the view, so undoing a misclick takes one more click. ⌘Z undoes the last write while the panel is key. No toast or "Undo" bar.
- **Row actions on click.** An expanded item shows a tier strip (`p0`–`p4`) and Snooze and Focus, with Focus trailing as the primary action. Clicking a tier sets it, and clicking the current tier clears it. Nothing restates the source: the section heading already shows the file, and clicking it opens the file.
- **Snooze hides.** A snoozed item leaves Today and the tray. It stays in project detail, dimmed, and is unsnoozed from its row.
- **Moving focus asks first.** It's the only item action that confirms, because it changes two lines (possibly in two files). The confirmation names the item it replaces. Both lines are journalled as one change, so ⌘Z undoes both.
- **Refused writes are shown on the row, in Terracotta.** "No longer in TODO.md. Nothing was changed." with Open TODO.md. If an item matches several lines, the row lists them by line number and section to pick from, plus Cancel.
- **Keys are taught by the right-click menu**, not shown on rows: Space completes, 0–4 set priority, F focuses, S snoozes, Return opens. Arrow keys move between items.
- **Interrupted writes:** on launch, an unfinished journal entry shows as a Terracotta card under the focus card: "TODO.md may be half-written", then Open TODO.md, Keep File, and Restore Original.
- **Settings is the native window.** Toolbar tabs (General, Folders, Open In, Tasks, Posts, Shortcuts, Advanced) with plain grouped rows, system greys, and Sage as the accent. It doesn't use the charcoal palette: it's system UI. Inferred values are marked in Sage ("Detected" beside the code editor), and a hotkey suggestion is a Sage "Use ⌃⌥Space" beside an empty recorder. Nothing is bound until it's clicked.
- **Folders tab:** granted roots as a list (+/−). A root with a `.spacecommand.toml` shows it in Sage; clicking it opens the file. Evicted cloud files are counted in Amber. Symlinked folders aren't followed, and the root's line says how many it skipped (in Dim, since it isn't a problem). Selecting a root shows its ignored folders (+/−), saved in its `.spacecommand.toml`; a root without one says that adding an ignore creates it. Submodules found in `.gitmodules` show as a Sage "Ignore" suggestion. Nothing else: Folders is about which folders, and what each one skips.
- **Advanced tab:** what you set once. "Ignored in every folder" (dot folders, `node_modules`, `.build`, `DerivedData`) and the Honour `.gitignore` switch; Hidden, where suggestions, ignored health checks and unlinked tags can be brought back; the command-line helper (installed or not, with Install…); and Rebuild Index, since the index is a disposable cache.
- **General › Health:** two thresholds side by side, both default 30 days: "Stale after 30 days without activity" (no commit or file change; the Amber health dot), and "Docs may be out of date" after N days of activity, the doc-drift threshold.
- **Shortcuts › Clipboard:** a recorder for each of the five transforms (Unwrap, Markdown, Plain, Verbatim, Typography), all unbound. Each also appears in the Services menu. Up for review: some may not earn a hotkey.
- **Preview command:** Posts › Defaults holds it (`hugo server -D`), and a site's ⓘ can override it.
- **About is the app's own window**, in its palette: the mark, name, version (click to copy), a one-line privacy promise, What's New from the top CHANGELOG entry, links (Website, Changelog, Privacy), and Acknowledgements as one line that opens in place, and "Built in Canada 🇨🇦" beside the copyright (the site footer says it too). The menu bar icon's right-click menu holds Show Panel, then About Space Command and Settings… (⌘,), then Quit Space Command (⌘Q). Show Panel stays, as is standard for menu bar apps (2026-10-16). ⌘, also opens Settings.
- **Adding folders:** onboarding grants the first roots, and Settings › Folders manages them afterwards. Dropping a folder on the panel or the menu bar icon adds it too (a drop is a grant). The open panel starts at `~`. The app doesn't look around the home folder before you grant something, so it doesn't pre-suggest `~/projects`: a store build couldn't, and reading `~` uninvited would be presumptuous.
- **Affordances have a floor.** Every control glyph (the ▾ scope chevron, ▶/■ preview, +, −, ‹ back, ⓘ) is drawn at least 12px, in Dim rather than Faint at rest, with a hit area of at least 24×24. The ▾ is a drawn chevron, the same shape everywhere. Native Settings keeps AppKit's own control sizes.
- **Simple over clever.** Search may be enough filtering; add more only when it isn't.
- **Ideas tab:** grouped by project, like Tasks. Within a project: priority first, then by section, newest first. A tag that matches no project is its own group (its chip as the header), and a vault's loose ideas group under the vault's name. An idea has a Sage ring instead of a box, and the `#idea` chip is dropped as redundant here. Clicking it shows the tier strip, then Snooze, Let Go, and Make a Task (primary). Make a Task swaps `#idea` for `#todo` in place and the ring becomes a box. Let Go is the same write as completing (strike-through or `[x]`, matching the file). Changed ideas stay put until you leave the view. Snoozed ideas stay at the end of their section, dimmed. No capture box in the tab; Clipboard's Add as Item covers capture.
- **Projects tab is project review**, not configuration. At rest it's a momentum board: every project in one card, busiest first (activity in the last four weeks), each with its health dot, current `PLAN.md` phase and progress (or "Active 3 days ago"), and a trail of eight weekly activity bars (commits and file changes). A project with news since you last looked shows its name in full; the rest are dim. Clicking a row opens "Since Oct 8th": what got done, what's new (up to three each, then "N more"), and any health flag, with Open Project and Mark as Read (primary). Mark as Read is app-side, not written to files, and is distinct from Mark Reviewed (doc drift, which writes `reviewed:`). The name opens project detail. Suggestions sit after the list.
- **Onboarding** is a welcome window in the app's palette, three steps: choose folders (drop or open panel), what was found (per folder; Hugo sites off until turned on; suggestions; the offer of a tour note), and the hotkey (⌃⌥Space suggested, Open at login off). The tour note (`Space Command Tour.md`) holds real tagged lines to try each action on. It's offered, never added on its own, goes in a folder you pick, and is never recreated.
- **Preview runs `hugo` itself.** The app is a direct download and isn't sandboxed, so there's no command-line helper to install. When the first Preview can't find `hugo`, it says how to install it. A store build would offer the helper here instead, never in onboarding. Settings › Posts › Preview says it runs `hugo` from your shell's `PATH`.
- **Updates** sit at the end of Settings › General: Check for updates automatically (on), and the version with Check Now. Signed Sparkle updates from space-command.ca.
- **Teaser site** at space-command.ca: one page in the app's palette, following the system theme. The value prop, a panel, six features, and the promise. No cookies, tracking, or mailing list; launch news goes to the blog. A thin stripe across the top, after the warpedvisions.org header: Moss, Amber, Clay and Terracotta blocks mirrored at each end of a long Sage bar, always in the palette's bright tones (lifted slightly toward the page in light mode). It's the one place colour is decoration, and only on the site; Leaf stays out of it. Other colour on the site follows the roles: each feature's icon in its role colour (Sage for connecting and ideas, Moss for plans, Leaf for focus, Oak for posts, Amber for the clipboard), the features on a faint Sage band, the promise dots in Oak, Moss and Sage, and a thinner stripe above the footer.

## Write refusals

Proposed wording for each `WriteRefusal`, for Phase 7. The rules:

- A refusal shows where the action was taken: on the item's row for item actions, in the sheet for a new post, on the root's row in Settings › Folders for ignores, and on the card for crash recovery.
- The reason comes first, then "Nothing was changed." The reason names the file by its name, not its path. When the name alone is ambiguous, the row's section heading already shows the project.
- Terracotta, as for any refused write (see Motion). Buttons follow the HIG order: the primary action trails.
- Each refusal clears on the next action, or when you leave the view. It isn't a toast.

| Case | Wording | Buttons |
|---|---|---|
| `missing` (item) | No longer in TODO.md. Nothing was changed. | Open TODO.md |
| `missing` (file) | TODO.md is gone. Nothing was changed. | none (the row goes with the next scan) |
| `ambiguous` | Matches 2 lines in TODO.md. | a button per line (line number, section), then Cancel |
| `notApplicable` (stale index) | Core's reason as written: "Already done.", "Already open.", "Already snoozed.", "Already the focus.", "Already #p1.", "Its priority comes from its heading.", "Its heading is snoozed.", "Complete the items under this heading one by one.", or the reopen-by-section one | none |
| `notApplicable` (anything else) | This item can't be changed that way. (The reason goes to the log.) | none |
| `notApplicable` "Nothing to change." | no message: the file already says what you asked for, so it's treated as done | none |
| `evicted` | TODO.md isn't downloaded. Nothing was changed. | Open TODO.md (opening downloads it, which is your call) |
| `unreadable` | Can't change TODO.md without touching other text in it. Nothing was changed. | Open TODO.md |
| `exists` | posts/hello.md already exists. Nothing was created. | Open hello.md |
| `changedDuringWrite` | TODO.md kept changing while saving. Nothing was changed. | Try Again |
| `changedSince` (undo) | TODO.md was edited since. Undoing would lose that edit, so nothing was changed. | Open TODO.md |
| `rootUnavailable` | ~/Dropbox isn't available. Nothing was changed. | Open Settings… (Folders) when access was lost; none when a volume is just unmounted |
| `nothingToUndo` | no text: ⌘Z plays the system alert sound, as elsewhere on the Mac | none |
| `failed` | Couldn't save TODO.md. Nothing was changed. The system's reason follows in Dim. | Open TODO.md |
| `interrupted` | Couldn't finish. NOTES.md changed while this was being written. | none: the file's interrupted card appears (Keep File, Restore Original) |

Points to settle:

- "Nothing was changed" is true for every case but `interrupted` (checked with the Writer, Index 0.3.1). Most refusals happen before any byte is written, and each `changedDuringWrite` attempt is rolled back before the next starts. `interrupted` is the one exception: a change to several files failed part way, and another app saved one of them in the same moment, so it can't be put back. That file gets the interrupted card, as after a crash. It's rare, and a single-file write can't hit it.
- Internal `notApplicable` reasons ("Its format has no pattern.", "It isn't a block.", and Make a Task on the wrong form) never reach a row: the index knows each item's form, so the app doesn't offer those actions. If one slips through, it gets the generic line above. Only reasons a stale index can cause (finished in an editor, then clicked) get their own wording.
- **Decided 2026-10-16:** when an undo is refused and the changed row isn't in view (⌘Z after you've moved on), the app switches to the view that holds the row and shows the refusal there, the same as a click on the item would. To be checked in playtesting (see Open).

## Motion

Drafted 2026-10-16. The "proposed" rows aren't mocked: HTML motion looks too different from SwiftUI's, so they're reviewed in the running app and settled there.

**Rules**

- Motion shows a change of state: something appeared, moved, finished, or was refused. Nothing moves to decorate.
- System animations only (SwiftUI's default and snappy springs), short (around 0.2s). No custom curves to tune per view.
- The app doesn't move things the user didn't cause, with one exception on trial: items that arrive from a file change accordion in, so you see what it noticed. Revert if it's too much.
- One looping animation: the live dot on a running preview server.
- Reduce Motion: movement becomes a crossfade or an instant change, the pulse becomes a still halo, and smooth scrolling jumps.

**Moments**

| Moment | Motion | Status |
|---|---|---|
| Search on ⌘F | slides in under the header; Esc reverses it | decided |
| Completing an item | box fills and the text strikes through; the row stays until you leave the view | decided |
| ⌘Z | the same change, reversed; no toast | decided |
| Item leaving a view | fades out | decided (mock) |
| Idea → task | the ring morphs into a box | decided (mock) |
| Preview server | the Sage dot pulses, faster while starting | decided (mock) |
| Panel and popover appearing | system popover animation; the dockable panel slides in from the edge it's docked to (Reduce Motion: fades in place) | decided |
| Switching tabs | instant | proposed |
| Changing scope | the list crossfades | proposed |
| Items arriving from a file change | accordion in: the row's height opens from zero, like search (Reduce Motion: appear in place with a Sage tint that fades over about a second); reorders use the list's default move | decided, on trial |
| Refused write | the box border turns Terracotta and the reason appears; no shake | proposed |
| Moving focus | the focus card crossfades to the new item; the old one moves into its group | proposed |
| Progress line | its fill animates to the new value | proposed |
| Clipboard transform | the clip row updates in place; unread copies get a still dot | proposed |
| Onboarding | steps crossfade; found folders appear as the scan finds them, no counters ticking up | proposed |

## Next

The work queue lives in `PLAN.md` at the repo root.

## Open

- Configurable detection: nested repos and nested Hugo sites are suggestions for now. Some of these calls may want to be settings, e.g. "Treat microsites as projects?" (a nested Hugo site detected without asking). Decide which, if any, once real folders have been playtested.
- Roll-off delay: how long a finished item stays before it fades. Balance context against the wider view (see the decision above). Candidates to try in playtesting: a fixed few days, the end of the next working day, or the project's own pace (longer for quiet projects). Settle it in the running app.
- Following symlinks: off in v1. A later opt-in could come from the Folders count ("`~/projects` has 3 symlinked folders. Follow links?"), with explicit approval, probably per link, since a target can sit outside what was granted.
- Tag clashes: a tag matching two or more project folders links to neither for now. Look for better ways to tell them apart, such as folder context (where the note lives, or which root it's in), offered as a suggestion rather than a silent link.
- Onboarding inside the panel (a Sage card per step) once the app has been reviewed; the welcome window comes first.
- "Mark as Read" for project review: check the name in playtesting.
- Per-project clipboard: keep saved clips with a project, for reuse later. This reverses a v1 decision (history is in memory only, cleared on quit, and the tab is "not a clipboard manager"), so it needs its own pass: where clips live (app-side or in the repo), what's sensitive, and how a clip finds its project. Future, not v1. #idea
- Double-click a row (task, idea, post, clip) to open its file. Matches Finder and most Mac lists, and is faster than expand-then-Open. The catch: a single click already expands the row, so the first click of a double-click would expand it too. Either accept the brief expand or delay single clicks slightly; check how it feels in playtesting. Return already opens, so keyboard users have it now. Future. #idea

- Undo refusal out of view: switching to the row's view was decided 2026-10-16. Playtest it. If the jump feels abrupt or loses your place, try showing the refusal where you are, naming the file, with a way to go to the row.

- Live URLs for View on site: built from the site's `baseURL` and permalink config, without running `hugo`. Needs checking against real sites.

- Tray popover while the panel is open: the popover mostly repeats what the panel already shows. One idea is that the first click on the menu bar mark hides the panel and a second click shows the popover. The user is collecting examples from other apps. To discuss (2026-10-16).
- A cog in the tray popover that opens the right-click menu (Show Panel, About, Settings…, Quit), so you don't need to know about the right-click. This is a common pattern in menu bar apps. Bottom-left is the first candidate for where it goes. To discuss (2026-10-16).

