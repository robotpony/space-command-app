# Space Command for Obsidian

Space Command for Obsidian is a plugin for writing tasks, ideas, and principles in Obsidian, with the same tag rules Space Command reads. It suggests tags, dates, and handles as you type, keeps a checkbox and its tag in step, and adds commands for tags, for blocks under tagged headings, and for moving lines between notes. It also switches to Space Command at the line you're on, and back.

**You don't need it.** Space Command reads your vaults the same way with or without the plugin, and Obsidian stays an ordinary editor for your notes. The plugin is handy if you write tasks in Obsidian: fewer tags to type, fewer to get wrong, and notes that open at the right line.

The plugin doesn't scan your vault or keep a list of tasks. It only writes when you act in the editor, never in the background.

You need Obsidian 1.14 or later, on a Mac.

## Download

[Download Space Command for Obsidian 1.4.5](/help/downloads/space-command-obsidian-1.4.5.zip) (zip, 35 KB)

Its SHA-256 checksum is `f42cb9a6b7002e7f51c990ec98cac28223677ef4b57f932bca2c0cb5ef299667`.

## Install the plugin

To install it:

1. Download the zip above.
2. Unzip it. You get a `space-command` folder holding `main.js`, `manifest.json`, and `styles.css`.
3. Move that folder into your vault's `.obsidian/plugins/` folder.
4. In Obsidian, open **Settings › Community plugins**.
5. If Obsidian asks, click **Turn on community plugins**.
6. If the plugin isn't listed under **Installed plugins**, click the reload button beside that heading.
7. Turn on **␣⌘ Space Command for Obsidian**.

The `.obsidian` folder is hidden in Finder. Press <kbd>⇧⌘.</kbd> to show it.

## Writing tasks

The plugin uses Space Command's tags (see [Tasks and ideas](tasks.md) for all of them). Put one on any line:

```
- [ ] Review the API spec #todo
- [ ] Ship the release notes #todo #focus #p1
A lighter onboarding flow for repeat users #idea
Prefer plain text over clever formats #principle
```

To tag a group of tasks once, tag the heading. Every list item under it, up to the next heading, belongs to it:

```
### Standup notes #todos
- [ ] Check the token refresh logic @sam #p1
- [ ] Write a regression test once the fix lands
```

Press <kbd>Return</kbd> at the end of a tagged heading to start a checklist item under it.

A priority or `#snooze` on a heading covers every item in its section that doesn't have its own:

```
### Before the trip #todos #p1
- [ ] Renew the passport
- [ ] Book the kennel #p0
```

The passport is `#p1`, and the kennel keeps its own `#p0`. Sort and the progress count read them that way.

### A whole note

To make a whole note a list, tag its `#` title, or put the tag on a line of its own:

```
# Groceries #todo

- [ ] Flour
- [ ] Butter
TODO pick up the starter from Sam
- Notes from last week
```

`#todo`, `#idea`, or `#principle` this way makes every checkbox line in the note an item, and every line starting `TODO`. Plain bullets, like "Notes from last week", aren't items, and nor is the title. A `##` or deeper heading in the note still works as a tagged heading.

`#p0`–`#p4` and `#snooze` on the title, or on a line of only tags, cover every item in the note without its own. Before 1.4.0, a tag on the `#` title opened a list under it, as a heading does.

### Lists to sort

`#triage` on a heading, on the `#` title, or on a line of its own marks a list to sort in Space Command, with Plan, Later, and Drop (see [Triage lists](triage.md)). The plugin offers the tag as you type, shows it on an Oak chip, and starts a plain bullet when you press <kbd>Return</kbd> on a `#triage` heading. It doesn't sort: the box and the tag commands leave those lines alone, unless a line carries its own `#todo`. `PLAN.md` and the other task files don't read `#triage`.

### Quick Add

Press <kbd>⇧⌘A</kbd> on an empty line to start a task:

```
- [ ] #todo
```

On a line with text, it adds `#todo` to the end instead.

## Ticking a box

Click a task's box and its tag changes with it, the way Space Command writes it:

| Before | After |
| --- | --- |
| `- [ ] Review the API spec #todo` | `- [x] Review the API spec #todone` |
| `- [ ] Pack for the trip #todos` | `- [x] Pack for the trip #todones` |
| `- [ ] Call the bank #TODO` | `- [x] Call the bank #TODONE` |

- A box under a tagged heading only ticks. The heading carries the tag, so there's nothing else to change.
- A box with no tag in a well-known task file, such as `TODO.md`, `PLAN.md`, `BUGS.md`, or `TESTING.md`, only ticks too, and **Mark done / reopen** works on it, as in Space Command.
- Unticking a box reverses it, `#todone` back to `#todo`.
- No date is stamped.
- The box and the tag change in one edit, so <kbd>⌘Z</kbd> takes back both.

