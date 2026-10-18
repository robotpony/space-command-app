# Tasks and ideas

Space Command finds tasks and ideas in the Markdown and text files you already keep. They're tags in your own files, so they sync, diff, and travel with everything else. This page covers the tags, the Tasks tab, and what happens to your files when you change an item.

## Where tasks come from

### A tagged section

A `###` heading with a tag makes every checkbox under it a task:

```
### Launch prep #todo

- [ ] Write the release notes
- [ ] Fix the crash on open #p0
- [ ] A dark icon, maybe #idea
- [x] ~~Book the domain~~
```

The heading shows as a label over its tasks. It has no box of its own: it's done when all its tasks are. A priority on the heading counts for every task under it.

### A tagged line

A tag on any line makes that line an item:

```
Some notes about the week.

Oh, I randomly had an #idea

~~Call the printer #todo~~
```

A struck-through line reads as done.

### Well-known task files

`PLAN.md`, `TODO.md`, and `BUGS.md` need no tags. Space Command reads their checkboxes and reports as they are. In a project's own scope, `PLAN.md` shows every phase with its progress, and the current phase's tasks listed under it.

Changelogs (`CHANGELOG.md`, `CHANGES.md`, and `HISTORY.md`) aren't read for tasks, since they mention tags in passing. A project's ⓘ can turn its changelog back on, with "Read CHANGELOG.md for tasks".

Tags inside fenced code blocks or inline backticks are never items, so you can write about `#todo` without making one.

## Tags

| Tag | Meaning | Also read as |
| --- | --- | --- |
| `#todo` | An open task | `#todos` |
| `#todone` | A completed task | `#todones` |
| `#idea` | A captured idea | `#ideas`, `#ideation` |
| `#focus` | The top priority, first in every view | |
| `#p0` – `#p4` | Priority tiers, `#p0` highest | |
| `#snooze` | Hidden until you want it, with no dates | `#future`, `#snoozed` |

Any other tag names a project or a category. A line tagged with a project's name (`#starter-timer`) belongs to that project, wherever the line lives:

- In that project, it's an ordinary row you can tick off.
- Where the line lives, it shows read-only, and a click takes you to it.
- In the project's own scope, it's listed under "Tagged `#starter-timer`", with its file.

A tag no project claims gets a group of its own.

When a tag matches two projects, it links to neither until you choose. Today and All tasks show a card: "`#app` matches 2 projects. Which does it mean?" Pick a project, or Not Now.

### People

An `@handle` on a task names who it's assigned to or waiting on, and shows as a chip:

```
- [ ] Send the cover proofs @sam #todo
```

There's no team list to keep: the people come from your tasks. Email addresses, dates like `@2026-10-17`, and `@today`, `@tomorrow`, and `@yesterday` aren't handles.

## The Tasks tab

The title at the top of the panel is the scope menu. Click it to choose what the tab shows:

- **Today**: your focus, every `#p0` and `#p1`, tasks in files changed today or yesterday, and ideas first seen in the last two days.
- **All tasks**: everything open, grouped by project.
- **All projects**: the projects board. See [Projects](projects.md).
- **A project**: just that project, with its health and plan above its tasks.

Under a separator, the Tasks and Ideas filters show either kind or both. With one off, the title says so ("Today · Ideas").

Items group by project. Folders that aren't projects group under their folder's name, and an Obsidian vault gets its own group. In each group, tasks come first and ideas follow.

Snoozed items stay out of Today. They show, dimmed, in their project's scope.

## Changing an item

Click an open task to select it and show its actions:

- `p0` to `p4` set its priority. Clicking the current one clears it.
- Snooze hides it from Today.
- Focus makes it the focus. On the focus itself, it reads Remove Focus.

Click the box to complete the task, or to reopen it.

Click an idea for its own actions:

- Snooze hides it.
- Let Go finishes it, the way completing a task does.
- Make a Task turns `#idea` into `#todo` on the same line.

The right-click menu has all of these, plus Open, Open With, and Show in Finder.

A row longer than two lines is cut short with "…", with its tags at the end of the second line. Clicking it shows the full text, along with its actions. To fold it again, click it a second time, press <kbd>Esc</kbd>, or pick another row. A finished task, or a line tracked in another project, opens its file instead.

### What gets written

Every change goes to the line in your file:

- Completing a tagged line ticks its box, if it has one, and changes `#todo` to `#todone`.
- Completing a task under a tagged heading ticks its box only.
- Completing a `BUGS.md` report moves it to the end of its `## Fixed` section.
- Priorities, snoozes, and focus add or remove the tag.

No dates are added. Before writing, Space Command checks that the file hasn't changed since it was read, and only that line changes. <kbd>⌘Z</kbd> undoes the last change while the panel has the keyboard.

Scanning never writes. If a box and a tag disagree, the item reads as done.

## Finished tasks

A task you finish stays in the list, struck through, through the next day, so a misclick is easy to undo. Then it rolls off.

To clear finished tasks sooner, use Squash Done:

- Right-click a section's heading or a group's line, and choose Squash Done, for that block.
- Choose Squash Done from the ⋮ menu for the whole list ("Squash Done in Today").

Your files aren't changed, and <kbd>⌘Z</kbd> brings the rows back.

Tasks that were already done the first time Space Command read their file never show, so your lists start clean.

## Adding a task

1. Click the + at the end of a group's line.
2. Type the task. Add `#p0` to `#p4` to set its priority.
3. Press <kbd>Return</kbd>.

The task is written as `- [ ] text #todo` to the project's `TODO.md`, and the field stays open for the next one. Press <kbd>Esc</kbd> to close it.

Under the field, a line such as "to TODO.md › Methods" says where the task goes. Click it to pick:

- Top of file.
- One of the file's `##` sections.
- Another of the group's task files, for this one task.

The section you last used in a file is picked next time.

To add a task to a particular section, right-click its heading and choose Add Task Here. Under a tagged `###` heading, the task goes in as a plain `- [ ] text`, since the heading carries the tag.

If the project has no `TODO.md`, you're asked before it's made. Settings › Tasks › "Add new tasks to" names a different file. Vaults and folders that aren't projects get a + only when they already have that file.

## Focus

`#focus` marks what you're working on now. A project can hold more than one, but its focus card shows one at a time: one set today first, then the highest priority, then the most recently changed file.

The focus card leads every tab. Click it to see where the item lives, and click that line to open it. The focus's section moves to the top of its group, and in Today and All tasks its group leads the list.

Today shows one focus across all your projects: the one you set most recently, then yesterday's, then by priority and how busy its project is.

### Setting a focus

Choose Focus on a task, press F, or type `#focus` in any editor.

If the project already has a focus, Space Command asks before replacing it, and names the one it replaces. Both lines change together, and <kbd>⌘Z</kbd> undoes both.

### When there's no focus

The card asks "What is your focus today?", at most once a day for each project:

- Later puts the question away until tomorrow.
- Select a `#todo` makes the next task you click the focus. <kbd>Esc</kbd> cancels.

### When you finish the focus

Tick off the focus and the card offers what's next, without picking it for you. It suggests another `#focus` in the same project, then the next focus in another project, then the next open task in the same file.

- Make It the Focus takes the suggestion and writes `#focus` to its line.
- Not Now leaves the project without a focus for the day.

The offer stays until you answer it.

## The menu bar dot

A Terracotta dot beside the ␣⌘ mark means there's an open `#p0` somewhere. It goes when the last one is done or snoozed.
