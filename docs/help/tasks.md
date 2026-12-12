# Tasks and ideas

Space Command finds tasks and ideas in the Markdown (MDX included) and text files you already keep. They're tags in your own files, so they sync, diff, and travel with everything else. This page covers the tags, the Tasks tab, and what happens to your files when you change an item.

## Where tasks come from

### A tagged section

A heading tagged `#todo`, `#idea`, or `#principle` makes the list under it items of that kind: every checkbox, at any depth, and every plain bullet at the list's outer level. A bullet indented under one is a note on it. The section ends at the next heading:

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

The old bakery had a sign (#todo find link) in the window.
```

A struck-through line reads as done.

A long line can wrap onto the next one: indent the second line, and it stays part of the item, tags and all (see [wrapped lines](markdown.md#rule-8)).

A tag can start right after `(` or `[`, so a task can sit inside a sentence, as `(#todo find link)` or `[#todo GAP: the bake times]` does. Its row shows the whole line, with the tag as a chip inside the brackets. `(#p1)` sets a priority the same way. A number, such as "(#123)", is never a tag.

### A whole file

A line of only `#todo`, `#idea`, or `#principle`, at the left margin, makes every checkbox line in the file an item of that kind, and every line starting "TODO". The same tag at the end of the file's `#` title does too:

```
# Groceries #todo

- [ ] Rye flour
- [ ] Sea salt
TODO: ask about bulk yeast
- the good butter, if they have it
```

That's three tasks. Plain bullets and prose stay as they are, and the title itself isn't an item. A `##` or deeper heading's tag still covers only its section. Ticking a "TODO" line with no box strikes it through.

### Well-known task files

`PLAN.md`, `TODO.md`, `BUGS.md`, `IDEAS.md`, and `TESTING.md` need no tags, nor do their other names: `TODOS.md`, `ISSUES.md`, `TESTS.md`, and `TEST.md`. Space Command reads their checkboxes and reports as they are. With a project picked on Tasks, its `PLAN.md` shows each phase with its progress, and the current phase's tasks listed under it. Click any phase to list its tasks, and again to fold it. An open phase shows a **+** when you point at it, which adds a task to that phase. Finished phases fold into one line at the top, such as "✓ 10 phases done"; click it to list them. From 0.175.0, a line in `PLAN.md` tagged `#todo` without a box is a task in its phase too, and ticking it writes `#todone`. Test files have boxes of their own; see [Test rounds](#test-rounds).

To stop reading one of them by name:

1. Open **Settings › Tasks**.
2. Under **Well-known files**, turn off its switch.

Each switch shows how the file is read. A switch applies to every folder and is kept in the app, never written to your files. Turned off, the file is read like any other note, so only its tagged lines count.

Changelogs (`CHANGELOG.md`, `CHANGES.md`, and `HISTORY.md`) aren't read for tasks, since they mention tags in passing.

To read a project's changelog for tasks:

1. Pick the project, and click its card's line to open it.
2. Click the **Project info** line at the foot of the card.
3. Turn on **Read CHANGELOG.md for tasks**.

### Your own task files

A folder can name its own task files, such as `notes/*.txt` or every `ROADMAP.md`. These formats are kept in the folder's `.spacecommand.toml`, so they travel with it. **Settings › Tasks › Your formats** lists the chosen folder's formats, each with how it's read and what its items are. They're tried in that order, before the well-known files. A folder without a `.spacecommand.toml` gets one when you add its first format.

To add a format:

1. Open **Settings › Tasks**.
2. Under **Your formats**, choose the folder.
3. Click **+**.
4. In **Files**, type a pattern, such as `**/ROADMAP.md`. The line under it names the files it matches as you type.
5. Pick how it's read in **Read as**: Checkbox list, Header report, Tagged lines, or Plan.
6. Pick what its items are in **Items are**: Tasks, Ideas, Principles, or Bugs.
7. Click **Add Format**.

To remove one, select it and click **−**.

A format that can't be read shows why, and its line in the file, in terracotta. Use its **Read as…** menu to fix it in place. A format with its own regular expression, or one with a problem **Read as…** can't fix, has **Edit in File…**, which opens the file at that format.

Changes keep the file's comments and layout. Press <kbd>⌘Z</kbd> in Settings to take one back.

Tags inside fenced code blocks or inline backticks are never items, so you can write about a tag without making one. Neither are tags in an image's alt text or in a link's address; a link's text still counts. A wiki link, `[[…]]` or `![[…]]`, never holds a tag, so `[[#Setup]]` stays a link to a heading.

## Tags

The tags look in these pages as they do in the panel.

For the exact rules, with a numbered example for each edge case, see [Markdown for Space Command](markdown.md).

A row shows its line as written, with each tag as a chip where you wrote it, `#todo` and `#focus` included. So `Read about the .plan file (#todo link history)` keeps its words and its brackets in order. To write a tag without making one, put it in backticks: `` `#todo` `` shows as code, and the line isn't a task.

| Tag | Meaning | Also read as |
| --- | --- | --- |
| `#todo` | An open task | `#todos` |
| `#todone` | A completed task | `#todones` |
| `#idea` | A captured idea | `#ideas`, `#ideation` |
| `#principle` | A principle: an item of its own kind, beside tasks and ideas | `#principles` |
| `#focus` | The top priority, first in every view | |
| `#p0` `#p1` `#p2` `#p3` `#p4` | Priority tiers, `#p0` highest | |
| `#snooze` | Set aside until you take it off; `#snooze/2026-12-20` sets it aside until that day (see [Snooze](focus.md#snooze)) | `#future`, `#snoozed` |
| `#triage` | A list to sort into your plan (see [Triage lists](triage.md)) | |

### Tags on a heading or a whole file

A tag can cover more than its own line:

| Tag | On a `##` or deeper heading | On the file's `#` title, or a line of only tags |
| --- | --- | --- |
| `#p0`–`#p4`, `#snooze` | Every task in its section | Every task in the file |
| A project's name | Every task and idea in its section, its subsections' included, under that project too | Every task in the file, under that project |

A task's own tag still wins, so a `#p1` on a line under a `#p3` heading is `#p1`. A priority that comes from a heading ranks and filters like the task's own, but shows no chip, since the tag isn't on the task's line.

In a project's view, a section or file snoozed as a whole says so under the list, such as "Someday is snoozed · 2 tasks". Click it to open the file.

### Projects and categories

Any other tag names a project or a category. A line tagged with a project's name, such as `#starter-timer`, belongs to that project, wherever the line lives:

- In that project, it's an ordinary row you can tick off.
- Where the line lives, it shows read-only, and a click takes you to it.
- With the project picked, it's listed under "Tagged `#starter-timer`", with its file.

A project's name on a `##` or deeper heading brings its whole section into that project. There, the section lists under its own heading and the folder it's in, such as "Footer · w42", rather than under Tagged. On Today, on Tasks, and on the projects board, it shows in that project's group. It stays in its own project as well, and plain bullets stay plain.

A tag no project claims gets a group of its own.

When a tag matches two projects, it links to neither until you choose. Today and Tasks show a card: "`#app` matches 2 projects. Which does it mean?"

To link the tag:

1. Find the card on Today or Tasks.
2. Click the project it means, or **Not Now**.

### People

An `@handle` on a task names who it's assigned to or waiting on, and shows as a chip:

```
- [ ] Send the cover proofs @sam #todo
```

There's no team list to keep: the people come from your tasks. Email addresses, dates like `@2026-10-17`, and `@today`, `@tomorrow`, and `@yesterday` aren't handles.

## Today and the Tasks tab

Your tasks show on two tabs:

| Tab | Shows |
| --- | --- |
| **Today** | Your focus, the draft you changed last and your latest copy, a card of every open `#p0`, then every `#p0` and `#p1` in its group, tasks added or changed today or yesterday, and ideas first seen in the last two days |
| **Tasks** | Everything open, grouped by project |

### Picking a project

The title at the top of the panel names the project you're in, or what All is on that tab, such as **All today** or **All tasks**. Click it to pick another:

1. Click the title.
2. Type part of the project's name, or find it in the list.
3. Click it, or press <kbd>Return</kbd>.

The picker lists All first, named for the tab you're on, such as **All tasks** or **All posts**, then **All projects**, which opens the [projects board](projects.md#the-projects-board) on Today, then **Today**, up to five of the projects All today lists, in the same order, the focus card's project first, then each folder's projects, with their health dot and activity bars. The project you're on isn't repeated under **Today**, and a ✓ marks it where its dot would be. **Settings › Tasks › Today** shapes both lists. A folder that's itself a project has no heading: its row leads the group, with the projects inside it indented under it. An indented project reads its path inside its parent, such as "themes/fugu", while search and **Today** show its full name. With [Quiet](focus.md#quiet) on, quiet projects fold into a **Quiet (N)** line at the foot of their folder. Press <kbd>⌥⌘1</kbd> to go back to All from anywhere.

The pick holds on every tab, and the project's [card](projects.md#a-projects-card) leads each one. With a project picked, Today shows [what's next](projects.md#whats-next) for it, Tasks lists only its tasks, Posts shows its site or docs, and Clipboard its copies. A tab with nothing for the project says so, such as "No posts in starter-timer."

Right-click the title for the project's own menu: **Focus Project**, **Open**, **Project Info**, and the rest.

In Today and Tasks, click a project's name on its group's line to see that project's tasks.

### What Today lists

Under the focus card, two lines show where you left off, each with its age:

- **Draft in progress**: the draft you changed last, within **Stale after**: a post, or a draft note in a vault or a folder you made a project (see [Notes and docs](posts.md#notes-and-docs)). Click a post to open it on its own on Posts, or a note to open it in your editor. The line leaves the day after your last edit, or on **Squash in Today**, and comes back when you edit it again. The draft itself stays.
- **Latest copy**: the last thing you copied. Click it to open the copy on Clipboard.

Turn either off in **Settings › General › Projects**. [Quiet](focus.md#quiet) hides both. With a project picked, both show whatever those say.

Then come the `#p0` card and your tasks. Today goes by each task's own line, not its file. Editing one line of a busy `PLAN.md` brings in that task only, not every open one in the file. Tasks already in a file when Space Command first read it count as old.

On a first run, when nothing is new yet, Today fills from the open lines in your most recently changed files, newest first, with a line saying so: "Little is new yet, so these are from your most recently changed files." Once a line changes, Today goes back to its own rules.

Today keeps to a budget, so a busy day still reads at a glance. Your focus, the `#p0` card, every `#p1`, and ideas always show. The other rows fill up to 3 per project and 12 in all: finished rows first, then lines changed today, then yesterday, newest first.

| You see | Click it to |
| --- | --- |
| **N more**, at the end of a project | Show the rest of that project's rows. **Fewer** folds them again. They stay open until you leave Today. |
| **N more in K projects**, at the end of Today, with their names under it | List the projects that had no room. |

Finished rows keep their place until you choose **Squash Done**. The rows that take their place arrive with a Sage tint that fades.

When a file changes, rows it adds open into the list, and rows it takes out fade before the gap closes. With the system's Reduce Motion on, they appear in place with the Sage tint and leave without sliding.

Items group by project. Folders that aren't projects group under their folder's name, or the name you gave it in **Settings › Folders**, and an Obsidian vault gets its own group. In each group, tasks come first and ideas follow. Within a section, rows go by priority, then in the file's order. Today lists its rows the same way.

A file you're editing leads. For an hour after a file changes, its sections come first in their project and on Today, below your focus, the plan, and anything `#p0`, newest first. Once it's been quiet for an hour, it drops back to its usual place. While the pointer is over the list, the order holds still, so a file that keeps changing never moves a row out from under your click.

Snoozed items stay out of every list but **Snoozed** (see [The Snoozed list](#the-snoozed-list)). <kbd>⌘F</kbd> search still finds them, dimmed, with the moon button to bring them back.

A project's health is on its card, with the project picked (see [Projects and health](projects.md)).

### Today's filter bar

Today's filter bar holds search, then six choices. Only the choice that's on shows its name; point at the others for theirs.

| Choice | Shows |
| --- | --- |
| **All** | Today as described above, or [what's next](projects.md#whats-next) with a project picked |
| **Top** | Every `#p0` and `#p1`, however old, with no budget. A row older than two days says how old, such as "3 d" or "5 wk". |
| **Drafts** | Every open draft: posts on the sites you show, and drafts in your vaults and folders you made projects, by place, the one edited last first. A live draft keeps its half-filled ring. Click a post to open it on its own, or a note to open it in your editor. |
| **New** | Tasks and ideas added or changed since the start of the day, newest first, each with its time. Finished ones stay, struck through, until they clear. When a dated snooze ended this morning, **Unsnoozed today** leads, with what came back, then **Changed today** |
| **Stale** | What's gone untouched (see below) |
| **Snoozed** | What wakes in the next seven days, and snoozes with no date that have sat past **Stale after** (see [The Snoozed list](#the-snoozed-list)) |

![Today with Top picked, titled "All today · Top". Under the focus card, sourdough-book's "Retest the rye starter at a cooler 21°C" with #p1 and "3 d", and starter-timer's "Feeding reminder fires twice after a time-zone change" with #p0 and "2 d".](shot:today-top "Top: every #p0 and #p1, however old.")

![Today with New picked, titled "All today · New". Under "Unsnoozed today", with a sunrise, dotfiles' "Move the shell prompt to starship" is tinted and marked Unsnoozed. Under "Changed today", starter-timer's Release lists "Feeding reminder fires twice after a time-zone change" with #p0 and "Write the download page", and its Later lists two more tasks added earlier, each with the time it was added.](shot:today-new "New: what came back from a snooze this morning, then what you added or changed today.")

The focus card leads every choice. The draft and latest-copy lines, the progress line, and the `#p0` card show only on **All**. Anything but **All** shows in the title, as in "All today · Top".

**Stale** reaches past Today's two days, to what's been untouched longer than **Settings › General › Projects › Stale after** (30 days, by default), by when each line last changed. It lists them in blocks, each with its action on its line:

| Block | Lists | Action |
| --- | --- | --- |
| **Stale** | Open tasks, oldest first, with their age in Amber | **Snooze All** and **Squash Stale** |
| **Gone cold** | Drafts with no edit that long | None |
| **Failed tests** | Tests that failed | **Focus** (see [Failed tests as the focus](focus.md#failed-tests-as-the-focus)) |
| **Finished** | Done tasks and old copies still showing | **Squash**, as **Squash in Today** does |

![Today with Stale picked, titled "All today · Stale". Under "Stale · over 30 days", with Snooze All and Squash Stale, dotfiles' "Move the shell prompt to starship", its snooze date passed, 2 mo in Amber, and starter-timer's "The feeding log's dates read in UTC", 5 wk. Under "Failed tests", with Focus, starter-timer's Release checks: 5 passed · 3 failed, with T3, T5, and T8 marked failed.](shot:today-stale "Stale, with its blocks and their actions.")

- **Snooze All** snoozes every task in the block, with the same lengths as an item's **Snooze** (see [Snooze](focus.md#snooze)). One <kbd>⌘Z</kbd>, or the notice's **Undo**, takes them all back.
- **Squash Stale** writes nothing: the tasks leave Today and Stale until their line changes. Its notice reads "Squashed 3 stale tasks", with **Undo**.

Changing a task's text or tags, such as giving it a priority or snoozing it, counts as touching it, so it leaves Stale. On a fresh install, Stale fills only from files untouched longer than **Stale after**, and New starts empty.

### The filter bar

On Tasks, the filter bar, under the header, holds search and what the list shows. Each choice is an icon, and only the one that's on is named beside it. Point at the others for their names:

| Choice | Shows |
| --- | --- |
| **All** | Tasks and ideas |
| **Tasks** | Tasks only |
| **Ideas** | Ideas only |
| **Snoozed** | Every snoozed task and idea (see [The Snoozed list](#the-snoozed-list)) |
| **Plan** | Items from `PLAN.md`, with its phases |
| **Tests** | Items from `TESTING.md`, `TESTS.md`, or `TEST.md` |
| **Bugs** | Items from `BUGS.md` or `ISSUES.md` |

Plan, Tests, and Bugs narrow the list to one kind of file, tasks and ideas alike, and search looks only in those files. A file choice the project has no file for is greyed out. Tests show only under **All** and **Tests**, in every project, and the progress line doesn't count them.

Anything but **All** shows in the title, as in "All tasks · Ideas" or "starter-timer · Bugs". The focus card still shows whatever you pick.

To search, click the magnifier, or press <kbd>⌘F</kbd> (see [Search and the filter bar](keys.md#search-and-the-filter-bar)). The field opens over the choices. Its ⓧ, or <kbd>Esc</kbd>, clears it and folds it back. With nothing typed, its ⓧ also goes back to **All**. While you search, only the focus card and the results show. The other cards come back when you clear the search.

The small faint ⓧ at the bar's right end goes back to **All** when another choice is on. From **All**, it hides the bar. Press <kbd>⌘F</kbd> to show it again. It stays hidden until you show it, even after you quit. While it's hidden, the title still names the choice.

### The Snoozed list

**Snoozed**, on the filter bar after **Ideas**, lists every snoozed task and idea in the project, or in every project under All, in two blocks:

| Block | Lists |
| --- | --- |
| **Waking** | Items snoozed until a day, soonest first, each with the day it comes back |
| **No date** | Items snoozed with a bare `#snooze`, oldest first, each with how long it's sat |

![Tasks with Snoozed picked, titled "dotfiles · Snoozed". Under "Waking · soonest first", three dotfiles tasks, each with a pressed moon button in its checkbox's place, its #snooze date tag, and the day it comes back (Tue, Fri, Dec 19). Under "No date · oldest first", "Sync the dotfiles to the new laptop" and the idea "A dotfile for the oven thermometer", each with the moon, #snooze, and "2 mo".](shot:snoozed "Tasks › Snoozed: what wakes soonest, then what has no date.")

Each row shows the pressed moon button where its checkbox would be. Press it to unsnooze the item: the checkbox fades in, the row leaves, and an "Unsnoozed" line at the top of the list offers **Undo** until your next change. With nothing snoozed, the list says "Nothing snoozed."

Today's **Snoozed** is a shorter look, at tasks only:

| Block | Lists | Action |
| --- | --- | --- |
| **Waking this week** | What comes back in the next seven days | None |
| **Snoozed long** | Snoozes with no date unchanged longer than **Stale after** | **Squash Stale** |

![Today with Snoozed picked, titled "All today · Snoozed". Under "Waking this week ›", two dotfiles tasks coming back Tue and Fri. Under "Snoozed long › no date, over 30 days", with Squash Stale, "Sync the dotfiles to the new laptop", 2 mo.](shot:today-snoozed "Today › Snoozed: this week's wakings, and long snoozes with no date.")

Click a block's title to open the full list on Tasks › **Snoozed**. **Squash Stale** writes nothing: the tasks leave Today's Snoozed until their line changes.

The lists are read again when the day turns, so a snooze that ends overnight is back in its lists in the morning.

## Changing an item

To complete a task, click its box. Click it again to reopen it.

To change a task:

1. Click the task. Its actions open under it.
2. Click one:
   - `p0` to `p4` set its priority. Clicking the current one clears it.
   - **Snooze** sets it aside, until a day you choose or until you bring it back (see [Snooze](focus.md#snooze)). On a snoozed item it reads **Unsnooze**.
   - **Focus** makes it the focus. On the focus itself, it reads **Remove Focus**.

A task that takes its focus from its heading, with no `#focus` of its own, is put aside with **Snooze** instead, where Remove Focus would be. <kbd>F</kbd> does the same as <kbd>S</kbd>. Snooze writes `#snooze` on the task's own line, so the heading's next task takes the focus, and **Unsnooze** (or <kbd>⌘Z</kbd>) brings it back. The heading is never changed. If the heading is snoozed too, Remove Focus stays and explains, such as "Its focus comes from its heading, Goals."

To change an idea:

1. Click the idea.
2. Click one:
   - **Snooze** sets it aside, or **Unsnooze** brings it back.
   - **Let Go** finishes it, the way completing a task does.
   - **Make a Task** turns `#idea` into `#todo` on the same line.

The right-click menu has all of these, plus **Open**, **Open With**, and **Show in Finder**, then **Copy** (see [Copying from a menu](#copying-from-a-menu)).

A row longer than two lines is cut short with "…", with its tags at the end of the second line. Clicking it shows the full text, along with its actions. To fold it again, click it a second time, press <kbd>Esc</kbd>, or pick another row. A finished task, or a line tracked in another project, opens its file instead.

### Copying from a menu

Anything you can make the focus has **Copy** on its right-click menu: a task or idea, the focus card and the "what's next" offer, a section's or file's heading, a phase in a plan, and a project's line on Today or Tasks.

| Copy from | Puts on the clipboard |
| --- | --- |
| A task or idea | Its text as the row shows it, without the box or tags |
| A heading, phase, or project | Its title, then its open items as a Markdown list |
| A post, on Posts | Its title and its live address, or its file's path while it's a draft |

Each copy is filed under its project, or its post's site, on the [Clipboard tab](clipboard.md#copies-by-project), whatever's in view.

### Links

Links in tasks, ideas, and the focus card show in Sage, and underline when you hover over them. On a done or dimmed line, a link keeps that line's colour and a faint underline, which gets stronger on hover.

### Wiki links

Obsidian-style wiki links show as their text, styled like a link:

| In the file | Shows as |
| --- | --- |
| `[[note]]` | note |
| `[[note\|alias]]` | alias |
| `[[note#heading]]` | note › heading |

Click a link to open the note in your Markdown editor. That works when its name matches exactly one note anywhere in the same granted folder, as in an Obsidian vault. Otherwise the link reads as plain text, never a guess.

Embeds, `![[…]]`, are hidden. Your file isn't changed.

### What gets written

Every change goes to the line in your file:

- Completing a tagged line ticks its box, if it has one, and changes `#todo` to `#todone`.
- Completing a task under a tagged heading ticks its box only.
- Completing an untagged plain bullet, in a task file or under a tagged heading, gives it a ticked box.
- **Let Go** on an idea with no box strikes the line through.
- Completing a `BUGS.md` report moves it to the end of its `## Fixed` section.
- Priorities, snoozes, and focus add or remove the tag.

No dates are added. Before writing, Space Command checks that the file hasn't changed since it was read, and only that line changes. Press <kbd>⌘Z</kbd> to undo the last change while the panel has the keyboard.

If a change can't be saved, nothing is changed, and the message says why:

| The message | What to do |
| --- | --- |
| "Couldn't save TODO.md. Nothing was changed.", with the system's reason under it | Click **Open TODO.md** to look at the file. |
| "projects isn't available. Nothing was changed.", when Space Command lost access to the folder | Click **Open Settings…**, which opens **Settings › Folders**, to grant it again. |

A folder on a drive that isn't connected comes back by itself when you connect it, so its message has no button.

Scanning never writes. If a box and a tag disagree, the item reads as done.

## Test rounds

A test file (`TESTING.md`, `TESTS.md`, or `TEST.md`) is a checklist you run through again for each release. Its boxes have three states: not run, passed, and failed.

| You do | It does |
| --- | --- |
| Click a box that hasn't run | Passes it, with a Moss tick |
| Click a passed box | Fails it, with a Terracotta × |
| Click a failed box | Passes it |
| <kbd>⌥</kbd>-click a box | Fails it in one go, or clears a fail back to not run |

A pass is written as `[x]`. A fail is an open box with `#fail`, as in `- [ ] The Dock badge #fail`. A `[!]` box reads as failed too, and is left as it is, since Space Command never writes one. Each change is one write, and <kbd>⌘Z</kbd> takes it back.

Each test section shows a tally under its heading: a bar with passed in Moss and failed in Terracotta, then words such as "30 passed · 2 failed · 4 to run". It counts every test in the section, shown or not.

### A new round

When a release is ready for testing again, start a new round:

1. Point at a test section's heading and click **↺**, or right-click the heading and choose **New Round…**. Once every test has run, **New Round…** is also on the tally.
2. A card opens, "New round of TESTING.md", with a field for the version. It's filled in from the top entry of the project's `CHANGELOG.md` ("from CHANGELOG.md" beside it), and you can change it.
3. Leave **Clear Result lines** on to empty each test's Result line, or turn it off to keep them.
4. Under **Log failures in BUGS.md**, tick the failures to log. One already logged and still open says "already there".
5. Click **New Round**.

The passed tests are unticked. A failed test keeps its `#fail` until it passes. The round that ended is logged under the file's title, newest first:

```
- 2026-10-21 · 0.89.0: 30 passed, 2 failed (T28, T37), 4 not run · new round for 0.90.0
```

Those log lines are never read as tests.

A focus on failed tests lasts through a new round, and ends once they've all passed (see [Failed tests as the focus](focus.md#failed-tests-as-the-focus)).

The failures you ticked go to the project's `BUGS.md` (or `ISSUES.md`), or else `TODO.md`, which is made if need be. Each goes at the end of its `## Open` section, or of the file, boxed as that file's open entries are:

```
- [ ] **T28 failed: The Dock badge (0.89.0).** Its Result note
```

Both files change in one write, and one <kbd>⌘Z</kbd> puts both back.

## Finished tasks

A task you finish stays in the list, struck through, for 5 minutes, so a misclick is easy to undo. Then it's squashed.

To change how long finished items stay:

1. Open **Settings › Tasks**.
2. Under **Today**, choose **Squash done tasks**:
   - **After 5 minutes** (the default)
   - **After 15 minutes**
   - **The next day**

The time counts from when Space Command first saw the item done. With a minutes choice, a row clears even while you watch, fading out after its tick. **The next day** waits until you leave the view. Squashed items are still found with <kbd>⌘F</kbd>.

To clear one section's or group's finished tasks sooner:

1. Right-click the section's heading, or the group's line.
2. Choose **Squash Done**.

To clear the whole list's finished tasks:

1. Click the ⋮ at the end of the panel's header.
2. Choose **Squash Done**, as in "Squash Done in All tasks".

On Today, the ⋮ has **Squash in Today** in its place, or **Squash in** and the project's name with a project picked. It clears Today's finished rows and old copies on the Clipboard tab together, for the same project or All. Your newest copy, a copy you've opened, Q&A you haven't answered, and a project's questions, images, and files stay. It also clears Today's **Draft in progress** line, though the post stays on Posts and in Today's **Drafts**. What's on the system clipboard isn't touched. It's greyed out when there's nothing to squash.

Squash Done takes every finished task in its reach, including ones Today's budget was holding back, so one squash is always enough. A slot it frees goes to an open task, never a finished one. Your files aren't changed. Press <kbd>⌘Z</kbd>, or the notice's **Undo**, to bring the rows back.

### The squash notice

Every squash leaves a notice above the list for a minute, such as "Squashed 3 done tasks", with **Undo** and **✕**. That includes rows rolling off on their own, as well as **Squash Done**. After **Squash in Today**, one notice counts every kind that went, such as "Squashed 3 done tasks, 4 old copies, and a draft", where the draft is Today's **Draft in progress** line. Sorted lines from a [triage list](triage.md) count as their own kind, as in "Squashed 2 done tasks and 3 sorted lines". Its **Undo**, or <kbd>⌘Z</kbd> on Today, brings them all back. A small ring empties as the minute runs.

- Click **Undo** to bring the rows back.
- Another squash within the minute adds to the count and starts the minute again.
- Point at the notice to hold it.
- A squash while the panel is hidden waits: its minute starts when you open the panel.

<kbd>⌘Z</kbd> undoes your changes in order, squashes included, so a tick made after a squash is undone first. The notice's **Undo** takes back its own squash at once.

Tasks that were already done the first time Space Command read their file never show, so your lists start clean.

### Squashing a finished phase

Squash Done hides finished rows in Space Command. Squash Phase tidies the plan itself: once every task in a `PLAN.md` phase is done, it replaces the done lines with one line that names them.

To squash a finished phase:

1. Pick the project on the Tasks tab.
2. Click the phase's count, which reads **Squash…** once the phase is all done. For a phase already folded into "✓ N phases done", right-click it and choose **Squash Phase…**.
3. A card opens under the phase with the line it will write, such as `Done (squashed): Sign-up form; Welcome email; Password reset`. Each task is shortened to its first colon or semicolon, without a trailing bracketed remark (a version, test number, or doc link) or its full stop. In a Git repo, the line's note says where the full text is, such as ``Done (squashed; in full with `git show a1b2c3d:PLAN.md`): …``. Edit the line if you like.
4. Click **Squash**, or press <kbd>Return</kbd>.

![sourdough-book's plan on Tasks, its Outline phase at 2 / 2 with the card open under it: "Squash Outline into one line", the field reading "Done (squashed): Pick the nine chapters; Agree the voice with the editor", then "Replaces 2 done lines in PLAN.md. The heading and its text stay." and Cancel beside Squash.](shot:squash-phase "Squash Phase's card, before it writes.")

The note on the card says how many lines it replaces, and counts other lines nested under them, which go with their task, such as "Replaces 4 done lines and 2 nested lines in PLAN.md." The phase's heading and its text stay. An earlier squashed line in the phase is folded into the new one, and its pointers to the full text are gathered into the new line's note. An earlier squash nested under a task keeps its list. When the phase isn't committed yet, the note reads "full text not committed yet" in place of the `git show` pointer. Outside a Git repo, there's no note. Press <kbd>Esc</kbd> or **Cancel** to leave the plan as it is. **Squash Phase…** is offered while the phase has more than one done line. Press <kbd>Esc</kbd> or **Cancel** to leave the plan as it is. **Squash Phase…** is offered while the phase has more than one done line.

Once it's written, a notice above the list says so, with **Undo**. Press it, or <kbd>⌘Z</kbd>, to put the lines back.

## Adding a task

To add a task:

1. Click the **+** at the end of a group's line. A card opens under it.
2. Type the task. Add `#p0` to `#p4` to set its priority.
3. Press <kbd>Return</kbd>, or click **Add Task**.

The task is written as `- [ ] text #todo` to the project's `TODO.md`, and the card closes. The card's first line says where the task goes, such as "New task in TODO.md", and the faint line under the field says where in the file it lands, such as "Goes after the file's last open task." The field wraps as the task grows.

| Keys | Does |
| --- | --- |
| <kbd>Return</kbd> | Adds the task and closes the card |
| <kbd>⌘Return</kbd> | Adds the task and opens the card again for the next one |
| <kbd>Esc</kbd> | Cancels |

![The +'s card under sourdough-book's line. Its first line reads "New task in TODO.md ▾", then the empty New task field, "Goes after the file's last open task." under it, and Cancel beside Add Task.](shot:add-task "A new task, before it's added.")

To choose where the task goes:

1. Click where it goes, on the card's first line, such as "TODO.md" or "PLAN.md › Methods".
2. Pick **Top of file**, one of the file's `##` sections, or another of the group's task files.

The section you last used in a file is picked next time.

To add a task to a particular section:

1. Right-click the section's heading.
2. Choose **Add Task Here**.
3. Type the task, and press <kbd>Return</kbd>.

Under a tagged heading, the task goes in as a plain `- [ ] text`, since the heading carries the tag.

The same card adds a task to a post, starts a new post, adds a copy as an item, saves a reference, starts a test round, and squashes a phase, so each works the same way.

If the project has no `TODO.md`, the card asks before it's made: **Create TODO.md** makes it with your task, **Cancel** takes you back to the text, and **Choose Another File…**, when the group has other task files, picks one of those. **Settings › Tasks › Add new tasks to** names a different file. Vaults and folders that aren't projects get a **+** only when they already have that file.

## Focus

`#focus` marks what you're working on now. Its card leads every tab, and when you finish it, the card offers what's next without picking it for you. See [Focus and calm](focus.md) for setting a focus, queueing several, the daily question, and the progress line.

## The menu bar dot

A Terracotta dot beside the ␣⌘ mark means there's an open `#p0` task or bug somewhere. Tests tagged `#p0` don't count. It goes when the last one is done or snoozed, and hides while [Quiet](focus.md#quiet) is on. Today lists them in a card of their own; see [The menu bar dot](focus.md#the-menu-bar-dot).

A `#p0` on a heading makes the items under it `#p0`, in a notes file or a task file like `TODO.md`; the heading itself doesn't count.
