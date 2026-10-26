# Writes

How writes and their refusals look: on the row, interrupted writes, and the wording for each refusal. Part of the [design log](README.md).

- **Refused writes are shown on the row, in Terracotta.** "No longer in TODO.md. Nothing was changed." with Open TODO.md. If an item matches several lines, the row lists them by line number and section to pick from, plus Cancel.
- **Interrupted writes:** on launch, an unfinished journal entry shows as a Terracotta card under the focus card: "TODO.md may be half-written", then Open TODO.md, Keep File, and Restore Original.

## Refusal wording

Proposed wording for each `WriteRefusal`, for Phase 7. The rules:

- A refusal shows where the action was taken: on the item's row for item actions, in the sheet for a new post, on the root's row in Settings › Folders for ignores, and on the card for crash recovery.
- The reason comes first, then "Nothing was changed." The reason names the file by its name, not its path. When the name alone is ambiguous, the row's section heading already shows the project.
- Terracotta, as for any refused write (see Motion). Buttons follow the HIG order: the primary action trails.
- Each refusal clears on the next action, or when you leave the view. It isn't a toast.

| Case | Wording | Buttons |
|---|---|---|
| `missing` (item) | No longer in TODO.md. Nothing was changed. | Open TODO.md |
| `missing` (file) | TODO.md is gone. Nothing was changed. | none (the row goes with the next scan) |
| `ambiguous` | Matches 2 lines in TODO.md. | a button per line (line number, section), then Cancel |
| `notApplicable` (stale index) | Core's reason as written: "Already done.", "Already open.", "Already snoozed.", "Already the focus.", "Already #p1.", "Its priority comes from its heading.", "Its heading is snoozed.", "Complete the items under this heading one by one.", or the reopen-by-section one | none |
| `notApplicable` (anything else) | This item can't be changed that way. (The reason goes to the log.) | none |
| `notApplicable` "Nothing to change." | no message: the file already says what you asked for, so it's treated as done | none |
| `evicted` | TODO.md isn't downloaded. Nothing was changed. | Open TODO.md (opening downloads it, which is your call) |
| `unreadable` | Can't change TODO.md without touching other text in it. Nothing was changed. | Open TODO.md |
| `exists` | posts/hello.md already exists. Nothing was created. | Open hello.md |
| `changedDuringWrite` | TODO.md kept changing while saving. Nothing was changed. | Try Again |
| `changedSince` (undo) | TODO.md was edited since. Undoing would lose that edit, so nothing was changed. | Open TODO.md |
| `rootUnavailable` | ~/Dropbox isn't available. Nothing was changed. | Open Settings… (Folders) when access was lost; none when a volume is just unmounted |
| `nothingToUndo` | no text: ⌘Z plays the system alert sound, as elsewhere on the Mac | none |
| `failed` | Couldn't save TODO.md. Nothing was changed. The system's reason follows in Dim. | Open TODO.md |
| `interrupted` | Couldn't finish. NOTES.md changed while this was being written. | none: the file's interrupted card appears (Keep File, Restore Original) |

Points to settle:

- "Nothing was changed" is true for every case but `interrupted` (checked with the Writer, Index 0.3.1). Most refusals happen before any byte is written, and each `changedDuringWrite` attempt is rolled back before the next starts. `interrupted` is the one exception: a change to several files failed part way, and another app saved one of them in the same moment, so it can't be put back. That file gets the interrupted card, as after a crash. It's rare, and a single-file write can't hit it.
- Internal `notApplicable` reasons ("Its format has no pattern.", "It isn't a block.", and Make a Task on the wrong form) never reach a row: the index knows each item's form, so the app doesn't offer those actions. If one slips through, it gets the generic line above. Only reasons a stale index can cause (finished in an editor, then clicked) get their own wording.
- **Decided 2026-10-16:** when an undo is refused and the changed row isn't in view (⌘Z after you've moved on), the app switches to the view that holds the row and shows the refusal there, the same as a click on the item would. To be checked in playtesting (see Open in the [design log](README.md)). As built (0.43.1): search is put away, then the tab and scope switch: Tasks first (an open row from the file, else a done one, in its project's scope or All tasks), then Posts (the site listing the post). It still beeps when no row from the file is listed anywhere, such as a `.spacecommand.toml` or `REFERENCE.md`.
- **The line picker, as built (0.43.0).** When a one-item change (complete, priority, snooze, focus on one line) is refused because several lines tie, the row reads "Matches 2 lines in TODO.md." in Terracotta, then a Sage button per line, "Line 12 · Methods" (its number, and its section if there is one), then Cancel. A pick runs the same change on that line through the Writer, so ⌘Z undoes it; Cancel writes nothing. Leaving the view or ⌘Z drops a pending pick. Moving focus touches two lines, maybe in two files, so one pick can't settle it: its refusal keeps Open <file>.
- **Real editors, offscreen half (the coder, 2026-10-26, f5b83d2).** Obsidian and VS Code save in place, which the mid-write tests already cover. iA Writer, TextEdit and other document apps save "safely", writing a new file and renaming it over the old one. Four WriterTests cover that, with no app change: a safe save mid-write is retried into the editor's new file; a file replaced since indexing is written in place; undo keeps lines an editor added; and an editor saving its older copy over our tick loses the tick, with ⌘Z refusing ("changed since") and leaving the file alone. **Open finding:** the refused change stays on the undo stack, so ⌘Z keeps refusing it and can't reach older changes until the line is put back. Not a bug yet: hand test T113 (one file per editor, in `~/projects/test/editors`) shows whether it happens in practice.
