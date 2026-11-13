# Space Command for VS Code

Space Command for VS Code is an extension for writing tasks, ideas, and principles in VS Code, Cursor, and VSCodium, with the same tag rules Space Command reads. It adds commands to mark tasks done, set a focus, priority, or snooze, tidy tags, and move a task to another file. It suggests tags and dates as you type. It shows tags in Space Command's colours, in the editor and the Markdown preview, lets you tick a box with a click, and switches to Space Command at the line you're on.

**It's an early test.** Version 0.11.1 is for early testers, and it will change. Tell us what works and what doesn't.

**You don't need it.** Space Command reads your folders the same way with or without the extension, and your editor stays an ordinary editor. The extension is handy if you write tasks in VS Code: fewer tags to type, and fewer to get wrong.

The extension doesn't scan your folders or keep a list of tasks. It only writes when you choose a command, pick a suggestion, or tick a box, never in the background.

You need VS Code 1.90 or later, Cursor, or VSCodium.

## Download

[Download Space Command for VS Code 0.11.1](/help/downloads/space-command-vscode-0.11.1.zip) (zip, 25 KB)

Its SHA-256 checksum is `e63cfd0d2a56cc47e4ad01d2918b3fed6ab3a19a5f6c10dc93afddd45dd2ccec`.

## Install the extension

To install it:

1. Download the zip above.
2. Unzip it. You get a `space-command-vscode` folder holding `space-command-0.11.1.vsix`.
3. In VS Code, open the Extensions view with <kbd>⇧⌘X</kbd>.
4. Click **⋯** at the top of the view.
5. Choose **Install from VSIX…**.
6. Pick `space-command-0.11.1.vsix`.
7. Reload the window when VS Code asks.

Cursor and VSCodium install it the same way.

From Terminal, you can install it with one command instead:

```
code --install-extension space-command-0.11.1.vsix
```

Use `cursor` or `codium` in place of `code` for those editors.

## Commands

In a Markdown file, right-click in the editor, or open the command palette with <kbd>⇧⌘P</kbd> and type "Space Command". **Quick Add TODO** is in the command palette only.

| Command | Does |
| --- | --- |
| **Mark Done or Reopen** | Ticks a task, or opens it again |
| **Toggle Focus** | Adds or takes off `#focus` |
| **Toggle Snooze** | Adds or takes off `#snooze` |
| **Set Priority P0** to **P4** | Sets `#p0` to `#p4`, replacing any it had. On the right-click menu, they're under **Priority** |
| **Remove Priority** | Takes off `#p0`–`#p4` |
| **Convert to Tasks** | Turns the lines you've selected into tasks |
| **Make Task from Idea** | Turns an `#idea` into a task |
| **Tidy Tags** | Puts a line's tags in order |
| **Complete All Under Heading** | Ticks every open task under the tagged heading you're in |
| **Sort Block at Cursor** | Sorts the tasks under the heading you're in (see [Heading progress](#heading-progress)) |
| **Quick Add TODO** | Starts a new task on a blank line, or adds `#todo` to the end of the line you're on |
| **Move TODO to Another File…** | Moves the task to the end of a Markdown file you pick |
| **Open in Space Command** | Shows the line you're on in Space Command |
| **Show Version** | Shows the extension's version |

Each command works on the line you're on, on every task in a selection, or on the tasks under a tagged heading. On a tagged heading, **Toggle Focus** tags the heading itself, and **Mark Done or Reopen** does nothing, suggesting **Complete All Under Heading** instead. One <kbd>⌘Z</kbd> takes it back.

In `TODO.md`, `PLAN.md`, and the other well-known task files, a box with no tag counts as a task. **Mark Done** ticks it and adds no tag, as Space Command does.

## Move a task to another file

**Move TODO to Another File…** moves the task, idea, or tagged heading you're on to the end of another Markdown file in your workspace. A task takes its sub-items with it, and a tagged heading takes its whole section.

To move one:

1. Put the cursor on the task.
2. Choose **Move TODO to Another File…** from the command palette or the right-click menu.
3. Pick the file. The last ten files you moved to come first.

A task leaving a tagged heading takes the heading's tag with it, so it stays under the same project. The file it goes to is saved, unless it already had unsaved changes, and then it's left for you to save.

## Suggestions as you type

Type `#` for tags: Space Command's tags first, each with a hint (`#todo` task, `#p1` priority, `#snooze` snooze), then the tags already in the file, most used first.

Type `@` for dates and names:

- `@date` and `@today` write today's date, and `@tomorrow` and `@yesterday` write theirs.
- `@me` comes next.
- Then the names on the file's tasks.

