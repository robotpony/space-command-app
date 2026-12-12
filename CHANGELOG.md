# Changelog

Space Command's changes, newest first. Versions are `major.minor.patch`, pre-1.0.

## 0.175.3 — 2026-12-12

### Fixed

- A tagged heading's section is one group in Tasks when it holds both checkbox lines and lines tagged on their own, in the file's order. It showed as two groups with the same name.
- With Keep panel in front set to Never, the panel no longer stays over every window after it's been shown over a full-screen app. Switching desktops, or clicking another app's window, lets that window cover it again.

## 0.175.2 — 2026-12-12

### Fixed

- Squash Phase keeps a link at the end of an item. "See the [design](docs/x.md)" stays a link instead of losing where it points; a version or test number in brackets after it still goes.

## 0.175.1 — 2026-12-12

### Fixed

- Squash Phase shortens every item the same way: up to its first colon or semicolon, without a trailing version, test number or doc link in brackets, and without its full stop. Items no longer join as ".;".
- Squash Phase always says where the full text is: "in full with `git show …`" for the last commit that holds the phase, or "full text not committed yet" when it isn't committed. Earlier squashes' pointers are gathered into the same note.
- An earlier squash nested under an item keeps its list in the squashed line, and the Squash card counts the other nested lines that go with their item.

## 0.175.0 — 2026-12-12

### Added

- In `PLAN.md`, a line without a box that's tagged `#todo` or `#todone` is a task, as in any other note, and counts toward its phase. It's done when tagged `#todone` or struck through end to end. Ideas and principles in a plan still aren't counted.
- Squash Phase folds in done tagged lines too, and an open one stops it, as an open box does.

### Fixed

- A struck-through task with an empty box no longer stops Squash Phase.

## 0.174.1 — 2026-12-12

### Changed

- A struck-through task is done in every file. In `TODO.md` and `PLAN.md`, `- [ ] ~~Fix the oven timer~~` now reads done, as it already did in other notes, and counts toward its phase in a plan. A task struck through only in part stays open. Reopening it takes the strike-through off.

## 0.174.0 — 2026-12-12

### Added

- A task that wraps onto an indented second line is one task, as Markdown shows it, with the tags on any of its lines. Ticking it, or setting its priority, focus or snooze, changes the tag wherever it sits, and a new tag goes at the end of its last line. A line at the task's own indent is never part of it, so tasks written on lines one after another stay separate. Struck through, a wrapped task is done only when the whole of it is.

## 0.173.32 — 2026-12-10

### Fixed

- With VoiceOver, the panel's title, its ⋮ menu, Clipboard's chips with a menu, the destination in an edit card and a site's name in Posts all work when pressed, and a chip is read as selected only when it's on.

## 0.173.31 — 2026-12-10

### Changed

- Moving through Tasks with the arrow keys, and folding and unfolding, is quicker in big lists: the list is no longer worked out again each time it's drawn.

## 0.173.30 — 2026-12-10

### Fixed

- Settings › General › Launch at login shows what's true after you change it in System Settings › General › Login Items. When macOS is waiting for you to allow it, Settings says so, with a button that opens Login Items.

## 0.173.29 — 2026-12-10

### Fixed

- Space Command quits when a script or the system asks it to (a `kill`, say), rather than staying open until it's forced to.

## 0.173.26 — 2026-12-10

### Fixed

- An image folder in Settings › Sites that reaches above the site with `..` is passed over, so Save to Post never puts an image outside your site's folder.

## 0.173.24 — 2026-12-10

### Fixed

- A folder you rename or move while Space Command is running is followed to its new place, its tasks kept. One that goes away, or whose disk is ejected, shows as unavailable straight away, and comes back when it's there again.

## 0.173.23 — 2026-12-10

### Fixed

- When another app saves a file at the very moment Space Command writes to it, the other app's version is kept and Space Command's change is made again on top of it, rather than one of them being lost.
- Undoing a change that removed a file brings it back with its Finder tags, permissions and creation date, not only its text.
- Space Command's writes reach the disk itself before they count as done, so a power cut just after one can't lose it.

## 0.173.22 — 2026-12-10

### Fixed

- Quitting Space Command stops each preview server and everything it started before the app goes, so a slow one no longer holds on to its port.
- A preview server that ends by itself no longer leaves processes it started running.

## 0.173.21 — 2026-12-10

### Fixed

- Copying a large image, such as a photo or a big TIFF, no longer freezes the panel while the Clipboard tab reads it. Its tile shows a moment later.

## 0.173.20 — 2026-12-10

### Fixed

- A file with thousands of done items, such as a long changelog or plan, is read many times faster.

## 0.173.19 — 2026-12-10

### Fixed

- After a quit, Space Command picks up each folder's changes from where it left off, rather than going back over days of a quiet folder's history at launch.

## 0.173.18 — 2026-12-10

### Changed

- Settings › Integrations offers Space Command for Claude Code 0.3.4.

### Fixed

- A very long line of text, such as pasted data or a minified file's contents, no longer stalls the panel when it shows as a task.

## 0.173.17 — 2026-12-10

### Fixed

- A section headed "Unresolved", "Not fixed" or "Undone" holds open items, and one headed "Reopened" no longer reads as an open section.
- Reopening an issue whose title says "resolved", such as "Unresolved crash", takes off only the ✅ RESOLVED at the end of its heading, leaving the title as written.

## 0.173.16 — 2026-12-10

### Changed

- Settings › Integrations offers Space Command for Claude Code 0.3.3 and Space Command for VS Code 0.11.2.

## 0.173.15 — 2026-12-10

### Fixed

- Preview keeps an Eleventy site's server to your own Mac, so its drafts aren't visible to other computers on your network.

## 0.173.14 — 2026-12-10

### Fixed

- Links in task text open only web and mail addresses. A link to anything else, such as a file on disk or another app, shows as plain text. Wiki links still open their notes.

## 0.173.13 — 2026-12-09

### Changed

- A tag can start right after `~`, so a struck-through line like `~~#todo fix the hinge~~` reads as a done task.

## 0.173.12 — 2026-12-09

### Fixed

- A file that opens with a `---` line and has another further down, with ordinary text between them, now has its tasks read, rather than that part being taken for front matter.
- A new post or file that fails to save leaves no empty folders behind.
- The Clipboard tab keeps noticing copies while a menu is open.
- A Hugo command that hangs is stopped for certain, along with anything it started.

## 0.173.11 — 2026-12-09

### Changed

- Reading your files is quicker: a long file of tagged lines takes about a seventh of the time it did.
- Text files over 10 MB, usually logs or exported data, are no longer read for tasks.
- Posts no longer reread each site's settings every time the panel updates, and never download a site file that iCloud has moved off this Mac.
- An image copied as a TIFF over 200 MB shows as too large to keep at once, instead of being converted first.

### Fixed

- A project's health flag for a missing file, such as `.gitignore`, now counts a task that names it as tracking it.
- A line with thousands of unclosed square brackets no longer takes seconds to read.

## 0.173.10 — 2026-12-09

### Changed

- The first scan of your folders, and each round of changes after it, saves to the index in far fewer steps: about 45% quicker on a first scan of 200 projects.
- Settings › Integrations offers Space Command for Claude Code 0.3.2.

## 0.173.9 — 2026-12-09

### Fixed

- A squash that couldn't be saved no longer leaves its notice up, and Squash on Today puts its copies and draft back with the rows.
- Snoozed lines with the same heading name in different files, and two sites with the same name on Today's drafts, show as separate rows.
- An Open in Space Command link from Obsidian that arrives while Space Command is starting goes to its task once your folders are read.
- Launching Space Command twice at once, or while it's slow to answer, leaves one copy running.
- The panel no longer hides itself when you show it again during its hide.
- ⌘Q, ⌘W, ⌘Z, ⌘, and the tab shortcuts work with Caps Lock on.
- Opening a project in its editor no longer waits forever on a shell profile that doesn't finish.
- Stopping a Preview, or quitting, stops every process its server started, and servers left running by a crash are stopped at the next launch.
- Publish and Unpublish on a Hexo post with a large asset folder no longer pause the panel, and leave the post alone if a file in it can't be read.
- Reset Panel State keeps when you last reviewed each project.

## 0.173.8 — 2026-12-09

### Fixed

- A watched folder renamed or moved while Space Command was closed is read again at launch, so edits made since show up.
- Changes are read again in full after a batch of them couldn't be, rather than being missed until the next launch.
- A commit in a linked git worktree updates that worktree's project.
- Tasks in a quote or an Obsidian callout can be ticked, and a code block inside one is left alone.
- Numbered checkbox lines in task files, like `1. [ ] Ship`, are tasks.
- A `#` heading lower in a file is read as a section, not the file's title, so its tags don't reach the lines above it.
- A task tag followed by `-` or `/`, as in `#todo-`, still reads as a task.

## 0.173.7 — 2026-12-09

### Fixed

- The row you picked with the arrow keys stays picked when lines are added above it in its file, so Space never completes a different item.
- During a completion's pause, ↓ and Space act on the rows you see.
- When several lines match and you pick one, nothing is written if that line has changed since.
- Focus on a section, and a new task under a heading, find the right one when the file has two headings with the same name.
- ⌘Z in Settings takes back only Settings' own changes, and beeps rather than undoing a tick from the panel.
- Fixed quitting on ⌘5, on two quick presses of ⌘Z, and on showing dates with a calendar other than the Gregorian one.

## 0.173.6 — 2026-12-09

### Fixed

- Unpublish on a post with TOML front matter and a table, such as `[params]`, now makes it a draft. A table's own `draft` no longer shows the post as one.
- Publish, Unpublish and Mark Reviewed keep a comment after the value, and no longer remove indented lines under a TOML key.
- New Round and logging failed tests to `BUGS.md` keep each line's own line ending.
- Adding a folder to ignore after a commented-out entry in `.spacecommand.toml` keeps the file valid.
- Clipboard's Clean Up for Notion leaves links, inline code and words that only start like a tag alone.

## 0.173.5 — 2026-12-09

### Fixed

- A watched folder that's renamed, ejected or can't be read keeps its tasks, and when each was finished, until it's back, rather than being read as empty. It's tried again when it returns, and so is a folder inside it that can't be read.

## 0.173.4 — 2026-12-09

### Fixed

- Completing a task in a post no longer deletes an HTML comment on the same line that isn't the task.
- A write that fails part way, on a full disk say, puts the file back as it was. If it can't, Space Command asks what to do, as after a crash.
- Make It a Folder Post and Save to Post write the new post before removing the old one. A change cut off part way now asks what to do with each file, rather than staying half done.

## 0.173.3 — 2026-12-09

### Fixed

- Ticking a failed test whose line also has a `#todo` tag no longer quits Space Command.
- Squash Phase isn't offered while a task, idea or TODO line nested under a done item is still open, so it can't be deleted with its parent.
- Squash Phase keeps every earlier squashed line's note, and a note with brackets in it whole.

## 0.173.2 — 2026-12-09

### Fixed

- Space Command now asks whether to check for updates automatically. Earlier builds turned the checks off before you were asked, so they'll ask you once now. Change your answer any time in Settings › General › Updates.

## 0.173.1 — 2026-12-09

### Fixed

- Preview starts a Hugo site whose address has a space or other unusual characters in its path, and a site's preview config with such a name.
- A Hexo blog's Preview is served to this Mac only, not to other devices on your network.
- On the Clipboard tab, a copy a password manager marks private is never listed, even when it replaced a copy that was waiting for your click.
- Copy for Claude keeps its folder in `/tmp` private to you, and won't write into one that isn't.

## 0.172.6 — 2026-12-08

### Fixed

- Squash Phase keeps a phase's earlier squashed line's note, such as where the full list is, rather than dropping it.

## 0.172.5 — 2026-12-08

### Changed

- Every filter bar now runs in one order: All, then the kinds, then the states, then what's set aside, with a hairline between each group. On Today, Drafts moves next to All; on Tasks, Snoozed moves to the end, after Plan, Tests and Bugs.

## 0.172.2 — 2026-12-08

### Changed

- Beta builds now ask before they first check for updates, as other builds do, rather than turning automatic checks on for you. Change your answer any time in Settings › General › Updates.

## 0.172.1 — 2026-12-08

### Fixed

- Settings › General ends with Updates again: Check for updates automatically, and Check Now. They had gone with Settings › Licence in 0.172.0.

## 0.172.0 — 2026-12-08

### Removed

- Space Command is free, with no limits. It follows every project without a key, so the demo, its Demo chip and card, and Settings › Licence are gone. Beta builds no longer run out or show a banner about ending; they still update themselves from the beta channel.

## 0.171.6 — 2026-12-08

### Changed

- Today's Stale no longer shows a count beside its icon, so it matches the other choices on the filter bar.

## 0.171.5 — 2026-12-07

### Fixed

- Your newest clipboard copy now clears out after the delay like the rest, so a lone copy no longer stays on the Clipboard tab. It's still on the clipboard to paste. The newest copy from a Claude Code session, such as a list of questions, still stays.

## 0.171.4 — 2026-12-07

### Changed

- A snoozed row's moon button now sits where its checkbox would be, rather than after its date. Clicking it unsnoozes the row, and the checkbox fades in as it goes. Space and Complete in the right-click menu still complete a snoozed task.

## 0.171.3 — 2026-12-07

### Fixed

- Snoozed with nothing snoozed said "Reading your folders…" and hid the focus card. It now keeps the card and says "Nothing snoozed."
- The filter bar's ⓧ goes back to All when a choice is on, and hides the bar only from All. Search's ⓧ with nothing typed goes back to All too.

## 0.171.2 — 2026-12-07

### Fixed

- Today's Draft in progress line stays until the next day again, rather than leaving with clipboard copies after 5 minutes.

## 0.171.1 — 2026-12-07

### Changed

- Clipboard copies clear out after 5 minutes by default, rather than the next day, so the list no longer fills with copies you didn't keep. A choice you saved in Settings › Clipboard › Squash clipboard copies is kept.
- Questions copied for a project, and images and files filed under a project, now always stay on the Clipboard tab, however old and however many copies come after them.

## 0.171.0 — 2026-12-07

### Added

- Snooze until a day. S now snoozes until tomorrow, written as `#snooze/2026-12-08` at the end of the line, and the task comes back that morning with the date left in place. A bare `#snooze` still snoozes until you take it off.
- The row's Snooze and the right-click Snooze menu offer Tomorrow, In a Week, In a Month, Pick a Date… and No Date, each with its day. Stale's Snooze All offers the same.
- Settings › Tasks › Snooze › Snooze for sets what S writes: 1 Day, 2 Days, 1 Week, 1 Month or No Date. It starts at 1 Day.
- A Snoozed choice on the Tasks and Today filter bars:
  - **Tasks**: every snoozed task and idea, Waking (soonest first, with its day) then No date (oldest first, with its age).
  - **Today**: what wakes this week, and snoozes with no date that have sat past Stale after. Each block's title opens Tasks › Snoozed.
  - **Unsnoozing**: a snoozed row's moon button unsnoozes it, as S does, with Undo.
- Today › New starts with Unsnoozed today: what came back from a snooze this morning.

### Changed

- Stale no longer lists Snoozed long, and its count leaves those tasks out. They're on Today › Snoozed, Squash Stale and all.
- A snooze date that has passed shows as a plain grey tag rather than a dashed one.

## 0.170.5 — 2026-11-25

### Changed

- The focus card stays at the top everywhere, so what you're working on is always in sight. It no longer folds into the header when you're on the focus's own project or post, and the star after the title is gone.
- A project's page, and Tasks with a project picked, lead with your current focus, wherever it is, rather than a focus of that project's own.
- While a project is the focus, the focus card's box ticks its open tasks, replacing the box line that sat under the project's card. Remove Focus stays at the foot of its page.

## 0.170.4 — 2026-11-25

### Changed

- A click on a project's name in Today or All tasks opens that project's page on Today, as a click on its focus card does, rather than its Tasks view. Go to Project in the name's right-click menu does the same.
- Tasks with a project picked leads with the same count as the project's page: "N open in M files" with its bar. While the project is the focus, the box that ticks every open task is there too.

### Fixed

- A `TESTING.md` that's a guide, with commands and notes under its headings but no checkboxes or test numbers, no longer counts each heading as a test to run.

## 0.170.3 — 2026-11-25

### Changed

- A click on a project's focus card opens the project's page on Today, rather than a separate focus view. While the project is the focus, its page has the box that ticks every open task, with the count beside it, lists all its tasks by phase as Tasks does, and ends with Remove Focus.

### Fixed

- A focused project's count of open tasks matches its page. Tests in a `TESTING.md` were counted as open tasks, and its box would have ticked them.

## 0.170.2 — 2026-11-25

### Fixed

- A bugs file's section on a project's card and in Tasks is named after the file (`BUGS.md` or `ISSUES.md`) rather than "Open", the way `TESTING.md`'s is. Bugs grouped under their own headings keep those names.

## 0.170.1 — 2026-11-24

### Changed

- Project info on a project's card, and Site info on a site's card in Posts, start open, so a card shows its details on the first click. Fold either by hand and it stays folded until you quit.

## 0.170.0 — 2026-11-23

### Added

- Without a key, a card under the focus card on Today, Projects, Tasks and Posts names the one project the demo follows, with Choose Another… and the way to get a key. ✕ hides it until tomorrow.
- A small Demo chip after the title, on every tab. Press it to bring the card back; on Clipboard, it opens Today with the card.
- When the project the demo follows isn't there any more, the card and chip turn Amber and say which project it follows for now, until you choose.

### Fixed

- The demo keeps following the project you chose when its folder is removed and added again in Settings › Folders.

## 0.169.6 — 2026-11-23

### Fixed

- In the demo, a folder's page in Settings › Folders lists every project inside it, not only the one the demo follows. Renaming checks every project's name, and a folder's card names its own project and site.

## 0.169.5 — 2026-11-19

### Changed

- Grey text, such as hints, a project's status and done rows, is darker and easier to read, in light and dark.
- With Increase Contrast on in System Settings › Accessibility, grey text is darker still and section headings match task text.

## 0.169.4 — 2026-11-19

### Fixed

- With Reduce Motion on, nothing slides when search or the filter bar opens, a squash notice appears, a copy is removed on Clipboard, or a ticked row moves to its new place: the list changes at once and what appears fades in.

## 0.169.1 — 2026-11-18

### Changed

- In the demo, Settings › Sites lists every site, as Settings › Folders lists every folder.
- The "Not followed in the demo" card from a Reveal link goes when you change project on the Tasks tab.
- Get a Beta Key… opens space-command.ca/beta/.

## 0.169.0 — 2026-11-18

### Added

- The demo, once licensing is on: without a key, Space Command follows one project, your most active, plus every folder's loose items. Today's board names the rest under "N more projects", each with Follow Instead to follow it in place of the first. A Reveal link into one of them offers the same.

### Changed

- A beta build without a key is the demo, rather than read-only, and its Settings › Licence offers Get a Beta Key….
- Any key works in a beta build, not only a beta key.
- A beta key runs a year from the day it was issued, then Space Command goes back to the demo, with nothing deleted. Settings › Licence shows the key's last day and the build's.
- Beta builds run 90 days rather than 30, and warn a week before they end.

### Removed

- The "This beta needs a beta key" banner.

## 0.168.6 — 2026-11-18

### Changed

- On its second launch, Space Command asks whether to check for updates automatically, rather than leaving automatic checks off until you turn them on in Settings › Licence and Updates. Betas still check on their own.

## 0.168.5 — 2026-11-17

### Changed

- Each group in Settings has a fine outline round it, as the panel's cards do.

## 0.168.4 — 2026-11-17

### Fixed

- The lines between rows in Settings are faint again, rather than dark and heavy, in dark and light.

## 0.168.3 — 2026-11-14

### Fixed

- In a copied list of questions, an option written as "(A) do this (recommended) (B) do that" now shows A as recommended, not B.

## 0.168.2 — 2026-11-13

### Changed

- Settings takes the panel's colours, in dark and light: the same warm background, its groups on cards like the panel's, and the panel's text colours. Its switches, menus and fields are the Mac's own, as before.

## 0.168.1 — 2026-11-13

### Changed

- Preview on a post always opens its page in front, even when When Preview starts is Don't open it. The setting covers only ▶ on a site.

## 0.168.0 — 2026-11-13

### Added

- Settings › Sites › Preview has a choice, When Preview starts: Open the site in the background (the default), Open the site in front, or Don't open it. In the background, your browser loads the site without coming forward, so the panel keeps the screen. If you had turned off the old checkbox, it reads Don't open it.

### Changed

- A post's Preview still brings its page to the front, as you asked to see it, unless When Preview starts is Don't open it.

### Fixed

