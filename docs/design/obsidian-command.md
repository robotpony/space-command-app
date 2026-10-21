# obsidian-command

An optional helper for Obsidian, offered as a download from space-command.ca. It makes writing tasks in a vault easier: inserting tags, dates and checklists. Space Command does the finding, tracking and writing back, so the helper doesn't scan or show a sidebar. Part of the [design log](README.md).

Planned here because the site offers it. When the plan is ready, a copy goes to the warped-command repo for an agent working there (decided 2026-10-17).

## Decisions (2026-10-17)

- **It's warped-command, cut down, and it replaces `warped-todo` in place.** The user is its only user, so there's nothing to migrate. It's named ␣⌘ Space Command for Obsidian (id `space-command`) since its 1.0.0, 2026-10-20, in `obsidian/` in this repo since 2026-10-20, folded in with `git subtree` with its history. It was `~/projects/obsidian/space-command-obsidian` (GitHub `robotpony/space-command-obsidian`, now archived) before that.
- **Space Command's tag rules, not warped-command's.** Completing writes `#todone` with no date stamp, and a box under a tagged `###` section gets `[x]` only, as in `CLAUDE.md` › Tag system. warped-command's `#todone @YYYY-MM-DD` was a workaround for Obsidian's limits. The "Completion date format" setting goes, along with `#moved` and `#today`.
- **The Slack and Notion converters are dropped.** The Slack one may come back as a Clipboard transform in Space Command (`PLAN.md` › Phase 13), since Slack's format is poor enough that it was handy daily.
- **Distribution:** a zip (`main.js`, `manifest.json`, `styles.css`) downloaded from space-command.ca, with instructions one step per line. It's not listed in Obsidian's community plugins. Settings › Advanced in Space Command may link to it.

## Keep, drop, first cut

Keep (authoring help):

- Slash commands: `/todo`, `/todos`, `/idea`, `/ideas`, `/today`, `/tomorrow`, `/callout`
- `@` suggestions for dates (`@today`, `@date`, `@tomorrow`, `@yesterday`), with the insert-date format setting
- Quick Add TODO
- Header checklists and header sorting (`HeaderChecklistExtension`, `HeaderSortExtension`)
- Moving a line or `###` block to another file (`HeaderBlockMover`, Move TODO to another file)
- The editor's right-click menu entries
- The help note, rewritten to point at Space Command

Drop (Space Command does these, or they only served the sidebar):

