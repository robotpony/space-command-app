# Clipboard

The Clipboard tab keeps your last few copies while the panel is open, and suggests a clean-up for each. Text from a terminal comes out unwrapped, rich text comes out as Markdown, and any copy can become a task or a saved reference.

The tab only watches while the panel is open. Copies are kept in memory only, and gone when you quit, unless you save one as a reference.

## Allowing access

macOS asks every time an app reads the clipboard, until you allow it. Space Command only appears in macOS's list after the first time it asks, so start with a copy:

1. Copy some text.
2. Click the copy in the Clipboard tab.
3. Answer macOS's alert.
4. Click Open System Settings on the card that appears. Not Now puts the card away.
5. In Privacy & Security › Paste from Other Apps, set Space Command to Allow.

The tab notices the change right away, with no relaunch. Until you allow it, each copy is read only when you click it.

If Space Command is set to Deny, the tab can't list what you copy, and a card says so. Click Open System Settings on it to change the setting.

Passwords and other concealed copies are never read.

## Cleaning up a copy

Each copy shows its first lines, its age, and, in Sage, what Space Command noticed, such as "Shell prompts" or "Hard-wrapped Markdown".

1. Click a copy to open it.
2. Turn clean-ups on or off. The suggested one is already on.
3. Click Copy.

The preview shows the result. Click it to see the original. Nothing changes until you click Copy, which puts plain text, HTML, and rich text on the clipboard at once, so the copy pastes well anywhere.

| Clean-up | Does |
| --- | --- |
| Unwrap | Joins hard-wrapped lines, and starts each paragraph at the margin |
| Strip prompts | Drops `$ ` from the start of each line |
| Markdown | Turns copied rich text into Markdown, links kept |
| Plain | Takes Markdown's marks out |
| Smart Punctuation | Curly quotes, dashes, arrows, and ellipses, outside code |
| Verbatim | Keeps every character, as a fenced code block |
| Slack | Slack's format: bold headings, `*bold*`, `_italic_` |
| Notion | Makes Obsidian's links, embeds, and callouts plain, and removes Space Command's tags |

Markdown and Plain are either-or. Verbatim keeps every space, so it can't be combined with Unwrap, Plain, or Smart Punctuation.

### Markdown styles

Click the Markdown chip while it's on to step through its styles. The chip names the one in use:

- **Markdown**: `## Heading`, `-` bullets, `*` emphasis, inline links.
- **Markdown · Bold headings**: a `**Heading**` line.
- **Markdown · Stars**: `*` bullets.
- **Markdown · Plain links**: plain heading lines, `_` emphasis, and bare URLs.

The style is remembered, and every clean-up that writes Markdown uses it.

## Turning a copy into a task

1. Open a copy.
2. Click Add as Item.
3. Edit the line, and pick `#todo` or `#idea`.
4. Click the file to pick another, if you like.
5. Click Add Task, or Add Idea.

The file you used last is picked next time.

## Saving a reference

Save as Reference keeps a copy in a project's `REFERENCE.md`, for text you reach for often: links, snippets, a list of commands.

1. Open a copy.
2. Click Save as Reference.
3. Edit the title. It starts as the copy's first line.
4. Click Save.

In All copies, choose a project first. If the project has no `REFERENCE.md`, you're asked before it's made. Each reference is a `##` section, with its clean-ups applied. <kbd>⌘Z</kbd> undoes the save.

A project's scope lists its references under Saved. Click one to copy it, or click → to open the file. Settings › Tasks › "Save references to" names a different file. It's never read for tasks.

## Copies by project

The scope menu offers All copies, then each project. A copy belongs to the project in view when it's made, so a project's scope shows the copies you made while working on it.

## Clearing copies

- Choose Clear Clipboard History from the ⋮ menu to empty the list in view: a project's copies in its scope, or every copy in All copies.
- Right-click a copy and choose Remove to take just that one off the list.

The system clipboard keeps what you copied, but after a clear, opening the panel again doesn't list it until you copy something new. <kbd>⌘Z</kbd> brings back the last clear or removal, one step at a time, until the panel is hidden.

## From any app

Each clean-up is also in the Services menu, as "Space Command: Unwrap" and so on, and changes the selected text in place.

Settings › Shortcuts › Clipboard can give each clean-up a hotkey. It changes what's on the clipboard in place, ready to paste. None is set until you set one.