- In Site info, while Preview starts, its row sits on a line of its own, rather than running into Live's.

## 0.167.1 — 2026-11-13

### Changed

- A site's card on Posts opens with "Site info", as a project's card does with "Project info". The ⚙ at its right opens the site's settings, in place of Site settings… at the card's foot.
- In Site info, the folder's path shows it in Finder and the config's path opens it, with no separate Show in Finder link. Content shows only when the site keeps its posts somewhere other than usual.
- Live and Preview show just the address, each with a dot, and a click opens it. Preview fits on one line, with Show Log as an icon at its right. Hover the address for the command and when it started.
- In a post's details and the focus's details, the File path shows the file in Finder, with no separate Show in Finder link.

## 0.167.0 — 2026-11-13

### Added

- Right-click Preview's ▶ or ⏹ for Start or Stop Preview, Open Site, Show Server Details, and Show Log. Show Server Details opens the site's card on Posts from anywhere it shows, and ‹ takes you back.

### Changed

- Preview's button shows what it does next. ▶ starts the server. While it starts, it's ⏹ in Sage, fading quickly, and a click cancels. Once it's running, ⏹ fades slowly, and a click stops it. If it couldn't start, ▶ turns Terracotta, and a click tries again.
- A running server's details are in the site's card on Posts, as a Preview row after Live. It shows the address as a link, the command, when it started, and Show Log. If it isn't running, it says "Not running" with the command. If it couldn't start, it shows the cause, each error, and Copy, Add as Task, and Show Log.
- The first time Preview can't start, Posts opens the site's card by itself.

### Removed

- The drop that opened from a running Preview's ▶. Its details are in the site's card.

## 0.166.9 — 2026-11-13

### Fixed

- When you tick the last open task in a file that's your focus, the focus card moves straight to your next focus, or back to "What is your focus today?" if you have none. It no longer offers what's next. A focused test file that ends with failed tests still offers to focus them.

## 0.166.8 — 2026-11-13

### Changed

- A watched folder that's a site names its tool on its card in Settings › Folders, like "Jekyll site" or "Astro site", even when it's also a git repo.

## 0.166.7 — 2026-11-13

### Changed

- A folder's page in Settings › Folders no longer lists the folder itself under Projects. When the folder is a project, its card says what kind, like "Hugo site · .spacecommand.toml", and Rename… on the card renames it.

## 0.166.6 — 2026-11-13

### Changed

- A current integration in Settings › Integrations has Learn More… for its page.
- Copy Install Steps for Space Command for Claude Code works however your browser downloaded it: it unzips the zip in Downloads, or moves the folder Safari already unzipped, and says so when it can't find either.

## 0.166.5 — 2026-11-13

### Changed

- Settings says things in fewer words. Each pane's card says what you can do there, and row notes say only what their labels can't. Quiet, Squash clipboard copies, and Unindent's Starts at keep their full notes behind an ⓘ.
- Settings › Integrations shows each integration as a dot and a word: On, Update available, or Not installed. Hover the dot for which vaults or editors. Its button follows: Get… or Download… when it's not installed, Update… when there's a newer one, and a link to its page when it's current.
- Copy Install Steps for Space Command for Claude Code now starts by unzipping the download into your home folder, so there's nothing to do by hand first.
- A watched folder in Settings › Folders shows "Needs a look" only when something does, with what's wrong when you hover it. A site in Settings › Sites shows just its kind.
- Tasks › Well-known files and Your formats no longer count files. Your formats still names the files a format matches.

## 0.166.3 — 2026-11-13

### Changed

- Every group in Settings has a line under its heading saying what it's for. Clipboard › Chips' note on what Off does now sits under the chips.

## 0.166.2 — 2026-11-13

### Changed

- A watched folder's name now shows everywhere, not only in Settings. Tasks and ideas in the folder but outside any project are grouped under that name in the panel.

## 0.166.1 — 2026-11-13

### Fixed

- Settings › Advanced › Hidden lists a put-away test-folders card as "Ignore test folders?", as the card reads, and Undo after it says Undo Ignore Test Folders.

## 0.166.0 — 2026-11-13

### Added

- A watched folder has a name: its folder's name, until you click Rename… on its card in Settings › Folders. A folder that's itself a project shares that project's name, so renaming either renames both.

### Changed

- Settings › Folders lists each folder by its name, with its path under it. A folder's page is titled Folder, and its card shows the name, the path, and what the folder is.
- Settings › Folders no longer shows counts. A folder's second line says only what needs saying, like a folder that isn't available or files not downloaded.
- Ignored is now Ignored paths, since it holds patterns too. Leave Out is now Ignore everywhere, and Leave Out All is Ignore All.
- A submodule is offered once. One that's a project says "submodule" on its row in Projects, and its eye ignores it. One that isn't is offered under Ignored paths.

### Fixed

- A vault's folder page no longer says "1 project" over a list of two.

## 0.165.3 — 2026-11-12

### Fixed

- Picking Ideas, Tasks or a file in the filter bar on Tasks no longer changes what Today shows. Each tab keeps its own filter, and Today's bar shows what's actually filtering Today.

## 0.165.2 — 2026-11-12

### Changed

- Ticking a task looks the same everywhere, by its box, Space or Complete: the box fills at once, the words strike through a beat later, and the row holds a moment before it moves or leaves. That now includes the P0 card, a focus's detail, a post's tasks and Let Go on an idea.
- The P0 card's rows are ordinary task rows. They highlight on hover, take the arrow keys and Space, and open their actions on a click. Where each one lives shows only once it's opened.

## 0.165.1 — 2026-11-12

### Changed

- Settings › Folders lists your watched folders as Settings › Sites lists sites. Click a folder to open its own page: its projects, then what it ignores, then Stop Watching…. ‹ takes you back to the list.
- Stopping watching a folder now asks first. It's at the foot of the folder's page, and on its row's right-click menu, rather than − under the list.

## 0.165.0 — 2026-11-12

### Added

- Settings has ‹ and › before each pane's title, as System Settings does. They go back to the pane or page you saw last, and forward again, across the sidebar too. ⌘[ and ⌘] do the same.
- Each Settings pane starts with a card that says what it's for, with Learn more…, which opens its help page.

### Changed

- Every group in Settings has a heading, and a line under it that explains the group where it needs one. The notes that sat under groups moved up to be that line.
- Settings › Sites is grouped as Posts, Preview, Sites inside projects and Site settings. A site's own page has New posts and Preview groups, and the "‹ Sites" link above its name is gone: ‹ takes you back.
- Never treat these as sites is folded under Treat sites inside a project as projects, as "Never treat as sites" with its count. Click it to see and change the list. Searching for it opens it.

## 0.164.0 — 2026-11-12

### Added

- Once a preview is up, the site opens in your browser by itself. Started from a post's detail, the post's page opens. You can turn this off in Settings › Sites: Open the site in your browser when Preview starts.
- If a change you make breaks the site's build while the preview is running, an Amber dot shows on ▶. The preview keeps showing the last build that worked. The dot clears once a later change builds.

### Changed

- A site's preview is one ▶, wherever it shows: Posts' site headers, the site groups on Today and All tasks, a project's card and the focus card. ▶ turns Sage and pulses while the server starts and runs, and turns Terracotta if it couldn't start. The header no longer grows a port and ■ while it runs.
- Click ▶ while it runs for its details: a link to the preview server, ▸ for its address and command, and Settings…, Show Log and Stop.
- If a preview can't start, ▶'s details name the cause, with Copy, Add as Task, Show Log and Try Again, and ▸ opens the full error. They open by themselves the first time. The error line under the site's header, and its Details popover, are gone.

## 0.163.5 — 2026-11-10

### Fixed

- A project's focus detail lists its tasks as the project's Tasks view does. The plan shows by phase, with the current phase open and the others folded with their bars, and other files' sections follow. It used to list every open task in one flat run under each file's name.

## 0.163.4 — 2026-11-08

### Changed

- A site's ▶ now shows on its group in Today and All tasks whether it's running or not, so a site's tasks can start its preview. It's there for a site with no posts yet, and for one you've hidden on Posts.
- A project with one site inside it, such as a `docs/` site, carries that site's ▶ on its group. A project with several sites inside it has none.
- With a site's project picked, ▶ sits on its project card's folded line, and the card's Preview row is gone. A preview error shows under that line.

## 0.163.3 — 2026-11-07

### Changed

- Settings › Sites no longer has a Preview command shared by every site. Each site's own Preview field is now the only place to set it; a Hugo site's blank field runs Hugo's own server, as other kinds run theirs. If you had changed the shared command, it's copied into each Hugo site that didn't have its own, so nothing you set is lost.
- The list of sites in Settings › Sites is headed Site settings.
- Preview Settings…, on a Preview error, opens that site's own page in Settings.

## 0.163.2 — 2026-11-07

### Changed

- Settings › Sites is shorter: after the settings every site shares, each site is one row, with its kind and what it sets for itself under its name ("Hugo · own Preview"). Click a row for that site's own page, and ‹ Sites to go back.
- Site settings… on a site's details in Posts opens that site's page.
- Settings search finds sites by name, and opens the site's page.

## 0.163.1 — 2026-11-07

### Fixed

- While the panel isn't the active window, its close and zoom buttons were near-black on the header in dark mode, and all but vanished. They're now grey dots that read on the header in both modes, and hovering shows them in colour, as before.

## 0.163.0 — 2026-11-07

### Changed

- Settings › Sites › Treat sites inside a project as projects now covers every kind of site: a Jekyll, Hexo, Eleventy or Astro site inside a project, or a folder you made a blog, is a project of its own in the picker, as a Hugo site already was. The welcome's switch reads the same.
- Never treat these as sites now keeps test and demo sites of every kind inside their project, not only Hugo's.

## 0.162.1 — 2026-11-07

### Changed

- Going inside the focus, the title and its star flash green, fade out, and then the star alone fades back and stays, so the title keeps its usual colour. With Reduce Motion on, the star is simply there.

## 0.162.0 — 2026-11-07

### Added

- When you're inside the focus, its card folds into the header: the title turns the focus's green, with a green star after it. Inside means the focus's own detail, a post's detail when the post is the focus or on a focused site, or a focused project picked on Today or Tasks. Leave for anything else and the card comes back.

### Changed

- A click on a post opens its detail straight away, and ‹ comes back. The row no longer expands first. Focus, Edit, Preview and Publish or View on site are in the detail's foot and the row's right-click menu, and a double-click still opens the post in its editor.

### Removed

- Clicking the tab that's already open no longer steps through its choices, or brings back a hidden filter bar. Use the filter bar and the title's picker, and ⌘F for search.

## 0.161.2 — 2026-11-07

### Fixed

- While Space Command catches up at launch, a project with nothing on a tab no longer says "No posts in …", "Nothing to do here." and the like before it knows. On Posts, that line also showed through the project's card. It now waits until the catch-up is done, then sits below the card.

### Changed

- An open image on Clipboard is as tall as its shape needs, up to about a third of the panel, with no blank band above or below it.

## 0.161.1 — 2026-11-07

### Changed

- A Jekyll post in a category folder keeps it: Unpublish moves `food/_posts/` to `food/_drafts/`, and Publish moves it back. Drafts in a category's `_drafts/` folder are listed too.
- A file on Clipboard shows Copy for Claude and Copy. Reveal in Finder and Copy Path are in its right-click menu.
- Show posts for Hugo sites is now Show posts for sites, in Settings › Sites and the welcome, since it covers every kind of site.
- When two folders with the same name are offered as blogs, each card says where it is ("notes in astro-two"). An Astro collection's card says it's one of the site's collections.

### Fixed

- New post on an Eleventy or Astro site named the new file without its folders. It now shows the whole path, such as `src/content/blog/pantry-list.md`.

## 0.161.0 — 2026-11-07

### Added

- Astro sites are found by their config and listed on Posts. A content collection of Markdown or MDX posts is the blog, and when there are several, each is offered as a blog. Dates come from `pubDate` (written "Jul 08 2022" too), then `date`. Live reads the site's `dist/`, and View on site uses its `site:`.
- Publish on Astro sets `draft: false`, and Unpublish sets `draft: true`. A collection whose posts have no `draft:` has no drafts, so Unpublish says the next build publishes the post anyway.
- New post on Astro writes into the collection's folder, with every field its newest post has, so a strict schema still finds each one. Where the collection has no drafts, the row says the post goes live on the next build.
- ▶ Preview runs `npx astro dev` on a port of its own, which Settings › Sites can change.
- MDX files are read like Markdown, so their tasks and tags show too.

## 0.160.0 — 2026-11-07

### Added

- Eleventy sites are found by their config and listed on Posts. The blog is the folder its data file tags `posts`, or else the one folder of dated posts. When there are several, each is offered as a blog, and one you make a blog is the site's. Drafts are `draft: true` or `permalink: false`, Live reads the site's `_site/`, and View on site uses the address in `_data/metadata.json`.
- Publish on Eleventy takes the draft off, removing `permalink: false` too, and fills in the date when there's none. Unpublish marks it `draft: true`, and New post goes beside the newest post.
- ▶ Preview runs `npx @11ty/eleventy --serve` on a port of its own, which Settings › Sites can change.

### Changed

- A slow Jekyll, Hexo, or Eleventy preview's log names its own server, not Hugo.

## 0.159.0 — 2026-11-07

### Added

- Copy for Claude on Clipboard's image and file tiles. It copies the file (or writes the image as Half Size and JPEG make it) to `/tmp/space-command/` under a plain name, then puts that path on the clipboard, one a line for several files. A Claude Code session can read it there, though it can't read your Desktop, Documents, or Downloads. Nothing is written in your own folders, and the copies are cleared after a day. It's in the direct download only.

## 0.158.0 — 2026-11-07

### Added

- Jekyll and Hexo sites are found by their own files and listed on Posts, with their drafts, posts, dates, and Live, as a Hugo site's are. A site inside a project waits for Show Posts. Nothing of the site's own runs to read it.
- Publish moves a Jekyll or Hexo draft from `_drafts/` into `_posts/`, as their own publish commands do: Jekyll's gets today's date in its name, and Hexo's is named as the site's config says, with its asset folder going too. Unpublish moves it back, and one ⌘Z undoes either.
- New post on a Jekyll or Hexo site writes the draft into `_drafts/`, from Hexo's draft scaffold when the site has one.
- ▶ Preview runs a Jekyll or Hexo site's own server (`bundle exec jekyll serve --drafts --future`, or `npx hexo server --draft`), each on a port of its own. Settings › Sites can change the command, and a tool that isn't found says how to install it.
- Save to Post puts a Jekyll site's images in `assets/images/<post>/`, and a Hexo site's in each post's own folder when it keeps them there, unless the site's posts show otherwise.

## 0.157.1 — 2026-11-07

### Fixed

- A focus's detail now has the focus card's full right-click menu, Copy and Go to Project included, rather than only Remove Focus.

## 0.157.0 — 2026-11-07

### Added

- Screenshots and images you copy get a tile on Clipboard. Open one for Half Size (on for a Retina screenshot) and JPEG, which change only what's written, then Save to Post…, Open (in Preview) and Copy.
- Save to Post… saves the image into a draft and copies the Markdown that shows it, ready to paste as your next copy. The image goes where the site's own posts keep theirs, and the card names the file before anything is written. ⌘Z takes it back.
- On a site of page bundles, saving to a single-file post offers Folder post first: `on-notebooks.md` becomes `on-notebooks/index.md`, with the image beside it, and one ⌘Z puts both back.
- Files copied in Finder are kept as their paths, with Reveal in Finder, Copy Path and Copy. An image file gets a thumbnail and Save to Post too. A file that's moved since says so.
- Settings › Clipboard › Keep images, on by default. Images are kept on this Mac only, while their copies are listed. One over 20 MB isn't kept, and its tile says so.
- Settings › Sites › Images: where Save to Post puts a site's images, when it isn't what its posts show.

## 0.156.5 — 2026-11-06

### Changed

- The title's project picker opens on Today rather than Recent: up to five of the projects All today lists, in the same order, the focus card's project first. The project you're on isn't repeated there. Settings › Tasks › Today shapes both.

## 0.156.4 — 2026-11-06

### Changed

- The title's project picker marks the scope that's on with a ✓ where its dot would be, on the left, and no longer names each project's kind. Every row keeps its activity bars at the right edge.

## 0.156.3 — 2026-11-06

### Fixed

- In the title's project picker, every project's activity bars end at the same right edge, under the ✓ beside All, and every row shows all eight slots, a new project's included.

## 0.156.2 — 2026-11-06

### Fixed

- At launch the panel no longer asks you to add a folder while it reads the ones you've granted. It shows your lists from last time at once, a little dimmed, under "Catching up · 4 folders", and brightens when they're current. Nothing can be ticked or changed until then. On a first launch, or after Rebuild Index, it says "Reading 4 folders…" and then which folder it's on.

## 0.156.1 — 2026-11-05

### Fixed

- A blog you hid inside a project is offered back as a blog inside that project on Posts, not as a Hugo site.

## 0.156.0 — 2026-11-05

### Added

