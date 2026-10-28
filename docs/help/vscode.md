# Space Command for VS Code

Space Command for VS Code is an extension for writing tasks, ideas, and principles in VS Code, Cursor, and VSCodium, with the same tag rules Space Command reads. It adds commands to mark tasks done, set a focus, priority, or snooze, and tidy tags, and it switches to Space Command at the line you're on.

**It's an early test.** Version 0.2.0 is for early testers, and it will change. Tell us what works and what doesn't.

**You don't need it.** Space Command reads your folders the same way with or without the extension, and your editor stays an ordinary editor. The extension is handy if you write tasks in VS Code: fewer tags to type, and fewer to get wrong.

The extension doesn't scan your folders or keep a list of tasks. It only writes when you choose a command, never in the background.

You need VS Code 1.90 or later, Cursor, or VSCodium.

## Download

[Download Space Command for VS Code 0.2.0](/help/downloads/space-command-vscode-0.2.0.zip) (zip, 12 KB)

Its SHA-256 checksum is `afbcd3412af85d9a721f628214ca5f6aa66633d8a85c65ddb3be5715cd41f6f9`.

## Install the extension

To install it:

1. Download the zip above.
2. Unzip it. You get a `space-command-vscode` folder holding `space-command-0.2.0.vsix`.
3. In VS Code, open the Extensions view with <kbd>⇧⌘X</kbd>.
4. Click **⋯** at the top of the view.
5. Choose **Install from VSIX…**.
6. Pick `space-command-0.2.0.vsix`.
7. Reload the window when VS Code asks.

Cursor and VSCodium install it the same way.

From Terminal, you can install it with one command instead:

```
code --install-extension space-command-0.2.0.vsix
```

Use `cursor` or `codium` in place of `code` for those editors.

## Commands

In a Markdown file, right-click in the editor, or open the command palette with <kbd>⇧⌘P</kbd> and type "Space Command".

| Command | Does |
| --- | --- |
| **Mark Done or Reopen** | Ticks a task, or opens it again |
| **Toggle Focus** | Adds or takes off `#focus` |
| **Toggle Snooze** | Adds or takes off `#snooze` |
| **Priority** | Sets `#p0` to `#p4`, or **Remove Priority** takes it off |
| **Convert to Tasks** | Turns the lines you've selected into tasks |
| **Make Task from Idea** | Turns an `#idea` into a task |
| **Tidy Tags** | Puts a line's tags in order |
| **Complete All Under Heading** | Ticks every open task under the tagged heading you're in |
| **Open in Space Command** | Shows the line you're on in Space Command |

Each command works on the line you're on, on every task in a selection, or on the tasks under a tagged heading. One <kbd>⌘Z</kbd> takes it back.

The rules are the same as Space Command's and [Space Command for Obsidian](obsidian.md)'s: a task ticked in VS Code reads as done in Space Command, and the other way round.

## Switching between the apps

**Open in Space Command** shows the line you're on in Space Command.

To come back, choose VS Code as your code or Markdown editor in **Settings › Open In** (see [Choose your editors](setup.md#3-choose-your-editors)). Space Command then opens a task's file in VS Code, at its line.

## Check which editors have it

**Settings › Integrations › Space Command for VS Code**, in Space Command, shows where the extension is installed:

| It reads | Which means |
| --- | --- |
| In VS Code | VS Code has it |
| In VS Code, Cursor, and VSCodium | All three have it |
| In VS Code · an update is available | One of them has an older version |
| Not installed | None of your editors has it |

It only reads, and never installs anything. **Get Extension…** opens this page.

## Coming

These are coming in later versions:

- Suggestions as you type `#` and `@`.
- Progress on tagged headings.
- **Sort** and **Complete all** on tagged headings.
