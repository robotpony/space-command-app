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

- **1a** `#todo Buy rye flour` is a task, not a heading: a heading needs a space after its `#`s.
- **1c** `The sign (#todo find link) was red.` and **1d** `[#todo GAP: the bake times]` are tasks, for notes left mid-sentence.
- **1e** `~~#todo Fix the oven~~` is a done task.
- **1f** `(#123)` is not a tag. A tag needs a letter, so issue numbers stay numbers.
- **1g** `support#todo` is not a tag: the `#` is inside a word.
- **1h** `Sweep the floor #todo-` is a task. A trailing `-` or `/` isn't part of the tag.

## 2. Code, images, links, and front matter hold no tags {#rule-2}

A tag that doesn't render as a word isn't a tag, so you can write about tags freely.

- **2a** Nothing inside a fenced code block counts, at any indent.
- **2b** `` `#todo` `` in backticks is plain text.
- **2c** An image holds no tags: `![A loaf #todo](loaf.jpg)`.
- **2d** Nor does a link's address or title: `[The recipe](rye.md "Bake it #todo")`.
- **2e** A link's text can: `[Fix the link #todo](rye.md)` is a task.
- **2f** Front matter, the `---` or `+++` block at the top of a post, is skipped.

## 3. Wiki links hold no tags {#rule-3}

- **3a** `[[#Setup]]` is Obsidian's link to a heading, not a tag.
- **3b** Nothing inside `[[…]]` or `![[…]]` is a tag, so `[[Plan| #todo list]]` stays a link.

## 4. When a checkbox is a task {#rule-4}

- **4c** Under a tagged heading, a plain bullet at the list's outer level is a task, **4d** one indented under it is a note on it, and **4e** a checkbox at any depth is a task.
- **4h** In an ordinary note, a checkbox with no tag and no tagged heading isn't a task, since packing lists and recipes aren't work.
- **4i** In `TODO.md`, only bullets at the left margin are tasks.
- **4j** *From 0.175.0.* In `PLAN.md`, a line without a box is a task too when it's tagged `#todo` or `#todone`, and counts toward its phase. A plain bullet with no tag still isn't, and `#idea` and `#principle` lines aren't counted.

## 5. Line, section, and file {#rule-5}

A tag means the same on a line, a heading, or the whole file ([more](tasks.md#tags-on-a-heading-or-a-whole-file)).

- **5b** A priority from a heading shows no chip on the task, since the tag isn't on its line.
- **5c** A task's own tag wins over its heading's.
- **5e** A `#todo`, `#idea`, or `#principle` on the title, or alone on a line at the margin, covers only checkbox lines and lines starting "TODO", never plain bullets or prose.

## 6. A box and a tag that disagree read as done {#rule-6}

- **6a** `- [x] Ship it #todo` and **6b** `- [ ] Renew it #todone` are done: either mark says you finished.
- **6c** `[-]` is done: a cancelled box counts as finished.
- **6d** `[/]`, `[>]`, and any other mark read as open. In test files, `[!]` is a failed test ([Test rounds](tasks.md#test-rounds)).

Ticking or unticking in Space Command sets the box and the tag to agree.

## 7. Struck-through tasks read as done {#rule-7}

*From 0.174.1.* A task struck through from start to end is done in every file, with a box or without one.

- **7a** `~~Call the printer #todo~~` is done.
- **7b** `~~Call the bank~~ #todo` is done: tags after the closing `~~` don't count against it.
- **7c** `- [ ] ~~Fix the oven timer~~` is done, though its box is empty.
- **7d** `Call ~~the bank~~ the mill #todo` is open: striking a few words is an edit, not the end of the task.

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

- **8a** "Finish the chapter on sourdough starters" is one task, with focus.
- **8b**, **8c** "Retest the rye starter" and "Write the sidebar" are tasks.
- **8d** "on dead starters" starts at the margin, so it's a plain line, not part of 8c.
- **8e** "Buy rye flour" is a task.
- **8f** "Order a new proofing basket" is one task, at P1.
- **8g** "Email the editor" is its own task: it starts at the same indent as the line above.
- **8h** "Fix the oven timer bug" is done: the strike runs from its first line to its last.
- **8i** "Fix the scale readout" is open: only part is struck, and its row shows the `~~` marks as written.

A wrapped task ends at a blank line, a list item, a heading, a fence, or a line not indented past its start. Its tags can sit on any line; a new one goes at the end of the last. In test files, an indented `Result:` line stays the test's note, for [New Round](tasks.md#a-new-round).

**How CommonMark differs:** its "lazy continuation" would join 8d to 8c, and lines with no blank line between them form one paragraph, so 8e to 8g, or a whole `TODO.md` of stacked tagged lines, would read as one task. Obsidian and GitHub comments show each new line as a line break, so people write stacked lines expecting them to stay apart. Editors indent the lines they wrap, so real wraps are still caught.

## Something reads wrong?

Name the closest case, and say how your file differs and what Space Command showed.