- Plain Markdown blogs on Posts. A folder whose Markdown files are mostly dated, by a `date:` or a name like `2026-11-05-stew.md`, is offered as "news looks like a blog". Treat as Blog lists it as a site, its posts newest first, and Stop Treating as Blog on its right-click menu or in Settings › Sites takes it back. You can also right-click a note and treat its folder as a blog.
- A blog's drafts are posts with `draft: true`, `published: false` or `#draft`. Publish takes the draft flag off and fills in today's date if the post has none, and Unpublish makes it a draft again. Nothing is built or deployed, and ⌘Z undoes either.
- New post on a blog makes one file beside the newest post, named from its title (and by today's date, when the blog names its posts that way), with the fields its posts use.

### Changed

- Settings › Hugo Sites is now Settings › Sites, and each site's settings start with its system: Hugo or Markdown blog.

## 0.155.5 — 2026-11-05

### Changed

- Search is smoother while you type. The first letter shows its results at once; after that, the list waits until you pause, for a moment too short to notice, so a quick run of letters redraws once rather than for every letter. What search found is marked more quickly too.

## 0.155.4 — 2026-11-05

### Changed

- Search shows each letter's results sooner in folders with a few thousand tasks.

## 0.155.3 — 2026-11-05

### Changed

- Search finds its results in the background, so the panel stays responsive while you type in a very large folder. Until the new results are ready, the last ones stay on screen.

## 0.155.2 — 2026-11-05

### Changed

- Search keeps up better with very large folders. With 100,000 tasks and ideas, each letter you type takes about half as long to show its results as before.

## 0.155.1 — 2026-11-05

### Changed

- Settings › Appearance › Dates has one picker, Format, in place of Format and Relative dates. Each date format comes two ways: relative within 30 days (such as "Sep 4th, 2026 · relative within 30 days", the default) or always written out. If you'd picked another span, it's now 30 days.

## 0.155.0 — 2026-11-05

### Removed

- Settings › General › Show the filter bar by default. The filter bar now reopens as you left it: hidden with its ⓧ, it stays hidden after a restart until ⌘F brings it back.
- Settings › Appearance › Window buttons. The red and green buttons are always at the panel's top left: red hides the panel, green floats or docks it, and ⌥-green makes a floating panel full height. About is in the ⋮ menu.
- Settings › Appearance › Show fewer animations. The panel follows the system's Reduce motion setting, in System Settings › Accessibility › Display.
- Settings › Advanced › Docs may be out of date. A doc is flagged once it's more than 30 days of activity behind its project, the setting's old default.
- Settings › Clipboard › Markdown's style checkboxes. The Markdown chip's menu always lists Standard, Bold headings, Stars and Plain links.

### Changed

- Draft in progress and Latest copy moved from Settings › Tasks › Today to Settings › General › Projects, beside Quiet, which hides both.
- Treat Hugo sites inside a project as projects, in Settings › Hugo Sites, is now on by default, so a repo's docs site is a project of its own. If you turned it off, it stays off.

## 0.154.4 — 2026-11-05

### Fixed

- The panel no longer freezes while a file opens in your editor. Opening a task in VS Code used to hang the panel until VS Code showed the file, for 15 seconds or more while VS Code was updating.

## 0.154.3 — 2026-11-05

### Fixed

- The coloured stripe along the panel's top edge now takes a click or a drag, rather than letting it through to the window behind, so you can resize the panel from there.

## 0.154.2 — 2026-11-05

### Changed

- Links in tasks, ideas and the focus card now look and behave as they do in an opened copy: Sage, with an underline only when you hover over them. On a done or dimmed line they keep that line's colour and a faint underline, and hover underlines them more strongly.

## 0.154.1 — 2026-11-05

### Changed

- Let go of a floating panel with its bottom edge below the screen and it now shortens to fit, its top staying where you dropped it, rather than sliding back up. It stops at its minimum height, moving up if it has to.

### Fixed

- You can resize the panel from just under the coloured stripe at its top. The stripe itself still doesn't catch a drag.

## 0.154.0 — 2026-11-05

### Added

- Settings › Integrations has a row for Space Command for Claude Code: it says whether the plugin is installed, downloads it, and copies the Terminal commands that install or update it.

## 0.153.5 — 2026-11-05

### Changed

- Links in an opened copy's preview underline when you hover over them, and the pointer becomes a hand. A click on a link opens it, and a click anywhere else in the preview still switches between the result and the original.

### Fixed

- The filter bar's blank space and the last few points of a list now drag the panel too.

## 0.153.4 — 2026-11-04

### Changed

- All projects is now a row in the title's picker, under All today, on every tab; from another tab it opens Today. It's gone from Today's filter bar and the Today tab's clicks. On it, a click on the Today tab or ⌥⌘1 goes to All today.

## 0.153.3 — 2026-11-04

### Changed

- Let go of a floating panel with its bottom edge below the screen and it slides back up, so that edge stays in reach. It keeps its size unless it's taller than the screen.

## 0.153.2 — 2026-11-04

### Changed

- Dragging a docked panel's top or bottom edge, or the side against the screen, now floats it at the size you dragged it to. Dragging its inner side edge still only changes its width, and it stays docked.

### Fixed

- The coloured stripe along the panel's top edge now resizes the panel. Before, a drag at the top edge did nothing or went to the window behind.

## 0.153.0 — 2026-11-04

### Added

- Project info lists a renamed project's earlier names, and you can forget one so its tag stops linking there. ⌘Z brings it back.

### Changed

- Rename… opens on the panel's own edit card, under the project's card or in its group, rather than a system dialog. It says as you type what will link and what won't. In Settings › Folders, the project's row becomes the field.
- Settings › Folders' project rows have icons for Rename and Leave Out, so a long folder name has more room.

## 0.152.1 — 2026-11-04

### Changed

- A renamed project keeps every name it has had. Tags and copies with any earlier name still find it, unless another project has that name now.

## 0.152.0 — 2026-11-04

### Added

- Send to Session on a questions copy: your answers go straight to the Claude Code session that asked, which reads them before your next prompt to it. The button says when it's waiting and when the session has them. Needs Space Command for Claude Code 0.3.0.

## 0.151.0 — 2026-11-04

### Added

- Rename a project without renaming its folder: Rename… on its right-click menu or in Settings › Folders, or a name when you add a folder. No file changes. Tags with the old name and the new one both link to it, and older copies stay filed under it.

## 0.150.5 — 2026-11-04

### Fixed

- The panel drags from any empty space again: its margins, the gaps between its parts, and the space between and below rows in a list. It had only been dragging from the gap in the header.

## 0.150.3 — 2026-11-03

### Changed

- The tour starts with a task to open its file, so you can see it's plain text.
- The tour only has a Hugo section when Show posts for Hugo sites is on.

## 0.150.2 — 2026-11-03

### Fixed

- The tour is now `Tour.md`, so its idea line shows as an idea and its struck-through line counts as done. A tour you already added keeps working as it is.
- The tour finishes once its last task is ticked or snoozed. A snoozed task used to hold it open, with nothing left to tick.
- The Tour done card shows on Tasks only, on All tasks or the tour's project, and not during a search.
- A project card's done and new counts no longer include tagged headings.

## 0.150.1 — 2026-11-03

### Changed

- A project card's line now counts every open flag, not only new ones, so a closed card reads "Active yesterday · 1 flag".

## 0.150.0 — 2026-11-03

### Added

- With a project picked, its card leads every tab under the focus: one line with its health dot, how active it is and its activity bars, with a new flag or other news in Amber. Click it for the health rows, Preview and Project info. It stays open as you switch tabs.
- With All picked, each project's line on Today, Tasks and Posts shows its status and activity bars.
- Today's filter bar has a Projects choice while All is picked, listing every project busiest first. Click one to pick it and see its Today.
- The project picker shows each project's activity bars.

### Changed

- Projects is no longer a tab. The tabs are Today, Tasks, Posts and Clipboard, on ⌘1 to ⌘4, and the title's picker chooses the project on all of them. If you were on Projects, the panel opens on Today.
- Today with a project picked now shows what a project's page did: its next tasks, draft in progress and latest copy, each with a link to the full list.
- A project's test folders card is now on Tasks.

### Removed

- The Active, Needs a look and Quiet choices. Quiet Mode still folds quiet projects.

## 0.149.0 — 2026-11-03

### Added

- A project's page on Projects now shows what's next: up to five of its tasks, which you can tick, its draft in progress and its latest copy. Each ends in a link to the full list on its tab, with the project still picked. Anything with nothing to show stays off the page, so a quiet project's page stays short.

## 0.148.0 — 2026-11-03

### Added

- When Hugo says it removed something, Preview's Details names what went, in which version, and the version you have. If it's a front matter field, Details also lists the pages that use it, since Hugo doesn't say. Click a page to open it at that line, and Copy takes the whole list. Space Command never changes the site or Hugo.

## 0.147.2 — 2026-11-03

### Fixed

- A focus's detail showed nothing when ▶ failed. It now shows the same line and Details as the site's card.

## 0.147.1 — 2026-11-03

### Fixed

- A post's detail showed nothing when ▶ failed. It now shows the same line and Details as the site's card.
- Starting several previews at once could give them the same port, and all but one failed. Each now gets its own.

## 0.147.0 — 2026-11-03

### Added

- When Preview or a new post can't run Hugo, Details opens every error with its place, the original text, and Copy, which takes a report with the site, command, Hugo version and errors. Add as Task turns the error into a task in the site's project.
- If a theme's folder is empty, Preview says so first, and names the command that fetches it when it's a git submodule. It never runs the command.

### Fixed

- A long Preview error cut off its cause and Show Log. The site's card now keeps it to one line naming the cause.
- A Hugo site with a broken config offered Preview Settings, as if the Preview command were wrong. It now offers Posts Help.
- A login shell too slow to answer read as Hugo not being installed. Preview now says the shell took too long.

## 0.146.2 — 2026-11-03

### Fixed

- Preview's log now explains why a preview didn't start: how the search for Hugo went, what the server printed, and how it ended, with a time on each step. It keeps earlier starts rather than replacing them, and Show Log is there when Hugo can't be found too.

## 0.146.1 — 2026-10-30

### Fixed

- Q&A split a wrapped line of text above copied questions into two paragraphs. A line that carries on the one above it, indented deeper, now joins it.

## 0.146.0 — 2026-10-30

### Added

- Space Command keeps a week's list of the edits it makes for you (ticked boxes, new tasks, squashes and undos), on your Mac and never in your folders. Space Command for Claude Code reads it when a session starts, so Claude knows those changes are yours.

## 0.145.2 — 2026-10-30

### Fixed

- The filter bars named their choices differently on each tab. On every tab now, each choice is an icon and only the one that's on is named, All included; the rest are named when you hover them.

## 0.145.1 — 2026-10-30

### Fixed

- An open copy's Copy, Copy Answers, Save as Reference, Add as Item, and Open were small targets, and a click just beside one folded the copy. Each now takes a click anywhere around its word, and a near miss leaves the copy open.

## 0.145.0 — 2026-10-30

### Added

- Squash a finished phase: once every task in a plan phase is done, its count reads Squash…. It shows the one line it would write, for you to edit, then puts it in place of the done lines, keeping the heading and its text. Undo or ⌘Z puts them back.
- A finished phase that's folded away has Squash Phase… on its right-click menu, while it has more than one done line.

### Changed

- Adding a task, a new post, Add as Item, Save as Reference, and New Round open the same card: what it does, where it goes (click it to choose), the text, a line on what's written, then Cancel and the button that does it. The text wraps as it grows. Return, ⌘Return, and Esc work as before.

### Fixed

- A file you're editing sank to the bottom of its project and Today. For an hour after it changes, its tasks now lead, below your focus, the plan, and `#p0`, and hold still while the pointer is over the list.

## 0.144.5 — 2026-10-29

### Fixed

- The ‹ beside the title shows where it goes back to when you hover it.

### Changed

- More controls say what they do when you hover them, with their key where they have one: a task's box, the title's project picker, and choices like Focus Now, Restore Original, and the welcome's steps.

## 0.144.4 — 2026-10-29

### Changed

- On Posts, the filter bar names the choice that's on (Docs, Drafts, Live or Published) beside its icon, as the other tabs do.

## 0.144.3 — 2026-10-29

### Fixed

- The welcome could open at launch although your folders were all there. It now only opens when no folder is added.
- The welcome has a close button on every step, and closes with Esc or ⌘W. What you've already chosen in it is kept.

## 0.144.2 — 2026-10-29

### Changed

- Today's P0 card and the menu bar mark's dot leave out test lines tagged `#p0`, as Focus the `#p0s` does.

## 0.144.1 — 2026-10-29

### Changed

- Focusing the `#p0s` ends when you lower or snooze the last of them, not only when you tick it, and offers what's next.
- The `#p0s` focus leaves out test lines tagged `#p0`.
- The menu bar mark's menu reads "Focus the `#p0s`".

## 0.144.0 — 2026-10-29

### Added

- Each site can have its own Preview command, in Settings › Hugo Sites. Blank runs the command for every site.
- When a site has a preview-only config, like `tools/hugo.preview.toml`, its first ▶ asks whether to preview with it. Use It sets the site's command to layer it on the site's own config.

### Fixed

- Preview no longer writes drafts into a site's `public/` folder. It renders in memory.
- A previewed page's links now go to the address Preview opens.

## 0.143.0 — 2026-10-29

### Added

- "What is your focus today?" picks anything that can be the focus. Click Select your `#focus`, then click a task, a section's heading, a phase, a project's name or, on Posts, a draft.

### Changed

- Preview always starts Space Command's own server, even when one is already running for the site.

## 0.142.3 — 2026-10-29

### Changed

- On Posts, the filter bar's All reads "All" beside its icon, as on the other tabs.

## 0.142.2 — 2026-10-29

### Fixed

- A post's detail follows its title when you change the title in the file, rather than closing.
- Preview uses a `hugo server` that's already running for the site, marked "outside", instead of starting a second one. ■ leaves that server running.
- Preview picks a port nothing else is using, so a leftover server for another site can't answer for this one.

## 0.142.1 — 2026-10-29

### Changed

- The panel's title joins a project's name and what you're looking at with " · ", in the same way everywhere: "not-a-chef · Focus", "w42 · Post", "space-command · Ideas", "All tasks · Ideas". What follows the name is lighter, and a long name is cut before it, so it always shows.

## 0.142.0 — 2026-10-29

### Added

- **Focus the `#p0s`.** Right-click Today's P0 card and pick Focus, and every open `#p0` becomes the focus, as one: "3 `#p0` tasks" on the focus card, with the next of them under it. It's on the menu bar's right-click menu too, while its dot shows.
  - It keeps up: a new `#p0` joins, and one lowered or snoozed leaves.
  - Tick them one by one, in their projects or in the focus's detail, which lists them by project. Once the last is ticked, the card offers what's next.
  - Nothing is written to your files. Remove Focus, on the card or either menu, lets it go.

## 0.141.0 — 2026-10-29

### Added

- A copy to sort that isn't filed under a project offers File Under…, so Plan and Later have a plan to go to.
- A `#triage` tag on a file's title, or on a line of its own, makes the whole file a list to sort, its bullets and boxes alike.

### Changed

- In a plan whose phases aren't numbered, Plan adds a section named for the list ("## Beta requests"), not "Phase 1 · Beta requests".
- The squash notice counts sorted lines in their own words: "Squashed 2 done tasks and 3 sorted lines".
- On the Clipboard tab, ⌘Z takes back the newest thing you did first, a sorting choice before an older removed copy.

## 0.140.0 — 2026-10-29

### Added

- **Triage lists.** A list of things to sort, each into your plan, into Future, or away, with Plan · Later · Drop on every item. A choice writes as you pick it, and ⌘Z takes it back.
  - **From a session's copy:** a copy that starts `␣⌘ Triage` shows on the Clipboard tab as its list's title and "3 to sort". Plan starts a phase named for the list after your plan's last one in the project's PLAN.md; Later goes under Future; Drop writes nothing. A session's recommendation is outlined, never picked for you. Copy Summary copies your choices.
  - **From a file:** a `#triage` heading makes its lines items to sort on the Tasks tab. A sorted line is copied into the plan, and keeps "→ Phase 25", "→ Future" or a strike-through as its record.
  - **Sorted items** fold to one line saying where they went; click to change your mind. Squash Done clears them, as it does finished tasks.
- **A focus's detail.** Click the focus card to open it, headed "<project> Focus": the focus in full, its project, file, tasks and since when, then its tasks, and Remove Focus. Click the header's title, or ‹, to go back.

### Changed

- The focus card is simpler: its box on the left, its title, and a line or two of the text: a section's own words, or a project's next task. The rest is in its detail.
- A section's, a file's or a project's focus has a box of its own, drawn as two boxes stacked. It ticks every open task and ends the focus, in one ⌘Z, asking first when there's more than one. A post's box is Publish.

## 0.139.1 — 2026-10-28

### Fixed

- A site's Preview could open a different site when another Hugo server, one Space Command didn't start, was using port 1313 too. Preview now opens the address its own server is listening on.

## 0.139.0 — 2026-10-28

### Added

- Today's Draft in progress line now clears on the same delay as old copies (Settings › General › Squash › Squash clipboard copies, The next day unless you've changed it), counted from your last edit. That setting's note says so. Editing the draft again brings the line back.
- Squash in Today also clears the Draft in progress line, and its notice counts it: "Squashed 3 done tasks, 4 old copies, and a draft". Undo or ⌘Z brings the line back. Squash in Today is available when the draft line is all there is to squash.
- Only the line goes. The draft stays on Posts and in Today's Drafts, and its file isn't touched.

## 0.138.3 — 2026-10-28

### Changed

- On Posts, an open post's row no longer shows its file's path. The post's detail still does.
- With the filter bar hidden, clicking the open tab again to step from All to the next choice shows the bar, so you can see where you are. If you hide it again there, it stays hidden as you keep stepping, until you come back round to All and step on from it.
- Settings › Integrations offers Space Command for VS Code 0.10.0.

## 0.138.2 — 2026-10-28

### Fixed

- A running Hugo preview no longer keeps Space Command busy. Its pulsing dot cost about 20% of a core for each preview on screen, and now costs next to nothing.
- Quitting Space Command from outside the app, as a restart or an update does, now stops its Hugo previews too, rather than leaving them running.

## 0.138.1 — 2026-10-28

### Changed

- Settings › Integrations offers Space Command for VS Code 0.4.1, so an editor with an older version says an update is available.

## 0.138.0 — 2026-10-28

### Added

- Settings › Integrations lists Space Command for VS Code, under Space Command for Obsidian. It says which editors have it (VS Code, Cursor, or VSCodium), or "Not installed", and when one has an older version than the one on offer. Get Extension… opens its page on space-command.ca. In the Mac App Store version, the row shows without saying where it's installed.

## 0.137.0 — 2026-10-28

### Added

- Settings › Integrations, after Open In, lists what Space Command works with. For now that's Space Command for Obsidian: whether it's on in your vaults, and Get Plugin…. It moved here from Advanced.
- Request an Integration…, at the foot of Integrations, starts an email to support@space-command.ca in your mail app, with the app's version filled in. Nothing is sent until you send it.

## 0.136.3 — 2026-10-28

### Changed

- Settings › General is shorter. It keeps Launch at login, the Panel settings, Quiet, Suggest folders that look like projects, and Stale after. The rest moved, nothing removed:
  - Squash done tasks is in Settings › Tasks, under Today.
  - Squash clipboard copies is in Settings › Clipboard, under Copies.
  - Docs may be out of date is in Settings › Advanced, beside Honour .gitignore.
  - Updates is on the last pane, now called Licence and Updates.
  - Settings search finds each one in its new place.

## 0.136.2 — 2026-10-28

### Changed

- Quiet Mode is now called Quiet, in the menus, Settings, and the welcome. Its note in Settings › General lists everything it does: it folds projects with no activity past Stale after into Quiet on All projects, and hides the `#p0` dot, Today's draft and copy lines, and the Clipboard's question dots.

## 0.136.1 — 2026-10-28

### Changed

- Settings reads more plainly, pane by pane:
  - General: "Squash done items" is now "Squash done tasks", and notes name "Stale after" rather than "the stale threshold".
  - Appearance: Relative dates' last choice is "Never", rather than "Always absolute".
  - Open In: "Project overrides" is now "Projects with their own editor".
  - Clipboard: "Save references to" is now "Save copies to", and hotkeys are called keyboard shortcuts, as in the rest of macOS.
  - Advanced: "Rebuild index" is now "Read every folder again", with Read Again, and "Reset panel state" is now "Reset the panel".
  - Several notes are shorter, with one idea each.
  - Settings search still finds each setting by its old name.
- Posts marks a doc that may be out of date with "may be out of date", the words its health check uses, rather than "behind".

## 0.136.0 — 2026-10-28

### Added

- Today's filter bar has choices after search: All (Today as it is), Top, Drafts, New, and Stale. Click Today's tab again to step through them.
  - Top lists every `#p0` and `#p1`, however old. Any older than two days says how old.
  - Drafts lists every open draft, on your sites and in your notes and docs, the one edited last first. A live draft keeps its half-filled ring. Click one to open it.
  - New lists the tasks and ideas added or changed since the start of the day, newest first, each with the time. Finished ones stay, struck through, until they clear.
  - Stale counts, beside its icon, everything it lists. It reaches past Today's two days, to what's been there longer than Settings › General › Projects › Stale after (30 days at first), by when the line last changed.
    - Stale tasks, oldest first, their age in Amber. Snooze All snoozes them all at once, with one Undo. Squash Stale hides them from Today and Stale until their line changes, with nothing written, and its notice has Undo.
    - Snoozed long: snoozed tasks unchanged that long, with Squash Stale.
    - Gone cold: drafts with no edit that long.
    - Failed tests, with Focus.
    - Finished: done tasks and old copies still showing, with Squash.
  - The focus card still leads every choice.

## 0.135.0 — 2026-10-28

### Added

- Focus the failed tests. When a focus on a section or a file of tests ends with some failed, the "what's next" card offers "Focus the 3 Failed Tests", next to the usual choice. Take it, and the card shows "3 failed tests", their numbers, and Next: the first one not yet passed.
  - It's kept by Space Command, with nothing written to your file, so it lasts through New Round.
  - It ends once each of those tests has passed. A test that fails again, or hasn't been run yet in the new round, keeps it going.
  - With Tests picked in Tasks' filter bar, a test file with failures offers "Focus the 3 failed tests" under its first section.
- When a section or file you made the focus ends because you ticked or ran its last task, the card now offers what's next, as it does when you tick the focus itself.

## 0.134.0 — 2026-10-28

### Changed

- Today's ⋮ menu has Squash in Today (Squash in the project's name, with a project picked) in place of Squash Done. It squashes everything old that Today shows: your finished tasks, and your old clipboard copies. As on Clipboard, your newest copy, an open copy, and a copy with questions still to answer stay, and what you copied last still pastes. Drafts are never squashed.
  - One notice counts both ("Squashed 3 done tasks and 4 old copies"). Its Undo, or ⌘Z, brings both back.
  - Tasks' Squash Done and Clipboard's Squash Clipboard Copies are unchanged.

## 0.133.1 — 2026-10-28

### Changed

- With All picked, Posts' title reads "All posts".
- Today's "Draft in progress" counts a draft note in a vault or in a folder you made a project, not only a site's draft. The draft changed most recently still wins. Click a note there to open it in your editor; a post's draft still opens on Posts.

## 0.133.0 — 2026-10-28

### Added

- Posts lists every project's writing, not only a Hugo site's posts. A vault, or a folder you made a project, lists its notes; a repo lists its README.md and the Markdown files in its docs/ folder.
  - A note is a draft when its front matter has `working_on:` or `draft: true`, or `#draft` is on its title heading or a line of tags. Drafts come first.
  - Pick a project to see all of its notes or docs, under the year each last changed. In All, each shows its drafts and its three most recent, with More; a quiet project shows there only with a draft, or in a search.
  - Click a note or doc to open it in your editor. Right-click it for Open, Open With, Show in Finder, and Copy.
  - A doc that Projects flags as out of date says "behind" beside it.
  - A Hugo site inside the project you picked shows on Posts with it.
- Posts' filter bar has Docs, between All and Drafts: the notes and docs that aren't drafts. Drafts now include a vault's drafts. The bar shows icons only; hover for their names.

