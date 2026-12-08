# Focus and calm

Space Command keeps one thing in front of you and the rest out of the way. It asks rather than decides, it lets a finished task linger long enough to undo, and it can fold away what you're not working on. This page gathers those parts: focus, finishing, snoozing, Quiet, Reduce Motion, and the suggestions that wait for your say.

## Focus

`#focus` marks what you're working on now. A project can hold several, as a queue. Its focus card shows one at a time, with "1 of 5" when others wait behind it. Ones you place from the panel keep their place. Others come in this order: one set today first, then the highest priority, then the most recently changed file.

The focus card leads every tab and stays put at the top while the list scrolls under it, except when you're inside the focus, where it folds into the header (see [Inside the focus](#inside-the-focus)). The focus also shows as a row in its own section, with its `#focus` tag, so you see it in context. Ticking it there is the same as ticking the card. The others in the queue stay in their lists, marked with their `#focus` tag. The focus's section moves to the top of its group, and on Today and Tasks its group leads the list.

![The sourdough-book project in the panel. The focus card, "Finish the chapter on sourdough starters", shows "1 of 3" between ‹ and ›, with the project's card and the progress line under it. In the list below, the same task shows as a row with its #focus tag.](shot:focus "The focus card leads, and the focus shows in its list too.")

The card keeps to the point: its box on the left, the focus's title, and a line or two of its text. Everything else about the focus is in its detail: click anywhere on the card, the "FOCUS" line included, to open it (see [The focus on its own](#the-focus-on-its-own)). Its box and buttons keep their own clicks.

Today shows one focus across all your projects: the one you set most recently, then yesterday's, then by priority and how busy its project is.

### Peeking ahead

When a queue holds more than one, ‹ and › sit either side of "1 of 4" in the card's top line, beside "FOCUS". Click them, or press <kbd>⌥←</kbd> and <kbd>⌥→</kbd>, to step through the queue without changing it.

A card you're peeking at goes quiet, with a dashed edge, and its task is tinted in the list. While you peek:

- Its box still ticks it off.
- **Focus Now** makes it the focus, and the old focus waits right behind it.
- **Skip** sends it to the back of the queue (see [Skipping a focus](#skipping-a-focus)).

‹ back to the start, <kbd>Esc</kbd>, leaving the view, or closing the panel returns the card to the front. Peeking writes nothing to your files.

### Skipping a focus

**Skip**, first on the focus card's right-click menu when others wait behind it, sends the task to the back of the queue until tomorrow. It keeps its `#focus`, and nothing is written. Tasks you skip come round again in the order you skipped them, and a skipped task's card says "Skipped today". **Settings › Advanced › Reset the panel** clears your skips.

### The focus on its own

Click the focus card to see the focus on its own, as a post's detail shows a post. The header reads "<project> · Focus", such as "starter-timer · Focus". Under it:

- **The card in full**, with its box and all of its text. A task shows the section it's in, such as "In “Release”".
- **Its details**, folded to one line, such as "release-notes.md · 0 of 4 done" with a bar. Click the line to fold out **Project**, **File** (click its path to show it in the Finder), **Tasks**, **Since** (for a focus set from the panel), and **Preview** for a site's focus.
- **Its tasks**, each with its box, so you can work through them here.
- **Remove Focus**, at the foot.

![The detail headed "start… · Focus". The card in full reads "The download page", beside two stacked boxes, with all of its prose. Its details are folded out: Project starter-timer, File release-notes.md:3, and Tasks 0 of 4 done with a bar. Its four tasks follow.](shot:focus-detail "The focus on its own.")

To open the focus in your editor, at its line:

1. Click the focus card.
2. Click the focus's title on the card in full.

Click the header's title, or ‹, to go back.

### Inside the focus

When what's in view is the focus itself, the card would only repeat it, so it folds into the header. Going in, the title and a star after it flash the focus's green and fade, and then the star alone comes back and stays, as in "starter-timer · Focus ★". With Reduce Motion on, the star is simply there. You're inside the focus:

- In the focus's own detail.
- In a post's detail, when the post is the focus, holds it, or is on a site that's the focus.
- With a focused project picked on Today or Tasks.

Go anywhere else and the card comes back. The `#p0`s as the focus never fold, since they aren't in one place.

### Setting a focus

To focus a task in the panel:

1. Click the task.
2. Click **Focus**, or press <kbd>F</kbd>.

You can also type `#focus` on the task's line in any editor.

If the project already has a focus, the new one joins its queue, and the task asks where:

- **Focus Next** puts it right behind the focus on the card, which stays. Press <kbd>Return</kbd> for it.
- **Focus Now** puts it in front, and the old focus waits right behind it.
- **Cancel**, or <kbd>Esc</kbd>, leaves things as they were.

Either way, only the task's line changes: it gets `#focus`, and nothing loses it. <kbd>⌘Z</kbd> undoes it.

### When there's no focus

The card asks "What is your focus today?", at most once a day for each project.

![The focus card with no focus set. It asks "What is your focus today?", with Later and Select your #focus.](shot:focus-ask "With no focus, the card asks once a day.")

To pick a focus:

1. Click **Select your `#focus`**.
2. Click what you want: a task, a section's heading, a phase, a project's name, or, on Posts, a draft. Press <kbd>Esc</kbd> to cancel.

**Later** puts the question away until tomorrow.

### When you finish the focus

Tick off the focus, or finish a section you made the focus by ticking its last task or running its last test, and the card offers what's next, without picking it for you. It suggests another `#focus` in the same project, then the next focus in another project, then the next open task in the same file.

A file you made the focus doesn't offer: once its last task is ticked, the card moves straight to your next focus, or back to "What is your focus today?" if you have none. A test file that ends with failed tests still offers to focus them.

![The card after the focus is ticked off. It offers "Time the folds for a 75 percent dough", the next #focus in the project, with Not Now and Make It the Focus. The progress line under it reads 1 / 7.](shot:focus-offer "After the focus, the card offers the next one.")

- **Make It the Focus** takes the suggestion and writes `#focus` to its line.
- **Not Now** leaves the project without a focus for the day.

An offered task has its file and line under it, such as "chapters/04-mixing.md:7", with the project's name before it when it's from another project, as on Today. Click that line to open the file there. An offered file shows its title, its open tasks, and "Next:".

The offer stays until you answer it.

### Failed tests as the focus

When a focus on a test section or file ends with some tests failed, the offer leads with **Focus the 3 Failed Tests**, in Sage, with the usual suggestion under a hairline. Its buttons read **Not Now**, **Make It the Focus**, and **Focus the 3 Failed Tests**, or only **Not Now** and the Sage choice when there's nothing else to suggest.

![The offer after a test focus ended with failures. It reads "3 failed tests", then "starter-timer · TESTING.md · T3, T5, T8", then "Next: T3. A reminder survives a restart" with its #fail tag, and Not Now and Focus the 3 Failed Tests, with nothing else to suggest.](shot:failed-offer "The offer to focus the failed tests.")

Take it, and the card shows a flask, "3 failed tests", then the project, the file, and the tests' numbers, such as "kiln · TESTING.md · T12, T15, T19". "Next:" names the first one not yet passed; click it to open the file there. Its card stays as it was: click it to unfold its text, rather than open a detail. Right-click the card for **Open**, **Copy**, and **Remove Focus**, and ‹ › work as for any focus.

![The focus card for failed tests, with a flask. It reads "3 failed tests", then "starter-timer · TESTING.md · T3, T5, T8", then "Next: T3. A reminder survives a restart" with its #fail tag.](shot:failed-focus "Failed tests as the focus.")

- It ends once every one of those tests has passed. A test that fails again, or hasn't been run yet in a new round, keeps it going, and a test you delete drops out.
- Space Command keeps it, with nothing written to your file, so it lasts through [New Round](tasks.md#a-new-round). Tests are matched by their T-number, or else their name.

You can also focus a file's failures without finishing a focus first. With **Tests** picked in Tasks' filter bar, a test file with failures has a quiet line under its first section, such as "⌖ Focus the 3 failed tests", with their numbers. Click it to make them the focus, and press <kbd>⌘Z</kbd> to take it back. It's hidden when nothing failed, or when they're already the focus.

### A section as the focus

A section can be the focus as a whole, such as a chapter's list of fixes or one round of tests.

To focus a section:

1. Right-click the section's heading.
2. Choose **Focus Section**.

To focus the whole file the section is in, choose **Focus File** instead (see [A file as the focus](#a-file-as-the-focus)). Focus Section works on any `##` or deeper heading, and a published post never offers Focus File. If the project already has a focus, the heading asks **Focus Now** or **Focus Next**, as a task does.

**Focus Section** writes `#focus` at the end of the heading's line. You can type it there yourself too:

```
## Shaping #focus
```

The focus card then shows the section's heading, with a line or two of the words under it. The project, the file, and the open tasks are in its detail.

![The slim focus card for a section. Beside two stacked boxes it reads "The download page", then the first lines of the prose under that heading.](shot:section-focus "A section as the focus.")

Its box is drawn as two boxes, one behind the other, since it ticks more than one. Click it to tick every open task in the section and end the focus. With more than one open, it asks first, such as "Tick 4 open tasks and end the focus?":

- **Tick All** ticks them and takes the `#focus` off the heading, as one change: <kbd>⌘Z</kbd> brings it all back.
- **Cancel** leaves things as they were.

![The detail headed "start… · Focus". The card in full reads "The download page" with its prose, and under it "Tick 4 open tasks and end the focus?" with Cancel and Tick All. Below are the folded details line and the four tasks.](shot:tick-all "The box asks before it ticks more than one.")

Ticking the section's last open task yourself also takes the `#focus` off its heading, as one change: <kbd>⌘Z</kbd> brings both back. In a test file, a test counts as open until it's run, so the focus ends once every test in it has passed or failed. The card then offers what's next, and to focus any that failed (see [Failed tests as the focus](#failed-tests-as-the-focus)).

To end it without ticking anything, choose **Remove Focus** from the card's right-click menu or at the foot of its detail. You can also right-click the heading and choose **Remove Focus**, or **Remove Focus from File** for a file's focus. The tasks stay open.

A `PLAN.md`'s phases offer **Focus Phase** instead, on the phase's right-click menu, with the project picked on Tasks. It writes `#focus` on the phase's heading, as Focus Section does. The phase opens beside the current one, with a `#focus` chip, and ticking its last task takes the tag off again.

### A file as the focus

A whole file can be the focus, such as a post you're writing or a `PLAN.md` you're working through.

To focus a post from the Posts tab:

1. Click the post.
2. Click **Focus**, or press <kbd>F</kbd>.

To focus any other file, right-click one of its section headings and choose **Focus File**.

Either way, Space Command remembers the focus itself and writes nothing to the file. A focus set this way stays through **Settings › Advanced › Reset the panel**.

You can also type the focus into the file. Put `#focus` on a line of its own, at the left margin, anywhere in the file's body:

```
---
title: "Proofing in the cold"
draft: true
---
#focus

The fridge slows everything down…
```

A post can also be the focus by its title, since the title is its top heading:

```
---
title: "Proofing in the cold #focus"
draft: true
---
```

Only the title counts: `tags: [focus]` and other fields don't. The panel shows the title without the tag. Otherwise front matter is never read for it. A `#focus` on a `##` or deeper heading focuses that section, not the file (see [A section as the focus](#a-section-as-the-focus)).

The focus card then shows the file's title (a post's title, or else the file's name), with its next open task under it. Its site or project and its open tasks are in its detail. When the focus is a post, click the card to open [the post on its own](posts.md#a-post-on-its-own) instead.

A file's box is drawn as two stacked boxes and works as a section's: it ticks every open task in the file and ends the focus, asking first when there's more than one. A post's box is **Publish**, and asks as Publish does.

![The focus card for a post. Beside its box, which publishes, it reads "What a starter actually is", then "Next: Wild yeast and lactic bacteria share the jar (#todo find the link to the Ghent study)." with the tag as a chip.](shot:file-focus "A post as the focus.")

Right-click the card for **Open**, **Copy**, and **Remove Focus** (see [Copying from a menu](tasks.md#copying-from-a-menu)). **Remove Focus** also takes out a `#focus` line you typed in the file.

A post's focus ends when you publish it or choose **Remove Focus**, not when its tasks run out. Publishing the focus asks whether to end it (see [Publishing with tasks or a focus](posts.md#publishing-with-tasks-or-a-focus)). A published post is never the focus, so a `#focus` left in its title is only text, until you unpublish it.

Any other file, a `PLAN.md` included, is finished once it has no open tasks. Ticking the last one also ends its focus, taking out a `#focus` line you typed, as one change: <kbd>⌘Z</kbd> brings both back.

### A project as the focus

A whole project can be the focus, when you're giving it the day rather than one task.

To focus a project:

1. On Today or Tasks, right-click the project's name on its group's line. With the project picked, right-click the title.
2. Choose **Focus Project**.

The focus card then shows the project's name, with its next task under it: its focused task if it has one, otherwise its most urgent. Its detail counts its open tasks and files, such as "5 open in 2 files".

The project leads Today until you end it or set another focus that day. Its stacked box ticks every open task in the project and ends the focus, after asking. To end it with the tasks left open, choose **Remove Focus**, from the card's right-click menu, its detail, or the project's menu. It never ends on its own. Right-click the card for **Go to Project** too. Nothing is written to the project's files, and the focus stays through **Settings › Advanced › Reset the panel**.

### The `#p0`s as the focus

When the day belongs to whatever's urgent, make every open `#p0` the focus, as one.

To focus the `#p0`s:

1. Right-click the `#p0` card on Today, or the ␣⌘ mark in the menu bar while its dot shows.
2. Choose **Focus** on the card, or **Focus the `#p0s`** on the mark's menu.

If there's a focus already, choose **Focus Now** or **Focus Next**, as for a task.

The focus card then reads how many there are, such as "3 `#p0` tasks", with the next of them under it.

![The focus card for the #p0s, with no box and "1 of 6" for its queue. It reads "1 #p0 task", with #p0 as a chip, then "Next: Feeding reminder fires twice after a time-zone change".](shot:p0-focus "The #p0s as the focus.")

It shows on Today, the projects board included, and on Tasks with All picked. It has no box, since the `#p0`s are ticked one at a time: in their own projects, or in the focus's detail, which lists them by project.

It keeps up as you work. A new `#p0` joins it, and one you lower or snooze leaves. Ideas and tests tagged `#p0` aren't part of it. Once the last one is ticked, lowered, or snoozed, the focus ends and the card offers what's next.

Nothing is written to your files. To let it go sooner, choose **Remove Focus** on the card, its detail, the `#p0` card's menu, or the mark's menu.

### The progress line

Under the focus card on Tasks, and on Today's **All**, a thin Moss bar and a count, such as "3 / 9", show how far you are through the tasks in view. The focus counts, and finished tasks count until they roll off. Ideas, snoozed items, and tests in a test file are left out. It hides when there are no tasks in view, or when the filter bar is set to **Ideas**.

## Finishing gently

Ticking a task never makes it vanish from under your pointer:

- A finished task stays in its list, struck through, for 5 minutes, so a misclick is easy to see and undo. **Settings › Tasks › Today › Squash done tasks** changes that (see [Finished tasks](tasks.md#finished-tasks)).
- When a tick moves the item, as the focus card's item does into its list, or a `BUGS.md` report into Fixed, it stays put for a moment, shown finished. Then it fades out and fades in at its new place, while the rows around it close the gap.
- <kbd>⌘Z</kbd> takes back the last tick, priority, focus, or Squash Done while the panel has the keyboard. A squash also leaves a notice for a minute, with **Undo** (see [The squash notice](tasks.md#the-squash-notice)).

**Squash Done**, on a section's or group's right-click menu, or the ⋮, clears finished tasks from the list when you're ready. On Today, the ⋮'s **Squash in Today** clears old clipboard copies too (see [Finished tasks](tasks.md#finished-tasks)). Your files aren't changed.

## Snooze

Snoozing sets an item aside until a day, or until you want it back. It leaves every list, and <kbd>⌘F</kbd> search still finds it, dimmed, so it's there when you go looking.

A snooze is a tag at the end of the line:

- `#snooze/2026-12-20` snoozes until the start of that day. That morning the item is back in its lists, with nothing written: the date stays in the line as a record, even once the task is ticked. A date that has passed shows as a plain grey tag.
- `#snooze` on its own snoozes until you take it off. `#future` and `#snoozed` read the same.

To snooze an item:

1. Click it.
2. Press <kbd>S</kbd> to snooze it for the usual length, tomorrow unless you've changed it. Or click **Snooze** and pick how long:

| Choice | Snoozes until |
| --- | --- |
| **Tomorrow** | Tomorrow morning |
| **In a Week** | The same day next week |
| **In a Month** | The same day next month |
| **Pick a Date…** | A day you pick on a calendar, from tomorrow on |
| **No Date** | You unsnooze it, written as a bare `#snooze` |

Each choice shows the day it wakes, such as "Tue, Dec 8", and the foot of the menu says what <kbd>S</kbd> writes. The right-click menu's **Snooze** has the same choices. **Settings › Tasks › Snooze › Snooze for** sets what <kbd>S</kbd> does: **1 Day** (the default), **2 Days**, **1 Week**, **1 Month**, or **No Date**. With **2 Days** set, the menu adds **In 2 Days**.

![A search for "starter" on Tasks. Among the matches, "Photograph a starter at every stage" is dimmed, with a pressed moon button where its checkbox would be and its #snooze tag.](shot:snooze-search "Search still finds a snoozed item, dimmed, with the moon in its box's place.")

A snoozed row shows a pressed moon button, the Snoozed icon, where its checkbox would be. To bring the item back, press the moon. It lifts, the checkbox fades in, the snooze tag comes off the line, and the row leaves. <kbd>⌘Z</kbd> snoozes it again, and on the Snoozed list an "Unsnoozed" line at the top offers **Undo** until your next change. Clicking the item and pressing <kbd>S</kbd>, or clicking **Unsnooze**, does the same. To complete a snoozed task without unsnoozing it, select it and press <kbd>Space</kbd>, or choose **Complete** from its right-click menu. To find a snoozed item, search for it with <kbd>⌘F</kbd>, or open **Snoozed** on the filter bar (see [The Snoozed list](tasks.md#the-snoozed-list)).

Unsnooze takes the snooze tag off the line, whichever form it has. A snooze whose date has passed is already over, so its tag stays as the record and Unsnooze says "It isn't snoozed." A task focused by its heading snoozes the same way, on its own line, and the heading's next task takes the focus (see [Tasks](tasks.md)). An item snoozed by its `###` heading shows no moon and offers no Unsnooze: take `#snooze` off the heading to bring back everything under it.

On the morning a dated snooze ends, the item heads Today › **New**, under **Unsnoozed today** (see [Today's filter bar](tasks.md#todays-filter-bar)).

## Quiet

Quiet folds projects with no activity past **Stale after** into a **Quiet (N)** line on the projects board, and hides the `#p0` dot, Today's draft and copy lines, and the Clipboard's question dots. A project with a focus or a `#p0` stays out. It's off by default. The active projects stand out, and the rest wait in place.

To turn it on or off, use any of these:

- The ⋮ at the end of the panel's header › **Quiet**.
- The ␣⌘ mark's right-click menu › **Quiet**.
- **Settings › General › Projects › Quiet**.
- A keyboard shortcut, set beside that switch (none until you set one).

A project is quiet when it's had no activity past the stale threshold, **Settings › General › Projects › Stale after** (30 days, by default). A project with an open `#focus` or `#p0` never folds away, and neither does the project you've picked.

Quiet projects fold away rather than vanish:

| Where | Shows |
| --- | --- |
| The title's project picker | A **Quiet (N)** line at the foot of each folder. Click it to list them in place. |
| The projects board | A **Quiet (N)** line at the end. Click it to list them in place. |
| Tasks, with All picked | A **Quiet (N)** line at the end. Click it to show their items in place. |
| Today | Its lists stay as they are. The draft and copy lines hide. |

![The projects board with Quiet on. Four active projects are listed, and a "Quiet (1)" line at the end holds the one gone quiet.](shot:quiet "Quiet folds away the projects gone quiet.")

While Quiet is on, the menu bar mark hides its `#p0` dot. <kbd>⌘F</kbd> search still finds items in quiet projects.

## Reduce Motion

Space Command follows macOS's **Reduce Motion**. To calm the panel's motion:

1. Open **System Settings › Accessibility › Motion**.
2. Turn on **Reduce Motion**.

The panel then fades in place instead of sliding in from its edge, search fades in instead of sliding, rows appear in place rather than open and close, and Posts jumps to a year instead of scrolling there. Other apps move less too, since it's the system's setting.

Even with Reduce Motion off, Space Command moves only to show a change you made or one it noticed: something opened, finished, or moved. Nothing moves for decoration.

## Less on screen

| When | What stays out of the way |
| --- | --- |
| You search with <kbd>⌘F</kbd> | Only the focus card and the results show. The other cards come back when you clear the search. |
| A row runs long | It's cut to two lines with "…". Click it for the rest. |
| A project's plan has finished phases | They fold into one line, such as "✓ 10 phases done". |
| A project has no news | Its name is dim on the projects board. A name in full has changed since you last looked. |
| You've read a project's news | **Hide** on its "Since" line puts it away (see [What's new](projects.md#whats-new)). |

## The menu bar dot

A Terracotta dot beside the ␣⌘ mark means there's an open `#p0` task or bug somewhere. Besides the Dock badge below, it's the only signal Space Command shows outside its panel. There are no notifications. The dot goes when the last `#p0` is done or snoozed, and hides while Quiet is on. Hover over the mark to see how many there are, or which one when there's one.

Only `#p0` tasks and bugs count toward the dot. A `#p0` idea or test doesn't, and a focus counts only when it's tagged `#p0` too.

Today lists them in a `#p0` card, along with any `#p0` ideas but not tests, under the focus card and the progress line. Its rows work as task rows do: tick one by its box or <kbd>Space</kbd>, and click it for its actions. Opened, a row shows "project · file:line", which opens the file at that line. The rows stay in their groups too. Quiet leaves the card alone. Right-click the card, or the mark, to make them all the focus (see [The `#p0`s as the focus](#the-p0s-as-the-focus)).

While Space Command is in the Dock, its icon there carries a badge counting the open `#p0` tasks and bugs. Quiet hides it too.

To turn the dot and the badge off, clear **Settings › Appearance › Show a dot in the menu bar for `#p0` tasks**. Today still lists them.

## Suggestions wait for you

Space Command notices things, and asks before acting on them. Each suggestion has a way to put it off:

| It notices | It asks | To put it off |
| --- | --- | --- |
| Nothing has a focus | "What is your focus today?" | **Later**, until tomorrow |
| You finished the focus | The next focus to take | **Not Now**, for the day |
| A folder looks like a project | "**essays** looks like a project" | **Not Now** |
| A tag matches two projects | Which project the tag means | **Not Now** |
| A doc may be out of date | A health flag, with its evidence | **Mark Reviewed** |

Nothing is written to your files until you choose. **Settings › Advanced › Hidden** brings back a suggestion you put away (see [Bringing things back](projects.md#bringing-things-back)), and **Settings › Advanced › Reset the panel** brings back the daily questions and offers and clears skips, keeping your folders, settings, and the focus you set on files and projects.