Ideas and principles are finished by striking them through. **Mark done / reopen** does that for you (see [Tag commands](#tag-commands)).

## Suggestions as you type

### `/` at the start of a line

| Type | You get |
| --- | --- |
| `/todo` | `- [ ] #todo` |
| `/todos` | A `## TODOs #todos` heading, with an item under it |
| `/idea` | `- [ ] #idea` |
| `/ideas` | A `## Ideas #ideas` heading, with an item under it |
| `/today`, `/tomorrow` | The date |
| `/callout` | A callout, after you pick its kind (Note, Tip, Warning, Bug, and others) |

### `@` anywhere

| Type | You get |
| --- | --- |
| `@today` (or `@date`) | Today's date, such as "Tuesday, July 10th" |
| `@tomorrow`, `@yesterday` | That day's date |
| `@me` | Your own handle, from your [team note](#team-note) |
| `@` and a name | Handles from your team note, then ones already used on tasks in the vault |

A handle that isn't in your team note yet offers **Add @handle to team**. An email address, or `@2026-10-17`, isn't read as a handle.

To change how dates are written:

1. Open **Settings › ␣⌘ Space Command for Obsidian**.
2. Under **Editor**, pick an **Insert date format**, such as "2026-07-10" or "Tue, Jul 10".

**Custom…** takes any [moment.js format](https://momentjs.com/docs/#/displaying/format/).

### `#` at the start of a line or after a space

Space Command's tags come first, each with a short hint, such as "priority" or "snooze". The other tags in your vault follow, most used first.

In Live Preview and Reading view, priority, idea, triage, and snooze tags are coloured as they are in Space Command.

## Tag commands

Right-click in a note, or use the command palette (<kbd>⌘P</kbd>). Each command works on:

- The line at the cursor.
- Every task or idea in a selection.
- Every item under a tagged heading, when the cursor is on the heading. **Toggle focus** is the exception: it tags the heading itself (see [Focus on a block](#focus-on-a-block)). **Mark done / reopen** does nothing on a heading, and suggests **Complete all under heading** instead.

<kbd>⌘Z</kbd> takes back the whole command.

| Command | What it does |
| --- | --- |
| **Mark done / reopen** | Completes or reopens a task. Strikes an idea or principle through, or un-strikes it, and a `TODO` line with no box too |
| **Toggle focus** | Adds or removes `#focus` |
| **Toggle snooze** | Adds `#snooze`, or removes every snooze tag (`#snooze`, `#snoozed`, and `#future`) |
| **Priority › P0–P4** | Sets the line's priority, replacing any it had |
| **Remove priority** | Removes `#p0`–`#p4` |
| **Make task from idea** | `#idea` becomes `#todo`, and `#ideas` becomes `#todos` |
| **Convert to tasks** | Turns plain lines or bullets into tasks |
| **Tidy tags** | Puts the tags at the end of the line in order and drops repeats |

New tags go at the end of the line. Tags already there are changed where they are.

### Focus on a block

With the cursor on a tagged heading that has items under it, **Toggle focus** adds or removes `#focus` on the heading:

```
### Launch prep #todos #focus
- [ ] Fix the crash on open #p0
- [ ] Write the release notes
```

The whole block is then the focus, and items drop out of it as you finish them. Before 1.3.0, it tagged each item line instead.

For example, **Convert to tasks** on these lines:

```
Book the venue
- Send the invites
```

gives:

```
- [ ] Book the venue #todo
- [ ] Send the invites #todo
```

Under a tagged heading, they become plain `- [ ]` items instead, since the heading carries the tag.

**Tidy tags** orders them by kind, priority, focus or snooze, projects, then handles:

| Before | After |
| --- | --- |
| `Fix the login bug #app #p1 @dana #todo #p1` | `Fix the login bug #todo #p1 #app @dana` |

Tags inside the sentence, or in backticks, stay where they are.

## Blocks under a heading

A tagged heading and the lines under it make a block. Here the `2/5` is the plugin's progress count, shown beside the heading, not text in the file:

```
### Launch prep #todos  2/5
- [x] Book the domain
- [ ] Fix the crash on open #p0
- [ ] Write the release notes #focus
- [x] Pick a name
- [ ] Draft the blog post
- [ ] A dark icon, maybe #idea
```

### Progress

In Live Preview, the heading shows how many of its tasks are done, such as `2/5`. Ideas and snoozed tasks don't count.

### Sort

To sort a block, click the sort button beside its heading, or run **Sort block at cursor**. The items go in this order:

1. Open tasks before done ones.
2. Then `#focus`.
3. Then `#p0` to `#p4`.
4. Then tasks with no priority.
5. Then snoozed tasks.

The block above sorts to:

```
### Launch prep #todos  2/5
- [ ] Write the release notes #focus
- [ ] Fix the crash on open #p0
- [ ] Draft the blog post
- [ ] A dark icon, maybe #idea
- [x] Book the domain
- [x] Pick a name
```

Sub-items move with their parent. Sorting only happens when you ask.

In Space Command's task files, such as `PLAN.md`, `TODO.md`, `BUGS.md`, and `TESTING.md`, any heading with checkboxes under it gets the sort button, tag or not.

### Complete all under heading

**Complete all under heading** ticks every open task in the block. Ideas and principles are left alone.

### Move TODO to another file

**Move TODO to another file** moves a task, with its sub-items, or a whole tagged block, to the end of a note you pick. Nothing is left behind.

A line moved out from under a tagged heading takes the heading's tag with it, so it's still a task. Moving `- [ ] Draft the blog post` out of the block above writes this in the other note:

```
- [ ] Draft the blog post #todos
```

## Switching between the apps

To show the task under your cursor in Space Command, do one of these:

- Right-click and choose **Open in Space Command**.
- Run **Open in Space Command** from the command palette.
- Click its icon in the ribbon, once you've turned that on in the plugin's settings.

Going the other way, when Space Command opens a note in Obsidian, the plugin lands on the item's line and flashes it. It finds the item even if it has moved a few lines since Space Command last read the file.

Without the plugin, or with one too old, Obsidian opens the note at its top. The first time that happens, a card at the top of Tasks or Posts suggests the plugin, with **Not Now** and **Get Plugin**. Either one puts the card away for good, until **Settings › Advanced › Reset the panel** brings it back.

Neither direction writes anything. If you don't use Space Command, turn off **Show Open in Space Command** in the plugin's settings to hide the command and menu item.

### Check which vaults have it

**Settings › Integrations › Space Command for Obsidian**, in Space Command, shows where the plugin is on:

| It reads | Which means |
| --- | --- |
| ● On | The plugin is on in your vaults. Point at the dot for how many, such as "2 vaults" |
| ● Update available | One of them has a version too old to open notes at their line. The dot's tooltip says how many need it |
| ○ Not installed | None of your vaults has it on |

**Get Plugin…** opens this page, as **Update…** does when one needs the update. Once it's current, the button is **Learn More…**. Space Command only reads your vaults to fill in this row. It never installs or updates the plugin for you.

## Team note

The `@` suggestions come from a note listing your team, `team.md` by default:

```
- @bruce — Bruce Alderson (me)
- @sam — Sam Ortiz
- @dana — Dana Park
```

Mark yourself with `(me)`. That's who `@me` means.

The plugin reads the note when Obsidian opens and whenever you edit it. It writes to it only when you ask:

- **Add @handle to team**, in the `@` suggestions, adds one handle.
- **Update team note**, from the command palette, adds every handle used on a task in the vault that isn't listed yet.

To start one:

1. Open **Settings › ␣⌘ Space Command for Obsidian**.
2. Under **Team**, click **Create team file**.

It makes a starter note with your username. To keep it somewhere else, set **Team file path**.

## Other features

### Tab lock

Tab lock adds a padlock to Obsidian's tab headers. A locked tab opens the links you click in a new tab, so the note you're reading stays put. Turn it on with **Show tab lock buttons**, under **Editor** in the plugin's settings.

### Title links in a Hugo site

If your vault is a Hugo site whose pages link by title, the plugin finds each page by the `title` in its front matter. A link like this:

```
[[Cherry tomato and garlic spaghetti]]
```

opens `cherry-tomato-and-garlic-spaghetti.md`, and hover previews, backlinks, and the graph follow it too. Your files aren't changed. Turn it off with **Resolve wiki links by page title**.

### Site links in a Hugo site

Pages in a Hugo site often link by the path the site serves them at:

```
[a post](/blog/2025/a-post/)
```

The plugin opens the page Hugo builds at that path. It finds the page from its folder and file name, a bundle's folder, its `slug`, `url` or `aliases`, or a file under `static/`. If no page builds there, clicking the link shows a notice instead of making an empty note. Your files aren't changed. Turn it off with **Resolve site links**.

Custom `[permalinks]` in the site's config aren't read, so a link that relies on one shows the notice.

### Help note

**Settings › ␣⌘ Space Command for Obsidian › Help › Create help note** makes `Space Command Help.md` in your vault, a note of live examples to try. It's made only when you ask, and never rewritten.

## Commands

Every command is in the command palette (<kbd>⌘P</kbd>):

- **Quick Add TODO** (<kbd>⇧⌘A</kbd>)
- **Mark done / reopen**
- **Toggle focus**
- **Toggle snooze**
- **Set priority: P0** to **P4**
- **Remove priority**
- **Make task from idea**
- **Convert to tasks**
- **Tidy tags**
- **Complete all under heading**
- **Sort block at cursor**
- **Move TODO to another file**
- **Open in Space Command**
- **Update team note**

Only Quick Add has a key to start with. To give another one a key:

1. Open Obsidian's **Settings › Hotkeys**.
2. Search for "Space Command".
3. Click the + beside the command, and press the keys.

## Settings

| Section | Setting | Starts as |
| --- | --- | --- |
| Editor | Insert date format | `dddd, MMMM Do` ("Tuesday, July 10th") |
| Editor | Show tab lock buttons | Off |
| Editor | Resolve wiki links by page title | On |
| Editor | Resolve site links | On |
| Space Command | Show Open in Space Command | On |
| Space Command | Ribbon icon | Off |
| Team | Team file path | `team.md` |