### Changed

- The project picker leaves out a folder's heading when the folder is itself a project: its row leads the group, with the projects inside it indented under it. An indented project reads its path inside its parent ("themes/fugu"); search still shows its full name.
- An expanded post's buttons match its detail's: Focus · Edit · Preview · Publish for a draft, Edit · Preview · View on site for a published post. Post Info's ⓘ is gone from the row; the post's detail shows its front matter.
- A post's right-click menus say Edit, not Open. "View on Site" reads "View on site".
- Settings › General › Squash copies is now Squash clipboard copies, and the Clipboard tab's ⋮ item is Squash Clipboard Copies.

## 0.132.0 — 2026-10-28

### Added

- Settings › General › Panel › Show the filter bar by default (on to start) sets whether the panel opens with the filter bar shown. Hiding or showing the bar with ⌘F or its ⓧ lasts until you quit, and no longer changes how the panel starts.

## 0.131.2 — 2026-10-28

### Changed

- On Posts, a post's Open button reads Edit, under an expanded post and at the foot of its detail: Focus · Edit · Preview · Publish. Right-click menus still say Open, beside Open With and Show in Finder.

## 0.131.1 — 2026-10-27

### Fixed

- Undo on Clipboard's squash notice brings the copies back after the panel has been hidden and shown again, while the notice is still up.

## 0.131.0 — 2026-10-27

### Added

- Settings › General › Panel › Reopen where you left it (off by default) brings the panel back at launch as you left it: shown or hidden, docked or floating, and where it was. Settings › Advanced › Reset panel state forgets where it was.

## 0.130.1 — 2026-10-27

### Changed

- ⌘Z undoes in order, a squash among the rest: a task you ticked after a squash comes back before the squash does. The notice's Undo still brings back its own squash at once. Undoing a squash with ⌘Z takes it off the notice.

## 0.130.0 — 2026-10-27

### Added

- A squash leaves a notice above the list for a minute: "Squashed 3 done tasks" on Today and Tasks, or "Squashed 4 old copies" on Clipboard, with Undo and ✕. A small ring empties as the minute runs.
  - It shows for every squash: finished rows and old copies rolling off on their own, Squash Done, and Squash Copies.
  - Undo, or ⌘Z while it shows, brings the rows back.
  - Another squash within the minute adds to the count and starts the minute again. Hovering holds it.
  - A squash while the panel is hidden waits: the minute starts when you open the panel.

## 0.129.0 — 2026-10-27

### Added

- Today is a home: under the focus card, the draft you changed last and your latest copy, each one line with its age. A click opens the draft on Posts, or the copy on Clipboard. Then your next tasks, as before.
- Settings › Tasks has a Today group, with Draft in progress and Latest copy. Latest copy moved there from Settings › Clipboard.

### Changed

- With a project picked, Today narrows to it: its focus, its `#p0s`, its draft and copies, and its tasks.

## 0.128.1 — 2026-10-27

### Changed

- On Posts, a site's live drafts have their own heading, "Live drafts", above "Drafts". Each heading shows only when it has posts, as the filter bar keeps them apart.

## 0.128.0 — 2026-10-27

### Added

- Projects' filter bar, with All picked: All, Active, Needs a look, and Quiet. Active and Quiet split at your stale threshold. Needs a look lists projects with a health flag, such as docs behind the code or uncommitted work. Clicking the Projects tab again steps through them.

### Changed

- With All picked, the title says what All is on the tab: All today, All projects, All tasks, All sites, or All copies. The picker's first line reads the same.
- On Today, and on a project's own page in Projects, the filter bar is a search field, open with its prompt. Type to search, and press Esc to clear. Its ⓧ hides the bar.
- Copies for a Hugo site that isn't a project are filed under the project it sits inside, including a ␣⌘ Copy line that names the site.

## 0.127.0 — 2026-10-27

### Added

- Today and Projects are tabs now, first in the row: Today, Projects, Tasks, Posts, and Clipboard, on ⌘1 to ⌘5.
  - Today lists your focus, `#p0` and `#p1`, and what's new, as it did on Tasks.
  - Projects shows every project's momentum. Pick one to see its page: its health, its plan, and what's new.
- The title picks a project, and the pick holds on every tab. Click it to find a project by typing, or choose one from Recent or from its folder. All is ⌥⌘1. Quiet projects fold into a Quiet line at the foot of their folder.
  - Today narrows to the picked project's tasks.
  - A tab with nothing for the project says so, such as "No posts in starter-timer."

### Changed

- Clicking the tab you're on steps through its filter bar's choices, then back to All.
- Tasks with a project picked shows its tasks under its focus card. Its health moved to the project's page on Projects.

### Removed

- ⌥⌘2. ⌥⌘1 picks All.

## 0.126.0 — 2026-10-27

### Added

- Copy in the right-click menu of everything you can focus: tasks and ideas, the focus card and the "what's next" offer, section, file and phase headings, projects, and posts.
  - A task or idea copies its text as the row shows it, without the box or tags.
  - A heading or project copies its title, then its open items as a Markdown list.
  - A post copies its title and its link: the live address once it's published, or its file while it's a draft.
  - Each copy is filed under its project or site on the Clipboard tab.

## 0.125.1 — 2026-10-27

### Fixed

- A long focus, opened, no longer runs off the bottom of its card. The card stops at about half the panel's height, and its text scrolls inside it, fading at the foot while there's more. Its border, box, and source line always show. The "what's next" offer does the same.

## 0.125.0 — 2026-10-27

### Added

- Settings › Hugo Sites has a group for each of your sites, with its New posts, Recent, and Draft note. New posts' summary names only the sections that differ, such as "Single files, except recipes/ (folders)".

### Changed

- In a site's own view on Posts, its details fold out under its name, as a post's do: one line with where it's published, its drafts, and the years its posts span. Open, it lists the folder, config, content folder, and live site, then Site settings…, which opens the site's group in Settings.

### Removed

- Site Info's ⓘ on a site's card. Its details are in the fold-out, and its settings are in Settings › Hugo Sites.

## 0.124.3 — 2026-10-27

### Changed

- Posts' marks in the list now match the filter bar's: a ring for a draft, the ring half filled for a live draft, and a dot once published, each a little larger than before.

## 0.124.2 — 2026-10-27

### Fixed

- Posts' smaller marks in the filter bar no longer look faded: they keep the same line weight and colour as the other icons.

## 0.124.1 — 2026-10-27

### Changed

- On Posts, the filter bar draws Drafts' ring, Live's half-filled ring and Published's dot a little smaller, so they sit evenly beside the other icons.

## 0.124.0 — 2026-10-27

### Added

- Posts has a Live choice in the filter bar, for drafts already built into the site's `public/` folder, marked with the half-filled ring. Drafts now lists only drafts that aren't built yet, so All, Drafts, Live and Published never overlap.
- The filter bar can be hidden. Press ⌘F to show it, again to search, and a third time to hide it. Its small ⓧ hides it too. Esc steps back one level, from search to the bar, then from the bar to hidden. It stays as you left it, and the title still names the filter while it's hidden.

### Changed

- The bar under the header is now called the filter bar.

## 0.123.1 — 2026-10-27

### Changed

- The title's menu no longer has a Show submenu on Tasks and Posts, since the bar under the header holds the same choices. The menu lists the tab's places, then your projects or sites.

## 0.123.0 — 2026-10-27

### Added

- A bar under the header on every tab holds search and what the tab shows. Click the magnifier, or press ⌘F, to search. The field opens over the choices, and Esc or its clear button closes it.
- Tasks shows All, Tasks and Ideas, then Plan, Tests and Bugs as icons. Posts shows All, Drafts and Published.
- The Clipboard tab has choices too: All, Q&A (copies with questions), Links (links and file paths), and Saved. Search works on Clipboard, matching the copies' text.

### Changed

- Clicking the open tab now steps through its places, and the title says where you are. On Tasks: Today, All tasks, All projects, then the project you were in. On Posts: All sites, then each site. On Clipboard: All copies, then each project. Choosing what a tab shows moved to the bar.
- Saved references are now the Clipboard tab's Saved choice, rather than a card above the copies.

## 0.122.2 — 2026-10-27

### Changed

- Clicking the open Tasks tab now steps through All, Tasks, Ideas and then All projects. The next click takes you back to where you were, showing All, or to Today if you opened All projects from the menu. From Plan, Tests or Bugs, the first click still goes back to All.

## 0.122.1 — 2026-10-27

### Added

- The panel's text now grows with the system's text size, as Settings' does. Its fields and chips grow with it.

## 0.122.0 — 2026-10-27

### Added

- The activity bars on All projects and on a project's health card now follow the project's age: a bar a day for a project under 3 weeks old, a bar a week under 4 months, and a bar a fortnight after that. A young project's bars start part way along, from the day it began. On a daily span, today's bar is a brighter green.
- The health card names the span under its bars: "8 days", "8 weeks" or "16 weeks". Hovering over the bars says the same, as in "Activity, last 8 days".

### Changed

- A light week now shows beside a busy one, rather than as a sliver. Quiet weeks are a faint stub that stays visible on the health card. Each project on All projects has bars on its own scale; Busiest first still ranks by the last four weeks.

## 0.121.3 — 2026-10-27

### Changed

- When a change can't be saved, the message names the file, as in "Couldn't save TODO.md. Nothing was changed.", with Open TODO.md beside it and the system's reason under it.
- When a change can't be made because Space Command lost access to its folder, the message offers Open Settings…, which opens Settings › Folders. A folder on a drive that isn't connected comes back by itself when it is, so it gets no button.

## 0.121.2 — 2026-10-26

### Fixed

- Questions copied from the terminal stay whole when a line wraps just after a question mark. The sentence after it, such as "I recommend A." or "(Yes or no.)", no longer shows as a heading under the answer. A short label like "Still open:" still does.
- With Finder's desktop turned off, or while Finder restarts, the panel no longer steps aside for a zoomed window as if it were full screen.

## 0.121.1 — 2026-10-26

### Changed

- When a heading's project tag brings a section into another project, that project's Tasks list shows the section under its own heading and the repo it's in, as "Footer · w42", rather than under Tagged `#tag`. A line tagged on its own still lists under Tagged `#tag`.

## 0.121.0 — 2026-10-26

### Added

- Save as Reference in All copies saves to `REFERENCE.md` at the top of a granted folder, for example `~/projects/REFERENCE.md`. With one folder, it goes there. With several, the first save asks which, and remembers it. Settings › Clipboard › All copies save to, beside Save references to, shows where it goes and changes it. As always, you're asked before the file is made.
- All copies shows that file's Saved card, as a project does. Click an item to copy it.
- Agent maps have Save as Reference. Saving a newer map replaces the old one in the file, in its place, so it keeps only the latest.

### Removed

- The ★ Save on agent maps. A map you'd saved shows again as a copy, once, to save as a reference.

## 0.120.0 — 2026-10-26

### Added

- A project tag on a `##` or deeper heading now covers its section, as one on the file's `#` title covers the file. The section's tasks and ideas, its subsections' included, list under that project too: under Tagged in its scope, and in its group on Today, All tasks and All projects. They stay in their own project as well. Plain bullets stay plain.

## 0.119.1 — 2026-10-26

### Fixed

- Q&A offers A and B for options written "as A, the grouped list, or B, the boxes and arrows", as it does for other lettered options. It had offered the options' own words instead, and missed the recommended one.

## 0.119.0 — 2026-10-26

### Added

- Agent maps on the Clipboard tab. Run `/agent-map` in any Claude Code session and it copies who each running session is, what it works on, and who it hands work to. The copy lands in All copies as "15 sessions in 9 places", marked Agents. Open it to see each place with its sessions under it: a coloured dot, the session's name and role, what it works on, and the sessions it sends work to. Copy writes the text as it came.
- Save on an agent map keeps it past quitting, with a ★. A newer agent map replaces the saved one, so you always have the latest. Squash Copies and the squash delay leave a saved map alone; its trash forgets it.

## 0.118.2 — 2026-10-26

### Fixed

- Questions copied from the terminal keep their wrapped lines. When a long question wrapped flush with its number, Q&A kept only its first line and showed each line after it as a heading under the answer. A line straight after a question now joins it when the question breaks off mid-sentence; a blank line, or a new sentence after a "?", still starts a heading.

## 0.118.1 — 2026-10-26

### Fixed

- A bugs file whose open bugs are grouped under `###` headings, each holding checkboxes, now reads as a list: each checkbox is a bug, and the `###` is its group. It had read each heading as one bug, so ticking it moved the whole group, its open checkboxes with it, to the end of the Fixed section.

## 0.118.0 — 2026-10-26

### Added

- Peek ahead on the focus card: ‹ and › either side of "1 of 4" step through the focus queue, or press ⌥← and ⌥→. A card you're peeking at goes quiet, with a dashed edge, and its task is tinted in the list. Its box still ticks it off, and Focus Now makes it the focus. ‹ back to the start, Esc, leaving the view or closing the panel returns to the front. Nothing is written to your files.
- Skip, first in the focus card's right-click menu and beside Focus Now while peeking: the task goes to the back of the queue until tomorrow, keeping its `#focus`. Tasks you skip come round again in the order you skipped them, and a skipped task's card says "Skipped today". Reset Panel State clears skips.

## 0.117.1 — 2026-10-26

### Changed

- A live draft's mark now follows the site's `public/` folder as it changes: build the site and its drafts' marks update on their own, without folding and opening the row.

## 0.117.0 — 2026-10-26

### Added

- Live drafts. A draft whose page is built in the site's `public/` folder, ready to deploy, now has its own mark on Posts: the draft's ring with an Oak half dot in its lower half. It stays under Drafts. Click it, and its date line starts with "live"; its detail says "Live draft". A local build you haven't deployed yet counts as live too.

## 0.116.1 — 2026-10-26

### Changed

- `#todo`, `#idea` or `#principle` at the end of a file's `#` title now covers the whole file, as a line of only that tag does: its checkbox lines and lines starting "TODO" are items, and plain bullets under the title no longer are. The title itself isn't an item. A `##` or deeper heading's tag still covers only its section.
- On a Q&A copy, the pencil of a question with a note no longer draws as a dark disc. It's the same pencil, in the text colour on a light fill, as heavy as the Yes and No beside it.

## 0.116.0 — 2026-10-26

### Added

- A project tag on a file's `#` title, or on a line of only tags, puts every task in the file under that project.
- `#p0`–`#p4` and `#snooze` on a heading cover every task in its section, and on the title or a line of only tags, every task in the file. A task's own tag still wins.
- A line of only `#todo`, `#idea` or `#principle` makes each checkbox line in the file, and each line starting "TODO", a task or an idea. Plain bullets and prose stay as they are. Ticking a TODO line with no box strikes it through.
- In a project's view, a section or file snoozed as a whole says so under the list, for example "Someday is snoozed · 2 tasks". Click it to open the file.

## 0.115.0 — 2026-10-26

### Added

- Focus Project, at the top of a project's right-click menu on Today and All tasks, and on its name in its own view. The focus card shows the project, how many open tasks it has and in how many files, and Next: its focused task if it has one, otherwise its most urgent. The project leads Today until you pick Remove Focus. Nothing is written to its files.
- Focus Phase, on a phase's right-click menu in a plan. It adds `#focus` to the phase's heading in PLAN.md, the phase opens beside the current one with a `#focus` chip, and ticking its last task takes the tag off again.

### Changed

- Focus File, and a post's Focus, no longer write a `#focus` line into the file: Space Command remembers the focus itself. A `#focus` you type in a file still counts, and Remove Focus still takes it out. A focus set this way stays through Settings › Advanced › Reset.

## 0.114.3 — 2026-10-26

### Changed

- Moving up through Tasks with the arrow keys keeps the selected row clear of the fade under the focus card, with two lines above it in view.

## 0.114.2 — 2026-10-26

### Fixed

- Add Task's file chip ("TODO.md ▾") opens a menu from the chip, with the file in use checked, rather than a list that pushed the tasks under it down and could run off the panel. A post's "Top ▾" chip does the same.

## 0.114.1 — 2026-10-26

### Changed

- A long list on Tasks, such as a search matching hundreds of tasks, shows its first few hundred lines and adds the rest as you scroll near the end, so each keystroke in search shows its results in about half the time. The arrow keys still reach every row.

## 0.114.0 — 2026-10-26

### Added

- Copies are squashed as finished tasks are: each leaves the Clipboard tab once Squash copies' delay has passed since it was copied. The next day is the default; after 5 or 15 minutes are the others. Your newest copy, an opened one, and questions you haven't answered yet stay.

### Changed

- Clear Clipboard History in the ⋮ is now Squash Copies. It still empties the list in view, ⌘Z brings it back while the panel is open, and what you last copied still pastes.
- Squash done items has moved to Settings › General, into a Squash group beside Squash copies.

## 0.113.7 — 2026-10-25

### Changed

- With Dock to screen edges on, the panel docks only when you drop it close to the screen's edge, so dropping it near the edge no longer docks it by surprise.

## 0.113.6 — 2026-10-25

### Fixed

- Search on Tasks keeps up as you type: with hundreds of matches, each keystroke and each deletion now shows its results in about a tenth of a second, where it used to take two. A long list of tasks scrolls more lightly too, since only the rows on screen are drawn.

## 0.113.5 — 2026-10-25

### Fixed

- Tasks builds its lists several times faster with many projects, so search and every scope keep up better as you type. Drawing a long list of results is still slow; that's next.

## 0.113.4 — 2026-10-25

### Fixed

- While searching, a row whose match falls past its first two lines no longer draws two versions of its text on top of each other.

## 0.113.3 — 2026-10-25

### Fixed

- Questions copied from a terminal now offer Q&A on the Clipboard tab, even when the terminal copies styled text along with the plain text.

## 0.113.2 — 2026-10-25

### Fixed

- Settings no longer blinks at its top-left as it opens. Search takes the keyboard when you click it or press ⌘F.

## 0.113.1 — 2026-10-25

### Fixed

- A draft's "N of M done" now counts a task you tick inside an HTML comment as done. Ticking takes it out of the post, so before, it dropped out of both numbers.

## 0.113.0 — 2026-10-25

### Added

- A section or a whole file can be the focus. Right-click a section's heading for Focus Section or Focus File. If the project already has a focus, choose Focus Now or Focus Next, as for a task.
  - **Card:** the section's or file's name, "project · file · N open tasks", and "Next:", its first open task, which opens at its line.
  - **Ending:** ticking its last open task also takes its `#focus` out, and one ⌘Z undoes both. In a test file, it ends once every test in it has run.
  - **Removing:** a focused heading's menu has Remove Focus, or Remove Focus from File.

### Changed

- A `#focus` heading you type yourself shows on the focus card as its whole section, rather than one of its tasks at a time.
- A file's focus card names the file after its project.

## 0.112.7 — 2026-10-24

### Changed

- The panel's stripe is a little thicker, so its rounded corners don't cut it so thin.

## 0.112.6 — 2026-10-24

### Changed

- Ticking a task kept in an HTML comment in a post takes it out of the post, rather than marking it `#todone`. A one-line comment goes whole. In a longer comment only the task's line goes, and the comment goes too once nothing is left in it. ⌘Z puts it back. Tasks anywhere else are marked done as before.

## 0.112.5 — 2026-10-24

### Changed

- The panel wears a thin version of About's coloured stripe along its top, docked or floating.

### Fixed

- A docked panel no longer has a line along its top under the menu bar, and its inner corners, away from the screen's edge, stay rounded.

## 0.112.4 — 2026-10-24

### Changed

- A task kept in an HTML comment, such as `<!-- #todo find the photo -->` in a post, shows without the comment's `<!--` and `-->`, so it reads like any other task.

## 0.112.3 — 2026-10-24

### Changed

- Settings is dressed as About is: the coloured stripe runs across its top in place of the title bar, and drags the window. A small close button sits in the sidebar's corner, above Search; minimize and zoom are gone. ⌘W still closes it.

## 0.112.2 — 2026-10-24

### Fixed

- The panel opened by clicking the menu bar icon takes the keyboard straight away, as it does from its shortcut, so you no longer have to click in it first.

## 0.112.1 — 2026-10-24

### Fixed

- Search on Tasks keeps up as you type, even with lots of projects. The first letters used to lag behind your typing.

## 0.112.0 — 2026-10-24

### Added

- Settings › General › Panel › Dock to screen edges, on by default. Turned off, a drop near an edge leaves the panel where you let it go, a docked panel is let go where it is, and Keep panel in front's When docked works as Never.
- With docking off, the green light makes a floating panel full height where it is, and its tooltip says Full Height.

### Fixed

