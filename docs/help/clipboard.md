# Clipboard

**Text and images copied to the clipboard show here, on any tab, while the panel is open.** The Clipboard tab doesn't need to be the one in front, but the panel must be showing. Copies made while the panel is hidden aren't listed, except the last one, which shows when you open the panel.

To keep every copy, with the panel open or closed:

1. Allow access (see below).
2. Open **Settings › Clipboard**.
3. Turn on **Keep copies while the panel is closed**.

Without Allow, nothing is watched while the panel is closed, since macOS would ask on every copy.

Today shows your latest copy in one line under the focus card. Click it to open that copy on the Clipboard tab. Turn it off with **Settings › General › Projects › Latest copy**. [Quiet](focus.md#quiet) hides it too.

The Clipboard tab keeps your last few copies and suggests a clean-up for each. Text from a terminal comes out reflowed, rich text comes out as Markdown, and any copy can become a task or a saved reference. Screenshots and images can go straight into a draft post (see [Images and files](#images-and-files)).

Copies are kept in memory only, and gone when you quit, unless you save one as a reference.

## Allowing access

macOS asks every time an app reads the clipboard, until you allow it. Space Command only appears in macOS's list after the first time it asks, so start with a copy.

To allow access:

1. Copy some text.
2. Click the copy in the Clipboard tab.
3. Answer macOS's alert.
4. Click **Open System Settings** on the card that appears.
5. In **Privacy & Security › Paste from Other Apps**, set Space Command to **Allow**.

The tab notices the change right away, with no relaunch. Until you allow it, each copy is read only when you click it. **Not Now** puts the card away.

If Space Command is set to Deny, the tab can't list what you copy, and a card says so. Click **Open System Settings** on it to change the setting.

Passwords and other concealed copies are never read.

## Cleaning up a copy

Each copy shows its first lines, its age, and, in Sage, what Space Command noticed, such as "Shell prompts" or "Hard-wrapped Markdown". Plain-text copies show in a fixed-width font, so their indents and wraps line up.

To clean up a copy:

1. Click a copy to open it.
2. Click clean-ups to turn them on or off. The suggested one is already on.
3. Check the preview. Click it to see the original. A long copy scrolls in its own box.
4. Click **Copy**, or press <kbd>⌘C</kbd>.

Nothing changes until you copy, which puts plain text, HTML, and rich text on the clipboard at once, so the copy pastes well anywhere.

| Clean-up | Does |
| --- | --- |
| **Reflow** | Joins hard-wrapped lines, starts each paragraph at the margin, and puts a blank line between paragraphs, headings, lists, quotes, and code blocks. A diagram or other line art is left alone. A list wrapped by a terminal keeps its items, nesting, and order. A terminal copy with bold in it, such as Claude Code's, reflows too |
| **Unindent** | Takes out indents, in three modes, and tidies the ends (see below) |
| **Strip prompts** | Drops a `$ `, `% `, or `> ` prompt from the start of each line |
| **Markdown** | Turns copied rich text into Markdown, links kept |
| **Plain** | Takes Markdown's marks out |
| **Smart Quotes** | Curly quotes, dashes, arrows, and ellipses, outside code |
| **Verbatim** | Keeps every character, as a fenced code block |
| **Slack** | Slack's format: bold headings, `*bold*`, `_italic_` |
| **Notion** | Makes Obsidian's links, embeds, and callouts plain, and removes Space Command's tags |
| **Clean Link** | Takes tracking parameters, such as `utm_source` or `fbclid`, out of a copied link (see [Copied links](#copied-links)) |

Markdown, Plain, and Slack are either-or. Verbatim keeps every space, so it can't be combined with Unindent, Reflow, Plain, Slack, Notion, or Smart Quotes.

### The Format chip

When a copy offers more than one of Markdown, Plain, and Slack, they share one **Format** chip, so a copy's chips fit on one line.

While no format is on, the chip shows the first one offered (Markdown, when it is). Click it to turn that format on.

While a format is on, the chip shows its name with ▾. Click it to open its menu:

- The formats, with the one in use checked.
- **Markdown Style**, while Markdown is on (see below).
- **Off**, to turn the format off.

### Unindent

Unindent is offered when a copy has an indent, blank lines at either end, or trailing spaces to take out. While it's on, the chip names its mode. Click the chip to step through the modes, then off:

| Mode | Takes out |
| --- | --- |
| **Unindent** | The indent every line shares |
| **Unindent ↳** | The indent lines 2 onward share, keeping the first line where it is, for a copy started mid-line |
| **Flush** | Every indent, so every line starts at the margin, and nested lists go flat |

Every mode also tidies the ends: it takes out blank lines before the first line and after the last, and the spaces at the end of each line. When that's all a copy needs, Space Command notices "Spaces at the ends". Verbatim still keeps every character.

The first two modes keep a list's nesting. When the first line sits at the margin and the rest are indented, as in many terminal copies, **Unindent ↳** is suggested, unless the copy starts with a list item or heading.

A copy with anything to take out opens with Unindent on. To change that, open **Settings › Clipboard**, click the ▸ beside **Unindent** under **Chips**, and turn off **On by default**. Unindent is then on only for a copy started mid-line.

**Starts at**, under the same ▸, picks the mode it opens in: **Flush** (the default, for messy terminal and editor copies), **Unindent**, or **Unindent ↳**. With Unindent picked, a copy started mid-line still starts at Unindent ↳. Services and keyboard shortcuts use the same setting.

### Markdown styles

To change how Markdown is written:

1. Turn on **Markdown**.
2. Click the chip again to open its menu.
3. Under **Markdown Style**, choose a style. The one in use is checked.

| Style | Writes |
| --- | --- |
| **Standard** | `## Heading`, `-` bullets, `*` emphasis, inline links |
| **Bold headings** | A `**Heading**` line |
| **Stars** | `*` bullets |
| **Plain links** | Plain heading lines, `_` emphasis, and links as `text (URL)` |

The style is remembered, and every clean-up that writes Markdown uses it.

A short line that's wholly bold, standing on its own, becomes a heading: one level below the copy's highest `#` heading, or `##`. **Bold headings** leaves it bold.

### Choosing the chips

Every clean-up's chip shows, by default. To hide one:

1. Open **Settings › Clipboard**.
2. Under **Chips**, uncheck the clean-up. Point at its name to see what it does.

A hidden clean-up isn't applied on the tab either, even when it would be suggested. Its Services menu item and keyboard shortcut stay as set.

## Copied links

A copy that's a single link (`http`, `https`, or `mailto`) shows the link and its host. When you open it, **Open** is the main button, with **Copy** beside it. A copy that's a single path, or a `file://` URL, to something on your Mac gets **Open** too, in the editor it would use from the Tasks tab. Nothing opens until you click.

When a link carries tracking parameters, such as `utm_source`, `fbclid`, or `gclid`, Space Command notices "Link with tracking" and turns on **Clean Link**. **Open** and **Copy** then use the cleaned link. Turn the chip off to use the link as copied.

**Settings › Clipboard › Chips** has Clean Link's checkbox and a keyboard shortcut slot. Click the ▸ beside it to edit the list of parameters it takes out. It's in the Services menu too, as **Space Command: Clean Link**.

Links in an opened copy's preview show in Sage. Hover over one and it underlines, and the pointer becomes a hand. Click one to open it in your browser. A click elsewhere on the preview still shows the original.

## Turning a copy into a task

To turn a copy into a task:

1. Click a copy to open it.
2. Click **Add as Item**. A card opens, such as "New task in starter-timer › TODO.md".
3. Edit the line. It starts as the copy on one line, with Markdown's marks taken out.
4. Pick **Task** or **Idea**.
5. To use another file, click the file's name on the card's first line and pick one.
6. Click **Add Task**, or **Add Idea**, or press <kbd>Return</kbd>.

The item goes at the top of the file, and the copy stays.

The file you used last is picked next time.

## Saving a reference

Save as Reference keeps a copy in a `REFERENCE.md`, for text you reach for often: links, snippets, a list of commands.

To save a reference:

1. Click a copy to open it.
2. Click **Save as Reference**.
3. Edit the title. It starts as the copy's first line.
4. Click **Save**, or press <kbd>Return</kbd>.

The card's faint line shows the `##` heading it adds and the file it goes to.

With a project picked, it goes to that project's `REFERENCE.md`. In All copies, it goes to the one at the top of a watched folder, such as `~/projects/REFERENCE.md`. With several folders, the first save asks which with **Choose a folder**, and remembers it.

If the file doesn't exist, the card asks before it's made, with **Create REFERENCE.md**. Each reference is a `##` section, with its clean-ups applied. Press <kbd>⌘Z</kbd> to undo the save.

To see your references, choose **Saved** in the filter bar. With a project picked, it lists the project's own, and with All, the folder's.

| To | Do this |
| --- | --- |
| Copy a reference again | Click it under **Saved**. |
| Find a reference | Search while **Saved** is chosen. It matches each reference's title and text. |
| Open `REFERENCE.md` | Click the → beside Saved. |

**Settings › Clipboard › References › Save copies to** names a different file. It's never read for tasks. **All copies save to**, under it, shows which folder All copies saves to, and changes it.

## Images and files

Screenshots and images you copy get a tile of their own, with a thumbnail. Its line says what it is ("Screenshot", or "Image" and the app it came from), with its size in pixels and bytes.

![An opened screenshot tile on Clipboard, under crumb-notes.blog's focus card: a bar chart, "Starter rise, last 7 feeds", then "2 min ago · Screenshot · 600 × 360 · 23 KB", the Half Size chip on and JPEG off, and Save to Post…, Open, Copy for Claude, and Copy.](shot:clipboard-image "A screenshot, opened.")

Click the tile to open it:

| Choice | Does |
| --- | --- |
| **Half Size** | Halves the image, as a Retina screenshot shows on screen. On by default for a screenshot |
| **JPEG** | Makes it a JPEG, smaller, for photos |
| **Save to Post…** | Saves it into a draft and copies the Markdown that shows it (see below) |
| **Open** | Opens it in Preview |
| **Copy for Claude** | Copies it where a Claude Code session can read it (see [Copy for Claude](#copy-for-claude)) |
| **Copy** | Copies it, as Half Size and JPEG make it |

Half Size and JPEG change only what's written or copied. The size in the tile's line follows them.

Files copied in Finder are kept as their paths, as in "first.txt and 1 more". An open file's tile has **Copy for Claude** and **Copy**, and an image file's has a thumbnail, Half Size, JPEG, and **Save to Post…** too. Right-click it for **Reveal in Finder** and **Copy Path**, which copies one path a line. A file that's moved or been deleted since reads "Moved or deleted", and keeps only **Copy Path**.

Images are kept on this Mac only, while their copies are listed, and gone when you quit, as other copies are. One over 20 MB isn't kept, and its tile says "Too large to keep". To keep images out of the list altogether, turn off **Settings › Clipboard › Copies › Keep images**.

### Saving an image to a post

To put an image in a draft:

1. Open the image's tile.
2. Click **Save to Post…**.
3. Check the draft on the card's first line, "Save to <post>". With more than one draft, click it to pick another: they're newest first, with your focus leading.
4. Type alt text, if you like, and change the file name if you want another.
5. Click **Save to Post**, or press <kbd>Return</kbd>.

![The same screenshot tile with its Save to Post card open: "Save to What a starter actually is", an Alt text field reading "What the image shows (optional)", the File name what-a-starter-actually-is-1, and the line "Saves static/images/what-a-starter-actually-is/what-a-starter-actually-is-1.png, since this post is a single file, and copies ![](/images/what-a-starter-actually-is/what-a-starter-actually-is-1.png). ⌘Z removes the file.", then Cancel beside Save to Post.](shot:clipboard-save-to-post "Save to Post, naming the file before it writes.")

The line under the fields names the file before anything is written, and the Markdown it copies, as in "Saves static/images/rye-week/rye-week-1.png, where the site's posts keep theirs, and copies ![…](/images/rye-week/rye-week-1.png). ⌘Z removes the file." Once saved, the tile reads "✓ in <post>", and the Markdown arrives as your next copy, ready to paste. Press <kbd>⌘Z</kbd> to take the save back.

**Save to Post…** shows while a site has a draft to save to: any site in **All copies**, or the picked project's sites.

The image goes where the site's own posts keep theirs, read from its newest posts' image links. With nothing to learn from, each system has its own place:

| System | The image goes |
| --- | --- |
| **Hugo** | Beside a page bundle's `index.md`, or in `static/images/<post>/` for a single-file post |
| **Jekyll** | `assets/images/<post>/` |
| **Hexo** | In the post's own folder, when the site keeps assets with each post, or else `source/images/<post>/` |
| **Eleventy** and a Markdown blog | `images/<post>/`, beside the post |
| **Astro** | Beside the post, in its collection's folder |

To set the place yourself, use **Images** on the site's page in **Settings › Sites** (see [Site settings](posts.md#site-settings)).

On a Hugo site of page bundles, saving to a single-file post offers **Folder post**, ticked: `on-notebooks.md` becomes `on-notebooks/index.md`, with the image beside it. One <kbd>⌘Z</kbd> puts both back. Untick it to save the image in `static/images/<post>/` instead.

Save to Post never uploads an image or runs a site's own scripts.

### Copy for Claude

A Claude Code session can't open files on your Desktop, or in Documents or Downloads, so a path you paste from there fails. **Copy for Claude** copies the file, or the image as Half Size and JPEG make it, to `/tmp/space-command/` under a plain name, such as `screenshot-2026-11-07-1425.png`, and puts that path on the clipboard. Paste it into the session.

With several files, each is copied, and the clipboard gets one path a line. Nothing is written in your own folders, and the copies are cleared a day after you make them. It's on the right-click menu too, under **Copy**.

Copy for Claude is in the direct download only.

## Answering questions

A Claude session, or anything else, can ask you numbered questions. Copy the list, and you can answer it on the Clipboard tab, then paste your answers back. [Space Command for Claude Code](claude-code.md), a plugin, copies a session's questions for you, with the **␣⌘ Questions** line on top.

A list of things to sort into your plan, rather than questions, starts `␣⌘ Triage` instead (see [Triage lists](triage.md)).

![A list of questions with Yes and No chips, lettered options, a recommended one already picked, a note field open beside the chips, and Copy, Send to Session, and Copy Answers under them](shot:clipboard-qa)

A copy counts as a question list when either is true:

- Its first line starts with **␣⌘ Questions**, the marker a session can put at the top.
- At least two of its numbered lines hold a question mark.

Such a copy is noticed as "Questions" and offers the **Q&A** chip. With the marker, Q&A is already on, and the copy gets a Terracotta dot beside its age until you open it. The Clipboard tab's icon carries the dot too, while any such copy is unopened. [Quiet](focus.md#quiet) hides both.

A list copied from a terminal reads too: the indent its lines share is taken off, and a wrapped line joins the question above it. That holds when your selection starts partway through a paragraph, with its first line at the margin and the rest indented.

Q&A changes nothing in the copy. It shows each question with its number, and chips for a quick answer where the question's shape is clear:

| The question | Chips |
| --- | --- |
| Lettered options, "(A) … or (B)?" | **A** · **B**, plus **C** and **D** when named |
| "yes/no", or asked with Is, Should, Can, Will and the like | **Yes** · **No** |
| A short choice at the end, "tabs or spaces?" | One chip per option, in its own words |

A recommended option ("(B, recommended)", "(A) Keep it (recommended)", "I recommend A") starts picked, with a Sage outline, so you can see it was the suggestion. Pick another, or click it to clear it. A question with no clear shape gets an answer field instead.

To answer:

1. Click a chip for each question you can answer quickly.
2. To add words, click the pencil button at the end of the chips. It opens into a note field. Press <kbd>Return</kbd> or click elsewhere to close it. The pencil fills in once it holds a note.
3. Click **Copy Answers**, or press <kbd>⌘C</kbd>.
4. Paste into the session.

Copy Answers writes one line per answered question, in the list's own numbering, such as `3. yes` or `4. B, but keep the hint`, and skips the ones you left. It isn't listed as a new copy. Answers stay with their copy until you remove it.

### Sending answers to the session

A copy with a **␣⌘ Questions** line also has **Send to Session**, beside **Copy Answers**. With Space Command for Claude Code 0.3.0 or later, it hands your answers to the session that asked, so there's nothing to paste. The button is greyed until you've answered something, and on a copy that doesn't say which project or folder it came from.

The session reads them with your next prompt to it, or when it starts or resumes. They don't reach an idle session by themselves. The button reads **Waiting for Session**, then **Session Has Them**. Change an answer and it offers **Send to Session** again; answers the session hasn't read yet are replaced.

If the button stays on **Waiting for Session**:

- The session hasn't had a prompt yet. Send it one.
- The plugin may not be on. **Settings › Integrations** shows whether it's installed, and **Copy Answers** still works without it.
- The session may be gone. Answers nobody reads are removed after a week.

The session is found by the sender on the ␣⌘ line, in that copy's Git folder. A session with no name is found by its folder's name. A list you turned **Q&A** on for yourself has no ␣⌘ line, so it has no button. After a relaunch the button starts over, though answers already sent still reach the session.

## Choosing what shows

The filter bar, under the header, holds search and the tab's choices. Each choice is an icon, and only the one that's on is named; point at the others for their names:

| Choice | Shows |
| --- | --- |
| **All** | Every copy for the pick |
| **Q&A** | Copies with questions (see [Answering questions](#answering-questions)), and lists to sort (see [Triage lists](triage.md)) |
| **Links** | Copied links, and paths to files that exist |
| **Saved** | Your saved references (see [Saving a reference](#saving-a-reference)) |

Anything but **All** shows in the title, as in "All copies · Links".

To search, click the magnifier, or press <kbd>⌘F</kbd>. Search matches a copy's text, and on **Saved**, each reference's title and text. See [Search and the filter bar](keys.md#search-and-the-filter-bar) for the keys, and how to hide the bar.

## Agent maps

With the [Space Command for Claude Code](claude-code.md) plugin, run `/space-command:agent-map` in any Claude Code session, and it copies a map of the sessions running on your Mac: who each one is, what it works on, and who it hands work to. The copy lands in All copies as "15 sessions in 9 places", marked Agents.

Open it to see each place with its sessions under it: a coloured dot, the session's name and role, what it works on, and the sessions it sends work to. **Copy** writes the text as it came.

To keep a map past quitting, click **Save as Reference**. Saving a newer map replaces the old one in the file, in its place, so the file keeps only the latest.

## Copies by project

The Clipboard tab shows the copies of the project picked in the title, or every copy with **All** (see [Picking a project](tasks.md#picking-a-project)). A project with none says so: "No copies from starter-timer."

A copy made while the panel is open belongs to the project picked when it's made, on whichever tab is open. On Posts, a post's detail files it under its site's project. A site that isn't a project files under the project it sits inside. With **All** picked, it goes to **All copies** only.

**Copy**, on a task's, heading's, project's, or post's right-click menu, files its copy under that item's project, whatever's in view (see [Copying from a menu](tasks.md#copying-from-a-menu)).

With the panel closed, only a ␣⌘ line or an app's tag places a copy (see [Naming a copy's place](#naming-a-copys-place)). Any other copy goes to **All copies** only, as does one that waits for [access](#allowing-access) while the panel is closed. Every copy shows in **All copies** too.

## Naming a copy's place

A copy can say where it belongs, so a script, a Claude session, or another tool can file it without your picking a project. Start it with a ␣⌘ line:

```
␣⌘ Copy · in w42

The paragraph to file under w42.
```

The line is `␣⌘`, then the kind, then any of a sender, a date, and `in <scope>`, each after " · ", with `in` last:

| Line | Means |
| --- | --- |
| `␣⌘ Copy · in w42` | A plain copy, filed under w42 |
| `␣⌘ Questions · commander · 2026-10-23 · in w42` | A question list (see [Answering questions](#answering-questions)), from the commander, filed under w42 |
| `␣⌘ Triage · commander · 2026-10-29 · in w42` | A list to sort (see [Triage lists](triage.md)), with a `# Title` line under it |

The scope is either:

- A name as the picker or Posts shows it, in any case, such as `w42`, or a project's folder name or earlier name (see [Earlier names](projects.md#earlier-names)).
- A folder's path, such as `~/projects/sites/w42`. It goes to the deepest project holding that folder.

A site that isn't a project has no place of its own: a copy naming it goes to the project it sits inside. Make the site a project (see [Projects](projects.md)) to give it its own.

A `␣⌘ Copy` line only files the copy. The tile doesn't show it, and **Copy** leaves it out, along with the blank lines after it. A `␣⌘ Questions` line stays, as it always has.

From a script, in Terminal:

```
printf '␣⌘ Copy · in w42\n\nThe paragraph to file.\n' | pbcopy
```

If the scope matches nothing, the copy goes to **All copies** only, whether the panel is open or closed, never to the picked project. Its tile ends its date line with " · in w42?" in Dim. Nothing is made for the name.

### For apps

An app can put a `ca.space-command.scope` type on the pasteboard instead, holding a folder's path. It means what a path after `in` means, and what's pasted doesn't change.

Space Command's own copies carry it: a tile's **Copy**, **Copy Answers**, and a saved reference, so they stay with the project they came from. The Services and keyboard shortcuts don't.

When a copy has more than one, the pasteboard's type wins, then the ␣⌘ line, then the place in view, which counts only while the panel is open.

## Squashing copies

A copy leaves the Clipboard tab on its own 5 minutes after you copy it. Your newest copy, the copy that's open, questions you haven't answered yet, and a triage list with items still to sort stay. Questions copied for a project, and images and files filed under one, always stay, however old and however many copies come after them; **Squash Clipboard Copies** and **Remove** still take them.

To change how long copies stay:

1. Open **Settings › Clipboard**.
2. Under **Copies**, choose **Squash clipboard copies**:
   - **After 5 minutes** (the default)
   - **After 15 minutes**
   - **The next day**

The time counts from when you copied it. A copy that comes due while the panel is hidden goes when you next open it.

To empty the list in view sooner:

1. Click the ⋮ at the end of the panel's header.
2. Choose **Squash Clipboard Copies**.

With a project picked, that squashes the project's copies. With All, it squashes every copy.

On Today, the ⋮'s **Squash in Today** (named for the project, with one picked) takes old copies too, along with finished tasks. It keeps the same copies the delay keeps.

To remove one copy, point at it and click the trash at its top right, or right-click it and choose **Remove**. It goes at once, with no question.

The system clipboard keeps what you copied, so it still pastes, but after a squash, opening the panel again doesn't list it until you copy something new. Press <kbd>⌘Z</kbd> to bring back the last squash or removal, one step at a time, until the panel is hidden.

Every squash, including copies rolling off on their own, leaves a notice above the list for a minute, such as "Squashed 4 old copies", with **Undo** and **✕**. **Undo** brings those copies back until its minute is up, even if you hide the panel and open it again. It works as the notice for finished tasks does (see [The squash notice](tasks.md#the-squash-notice)).

## From any app

To clean up selected text in any app:

1. Select the text.
2. Choose the app's menu › **Services**.
3. Choose a clean-up, such as **Space Command: Reflow**.

The selected text changes in place. **Space Command: Unindent** uses the mode Unindent's **Starts at** picks, in **Settings › Clipboard**.

To give a clean-up a keyboard shortcut:

1. Open **Settings › Clipboard**.
2. Click the recorder beside the clean-up.
3. Press the keys you want.

The keyboard shortcut changes what's on the clipboard in place, ready to paste. None is set until you set one.

A shortcut set in **System Settings › Keyboard › Keyboard Shortcuts › Services** on an old name, **Space Command: Unwrap** or **Space Command: Smart Punctuation**, has to be set again on **Reflow** or **Smart Quotes** (since 0.79.0). Hotkeys set in Settings › Clipboard are kept.
