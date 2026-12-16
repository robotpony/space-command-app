# Project plan: the views

How the plan is shown: a full view, wide, and a brief one in the panel. Part of [`project-plan/`](README.md).

## Round 1 (2026-12-14, `mocks/project-plan.html`, 2d982cad)

The sample `PROJECT.md` ([`format.md`](format.md) › The sample) beside both views. `?theme=dark|light`, `?file=none` and `?cut=nnl` open it in a state.

- **The sidebar (about 380 pt):** a plan card on the project page, under the health card. Its first line is the current milestone ("1.0 · 27 open", with a bar; a click shows the milestone list; ⤢ opens the full view). Then a row per lane: name, source in mono, open count, a thin bar, and its next item (the first open item of the current milestone's first started epic). Rows open in place, several at once.
- **The full view, a window:** a header with the title, the story and a milestone track (ordered dots, Moss for reached, not a Gantt chart). Lanes are rows, each headed by its name, source, open count and bar. Two cuts: **Milestones** (Done, 1.0, 2.0, Unscheduled; the default) and **Now · Next · Later** (worked out, never written: Now is what's started, an epic part done or an item with `` `#focus` ``, `` `#p0` `` or `` `#p1` ``; Next the rest of the current milestone; Later the rest). The current column gets the raised background. Each phase is an epic card with "n of m", a bar and its first open items; finished epics in a reached milestone fold to one line; test areas are tallies; parking lots are plain lists.
- **Not in a lane:** open items in a file no lane names (`TODO.md` here) get a faint row with a dashed Sage Add Lane… offer.
- **No `PROJECT.md`:** lanes fall back to the task files, named by file; the Milestones cut is off; a dashed Sage card offers a starter (Not Now, Show Starter, Create `PROJECT.md` with ⌘Z).
- **Live:** ticking a box says which file it writes; clicking a lane in the full view finds its heading in the file.

## Feedback on round 1 (Bruce, 2026-12-14)

- The mock looks good.
- The page should show the milestones visually, left to right, with progress.
- The shape: why lanes as rows with time left to right, is that a standard chart, and try alternatives to it. Round 2 tries them.

## Round 2 (2026-12-14, `mocks/project-plan-r2.html`, bc223db2)

Round 1 stays as the record. A milestone track across the top of every shape (stations evenly spaced, reached ones ticked in Moss, the current one a filling ring, Today placed by date only between two dated stations), and a compact track on the sidebar's plan card. Five shapes on the same sample, switched in the window's toolbar: **A** lanes as rows (round 1), **B** lanes as columns with milestones as bands, **C** the track as the axis with epics stacked under each station, **D** a report in one column, **E** a board for the current milestone (weak: Markdown has no "in progress"). A note on where lanes as rows come from (cross-functional swimlane flowcharts, roadmaps, Jira's swimlanes) and a table of each shape's strengths. 10 questions for this round, waiting on Bruce. `?shape=A`–`E`, `?form=A`–`C` open it in a state; 1.0's target date in the sample is invented.

## Round 2's answers on views (Bruce, 2026-12-14)

- **Keep shapes A (lanes as rows), C (the track) and D (the report)**; drop B and E (question 6).
- **C, the track, opens first** (question 7).
- **Stations evenly spaced, Today placed by date only between two dated stations** (question 8).
- **The compact track on the sidebar's plan card**, a click for the goal and Done when (question 9).
- **Progress counts epics' items, lanes' items, and tests by area** (question 10).
- **The report has value as a special view, or a command, for communicating progress. A is a strong contender too, since it communicates differently.** Bruce is still thinking about how the shapes relate: what each one means and is for (Bruce, 2026-12-14).

## Three shapes, built (Bruce, 2026-12-14)

Assume all three get built; they feel valuable, and any can be cut later. **C (the track) and A (lanes as rows)** are a switch in the window, C first. **D (the report) is a command**, Share Progress, that makes the report on demand. Round 3 draws this.

## Round 3 (2026-12-14, `mocks/project-plan-r3.html`, 13579712)

The window with a Track | Lanes switch (Track first), Share Progress… and PROJECT.md →. Track: each station shows its owner (an agent as a mention chip, never a tag) and opens with its Done when card; the current milestone's stays open, with Mark Reached offered once its exit boxes are done; later ones fold to a count. Lanes: a Done when row above the lanes, owners on the column headers. Share Progress: a sheet with Scope (this milestone or the whole plan), Since (last share, 7 or 30 days) and As (Markdown or an HTML page), a live preview, and Cancel, Save… and Copy; drawn in the toolbar, the ⋮ menu and the plan card's right-click; it reads the same completions log as the MCP's recap. The sidebar's plan card names the milestone's owner and opens to its goal, exit boxes and Mark Reached. 11 questions in the floating panel, waiting on Bruce. `?shape=C|A`, `?toml=heading|front|none`, `?share=1` open it in a state; the last share date and 1.0's target are invented.

## Sharing, rethought (Bruce, 2026-12-14, on round 3)

Keep it simple. Share is the system's share (the macOS and iOS share menu): sharing by email sends the report as HTML, and Save As writes it as Markdown. There's no options sheet: what's shared is what the view shows, so the view's own filters (milestone, lanes, period) decide the report's contents. Replaces round 3's sheet with its Scope, Since and As options.

As drawn (467f4fd1, round 3 updated in place): a share button in the window's toolbar opens the system share menu; Mail gets the report as HTML in its body, Save As… a Markdown file (`<project> progress <date>.md`). A Showing row under the toolbar holds the view's filters (whole plan or one milestone, a lane, done work in the last 7 or 30 days or none), and the report follows them. The ⋮ menu and the plan card's right-click read Share…. The designer's assumptions, not yet Bruce's: the panel's Share… shares the window's last view; Messages and Notes get HTML, AirDrop Markdown.

## Round 3's answers on views (Bruce, 2026-12-14)

- **Share lives in all three places**: the window's share button, the panel's ⋮ menu and the plan card's right-click (question 6). Questions 7 and 8 were settled by the simpler Share: no options, the view decides.
- **Mark Reached on the current station's Done when card and in the sidebar's milestone detail** (question 9).
- **Lanes keeps its Done when row** (question 10).
- **A later milestone's exit boxes fold to a count on its station** (question 11).
- **Three filters are enough**: whole plan or one milestone, a lane, and a period of done work (question 12).

## Milestones on their own (2026-12-15, `mocks/project-plan-milestones.html`)

A small round on one piece, at Bruce's request: what a milestone and Today are, and how both read in the panel and the full view.

Bruce's calls (2026-12-15):

- **Track keeps equal columns, with no true date scale**, since equal columns are what make them usable.
- **Lanes may suit a true date scale better** (to try, not settled).
- **The panel shows only the now parts**, since it's small, with enough context to place them in the rest of the plan.

As drawn, waiting on Bruce: a milestone is a point, so it's a flag; the work is the stretch before it; Today is a position, a Sage flag facing forward. The line shows time and is never Moss; only bars show work. In Track a flag stands at the end of its column, so Today falls inside the current one. In Lanes, flags and Today run down through every lane, done work is a bar on its day, and open work waits between Today and its flag, undated. The panel shows the current stretch, small flags for the rest, and only the lanes with work in this milestone; a click lists every milestone. Past its target, the stretch from the flag to Today is Terracotta, with the days late. With no target the line is dashed and Today isn't to scale. 5 questions in the floating panel. `?state=on|late|none` and `?theme=dark|light` open it in a state. The Lanes sample leaves out Inbound and `TODO.md`.

## Round 4 (2026-12-15, `mocks/project-plan-r4.html`)

The current mock, in one page: round 3's window, Share and starter, with the flags and panel from the milestones page, and the sample `PROJECT.md` as `format.md` › The format so far has it (no TOML, fields as a list, lane owners, no tag on lane headings, exit boxes as outcomes). Round 3 and the milestones page stay as records. New in it, not yet Bruce's: the Done since list sits below the plan, so the flags come first; Lanes switches between Dates and Now · Next · Later; in Dates an epic is a chip that opens to its tasks, and work in no milestone sits under Later with a dashed edge. The milestones page's 5 questions carry over. `?state=on|late|none`, `?shape=C|A`, `?file=none`, `?share=1|mail|save` and `?theme=dark|light` open it in a state.

## Open

From round 1's questions, each with the mock's recommendation:

- **The full view's home (7):** an app window, or a report page (Preview could serve it). Recommended: a window.
- **The default cut (8):** Milestones, with Now · Next · Later beside it. Recommended: yes.
- **Files no lane names (10):** a "Not in a lane" row. Recommended: yes.
- **The lane strip (11):** under the health card, several lanes open at once. Recommended: yes.
- **What each shape is for (round 2):** the commander's reading, for Bruce to weigh: C navigates (where the project is on its road, and what's next to reach the next milestone; for the owner, daily), A coordinates (how the work spreads across lanes, which lane is thin or holding a milestone up; for running lanes and agents), D communicates (a snapshot told to someone else, in prose; a command, Share Progress, rather than a switch). Settled as above (Bruce, 2026-12-14).
