# ␣⌘ Space Command for macOS

Space Command is a macOS sidebar and menu bar app. It scans the folders you choose for project repos, notes vaults, and blogs, notices changes, and finds the tasks, ideas, and posts in their Markdown and text files.

**Smart, but never presumptuous.** The app notices and suggests. Nothing in your files is written, linked, or changed without your say.

## Features

1. **Focus.** Mark one line `#focus` and it leads every view. Tick it off and the app offers what's next, without picking for you. Priorities sort the rest, `#snooze` hides what can wait, and Today gathers your focus, your top priorities, and what changed recently.
2. **Tasks, ideas, and principles in plain text.** Tags in your own files, gathered per project, with `PLAN.md`, `TODO.md`, `BUGS.md`, and `TESTING.md` read as they are. Tick a task off and the file changes too.
3. **Projects.** Finds repos, vaults, and Hugo sites in the folders you choose, including a chosen folder that is one itself. Each gets its own scope, health and place on the board. A tag matching a repo's folder name links to it, and you can unlink or redirect it; vaults don't take tags.
4. **Project health.** Notices when a project's docs drift behind its code, and asks you to review them. Click a flag on a project's health card for the evidence: Mark Reviewed dates the doc, Add Task puts the fix on your list, and Ignore drops a missing file you don't want. Folders that look like projects (a `PLAN.md`, numbered chapters) are suggested under the projects board, and only become projects if you say so. A project's ⓘ lists the tags linked to it; click one to unlink it or send it to another project. Settings › Advanced › Hidden brings back anything you put away.

5. **Blog posts for Hugo.** Drafts, front matter, archetypes, preview, and publish.
6. **Clipboard fixes.** Reflow text copied from a terminal, clean Markdown, fix quotes and dashes, or turn a copy into a task.
7. **Good project setup.** Encourages common templates, starting with GitHub and LLM conventions.

On a launch with no folders, a welcome window takes four steps. Choose folders: drop them in, or Choose Folders…. Set a few defaults before the first scan: posts for Hugo sites, project suggestions, and nested sites as projects. See what it found: past 40 projects, "That's a lot of projects" counts them per folder, and Review in Settings… opens Settings › Folders to leave some out. Keep it a key away: a panel keyboard shortcut (Use ⌃⌥Space), the menu bar icon, the Dock, and Open at login. At the count, Add Tour writes `Space Command Tour/TODO.md` into the folder you pick and treats it as a project, its tasks walking through the app; it's never written again. Once its tasks are all ticked, a Tour done card leads Tasks, with a link to the setup help, Keep Tour and Remove Tour. Remove Tour moves the folder to the Trash, and ⌘Z brings it back; it asks first only if you changed more than ticks and tags. The tour's scope menu has Remove Tour… at any time.

The panel has five tabs: Today, Projects (the board, or one project's page), Tasks, Posts, and Clipboard. Today is the first view: the focus card, then the draft you changed last and your latest copy, each one line with its age (a click opens it on Posts or Clipboard), then your tasks; with a project picked, all of it narrows to that project. Settings › Tasks › Today turns the draft and copy lines off (Draft in progress, Latest copy), and Quiet hides both. The title picks the project, and the pick holds on every tab: click it for the picker, type to filter, and pick All (⌥⌘1), a recent project, or any project by folder, with quiet ones folded into Quiet (N) at each folder's foot. With All picked, the title names what that is on the tab: All today, All projects, All tasks, All sites, All copies. A tab with nothing for the project says so. The board filters to All, Active, Needs a look (a health flag) or Quiet. A second click on the tab you're on steps through its filter bar's choices, then back to All; on a tab with no choices, the bar is just the search field.

Under the header, the filter bar holds search and the tab's choices, each with an icon. Today: All, Top (every `#p0` and `#p1`, at any age), Drafts (every open draft, newest first), New (what's new or changed since midnight, with the time) and Stale, whose count shows beside it: open tasks and snoozed ones untouched for longer than Settings › General › Projects › Stale after, drafts gone cold, failed tests, and what's finished but still showing, each block with its action (Snooze All or Squash Stale for stale tasks, Squash Stale for long-snoozed ones, Focus for failed tests, Squash for finished rows). Squash Stale writes nothing: the tasks come back when their line changes. Tasks: All, Tasks, Ideas, then Plan, Tests and Bugs, which narrow the list to one kind of file. Posts: All, Docs, Drafts, Live (drafts already built into the site's `public/` folder) and Published; Drafts leaves live drafts out. Clipboard: All, Q&A, Links (links and file paths) and Saved. The choice shows in the title ("Today · Ideas") and is kept per tab. The magnifier, or a second ⌘F, opens the search field over the choices, on every tab; its ⓧ, or Esc, clears it and folds it back. The bar can be hidden: the small faint ⓧ at its right end, a third ⌘F, or Esc once search is closed hides it, and ⌘F shows it again. Hiding it lasts until you quit: Settings › General › Panel › Show the filter bar by default (on) decides whether it shows at launch. While it's hidden the title still names the choice. On Clipboard, search matches a copy's text, and on Saved each item's title and text. The scope follows you between tabs: in a project on Tasks, Posts shows that project's site and Clipboard its copies, and a tab with no match shows its All. Settings › Advanced can reset the panel's state without touching your folders.