- A docked panel no longer has a border along its top edge, against the menu bar.

## 0.111.1 — 2026-10-24

### Changed

- Project Info is now part of a project's card. The ⓘ is gone, and a folded "Project info" line at the card's end opens Folder, Detected, Project, Whose, Opens in, Changelog, and Tags. Project Info in the project's right-click menu opens it.

## 0.111.0 — 2026-10-24

### Added

- Settings › General › Keep panel in front is now a choice of Never, When docked (the default), or Always. Never lets other windows cover even a docked panel. Your old setting carries over: on becomes Always, off becomes When docked.
- Drag a docked panel's top or bottom edge to change its height. It stays docked and keeps the height across launches. Let an edge go near the screen's edge to make it flush again, or use Reset Panel State for full height.

### Changed

- A docked panel now sits flush against its side of the screen, the menu bar, and the Dock, with square corners against the screen. A floating panel keeps its inset and rounded corners.

## 0.110.1 — 2026-10-23

### Fixed

- Squash Done on Today needed a second press to clear every finished row. It now squashes every finished row in its reach, including those held back, and ⌘Z brings them all back.
- After a squash, a freed slot on Today goes to an open row, never to one already finished.
- Settings search finds the timed squash by more words, such as squash, auto, and clean up.

### Changed

- Settings › Tasks › Clear finished items is now Squash done items, matching the Squash Done menu item, with three choices: After 5 minutes (the new default), After 15 minutes, and The next day. A saved choice moves to the nearest one left.

## 0.110.0 — 2026-10-23

### Removed

- Settings › General › Show over full-screen apps. The panel now stays off full-screen apps.

### Changed

- Opening the panel over a full-screen app (the hotkey, the menu bar mark, or Show Panel) shows it there until you move to another Space or hide it.

## 0.109.1 — 2026-10-23

### Changed

- With the panel closed, a copy is filed under a project or site only when it carries a scope; otherwise it goes only to All copies. A scope that matches nothing also goes only to All copies, with "in w42?" on its tile. This replaces 0.108.0's rule.

## 0.109.0 — 2026-10-23

### Added

- A copy can say which project or site it belongs to.
  - **In the text:** a first line like "␣⌘ Questions · commander · 2026-10-23 · in w42" files it under w42. The scope is a name as the Clipboard scope menu shows it, or a folder path (`~/` allowed).
  - **␣⌘ Copy:** only files the copy. Its line is hidden on the tile and left out when you copy it.
  - **From other apps:** an app can put a folder's path on the pasteboard as `ca.space-command.scope`. Space Command's own copies carry it too.
  - **No match:** the copy is filed by the place in view, with "in w42?" on its tile. Nothing is created for it.

## 0.108.0 — 2026-10-23

### Added

- A site on Posts that isn't a project gets its own Clipboard scope, after the projects ("Docs (site)" if a project shares its name).

### Changed

- A copy is filed under the place in view when you copy it: the project on Tasks, the site (or the post's site) on Posts, or Clipboard's own scope. Today, All tasks, All sites, and All copies file it only in All copies.
- With the panel closed, a copy goes to the place last in view.
- Switching tabs carries a site's scope over to Clipboard, as a project's already did.

## 0.107.6 — 2026-10-23

### Changed

- An opening "(" or "[" now sits against the tag chip after it, so "(`#todo` find the link…)" no longer reads loose.

## 0.107.5 — 2026-10-23

### Fixed

- Two tags a space apart, like "#todo `#focus`", drew their chips touching.

### Changed

- An offered task's context line is its file and line ("TODO.md:4"), with the project's name before it only when it's from another project than the one in view. A click still opens the file there.

## 0.107.4 — 2026-10-23

### Fixed

- The focus offer didn't say where it was from, and an offered file read as a lone `#focus` chip. An offered file now reads as its focus card does, and any other item shows "project · file:line", which opens the file there.

## 0.107.3 — 2026-10-23

### Changed

- A click on a post's focus card opens the post's detail on Posts; "Next:" still opens the post at that task's line. The card has no Preview deck when the focus is a post, since the detail has one.

## 0.107.2 — 2026-10-23

### Changed

- On a post's detail, Preview's deck moves up to the right of the card's title line. A long title wraps beside it, never under it.

## 0.107.1 — 2026-10-23

### Changed

- A post's detail has Preview's deck at the right of its card's folded line, where the ⓘ was. The unfolded card's Preview row is gone.
- The rest of a post's front matter (Tags, Categories, Slug, and so on) now shows as rows on the detail's unfolded card, after Words. Post Info stays on the expanded post on Posts.

## 0.107.0 — 2026-10-23

### Added

- Publish on a focused draft always asks first, with Publish As Is, Cancel, and Publish and End Focus. Publish and End Focus publishes the post and takes its `#focus` out, and one ⌘Z undoes both.

### Changed

- A post's focus now ends when it's published or you end it, not when its last task is ticked. A focused draft with no open tasks stays on the focus card, and a published post is never the focus.

## 0.106.2 — 2026-10-23

### Changed

- A post's detail is headed "<site> Post" (such as "w42 Post ▾") rather than its title, which the header cut off. The title stays as the card's first line.

## 0.106.1 — 2026-10-23

### Changed

- A post's detail shows its full title, up to two lines, as its card's first line.
- A tag's chip keeps a small gap from a word or punctuation it touches.

## 0.106.0 — 2026-10-23

### Changed

- Tags stay where they're written: a row shows its line as written, with each tag (`#todo`, `#todone`, `#idea`, and `#focus` included) as a chip in place. Before, `#todo` and `#todone` were hidden and other tags moved to the row's end.
- The focus card, the focus offer, Today's `#p0` rows, "Next:", and Posts' task lists follow the same rule.

## 0.105.0 — 2026-10-23

### Added

- A site's Preview deck now shows on Tasks too, for a site that's a project and shown on Posts. Starting or stopping it in one place shows everywhere.
  - **Focus card:** when the focus is a post, or a task in the site's project.
  - **Today and All tasks:** on the site's group header, while its server is starting or running.
  - **The site's own scope:** as a Preview row on its health card, with any start error under it.

## 0.104.0 — 2026-10-23

### Added

- A post's detail: click an expanded post's "Title →" to open it, and the header's ‹ to go back.
  - **Card:** "Draft · Nov 24th · 3 of 7 done" with a bar, opening to State, Working on, Tasks, Words, Preview, Site, and File.
  - **Tasks:** by section in file order. Each section's → opens the post at its heading, + adds a task, and search filters them.
  - **Menu:** right-click its title for Publish, Focus, Open, Preview, View on Site, Open With, and Show in Finder.

### Fixed

- An expanded post's intro showed draft notes from an HTML comment spanning several lines. The whole comment is skipped now.

## 0.103.1 — 2026-10-23

### Changed

- Publish's open-tasks warning mentions a `#focus` in the post's title: "3 tasks still open in this post, and its title has `#focus`." Publish leaves the title as written.

## 0.103.0 — 2026-10-23

### Added

- A `#focus` in a post's title, as in `title: "Sidebars, revisited #focus"`, makes the post the focus. The title shows without the tag everywhere, and ticking the post's last open task, or Remove Focus, takes the tag out. Other fields, such as tags, don't count.

## 0.102.3 — 2026-10-22

### Fixed

- Add Task's field cut a long task short well before the chip, and a click in that space opened the chip's choices.

### Changed

- New post's row works like Add Task: a title field with the section as a chip at its end, and the draft's file shown under it. Return makes the draft and Esc cancels; Create Draft, Cancel, and the pickers are gone.
- When the draft's file already exists, the field turns Amber and says so.

## 0.102.2 — 2026-10-22

### Fixed

- An expanded post's intro didn't update when you saved the post in another editor, such as Obsidian.

## 0.102.0 — 2026-10-22

### Added

- Tasks in a post: an expanded post lists its tasks in file order under "Tasks · N open".
  - **Ticking and opening:** a task's box ticks it, and its words open the post at that line.
  - **Adding:** + opens Add Task's field, whose chip picks the top of the post or one of its sections.
  - **Drafts:** a folded draft shows "☐ N" for its open tasks, and Publish with tasks open asks first.
  - **Focus:** a draft's buttons are Focus, Open, Preview, and Publish; the right-click menu and F focus it too.
- A whole file can be the focus: a bare `#focus` line at the left margin of its body. The focus card shows the file's title, its open tasks, and "Next:". It ends when the last task is ticked, which also takes the line out.

### Changed

- A tag can start right after "(" or "[", so "(`#todo` find link)" in prose is a task, listed as "find link". Numbers like "(#123)" and wiki links like `[[#Setup]]` still aren't tags.

## 0.101.2 — 2026-10-22

### Changed

- On Posts, a site's year row keeps to one line, with the rest behind a "…". Click it to show them all, and "less" to fold them again.

## 0.101.1 — 2026-10-22

### Changed

- Add Task has more room: a standard rounded field, with where the task goes as a chip at its end. Return adds the task and closes the row (before, it stayed open), ⌘Return adds it and opens a fresh one, and Esc cancels.

### Fixed

- Preview's link opened a 404 for posts dated in the future. The default command is now `hugo server -D -F`, and a Settings › Hugo Sites › Preview command left at the old default moves to it.

## 0.101.0 — 2026-10-22

### Added

- New animations, all following Reduce Motion and Show fewer animations:
  - **New rows:** rows a file change adds to Tasks open into place (a fading Sage tint under Reduce Motion).
  - **Removed rows:** fade out, then the gap closes.
  - **Ideas made tasks:** the Sage ring morphs into a box.
  - **Welcome:** steps crossfade, and each folder shows its project count as its first scan finishes.

## 0.100.7 — 2026-10-22

### Fixed

- With Show over full-screen apps off, switching to a full-screen app still showed the panel for a moment.

## 0.100.6 — 2026-10-22

### Fixed

- With Show over full-screen apps off, the panel still showed over a full-screen app on a display with a notch.

## 0.100.5 — 2026-10-22

### Fixed

- The menu bar's `#p0` dot and the Dock badge counted `#p0` ideas, so they could point at nothing Today showed. They now count only open `#p0` tasks and bugs.

## 0.100.3 — 2026-10-22

### Changed

- In menu bar mode, opening the panel now takes the keyboard from the app you're in, and Space Command's menus show while it's up. Hiding it hands the keyboard back.

### Fixed

- The welcome's first folder pick could take 20 to 45 seconds to show as selected.
- ⌘, did nothing in menu bar mode until Settings had been opened from the menu.

## 0.100.2 — 2026-10-22

### Changed

- The scope menu's Show now sits right after Today, All tasks, and All projects (All sites on Posts), so a long project list can't push it off the screen.
- Find My Key… opens space-command.ca/find-my-key.html.

## 0.100.1 — 2026-10-22

### Changed

- The first scan's tip card has a "More tips" link to the help site's tips page.

## 0.100.0 — 2026-10-22

### Added

- Alpha builds end. A build with no key runs 14 days from its build date, warns three days before, then goes read-only, still showing everything. A key lifts it.
- Settings › Licence without a key says what the build is: Alpha, with its end date and What's New…, or, once licensing is on, Demo, which follows five projects, with Buy… and Find My Key…. About's line says the same.

### Changed

- Lists Space Command writes in `.spacecommand.toml` (ignore, follow) now have one entry a line, so they're easy to read and edit.
- About's Recently added no longer lists developer options.

## 0.99.5 — 2026-10-22

### Changed

- The welcome's text is larger, at Settings' sizes, and scales with the system's text size. The window is wider to match.
- The first-scan tip wraps when it's long, and its card no longer changes height between tips.

## 0.99.4 — 2026-10-22

### Changed

- The welcome's "A folder of projects" card adds the serial comma.

## 0.99.3 — 2026-10-22

### Changed

- The welcome's first step offers two ways in: a folder of projects (like ~/projects), or projects one at a time. Each card opens the folder picker, and dropping folders still works.

## 0.99.2 — 2026-10-22

### Changed

- The welcome's first-scan tip is an Amber card with a lightbulb, built like the focus card.

## 0.99.1 — 2026-10-22

### Changed

- Advanced and Licence sit at the bottom of Settings' sidebar, under a rule. The App Store build has no Licence.

## 0.99.0 — 2026-10-22

### Added

- On a first run, Today fills from the open lines in your most recently changed files, with a line saying so. Before, it showed only your focus, `#p0`, and `#p1`. An empty Today says what it lists.

### Changed

- Settings keeps one size for every pane, which you can resize and it remembers. A long pane scrolls inside it.
- Smaller changes: a folder of projects in Settings › Folders opens with a click anywhere on its row, the sidebar's glyphs are bolder, and the projects list's glyphs say what they are on hover and to VoiceOver.

### Fixed

- The selection in Settings' lists sat flush against its text and glyph. It's now a rounded, inset highlight.

## 0.98.0 — 2026-10-22

### Added

- Settings › Folders groups projects by parent folder: a subfolder holding two or more is one folded row with its count and Leave Out All. Each project shows whether it's a repo, a vault, a Hugo site, or a folder marked as a project.
- Ignores edit in place: double-click one to change it. + under Ignored in offers Choose Folder… or Add Pattern, for a pattern like `*.bak`.

### Changed

- Followed symlinks now show in Watched folders, after the folder holding the link, and − unfollows one. A link not yet followed is offered there, with Follow.

### Removed

- Settings › Folders' Symlinked folders section, now that its links are offered in Watched folders.

## 0.97.0 — 2026-10-22

### Added

- Search in Settings, at the top of its sidebar (⌘F), finds a setting by its name, group, pane, or words it goes by, such as hotkey or ignore. A click on a match opens its pane.

### Changed

- Settings is a sidebar of panes, like System Settings, rather than nine tabs that didn't fit. Each pane has a coloured icon, and Licence sits apart at the bottom (direct download only).
- Settings' text is larger and scales with the system's text size.

## 0.96.0 — 2026-10-22

### Added

- While the first scan runs, the welcome shows how far it's got ("312 folders read · 14 projects so far") and a tip every six seconds about what Space Command does with your files.

### Changed

- The welcome is a bare window, like About: no title bar, moved by its background, and closed with Esc or ⌘W. Space Command's mark leads every step.

## 0.95.4 — 2026-10-22

### Fixed

- Leave Out, and − and + under Ignored in, in Settings › Folders, took 10 seconds or more on a big folder. They now take well under a second, and the change shows at once.
- Leave Out on a project in a folder whose name starts with `!` (like `!!!projects-to-archive`) ignored nothing.

## 0.95.1 — 2026-10-21

### Fixed

- Settings and the welcome sometimes came forward without taking clicks or typing: switches stayed grey when on, and the first click seemed missed. They now respond as soon as they're in front.

## 0.95.0 — 2026-10-21

### Added

- The welcome, on a launch with no folders, in four steps:
  - **Choose the folders you work in.** Drop them or choose them, with a line on how nesting works and a privacy line.
  - **How should it read them?** Show posts for Hugo sites (on), Suggest folders that look like projects (on), and Treat Hugo sites inside a project as projects (off), set before anything is scanned. Scan Folders runs the first scan.
  - **The count.** "Found N projects" and Continue, or, past 40, "That's a lot of projects", with a count per folder, Review in Settings…, Back, and Proceed. It offers the tour, and Space Command for Obsidian when a folder holds a vault.
  - **Keep it a key away.** The panel's hotkey (Use ⌃⌥Space), the menu bar icon, Show in Dock and app switcher, and Open at login (off). Open Space Command hands off to the panel.
- The tour. Add Tour writes a `Space Command Tour` project into your folder, with a section for ▶ Preview and + New post when a Hugo site was found. Once every box is ticked, a "Tour done…" card offers Keep Tour or Remove Tour, which moves it to the Trash (⌘Z brings it back).
- Settings › Folders lists the selected folder's projects, each with Leave Out, which adds it to the folder's ignores, with ⌘Z. The first folder is selected when the tab opens.
- Settings › General › Projects › Suggest folders that look like projects, and Settings › Hugo Sites › Show posts for Hugo sites, both on by default. Off, a site's posts wait until you show it from the Posts tab.

### Changed

- A shortcut on a named key shows its name, as ⌃⌥Space.

## 0.94.3 — 2026-10-21

### Changed

- A beta checks for updates on its own, so you're offered the next beta before this one's last days. Turning "Check for updates automatically" off in Settings › General sticks. A release build keeps its setting as before.

## 0.94.1 — 2026-10-21

### Changed

- In a site's own scope on Posts, Site Info's ⓘ sits left of Preview's controls, so + is always the rightmost control in the header.

## 0.94.0 — 2026-10-21

### Added

- Settings › Licence, the last tab, in the direct build only. Paste a key, a licence link or the whole email; a key that doesn't check out says why. It shows who it's licensed to, with Copy Key and Remove Licence…, and unlocks at once. Keys are checked offline.
- A licence link opens Settings › Licence and asks "Add the licence for …?", with Cancel and Add Licence. It never adds a key on its own.
- About shows who it's licensed to under the version.
- Beta builds run for 30 days. From the 27th a banner under the focus card says "This beta ends Friday. Update to keep going.", with Check for Updates. After that it's read-only: everything shows, but changes are refused.
- A beta needs a beta key. Without one it's read-only, with "This beta needs a beta key." and Add Key…. Settings › Licence shows the beta key's owner, the beta's last day, and Check for Updates.
- A beta is offered beta updates as well as releases. Other builds see only releases.

## 0.93.2 — 2026-10-21

### Fixed

- Opening a vault note in Obsidian at its line, through Space Command for Obsidian, stopped at "Vault not found", or opened the wrong vault with two open. It now opens the right one.

## 0.93.1 — 2026-10-21

### Fixed

- New post failed with "no existing content directory" whenever `hugo` was installed.
- A failed new post now shows hugo's error, then Posts Help (when the site is at fault) or Preview Settings… (when hugo couldn't run), then Show Log, as a failed Preview does.

### Changed

- + sits at the right end of a site card's header, after Preview's ▶ (or ● :1313 ■ while running), so New post stays in one place whether the server runs or not.

## 0.93.0 — 2026-10-21

### Added

- Settings › General › Panel › Show over full-screen apps, on by default: the panel follows you into a full-screen app. Off, it's put away there and comes back on your next desktop as you left it; the hotkey or the mark still shows it.

### Fixed

- A docked panel could be covered by another app's window reaching the screen edge when you switched desktops. A docked panel now always stays in front; Keep panel in front applies only to a floating one.

## 0.92.1 — 2026-10-21

### Fixed

- Q&A read the questions in a terminal copy as headings when the selection started partway through a paragraph.

## 0.92.0 — 2026-10-21

### Added

- New post. + on a site card's header opens a row at the top of Drafts: type a title, pick the section under "Create in", and choose Folder or Single file. Create Draft (or Return) makes it; when the file already exists, its path shows and Create Draft waits.
- With `hugo` installed, the post is made from the site's archetype; without it, the app writes the front-matter in the site's format. Either way it's a draft, it opens in its editor, and ⌘Z removes it.
- Site Info › New posts: Match each section (the default), Folders, or Single files.
- The post's ⓘ, beside Open on an expanded post: its file (click to show it in the Finder) and the front-matter the row doesn't show, such as tags, categories, and slug.

## 0.91.1 — 2026-10-21

### Changed

- A task whose focus comes from its heading shows Snooze where Remove Focus would be, and F snoozes it. Its heading's next task then takes the focus; ⌘Z or Unsnooze brings it back.

## 0.91.0 — 2026-10-21

### Added

- Preview for Hugo sites. ▶ on a site card's header starts the site's server; once it's up, its port shows (`● :1313`), with ■ to stop it. Click the port to open the site; its right-click menu has Show Log. A second site gets the next free port.
- An expanded post has Preview, between Open and Publish or View on Site, and in its right-click menu. It starts the server if need be, then opens the post's local page.
- One server per site. It stops when you quit, hide the site's posts, or remove its folder. A server started outside the app isn't seen.
- `hugo` is found on your shell's path, even when the app starts from the Dock. Without it, the card says Preview needs Hugo, with how to install it.
- When the server fails, ▶ comes back with hugo's last error line, then Preview Settings… or Posts Help, whichever fits, then Show Log, which opens the server's log in Console.
- Settings › Hugo Sites › Preview: the command, `hugo server -D` by default.

### Fixed

- Remove Focus on a task whose focus comes from its heading said only "This item can't be changed that way." It now names the heading: "Its focus comes from its heading, Goals."

## 0.90.0 — 2026-10-21

### Added

- New Round for a test file: ↺ on a test section's heading, or New Round… in its right-click menu or on the tally. It unticks passed tests, can clear Result lines, and logs the round's results under the title. Failed tests keep `#fail`.
- New Round can log the failures you pick as open entries in `BUGS.md` (or `ISSUES.md`, else `TODO.md`), skipping ones already there. One ⌘Z undoes the whole round.

