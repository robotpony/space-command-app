# Projects and health

Space Command finds the projects in the folders you choose: Git repos, Obsidian vaults, and Hugo sites. Each one gets its own scope in the Tasks tab, a health card, and a row on the projects board. Nothing becomes a project, or stops being one, without your say.

## The projects board

Choose All projects from the Tasks tab's scope menu. Every project is listed, busiest first, with:

- Its health dot.
- Its `PLAN.md` phase and progress, such as "2. Drafting · 6 of 9", or when it was last active ("Active 3 days ago").
- Eight weeks of activity, from commits and file changes.

A project quiet past the stale threshold reads "Quiet since Aug 3rd" in Amber. A name in full has news since you last reviewed it, and the rest are dim.

Click a project to open its scope. Press <kbd>⌘F</kbd> to find one by name or folder.

### Suggested projects

Folders that look like projects are suggested under the board, such as "**essays** looks like a project". Click one to see why: a `PLAN.md`, numbered chapters, a `project:` note, or a Hugo site inside another project.

- Treat as Project makes it a project.
- Not Now puts the suggestion away.

## A project's scope

A project's scope leads with its focus card, then its health card, then its tasks. Its `PLAN.md` is one Plan section, with every phase's progress and the current phase's tasks listed under it. Lines tagged with the project's name in other folders gather under "Tagged `#name`".

### What's new

When a project has news, the health card's top line says so: "Since Oct 8th · 5 done · 2 new · 1 flag". Click it to see what got done, what's new, and any new health flag. Hide clears the news and dims the project's name on the board until there's more.

### Health flags

Each flag on the health card is a row. Click it for the evidence and your choices.

| Flag | Opens to | Choices |
| --- | --- | --- |
| A doc may be out of date | When it was reviewed, and how many commits came since | Open, Add Task, Mark Reviewed |
| A setup file is missing, such as a LICENSE | The missing file | Add Task, Ignore |
| Quiet | When it last changed | None |

- Mark Reviewed writes today's date to the doc's `reviewed:` field.
- Add Task writes a task for the fix, such as "Add a LICENSE", to the project's `TODO.md`. The flag then reads "· task in TODO.md".
- Ignore drops that file from the project's checks.

Settings › General › Health sets when a project reads as stale and when its docs may be out of date.

### Project Info

The ⓘ on the health card opens Project Info. Right-clicking the project's name in the header opens it too. It shows:

- The project's folder. Click it to show the folder in the Finder.
- What it was detected as, and from what.
- The editor it opens in, which you can change.
- The tags linked to it. Click one to Unlink it, or to send it to another project with Redirect to.
- Its changelog, with "Read CHANGELOG.md for tasks".

A repo inside another project, like a vendored theme, can be someone else's. Its health checks are off. Treat as Yours and Treat as Someone Else's switch it.

### Test folders

A project with open tasks under `tests/` or `fixtures/` gets a one-time card, such as "3 tasks are in tests/. Leave test folders out?" Leave Out adds those folders to the project's `.spacecommand.toml` ignores.

## Bringing things back

Settings › Advanced › Hidden lists everything you put away, each with a way back:

- Suggestions you answered Not Now: Show Again.
- Cards you answered Not Now, about test folders or a tag matching two projects: Ask Again.
- Hidden health checks and ignored setup files: Show Again.
- Unlinked tags: Link Again.