In a test file (`TESTING.md`, `TESTS.md`, `TEST.md`), each box has three states: a click steps it through not run, passed, and failed, and ⌥-click fails it in one go. A fail is written as an open box with `#fail`, and a `[!]` box reads as one too. A test section shows a tally under its heading, such as "1 passed · 2 failed · 2 to run". While you search, only the focus card and the results show. Tasks lead each group and ideas follow; click an idea to snooze it, let it go, or make it a task. A tag no project claims gets a group of its own. Click a group's project name, or right-click it for Go to Project, to switch to that project; there, ‹ before the title goes back to Today or All tasks, whichever you came from. All projects lists every project, busiest first, with its health, plan progress and eight weeks of activity; a name in full has changed since you last reviewed it. Click one to open it: a project with news shows one line atop its health card, "Since Oct 8th · 5 done · 2 new", which opens to what got done and what's new since then, and Hide puts it away. Press ⌘F there to find a project by name or folder.

In a project's own scope, its `PLAN.md` is one Plan section: every phase with its progress, and the current phase's tasks listed under it. Lines tagged for the project from elsewhere gather under "Tagged #name", each with its file.

Items open at their line in the editor that fits where they live: Obsidian for vault notes, Xcode for Swift, the editor a project's `.vscode` folder names, or your code editor. Settings › Open In › Projects with their own editor gives a project or vault its own editor, ahead of all of those. A project's ⓘ, on its health card, sets the same override and shows where the project lives and what it was detected as. With [Space Command for Obsidian](https://space-command.ca/help/obsidian/) on in a vault, Obsidian opens its notes at the item through the plugin. Without it, or with a version too old to take the line, a note opens at its top, and a one-time card at the top of Tasks or Posts suggests the plugin (Get Plugin opens its page; Not Now puts the card away). Settings › Integrations › Space Command for Obsidian says how many vaults have it on and whether any need an update, and Get Plugin… opens the same page; it only reads the vaults, never installs. `spacecommand://reveal?path=<absolute path>&line=<n>` (plus optional `text` and `heading`) shows the panel on that item from Obsidian or anywhere else.

The Posts tab lists every project's writing: a Hugo site's posts, a vault's notes (and a promoted folder's), and a repo's `README.md` and `docs/`. Each shows its drafts, then its three most recent, with More for the whole project by year; in All, a quiet repo or vault shows only when it has a draft. A note is a draft with `working_on:` or `draft: true` in its front matter, or `#draft` on its title or a tag line. Click a note or doc to open it in your editor; a doc the docs-behind check names says "may be out of date". Sites nested inside a project (a theme's example site, say) wait on one card per project, where you can show each. A draft's `working_on:` note, when it has one, shows in place of its section and date; a site that keeps its note under another key can name it in Settings › Hugo Sites (Draft note). Click a post to see its intro, note, date and file, with Focus, Edit, Preview and Publish for a draft, or Edit, Preview and View on site once the site's `public/` folder has the page; its title's → opens its detail, with the rest of its front matter; double-click to open it in your editor. A site's header has ▶ to run its `hugo server` (the port opens it, ■ stops it, and every server stops when you quit) and + for a new post: type a title, pick the section to create it in, and Create Draft writes it with `hugo new` when `hugo` is installed, or on its own when it isn't; ⌘Z removes it while it's unchanged. Right-click to unpublish, and ⌘Z undoes either. In one site, a row of years over the list jumps to that year's posts. Its name opens the live site; right-click it to Hide Posts. A line under its header folds out the site's details (its folder, config, content and live address) and ends with Site settings…, which opens the site's group in Settings › Hugo Sites: New posts (Match each section, a folder or a single file as most of that section's posts are, or Folders, or Single files), how many recent posts show, and the Draft note field. A site whose config lives in `config/_default/` counts too.