- The TODO and Projects sidebars, Stats, and the scanner behind them
- Focus mode
- Projects, project sync and Send to project
- Hugo posts and New post
- Export scan snapshot (Space Command's diff is done, `warped-command-snapshot.md`)
- Tab lock and clickable links in lists
- The Slack and Notion converters

Changed:

- `@me` / `@handle` mentions and the team file: the team file goes. Space Command gathers handles from the tasks it collects (`tasks.md` › Mentions). The helper's `@` suggestions offer handles already used in the vault's tasks, with no sidebar. It may keep its own `teams.md` in the vault as a cache of those handles, since Obsidian gave plugins no good cache when warped-command was written (decided 2026-10-17). Space Command doesn't read that file.

## Name (decided 2026-10-17)

- Plugin id `space-command`, display name "␣⌘ Space Command for Obsidian". Obsidian's guidelines keep "obsidian" out of a plugin id. It replaces `warped-todo`, so the old plugin folder is removed when the new one is installed. "obsidian-command" stays the working name in this plan.

## Approved plan (2026-10-19)

The warped-command repo's `PLAN.md` holds the build plan, approved by the user 2026-10-19, built on a long-lived `space-command` branch in its own worktree. It mirrors Space Command's write rules from `Mutator.swift` (aliases keep their form, ideas strike through, a tagged heading isn't completed itself, unsnooze removes every snooze alias, new tags append). The user's answers, overriding the 2026-10-17 lists above where they differ:

- **Tab lock stays**, and so do title-based wiki links (`HugoTitleLinks`) and header sort.
- **Both converters are dropped**, as decided.
- **Handles live in the visible `team.md`**, its path setting kept, against the recommendation of plugin data. It's written only on an explicit action (an "Add @handle to team" pick in `@` suggest, or an "Update team note" command); the background auto-add goes. Space Command still ignores the file.
- **Tidy tags** reorders only the trailing run of tags on a line.
- **Version 1.0.0** at the rename; the repo and npm names stay until the docs phase.
- **Switching both ways (yes to both):** Obsidian → Space Command with `spacecommand://reveal?path=<abs path>&line=<1-based>&text=<item text>`, and Space Command → Obsidian at a line with the plugin's `obsidian://space-command?vault=<name>&path=<vault-relative>&line=<1-based>&text=<item text>`, used when the plugin is installed (Space Command reads `.obsidian/plugins/space-command/manifest.json` and `community-plugins.json`), else plain `obsidian://open`. `text` is the item's text normalised as an anchor's is (no list marker, box or state tags), so either side lands on the line if it has moved: the given line if it still matches, else the match nearest it.
- **Block tools** (Phase 5): tag ops across a selection or block, a read-only "3/7" count on tagged headings, a list converted to tasks, and "Complete all under heading", which completes each child by the per-line rule and never tags the heading, so it agrees with Space Command reading the section done once its items are.
- **As built on the `space-command` branch (0.58.0, 0.59.0; reported 2026-10-19).** Phase 4: `team.md` as above, written only on those two explicit actions; mentions follow Space Command's `MentionExtractor` rule (`src/mentions.ts`). Phase 5: the "3/7" count and Complete all pick a heading's children as `TaggedLinesParser` does (checkbox items at any depth, plain bullets at the outer level only, tag-only lines skipped), and the count leaves out ideas, principles and snoozed items, as `TasksController.progress` does. Tag colours come from `TagChip.colours` and the palette.
- **A line tagged both `#todo` and `#idea` is an idea (decided 2026-10-19, the commander, matching the app).** The plugin had task first, so Mark done renamed it to `#todone`; it switches to idea first, as `TaggedLinesParser.kind(of:)` does: an idea not yet made a task. Mark done on it lets the idea go (strikes it through), as the app does.
- **The two URLs, as built in the plugin (Phase 6, 0.60.0, on its `space-command` branch; reported 2026-10-19).** Space Command's side isn't built yet (`PLAN.md` › Helper).
  - **Obsidian → Space Command:** `spacecommand://reveal?path=<abs path>&line=<1-based>&text=<anchor text>&heading=<section label>`, sent by the plugin's Open in Space Command command, its editor right-click item, and an optional ribbon icon (its Settings › Space Command hides the command or adds the icon). `path` is always sent. `line` is the cursor's, left out with no editor (the ribbon in Reading view). `text` is `ItemText.normalized` of that line (list marker, box, every tag, `@YYYY-MM-DD` stamps, a trailing `^id` and `~~` taken out, whitespace collapsed). `heading` follows `TaggedLinesParser`'s `section` (the nearest heading via `ItemText.label`, or a bold sub-heading outside a tagged section). Empty values are left out. Every value goes through `encodeURIComponent`: a space is `%20`, a literal `+` is `%2B`, and `+` never means a space, so Space Command must not decode `+` as one.
  - **Landing rule, both sides:** the given line if its normalised text matches; else the nearest matching line, with `heading` breaking ties, then the earlier line; with no match, the given line, kept within the file.
  - **Space Command → Obsidian:** `obsidian://space-command?vault=<name or id>&path=<vault-relative or absolute in the vault>&line=&text=&heading=`, the same meanings. The plugin opens the note (reusing a tab that shows it), puts the cursor on the line, centres and flashes it; in Reading view it only scrolls there. `vault` picks the window in practice, as Advanced URI relies on, though Obsidian documents that only for built-in actions; untested with two vaults open. Use it only when the plugin is installed (`.obsidian/plugins/<id>/manifest.json` plus the id in `community-plugins.json`), else `obsidian://open`. The id was `warped-todo` until the plugin's 1.0.0 renamed it to `space-command` (2026-10-20), so Space Command checks for both.
- **Space Command's side, as built (0.72.0, chunk 12).** Incoming: `spacecommand://reveal?path=<absolute path>&line=<1-based>&text=<normalised text>&heading=<section label>`. Only `path` is required. Values are percent-encoded as `encodeURIComponent` does, and a `+` is a literal `+`. It shows the panel on Tasks, scoped to the file's project, with the item selected; a file in no project shows All tasks, and one outside every granted folder just shows the panel. Landing: the given line if its text matches; else the nearest line with that text, with the heading breaking ties, then the earlier line; with no match, the given line, kept within the file. It lands only on lines the index knows as items. Both builds register the scheme, so with both installed macOS picks one. Outgoing, when Obsidian is the editor for a vault note: `obsidian://space-command?vault=<vault folder name>&path=<vault-relative path>&line=&text=&heading=`, used when `.obsidian/plugins/<id>/manifest.json` exists and `<id>` is in `community-plugins.json` (checking `warped-todo`, then `space-command`); otherwise `obsidian://open?path=` as before. `text` and `heading` come from the item's anchor, normalised as the plugin's `ItemText.normalized`. Opening a row or a focus card's source sends them; opening a file without an item sends only the line, or nothing. Debug `--reveal <url>` follows a link without showing the panel, for `--snapshot`. Untested by hand: the real round trip with Obsidian (T15).
- **Fallback and the Advanced row, as built (0.77.0).** `obsidian://space-command` is used only when the vault's plugin can take it: `space-command` at any version, or `warped-todo` from 0.60.0, read from `community-plugins.json` and the plugin's `manifest.json` (`ObsidianLink.pluginOpensLines`). Otherwise `obsidian://open` when the file is in a vault, then the Obsidian app, as other editors' `.app` launch does; a file in no vault goes straight to the app, since Obsidian takes the URL and then shows "Unable to find a vault". When an open falls back, a one-time dashed suggestion card leads Tasks and Posts: "Open notes at their line with **Space Command for Obsidian**"; opened, it says that without the plugin, or with an older one, a note opens at its top, and that nothing is installed for you, with Not Now and Get Plugin. Either puts it away for good; Reset Panel State brings it back. Settings › Advanced has a "Space Command for Obsidian" row above Rebuild index, in its own section: "On in N vaults" (with "· 1 needs an update" for one too old to open at the line) or "Not installed", and Get Plugin…. Both link `https://space-command.ca/help/obsidian/` (`ObsidianLink.pluginPage`). Debug `--obsidian-hint` shows the card for `--snapshot`. Hand test: T21.
