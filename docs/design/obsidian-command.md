# obsidian-command

␣⌘ Space Command for Obsidian: an optional helper for writing tasks in a vault, offered as a download from space-command.ca. Space Command does the finding, tracking and writing back, so the helper doesn't scan or show a sidebar. Its code is in `integrations/obsidian/`; what it does for a user is in the help, `docs/help/obsidian.md`, and its code conventions in `integrations/obsidian/plugin-conventions.md`. Part of the [design log](README.md).

This file has how it works now first, then the decisions that shaped it, oldest first. The plugin's own `DESIGN.md` was folded in here on 2026-10-20 (the user); its design before 1.0.0, as Warped Command with a sidebar, scanner, Projects and Posts, is in git history: `git show 3d7711f:DESIGN.md`.

## Distribution (2026-10-20)

- **Not in Obsidian's community directory.** The user isn't sure it needs to be, so the zip on the help page stays the only way to get it. `integrations/obsidian/README.md` serves the repo, not a directory listing, and its links go to space-command.ca/help/obsidian/ (1.1.1).

## How it works

How the plugin works and the rules it keeps.

### Shape

Space Command, the macOS app, finds and tracks the items in a vault and writes them back. This plugin only helps you write them, inside Obsidian's editor. So it has:

- **No index.** Nothing scans the vault on load or on change. A command reads the open document's lines when it runs. The two exceptions are small and read-only: **Update team note** and the `@` suggest read task lines across the vault once, on demand, for handles, and title and site links keep an index of front-matter titles and site URLs in a Hugo vault.
- **No background writes.** Every write answers an editor action: a click, a keypress, a command, a menu item. Nothing writes on open, on file change or on a timer. Space Command re-finds a line before it writes and refuses if the line moved, so a reorder here can make it refuse, but can't corrupt anything.
- **Editor transactions.** Writes go through the `Editor` or a CodeMirror transaction, not `vault.modify` on a re-read file, so undo works and there's no read-modify-write race with Space Command. The exceptions are **Move TODO to another file** appending to a note that isn't open (`vault.process`) and the team note, both on explicit action.
- **Nothing outside the vault, and no front matter.** The plugin never writes either.

Pure logic lives in string-in, string-out modules with no Obsidian or CodeMirror types (`tags.ts`, `blocks.ts`, `blockOps.ts`, `lineOps.ts`, `landing.ts`, `mentions.ts`, `HugoParser.ts`), so the tests feed them plain lines. Since 1.4.1 all but `HugoParser.ts` live in `integrations/shared/src/`, with `levels.ts` and `taskFiles.ts`. The Obsidian-facing files are thin: they read the editor, call the pure function and apply its edits.

### Space Command's write rules

Every tag write matches Space Command's own code (`Tags/Tag.swift`, `Tags/TagExtractor.swift`, `Mutations/Mutator.swift`, `Mutations/LineEdit.swift`). The rules live in one module, [src/tags.ts](../../integrations/shared/src/tags.ts), with tests per rule. If Space Command changes a rule, this module changes with it.

Completing and reopening:

- Tags are renamed **in place**, never moved, and **aliases keep their form**: `#todo` ↔ `#todone`, `#todos` ↔ `#todones`. Case is kept: `#TODO` → `#TODONE`.
- A tagged line with a box: `- [ ] text #todo` ↔ `- [x] text #todone`.
- A plain bullet with no box: `- text #todo` completes to `- [x] text #todone`. The box is inserted.
- A box under a tagged heading toggles `[x]` only. The heading carries the tag, so no tag is written.
- A tagged heading with child lines is never completed from the heading. **Mark done** refuses there; **Complete all under heading** completes the open task children only, leaving ideas and principles alone.
- Ideas and principles complete by striking the line through (`~~…~~`), tags left outside the strike. Tasks are never struck.
- A line reads as done when it's struck, or when its box and tag disagree. A checked box with `#todo` means "complete the tag". A struck line is never "fixed".
- No date stamp, ever.

Other writes:

- Make a task from an idea: `#idea` → `#todo`, `#ideas` → `#todos`, in place.
- Set priority: replace the first `#pN` in place, drop any others, append when there's none. Remove priority drops them all. A priority inherited from the heading isn't on the line, so there's nothing to remove.
- Focus: append `#focus`; unfocus removes it. On a tagged heading with children, Toggle focus writes the heading itself (block focus, as Space Command's Focus Section), never each child, so done items drop out of the focus (the user, 2026-10-25, question 86; plugin 1.3.0). On the `#` title heading it's file focus (question 85). Other tag commands still act on the children.
- Snooze: append `#snooze`. Unsnooze removes every snooze tag on the line, `#future` and `#snoozed` included. Those two are read, never written or renamed.
- New tags are always appended at the end of the line.
- Convert to task: `- [ ] text #todo`; under a tagged heading, plain `- [ ] text`.
- Tidy tags reorders only the line's trailing run of tags (kind, priority, focus or snooze, project tags, handles) and collapses repeats. Tags inside the sentence or in code spans stay put, and aliases are never renamed.

A selection-wide toggle (focus, snooze) turns the tag on for every line unless all of them already have it, then off.

### Checkbox sync

[src/CheckboxSyncExtension.ts](../../integrations/obsidian/src/CheckboxSyncExtension.ts) is a CodeMirror transaction filter. When an edit flips one line's box (a click in Live Preview, or typing `x` into `[ ]`), it appends the tag write from `tags.ts`'s `syncCheckboxToggle` to the same transaction, so the box and the tag undo together. Only single-line edits count: opening a file or an external write reaching the editor replaces many lines, so it's skipped, and nothing is written on open.

### Blocks

[src/blocks.ts](../../integrations/shared/src/blocks.ts) is the block model: a heading plus the lines under it, stopping at the next heading of **any** level. That's Space Command's section rule (`TaggedLinesParser.swift`), so a `####` under a tagged `###` ends the `###`'s block. A heading opens a tagged section when it carries an open kind tag (`#todo(s)`, `#idea(s)`, `#ideation`, `#principle(s)`); a done heading (`#todone`) doesn't, and a child's own kind tag wins over the heading's.

Built on it:

- **Header sort** ([src/HeaderSortExtension.ts](../../integrations/obsidian/src/HeaderSortExtension.ts), `blockOps.ts`): a button widget on tagged headings and the **Sort block at cursor** command. Order: open before done, then focus, P0–P4, no priority, snoozed. Stable, so a second press changes nothing. Sub-items move with their parent. Never automatic. In a well-known task file (`src/taskFiles.ts`, Space Command's `TaskFormat.builtIn`), any heading whose block has a checkbox sorts too, untagged. (`taskFiles.ts` is in `integrations/shared/src/` since 1.4.1.)
- **Heading progress**: a `done/total` widget beside the sort button, counting tasks only (not ideas, principles or snoozed tasks).
- **Header checklist** ([src/HeaderChecklistExtension.ts](../../integrations/obsidian/src/HeaderChecklistExtension.ts)): Enter at the end of a tagged task or idea heading inserts `- [ ] ` on the next line.
- **Move TODO to another file** (`blockOps.ts`, `main.ts`): cuts the line and its sub-items, or a whole tagged heading block, and appends it to the chosen note. Nothing is left behind. A child moved out from under a tagged heading gains the heading's kind tag, so it's still an item.

### Switching between the apps

[src/AppSwitch.ts](../../integrations/obsidian/src/AppSwitch.ts) and the pure [src/landing.ts](../../integrations/shared/src/landing.ts). Neither direction writes to the vault.

- **To Space Command**: **Open in Space Command** opens `spacecommand://reveal?path=<absolute path>&line=<1-based>&text=<anchor>&heading=<section>` through Electron's `shell.openExternal`. Without an editor (Reading view) it sends just the path.
- **From Space Command**: the plugin registers `obsidian://space-command?vault=…&path=…&line=…&text=…&heading=…`. It opens the note, reusing a tab that already shows it, and lands on the item, then flashes the line (a fading CodeMirror line decoration). Space Command checks for the plugin's folder and enabled id before it sends this URL, and falls back to `obsidian://open` without it.
- **Anchor text** is the item's *normalized* text, matching Space Command's `Model/Anchor.swift` (`ItemText.normalized`): the line without the list marker, box, vocabulary and state tags, stamps or `~~`, trimmed. Both apps send and match the same value.
- **Landing**: the given line if its normalized text matches; otherwise the matching line nearest the given line, with `heading` breaking ties; with no match, the given line, clamped to the file. Front matter and fenced code are never items.

### Team note and mentions

[src/mentions.ts](../../integrations/shared/src/mentions.ts) follows Space Command's `Tags/MentionExtractor.swift`: a mention starts at an `@` at the start of a line, after whitespace or after `(`, and the handle starts with a letter. So email addresses, `/@user` in URLs and `@2026-10-17` aren't mentions, and `@today`/`@tomorrow`/`@yesterday` are dates.

[src/TeamManager.ts](../../integrations/obsidian/src/TeamManager.ts) reads the team note (`team.md` by default) on load and when it changes. It writes only on **Add @handle to team** or **Update team note**, never in the background.

### Title-based wiki links

[src/HugoTitleLinks.ts](../../integrations/obsidian/src/HugoTitleLinks.ts), with the pure parts in [src/HugoParser.ts](../../integrations/obsidian/src/HugoParser.ts).

Hugo sites with a wiki-link render hook (Fugu's `_markup/render-link.html`) write links by page title, while files are kebab-case slugs. Obsidian resolves by filename only; `aliases` feed its link suggester, not resolution, and Hugo owns that key for URL redirects anyway. So in a Hugo vault the plugin wraps `metadataCache.getLinkpathDest`: Obsidian's own lookup runs first, and only an empty result falls back to a normalized-title index (`TitleLinkIndex`), so filename matches always win.

- **Normalization** (`normalizeLinkTitle`) copies the render hook's rule: lowercase, collapse each `[^a-z0-9]+` run to one space, trim. Keep the two in step.
- **Index scope** matches the hook's `site.RegularPages`: markdown under `contentDir`, minus `_index.md`. Drafts are included. Duplicate titles pick the first path in sort order.
- **Why `getLinkpathDest`**: in Obsidian 1.14's app.js, `getFirstLinkpathDest`, `isUnresolved` (the `is-unresolved` link class), `openLinkText` (click) and `resolveLinks` (`resolvedLinks`/`unresolvedLinks`, which back backlinks and the graph) all route through it. These are internal call paths, not public API; re-check them when Obsidian changes link resolution.
- **Re-resolution**: after the index changes (enable, disable, or a title edit, debounced 500 ms), every note is re-queued through the internal `queueFileForLinkResolution` so the link graph catches up. It's skipped if that method disappears.
- **Detection** is vault-only: `detectVaultContentPrefix` looks for a Hugo config (`hugo.toml`, `config.yaml` and the like, at the root or under `config/_default/`) at the vault root, through the vault adapter, and reads its `contentDir`. Gated on the `resolveTitleLinks` setting, on by default. Unload restores the original method unless another plugin has wrapped it since; then the wrapper stays in the chain as a pass-through.
- **Not covered**: the render hook's glossary fallback (`[[Term]]` → a `##` heading in the glossary page). The link suggester still inserts filenames.
- **Site links (1.2.0, asked for by the w42 site agent at the user's request; W17).** w42 posts link each other by site path (`/blog/2025/a-post/`), and a click made an empty note at the vault root. The same `getLinkpathDest` wrap now also tries `SiteUrlIndex` for a root-relative linkpath: page URLs by Hugo's default rules (folder and file name, a bundle's folder, `slug`, `url`), then root-relative `aliases`, then files under `static/`. `[permalinks]` config isn't read. Obsidian 1.14's `openLinkText` calls `createNewFile` whenever `getFirstLinkpathDest` is empty, so `WorkspaceLeaf.prototype.openLinkText` is wrapped while the setting is on, to show a notice for an unresolved site path instead; unload restores it unless something has wrapped it since. The setting is `resolveSiteLinks` ("Resolve site links", on by default), sharing the Hugo-vault detection.
- **Tag levels (1.4.0, W18; following Space Command 0.116.0, questions 90–92, 111, 112).** `src/levels.ts` follows `TagLevels.swift`: `#p0`–`#p4` and `#snooze` on a `##` or deeper heading cover its section (the nearest heading wins), on the `#` title or a bare tag line the whole note; an item's own tag wins; sort ranks by own plus inherited tags, and the progress count leaves out items snoozed from above. A bare `#todo`/`#idea`/`#principle` line gives the note a kind: checkbox lines and TODO lines are items, plain bullets and prose aren't; ticking such a box writes no tag; Move TODO adds the kind tag in the target. Mark done on a TODO line with no box and no tag of its own strikes it (`~~…~~`), a `- TODO` bullet under a tagged heading included; Reopen un-strikes it. `#focus` and kind tags aren't passed down; project tags change nothing (the plugin has no projects). Question 110 settled as B (10803ac, following Space Command 0.116.1): a kind tag on the note's first `#` title is file level, as a bare kind line is, so plain bullets under it aren't items and the title isn't one (Mark done on it refuses); a later `#` heading, or a `##` or deeper one, is still a tagged heading, and the title no longer opens a section for header sort, progress, checkbox sync, Complete all under heading or Move TODO. Packaged by the commander from 10803ac (sha256 37b9bccf…412, 205 tests) and sent to the content session to publish, 2026-10-26 (question 114, B). Live on space-command.ca 2026-10-26 (686b75c, `deploy-2026-10-26-2`; the live zip's sha256 checked), with the help's "A whole note" subsection and a heading-priority example. (`levels.ts` is in `integrations/shared/src/` since 1.4.1.)

### Its own decisions

- **No runtime dependencies.** Config and front matter are read with small hand-rolled extractors, not a YAML or TOML library.
- **Desktop only.** `isDesktopOnly` stays `true`: Open in Space Command needs the vault's absolute path and Electron's `shell`, and the settings tab's team-file picker uses Electron's dialog. The editor features would work on mobile, but Space Command is a Mac app.
- **The id changed at 1.0.0** (`warped-todo` → `space-command`). Nothing migrates; Bruce was the only user. `install.sh` removes the old folder and swaps the enabled id.
- **Tab lock stays** although it has nothing to do with tasks. It uses Obsidian's own pinning, so a locked tab opens links in a new tab.

## Decisions (2026-10-17)

- **It's warped-command, cut down, and it replaces `warped-todo` in place.** The user is its only user, so there's nothing to migrate. It's named ␣⌘ Space Command for Obsidian (id `space-command`) since its 1.0.0, 2026-10-20, in `integrations/obsidian/` in this repo since 2026-10-20, folded in with `git subtree` with its history. It was `~/projects/obsidian/space-command-obsidian` (GitHub `robotpony/space-command-obsidian`, now archived) before that.
- **Space Command's tag rules, not warped-command's.** Completing writes `#todone` with no date stamp, and a box under a tagged `###` section gets `[x]` only, as in `CLAUDE.md` › Tag system. warped-command's `#todone @YYYY-MM-DD` was a workaround for Obsidian's limits. The "Completion date format" setting goes, along with `#moved` and `#today`.
- **The Slack and Notion converters are dropped.** The Slack one may come back as a Clipboard transform in Space Command (`PLAN.md` › Phase 13), since Slack's format is poor enough that it was handy daily.
- **Distribution:** a zip (`main.js`, `manifest.json`, `styles.css`) downloaded from space-command.ca, with instructions one step per line. It's not listed in Obsidian's community plugins. Settings › Advanced in Space Command may link to it. (It links from Settings › Integrations, since 0.137.0.)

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
- **Switching both ways (yes to both):** Obsidian → Space Command with `spacecommand://reveal?path=<abs path>&line=<1-based>&text=<item text>`, and Space Command → Obsidian at a line with the plugin's `obsidian://space-command?vault=<name>&path=<absolute path>&line=<1-based>&text=<item text>` (absolute since 2026-10-21; see below), used when the plugin is installed (Space Command reads `.obsidian/plugins/space-command/manifest.json` and `community-plugins.json`), else plain `obsidian://open`. `text` is the item's text normalized as an anchor's is (no list marker, box or state tags), so either side lands on the line if it has moved: the given line if it still matches, else the match nearest it.
- **Block tools** (Phase 5): tag ops across a selection or block, a read-only "3/7" count on tagged headings, a list converted to tasks, and "Complete all under heading", which completes each child by the per-line rule and never tags the heading, so it agrees with Space Command reading the section done once its items are.
- **As built on the `space-command` branch (0.58.0, 0.59.0; reported 2026-10-19).** Phase 4: `team.md` as above, written only on those two explicit actions; mentions follow Space Command's `MentionExtractor` rule (`src/mentions.ts`). Phase 5: the "3/7" count and Complete all pick a heading's children as `TaggedLinesParser` does (checkbox items at any depth, plain bullets at the outer level only, tag-only lines skipped), and the count leaves out ideas, principles and snoozed items, as `TasksController.progress` does. Tag colours come from `TagChip.colours` and the palette.
- **A line tagged both `#todo` and `#idea` is an idea (decided 2026-10-19, the commander, matching the app).** The plugin had task first, so Mark done renamed it to `#todone`; it switches to idea first, as `TaggedLinesParser.kind(of:)` does: an idea not yet made a task. Mark done on it lets the idea go (strikes it through), as the app does.
- **The two URLs, as built in the plugin (Phase 6, 0.60.0, on its `space-command` branch; reported 2026-10-19).** Space Command's side isn't built yet (`PLAN.md` › Helper; built in 0.72.0, below).
  - **Obsidian → Space Command:** `spacecommand://reveal?path=<abs path>&line=<1-based>&text=<anchor text>&heading=<section label>`, sent by the plugin's Open in Space Command command, its editor right-click item, and an optional ribbon icon (its Settings › Space Command hides the command or adds the icon). `path` is always sent. `line` is the cursor's, left out with no editor (the ribbon in Reading view). `text` is `ItemText.normalized` of that line (list marker, box, every tag, `@YYYY-MM-DD` stamps, a trailing `^id` and `~~` taken out, whitespace collapsed). `heading` follows `TaggedLinesParser`'s `section` (the nearest heading via `ItemText.label`, or a bold sub-heading outside a tagged section). Empty values are left out. Every value goes through `encodeURIComponent`: a space is `%20`, a literal `+` is `%2B`, and `+` never means a space, so Space Command must not decode `+` as one.
  - **Landing rule, both sides:** the given line if its normalized text matches; else the nearest matching line, with `heading` breaking ties, then the earlier line; with no match, the given line, kept within the file.
  - **Space Command → Obsidian:** `obsidian://space-command?vault=<name or id>&path=<absolute path>&line=&text=&heading=`, the same meanings. The plugin opens the note (reusing a tab that shows it), puts the cursor on the line, centers and flashes it; in Reading view it only scrolls there. `path` must be absolute: Obsidian's URL handler reads `path` as a file system path for every action, a plugin's included, and picks the vault by its prefix, ignoring `vault` (found 2026-10-21, see below). So the path picks the window, with two vaults open too. Use it only when the plugin is installed (`.obsidian/plugins/<id>/manifest.json` plus the id in `community-plugins.json`), else `obsidian://open`. The id was `warped-todo` until the plugin's 1.0.0 renamed it to `space-command` (2026-10-20), so Space Command checks for both.
- **Space Command's side, as built (0.72.0, chunk 12).** Incoming: `spacecommand://reveal?path=<absolute path>&line=<1-based>&text=<normalized text>&heading=<section label>`. Only `path` is required. Values are percent-encoded as `encodeURIComponent` does, and a `+` is a literal `+`. It shows the panel on Tasks, scoped to the file's project, with the item selected; a file in no project shows All tasks, and one outside every granted folder just shows the panel. Landing: the given line if its text matches; else the nearest line with that text, with the heading breaking ties, then the earlier line; with no match, the given line, kept within the file. It lands only on lines the index knows as items. Both builds register the scheme, so with both installed macOS picks one. Outgoing, when Obsidian is the editor for a vault note: `obsidian://space-command?vault=<vault folder name>&path=<absolute path>&line=&text=&heading=` (vault-relative until 0.93.2, which was the "Vault not found" bug below), used when `.obsidian/plugins/<id>/manifest.json` exists and `<id>` is in `community-plugins.json` (checking `warped-todo`, then `space-command`); otherwise `obsidian://open?path=` as before. `text` and `heading` come from the item's anchor, normalized as the plugin's `ItemText.normalized`. Opening a row or a focus card's source sends them; opening a file without an item sends only the line, or nothing. Debug `--reveal <url>` follows a link without showing the panel, for `--snapshot`. Untested by hand: the real round trip with Obsidian (T15).
- **Fallback and the Advanced row, as built (0.77.0).** `obsidian://space-command` is used only when the vault's plugin can take it: `space-command` at any version, or `warped-todo` from 0.60.0, read from `community-plugins.json` and the plugin's `manifest.json` (`ObsidianLink.pluginOpensLines`). Otherwise `obsidian://open` when the file is in a vault, then the Obsidian app, as other editors' `.app` launch does; a file in no vault goes straight to the app, since Obsidian takes the URL and then shows "Unable to find a vault". When an open falls back, a one-time dashed suggestion card leads Tasks and Posts: "Open notes at their line with **Space Command for Obsidian**"; opened, it says that without the plugin, or with an older one, a note opens at its top, and that nothing is installed for you, with Not Now and Get Plugin. Either puts it away for good; Reset Panel State brings it back. Settings › Advanced has a "Space Command for Obsidian" row above Rebuild index, in its own section: "On in N vaults" (with "· 1 needs an update" for one too old to open at the line) or "Not installed", and Get Plugin…. Both link `https://space-command.ca/help/obsidian/` (`ObsidianLink.pluginPage`). Debug `--obsidian-hint` shows the card for `--snapshot`. Hand test: T21. Moved to Settings › Integrations in 0.137.0; its status is a dot and a word since 0.166.5.
- **"Vault not found" from the plugin's URL (found 2026-10-21 by the obsidian helper, from the user's report).** With the plugin installed, opening a vault note showed Obsidian's "Vault not found" alert (the user's case: `vault=w42&path=themes%2Fw42%2FTODO.md`). Obsidian's main-process URL handler treats `path` as an absolute file system path for every `obsidian://` action, a plugin's own included, and picks the vault by path prefix, ignoring `vault`; a vault-relative path resolved to `/<relative>` and matched no vault. Fixed in 0.93.2 (`Opener.pluginURL` sends the absolute path, which the plugin already turns vault-relative), with no plugin release. The real round trip is still T15.
- **Copies carry their scope (the user, 2026-10-23).** Any copy command the plugin adds writes `ca.space-command.scope`, the note's folder as an absolute path, beside the plain text, so Space Command files the copy under that project (`clipboard.md` › Scope annotation). The plugin copies nothing today.
- **The pure modules move to `integrations/shared/` (1.4.1, 2026-10-28, 1584ca4c; the user's yes).** `tags`, `levels`, `taskFiles`, `blocks`, `blockOps`, `lineOps`, `landing` and `mentions`, with `types.ts` for TeamMember and their 168 tests, now live in `integrations/shared/` for this plugin and Space Command for VS Code ([`vscode-command.md`](vscode-command.md)) to import. The plugin imports them by relative path, its `npm test` runs both suites, and its version-bump hook and packaging check count a shared change. The plugin's own notice helpers moved from `src/shared/` to `src/ui/`. Nothing changes in use.
- **`#triage` (1.4.3–1.4.4, 2026-10-29).** A tag, as in Space Command 0.140.0: on a heading or at file level it marks lines to sort there into Plan, Later or Drop, offered as you type `#`, with a green chip. A nested bullet is a note on the one above it, and a line ending in "→" and a plan's name reads as sorted.
