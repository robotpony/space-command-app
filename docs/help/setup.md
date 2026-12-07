# Setting up Space Command

Space Command lives in the menu bar, the Dock, and a panel at the edge of your screen. It reads the folders you choose and finds the projects, tasks, ideas, and posts in them. This guide takes you from opening the app to a panel full of your own work.

You need macOS 26 or later.

## 1. Open the app

To open the app:

1. Move Space Command to your Applications folder.
2. Open it.

The ␣⌘ mark appears in the menu bar, and the app's icon in the Dock. The first time, the welcome opens too (see [step 2](#2-follow-the-welcome)).

| To | Do this |
| --- | --- |
| Show the panel | Click the ␣⌘ mark. |
| Hide the panel | Click the ␣⌘ mark again. |
| Open the app's menu | Right-click or Control-click the ␣⌘ mark. |

The app's menu has **Show Panel**, **Quiet**, **Settings…**, **About Space Command**, **Space Command Help** (these pages), and **Quit Space Command**. While its dot shows, it leads with **Focus the `#p0s`**.

## 2. Follow the welcome

When Space Command opens with no folders, a welcome window takes you through four steps, with the ␣⌘ mark at the top of each. Nothing is read until you click **Scan Folders**, and nothing is written to your folders unless you add the tour.

The welcome has no title bar. Drag it by its background to move it. To close it at any step, click its close button, or press <kbd>Esc</kbd> or <kbd>⌘W</kbd>. What you've already chosen is kept.

