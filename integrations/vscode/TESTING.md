# Testing

Hand tests for ␣⌘ Space Command for VS Code. Install with `scripts/install.sh` first, then open a Markdown file in VS Code.

## 0.2.0

- [x] V1. On `- [ ] polish the moon rocks #todo`, run Space Command: Mark Done or Reopen from the palette. It reads `- [x] polish the moon rocks #todone`; ⌘Z puts it back in one step. #p0
- [x] V2. Right-click a task line. Space Command's commands are in the menu, with P0 to P4 and Remove Priority under Priority, and none of them show in a file that isn't Markdown. #p0
- [x] V3. Select three task lines and some prose, and choose Priority › P1. Each task gets `#p1`, the prose doesn't, and one ⌘Z undoes all three. #p0
- [x] V4. With the cursor on `### Errands #todo` over two open boxes, Mark Done or Reopen says to complete them one by one; Complete All Under Heading ticks both. #p0
- [x] V5. Open in Space Command on a task line opens Space Command at that task. Try a task with `&` and `+` in it too. #p0
- [x] V6. In a file with Windows line endings (CRLF in the status bar), Complete All Under Heading keeps them CRLF. #p0

## 0.3.0

- [x] V7. Put the cursor on `- [ ] polish the moon rocks #todo #p1` and press ⌘. The list reads Mark Done, Focus, Snooze, Priority P0, P2, P3, P4, Remove Priority (no P1). Choose Focus: `#focus` is added, and ⌘Z takes it off. #p0
- [x] V8. On prose, a plain bullet, or an untagged heading, ⌘. offers none of Space Command's actions. On `### Moon base #todo` over two boxes, it offers Focus, Snooze and the priorities, but not Mark Done. #p0
- [x] V9. On a task, ⌥⌘. marks it done without a list; on a done task, it reopens it. #p0

## 0.4.0

- [x] V10. Over `### Moon base #todo` with one of three boxes ticked, the line above reads `1 of 3 | Sort | Complete All`. Tick another box and it reads `2 of 3`. #p0
- [x] V11. Click Sort: open tasks move above done ones, `#p1` before untagged; ⌘Z puts the order back. Click Complete All: every box is ticked, Complete All goes away, and the count reads `3 of 3`. #p0
- [x] V12. In TODO.md, a plain `## Errands` heading over two boxes gets the count and Sort too. In any other note, it gets nothing. #p0
- [x] V13. On a task, ⌘↩ marks it done, and again reopens it; ⌥⌘F adds `#focus`, and again takes it off. #p0
- [x] V14. On prose or a plain bullet, ⌘↩ still inserts a line below and ⌥⌘F still opens Replace. #p0

## 0.4.1

- [x] V15. In TODO.md, on an untagged `- [ ] feed the dragon`, ⌘↩ ticks the box and adds no tag; ⌘. offers Mark Done first. In any other note, the same line gets neither. #p0

## 0.5.0

- [x] V16. Click inside `[ ]` on `- [ ] feed the dragon #todo`: it reads `- [x] feed the dragon #todone`. Click it again: it's open and `#todo` again. ⌘Z undoes each click in one step. #p0
- [x] V17. The pointer is a hand over a box. Clicking just left of `[` or just right of `]` only moves the cursor. #p0
- [x] V18. Under `### Moon base #todo`, a click ticks the box and adds no tag; in TODO.md, the same. A plain `- [ ]` box in any note flips too. #p0
- [x] V19. Moving onto a box with the arrow keys, or dragging a selection across it, never ticks it. #p0
- [x] V20. Clear Space Command › Click Boxes in Settings: clicks only move the cursor, and the hand is gone. Turn it back on. #p0

## 0.6.0

- [x] V21. `- [ ] tune the rover #todo #p0 #p1 #p2 #moonbase #snooze` and `- teach the toaster French #idea`: `#p0` Terracotta, `#p1` Clay, `#p2` Amber, `#idea` Sage, `#snooze` a dashed outline, `#todo` and `#moonbase` Dim, each on a soft chip. #p0
- [x] V22. `- [x] pack the cheese #todone #p1`: the text is dimmed and struck, and its tags are faded, not coloured. #p0
- [x] V23. Beside the line numbers, a Leaf ring marks a `#focus` task and a Terracotta dot marks a `#p0` one; a done task gets neither. #p0
- [x] V24. Switch VS Code between a light and a dark theme: the colours follow, and read clearly in both. #p0
- [x] V25. Tags inside backticks, a code block, or front matter stay plain. Clear Space Command › Tag Colours in Settings: everything goes back to plain. Turn it back on. #p0

## 0.7.0

