# Markdown for Space Command

A file written the way Space Command reads best, then the edge cases, each with an id (such as 3b) to point at when something reads wrong. [Tasks and ideas](tasks.md) explains the tags themselves.

> **Why Space Command reads Markdown a little differently.** Space Command follows what's in your editor, what you intended. Markdown's rules were written to render prose, but Space Command reads your files for tasks, and a missed task costs more than an unusual reading. So it never merges, hides, or invents a task, and it leaves alone tags you're only writing about, in code, links and the like. Everything else is ordinary Markdown, and each difference is listed below with its reason.

## A file, written the preferred way {#ideal}

Checkbox lines with tags <span class="chip">Preferred</span> read the same in every editor, and they're what Space Command writes when you add a task:

```
# Bakery #starter-timer

## This week #p1

- [ ] Fix the proofing timer #todo #focus
- [ ] Order labels #todo #p3
- [x] Ship the price list #todo
- [ ] Write the sidebar on
  dead starters #todo

Call the mill about rye #todo
~~Email the editor #todo~~

## Someday #snooze

- [ ] A sourdough class #todo
```

That's seven tasks, all in the starter-timer project, from the title's tag. Those under "This week" are P1, except "Order labels", whose own `#p3` wins. "Fix the proofing timer" is your focus. "Write the sidebar on dead starters" is one task, carried on by its indented line. "Call the mill about rye" shows a tag makes any line a task, box or not. "Ship the price list" (ticked) and "Email the editor" (struck through) are done. "A sourdough class" is snoozed by its heading.

