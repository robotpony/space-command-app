# Projects and health

Space Command finds the projects in the folders you choose: Git repos, Obsidian vaults, and Hugo sites. Each one gets a row on the projects board and a page of its own, with its health and what's next, on the Projects tab. Nothing becomes a project, or stops being one, without your say.

## The projects board

To open the board:

1. Click the Projects tab, or press <kbd>⌘2</kbd>.
2. If a project is picked, click the title and choose **All projects**, or press <kbd>⌥⌘1</kbd>.

Every project is listed, busiest first, with:

- Its health dot.
- Its `PLAN.md` phase and progress, such as "2. Drafting · 6 of 9", or when it was last active, such as "Active 3 days ago".
- Its activity bars, from commits and file changes, each project on its own scale.

The bars follow the project's age:

| The project is | Each bar is |
| --- | --- |
| Under 3 weeks old | A day, with today's bar a brighter green |
| Under 4 months old | A week |
| Older | A fortnight |

A young project's bars start part way along, from the day it began. A light week still shows beside a busy one, and a quiet one is a faint stub. The board still ranks projects by their last four weeks.

A project quiet past the stale threshold reads "Quiet since Aug 3rd" in Amber. A name in full has news since you last reviewed it, and the rest are dim.

| To | Do this |
| --- | --- |
| Open a project's page | Click the project. It becomes the pick on every tab. |
| Find a project by name or folder | Press <kbd>⌘F</kbd>, then type. |