- [x] V26. Open the Markdown preview (⇧⌘V or ⌘K V) on a note with tasks: tags are chips in their colours, boxes are drawn as boxes, and done tasks are dimmed and struck (their sub-items aren't). #p0
- [x] V27. Click an open box in the preview: the editor's line reads `[x]` and `#todone`, and the preview redraws ticked. ⌘Z in the editor puts it back. If VS Code asks whether to let Space Command open the link, say what it shows. #p0
- [x] V28. Edit the line in the editor, then click its box in the preview before it redraws: nothing is ticked, and a message says the line changed. #p0
- [x] V29. Tags in code stay plain in the preview, and plain bullets get no boxes. With Space Command › Tag Colours off, the preview is VS Code's own again. #p0

## 0.8.0

- [x] V30. After a word in a Markdown file, type `#`: the list starts `#todo`, `#todone`, `#idea`, `#principle`, `#focus`, `#p0`…`#p4`, `#snooze`, each with its hint, then the file's own tags. Pick one: it's written with a space after it. #p0
- [x] V31. Type `#todo`: the list narrows to `#todo`, `#todone`, `#todos`, `#todones`. A `#` at the very start of a line (a heading) suggests nothing. #p0
- [x] V32. Type `@to`: `@today` and `@tomorrow` show the date they'll write; pick `@today` and the date goes in, not `@today`. #p0
- [x] V33. With `- [ ] ask @Riya about the moon #todo` in the file, type `@`: after the dates and `@me` comes `@Riya`. A name only in prose isn't offered. #p0
- [x] V34. Change Space Command › Date Format in Settings to 2026-07-10: `@today` now writes today as YYYY-MM-DD. #p0

## 0.9.0

- [x] V35. On a blank line, run Space Command: Quick Add TODO: it reads `- [ ] #todo ` with the cursor after the box. On `water the robot ferns`, it adds ` #todo` to the end. #p0
- [x] V36. On `- [ ] tune the rover #todo` with an indented sub-item, run Move TODO to Another File… and pick a note: both lines leave, and land at the end of that note, which is saved. The note you picked comes first in the list next time. #p0
- [x] V37. Move a box from under `### Moon base #todo`: it lands as `- [ ] … #todo`. Move the heading itself: its whole section goes, with a blank line before it in the target. #p0
- [x] V38. With the target open and unsaved changes in it, Move adds to it and leaves it unsaved. ⌘Z in the source brings the line back (VS Code may ask whether to undo in both files). #p0
- [x] V39. On prose, Move says the cursor isn't on a task, an idea or a tagged heading, and nothing changes. #p0

## 0.10.0

- [x] V40. On `- [ ] feed the dragon #todo`, put the cursor inside the box, delete the space and type `x`: the tag becomes `#todone`. One ⌘Z puts back the box and the tag together. #p0
- [x] V41. On `- [x] feed the dragon #todone`, select the `x` and type a space: the tag becomes `#todo`. #p0
- [x] V42. Under `### Moon base #todo`, type `x` into a box: only the box changes. Typing `#todo` after a ticked box elsewhere is left as you typed it. #p0

## 0.11.0

- [x] V43. After a word, type `#tri`: `#triage` is offered with the hint "to sort". On a heading, it shows as a green chip. #p0
- [x] V44. Under `## Beta requests #triage`, write `- Calendar view → Phase 25`, `- Undo history → Future` and `- ~~Sync to phone~~`: all three are dimmed and struck. `- Export to CSV` isn't. The same `→ Future` line under an untagged heading isn't dimmed. #p0
- [x] V45. On `- Export to CSV` under that heading, ⌘↩ and ⌘. do nothing, and Mark Done from the command palette says the line is for sorting in Space Command. A `- [ ] check the logs #todo` line under it still ticks. #p0
- [x] V46. In a note starting with a bare `#triage` line, plain bullets and boxes behave as in V44 and V45. In a file named PLAN.md, a `#triage` heading's boxes tick as tasks. #p0
- [x] V47. Open the Markdown preview on that note: `#triage` is a green chip, and the sorted lines are dimmed. #p0

## 0.11.1

- [x] V48. Under `## Beta requests #triage`, `- Settings search → Beta requests` is dimmed and struck; `- Settings search → beta requests` isn't. #p0
- [x] V49. In a note starting with a bare `#triage` line, a bullet nested under another is plain text: ⌘↩ ticks nothing there and Mark Done doesn't say it's for sorting. A nested `- [ ]` box is still a line to sort. #p0

## 0.12.0

- [ ] V50. On `- [ ] call the bank #todo`, run Toggle Snooze: `#snooze/<tomorrow>` is added, as a dashed chip. Run it again: the tag goes.
- [ ] V51. Run Snooze Until… and pick In a Week: `#snooze/<a week out>` is written. Pick In a Week again: it says "Already snoozed until …". Pick No Date: the tag becomes `#snooze`.
- [ ] V52. Snooze Until… › Pick a Date…: yesterday's date is refused ("Pick a day after today."), and so is `next week`; a day next month is written.
- [ ] V53. Change a snooze's date to yesterday: its chip turns plain, Toggle Snooze writes `#snooze/<tomorrow>` over it, and under `### Errands #todo` the woken line counts in the progress lens.
- [ ] V54. Press ⌘. on a task: Snooze Until… sits after Snooze. Under `## Someday #snooze`, Toggle Snooze on a task says "Its heading is snoozed."