A heading tagged `#todo` makes every checkbox under it a task with no tag of its own ([A tagged section](tasks.md#a-tagged-section)), and in `PLAN.md`, `TODO.md`, and the other [well-known task files](tasks.md#well-known-task-files) every checkbox is a task.

## 1. Where a tag starts {#rule-1}

A tag starts a word: at the start of a line, after a space, or right after `(`, `[`, or `~`.

| Example | Reads as | Why |
| --- | --- | --- |
| **1a** `#todo Buy rye flour` | A task | Not a heading: a heading needs a space after its `#`s |
| **1c** `The sign (#todo find link) was red.` | A task | For notes left mid-sentence |
| **1d** `[#todo GAP: the bake times]` | A task | |
| **1e** `~~#todo Fix the oven~~` | A done task | |
| **1f** `(#123)` | Not a tag | A tag needs a letter, so issue numbers stay numbers |
| **1g** `support#todo` | Not a tag | The `#` is inside a word |
| **1h** `Sweep the floor #todo-` | A task | A trailing `-` or `/` isn't part of the tag |

## 2. Code, images, links, and front matter hold no tags {#rule-2}

A tag that doesn't render as a word isn't a tag, so you can write about tags freely.

| Example | Reads as | Why |
| --- | --- | --- |
| **2a** A line in a fenced code block | Nothing | At any indent |
| **2b** `` `#todo` `` | Plain text | |
| **2c** `![A loaf #todo](loaf.jpg)` | Nothing | An image holds no tags |
| **2d** `[Recipe](rye.md "Bake #todo")` | Nothing | Nor does a link's address or title |
| **2e** `[Fix the link #todo](rye.md)` | A task | A link's text can |
| **2f** The `---` or `+++` front matter | Nothing | |

## 3. Wiki links hold no tags {#rule-3}

| Example | Reads as | Why |
| --- | --- | --- |
| **3a** `[[#Setup]]` | A link | Obsidian's link to a heading |
| **3b** `[[Plan\| #todo list]]` | A link | Nothing inside `[[…]]` or `![[…]]` is a tag |

## 4. When a checkbox is a task {#rule-4}

| Example | Reads as | Why |
| --- | --- | --- |
| **4c** `- Book the venue`, under a tagged heading | A task | Plain bullets at the list's outer level count there |
| **4d** A plain bullet indented under 4c | A note on 4c | |
| **4e** `- [ ]` at any depth, under a tagged heading | A task | |
| **4h** `- [ ] Pack socks`, in an ordinary note | Not a task | Packing lists and recipes aren't work: it needs a tag or a tagged heading |
| **4i** An indented bullet in `TODO.md` | Part of the one above | Only bullets at the margin are tasks |
| **4j** `- Order flour #todo`, in `PLAN.md` | A task in its phase | From 0.175.0. A plain bullet with no tag still isn't; `#idea` and `#principle` lines aren't counted |

## 5. Line, section, and file {#rule-5}

A tag means the same on a line, a heading, or the whole file ([more](tasks.md#tags-on-a-heading-or-a-whole-file)).

| Example | Reads as | Why |
| --- | --- | --- |
| **5b** A task under `## This week #p1` | P1, with no chip | The tag isn't on its line |
| **5c** `- [ ] Labels #todo #p3`, under the same heading | P3 | A task's own tag wins |
| **5e** `# Groceries #todo` | Checkbox and "TODO" lines are tasks | Never plain bullets or prose; the same for a `#todo` line alone at the margin |

## 6. A box and a tag that disagree read as done {#rule-6}

| Example | Reads as | Why |
| --- | --- | --- |
| **6a** `- [x] Ship it #todo` | Done | Either mark says you finished |
| **6b** `- [ ] Renew it #todone` | Done | |
| **6c** `- [-] Rent the booth` | Done | A cancelled box counts as finished |
| **6d** `- [/] Draft the menu` | Open | Any mark but `x` or `-`; in test files `[!]` is a [failed test](tasks.md#test-rounds) |

Ticking or unticking in Space Command sets the box and the tag to agree.

## 7. Struck-through tasks read as done {#rule-7}

*From 0.174.1.* A task struck through from start to end is done in every file, with a box or without one.

| Example | Reads as | Why |
| --- | --- | --- |
| **7a** `~~Call the printer #todo~~` | Done | |
| **7b** `~~Call the bank~~ #todo` | Done | Tags after the closing `~~` don't count against it |
| **7c** `- [ ] ~~Fix the oven timer~~` | Done | Though its box is empty |
| **7d** `Call ~~the bank~~ the mill #todo` | Open | Striking a few words is an edit, not the end of the task |

Reopening a struck task takes the strike off. Complete on one says "Already done."

## 8. Wrapped lines {#rule-8}

*From 0.174.0.* An indented line continues the task above it. A line at the task's own indent never does.

```
### Chapter 3 #todo

- [ ] Finish the chapter on
  sourdough starters #focus
- [ ] Retest the rye starter
- [ ] Write the sidebar
on dead starters

#todo Buy rye flour
#todo Order a new
  proofing basket #p1
#todo Email the editor

- ~~Fix the oven timer
  bug~~ #todo
- ~~Fix the scale~~
  readout #todo
```

| Lines | Reads as | Why |
| --- | --- | --- |
| **8a** Finish the chapter on / sourdough starters | One task, with focus | The indented line carries it on, tag and all |
| **8b, 8c** Retest the rye starter; Write the sidebar | Tasks | |
| **8d** on dead starters | A plain line, not part of 8c | It starts at the margin. CommonMark's "lazy continuation" would join it to 8c |
| **8e** Buy rye flour | A task | |
| **8f** Order a new / proofing basket | One task, at P1 | |
| **8g** Email the editor | Its own task | Same indent as the line above. In CommonMark, 8e to 8g are one paragraph, so stacked tagged lines would read as one task |
| **8h** Fix the oven timer / bug | Done | The strike runs from its first line to its last |
| **8i** Fix the scale / readout | Open | Only part is struck; its row shows the `~~` marks as written |

A wrapped task ends at a blank line, a list item, a heading, a fence, or a line not indented past its start. Its tags can sit on any line; a new one goes at the end of the last. In test files, an indented `Result:` line stays the test's note, for [New Round](tasks.md#a-new-round).

Obsidian and GitHub comments show each new line as a line break, so people write stacked lines expecting them to stay apart. Editors indent the lines they wrap, so real wraps are still caught.

## Something reads wrong?

Name the closest case, and say how your file differs and what Space Command showed.