With [Quiet](focus.md#quiet) on, projects with no recent activity fold into a **Quiet (N)** line at the end of the board. Click it to list them in place.

The filter bar, under the header, narrows the board. Each choice is an icon, and only the one that's on is named; point at the others for their names:

| Choice | Shows |
| --- | --- |
| **All** | Every project |
| **Active** | Projects active within the stale threshold, **Settings › General › Projects › Stale after** |
| **Needs a look** | Projects with a [health flag](#health-flags), such as docs behind the code or uncommitted work |
| **Quiet** | Projects with no activity past the stale threshold |

Anything but **All** shows in the title, as in "All projects · Active". Click the Projects tab while you're on it to step through the choices, then back to **All**.

### Suggested projects

Folders that look like projects are suggested under the board, such as "**essays** looks like a project".

To answer a suggestion:

1. Click it. It says why it looks like a project: a `PLAN.md`, numbered chapters, a `project:` note, or a Hugo site inside another project.
2. Click **Treat as Project** to make it a project, or **Not Now** to put it away.

Press <kbd>⌘Z</kbd> to take back a promotion you just made.

### Stop treating a folder as a project

A folder you made a project can go back to what it was: a site inside its project, a suggestion, or a test site in Hidden. Your files aren't changed.

To stop treating a folder as a project:

1. Right-click the project's name in the header, or open its Project Info.
2. Choose **Stop Treating as Project**.

Press <kbd>⌘Z</kbd> to make it a project again.

A folder marked as a project in its `.spacecommand.toml` (`promote = [...]`) has no Stop item. Its Project Info says it's marked in that file, so edit the file to take it back.

## A project's page

Pick a project on the Projects tab to see its page: its focus card, then its health card, then [what's next](#whats-next), and a [test folders](#test-folders) card when it has one. The page shows the next few tasks, and every one of them is on the Tasks tab, with the project still picked. The health card's activity line, such as "Active today", carries its activity bars, as on the board. The span shows under them, such as "8 days", "8 weeks", or "16 weeks", and hovering over the bars says the same, as in "Activity, last 8 days".

On the Tasks tab, its `PLAN.md` is one Plan section, with each phase's progress and the current phase's tasks listed under it. Click any phase to open it, and its **+** adds a task there; open phases stay open per project. Right-click a phase for **Focus Phase** (see [A section as the focus](focus.md#a-section-as-the-focus)). Once every task in a phase is done, its count reads **Squash…**, to fold its done lines into one (see [Squashing a finished phase](tasks.md#squashing-a-finished-phase)). Finished phases fold into one line at the top, such as "✓ 10 phases done". Click it to list them, and the fold stays open or closed per project. A phase you just finished keeps its row until the **Squash done tasks** delay passes. Lines tagged with the project's name in other folders gather under "Tagged `#name`".

To make the whole project the focus, right-click the title and choose **Focus Project** (see [A project as the focus](focus.md#a-project-as-the-focus)).

### What's new

When a project has news, the health card's top line says so: "Since Oct 8th · 5 done · 2 new · 1 flag".

To review the news:

1. Click the "Since" line. It opens to what got done, what's new, and any new health flag.
2. Click **Hide** when you're done.

Hide clears the news, and dims the project's name on the board until there's more.

### Health flags

Each flag on the health card is a row.

To act on a flag:

1. Click the flag. It opens to its evidence.
2. Click one of its choices.

| Flag | Opens to | Choices |
| --- | --- | --- |
| A doc may be out of date | When it was reviewed, and how many commits came since | **Open**, **Add Task**, **Mark Reviewed** |
| A setup file is missing, such as a LICENSE | The missing file | **Add Task**, **Ignore** |
| Quiet | When it last changed | None |

- **Mark Reviewed** writes today's date to the doc's `reviewed:` field.
- **Add Task** writes a task for the fix, such as "Add a LICENSE", to the project's `TODO.md`. The flag then reads "· task in TODO.md".
- **Ignore** drops that file from the project's checks.

**Settings › General › Projects › Stale after** and **Settings › Advanced › Docs may be out of date** set when a project reads as stale, and when its docs may be out of date.

### Project Info

Project Info is the folded **Project info** line at the foot of a project's card. To open it, click that line, or right-click the project's name in the header and choose **Project Info**.

It shows:

- The project's folder. Click it to show the folder in the Finder.
- What it was detected as, and from what.
- Whether you made it a project, with **Stop Treating as Project**.
- The editor it opens in, which you can change.
- The tags linked to it.
- Its changelog, with **Read CHANGELOG.md for tasks**.

To unlink a tag, or send it to another project:

1. In Project Info, click the tag.
2. Choose **Unlink**, or pick a project from **Redirect to**.

A repo inside another project, like a vendored theme, can be someone else's, and its health checks are off. To change that, click **Treat as Yours** or **Treat as Someone Else's** in its Project Info.

### What's next

Under the health card, the page shows what's next for the project. Each part ends in a link to its full list, with the project still picked. A part with nothing to show stays off the page, so a quiet project's page can be its health card alone.

| Part | Shows | Its link |
| --- | --- | --- |
| **Next** | Up to five open tasks, which you can tick | "All 7 tasks →" opens the Tasks tab, on **All** |
| **Draft in progress** | The draft you changed last, within your stale threshold | "All 3 drafts →" opens the Posts tab, on **All** |
| **Latest copy** | The last copy filed under this project | "All 4 copies →" opens the Clipboard tab, on **All** |

The Next card goes by priority, then in the Tasks tab's order, with a plan's other phases after the current one. It leaves out the task on the focus card, along with ideas, snoozed items, and tests from a test file. Bugs count as tasks. The link's count takes in every open task, the one on the focus card included.

Next's rows work as they do on Today: click a row's words for its actions, or right-click it for its menu. A row you tick stays on the card, and the next task joins it. Press <kbd>⌘Z</kbd> to take the tick back.

Click the draft's or the copy's line to open it, as on Today (see [What Today lists](tasks.md#what-today-lists)). The switches for those lines in **Settings › Tasks › Today**, and [Quiet](focus.md#quiet), change Today only, so both lines still show here.

### Test folders

A project with open tasks under `tests/` or `fixtures/` gets a one-time card, such as "3 tasks are in tests/. Leave test folders out?"

- **Leave Out** adds those folders to the project's `.spacecommand.toml` ignores.
- **Not Now** puts the card away.

## Bringing things back

**Settings › Advanced › Hidden** lists everything you put away, each with a way back.

| Put away | Bring back with |
| --- | --- |
| A suggestion you answered Not Now | **Show Again** |
| A test-folder card, or a tag matching two projects, answered Not Now | **Ask Again** |
| A hidden health check, or an ignored setup file | **Show Again** |
| An unlinked tag | **Link Again** |
| A test site, kept out of projects by "Never treat these as Hugo sites" (see [Posts](posts.md)) | **Treat as Project** |
