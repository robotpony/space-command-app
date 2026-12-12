# ␣⌘ Space Command for VS Code

An extension for writing tasks in VS Code, Cursor and VSCodium, approximating [Space Command for Obsidian](../obsidian/). [Space Command](https://space-command.ca), the Mac app, finds and tracks your `#todo`, `#idea` and `#principle` lines; this helps you write them, and takes you to and from Space Command at a line.

## Installing

It works in VS Code 1.90 or later, Cursor, and VSCodium, with Space Command on your Mac. From the release zip:

1. Open the Extensions view (⇧⌘X).
2. Click ⋯ at the top of the view.
3. Choose Install from VSIX….
4. Pick the `.vsix` from the zip's folder.
5. Reload the window if it asks.

Or, in Terminal, run `code --install-extension space-command-<version>.vsix` (`cursor` or `codium` in place of `code`, for those).

## What it does

In any Markdown file, open the command palette and type "Space Command", or right-click in the editor:

- **Mark Done or Reopen** a task, **Toggle Focus**, **Toggle Snooze**, and set a **Priority** (P0 to P4) or remove it. Toggle Snooze snoozes until tomorrow (`#snooze/2026-12-20`, with tomorrow's date); once that day comes the item is awake again, and the tag stays as a record.
- **Snooze Until…**: Tomorrow, In a Week, In a Month, Pick a Date… or No Date (a plain `#snooze`).
- **Convert to Tasks** turns the lines you've selected into tasks; **Make Task from Idea** turns an idea into a task; **Tidy Tags** puts a line's tags in order.
- **Complete All Under Heading** ticks every open task under the tagged heading you're in, and **Sort Block at Cursor** puts its open tasks first, then by priority.
- **Heading progress**: over a tagged heading, how many of its tasks are done ("3 of 5"), with **Sort** and **Complete All** to click. In TODO.md, PLAN.md and other task files, every heading with boxes under it gets them.
- **Open in Space Command** shows the line you're on in Space Command.
- **Click a box** to tick it, or type `x` into it. On a task, `#todo` becomes `#todone` with it. To turn it off, clear Space Command › Click Boxes in Settings.
- **Tag colours**: tags in Space Command's colours (`#p0` Terracotta, `#p1` Clay, `#p2` Amber, ideas Sage, `#triage` Oak, `#fail` Terracotta, `#snooze` dashed until its day comes), done tasks and sorted `#triage` lines dimmed and struck, and a mark beside the line number for a focus or `#p0`. To turn it off, clear Space Command › Tag Colours in Settings.
- **In the Markdown preview**: the same tag colours and done tasks, and boxes you can click to tick.
- **Suggestions**: type `#` for Space Command's tags, each with a hint, then the file's own tags; type `@` for `@today`, `@tomorrow` or `@yesterday` (written as a date, in Space Command › Date Format), `@me`, and the names on the file's tasks.
- **Quick Add TODO** starts a task on a blank line, or adds `#todo` to a line with text. **Move TODO to Another File…** sends the task, idea or tagged heading you're on (with what's under it) to the end of a Markdown file in the workspace.
- **Quick actions**: on a task, idea or tagged heading, press ⌘. (or click the lightbulb) for Mark Done or Reopen, Focus, Snooze, Snooze Until…, a priority, or Make Task from Idea. ⌥⌘. marks it done straight away.

### Keys

On a task, idea or tagged heading in a Markdown file:

- ⌘↩ marks it done or reopens it.
- ⌥⌘F toggles its focus.

On those lines only, VS Code loses Insert Line Below (⌘↩) and Replace (⌥⌘F). Everywhere else, both keys work as usual. Snooze, the priorities and Quick Add have no keys; set your own in Keyboard Shortcuts (search "Space Command").

Each command works on the line you're on, on every task in a selection, or on the tasks under a tagged heading. It follows Space Command's own rules, and one undo puts it back.

To come back from Space Command, set VS Code as the editor in Space Command's Settings › Open In. The design is [`docs/design/vscode-command.md`](../../docs/design/vscode-command.md), and the rules every integration keeps are in [`integrations/README.md`](../README.md).

## Building

```bash
npm install
npm run build
npm test
scripts/install.sh   # packages a .vsix and installs it into VS Code, Cursor and VSCodium
npm run package      # the release zip for space-command.ca, in dist/
```

`npm run vsix` stops at the `.vsix`, in `dist/`. To install it by hand, run `code --install-extension dist/space-command-<version>.vsix`, or choose Install from VSIX… in the Extensions view's … menu.
