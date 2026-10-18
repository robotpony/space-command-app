# Setting up Space Command

Space Command lives in the menu bar and in a panel at the edge of your screen. It reads the folders you choose and finds the projects, tasks, ideas, and posts in them. This guide covers the first run, from opening the app to a panel full of your own work.

You need macOS 26 or later.

## 1. Open the app

1. Move Space Command to your Applications folder.
2. Open it.

The ␣⌘ mark appears in the menu bar. Click it to show the panel, and click it again to put the panel away. Right-click it for About Space Command, Settings…, Show Panel, Space Command Help, and Quit Space Command. Space Command Help opens these pages.

## 2. Choose your folders

Space Command reads nothing until you choose a folder. Until you do, the panel says "Add a folder to see its tasks."

1. Click Open Settings… in the panel, or press <kbd>⌘,</kbd> (Command-comma).
2. Open the Folders tab.
3. Click +, or drop a folder from the Finder onto the list.
4. Choose the folders you keep your work in, such as `~/projects`, `~/writing`, or an Obsidian vault.
5. Click Open.

Each folder shows "Scanning…" while the app reads it, then what it found: projects, an Obsidian vault, symlinked folders, or files not downloaded from iCloud.

A good first choice is the one folder that holds your repos. You can add more later, and removing a folder with − never changes its files.

### What counts as a project

Space Command finds Git repos, Obsidian vaults, and Hugo sites. A folder you choose can be a project itself.

Some folders look like projects without being one, such as a folder with a `PLAN.md` or numbered chapters. These are suggested under the All projects board, and only become projects if you say so:

- Treat as Project makes it one.
- Not Now puts the suggestion away. Settings › Advanced › Hidden brings it back.

### Leaving folders out

Dot folders, `node_modules`, `.build`, and `DerivedData` are skipped everywhere, and so is anything your `.gitignore` names. To skip more in one folder:

1. In Settings › Folders, select the folder.
2. Under "Ignored in", click +.
3. Choose the folders inside it to leave out.

The list is kept in a `.spacecommand.toml` file in that folder, so it travels with the folder. A submodule listed in `.gitmodules` is offered with Ignore.

### Symlinked folders

Space Command doesn't follow symlinked folders on its own. To watch where a link points:

1. In Settings › Folders, select the folder that holds the link.
2. Under "Symlinked folders", click Follow beside the link.
3. Approve its target in the dialog that opens.

The target is listed under the folder it's linked from, with "Followed from" and a link mark. Unfollow takes it back.

## 3. Choose your editors

Items open at their line in the editor that fits where they live. The first match wins:

1. A project override from Settings › Open In.
2. The folder's `.spacecommand.toml`, if it names an editor.
3. Obsidian, for Markdown in a vault.
4. Xcode, for source files in an Xcode project or Swift package.
5. VS Code, or another editor in its family, for a project with a `.vscode` folder.
6. A JetBrains IDE, for a project with an `.idea` folder.
7. Your code and Markdown editors from Settings › Open In.
8. The system default.

Settings › Open In shows the code editor it detected. Pick another, or set a separate Markdown editor. Under Project overrides, + gives one project its own editor for every file in it.

## 4. Set a hotkey for the panel

The panel has no hotkey until you set one.

1. Open Settings › Shortcuts.
2. Under Panel, click the recorder beside "Show or hide the panel".
3. Press the keys you want. <kbd>⌃⌥Space</kbd> (Control-Option-Space) is free on most Macs.

The hotkey shows the panel, brings it forward when other windows cover it, and hides it when it's in front.

## 5. Mark your first focus

Space Command is built around one thing at a time. Add `#focus` to any task line in your files, in any editor:

```
- [ ] Draft the chapter on starters #focus
```

It leads every view, on the focus card at the top of the panel. If nothing has a focus, the card asks "What is your focus today?" once a day, with two choices:

- Later puts the question away until tomorrow.
- Select a `#todo` makes the next task you click the focus.

See [Tasks](tasks.md) for the tags Space Command reads.

## 6. Allow the clipboard (optional)

The Clipboard tab cleans up what you copy. macOS asks every time an app reads the clipboard, until you allow it. Space Command only appears in macOS's list after the first time it asks, so start with a copy:

1. Copy some text.
2. Open the Clipboard tab, and click the copy.
3. Answer macOS's alert.
4. Click Open System Settings on the card that appears.
5. In Privacy & Security › Paste from Other Apps, set Space Command to Allow.

The tab notices the change right away. Until you allow it, each copy is read only when you click it, and the tab only watches while the panel is open.

## Other settings to know

- Settings › General › Launch at login opens Space Command when you log in.
- Settings › General › Keep panel in front floats the panel over other apps' windows. It's off by default.
- Settings › General › Appearance picks System, Light, or Dark.
- Settings › General › Health sets when a project reads as stale and when its docs may be out of date (30 days each, by default).
- Settings › Tasks › "Add new tasks to" names the file new tasks go to (`TODO.md`, by default).
- Settings › Advanced › Reset panel state starts the panel over, as on first launch. Your folders and settings are kept.

## Your files stay yours

Space Command reads your folders and never writes to them on its own. When you tick off a task or set a priority, it checks that the file hasn't changed since it read it, changes only that line, and lets you undo with <kbd>⌘Z</kbd>.

Nothing leaves your Mac. There's no account, no cloud, and no tracking. If you allow it, the app checks space-command.ca for updates, sending only its version number.