![The welcome's first step, "Choose the folders you work in". A dashed box holds ~/projects, with Drop more here under it. Below it are Add Folder… and Continue.](shot:welcome-folders "The welcome's first step.")

### Choose the folders you work in

The step offers two ways in. Both open the folder picker:

| Card | Reads |
| --- | --- |
| **A folder of projects** | A folder such as `~/projects`. Every repo, vault, and site inside is added at once, however deep it sits. |
| **Projects one at a time** | Only the folders you pick, so there's nothing to filter later. |

To choose your folders:

1. Click one of the cards and pick your folders, or drop folders from the Finder onto the dashed box.
2. Add more with **Add Folder…**. To take one out, click its ⊖.
3. Click **Continue**.

### How should it read them?

Three defaults, set before anything is scanned. Each can be changed later in Settings.

| Setting | Starts | Does |
| --- | --- | --- |
| **Show posts for sites** | On | Lists each site's drafts and posts on the Posts tab |
| **Suggest folders that look like projects** | On | Suggests folders with a `PLAN.md` or numbered chapters. Each becomes a project only if you say yes |
| **Treat sites inside a project as projects** | On | Makes a site inside a repo, like its `docs/` site or blog, a project of its own |

A note under them says the Clipboard tab reads what you copy only while the panel is open, and that Settings can keep copies while it's closed (see [step 6](#6-allow-the-clipboard-optional)).

Click **Scan Folders** to read your folders.

While it reads them, the welcome shows how far it's got, such as "312 folders read · 14 projects so far", and each folder you chose appears with its project count as its scan finishes. A card under it shows a tip about Space Command every few seconds; **More tips** opens [Tips and special interactions](tips.md). The count so far is a rough one; the next step has the real count.

![The welcome during the first scan, "Reading your folders…". ~/projects shows with its 5 projects, then a spinner and "13 folders read · 5 projects so far", then a card with a tip about tags, and More tips under it.](shot:welcome-scanning "The first scan, with a tip.")

### The count

When the scan is done, the welcome says how many projects it found, such as "Found 12 projects", with a count for each folder.

Past 40 projects, it says "That's a lot of projects". Space Command handles that fine, but the lists will be long. To trim them:

1. Click **Review in Settings…**. **Settings › Folders** opens beside the welcome.
2. Open the folder, and click the eye with a slash, **Ignore**, beside each project you don't want (see [Leaving folders out](#leaving-folders-out)).
3. Click **Proceed** in the welcome.

[Quiet](focus.md#quiet) also folds away projects with no recent activity.

A folder with an Obsidian vault that doesn't have [Space Command for Obsidian](obsidian.md) yet offers it, with **Get Plugin…**. This step also offers the [tour](#take-the-tour).

### Keep it a key away

The last step sets how you reach the panel.

| Setting | Does |
| --- | --- |
| **Show the panel** | Click **Use ⌃⌥Space** for the suggested keyboard shortcut, or **Record Shortcut** to press your own |
| **Menu bar icon** | Picks **Monochrome**, **Colour**, or **Hidden** for the ␣⌘ mark (see [Menu bar or Dock](#menu-bar-or-dock)) |
| **Show in Dock and app switcher** | Keeps the app in the Dock and <kbd>⌘Tab</kbd> |
| **Open at login** | Opens Space Command when you log in (off to start) |

Click **Open Space Command**. The welcome closes and the panel opens, on Today.

### Take the tour

The tour is a small project of tasks to try things on. The welcome offers it at the count, as "Add a tour?".

To add the tour:

1. Under "Add a tour?", pick the folder it goes in from the **In** menu.
2. Click **Add Tour**.

Space Command writes one file, `Space Command Tour/Tour.md`, into that folder, and treats it as a project. It's never written again, so the tour is yours to edit. If your folders have a Hugo site and **Show posts for sites** is on, the tour has a section for it too.

![The Space Command Tour project on Tasks, at 0 of 7. Under "Try these" are five tasks: Click the → above to see this file, Tick this box in the panel, Click this one, then give it p1, Click this one, then Focus, and Click this one, then Snooze; search still finds it. Under "Your Hugo site" are two more: On Posts, press ▶ on a site to preview it, and Press + on it to start a draft post. One idea is listed too: A thought on any line can be an #idea.](shot:tour "The tour, as it starts.")

Each task says what to try, and the file changes as you do it. A struck-through line and a tag in backticks show what Space Command reads and what it skips.

Once every task is ticked or snoozed, a card leads Tasks: "**Tour done.** You've ticked, prioritized, focused, and snoozed: that's onboarding finished. The tour can go now." Its **Next:** link opens this page. The card shows on Tasks only, with All or the tour's project picked, and not during a search.

![The tour project with every task finished: its card's line reads "Active today · 6 done", and the progress line reads 6 / 6. The Tour done card sits under them. It reads "Tour done. You've ticked, prioritized, focused, and snoozed: that's onboarding finished. The tour can go now.", then "Next: Setting up Space Command", then Keep Tour and Remove Tour.](shot:tour-done "The card once the tour is done.")

| To | Do this |
| --- | --- |
| Keep the tour project | Click **Keep Tour**. The card doesn't come back. |
| Remove it | Click **Remove Tour**. Its folder moves to the Trash. |
| Remove it before you're done | Right-click the tour project's name, and choose **Remove Tour…**. |
| Bring it back | Press <kbd>⌘Z</kbd> right after removing it. |

If you've changed the tour beyond ticks and tags, Space Command asks before removing it.

### Adding folders later

To add a folder:

1. Open **Settings › Folders**: press <kbd>⌘,</kbd> and click **Folders** in the sidebar.
2. Under "Watched folders", click **+**.
3. Choose a folder you keep your work in, such as `~/projects`, `~/writing`, or an Obsidian vault.
4. If that one folder is a project, you can type what it should show as under **Project name**. Leave it empty to use the folder's name. With two or more folders chosen, it's ignored.
5. Click **Add**.

You can also drop folders from the Finder onto the Folders list. A dropped folder has no name field; rename it afterwards (see [Renaming a project](projects.md#renaming-a-project)).

Once a new folder is read, the panel opens on it: on its project when it holds one, or on Today when it holds several.

Each folder's row shows its name, with its path under it, and "Scanning…" while the app reads it. When something's wrong, such as files not downloaded from iCloud or a problem in its `.spacecommand.toml`, the row shows an Amber dot and "Needs a look". Point at the dot to see what. A Sage `.spacecommand.toml` on the row means the folder has that file (see [Leaving folders out](#leaving-folders-out)); right-click the row and choose **Open .spacecommand.toml** to see it.

![Settings › Folders. The sidebar lists the panes, with Search at its top. The pane opens with ‹ › before its title, then a card: "Choose the folders Space Command reads, and what it skips in each. Learn more…". Watched folders, with "Space Command reads these, and every folder inside them." under it, lists projects, with ~/projects under the name and a › at its end, and + under the list. Advanced and Licence and Updates sit apart at the sidebar's foot.](shot:settings-folders "Settings › Folders.")

Click a folder's row to open its page, titled **Folder**. Its card shows the folder's name in bold, with its path under it, then a line that says what the folder is, when there's something to say. When the folder is itself a project or a vault, the line starts with its kind, such as "Git repo" or "Hugo site · .spacecommand.toml". A site is named by its tool (**Hugo site**, **Jekyll site**, **Hexo site**, **Eleventy site**, **Astro site**, or **Markdown blog**), even when it's a Git repo too. Files not downloaded and problems in its `.spacecommand.toml` follow in Amber, and a folder that can't be reached reads "Isn't available". Then come its **Projects**, the projects inside the folder ("No projects inside this folder." when there are none), and its **Ignored paths**. **‹** goes back to the list.

A folder's name is its own folder's name unless you change it. To rename it, click **Rename…** on its card, type the name, and click **Rename**. **Use Folder Name** goes back to the folder's own name. The name shows in the panel too: tasks and ideas in the folder but outside any project are grouped under it on Tasks, and the picker and each row's source use it. A watched folder that's itself a project has one name: renaming either renames both (see [Renaming a project](projects.md#renaming-a-project)).

![A watched folder's page in Settings › Folders, titled Folder, with ‹ › before the title. Its card reads projects in bold, with ~/projects under it and Rename… at its right. Projects, with "Projects Space Command found inside this folder." under it, lists each project, marked repo, vault, or site, with a pencil to rename it and an eye with a slash to ignore it. Ignored paths, with "Folders and files Space Command never reads, or anything inside them. Adding a path creates its .spacecommand.toml." under it, reads "Nothing ignored here yet.", with + and − under it. At the foot, "Stop watching this folder", with "Nothing in the folder changes." and Stop Watching….](shot:settings-folder "A watched folder's own page.")

To stop watching a folder:

1. In **Settings › Folders**, click the folder's row to open its page.
2. Click **Stop Watching…**, at the page's foot.
3. Click **Stop Watching** to confirm.

Or right-click the folder's row and choose **Stop Watching…**. Nothing in the folder changes.

### What counts as a project

Space Command finds Git repos, Obsidian vaults, and Hugo sites. A folder you choose can be a project itself. With **Treat sites inside a project as projects** on, a site of any kind inside a project, such as a Jekyll blog in a repo, becomes a project too.

Some folders look like projects without being one, such as a folder with a `PLAN.md` or numbered chapters. Space Command suggests these under the projects board, and they only become projects if you say so.

To answer a suggestion:

1. Click the title, and choose **All projects**.
2. Find the suggestion under the board, such as "**essays** looks like a project".
3. Click **Treat as Project** to make it one, or **Not Now** to put it away.

Press <kbd>⌘Z</kbd> to take back a promotion you just made. Later, a project's right-click menu offers **Stop Treating as Project**.

**Settings › Advanced › Hidden** brings back a suggestion you put away. To stop suggestions altogether, turn off **Settings › General › Projects › Suggest folders that look like projects**.

### Leaving folders out

Dot folders, `node_modules`, `.build`, and `DerivedData` are skipped everywhere, and so is anything your `.gitignore` names.

A folder's page in **Settings › Folders** lists its projects, each with an eye with a slash, for **Ignore**. To ignore one:

1. In **Settings › Folders**, click the folder's row to open its page.
2. Find the project in its list.
3. Click its eye with a slash, "Ignore this folder".

The project's folder joins that folder's ignored paths, and its tasks leave the panel at once. Press <kbd>⌘Z</kbd> to bring it back, or select it under **Ignored paths** and click **−**. "Updating…" shows beside the list's header until the change is read.

Each project is marked as a Git repo, an Obsidian vault, a Hugo site, another site inside a project, or a folder you made a project. Point at the mark to see which.

A subfolder holding two or more projects, such as an `archive/`, is one row, folded. Click anywhere on its row to see the projects in it, and again to fold it. **Ignore All** ignores the whole subfolder.

To skip more in one folder:

1. In **Settings › Folders**, click the folder's row to open its page.
2. Under **Ignored paths**, click **+**.
3. Choose **Choose Folder…** to pick folders inside it, then click **Ignore**. Or choose **Add Pattern**, type a pattern such as `*.bak` or `build/`, and press <kbd>Return</kbd>.

Ignored paths are folders and files Space Command never reads, or anything inside them. To change one, double-click it, edit it, and press <kbd>Return</kbd>. It stays where it is in the list. Press <kbd>Esc</kbd> to cancel, or <kbd>⌘Z</kbd> afterwards to take it back.

A folder whose name starts with `!` or `#` is written with a backslash before it, such as `\!old-projects/`, since a leading `!` would let a folder back in and a leading `#` starts a comment.

The list is kept in a `.spacecommand.toml` file in that folder, so it travels with the folder. A folder without one says "Adding a path creates its .spacecommand.toml." under the heading. Space Command writes it one ignore a line, so it's easy to read and edit by hand. The same file can name test sites to keep out of projects, with `not_sites` (see [Posts](posts.md)).

A Git submodule is offered for ignoring in one place:

- If it's a project, its row under **Projects** says "submodule". Its eye with a slash ignores it.
- If it isn't, a Sage line under **Ignored paths** reads "app/vendor/ is a submodule, from .gitmodules.", with **Ignore**.

### Symlinked folders

Space Command doesn't follow symlinked folders on its own. A link that isn't followed is offered in Sage under its folder in "Watched folders", as "shared/ → ~/elsewhere/shared".

To watch where it points:

1. In **Settings › Folders**, click **Follow** beside the link.
2. Approve its target in the dialog that opens.

The target is listed in Watched folders after the folder holding the link, with a link glyph, and its page's card reads "followed from …". The folder's `.spacecommand.toml` notes the link, as `follow = ["shared/"]`.

To stop following it:

1. In **Settings › Folders**, click the followed folder's row to open its page.
2. Click **Stop Following…**, at the page's foot, and confirm.

Or right-click its row and choose **Stop Following…**.

## 3. Choose your editors

Items open at their line in the editor that fits where they live. Space Command tries these in order, and the first match wins:

| Order | Opens in |
| --- | --- |
| First | A project override from **Settings › Open In** |
| Then | The editor the folder's `.spacecommand.toml` names |
| Then | Obsidian, for Markdown in a vault, while **Vault Markdown opens in Obsidian** is on |
| Then | Xcode, for source files in an Xcode project or Swift package |
| Then | VS Code, or another editor in its family, for a project with a `.vscode` folder |
| Then | A JetBrains IDE, for a project with an `.idea` folder |
| Then | Your code and Markdown editors from **Settings › Open In** |
| Last | The system default |

With [Space Command for Obsidian](obsidian.md) on in a vault, a note opens with the cursor on the item's line. Without it, or with Warped Command older than 0.60.0, Obsidian opens the note at its top. The first time that happens, a card at the top of Tasks or Posts suggests the plugin: **Get Plugin** opens its page, and **Not Now** puts the card away.

To choose your editors:

1. Open **Settings › Open In**.
2. Pick your **Code editor**. The one Space Command found is marked "Detected".
3. Pick a **Markdown editor**, or leave it as "Same as code editor".

To give one project its own editor:

1. Open **Settings › Open In**.
2. Under **Projects with their own editor**, click **+**.
3. Choose the project.
4. Pick its editor.

## 4. Set a keyboard shortcut for the panel

The welcome's last step offers <kbd>⌃⌥Space</kbd>. If you skipped it, the panel has no keyboard shortcut until you set one.

To set or change it:

1. Open **Settings › General**.
2. Under **Panel**, click the recorder beside "Show or hide the panel".
3. Press the keys you want, such as <kbd>⌃⌥Space</kbd>, which is free on most Macs.

Press <kbd>Esc</kbd> to stop recording without a change. To clear the shortcut, click the ⓧ beside it, or press <kbd>Delete</kbd> while recording. If another app has those keys, the recorder says "In use elsewhere".

The keyboard shortcut shows the panel, brings it forward when other windows cover it, and hides it when it's in front.

## 5. Mark your first focus

Space Command is built around one thing at a time. The focus leads every view, on the focus card at the top of the panel.

To set a focus in your files:

1. Open a file with a task in any editor.
2. Add `#focus` to the task's line.
3. Save the file.

```
- [ ] Draft the chapter on starters #focus
```

If nothing has a focus, the card asks "What is your focus today?" once a day.

To pick a focus from the card:

1. Click **Select your `#focus`**.
2. Click what you want: a task, a section's heading, a phase, a project's name, or, on Posts, a draft.

**Later** puts the question away until tomorrow.

See [Focus and calm](focus.md) for queueing several, and [Tasks and ideas](tasks.md) for the tags Space Command reads.

## 6. Allow the clipboard (optional)

The Clipboard tab cleans up what you copy. macOS asks every time an app reads the clipboard, until you allow it. Space Command only appears in macOS's list after the first time it asks, so start with a copy.

To allow access:

1. Copy some text.
2. Open the panel's Clipboard tab.
3. Click the copy.
4. Answer macOS's alert.
5. Click **Open System Settings** on the card that appears.
6. In **Privacy & Security › Paste from Other Apps**, set Space Command to **Allow**.

The tab notices the change right away. Until you allow it, each copy is read only when you click it. Text you copy shows on the tab while the panel is open, on any tab, or all the time with **Settings › Clipboard › Keep copies while the panel is closed**.

## Menu bar or Dock

Space Command shows in the Dock and the app switcher, like any app, until you say otherwise.

With **Settings › Appearance › Show in Dock and app switcher** on:

- Clicking the Dock icon, or choosing the app with <kbd>⌘Tab</kbd>, shows the panel.
- The menu bar has the app's own menus: Space Command, Edit, View, Window, and Help.
- Hiding the panel hides the app too, so you land back where you were.

Turn it off to keep Space Command to the menu bar alone. The ␣⌘ mark and your keyboard shortcut still show the panel. Opening it takes the keyboard, with Space Command's menus in the menu bar while it's up, and hiding it hands the keyboard back to the app you were in.

**Settings › Appearance › Menu bar icon** picks how the ␣⌘ mark looks:

| Icon | Looks |
| --- | --- |
| **Monochrome** | The menu bar's own colour (the default) |
| **Colour** | The ␣ in Sage, the ⌘ in the menu bar's colour. With Increase Contrast on, it draws as Monochrome |
| **Hidden** | No mark. Offered only while Space Command is in the Dock or has a keyboard shortcut for the panel, so you can always reach the panel |

If you turn off the last of those while the icon is hidden, the mark comes back, and Settings says so.

## Window buttons

The panel has two window buttons at its top left, red and green, as other Mac windows do.

| Button | Does |
| --- | --- |
| Red | Hides the panel, as <kbd>⌘W</kbd> does. Space Command keeps running. |
| Green, on a docked panel | Floats it, in from its edge, at about two-thirds of the screen's height |
| Green, on a floating panel | Docks it to the nearer edge |
| <kbd>⌥</kbd>-click green, on a floating panel | Makes it full height where it is |

A docked panel sits flush against its side of the screen, the menu bar, and the Dock. Drag its inner side edge to change its width, and it stays docked. Drag its top or bottom edge, or the side against the screen, and it floats at the size you dragged it to. You can also let the panel go by dragging its header, the filter bar's blank space, or the last few points of a list. Let go of a floating panel with its bottom edge below the screen and it shortens to fit, with its top staying where you dropped it. At its minimum height, it moves up instead.

**Settings › General › Panel › Keep panel in front** sets whether the panel stays over other apps' windows:

| Choice | Does |
| --- | --- |
| **Never** | The panel can be covered like any window, docked or not |
| **When docked** | A docked panel stays in front; a floating one can be covered (the default) |
| **Always** | The panel stays in front, docked or not |

To keep the panel from docking at all, clear **Settings › General › Panel › Dock to screen edges**. A panel dropped near an edge then stays where you let it go, and opens where you last left it while Space Command runs. The green button makes it full height where it is, and **When docked** works as **Never**.

To have the panel come back as you left it when Space Command starts (shown or hidden, docked or floating, and where it was), turn on **Settings › General › Panel › Reopen where you left it**. It's off by default. A floating panel whose screen is gone opens on one that's there. **Settings › Advanced › Reset the panel** forgets where it was.

The panel lives on your desktops, and stays off full-screen apps. To see it over one, open it there with the keyboard shortcut, the ␣⌘ mark, or **Show Panel**. It stays for that time only, and leaves when you move to another Space or hide it.

The buttons are coloured while the panel is in front, and grey while it isn't.

## Settings

Open Settings with <kbd>⌘,</kbd>, or **Settings…** in the ⋮ menu or the ␣⌘ mark's menu. The sidebar lists its panes, with **Advanced** and **Licence and Updates** apart at its foot, and <kbd>⌘F</kbd> finds a setting by its name or a word for it.

Each pane starts with a card that says what it's for. Its **Learn more…** opens the pane's help page. Under the card, each group of settings has a heading, with a line that explains the group where it needs one.

**‹** and **›**, before the pane's title, go back to the pane or page you saw last, and forward again, as in System Settings. They follow you across the sidebar and search too, and <kbd>⌘[</kbd> and <kbd>⌘]</kbd> do the same. With nowhere to go, they're grey.

Each pane, in the sidebar's order:

### General

| Setting | Does |
| --- | --- |
| **Startup › Launch at login** | Opens Space Command when you log in |
| **Panel › Show or hide the panel** | Sets the panel's keyboard shortcut (see [Set a keyboard shortcut for the panel](#4-set-a-keyboard-shortcut-for-the-panel)) |
| **Panel › Dock to screen edges** | Docks the panel when you drop it near a screen edge (on by default; see [Window buttons](#window-buttons)) |
| **Panel › Keep panel in front** | Whether the panel stays over other apps' windows: **Never**, **When docked** (the default), or **Always** |
| **Panel › Reopen where you left it** | Brings the panel back at launch as you left it: shown or hidden, docked or floating, and where it was (off by default) |
| **Projects › Quiet** | Folds projects with no activity past Stale after into a **Quiet (N)** line on the projects board, and hides the `#p0` dot, Today's draft and copy lines, and the Clipboard's question dots. A project with a focus or a `#p0` stays out (off by default; its ⓘ says the same; see [Quiet](focus.md#quiet)). The recorder beside its switch sets a keyboard shortcut for it |
| **Projects › Draft in progress** and **Latest copy** | Show the draft you changed last and your latest copy under Today's focus card (both on by default; see [What Today lists](tasks.md#what-today-lists)). The draft's line leaves on the **Squash clipboard copies** delay. |
| **Projects › Suggest folders that look like projects** | Suggests folders with a `PLAN.md` or numbered chapters as projects, under the projects board (on by default) |
| **Projects › Stale after** | When a project, and a task on Today's Stale, reads as stale: 14, 30, 60, or 90 days without activity (30, by default) |

### Appearance

| Setting | Does |
| --- | --- |
| **Theme › Appearance** | Picks System, Light, or Dark |
| **Menu bar and Dock › Menu bar icon** | Picks the ␣⌘ mark's look, or hides it (see [Menu bar or Dock](#menu-bar-or-dock)) |
| **Menu bar and Dock › Show a dot in the menu bar for `#p0` tasks** | Shows the Terracotta dot beside the ␣⌘ mark, and a badge on the Dock icon, while any `#p0` task or bug is open. Ideas don't count (on by default; see [The menu bar dot](focus.md#the-menu-bar-dot)) |
| **Menu bar and Dock › Show in Dock and app switcher** | Keeps Space Command in the Dock and <kbd>⌘Tab</kbd> (see [Menu bar or Dock](#menu-bar-or-dock)) |
| **Dates › Format** | How dates are written: "Sep 4th, 2026" (the default), "4 September 2026", "2026-09-04", or your Mac's own form, such as "Sep 4, 2026". Each comes with or without **relative within 30 days**, which writes a date in the last 30 days as "2 days ago" or "yesterday" |

### Folders

| Setting | Does |
| --- | --- |
| **Watched folders** | The folders Space Command reads, one row each, by name with the path under it. **+** adds one, or drop one from the Finder (see [Adding folders later](#adding-folders-later)). Click a row to open the folder's page, with **Rename…** on its card |
| **Projects**, on a folder's page | The projects found in the folder, to rename, ignore, or review (see [Renaming a project](projects.md#renaming-a-project) and [What counts as a project](#what-counts-as-a-project)) |
| **Ignored paths**, on a folder's page | Folders and files never read in the folder (see [Leaving folders out](#leaving-folders-out)) |
| **Stop Watching…**, on a folder's page | Stops reading the folder, after asking. Nothing in it changes. A followed folder has **Stop Following…** |
| **Follow a symlinked folder** | Reads a linked folder's target as part of the folder (see [Symlinked folders](#symlinked-folders)) |

### Open In

| Setting | Does |
| --- | --- |
| **Editors › Code editor** and **Markdown editor** | The editors files open in (see [Choose your editors](#3-choose-your-editors)) |
| **Editors › Vault Markdown opens in Obsidian** | Opens Markdown in an Obsidian vault in Obsidian, whatever the Markdown editor (on by default; shown while Obsidian is installed) |
| **Projects with their own editor** | Gives a project an editor of its own |

### Integrations

Each row shows a dot and a word: **On**, **Update available**, or **Not installed**. Point at the dot for the details, such as which vaults or editors. The button follows: **Get Plugin…**, **Get Extension…**, or **Download…** when it's not installed, **Update…** when there's a newer one, and **Learn More…**, opening its help page, when it's current.

| Setting | Does |
| --- | --- |
| **Space Command for Obsidian** | Whether the Obsidian plugin is on in your vaults, and whether any need an update (see [Check which vaults have it](obsidian.md#check-which-vaults-have-it)) |
| **Space Command for VS Code** | Whether VS Code, Cursor, or VSCodium has the extension, and whether an update is available (see [Space Command for VS Code](vscode.md)) |
| **Space Command for Claude Code** | Whether the Claude Code plugin is installed, and whether an update is available, with **Copy Install Steps**, which copies the Terminal commands, and **Download…**. With an older version installed, they're **Copy Update Steps** and **Update…** (see [Space Command for Claude Code](claude-code.md)) |
| **Request an Integration…** | Opens a new mail to support@space-command.ca, titled "Integration request", with your version filled in. Nothing is sent until you send it. |

![Settings › Integrations. Its card reads "Use Space Command inside Obsidian, VS Code, and Claude Code. Learn more…". Under Plugins and extensions, "Space Command in the other apps you use: Obsidian, VS Code, and Claude Code.", Space Command for Obsidian shows a hollow dot and Not installed, with Get Plugin…. Space Command for VS Code shows an Amber dot and Update available, with Update…. Space Command for Claude Code shows a hollow dot and Not installed, with Copy Install Steps and Download…. Request an Integration… sits under them.](shot:settings-integrations "Settings › Integrations.")

### Tasks

| Setting | Does |
| --- | --- |
| **Today › Squash done tasks** | Sets how long finished tasks stay in the list: **After 5 minutes** (the default), **After 15 minutes**, or **The next day**. Search still finds them (see [Finished tasks](tasks.md#finished-tasks)) |
| **Snooze › Snooze for** | Sets how long <kbd>S</kbd> snoozes a task: **1 Day** (the default), **2 Days**, **1 Week**, **1 Month**, or **No Date**. It comes back that morning, and the Snooze menu still offers every length (see [Snooze](focus.md#snooze)) |
| **New tasks › Add new tasks to** | Names the file new tasks go to, in each project's top folder (`TODO.md`, by default). You're asked before one is made |
| **Well-known files** | Turns each well-known task file on or off: `PLAN.md`, `BUGS.md`, `TODO.md`, `IDEAS.md`, and `TESTING.md`, each with the other names it goes by. All on, by default; one that's off reads as a plain note |
| **Your formats** | A folder's own task formats, kept in its `.spacecommand.toml` and tried before the well-known files. With several folders, pick the folder beside the heading. **+** adds one: the files it takes, how they're read, and whether their items are tasks, ideas, principles, or bugs |

### Sites

| Setting | Does |
| --- | --- |
| **Posts › Show posts for sites** | Lists each site's posts on the Posts tab, whatever its system. Off, a site's posts wait until you show it there (on by default; see [Which sites show](posts.md#which-sites-show)) |
| **Preview › When Preview starts** | What your browser does once the preview server is up: **Open the site in the background** (the default), **Open the site in front**, or **Don't open it**. Preview on a post always opens its page in front (see [Preview](posts.md#preview)) |
| **Sites inside projects › Treat sites inside a project as projects** | Makes a site of any kind inside a project a project of its own in the picker (on by default; see [Microsites as projects](posts.md#microsites-as-projects)) |
| **Sites inside projects › Never treat as sites** | Folders that look like sites but aren't, such as test fixtures. It's folded under the switch above, with its count, and shows only while that switch is on. Click it to see and change the list |
| **Site settings** | One row per site, with its system, such as "Hugo". Click a row to open the site's page, and **‹** to go back. The page's card names its system (**Hugo**, **Jekyll**, **Hexo**, **Eleventy**, **Astro**, or **Markdown blog**) and its folder. Under **New posts**, it shows where its new posts go and sets where Save to Post puts its **Images**. For every system but a blog, it also sets the **Draft note**'s field and, under **Preview**, the site's own **Command** (see [The command](posts.md#the-command)). Under **Posts**, **Recent** says how many of its posts count as recent, and a folder you made a blog has **Stop Treating as Blog**. Search Settings for a site's name to open its page (see [Site settings](posts.md#site-settings) and [Markdown blogs](posts.md#markdown-blogs)) |

### Clipboard

| Setting | Does |
| --- | --- |
| **Copies › Keep copies while the panel is closed** | Keeps copies with the panel hidden, once Paste from Other Apps is set to Allow (off, by default) |
| **Copies › Keep images** | Gives screenshots, images, and files copied in Finder tiles of their own, kept on this Mac only. An image over 20 MB isn't kept (on by default; see [Images and files](clipboard.md#images-and-files)) |
| **Copies › Squash clipboard copies** | Sets how long copies stay on the Clipboard tab (the next day, by default; see [Squashing copies](clipboard.md#squashing-copies)), and how long Today's draft line stays after your last edit, as its ⓘ says |
| **Chips** | The tools on a copy's tile: turns each chip on or off, with its keyboard shortcut. Off hides the chip only, as the note under the switches says (see [Choosing the chips](clipboard.md#choosing-the-chips)) |
| **Unindent ▸ On by default** and **Starts at** | Whether a copy with an indent opens with Unindent on (on, by default), and the mode it opens in (Flush, by default). The ⓘ beside **Starts at** explains the modes (see [Unindent](clipboard.md#unindent)) |
| **Clean Link ▸** | The tracking parameters Clean Link takes out (see [Copied links](clipboard.md#copied-links)) |
| **References › Save copies to** | Names the file saved references go to (`REFERENCE.md`, by default) |
| **References › All copies save to** | Picks the watched folder whose `REFERENCE.md` All copies saves to (asked on the first save, with several folders; see [Saving a reference](clipboard.md#saving-a-reference)) |

### Advanced

| Setting | Does |
| --- | --- |
| **Ignored in every folder** | Folders and files Space Command never reads in any watched folder, or anything inside them, such as `node_modules` (see [Leaving folders out](#leaving-folders-out)) |
| **Git › Honour .gitignore** | Skips what each repo's `.gitignore` leaves out |
| **Hidden** | Brings back the suggestions, health checks, and tag links you put away, and the test sites kept inside their project ("Nothing hidden." when there are none; see [Bringing things back](projects.md#bringing-things-back)) |
| **Start over › Read every folder again** | Reads every folder from scratch, with **Read Again**. Your settings and history stay. |
| **Start over › Reset the panel** | Starts the panel over, as on first launch, with **Reset…**, after asking. It clears each tab's scope, the open tab, the daily focus prompts, focus offers, open focus cards, and the panel's side and width. Your folders, your settings, and the focus you set on files and projects stay |

### Licence and Updates

| Setting | Does |
| --- | --- |
| **Licence**, or **Beta** in a beta | What this copy runs as: "Alpha", with **What's New…**, "This beta needs a beta key", or who the key is for (see [Alpha builds](#alpha-builds) and [Beta builds](#beta-builds)) |
| **Licence key**, or **Beta key** in a beta | The field to paste a key into, with **Add Licence** (**Add Key** in a beta) |
| **Updates › Check for updates automatically** | Looks for a new build on its own. Under it are the version you have and **Check Now** |

## Alpha builds

Until licences go on sale, a build without a key is an alpha. It runs for 14 days from the day it was built.

| When | You see |
| --- | --- |
| Before then | **Settings › Licence and Updates** reads "Alpha", with the day it runs until, and **What's New…**, which opens the [changelog](/changelog/) |
| The last 3 days | "This alpha ends Thursday. Update to keep going.", with **Check for Updates** |
| After the 14th day | "This alpha has ended. Everything still shows; update to make changes." Nothing is changed until you update |

A key lifts it. To add one, paste it into the field in **Settings › Licence and Updates**, and click **Add Licence**.

## Beta builds

A beta build runs for 30 days from the day it was made. It needs a beta key, which comes with your invitation.

To add your beta key:

1. Copy the key, or the whole email it came in.
2. Open **Settings › Licence and Updates**.
3. Paste it into the field.
4. Click **Add Key**.

The key is checked on your Mac, and the app unlocks at once, with no relaunch. **Settings › Licence and Updates** then shows who the key is for and the beta's last day.

| When | You see |
| --- | --- |
| No beta key yet | "This beta needs a beta key." under the focus card, with **Add Key…**. Everything shows, but nothing is changed |
| The last 3 days | "This beta ends Friday. Update to keep going.", with **Check for Updates** |
| After the 30th day | "This beta has ended. Update to make changes." Everything still shows, but nothing is changed until you update |

A beta checks for updates on its own, so you're offered the next beta before this one ends. To stop that, turn off **Settings › Licence and Updates › Check for updates automatically**, and it stays off. Release builds ask first, as below.

## Your files stay yours

Space Command reads your folders and never writes to them on its own. When you tick off a task or set a priority, it checks that the file hasn't changed since it read it, and changes only that line. Press <kbd>⌘Z</kbd> to undo.

Nothing leaves your Mac. There's no account, no cloud, and no tracking. If you allow it, the app checks space-command.ca for updates, sending only its version number. A beta checks without asking. **Send to Session** hands your answers to a Claude Code session, and what that session sends on is up to Claude Code.
