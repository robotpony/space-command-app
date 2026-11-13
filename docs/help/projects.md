# Projects and health

Space Command finds the projects in the folders you choose: Git repos, Obsidian vaults, and Hugo sites. Nothing becomes a project, or stops being one, without your say.

Projects aren't a tab of their own. The title at the top of the panel picks one, on every tab, and the tabs show what's in it: Today what's next, Tasks its tasks, Posts its site or docs, and Clipboard its copies. Its card, under the focus, holds its health. To see every project at once, use the [projects board](#the-projects-board).

## Picking a project

Click the title, then type part of the project's name or find it in the list (see [Picking a project](tasks.md#picking-a-project)). Under All and **All projects**, **Today** lists up to five of the projects All today lists, in the same order, then each folder's projects follow. Each row has the project's health dot, or a ✓ on the one picked, and its activity bars. Press <kbd>⌥⌘1</kbd> to go back to All.

With All picked, each project's line on Today, Tasks, and Posts reads its name, its status, and its activity bars. On Today and Tasks, the status is its `PLAN.md` phase and progress, such as "2. Drafting · 6 of 9", or when it was last active. On Posts, it's when it was last active. On a narrow panel, the status gives way first, then the name, and the bars stay.

## The projects board

The board lists every project, busiest first.

To open the board:

1. Click the title, on any tab.
2. Choose **All projects**, under All. From another tab, this moves to Today.

The title reads "All projects", and the filter bar holds search alone.

To leave it, click a project's row, or click the Today tab or press <kbd>⌥⌘1</kbd> for All today. If you move to another tab instead, the Today tab comes back to the board.

Each row has:

- Its health dot.
- Its `PLAN.md` phase and progress, or when it was last active, such as "Active 3 days ago".
- Its activity bars, from commits and file changes, each project on its own scale.

The bars follow the project's age:

| The project is | Each bar is |
| --- | --- |
| Under 3 weeks old | A day, with today's bar a brighter green |
| Under 4 months old | A week |
| Older | A fortnight |

A young project's bars start part way along, from the day it began. A light week still shows beside a busy one, and a quiet one is a faint stub. The board still ranks projects by their last four weeks.

A project with no `PLAN.md` that's quiet past the stale threshold reads "Quiet since Aug 3rd" in Amber. A name in full has news since you last reviewed it, and the rest are dim.

| To | Do this |
| --- | --- |
| Pick a project and see its Today | Click its row. |
| Find a project by name or folder | Press <kbd>⌘F</kbd>, then type. |

