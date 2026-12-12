# Markdown for Space Command

Space Command reads your Markdown and text files line by line, looking for tags, checkboxes, and headings. This page sets out the rules it follows, each with a small example and what it reads from it. [Tasks and ideas](tasks.md) explains the tags themselves and what you can do with the items; this page is the reference for the edge cases.

Each rule has a number, and each case in its example has a letter, such as 3b. When something reads wrong, name the closest case and say how your file differs.

> **Why Space Command reads Markdown a little differently.** Markdown's rules were written to render prose for reading. Space Command reads your files as lists of things to do. Where the two disagree, it follows what you see in your editor, line by line, as Obsidian and VS Code show it. It never merges, hides, or invents a task, since a missed task costs more than an unusual reading.
>
> So the differences all go one way: they keep tasks apart, and they leave alone tags you're only writing about, in code, links, and the like. Everything else is ordinary Markdown, and each difference is listed below with its reason. If you're choosing a style, a checkbox line (`- [ ]`) is the one that reads the same everywhere (see [rule 4](#rule-4)).

## 1. Where a tag starts {#rule-1}

A tag is a `#` followed by letters, digits, `_`, `-`, or `/`. It counts only where it starts a word: at the start of a line, after a space, or right after `(`, `[`, or `~`.

```
#todo Buy rye flour
Call the mill #todo
The bakery sign (#todo find link) was red.
[#todo GAP: the bake times]
~~#todo Fix the oven~~
See issue (#123) for the crash.
Email support#todo about the scale.
Sweep the floor #todo-
```

| Case | Line | Reads as |
| --- | --- | --- |
| 1a | `#todo Buy rye flour` | A task. Not a heading: a heading needs a space after its `#`s. |
| 1b | `Call the mill #todo` | A task. |
| 1c | `(#todo find link)` | A task, the whole line. Its row shows the tag inside the brackets. |
| 1d | `[#todo GAP: …]` | A task. |
| 1e | `~~#todo Fix the oven~~` | A done task (see [rule 7](#rule-7)). |
| 1f | `(#123)` | Not a tag. A tag needs at least one letter, so issue numbers stay numbers. |
| 1g | `support#todo` | Not a tag: the `#` is inside a word. |
| 1h | `Sweep the floor #todo-` | A task. A trailing `-` or `/` is punctuation, not part of the tag. |

**Why:** tags turn up in prose as well as in lists. "(`#todo` find link)" is how people leave themselves a note mid-sentence, so a bracket counts as the start of a word. A bare number is almost always an issue or a heading number, never a tag.

## 2. Code, images, and links never hold tags {#rule-2}

A tag inside code isn't a tag, so you can write about tags without making tasks. The same goes for an image's alt text and a link's address.

````
```
- [ ] #todo inside a fence
```

Write `#todo` to make a task.
![A loaf #todo](loaf.jpg)
[The recipe](rye.md "Bake it #todo")
[Fix the recipe link #todo](rye.md)
````

| Case | Line | Reads as |
| --- | --- | --- |
| 2a | A line inside a fenced block | Nothing. Fences of three or more backticks or tildes count, at any indent. |
| 2b | `` `#todo` `` in backticks | Plain text. The line isn't a task. |
| 2c | `![A loaf #todo](…)` | Nothing. An image's alt text and address hold no tags. |
| 2d | `[The recipe](rye.md "Bake it #todo")` | Nothing. A link's address and title hold no tags. |
| 2e | `[Fix the recipe link #todo](rye.md)` | A task. A link's text can hold a tag. |

Front matter (the `---` or `+++` block at the top of a post) is skipped the same way.

**Why:** CommonMark shows all of these as code, an image, or an address, not as words. A tag you can't see on the rendered page shouldn't make a task.

## 3. Wiki links never hold tags {#rule-3}

```
See [[#Setup]] for the steps.
See [[Plan| #todo list]] for the rest.
```

| Case | Line | Reads as |
| --- | --- | --- |
| 3a | `[[#Setup]]` | A link to a heading in the same note. Not a tag. |
| 3b | `[[Plan\| #todo list]]` | A link with its own label. Nothing inside `[[…]]` is a tag, embeds (`![[…]]`) included. |

**Why:** in Obsidian, `[[#Heading]]` is how you link to a heading, so the `#` there belongs to the link.

## 4. Checkbox lines, tagged lines, and task files {#rule-4}

Space Command finds tasks in three ways: a checkbox under a tagged heading, a tagged line anywhere, and every checkbox in a well-known task file such as `PLAN.md`. [Where tasks come from](tasks.md#where-tasks-come-from) covers each one; these cases show where they meet.

```
### Launch prep #todo

- [ ] Write the release notes
- Book the venue
  - ask about parking
    - [ ] Confirm the date

Notes from the call.
- [ ] Buy a new kettle
```

| Case | Line | Reads as |
| --- | --- | --- |
| 4a | `### Launch prep #todo` | A label over its tasks. It's done when they all are. |
| 4b | `- [ ] Write the release notes` | A task, from the heading. |
| 4c | `- Book the venue` | A task: under a tagged heading, a plain bullet at the list's outer level counts. |
| 4d | `- ask about parking` | A note on 4c, not a task: a plain bullet indented under another is a note. |
| 4e | `- [ ] Confirm the date` | A task. A checkbox counts at any depth. |
| 4f | `Notes from the call.` | Plain text. Prose is never a task. |
| 4g | `- [ ] Buy a new kettle` | A task: the section runs on to the next heading. |

In an ordinary note, outside a tagged section, `- [ ] Buy a new kettle` is not a task: a checkbox alone isn't enough. `- [ ] Buy a new kettle #todo` is, since its tag makes it one.

In `PLAN.md`, `TODO.md`, and the other [well-known task files](tasks.md#well-known-task-files), every checkbox is a task and no tags are needed. In `TODO.md`, only bullets at the left margin are tasks; one indented under another belongs to it.

**A suggestion:** write tasks as checkbox lines, `- [ ] Buy rye flour #todo`, where you can. A box is the clearest done mark, every editor shows it, and it's what Space Command writes when you add a task and ticks when you finish one. Tagged lines and struck-through lines still work just as well; the box is only the plainest.

**Why:** plenty of notes hold checklists that aren't work: packing lists, recipes, meeting notes. A tag, a tagged heading, or a file named for tasks says "track this". The rest stays yours.

## 5. Three levels: line, section, and file {#rule-5}

A tag works on its line, on a heading's section, or on the whole file, and means the same at each level. [Tags on a heading or a whole file](tasks.md#tags-on-a-heading-or-a-whole-file) has the full table.

```
# Bakery #starter-timer

## This week #p1

- [ ] Fix the proofing timer #todo
- [ ] Order labels #todo #p3

## Someday #snooze

- [ ] A sourdough class #todo
```

| Case | Line | Reads as |
| --- | --- | --- |
| 5a | `# Bakery #starter-timer` | Every task in the file belongs to the starter-timer project. |
| 5b | `Fix the proofing timer` | A task at P1, from its heading. It shows no chip, since the tag isn't on its line. |
| 5c | `Order labels` | A task at P3: a task's own tag wins over its heading's. |
| 5d | `A sourdough class` | A snoozed task, from its heading. |

A `#todo`, `#idea`, or `#principle` on the title, or alone on a line at the left margin, covers only the file's checkbox lines and lines starting "TODO", never plain bullets or prose.

**Why:** you shouldn't need to tag every line to say something about all of them. And a tag should mean one thing wherever you put it, so there's nothing to remember about which level does what.

## 6. A box and a tag that disagree read as done {#rule-6}

```
- [x] Ship the update #todo
- [ ] Renew the domain #todone
- [-] Rent the booth #todo
- [/] Draft the menu #todo
```

| Case | Line | Reads as |
| --- | --- | --- |
| 6a | `[x]` with `#todo` | Done. |
| 6b | `[ ]` with `#todone` | Done. |
| 6c | `[-]` | Done: a cancelled box counts as finished. |
| 6d | `[/]`, `[>]`, or any other mark | Open. |

Scanning never writes, so a mismatch stays in your file as it is. When you tick or untick the task in Space Command, it sets the box and the tag to agree. In test files, `[!]` reads as a failed test (see [Test rounds](tasks.md#test-rounds)).

**Why:** either mark says you finished it. Reading it as open would put finished work back on your list.

## 7. Struck-through lines read as done {#rule-7}

*From 0.174.1.*

A task struck through from start to end reads as done, in every file, `TODO.md` and `PLAN.md` included, with a box or without one.

```
~~Call the printer #todo~~
~~Call the bank~~ #todo
- [ ] ~~Fix the oven timer~~
Call ~~the bank~~ the mill #todo
```

| Case | Line | Reads as |
| --- | --- | --- |
| 7a | `~~Call the printer #todo~~` | Done. |
| 7b | `~~Call the bank~~ #todo` | Done. Tags after the closing `~~` don't count against it. |
| 7c | `- [ ] ~~Fix the oven timer~~` | Done, though its box is empty. |
| 7d | `Call ~~the bank~~ the mill` | Open. Only part of it is struck. |

Reopening a struck task takes the strike off, and opens its box if it's ticked. Complete on a struck task says "Already done."

**Why:** striking a line through is how many people finish a task by hand, whatever kind of file it's in. Striking a few words is an edit to the task, not the end of it.

## 8. Wrapped lines {#rule-8}

*From 0.174.0.*

A long task often wraps onto a second line, whether you wrapped it or your editor did. An indented line continues the task above it, and a line at the task's own indent never does.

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

| Case | Lines | Reads as |
| --- | --- | --- |
| 8a | `Finish the chapter on` / `sourdough starters` | One task, "Finish the chapter on sourdough starters", with focus. The indented line continues it, tag and all. |
| 8b | `Retest the rye starter` | A task. |
| 8c | `Write the sidebar` | A task. |
| 8d | `on dead starters` | A plain line, not part of 8c: it starts at the margin. |
| 8e | `Buy rye flour` | A task. |
| 8f | `Order a new` / `proofing basket` | One task, "Order a new proofing basket", at P1. |
| 8g | `Email the editor` | Its own task, not joined to 8f: it starts at the same indent as the line above. |
| 8h | `Fix the oven timer` / `bug` | A done task: the strike covers the whole item, from its first line to its last. |
| 8i | `Fix the scale` / `readout` | An open task: the strike covers only part of it. Its row shows the `~~` marks as written, "~~Fix the scale~~ readout", as a partly struck single line does. |

A wrapped task ends at a blank line, a new list item, a heading, a fenced code block, or a line that isn't indented past the task's own start. A tag on any of its lines belongs to the whole task. When you tick it, focus it, or change its priority, Space Command edits the tag wherever it sits, and a new tag goes at the end of the task's last line.

One exception: in test files (`TESTING.md`, `TESTS.md`, and `TEST.md`), an indented `Result:` line under a test stays that test's note, so [New Round](tasks.md#a-new-round) still reads it. It isn't joined to the test's text.

**Why:** editors that wrap a list item for you indent the next line, so real wraps are always caught. A line at the margin is almost always a new thought.

**How CommonMark and GitHub differ:** CommonMark has "lazy continuation": a line at the margin right after a list item still joins it, so 8d would become part of 8c. And lines with no blank line between them are one paragraph, so 8e, 8f, and 8g would render as one run of text. Read that way, a `TODO.md` of stacked tagged lines would merge into one task and hide the rest. Obsidian, and comments on GitHub, show each new line as a line break, so people write stacked lines expecting them to stay apart. Space Command reads them the way you see them.

## Something reads wrong?

Find the closest case above, then note how your file differs: the lines, the file's name, and what Space Command showed. That's usually enough to tell a bug from a rule.