To change how the date is written, pick a form in **Space Command › Date Format** in VS Code's Settings, such as `Tuesday, July 10th` or `2026-07-10`.

## Quick actions

Press <kbd>⌘.</kbd> on a task line for a short menu of what would change it: **Mark Done** or **Reopen**, **Focus** or **Remove Focus**, **Snooze** or **Remove Snooze**, **Priority P0** to **Priority P4**, **Remove Priority**, and **Make Task from Idea**. Only the actions that would change the line are listed. <kbd>⌥⌘.</kbd> runs the first straight away, marking the task done or reopening it.

## Keys

On a task line or a tagged heading in Markdown:

| Keys | Does |
| --- | --- |
| <kbd>⌘↩</kbd> | Mark Done or Reopen |
| <kbd>⌥⌘F</kbd> | Focus |

There, they take the place of VS Code's Insert Line Below and Replace, which still work everywhere else. Snooze, the priorities, and **Quick Add TODO** have no keys. To give them some, search "Space Command" in VS Code's Keyboard Shortcuts.

## Heading progress

Over a tagged heading, and over any heading with boxes in a task file such as `TODO.md`, a line shows the block's progress and actions:

```
1 of 3 | Sort | Complete All
```

- **Sort** puts the block's tasks in order.
- **Complete All** ticks every open task under the heading. It shows only while some are open.

**Sort Block at Cursor** does the same as **Sort**, from the command palette or the right-click menu.

The rules are the same as Space Command's and [Space Command for Obsidian](obsidian.md)'s: a task ticked in VS Code reads as done in Space Command, and the other way round.

## Tag colours

In Markdown files, tags show in Space Command's colours, each on a soft chip, in light and dark:

| Tag | Colour |
| --- | --- |
| `#p0` | Terracotta |
| `#p1` | Clay |
| `#p2` | Amber |
| `#p3` | Dim |
| `#p4` | Faint |
| `#idea` | Sage |
| `#triage` | Oak |
| `#fail` | Terracotta |
| `#snooze` | A dashed outline |
| Every other tag | Dim |

Done tasks are dimmed and struck through, with their tags faded, and so are sorted lines in a triage list.

A `#triage` heading, or a `#triage` line of its own, marks a list to sort in Space Command with Plan, Later, and Drop (see [Triage lists](triage.md)). The extension suggests the tag and colours it, but doesn't sort: its task commands leave those lines alone, saying "That line is for sorting in Space Command."

Beside the line number, a Leaf ring marks a task in focus, and a Terracotta dot marks a task at `#p0`.

To turn all of it off, clear **Space Command › Tag Colours** in VS Code's Settings.

## Click a box

Click a box to tick it, as in Obsidian. On a task, `#todo` becomes `#todone` with it, and one <kbd>⌘Z</kbd> puts both back. The pointer turns to a hand over a box.

Typing `x` into a task's box does the same: `#todo` becomes `#todone`. Clearing the box changes it back. One <kbd>⌘Z</kbd> undoes both your typing and the tag.

To turn it off, clear **Space Command › Click Boxes** in VS Code's Settings.

## The Markdown preview

In the Markdown preview:

- Tags show as chips in their colours, as in the editor.
- A done task's own text is dimmed and struck through. Its sub-items aren't.
- Boxes are drawn as real boxes, and clicking one ticks it.

A click in the preview ticks the box only when the file is open in the editor and its line hasn't changed since the preview drew it. It's one change, so one <kbd>⌘Z</kbd> in the editor takes it back.

The first time you click a box, VS Code may ask whether to let the extension open the link. Allow it. VS Code also lets you tell it not to ask again.

**Space Command › Tag Colours** turns off the preview's colours and boxes too.

## Switching between the apps

**Open in Space Command** shows the line you're on in Space Command.

To come back, choose VS Code as your code or Markdown editor in **Settings › Open In** (see [Choose your editors](setup.md#3-choose-your-editors)). Space Command then opens a task's file in VS Code, at its line.

## Check which editors have it

**Settings › Integrations › Space Command for VS Code**, in Space Command, shows where the extension is installed:

| It reads | Which means |
| --- | --- |
| ● On | At least one editor has it. Point at the dot for which, such as "VS Code and Cursor" |
| ● Update available | One of them has an older version. The dot's tooltip says which |
| ○ Not installed | None of your editors has it |

It only reads, and never installs anything. **Get Extension…** opens this page, as **Update…** does when there's a newer version. Once it's current, the button is **Learn More…**.