Double-click any task or idea to open it at its line.

The Clipboard tab keeps your last few copies, on any tab, while the panel is open; Settings › Clipboard › Copies › Keep copies while the panel is closed (off by default) keeps them all the time, once macOS's Paste from Other Apps is set to Allow. It suggests a clean-up for each: Reflow (joins hard-wrapped lines and puts a blank line between paragraphs, headings and lists), Unindent (the common indent; Unindent ↳, after the first line; or Flush), Strip prompts, Markdown, Plain or Slack (one Format chip when more than one is offered, its menu holding the formats and Markdown's styles), Smart Quotes (curly quotes and dashes), a code block, or Notion's format. Each one is also in the Services menu, and Settings › Clipboard › Chips lists each on one line, its description in its tooltip: there it gets a keyboard shortcut (all unbound by default) and a switch that turns its chip off (Services and keyboard shortcuts stay), and ▸ opens Unindent's, Markdown's and Clean Link's own options, such as which Markdown styles the Format chip's menu lists. A copy with an indent to take out opens with Unindent on (Settings › Clipboard › Chips › Unindent ▸ On by default), in the mode its Starts at picks (Flush by default). Today shows your latest copy in one line under the focus card, and a click opens it on Clipboard, keeping the project you picked (Settings › Tasks › Today › Latest copy, on by default; Quiet hides it). A copied link or file path gets Open, and Clean Link (on by default) takes tracking parameters like `utm_*` and `fbclid` out of it first; Settings › Clipboard › Chips › Clean Link ▸ edits that list. Links in an opened copy are clickable. A long copy scrolls when opened. Copies that arrived as plain text show in a fixed-width font. A copy of numbered questions (a Claude session's, say) gets Q&A: answer each with its chips or a note, the recommended choice already picked, and Copy Answers puts "N. answer" lines on the clipboard to paste back. A copy of the agent map, from `/agent-map` in Claude Code, files under All copies and opens as each place's sessions, their roles and who they hand work to; Save as Reference keeps it, and saving a newer map replaces the old one. The trash at a copy's top right removes it, as does right-clicking it and choosing Remove. Copies are squashed as finished tasks are: each leaves the list once the delay in Settings › Clipboard › Copies › Squash clipboard copies has passed since it was copied (the next day, by default; or after 5 or 15 minutes). The newest copy, an opened one, and a Q&A copy with questions still unanswered stay until they're none of those. Choose Squash Clipboard Copies from the ⋮ to empty the list in view now; what you last copied still pastes, and ⌘Z brings the list back while the panel is open.

Settings › General › Panel › Show or hide the panel: a keyboard shortcut for the panel, unbound by default. Every other keyboard shortcut sits beside what it does.

Settings › Appearance › Appearance (System by default): the panel, About and Settings follow the system's light or dark mode, or stay Light or Dark.

A docked panel sits flush against its screen edge, the menu bar and the Dock, and its top or bottom edge can be dragged to change its height while it stays docked; dragging the header lets it go. Settings › General › Panel › Dock to screen edges (on by default) turns docking off: the panel then stays where it's let go. Settings › General › Panel › Keep panel in front: Never, When docked (the default) or Always, whether the panel stays over other apps' windows. Settings › General › Panel › Reopen where you left it (off by default) brings the panel back at launch as it was: shown or hidden, docked or floating, and where a floating panel stood. The panel lives on your desktops and stays off full-screen apps; opening it on one (the keyboard shortcut, the menu bar mark or Show Panel) shows it there for that time only.

Settings › General › Projects › Suggest folders that look like projects (on by default): off, no "Treat as project?" suggestions are made.

Quiet (off by default), in the header's ⋮, the menu bar mark's right-click menu, Settings › General › Projects, or on a keyboard shortcut set beside its switch there: projects with no activity past Stale after fold away. The picker ends each folder's projects with "Quiet (N)", the board and All tasks end with a "Quiet (N)" line that opens in place, and the menu bar mark hides its #p0 dot. It also hides Today's draft and copy lines and the Clipboard's question dots. A project with an open focus or #p0 stays out, and so does the scope you're in. Search still finds everything.

Settings › Appearance › Menu bar and Dock › Menu bar icon picks Monochrome (the default), Colour (the ␣ in Sage, drawn as Monochrome under Increase Contrast) or Hidden. Hidden is offered only while Show in Dock and app switcher is on or a panel keyboard shortcut is set, and the icon comes back if both go. While it's hidden in app mode, an open `#p0` shows as a Dock badge.