### Changed

- A click on a failed test now passes it rather than clearing it; ⌥-click still clears a fail.

## 0.89.0 — 2026-10-21

### Added

- Test files (`TESTING.md`, `TESTS.md`, `TEST.md`) have three-state boxes: not run, passed, and failed. A click steps through them; ⌥-click fails a test, or clears a fail. Each change is one ⌘Z.
- A test file's section shows a tally under its heading: a bar of passed and failed, then "N passed · N failed · N to run".

### Changed

- Ticking a failed test from the keyboard or a card passes it, taking off its `#fail`.

## 0.88.8 — 2026-10-21

### Fixed

- Resizing a floating panel from its bottom or left edge near a side of the screen docked it instead of keeping its new size.

## 0.88.7 — 2026-10-21

### Changed

- Items from test files show only under Show › All and Show › Tests, on every scope, Today included, and the progress line doesn't count them. Plan and Bugs items stay in Tasks.

## 0.88.6 — 2026-10-21

### Changed

- About's close button is the small size, matching the panel's window buttons, and easier to hit.

## 0.88.5 — 2026-10-21

### Fixed

- About opened over a full-screen app showed on another Space, where nothing could close it. It now opens over the app and closes when you switch Spaces.

## 0.88.4 — 2026-10-21

### Changed

- About has a red close button at its top left. Esc, ⌘W, and a click outside it still close it.

## 0.88.3 — 2026-10-21

### Changed

- Today lists its rows in the file's order: tasks before ideas, then by priority, then as they sit in the file. Newness still decides which rows get into Today, but no longer puts them first.

## 0.88.2 — 2026-10-21

### Fixed

- Turning Settings › Appearance › Show in Dock and app switcher on or off sent Settings behind other windows.
- The Dock's `#p0` badge went missing after hiding and showing the Dock icon.

## 0.88.1 — 2026-10-21

### Changed

- In a project's sections, rows go by priority, then the file's order, with ideas after tasks. A new line no longer moves up. Today still lists new lines first.

## 0.88.0 — 2026-10-20

### Added

- ⌘C on the Clipboard tab copies the open tile as its Copy button does (or Copy Answers, with Q&A on), without listing a new tile. Selected text in a field still copies just the selection.
- The button ⌘C triggers says so in its tooltip, and a tile's right-click menu lists Copy (and Copy Answers) above Remove.

## 0.87.1 — 2026-10-20

### Changed

- Q&A's pencil is a button like the answer chips, at the end of their line. A click grows it into the note field; Return or a click elsewhere shrinks it back. With a note, it's filled, with the note as its tooltip.

## 0.87.0 — 2026-10-20

### Added

- Settings › Appearance, a new tab after General: Appearance and Show fewer animations, then Menu bar and Dock (the menu bar icon, the `#p0` dot, Show in Dock and app switcher, Window buttons), then Dates.
- On Settings › Clipboard, Unindent, Markdown, and Clean Link open their own options under their line with ▸.

### Changed

- General keeps how the app runs: Launch at login; Panel, with the panel's hotkey and Keep panel in front; Projects, with Quiet Mode's hotkey beside its switch and the two health thresholds; Updates.
- Settings › Clipboard lists one chip a line, with descriptions as tooltips, and the list is no longer capped.

### Removed

- The Shortcuts tab: each hotkey now sits beside what it does.

## 0.86.0 — 2026-10-20

### Added

- Window buttons, in Settings › General, on by default as an experiment: small close and zoom buttons at the panel's top left. Red hides the panel (never quits). Green floats a docked panel or docks a floating one; ⌥-click makes a floating panel full height.
- With them on, the ␣⌘ badge leaves the header; About is in the ⋮ menu. Off, the header is as before.

## 0.85.4 — 2026-10-20

### Fixed

- Clicking Q&A's pencil opened the note field, but typing went nowhere.

## 0.85.3 — 2026-10-20

### Changed

- A Q&A list's numbers line up on the right, so every question's text and chips start at the same edge.

## 0.85.2 — 2026-10-20

### Fixed

- A Q&A question with a long row of chips made the whole panel too wide, clipping every line. Chips now wrap.
- Options with commas inside their parentheses were split into extra chips.

## 0.85.1 — 2026-10-20

### Fixed

- A Claude Code reply copied from the terminal, starting with "⏺ ", wasn't read as questions, and its tile repeated the reply's first line.

## 0.85.0 — 2026-10-20

### Removed

- Double-clicking the panel header's empty space no longer hides the panel. Hide it with the menu bar mark, the ⋮'s Hide Panel, ⌘W, or ⌘M. The space still drags the panel.

## 0.84.1 — 2026-10-20

### Fixed

- A Q&A tile showed its heading twice.

## 0.84.0 — 2026-10-20

### Added

- Q&A offers chips for two more kinds of question: one naming short options ("technical leadership or engineering management?") gets a chip each, in its own words; one asked with Is, Should, Can, Do, and the like gets Yes · No.
- Once a list counts as questions, a numbered line with no "?" counts too, with a note only.

### Fixed

- Numbered questions copied from a Claude Code terminal weren't read as questions.
- A question with a sentence after its "?" didn't count as a question.
- "(A), or only yes/no (B)" got Yes · No rather than A · B. "I recommend A" and "Recommended: B" now mark the recommendation.
- A lead `**Label:**` showed its asterisks, and a heading its `#` marks.

## 0.83.3 — 2026-10-20

### Changed

- Under Reduce Motion or Show fewer animations, rows and cards that open change in place and fade in, without the spring.
- Changing scope crossfades the list. Switching tabs stays instant.
- Smaller changes: a refused change outlines its box in Terracotta, with no shake; a new focus crossfades onto the focus card.

## 0.83.2 — 2026-10-20

### Changed

- Q&A's note is a pencil at the end of the chips' line, filled once it holds a note, which shows as its tooltip. A click opens the field. A question with no chips keeps its Answer field open.

## 0.83.1 — 2026-10-20

### Changed

- The `#p0` Dock badge shows whenever the app is in the Dock, not only while the menu bar icon is hidden. Quiet Mode and the `#p0` dot's switch still turn it off.

## 0.83.0 — 2026-10-20

### Added

- A copy starting with the "␣⌘ Questions" marker gets a Terracotta dot until you open its tile, and the Clipboard tab's icon carries it too while any is unopened. Quiet Mode hides both.

### Changed

- Q&A's Note field sits on the chips' line, or on its own line when there isn't room.

## 0.82.0 — 2026-10-20

### Added

- Settings › General › Menu bar icon: Monochrome (the default), Colour, and Hidden. Colour draws the ␣ in Sage; under Increase Contrast it draws as Monochrome.
- Hidden is offered only while Show in Dock and app switcher is on or a panel hotkey is set. If both go, the icon comes back, and Settings says so.
- While the icon is hidden and the app is in the Dock, the Dock icon shows a badge counting open `#p0`s.

## 0.81.2 — 2026-10-20

### Fixed

- Q&A ignored recommended answers you left alone. A recommended option now starts picked, and Copy Answers includes it.

## 0.81.1 — 2026-10-20

### Changed

- A copy that offers Q&A is hinted "Questions", in place of any other hint.
- An opened Q&A tile no longer shows the "␣⌘ Questions" marker twice.

## 0.81.0 — 2026-10-20

### Added

- A trash button at each Clipboard tile's top right, shown on hover and on an opened tile. A click removes the copy; ⌘Z brings it back.
- Q&A on the Clipboard tab: a copy of numbered questions shows each as a row, with Yes · No or A · B chips where the wording is clear and a note field. Copy Answers writes "N. answer" lines, skipping the unanswered.

## 0.80.0 — 2026-10-20

### Added

- Today has a budget. Focus, `#p0`, every `#p1`, and ideas always show; other rows fill 3 per project and 12 in all, finished and recently touched first.
- A project with more ends with "N more", which opens in place.
- Projects left with no room fold into one "N more in K projects" line; a click lists them.
- Finished rows keep their place until Squash Done; the rows it lets in arrive with a fading tint.

### Changed

- Today's progress line counts only the rows on screen. Search looks past the budget.

## 0.79.0 — 2026-10-20

### Added

- Clipboard's Markdown, Plain, and Slack are one Format chip when a copy offers more than one, so a copy's chips fit one line. A click turns Markdown on; while one is on, the chip's menu picks another, Markdown's style, or Off.

### Changed

- The Markdown chip's style (Standard, Bold headings, Stars, Plain links) is picked in its menu, rather than stepped by clicks.
- Unwrap is now Reflow, and Smart Punctuation is now Smart Quotes, in the chip, Settings, and Services. A shortcut set in System Settings on the old Services names has to be set again; ones set in Settings › Clipboard are kept.
- Unindent's chip names its mode while on: Unindent, Unindent ↳, or Flush, as Settings › Clipboard does.

## 0.78.1 — 2026-10-20

### Changed

- A format that can't be read says so briefly, as "Unknown shape "checklist" · line 19", with Read as… beside it. Settings › Folders shows the same reasons.
- Smaller changes: the + sheet names its folder on one line, cut in the middle when long.

## 0.78.0 — 2026-10-20

### Added

- Settings › Tasks › Task files. A switch each for `PLAN.md`, `BUGS.md`, `TODO.md`, `IDEAS.md`, and `TESTING.md`, all on. Off, a file is read like any other note, so only its tagged lines count. Nothing is written to your files.
- Your formats: the chosen folder's own task formats, each with how it's read and how many files it matches. + adds one, − removes one, and Read as… fixes one that can't be read. ⌘Z takes changes back.
- `TEST.md` is read as a test file, beside `TESTING.md` and `TESTS.md`, and shows under Show › Tests.

## 0.77.0 — 2026-10-20

### Added

- Settings › Advanced has a "Space Command for Obsidian" row showing where the plugin is on ("On in 2 vaults", with how many need an update) or "Not installed", and Get Plugin…, which opens its page. It never installs anything or writes to a vault.
- After a note opens in Obsidian without the plugin that lands it at its line, a one-time suggestion offers to get it (Not Now, Get Plugin).

### Fixed

- A note or post set to open in Obsidian could open nothing when its vault had an older plugin. Such notes now open with Obsidian's own link, or in the Obsidian app for a file in no vault.

## 0.76.1 — 2026-10-19

### Fixed

- A project with a plan but no health signals showed an empty health card; it now reads "No health signals yet". A project with neither still reads "No health or plan yet".

## 0.76.0 — 2026-10-19

### Added

- The Tasks scope menu's Show submenu shows by kind or by file: All, Tasks and Ideas, then Plan, Tests and Bugs, listing the scope's `PLAN.md`, `TESTING.md` (or `TESTS.md`), or `BUGS.md` and `ISSUES.md` items. The title follows ("Today · Plan").
- `TESTING.md` and `TESTS.md` are read as well-known task files, as `BUGS.md` is, so their checkboxes count without a tag. Every folder is read again at launch to apply it.

### Changed

- "Tasks and Ideas" in the Show submenu is now "All".

## 0.75.7 — 2026-10-19

### Changed

- A project's health card no longer shows its current phase ("Release · 5 of 7"), since the plan below lists every phase. The All projects board keeps its phase line.

## 0.75.6 — 2026-10-19

### Fixed

- Opening a plan phase drew its items over the phase lines below it. A phase now opens and folds smoothly from its line, as does "✓ N phases done". With Reduce Motion or Show fewer animations on, the items fade in.

## 0.75.5 — 2026-10-19

### Fixed

- With "Show in Dock and app switcher" on, the panel could open without the keyboard, so ⌘, and other keys went to the app in front. The panel now always takes the keyboard.

## 0.75.4 — 2026-10-19

### Changed

- A project's health card shows its current phase as a line of text ("Phase 11 · Posts tab · 11 of 14") without a second bar under the progress line. The plan below still shows each phase's bar.

## 0.75.2 — 2026-10-19

### Changed

- Settings › Folders' symlinked folders header reads "Symlinked folders in", with a folder glyph and the folder's path, matching the ignores header.

## 0.75.1 — 2026-10-19

### Changed

- Settings › Folders' ignores header reads "Ignored in", with a folder glyph and the folder's path (`~/writing/me`), rather than "Ignored in me".

## 0.75.0 — 2026-10-19

### Added

- Settings › Hugo Sites, after Tasks. "Treat microsites as projects" moves there from Folders as "Treat Hugo sites inside a project as projects", and its list as "Never treat these as Hugo sites".

### Fixed

- A tag in an image's alt text or a link's target made the line an item. Both are skipped now; a link's text still counts. Every folder is read again at launch to apply it.
- A capped list in Settings gave no sign it held more. It now fades at whichever end has rows hidden.

### Changed

- The + on a group line and on an open phase is a little larger.

## 0.74.0 — 2026-10-19

### Added

- Any phase in a project's plan opens in place: click its line to list its open items, and click again to fold it. Many phases can be open at once, and which are open is kept per project.
- An open phase shows a + on hover, which opens Add Task with that phase already picked ("to PLAN.md › Phase 17 · Testing").

## 0.73.4 — 2026-10-19

### Fixed

- About's Privacy link opened a missing page; it now goes to the site's privacy page.

## 0.73.3 — 2026-10-19

### Changed

- A copy that ends in a single newline no longer offers Unindent with "Spaces at the ends". Copy drops that newline quietly; Verbatim keeps it. A blank line at the end still offers Unindent.

## 0.73.2 — 2026-10-19

### Changed

- Unwrap puts one blank line between paragraphs, headings, lists, quotes, tables, and code wherever two touch, so unwrapped text isn't dense. List items stay together, and line art and diagrams get no spacing. This applies in the chip, Services, and the hotkey.

### Fixed

- Unwrap no longer joins a paragraph onto the heading above it.

## 0.73.1 — 2026-10-19

### Fixed

- Settings › Clipboard no longer scrolls as a whole tab. Its Chips list and Markdown styles scroll inside themselves, its notes are shorter, and Clean Link's Restore Defaults sits beside its label.
- Every other list in Settings that can grow now scrolls inside itself too, so no tab scrolls unless the screen is too short. Open In's project overrides read "No overrides yet." when empty.

## 0.73.0 — 2026-10-19

### Added

- Settings › Clipboard › Keep copies while the panel is closed, off by default. It needs Allow in Paste from Other Apps; without it, its footnote says so, with Open System Settings.
- Today shows the latest copy as one line under the focus card, with its age. Click it to open it on the Clipboard tab. Settings › Clipboard › Latest copy in Today turns it off, and Quiet Mode hides it.
- Settings › Clipboard › Unindent starts at, Flush by default. The chip still steps through the three modes.
- Adding a folder opens it once it's scanned: its project, or Today when it holds several. Treat as Project opens the project too.

## 0.72.1 — 2026-10-19

### Changed

- Unindent also takes out blank lines and whitespace before the first line and after the last, and trailing spaces on each line, and is offered whenever there's any ("Spaces at the ends"). Services and the hotkey do the same; Verbatim keeps every character.

## 0.72.0 — 2026-10-19

### Added

- Space Command for Obsidian's Open in Space Command shows the panel on Tasks, in the file's project, with the item selected. If the line has moved, it finds the nearest line with that text.
- Vault notes open through the Obsidian plugin when it's installed in the vault, with the cursor on the item's line. Without the plugin, notes open as before.

## 0.71.3 — 2026-10-19

### Changed

- Today shows a task when its own line was first seen or changed in the last two days, as it already did for ideas, so one edit to a busy `PLAN.md` no longer brings every open task into Today. `#focus`, `#p0` and `#p1` keep their places.

## 0.71.0 — 2026-10-19

### Added

- A copy that's one link, or a path or `file://` URL to something that exists, gets Open, with Copy beside it. Links show with their host. Nothing opens on its own.
- Clean Link: a chip that takes tracking parameters (`utm_*`, `fbclid` and the like) out of a copied link, on by default when there's something to remove. It has a switch, hotkey slot and editable list in Settings › Clipboard, and a Services entry.
- Links in an opened copy's preview are clickable and open in the browser.

## 0.70.1 — 2026-10-19

### Fixed

- A hard-wrapped copy from Claude Code or another terminal that copies rich text wasn't offered Unwrap or Unindent. It is now, with both on by default. Other rich text, like a web page's, gets neither, as before.
- Bold from a terminal copy no longer splits word by word ("**The** **help**").

## 0.70.0 — 2026-10-19

### Added

- A P0 card in Today lists every open, unsnoozed `#p0` task, with its project and file, while there are any. Rows tick and open like any other, and also keep their places in their groups. Quiet Mode leaves the card alone.
- Settings › General › Show a dot in the menu bar for `#p0` tasks, on by default. Turning it off leaves Today's card.
- While the dot shows, hovering the menu bar mark says how many `#p0` tasks there are, or the task's text when there's one.

### Changed

- The menu bar dot no longer counts a `### heading #p0` itself, only the open tasks under it.

## 0.69.3 — 2026-10-19

### Changed

- Menus follow the HIG more closely:
  - **Task menu:** a task's right-click menu goes Complete, Focus, Priority, Snooze, then Open, Open With and Show in Finder.
  - **Half-written card:** it reads Open · Restore Original · Keep File, with Keep File as the primary.
  - **Search:** in app mode, it moves from View to Edit › Find › Find… (⌘F). ⌘F works as before.
  - **Open With:** lists the default app, then the others A–Z.
  - **Posts:** a post's right-click menu has View on Site, after Open, when its page is built.
  - **Groups:** a group line's right-click menu has Add Task Here, before Squash Done.

## 0.69.2 — 2026-10-19

### Fixed

- A submodule's last commit and activity didn't update as you worked, so the board could show it as quieter than it was. They now refresh right away.

## 0.69.1 — 2026-10-19

### Fixed

- Snooze toggles. On a snoozed item, the row's choice and right-click item read Unsnooze, and S unsnoozes. An item snoozed by its `###` heading offers neither.

### Changed

- Menus follow the HIG more closely:
  - **Projects:** Stop Treating as Project sits in its own last group.
  - **Sites:** the Posts scope title's menu and the site name's menu now match: Open in <editor>, Open With, Show in Finder, and Open <host>; then Hide Posts.
  - **Smaller:** in Project Info, a tag chip's menu has Redirect first and Unlink last; Open With menus have a separator after the default app; adding a task to a new file gives Cancel next to Create.

## 0.69.0 — 2026-10-19

### Added

- Quiet Mode, off by default: projects with no activity past the stale threshold fold away into a "Quiet (N)" line or submenu. Turn it on from the ⋮, the menu bar mark's right-click menu, Settings › General, or a hotkey. Projects with an open `#focus` or `#p0` stay, and ⌘F still finds everything.
- Settings › General › Show fewer animations, off by default: the app uses its Reduce Motion behaviour (the panel fades instead of sliding) even when the system's Reduce Motion is off.

## 0.68.2 — 2026-10-19

### Fixed

- A link in About (Website, Help, Changelog, Privacy) no longer closes it. About stays open until you press Esc or ⌘W or click its button again.

### Changed

- Settings › Folders: "Not sites" is now "Sites not treated like projects". Your list carries over.
- The health card's "Active today" row shows eight weeks of activity bars, as the All projects board does.
- About's blurb is left-aligned and wider.

## 0.68.1 — 2026-10-19

### Changed

- The Clipboard tab's notes say plainly what it lists and that copies show only while the panel is open.

## 0.68.0 — 2026-10-19

### Added

- Settings › Clipboard › Unindent by default, on: a copy with an indent to take out opens with Unindent on. Flush is never on by default, since it flattens lists.
- Unindent in the Services menu, with a shortcut slot beside its switch in Settings › Clipboard.
- A second click on the Posts tab steps through Drafts and Published, Drafts, and Published. The title follows ("w42 · Drafts"), and an empty site card says "No drafts." or "No published posts."
- A project's plan folds its finished phases into one line at its top, "✓ 10 phases done", which opens on a click. A phase that just finished keeps its row until Clear finished items' delay passes.
- A Show submenu in the Tasks scope menu (Tasks and Ideas, Tasks, Ideas) and the Posts site menu (Drafts and Published, Drafts, Published), replacing the Tasks menu's two filter checks.

### Changed

- The scope follows you between tabs: a project goes to that project (or its site) on the other tab, or to that tab's All when there's no match.
- While you search on Tasks, only the focus card and the results show; the other cards come back when the query is cleared.
- Unindent no longer suggests After the first line when a copy starts with a list item or heading.

## 0.67.0 — 2026-10-19

### Added

