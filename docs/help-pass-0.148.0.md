# Help pass to 0.148.0

For the content session, from a read-only audit of `docs/help/` against the code (2026-11-03). The audit's findings weren't each re-verified, so check the code before changing a line, and delete this file when the pass is done. Links, anchors, `shot:` references and integration versions came back clean.

## Preview

1. `posts.md:378`: the log isn't replaced. It adds to it, keeps earlier starts and trims past 1 MB, recording the search for Hugo and how the server ended (0.146.2).
2. `posts.md:382-388`, `:315`, `:351`: the card is now one line ending in Details, and the popover holds Copy, hints, each error with its place, Full error, Add as Task, Show Log and the fitting link (0.147.0). The same form shows on a failed new post and on a project card.
3. `posts.md:386`: the link reads Install Help; "How to install hugo" is only its tooltip.
4. Missing: Details' Copy report and Add as Task; the empty-theme hint (the command is named, never run); the slow-shell message; a post's and a focus's detail showing the error line (`posts.md:217-239`, `focus.md:38`; 0.147.1, 0.147.2).
5. New in 0.148.0: the removed-in-Hugo hint box and page list. It shows five pages, then "and N more"; a click opens a page at the line; Copy has them all. `--preview-state failed` and `theme` draw the box with seven sample pages, which suits a help shot. As built: `docs/design/posts.md` › Hugo version mismatch.

## Other corrections

6. `posts.md:72,278`, `setup.md:415`: Recent is a read-only count (`Settings.swift:1386`), not a setting. Say "three".
7. `tasks.md:410` "Drafts are never squashed": Squash in Today clears Today's Draft in progress line, and the post stays. Also `tasks.md:183,416`, `setup.md:402,422`, `clipboard.md:293`.
8. `clipboard.md:230`: `/agent-map` is `/space-command:agent-map`, and it needs the plugin. `clipboard.md:179` could mention the plugin's hook adding the ␣⌘ Questions line.
9. `tips.md:69`: a copy's right-click menu is Copy, Copy Answers or Copy Summary where they apply, then Remove.
10. `triage.md:49`: Copy Summary is also at the open copy's foot, with ⌘C. Add ⌘C to `keys.md:62`.
11. `tips.md:116` "click the ␣⌘ badge again": with Window buttons on (the default) there's no badge. Use its red button, as `keys.md:162` does.
12. `setup.md:22`, `tips.md:13`: the mark's menu leads with Focus the `#p0`s while the dot shows (`focus.md:211` has it right).
13. `keys.md:60`: the ⌘Z list leaves out triage choices and Squash Phase.
14. `tasks.md:102-110,127`: `#principle` is missing from the tag table.
15. `index.md:34`: says it describes 0.146.1; update it after the pass.

## Not written yet (`PLAN.md` › Phase 25)

- A help page for Space Command for Claude Code, which may wait on questions 128-130, since the repo is private.
- The `CLAUDE.md` snippet for `spacecommand://reveal` links, with `text` and `heading`; `tips.md:36` has only the bare URL.