Settings › Appearance › Show fewer animations (off by default): the panel fades instead of sliding, as with the system's Reduce Motion, without changing other apps.

Settings › Appearance › Menu bar and Dock › Show in Dock and app switcher (on by default for now): Space Command shows in the Dock and ⌘-Tab. Choosing it there shows the panel, or brings it forward when it's covered, and the panel brings the app forward when it opens, so the menu bar shows Space Command's menus while you type in it. Hiding the panel hands the keyboard back to the app you came from. Off, it's a menu bar app only, and the panel leaves your work in front.

Settings › Appearance › Menu bar and Dock › Window buttons (on by default, as an experiment): red and green buttons at the panel header's top left, in place of the ␣⌘ badge (About moves to the ⋮ menu). Red hides the panel, as ⌘W does, and never quits. Green floats a docked panel, inset from its edge at two-thirds of the screen's height, and docks a floating one to the nearer edge; ⌥-click on green makes a floating panel full height where it is.

⌘1 to ⌘5 switch between the Today, Projects, Tasks, Posts and Clipboard tabs. ⌥⌘1 picks All.

Space Command Help, in the menu bar mark's right-click menu and the panel's ⋮, opens the help pages on space-command.ca. About links to them too.

Settings is a sidebar of panes, with Search at its top (⌘F) to find any setting by name. Settings › Folders: select a folder to see what it ignores, kept in its `.spacecommand.toml`, and the projects in it ("N projects in …"), each marked repo, vault or site, with Leave Out, which adds the project's folder to the ignores (⌘Z takes it back; the folder itself has none). A subfolder holding two or more projects, like `archive/`, is one row with its count, a disclosure and Leave Out All. Double-click an ignore to edit it; + offers Choose Folder… or Add Pattern. The first folder is selected when the tab opens. + picks folders inside it to leave out, and − takes one back. Submodules its `.gitmodules` names are offered in Sage, with Ignore. Symlinked folders aren't followed on their own: a link not yet followed is offered in Sage under its folder, and Follow watches where it points as a folder of its own, listed in Watched folders with a link icon and "Followed from", and the folder's `.spacecommand.toml` notes it (`follow = ["shared/"]`). To stop following one, select it in Watched folders and click −, which takes both back. Settings › Hugo Sites › Show posts for Hugo sites (on by default): off, a site's posts wait until you show the site from the Posts tab. Settings › Hugo Sites: "Treat Hugo sites inside a project as projects" (off by default) makes a Hugo site inside a project, like a `docs/` site, a project of its own instead of a suggestion. With it on, "Never treat these as Hugo sites" lists folders whose sites are fixtures and stay inside their project (their files are still read; a folder's ignores skip files): by default a theme's `exampleSite`, anything under `tests/`, `test/`, `testdata/` or `fixtures/`, and sites inside `themes/*/`. An entry names a folder at any depth inside the project. + and − add and remove entries, and a folder's `.spacecommand.toml` adds its own (`not_sites = ["demo/"]`). Each skipped site is listed in Settings › Advanced › Hidden, where Treat as Project makes it one. A folder made a project this way, or from a "Treat as project?" card, can be taken back with Stop Treating as Project, in its name's right-click menu or its ⓘ: it goes back to what it was, and ⌘Z undoes either step. A folder promoted in its `.spacecommand.toml` (`promote = [...]`) stays one until the file changes. In the Tasks scope menu and Posts' site menu, a nested project or site is indented under its parent. Settings › Hugo Sites › Preview holds the command Preview runs (`hugo server -D -F`), in the site's folder and from your shell's `PATH`; a blank field goes back to the default.

The Clipboard tab follows the picked project: All copies, or one project's or site's copies. A copy made while the panel is open belongs to the project or site in view on whichever tab is open; with the panel closed it goes to All copies unless it's tagged; a copy can name its own with a marker line, `␣⌘ Copy · in w42` (or `· in <scope>` at the end of a `␣⌘ Questions` line), or, from an app, the `ca.space-command.scope` pasteboard type. A path (`/…` or `~/…`) files it under the deepest project or site holding it. The tile hides a `␣⌘ Copy` line, and copying from the tile leaves it out; a scope that matches nothing goes to All copies and shows "in <scope>?" on the tile, and nothing is created. The app's own copies (a tile's Copy, Copy Answers, a saved item) carry the type too. A Posts site that isn't a project has a Clipboard scope of its own, "<name> (site)" when a project shares its name.

Settings › Licence (direct download only): paste a licence key, a `spacecommand://licence?key=` link or the whole email it came in; it shows who it's licensed to, with Copy Key and Remove Licence…. A licence link asks before it adds anything. A beta shows its beta key's owner and when it ends. A beta build runs 30 days from its build day, with a banner from day 27; without a beta key, or once it ends, it's read-only: everything shows, nothing is changed.

Save as Reference keeps a copy in the project's `REFERENCE.md` (Settings › Clipboard › References › Save copies to), listed under the project's Saved choice on Clipboard. In All copies it saves to that file at the top of a granted folder, such as `~/projects/REFERENCE.md` (Settings › Clipboard › References › All copies save to), listed under All copies' Saved.

A Terracotta dot beside the menu bar mark means there's an open `#p0` somewhere; its tooltip says how many, or names the one. Today lists them in a p0 card, under the focus card and progress line: each with its box to tick and "project · file:line" to open it, while the rows stay in their groups too. Settings › Appearance › Menu bar and Dock › Show a dot in the menu bar for #p0 tasks (on by default) turns the dot off; the card stays.

Changelogs (`CHANGELOG.md`, `CHANGES.md`, `HISTORY.md`) aren't read for tasks, since they mention tags in passing. A project's ⓘ can turn its changelog back on.

Settings › Tasks › Task files: Well-known files turns each file Space Command reads by name (`PLAN.md`, `BUGS.md`, `TODO.md`, `IDEAS.md`, `TESTING.md`, with their other names, `TEST.md` among them) on or off, for every folder, with how many your folders hold; these switches live in the app and are never written to files. Off, a file is read like any other note, so only its tagged lines count. Your formats lists a folder's own task formats from its `.spacecommand.toml`, with what each matches: + adds one (a pattern, how it's read, and what its items are, with a live count of the files it matches), − removes one, a bad entry can be fixed in place, and a custom pattern opens in the file. Every change keeps the file's comments and layout, and ⌘Z in Settings takes it back.

### Your files stay yours

- **Plain text is the source of truth.** Tasks and priorities are tags in your files, so they sync with everything else you keep.
- **Safe edits.** Before it writes, the app checks the file hasn’t changed since it read it. Only that line changes, and you can undo it.
- **Nothing leaves your Mac.** No account, no cloud, and no tracking. The app reads the folders you choose and what you copy, only while the panel is open unless you choose otherwise. The one exception: if you allow it, the app checks for updates, sending only its version number.

## Tasks and ideas

A tagged `###` heading makes every checkbox under it a task:

```
### This is a category or section #todo

- [ ] This is a single TODO
- [ ] This is an important task #p0
- [ ] This is an outlier, an idea #idea
- [x] ~~This task is complete and is struck-through~~
```

A tag on its own line makes that line an item:

```
There's some text here, and more text.

Oh, I randomly had an #idea

~~And this line has a task that is complete #todo~~

And more text.
```

Well-known files like `PLAN.md`, `TODO.md`, `BUGS.md`, and `TESTING.md` need no tags. Settings › Tasks › Your formats adds your own.

The + on a group's line adds a task there. Type it and press Return: it's written as `- [ ] text #todo` to the project's `TODO.md`, and the field stays open for the next one. Under the field, "to PLAN.md › Methods" says where it goes. Click it to pick the top of the file, one of its `##` sections, or another of the group's files for this one task. The section you last used in a file is picked next time. Right-click a section's heading for Add Task Here. Under a tagged `###` heading, the task goes in as a plain `- [ ] text`, since the heading carries the tag. If the project has no `TODO.md`, you're asked before it's made. Settings › Tasks › "Add new tasks to" names a different file. Vaults and loose folders get the + only when they already have that file.

Finished tasks stay in the list, struck through, for 5 minutes, then are squashed. Settings › Tasks › Today › Squash done tasks sets that: after 5 minutes (the default), after 15 minutes, or the next day. To clear them sooner by hand, right-click a section's heading or a group's line and choose Squash Done, or choose it from the ⋮ for the whole list. Your files aren't changed, ⌘Z brings the rows back, and the focus's section and group lead the list until the focus is done. Each squash, on its own or chosen, leaves a quiet line above the list for a minute ("Squashed 3 done tasks", with Undo); the minute starts only once the panel is shown. Copies rolling off the Clipboard tab get the same line. On Today, the ⋮ offers Squash in Today (or Squash in <project> with a project picked), which clears finished tasks and old copies together, with one line and one Undo for both; the newest copy, an open one and an unanswered Q&A copy stay. Today's Draft in progress line goes on the clipboard copies' delay, counted from your last edit, and Squash in Today clears it too ("Squashed 3 done tasks, 4 old copies, and a draft"); an edit brings it back, and the draft itself stays on Posts.

A focus can be more than one task. Right-click a section's heading for Focus Section, which writes `#focus` on the heading, or Focus File; a phase's line in `PLAN.md` for Focus Phase, which writes `#focus` on the phase's heading and opens the phase beside the current one; or a project's line for Focus Project. The card then shows the block: its name, how many tasks are open, and Next. A section or phase stays the focus until its last open task is ticked, which also takes its `#focus` off. Focus File, a post's Focus and Focus Project write nothing: Space Command keeps them, and Settings › Advanced › Reset the panel leaves them alone. A project's focus lasts until you choose Remove Focus. A `#focus` you type in a file yourself, on a line of its own or at the end of its title, still makes the whole file the focus, and Remove Focus takes it out.

Anything that can be the focus has Copy in its right-click menu: a task or idea row, the focus card and offer, a section, file or phase heading, a project, and a post. An item copies its text without its box or tags; a group copies its title, then its open items as a Markdown list; a post copies its title and its live address, or its file's path while it's a draft. Each copy is filed under its project on the Clipboard tab.

### Tags

| Tag | Meaning | Also read as |
| --- | --- | --- |
| `#todo` | An open task | `#todos` |
| `#todone` | A completed task | `#todones` |
| `#idea` | A captured idea | `#ideas`, `#ideation` |
| `#principle` | A principle to keep in view | |
| `#focus` | The top priority, first in every view | |
| `#p0` – `#p4` | Priority tiers, `#p0` highest | |
| `#snooze` | Hidden until you want it, with no dates | `#future`, `#snoozed` |

Wiki links (`[[note]]`, `[[note|alias]]`) show as their text, and open the note when the name matches one file in the same granted folder; embeds (`![[…]]`) are hidden.

A tag starts at the start of a line, after a space, or right after `(` or `[`, so a task can sit in your prose where the work is needed: "(#todo find link)". A wikilink (`[[…]]`, `![[…]]`) never holds a tag, so `[[#Setup]]` stays a link. Any other tag is a project or category. A line in one project tagged with another's name (`#b`) belongs to that project: you tick it off there, and where the line lives it shows read-only, with a click taking you to it. When a tag's name matches two projects, it links to neither until you pick one from the card Today and All tasks show. A struck-through line, or a box and tag that disagree, reads as done. Tags inside code blocks or inline backticks are never items.

A tag works on a line, a section, or a whole file. `#p0`–`#p4` and `#snooze` on a heading cover every task in its section without a tag of its own, the nearest heading winning; on the file's `#` title, or on a line of its own, they cover the whole file. A project tag there puts the whole file under that project. A `#todo`, `#idea` or `#principle` on a line of its own makes each checkbox line in the file, and each line starting `TODO`, an item of that kind; plain bullets and prose aren't. Ticking a TODO line strikes it through. In a project's scope, a Faint line under the list says what's snoozed ("Someday is snoozed · 2 tasks"), and a click opens it.

An `@handle` names who a task is assigned to or waiting on, and shows as a chip. There's no team list to keep: the people come from your tasks. Email addresses, dates like `@2026-10-17`, and `@today`, `@tomorrow` and `@yesterday` aren't handles.

### Keys

In a Tasks list, with the panel in front:

| Key | Does |
| --- | --- |
| ↑ ↓ | Select the previous or next item |
| Space | Complete or reopen it |
| 0 – 4 | Set its priority; the same number again clears it |
| F | Make it the focus, or take its focus away |
| S | Snooze it |
| Return | Open it at its line |
| Esc | Clear the selection |

The right-click menu shows each item's keys.

## Background

Space Command grew out of [warped-command](https://github.com/robotpony/warped-command), a similar plugin for Obsidian. It's more useful outside a single vault, across every folder you keep. A cut-down copy lives on as [Space Command for Obsidian](https://space-command.ca/help/obsidian/), for writing tasks in a vault, and [Space Command for VS Code](https://space-command.ca/help/vscode/) (early testing) does the same in VS Code, Cursor and VSCodium. Settings › Integrations lists them, with Request an Integration… for others.