- Settings › Clipboard, a new tab: a switch and shortcut for each transform (shortcuts moved from Settings › Shortcuts), which Markdown styles the chip steps through, and Save references to, moved from Settings › Tasks. Everything is on by default.
- An Unindent chip on the Clipboard tab, with three modes: Unindent (the shared indent), After the first line (for a copy started mid-line), and Flush (every line to the margin, nested lists flattened).

### Changed

- The focus card's item also shows as a row in its own section, with its `#focus` chip. Ticking it there is the same as ticking the card.
- An opened copy shows its whole text, scrolling in its own box once it's long.
- The Clipboard tab says that copies show there while the panel is open.
- Plain-text copies show in a monospaced font, so indents and wraps show.
- The Markdown chip reads a short, wholly bold line standing alone as a heading. Bold headings leaves it bold.

### Fixed

- A hard-wrapped list copied from a terminal wasn't offered Unwrap. It is now, keeping the items, their nesting, and their order.

## 0.66.0 — 2026-10-19

### Added

- Settings › Tasks › Clear finished items: After 1 minute, 3 minutes, 15 minutes, an hour, At the end of the day, or The next day (the default, as before). Cleared items fade out, and ⌘F search still finds them.
- Wiki links show as links in rows (`[[note|alias]]` as alias). A click opens the note when its name matches exactly one Markdown file in the same folder; otherwise it reads as plain text. Embeds are hidden.

### Changed

- A section whose only item is on the focus card drops out, rather than showing an empty heading.
- A click anywhere on the focus card or the offer card unfolds it, not only on its text.

## 0.65.4 — 2026-10-19

### Fixed

- A click on the menu bar mark, or the panel hotkey, could do nothing after a night, sleep, or a lock screen. It now hides an uncovered panel, brings a covered one forward, and brings one on another desktop or display here.

## 0.65.3 — 2026-10-18

### Changed

- Ticking an item that then moves (into the list, or into Fixed) no longer jumps it from under the click. It stays, shown finished, for a moment, then fades to its new place. ⌘Z does the same in reverse.

## 0.65.2 — 2026-10-18

### Changed

- The focus card stays put under the header on every tab, with the progress line on Tasks, while the list scrolls beneath it. The daily prompt and the offer after finishing a focus stay too; other cards still scroll.
- The list's top edge fades as it scrolls under what's above it.

## 0.65.1 — 2026-10-18

### Fixed

- A dragged panel could jump back to its edge a while later. Now, dropped near the screen's left or right edge, it docks there; anywhere else, it stays where you put it.
- Queued focus items stay in Today's list, with their `#focus` chip, whatever their age.

### Changed

- The About window is wider.

## 0.65.0 — 2026-10-18

### Added

- Focusing a task in a project that already has a focus asks Focus Next (the primary) or Focus Now. Either way only the task gets the tag, and ⌘Z undoes it.
- The focus card shows its queue: "1 of 5" when other `#focus` items wait behind it.

### Removed

- The "Replaces … as the focus." confirmation and Move Focus, which untagged the old focus.

### Fixed

- With no search open, every tag chip had search's green tint.

## 0.64.0 — 2026-10-18

### Added

- Search on the Tasks tab finds items at any age, including done, squashed, and snoozed ones. It matches an item's text, tags, `@handles`, section heading, and file name, ignoring case and accents, and needs every word to match.
- Search matches are tinted, on Tasks, Posts, and the All projects board. A long row starts a few words before its match.

### Changed

- Posts and the All projects board match several words as Tasks does: each word, anywhere.

### Fixed

- The row keys now work on search results. A click on a result, or ↓ from the field, moves to the list; Esc goes back to the field, then closes search.

## 0.63.5 — 2026-10-18

### Fixed

- In app mode, the first click on the panel after switching apps, on the focus card or a Clipboard or Posts row, did nothing. It now works the first time.

## 0.63.4 — 2026-10-18

### Fixed

- A site inside a nested project is now sorted and indented under its project in the Posts site menu.
- In app mode, a click that brings the app forward counts once.
- Esc folds the focus card only while one is on screen.
- Stop Treating as Project no longer shows for a folder that's unavailable.
- Settings › Advanced › Hidden keeps its buttons at the trailing edge of its list.

## 0.63.3 — 2026-10-18

### Changed

- In the scope and site menus, a project or site without health checks shows a faint ring in place of the health dot, so its row lines up.

## 0.63.2 — 2026-10-18

### Fixed

- About and Settings open on the desktop you're on, rather than the one they first opened on.

### Changed

- The scope and site menus indent a nested project further, under its parent's name.

## 0.63.1 — 2026-10-18

### Fixed

- Settings tabs fit their content instead of scrolling, and the window grows with a tab. Only long lists inside scroll.

## 0.63.0 — 2026-10-18

### Added

- Stop Treating as Project, from a project's right-click menu or its ⓘ, returns a folder you made a project to what it was before. Its files aren't touched, and ⌘Z undoes it.

### Changed

- Posts' site menu indents a nested site under its project, as the Tasks scope menu does.

## 0.62.3 — 2026-10-18

### Fixed

- About could show, then hide, on the first click of the ␣⌘ badge after launch or after switching apps.

## 0.62.1 — 2026-10-18

### Changed

- About's mark and the panel header's badge have a stronger edge, so they hold their shape at small sizes.

## 0.62.0 — 2026-10-18

### Added