With [Quiet](focus.md#quiet) on, projects with no recent activity fold into a **Quiet (N)** line at the end of the board. Click it to list them in place.

### Suggested projects

Folders that look like projects are suggested under the board, such as "**essays** looks like a project". To stop the suggestions, clear **Settings › General › Projects › Suggest folders that look like projects**.

To answer a suggestion:

1. Click it. It says why it looks like a project: a `PLAN.md`, numbered chapters, a `project:` note, or a Hugo site inside another project.
2. Click **Treat as Project** to make it a project, or **Not Now** to put it away.

Press <kbd>⌘Z</kbd> to take back a promotion you just made.

### Stop treating a folder as a project

A folder you made a project can go back to what it was: a site inside its project, a suggestion, or a test site in Hidden. Your files aren't changed.

To stop treating a folder as a project:

1. Right-click the project's name in the title, or open its Project Info.
2. Choose **Stop Treating as Project**.

Press <kbd>⌘Z</kbd> to make it a project again.

A folder marked as a project in its `.spacecommand.toml` (`promote = [...]`) has no Stop item. Its Project Info says it's marked in that file, so edit the file to take it back.

## Renaming a project

A project can show under a name of your choosing, such as `warped-space-command` as `space-command`. The folder keeps its name, and no file changes.

To rename a project:

1. Right-click its name in the title, or its group's line on Today or Tasks, and choose **Rename…**. A card opens under the project's card, or in its group.
2. Type the name. The card says what will change as you type, such as which tags will still link.
3. Click **Rename**, or press <kbd>Return</kbd>. <kbd>Esc</kbd> closes the card.

![The sourdough-book project with its Rename card open under the project's card. The field reads the-bread-book. The note under it reads "Tags use #the-bread-book. #sourdough-book still links. The folder and files don't change." Cancel and Rename sit below.](shot:rename "Rename, on the project's own card.")

Press <kbd>⌘Z</kbd> to take it back. To go back to the folder's name, choose **Rename…** again and click **Use Folder Name**. The panel's own names, such as All and Today, can't be used. If another project has the name, the card warns you in Amber, and that tag will ask which project it means.

In **Settings › Folders**, open the folder that holds the project, and click the pencil beside it. Its row becomes the field. For a watched folder that's itself a project, click **Rename…** on the folder's card instead.

The name shows everywhere in the panel. Under a folder's **Projects** in **Settings › Folders**, a renamed project's row reads "shows as space-command" beside its folder. You can also name a project as you add its folder (see [Adding folders later](setup.md#adding-folders-later)).

### Earlier names

The folder's name and every name the project has had keep working. Tags with any of them link to the project, copies filed under any of them stay with it, and the picker finds it by any of them. Undoing a rename leaves no trace, so a typo you take back doesn't become an earlier name.

When names overlap:

| The name | Goes to |
| --- | --- |
| Another project's current name or folder, and this project's earlier name | The other project, with no question |
| Earlier names of two projects, or the current name of two | Neither until you choose (see [Projects and categories](tasks.md#projects-and-categories)) |

To forget an earlier name, open the project's [Project Info](#project-info) and click the **×** beside it under **Earlier names**. Its tag stops linking to the project, and <kbd>⌘Z</kbd> brings it back. Removing the folder from **Settings › Folders** forgets them all.

## A project's card

With a project picked, its card leads every tab, under the focus. It's one line: a ›, the health dot, how active the project is, and its activity bars. Point at the bars for their span, such as "Activity, last 8 days". Its open flags and any news show in the line in Amber, such as "Active yesterday · 1 flag · 2 new". On a site's project, or a project with one site inside it, the line ends with the site's Preview ▶ (see [Preview](posts.md#on-the-other-tabs)).

Click the line to open the card. It holds what's new, the health flags, and Project info, and a long card scrolls inside itself past about half the panel. It stays open as you switch tabs and pick other projects, until you click the line again.

The card goes while search shows results, and over a post's or focus's detail.

To make the whole project the focus, right-click the title and choose **Focus Project** (see [A project as the focus](focus.md#a-project-as-the-focus)).

### What's new

When a project has news, its card's line counts what's done and new in Amber, and the open card's top row says more: "Since Oct 8th · 5 done · 2 new · 1 flag".

To review the news:

1. Click the "Since" line. It opens to what got done, what's new, and any new health flag.
2. Click **Hide** when you're done.

Hide clears the news, takes its counts off the card's line, and dims the project's name on the board until there's more. A flag's count stays on the line until you deal with the flag.

### Health flags

Each flag in the open card is a row.

To act on a flag:

1. Click the flag. It opens to its evidence.
2. Click one of its choices.

| Flag | Opens to | Choices |
| --- | --- | --- |
| "README.md may be out of date" | When it was reviewed, and how many commits came since | **Open README.md**, **Add Task**, **Mark Reviewed** |
| "No LICENSE" | "Most projects here have one", when they do | **Ignore**, **Add Task** |

- A doc is checked when it's a Markdown file at the top of the project with a `reviewed:` or `updated:` date. It's flagged once the project's latest activity is more than 30 days newer than that date.
- A Git repo is checked for a README, a LICENSE, a CHANGELOG, and a CLAUDE.md. A vault isn't.
- **Mark Reviewed** writes today's date to the doc's `reviewed:` field, or its `updated:` field when that's the one it has.
- **Add Task** writes a task for the fix, such as "Add a LICENSE", to the project's new-tasks file, `TODO.md` unless **Settings › Tasks › New tasks › Add new tasks to** names another. When the file isn't there, it asks before making it. The flag then reads "· task in TODO.md", with **Open TODO.md**. Any open task that names the file counts too.
- **Ignore** drops that file from the project's checks.

How active the project is, and "Quiet since", show on the card's line rather than as a flag. **Settings › General › Projects › Stale after** sets when a project reads as quiet (30 days, by default).

### Project Info

Project Info is the folded **Project info** line at the foot of a project's open card. To open it, click that line, or right-click the project's name in the title and choose **Project Info**, which opens the card too.

It shows:

- The project's folder. Click it to show the folder in the Finder.
- What it was detected as, and from what.
- Whether you made it a project, with **Stop Treating as Project**.
- The editor it opens in, which you can change.
- The tags linked to it.
- Its earlier names, once it's been renamed, each with a **×** to forget it (see [Earlier names](#earlier-names)).
- Its changelog, with **Read CHANGELOG.md for tasks**.

To unlink a tag, or send it to another project:

1. In Project Info, click the tag.
2. Choose **Unlink**, or pick a project from **Redirect to**.

A repo inside another project, like a vendored theme, can be someone else's, and its health checks are off. To change that, click **Treat as Yours** or **Treat as Someone Else's** in its Project Info.

## What's next

With a project picked, Today's **All** shows what's next for it, under the focus and the card. Each part ends in a link to its full list, with the project still picked. A part with nothing to show stays off the page, so a quiet project's Today can be its card alone.

| Part | Shows | Its link |
| --- | --- | --- |
| **Next** | Up to five open tasks, which you can tick | "All 7 tasks →" opens the Tasks tab, on **All** |
| **Draft in progress** | The draft you changed last, within **Stale after** | "All 3 drafts →" opens the Posts tab, on **All** |
| **Latest copy** | The last copy filed under this project | "All 4 copies →" opens the Clipboard tab, on **All** |

The Next card goes by priority, then in the Tasks tab's order, with a plan's other phases after the current one. It leaves out the task on the focus card, along with ideas, snoozed items, and tests from a test file. Bugs count as tasks. The link's count takes in every open task, the one on the focus card included.

Next's rows work as they do on Tasks: click a row's words for its actions, or right-click it for its menu. <kbd>↓</kbd> and <kbd>↑</kbd> move through them, and <kbd>Space</kbd> ticks the selected one. A row you tick stays on the card, and the next task joins it. Press <kbd>⌘Z</kbd> to take the tick back.

Click the draft's or the copy's line to open it (see [What Today lists](tasks.md#what-today-lists)). The switches for those lines in **Settings › General › Projects**, and [Quiet](focus.md#quiet), change All today only, so both lines still show with a project picked.

Today's other choices, such as **Top** and **Stale**, narrow to the project as they are. There's no `#p0` card or progress line with a project picked.

## On the Tasks tab

On the Tasks tab, its `PLAN.md` is one Plan section, with each phase's progress and the current phase's tasks listed under it. Click any phase to open it, and its **+** adds a task there; open phases stay open per project. Right-click a phase for **Focus Phase** (see [A section as the focus](focus.md#a-section-as-the-focus)). Once every task in a phase is done, its count reads **Squash…**, to fold its done lines into one (see [Squashing a finished phase](tasks.md#squashing-a-finished-phase)). Finished phases fold into one line at the top, such as "✓ 10 phases done". Click it to list them, and the fold stays open or closed per project. A phase you just finished keeps its row until the **Squash done tasks** delay passes. Lines tagged with the project's name in other folders gather under "Tagged `#name`".

### Test folders

A project with open tasks under `tests/`, `fixtures/`, `examples/`, or `exampleSite/` gets a one-time card on Tasks, under its own card, such as "3 tasks are in tests/. Ignore test folders?"

- **Ignore** adds those folders to the project's ignored paths, in its `.spacecommand.toml`.
- **Not Now** puts the card away.

## Bringing things back

**Settings › Advanced › Hidden** lists everything you put away, each with a way back.

| Put away | Bring back with |
| --- | --- |
| A project or blog suggestion you answered Not Now | **Show Again** |
| A test-folder card, or a tag matching two projects, answered Not Now | **Ask Again** |
| A hidden health check, or an ignored setup file | **Show Again** |
| An unlinked tag | **Link Again** |
| A test site, kept out of projects by **Never treat as sites** (see [Posts](posts.md)) | **Treat as Project** |