- With Treat microsites as projects on, test and example sites (a theme's `exampleSite`, sites under `tests/`, `test/`, `testdata/` or `fixtures/`, and sites in `themes/*/`) stay inside their project. Settings › Folders lists these as Not sites, which you can edit; a folder's `.spacecommand.toml` can add its own (`not_sites = ["demo/"]`).
- Each skipped site shows in Settings › Advanced › Hidden, with Treat as Project to bring it back. On Posts, its Show Posts card stays inside its project.

### Changed

- The Tasks scope menu indents a nested project under its parent ("w42/themes/w42" under w42).

## 0.61.10 — 2026-10-18

### Fixed

- About no longer flickers the first time it opens; it opens at its full size, centred.

## 0.61.9 — 2026-10-18

### Fixed

- The app icon's mark draws cleanly in the Dock and ⌘-Tab. ␣ showed as a hollow outline and ⌘'s loops were cut square.

## 0.61.8 — 2026-10-18

### Changed

- A new app icon: Paper in light mode (␣ in Sage, ⌘ in charcoal) and Charcoal in dark (␣ in Sage, ⌘ in cream), with a larger, heavier mark that draws solid in the Dock and ⌘-Tab.
- About's mark and the panel header's badge follow the app's appearance: Paper in light mode and Charcoal in dark.

## 0.61.6 — 2026-10-18

### Changed

- The panel header's badge matches the app icon: ␣ in Sage and ⌘ in cream on the charcoal tile, as in About. The menu bar mark is unchanged.

## 0.61.5 — 2026-10-18

### Changed

- About's mark matches the app icon: ␣ in Sage and ⌘ in cream on the charcoal tile, as on the site.

## 0.61.4 — 2026-10-18

### Changed

- The focus offer, the next `#focus` offered once one is done, folds long text to two lines as the focus card does. A click shows all of it, and a second click or Esc folds it back.

## 0.61.3 — 2026-10-18

### Changed

- Space Command has its own icon in the Dock and ⌘-Tab: a warm charcoal tile with ␣ in Sage and ⌘ in cream. macOS draws its dark, clear, and tinted versions.

## 0.61.2 — 2026-10-18

### Changed

- The focus card cuts long text to two lines, ending in "…", with the bold lead kept in view. Click its text to show all of it, with the source line; a second click or Esc folds it back.

## 0.61.1 — 2026-10-18

### Changed

- A nested project is named by its path from the project it sits in: "w42/themes/w42" rather than "w42 (in w42)", with "…" for more than one folder between ("fugu/…/sites/site"). Nested Hugo sites on Posts follow suit, and each sorts right after its parent.

## 0.61.0 — 2026-10-18

### Added

- Settings › General › Show in Dock and app switcher, on by default for now, puts Space Command in the Dock and ⌘-Tab, with no relaunch. Its Dock icon shows the panel, and opening the panel brings the app forward; hiding it returns you to the app you came from.
- A main menu when Space Command is in the Dock:
  - **Space Command**: About, Settings… ⌘,, Services, Hide, and Quit ⌘Q.
  - **View**: Tasks, Posts, and Clipboard as ⌘1–⌘3, and Search ⌘F.
  - **Window and Help**: Show Panel, Hide Panel ⌘W, and Space Command Help, plus the usual Edit menu.

### Changed

- ⌘1–⌘3 switch tabs, whether or not Space Command is in the Dock. The scope menu's first two options move to ⌥⌘1 and ⌥⌘2.

## 0.60.0 — 2026-10-18

### Added

- In a project's scope on Tasks, a ‹ before the title goes back to the list you came from, Today or All tasks. The title is still the scope picker.

## 0.59.0 — 2026-10-18

### Added

- View on Site, beside Open on a post's expanded row, opens its live page, following `slug:` and `url:` in its front matter. It shows only once the post is built in the site's `public/`. On a draft, Publish stays last.
- A group line's project name goes to that project's scope on a click, and Go to Project leads the group line's right-click menu.

## 0.58.3 — 2026-10-18

### Changed

- The menus are ordered by use, in groups, rather than alphabetically. The menu bar mark's right-click menu: Show Panel; Settings…; About Space Command and Space Command Help; Quit Space Command. The panel's ⋮: Hide Panel; the tab's list items; Settings…; About and Help; Quit.

## 0.58.2 — 2026-10-18

### Changed

- Scrolled lists keep the gap under the header, with a short fade, instead of running up against it. This applies on Tasks, the All projects board, Posts, and Clipboard.

## 0.58.1 — 2026-10-18

### Fixed

- Clipboard › Add as Item offers the likely file first: the last one used, then the project's new-tasks file, TODO.md, PLAN.md, and BUGS.md. Before, any file with a stray tagged line, such as a help page mentioning `#todo`, could lead the list.
- Add as Item could pick a checkbox or a tagged line wrongly when the file had checkboxes inside code examples.
- Add as Item no longer leaves triple spaces where the copy had blank lines holding spaces.

## 0.58.0 — 2026-10-18

### Added

- Space Command Help opens the help pages in your browser, from the menu bar mark's right-click menu and the panel's ⋮. About's links are now Website, Help, Changelog, and Privacy.

## 0.57.4 — 2026-10-18

### Fixed

- Clipboard's access card pointed at a setting macOS hadn't shown yet; it now waits until macOS has asked once. If Paste from Other Apps is set to Deny, the tab says so, with Open System Settings.

## 0.57.3 — 2026-10-18

### Changed

- Clipboard's access card names the setting as macOS does, "Allow, in Paste from Other Apps", rather than "Always Allow", which System Settings doesn't offer.

## 0.57.2 — 2026-10-18

### Changed

- Long items fold to two lines, ending in "…", with their tags and priority chip kept at the end. Clicking the row shows the whole text; a second click, Esc, or picking another row folds it back.

## 0.57.1 — 2026-10-18

### Changed

- A project's Plan lines up its phase bars, with the counts ("1 / 1", "11 / 14") in one right-aligned column.

## 0.57.0 — 2026-10-18

### Added

- Clear Clipboard History, in the ⋮ on the Clipboard tab, empties the list in view, and a copy's right-click menu has Remove. ⌘Z brings back the last clear or removal while the panel is open. Your system clipboard is left alone.

## 0.56.2 — 2026-10-18

### Changed

- Clipboard's Typography is now Smart Punctuation, on its chip, in the Services menu, and in Settings › Shortcuts. A hotkey you set for it keeps working.

## 0.56.1 — 2026-10-18

### Fixed

- Clipboard › Unwrap kept the leading spaces of an indented paragraph; each paragraph now starts at the margin. A block indented four spaces on every line is still kept as code.

## 0.56.0 — 2026-10-18

### Added

- A site's ⓘ has a Draft note row: the front-matter field its drafts' notes come from, `working_on` unless you name another (`status`, say). Every folder is read once more at the next launch.

## 0.55.0 — 2026-10-18

### Added

- Project detail. In a project's scope, its `PLAN.md` shows as one Plan section, each phase a line with a small bar and count, and the current phase's tasks listed under it. Lines tagged for the project from other folders gather under "Tagged `#name`".

## 0.54.0 — 2026-10-18

### Added

- "Treat as project?" suggestions show under the All projects board ("**essays** looks like a project"). A click says why, with Not Now and Treat as Project.
- Tag-link chips in a project's ⓘ: click a linked tag to Unlink it or Redirect it to another project.
- Settings › Advanced › Hidden lists what you put away, each with a way back: suggestions answered Not Now, hidden health checks, ignored setup files, and unlinked tags.

## 0.53.0 — 2026-10-18

### Added

- Health flags open to their evidence and choices. Click one on a project's health card:
  - **Out-of-date docs**: when it was reviewed and how many commits came since, with Open, Add Task, and Mark Reviewed (⌘Z takes it back).
  - **Missing setup files**: one flag per file ("No LICENSE"), with Ignore and Add Task.
  - **Activity**: its last change.
- Add Task adds a task such as `- [ ] Add a LICENSE #todo` to the project's new-tasks file, asking first if the file isn't there. A flag with a task on your list reads "· task in TODO.md", with Open.

### Changed

- The doc in a drift flag is named from the project's folder ("README.md", not "app/README.md").

## 0.52.3 — 2026-10-18

### Fixed

- Settings could open behind the frontmost app's windows. It now opens in front, however you open it.
- Settings' window title lagged behind the tab you picked.

## 0.52.2 — 2026-10-18

### Changed

- Settings › Folders lists a followed folder directly under the folder it's linked from.

## 0.52.1 — 2026-10-18

### Changed

- About's copy matches the site: "No account, no cloud, and no tracking.", and "If your to-do list is already a text file, this is for you."

## 0.52.0 — 2026-10-18

### Added

- Settings › Folders › Treat microsites as projects, off by default. On, a Hugo site inside a project (a `docs/` site, a theme's example site) becomes a project of its own instead of a "Treat as project?" suggestion. It applies at once.

## 0.51.0 — 2026-10-18

### Added

- Following symlinked folders. Settings › Folders lists a folder's symlinked folders and where each points. Follow watches the target as a folder of its own, noted in the folder's `.spacecommand.toml`, and Unfollow removes both. Links already watched read "Already watched".

## 0.50.2 — 2026-10-18

### Changed

- About says who it's for, as the site does: "Made for people who work in Markdown and plain text, with tools like Obsidian, Hugo, VS Code, and Git."

## 0.50.1 — 2026-10-18

### Fixed

- After the Mac slept, the menu bar icon or panel hotkey could do nothing on another desktop. The panel now opens on whichever desktop and display you're on.

## 0.50.0 — 2026-10-17

### Added

- When a tag's name matches several projects, Today and All tasks ask which it means ("#app matches 2 projects. Which does it mean?"), suggesting the likeliest, with Not Now. Until you choose, the tag links to none of them.

### Changed

- A suggestion card's choices stack, right-aligned, when they don't fit on one line.

## 0.49.0 — 2026-10-17

### Added

- Obsidian vaults are projects. Each vault outside a project joins the projects list, with its row on the All projects board, health (recency and doc drift), the daily focus prompt, and its ⓘ. A vault inside a project stays part of that project.

### Changed

- A tag matching a vault's name stays an ordinary tag, and a redirect can't point at one. A vault gets the + only when it already has the new-tasks file.
- Changes to what counts as a project apply without a rescan.

## 0.48.0 — 2026-10-17

### Added

- Settings › Folders shows what a selected folder ignores ("Ignored in"), from its `.spacecommand.toml`. + leaves more folders out and − removes one, keeping the file's comments and layout. Submodules not yet ignored are listed with an Ignore button.

## 0.47.0 — 2026-10-17

### Added

- The year row. In one site's Posts scope, its years sit over the list, newest first; a click scrolls to that year's posts. It shows once posts span more than one year, and while searching lists only years with matches.

## 0.46.0 — 2026-10-17

### Added

- An `@handle` on a task or idea shows as a chip, like a category tag: who it's assigned to or waiting on. It isn't clickable yet.

## 0.45.2 — 2026-10-17

### Changed

- When the focus was the only open item in its section, the section's heading still shows at the top of its group, with any finished rows under it. Before, the section wasn't listed at all.
- The ⋮ names what Squash Done clears: "Squash Done in Today", "Squash Done in All tasks", or the project's name.

## 0.45.1 — 2026-10-17

### Changed

- Lists run down to the panel's bottom edge, with a taller fade where they're cut off, so the last row dissolves rather than being clipped. Scrolled to the end, there's no fade.

## 0.45.0 — 2026-10-17

### Added

- Squash Done takes finished rows off the list now, rather than after the delay. Right-click a section's heading or a group's line, or use the ⋮ for the whole list. Nothing is written to your files, and ⌘Z brings them back.
- The focus raises its block: each group's focus moves its section to the top of the group, and in Today and All tasks, the group with the card's focus leads. Once the focus is done, the block goes back to its place.

## 0.44.1 — 2026-10-17

### Changed

- A `#focus` line tagged for another project is that project's focus, on its card and in its ranking, and not on the card of the project it sits in.
- A row tracked in another project draws its text in Dim, so it reads as read-only before you hover.

## 0.44.0 — 2026-10-17

### Changed

- A line tagged for another project can be changed only in that project. Elsewhere it shows read-only: its box can't be clicked, it has no actions, and a click switches to that project with the row selected. Its right-click menu offers Go to, Open, Open With, and Show in Finder.

## 0.43.1 — 2026-10-17

### Changed

- When ⌘Z is refused for a row that isn't in view, the panel now switches to that row's project or site and shows why, rather than only beeping.

## 0.43.0 — 2026-10-17

### Added

- When a change to a task matches several lines in its file, the row says "Matches 2 lines in TODO.md." and lists each by number and section ("Line 12 · Methods"). Pick one to make the change there, with undo, or Cancel to write nothing.

## 0.42.0 — 2026-10-17

### Added

- The Markdown chip has four named styles: Markdown, Markdown · Bold headings, Markdown · Stars, and Markdown · Plain links. A click while it's on steps to the next style. Your style is remembered, and the Services entry and hotkey use it too.
- The Markdown chip is offered on plain copies with Markdown in them, not only on rich text.

### Changed

- Clipboard chips wrap to a second line when they don't fit, instead of squeezing.

## 0.41.0 — 2026-10-17

### Added

- Save as Reference, on an opened copy in the Clipboard tab, adds the copy as a `##` section at the end of the project's `REFERENCE.md`, with a title you can edit. It asks before making the file, and you can undo it.
- A project's Clipboard scope lists its saved references under Saved, above its copies. A click copies one, and the → opens the file.
- Settings › Tasks › Clipboard › Save references to: the file's name, `REFERENCE.md` by default. That file is never read for tasks.

## 0.40.0 — 2026-10-17

### Added

- The Clipboard tab has a scope menu: All copies, then each project. A copy belongs to the project in scope when it's made, and a project scope leads with its focus card. History holds up to 20 copies, still in memory only.

## 0.39.1 — 2026-10-17

### Changed

- Posts: a draft's mark is a hollow Sage ring, so it differs from a published post's Oak dot in shape as well as colour. In All sites, "Recent" reads "Published".

## 0.39.0 — 2026-10-17

### Added

- A Terracotta dot beside the menu bar mark while you have any open `#p0` (snoozed and done ones don't count). It comes and goes as you add or finish one.

## 0.38.1 — 2026-10-17

### Changed

- Hovering a tab brightens its icon, with no background, so the open tab's highlight stays the only one.

## 0.38.0 — 2026-10-17

### Added

- Settings › General › Keep panel in front: the panel floats over other apps' windows. Off by default.

## 0.37.0 — 2026-10-17

### Added

- A hotkey for the panel, in Settings › Shortcuts › Panel, unset until you set one (⌃⌥Space is free on most Macs). It shows the panel, brings it forward when it's covered, and hides it when it's in front.

## 0.36.3 — 2026-10-17

### Fixed

- The focus card could look different on Clipboard than on Tasks and Posts. It now has one open or closed state on every tab, kept across launches; a card open before this update stays open.

## 0.36.2 — 2026-10-17

### Changed

- One type scale on every tab, with dates, ages, and file names a little larger than before. About keeps its own sizes.
- The Clipboard tab has more room around its rows, chips, and preview. The preview's "Original" label is gone; the original shows dimmed.

## 0.36.1 — 2026-10-17

### Fixed

- Links in task, idea, and focus rows showed every bracket and URL. They now show as their underlined text, bare URLs included; a click opens the link, and hovering shows the URL. Copy on the Clipboard tab links bare URLs too.

## 0.36.0 — 2026-10-17

### Added

- The clipboard transforms are in the Services menu, to change selected text in place in any app.
- Settings › Shortcuts › Clipboard: a hotkey for each transform, which changes what's on the clipboard, ready to paste. None is set until you set one.
- Slack, a transform for pasting into Slack: headings become bold, and bold, italic, and strike-through take Slack's markers. Offered on copies with Markdown in them.
- Notion, a clean-up for Obsidian notes: wiki links become their text, embeds go, callouts become a bold label, and Space Command's tags go. Suggested for copies that have them.

## 0.35.0 — 2026-10-17

### Added

- The Clipboard tab. While the panel is open, it keeps your last 8 text copies in memory only, and never reads password managers' copies. Each row shows the copy, its age, and what the app noticed ("Hard-wrapped Markdown", "Shell prompts").
- A click opens a copy with its transforms as chips, the suggested one already on: Unwrap, Strip prompts, Markdown, Plain, Typography, and Verbatim. Click the result to see the original. Nothing changes until Copy.
- Add as Item turns a copy into a `#todo` or `#idea` in the file you used last, with undo.
- When macOS asks before each clipboard read, the tab waits for your click to read a new copy. The first time, a card offers Open System Settings for Always Allow.

### Changed

- The leave-out card also looks for example folders (`exampleSite/`, `examples/`) and says what it found: "Leave example folders out?"

## 0.34.0 — 2026-10-17

### Added

- A project with open tasks in test folders (`tests/`, `fixtures/`) gets a one-time card: "3 tasks are in tests/. Leave test folders out?" Leave Out adds them to the project's `.spacecommand.toml` ignores, with undo; Not Now dismisses it.
- A nested project's own `.spacecommand.toml` now counts for its `ignore` entries, which apply under that folder.

### Changed

- Posts: each Hugo site nested in a project gets its own Show Posts card in that project's site scope, replacing one card per project. A site with no posts isn't listed, and nested sites are named by where they are ("exampleSite (in fugu)").

## 0.33.0 — 2026-10-17

### Added

- A repo inside a project (a submodule, or a theme cloned into a site) is a project of its own, listed under its parent as "fugu (in not-a-chef)", with its own scope, group, and focus card.
- Someone else's repo: a nested repo whose remote has another owner, and no commits made here, has its health checks off and shows in Tasks only while it has tasks. The project's ⓘ says why and can flip it.

## 0.32.2 — 2026-10-17

### Changed

- Clicking the Tasks tab while it's open cycles its filters: both, Tasks only, then Ideas only. The title follows ("Today · Ideas").

## 0.32.1 — 2026-10-17

### Changed

- A list that runs past the bottom of the panel fades out, so a cut-off card reads as continuing.

## 0.32.0 — 2026-10-17

### Added

- A Hugo site that's a project shows its posts without asking; Hide Posts in its name's right-click menu hides them. Hugo sites inside another project are offered together on one card per project.
- A click on a post shows it in place: its opening paragraph, `working_on:` note, section, date, and path, with Open, plus Publish on a draft. A double-click opens it in its editor.
- A double-click on any Tasks row opens its file at its line.
- One site's card header: the name opens the live site, and an ⓘ holds Site Info.

### Fixed

- A Hugo environment config folder (`config/production`) was counted as a site of its own.

## 0.31.2 — 2026-10-17

### Fixed

- Every Posts scope led with Today's focus. A site now leads with its own focus card, as Tasks does; All sites keeps Today's.

### Changed

- A `#focus` you just added now comes ahead of an older `#p0` focus on a group's focus card, as on Today.
- A draft's `working_on:` note on a Posts row is larger and dimmed, so it reads as prose.

## 0.31.0 — 2026-10-17

### Added

- The Posts tab. It offers each Hugo site it finds, and shows nothing for a site until you click Show Posts. All sites shows each site's drafts and 3 most recent posts; a site shows its drafts, then every post by year. ⌘F searches them.
- Each post shows its title, section, and date, with a Sage dot for a draft and Oak once published. A click opens it; the right-click menu has Publish or Unpublish (undone with ⌘Z), Open, Open With, and Show in Finder.
- Posts come from the site's content folder, skipping section pages and the files Hugo itself skips.

### Fixed

- A Hugo site configured only by its `config/` folder wasn't detected.

## 0.30.1 — 2026-10-17

### Fixed

- Add Task Here on a tagged `###` section put the task in the file's default place. It now goes inside that section, as a plain `- [ ] text`, since the heading carries the tag.

## 0.30.0 — 2026-10-17

### Added

- Add Task picks the section: "to PLAN.md › Methods ▾" under the field lists "Top of file", the file's `##` headings, and the group's other files. The section you used last in a file is picked next time.
- Right-clicking a section's heading offers Add Task Here.

## 0.29.1 — 2026-10-17

### Fixed

- The ⓘ on a project's health card sat slightly out of line with the + and → beside it.

## 0.29.0 — 2026-10-17

### Added

- A + on each group line adds a task: type it and press Return to add another, or Esc to close. A typed `#p0`–`#p4` shows as its chip, and ⌘Z takes a task back.
- A project's new tasks go to its `TODO.md`, and if it has none you're asked before it's made.
- Settings › Tasks › Add new tasks to (`TODO.md` by default).

## 0.28.1 — 2026-10-17

### Changed

- "Since" is one line at the top of a project's health card ("Since Oct 8th · 5 done · 2 new · 1 flag"); a click opens its lists. A project's scope now runs focus card, progress line, health card, then tasks.
- Review Complete is renamed Hide.

## 0.28.0 — 2026-10-17

### Added

- A click on a task shows its actions: the priority strip (`p0`–`p4`), Snooze, and Focus. Ideas get the strip too, beside Snooze, Let Go, and Make a Task.
- The progress line: "3 / 9" beside a thin bar under the focus card, counting the tasks in scope. Ideas and snoozed items are left out.

## 0.27.0 — 2026-10-17

### Added

- Finished items roll off: every Tasks list keeps items finished today or yesterday, struck through, then drops them.

## 0.26.0 — 2026-10-17

### Added

- Tasks lists take the keyboard: ↑ and ↓ select, Space completes, 0–4 set priority, F focuses, S snoozes, Return opens, and Esc clears the selection. The right-click menu shows each key.

## 0.25.2 — 2026-10-17

### Changed

- The "Since" card lists only health flags that are new since your last review, so none shows twice.

## 0.25.1 — 2026-10-17

### Changed

- A file holding both tasks and ideas shows its heading once, tasks first, instead of twice.

## 0.25.0 — 2026-10-17

### Added

- A project's ⓘ says when its changelog isn't read for tasks, with a checkbox to read it after all.

### Changed

- `CHANGELOG.md`, `CHANGES.md`, and `HISTORY.md` aren't read for tagged lines, since they mention tags in passing. A format in the folder's `.spacecommand.toml` can still read one.

## 0.24.1 — 2026-10-17

### Changed

- About's What's New shows up to four recently added features, titled "Recently added", rather than tweaks.

## 0.24.0 — 2026-10-17

### Added

- Click an idea for Snooze, Let Go, and Make a Task, which turns it into a `#todo`. Its right-click menu no longer offers Focus: an idea becomes a task first.
- A tag no project claims gets its own group in Today and All tasks.

### Changed

- Within a group, tasks come first and ideas follow, each by priority.

## 0.23.1 — 2026-10-17

### Fixed

- Rows showed inline Markdown as typed. Bold, italic, and code now show formatted, with the markers hidden.

## 0.23.0 — 2026-10-17

### Added

- A project with news leads its scope with "Since Oct 14th": what got done and what's new since you last reviewed it, and any health flag. Review Complete puts it away until there's news again.
- New tasks are tracked from when they're first seen, so a review can list them. Tasks already in your files count as older.

### Changed

- A project's name on All projects stays in full until you review it, rather than until you open it.

### Fixed

- Editing a line near a finished item made it look newly finished.

## 0.22.0 — 2026-10-17

### Added

- Project Info: an ⓘ on a project's health card, or its name's right-click menu, shows its folder, what it was detected as, its editor, and its linked tags. Click the editor to pick another for the project.
- Right-clicking a project's name also offers Open, Open With, and Show in Finder.

## 0.21.1 — 2026-10-17

### Fixed

- A second click on the ␣⌘ mark in the panel's header showed About again instead of closing it.

## 0.21.0 — 2026-10-17

### Added

- All projects shows eight weeks of activity beside each project as small bars, busiest projects first.
- A project with activity since you last opened it shows its name in full; the rest are dimmed.

### Changed

- Board rows put the plan or "Active 3 days ago" under the name.

## 0.20.0 — 2026-10-17

### Added

- Settings › Open In › Project overrides: give a project or vault its own editor, ahead of every other rule. + adds one, and − takes it away.

## 0.19.0 — 2026-10-17

### Added

- Only one copy of Space Command runs at a time. Opening it again brings the running copy's panel forward.
- The panel keeps the width you drag it to. Reset panel state puts it back.

### Changed

- Settings › Folders lists folders by path, ignoring case.

## 0.18.2 — 2026-10-17

### Changed

- The panel's ⋮ sits a little further in, so it reads as inside the panel.

## 0.18.1 — 2026-10-17

### Changed

- A stale project reads "Quiet since Aug 3rd" instead of "Active 2 months ago".

## 0.18.0 — 2026-10-17

### Added

- Three tabs: Tasks, Posts, and Clipboard. Ideas and projects now live in Tasks.
- Tasks' scope menu lists Today, All tasks, All projects, then each project, plus Tasks and Ideas filters, kept between runs.
- Ideas sit in their groups with Sage rings. Today shows `#p0` and `#p1` ideas and ones first seen in the last two days.
- All projects: a board of every project, busiest first, with its health and current phase. ⌘F finds one.
- A project's scope opens with its health and plan progress above its items.

### Removed

- The Ideas and Projects tabs.

### Changed

- The `#idea` chip is gone from idea rows, since the ring says it.

## 0.17.0 — 2026-10-17

### Added

- Every tab asks "What is your focus today?" when there's no focus, and Select a `#todo` goes to Tasks › Today to pick one.
- Checking off another project's focus in All tasks offers its next one right there.

## 0.16.0 — 2026-10-17

### Added

- The panel opens where you left it: the same tab, and each tab's scope.
- Settings › Advanced › Reset panel state starts the panel over, after saying what goes and what stays. Folders, editor settings, and other settings stay.

## 0.15.0 — 2026-10-17

### Added

- Every tab leads with Today's focus card, which you can check off there too.
- Checking off a row that's its group's focus offers the next one, as checking off the card does.

### Changed

- An offered focus stays until you answer it, even between runs, and the offered item stays in its list meanwhile. ⌘Z or Reopen still takes it away.

## 0.14.1 — 2026-10-17

### Fixed

- Checking off a focus that was the last open item in its file left no card. It now offers the first open item from the top of the file.

## 0.14.0 — 2026-10-17

### Added

- Checking off the focus card offers a next focus, but never picks it for you: another `#focus` in the same group, then the next focus elsewhere (in Today and All tasks), then the next open item in its file. Make It the Focus takes it; Not Now leaves the group without one for the day.

## 0.13.4 — 2026-10-17

### Fixed

- The focus card and the "What is your focus today?" card lead with "FOCUS" in small capitals again.

## 0.13.3 — 2026-10-17

### Changed

- The panel is a little wider, 380 pt from 360, so the scope name has more room and the ⋮ lines up with the cards' right edge.
- A focus card you've opened to show where its item lives stays open between runs, per scope, until you click it closed.

## 0.13.2 — 2026-10-17

### Changed

- The header's › is gone, so "Today" and "All tasks" no longer get cut off. Hide Panel (⌘W) now leads the ⋮ menu; a double-click on the header's empty space, ⌘M, and ⌘W still hide the panel.

### Fixed

- The panel no longer stays in front of a full-screen app. It still follows you across desktops.

## 0.13.0 — 2026-10-17

### Added

- Four ways to hide the panel, none of which quits: a › at the header's screen-edge end, a double-click on the header's empty space, ⌘M, and ⌘W. ⌘W still closes Settings or About when one is in front.

### Changed

- Today and All tasks lead with a focus set today, from the app or typed in an editor, ahead of yesterday's focus.

### Fixed

- A vault named like a project was missing from the Tasks scope menu. Names two scopes share are now told apart: a vault by "(vault)", and any still alike by their folder ("app (projects/work)").

## 0.12.2 — 2026-10-17

### Fixed

- A second ⌘F puts search away, as Esc does.

## 0.12.1 — 2026-10-17

### Changed

- While you pick a focus, the card's Cancel is dimmed rather than green, since cancelling is never the main choice.

## 0.12.0 — 2026-10-17

### Added

- Each project and vault has its own focus card. Focus or Move Focus replaces only that group's focus, still asking first. With several `#focus` items, the card shows the highest priority, then the most recently changed.
- Today and All tasks lead with one focus: yesterday's while it's still open, then by priority, then the group changed most recently.
- A `### heading #focus` makes every item under it a focus item. Moving focus away from one takes `#focus` off the heading.
- With no focus, the card asks "What is your focus today?", at most once a day per scope. Later puts it away until tomorrow; Select a `#todo` makes the next task you click the focus.
- Vaults get their own entries in the Tasks scope menu, after the projects.

### Changed

- Rows show the `#focus` chip again, since the card shows only one of a group's focus items.

## 0.11.4 — 2026-10-16

### Changed

- A section heading ends with a → that opens its file, in place of the file's path. Click the heading to show the path underneath; click again to hide it.

## 0.11.3 — 2026-10-16

### Changed

- An Obsidian vault inside a granted folder gets its own group in Tasks, named after its folder. Items outside every project and vault still group under the granted folder's name.

## 0.11.2 — 2026-10-16

### Changed

- About's blurb now says what Space Command reads: "your notes, plans, and TODO lists".

## 0.11.1 — 2026-10-16

### Fixed

- A left-click on the menu bar mark goes to the panel again: it shows it, brings it forward when it's covered, or puts it away when it's in front. A right-click opens the app's menu.

## 0.11.0 — 2026-10-16

### Removed

- The tray popover, for now. It comes back later.

### Changed

- A left-click on the menu bar mark opens the same menu as a right-click: About Space Command, Settings…, Show Panel, and Quit Space Command. Show Panel opens the panel, or brings it forward when it's covered.

## 0.10.1 — 2026-10-16

### Fixed

- Adding a folder that was already watched could add it twice, so every item in it showed twice.

## 0.10.0 — 2026-10-16

### Added

- Today shows your real items: your focus, every `#p0` and `#p1`, and items in files changed today or yesterday, grouped by project. Snoozed items stay out. With nothing to show, it says "Nothing for today."

## 0.9.1 — 2026-10-16

### Fixed

- The panel no longer stays above every other window. It comes to the front when shown, then other windows can cover it. Clicking the menu bar mark brings a covered panel forward, or puts it away when it's in front.

## 0.9.0 — 2026-10-16

### Added

- The Tasks tab shows real items from your folders, in All tasks or one project, picked from the title. Items group by project, with the health dot, in sections by heading. Snoozed items, ideas, and finished items stay out.
- The box completes or reopens an item in its file. Items finished here stay, struck through, until you leave the view. ⌘Z undoes the last change.
- The right-click menu sets priority, snoozes, focuses, and opens the item in its editor at its line, in another app, or in the Finder. Clicking a row opens it at its line.
- The focus card leads the list; click it to see where the item lives. Moving focus asks first, and ⌘Z undoes it.
- A change that can't be written says why on its row, with Open when that helps. One left half done shows a card with Keep File and Restore Original.

### Changed

- About's Changelog and Privacy links go to space-command.ca.

## 0.8.6 — 2026-10-16

### Changed

- About gets its full layout: the mark, name, and version (click to copy), the blurb, What's New, Website and Changelog links, Acknowledgements, and the copyright line.

## 0.8.5 — 2026-10-16

### Fixed

- The panel's ⋮ opened an empty menu, and the ␣⌘ badge didn't open About.
- About now opens in front of other apps' windows and takes the keyboard.
- Menus from the ⋮ and the title flickered closed on the first click, and the app's menu could close as it opened.
- The ⋮ and the badge fired twice per click.

### Changed

- The ⋮'s menu lines up with its right edge.

## 0.8.4 — 2026-10-16

### Fixed

- ⌘Q didn't quit the app.
- The Settings window was titled "Untitled" instead of with its tab.

### Changed

- Smaller changes: the note about signed updates sits under the version in Settings › General, and the header's ⋮ has no hover highlight.

## 0.8.3 — 2026-10-16

### Fixed

- While a folder inside another watched folder is unavailable, its files no longer drop out of Space Command. They come back under it when it's available again.

## 0.8.2 — 2026-10-16

### Fixed

- A folder added inside another watched folder had its items listed twice. It stays its own folder, so a submodule or microsite can be managed on its own.

## 0.8.1 — 2026-10-16

### Changed

- In an Xcode project or Swift package, only source files open in Xcode. Scripts, YAML, TOML, JSON, and the rest open in your code editor, as Markdown already did.

## 0.8.0 — 2026-10-16

### Added

- Files open in the editor that fits where they live, at the item's line when it can: the folder's `.spacecommand.toml` (`editor = "zed"`), Obsidian for a vault, Xcode for an Xcode project, VS Code or JetBrains for their projects, then your editors from Settings.
- Support for VS Code, Cursor, Windsurf, VSCodium, Zed, BBEdit, Nova, Xcode, Obsidian, iA Writer, Typora, MarkEdit, and JetBrains IDEs.
- Settings › Open In: the code editor (marked Detected until you pick one), the Markdown editor, and Vault Markdown opens in Obsidian.

## 0.7.0 — 2026-10-16

### Added

- Settings, with General, Folders, and Advanced tabs.
- Folders lists the watched folders and what each holds: projects, a vault, skipped symlinked folders, files not downloaded, and problems in its `.spacecommand.toml`. + or a drop adds folders; − stops watching one, leaving its files alone.
- General: Launch at login, Appearance, the date format, the Health thresholds, and Updates.
- Advanced: folders ignored everywhere, Honour `.gitignore`, and Rebuild Index.
- Space Command scans and watches your folders from launch.

## 0.6.11 — 2026-10-16

### Changed

- The tray's header says Today beside the ␣⌘ mark.

## 0.6.10 — 2026-10-16

### Changed

- Clicking the ␣⌘ mark in the panel's or the tray's header opens About.
- The panel and the tray are never open together: Show Panel closes the tray first.

## 0.6.9 — 2026-10-16

### Changed

- The tabs and the ⋮ in the panel's header are evenly spaced, leaving more room for the title.

## 0.6.8 — 2026-10-16

### Changed

- About has no title bar buttons, and closes on Esc, ⌘W, or a click outside it.

## 0.6.7 — 2026-10-16

### Changed

- Smaller changes: the header's ⋮ sits closer to the tabs, and About gets the site's colour stripe across its top and a "Built in Canada 🇨🇦" line.

## 0.6.6 — 2026-10-16

### Changed

- The cog in the panel's and the tray's headers is now a quieter ⋮, and opens the same menu. The lines either side of Clipboard are gone.

## 0.6.5 — 2026-10-16

### Changed

- The app's menu is reordered: About Space Command, Settings…, Show Panel, then Quit Space Command last.

## 0.6.4 — 2026-10-16

### Fixed

- A tag chip that wrapped onto its own line squashed that line.
- The suggestion card's dashed edge shifted as it opened.

## 0.6.3 — 2026-10-16

### Changed

- A cog at the end of the panel's header, and in a slim header on the tray, opens the same menu as right-clicking the menu bar mark.
- Show Panel in that menu only shows the panel; it no longer hides it when it's already open.

## 0.6.2 — 2026-10-16

### Changed

- With the panel open, clicking the menu bar mark puts it away instead of opening the tray. The next click opens the tray.

## 0.6.0 — 2026-10-16

### Added

- The panel's header: the mark, the title as the scope menu, and the tabs (Tasks, Ideas, Posts, Projects, then Clipboard). Each tab remembers its scope. ⌘1 and ⌘2 pick the first two options.
- Search, hidden until ⌘F: it slides in under the header, and Esc puts it away. It doesn't filter anything yet.

## 0.5.1 — 2026-10-16

### Changed

- The menu bar mark is a little smaller, with ␣ closer to ⌘.

## 0.5.0 — 2026-10-16

### Added

- The panel: it floats at the full height of the left or right screen edge, and docks to the other edge when you drag it there; the edge is remembered. Show Panel in the menu bar item's right-click menu opens it.
- An empty tray popover, opened with a left-click on the menu bar item.
- The colours and type, in dark and light.

## 0.4.0 — 2026-10-16

### Added

- The first app: the ␣⌘ mark in the menu bar, with a menu holding About, Settings…, and Quit. Settings and About are placeholders for now.

