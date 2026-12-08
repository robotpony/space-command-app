# Posts

The Posts tab lists your writing, drafts first: the posts of every Hugo, [Jekyll, Hexo, Eleventy, and Astro](#jekyll-hexo-eleventy-and-astro) site, a [Markdown blog](#markdown-blogs)'s, a vault's notes, and a repo's docs (see [Notes and docs](#notes-and-docs)). It reads the front matter you already write, and changes a post only when you publish or unpublish it. It can also start a [new post](#new-post), and run the site's own server, to [preview](#preview) a post before it goes live.

## Which sites show

A site that's a project shows its posts straight away, while **Settings › Sites › Show posts for sites** is on (the default, also set in the welcome). Turned off, each site waits on a dashed card until you show it, as a nested site does. Space Command reads a Hugo site's config from `hugo.toml` (or `config.toml`, YAML, or JSON) at the top, and from `config/_default/`. Jekyll, Hexo, Eleventy, and Astro sites are found by their own config files (see [Finding the site](#finding-the-site)).

A site inside another project, such as a theme's example site, waits on a dashed card with that project picked on Posts, such as "**exampleSite** is a Hugo site inside fugu".

To show a nested site's posts:

1. On the Posts tab, click the title and pick the project.
2. Click the dashed card.
3. Click **Show Posts**.

To hide a site's posts:

1. Right-click the site's name.
2. Choose **Hide Posts**.

Its dashed card offers **Show Posts** again.

### Microsites as projects

To make a site inside a project, like a repo's `docs/` site or blog, a project of its own, use **Settings › Sites › Treat sites inside a project as projects**. It covers every kind of site: Hugo, Jekyll, Hexo, Eleventy, Astro, and a folder you made a [blog](#markdown-blogs). The new project is named for its place, such as "app/blog". It's on by default; turn it off to keep such sites inside their project.

Sites that are only test fixtures stay inside their project, with their dashed cards. **Never treat as sites**, folded under the switch with its count, names their folders. Click it to open the list. Their files are still read, so their tasks still show; to skip a folder's files, add it to that folder's ignored paths in **Settings › Folders**. It shows only while the switch is on, and searching Settings for it opens it. By default it holds:

- `exampleSite`, a theme's example site
- `tests/`, `test/`, `testdata/`, and `fixtures/`
- `themes/*/`, any site inside a theme

Each entry names a folder at any depth inside the project.

To add a folder, open **Never treat as sites** and click **+** under the list. To take one off, select it and click **−**.

![Settings › Sites with Never treat as sites opened under Treat sites inside a project as projects, reading 6 folders. Under it, "Folders by these names are never sites, like a theme's exampleSite." Then the list: exampleSite, tests/, test/, testdata/, fixtures/, and themes/*/, with + and − under it.](shot:settings-sites-never "Never treat as sites, opened.")

To add entries for one folder only, list them in its `.spacecommand.toml`:

```toml
not_sites = ["demo/"]
```

To make a skipped site a project after all:

1. Open **Settings › Advanced › Hidden**.
2. Find the site, marked "A test site, not a project".
3. Click **Treat as Project**.

Press <kbd>⌘Z</kbd> to take it back, or later choose **Stop Treating as Project** (see [Projects](projects.md)).

## Every site, or one

Pick **All** in the title's picker to see every site and project with writing, or pick one to see only its own (see [Picking a project](tasks.md#picking-a-project)). A project with no posts, notes, or docs says so, as in "No posts in dotfiles."

The filter bar, under the header, picks which posts show. Each choice is an icon, and only the one that's on is named; point at the others for their names. **Drafts**, **Live**, and **Published** use the marks rows carry (below):

| Choice | Shows |
| --- | --- |
| **All** | Drafts, published posts, notes, and docs |
| **Docs** | Notes and docs that aren't drafts |
| **Drafts** | Drafts not yet built into the site's `public/` folder, and notes that are drafts |
| **Live** | Drafts already built into `public/`, ready to deploy |
| **Published** | Published posts |

Drafts, Live, and Published never overlap. Anything but **All** shows in the title, as in "w42 · Drafts", and it's kept while the bar is hidden. The ⓧ at the bar's end goes back to **All**, and from **All** hides the bar; <kbd>⌘F</kbd> brings it back. A site with nothing to show says "No drafts.", "No live drafts.", or "No published posts."

| Pick | Shows |
| --- | --- |
| **All** | Each site's drafts, then its most recent posts (three), under Published. **More** opens the whole site. |
| One site | Every post: drafts, then by year, newest first |

Each row's mark shows where the post stands:

| Mark | Means |
| --- | --- |
| A hollow Sage ring | A draft |
| The Sage ring with its lower half filled | A live draft: its page is built in the site's `public/` folder, ready to deploy |
| A filled Oak dot | A published post |

Live drafts have their own heading, **Live drafts**, above **Drafts**; each heading shows only when it has posts. **Live** in the filter bar lists them alone. A live draft's detail reads **Live draft**. A local build you haven't deployed yet counts as live too, and the mark follows `public/` as it changes, so building the site updates it. Each row shows the post's section and date. A Jekyll, Hexo, Eleventy, or Astro site's build folder works the same way (see [Finding the site](#finding-the-site)).

| To | Do this |
| --- | --- |
| Jump to a year's posts, in one site | Click the year in the row of years over the list. |
| See every year, when the row is cut short | The row of years keeps to one line, newest first. Click the "…" at its end to see the rest, and "less" to fold it again. |
| Find a post by its title, section, or note | Click the magnifier in the filter bar, or press <kbd>⌘F</kbd>, then type. |

### Draft notes

A draft with a `working_on:` field in its front matter shows that note in place of its section and date, so you can see where you left it:

```
---
title: "Proofing in the cold"
draft: true
working_on: "needs the photos from Sunday"
---
```

To read notes from another field, such as `status`:

1. Open **Settings › Sites**.
2. Click the site's row, under **Site settings**.
3. Enter the field's name in **Draft note**.

The **⚙** at the right of a site's **Site info** line opens the same page (see [Site info](#site-info)).

## Notes and docs

Posts lists more than a site's posts:

- A vault, or a folder you made a project, lists its notes.
- A repo lists its `README.md` and the Markdown files in its `docs/` folder.

A note is a draft when its front matter has `working_on:` or `draft: true`, or when `#draft` is on its `#` title heading or on a line of tags. Drafts come first, with a hollow Sage ring, and the rest carry a page mark. A draft's `working_on:` note shows in place of its date, as a post's does (see [Draft notes](#draft-notes)).

| Pick | Shows |
| --- | --- |
| **All** | Each project's drafts, then its three most recent notes or docs. **More** opens the whole project. A quiet project shows only when it has a draft, or in a search. |
| One project | All of its notes or docs, under the year each last changed |

A folder of posts you make a [blog](#markdown-blogs) leaves the notes and lists as a site of its own.

![The kitchen-notes vault on Posts. Under Drafts, "Proofing in the cold" with a hollow ring and its note, "needs Sunday's timings", then "Starter swap at the market", "who brings the jars". Under 2026, its other notes, each with a page mark, starting with "Weeknight meals".](shot:notes "A vault's notes, its drafts first.")

A site inside the project you picked shows on Posts with it.

| To | Do this |
| --- | --- |
| Open a note or doc in your editor | Click it. |
| Open it in another app, show it in the Finder, or copy its path | Right-click it, for **Open**, **Open With**, **Show in Finder**, and **Copy**. |

A doc that Projects [flags as out of date](projects.md#health-flags) reads "may be out of date" beside its date, with when it was last reviewed, such as "may be out of date · reviewed Oct 3rd".

## Markdown blogs

A folder of dated Markdown posts can be a blog: news, links, essays, or anything else you date. A blog lists on Posts as a Hugo site does, with its drafts first and its posts by date, and you can publish, unpublish, and start posts there. Nothing is built or deployed, so a blog has no Preview or View on site.

### Finding a blog

Space Command suggests a blog and never assumes one. When three or more of a folder's Markdown files, and over half of them, are dated, Posts shows a card such as "**news** looks like a blog", with its reason: "4 of its 5 Markdown files are dated, by date: or by their names."

A file is dated when its front matter has `date:`, or its name starts with a date, as in `2026-09-04-three-soups.md`. A file named only by its date, such as a daily note `2026-09-04.md`, isn't. A blog holds the Markdown files in its folder, plus those one level down in year folders, such as `2026/`. Folders inside a site, ignored folders, and test folders are never suggested.

| To | Do this |
| --- | --- |
| Make the folder a blog | Click **Treat as Blog** on its card. Press <kbd>⌘Z</kbd> to take it back. |
| Put the card away | Click **Not Now**. **Settings › Advanced › Hidden** lists it as "Looks like a blog", with **Show Again**. |
| Make a folder a blog without its card | In a vault, or a folder you made a project, right-click a note in the folder and choose **Treat “news” as Blog**, named for its folder. |
| Stop treating it as a blog | Right-click the blog's name and choose **Stop Treating as Blog**, or click **Stop Treating as Blog** on its page in **Settings › Sites**. Its posts go back to being notes. |

A blog inside a project gets its own group, as a Hugo site does. **Hide Posts**, on the blog's right-click menu, puts it on a dashed card with **Show Posts**: "**news** is a blog inside kitchen-notes" with its project picked, or "**news** is a blog" on **All**.

To keep a blog in a watched folder's `.spacecommand.toml`, name it by its path inside that folder:

```toml
blogs = ["kitchen-notes/news"]
```

Its page in **Settings › Sites** then reads "Kept in .spacecommand.toml", and its right-click menu shows **A Blog in .spacecommand.toml**, greyed, in place of **Stop Treating as Blog**. Take it out of the file to stop.

![The kitchen-notes vault on Posts, scrolled to its end. Under its last notes, Kitchen notes and Pantry, the blog kitchen-notes/news has its own group, with + at its right and no ▶. Under Drafts, "Starter swap at the market", "who brings the jars". Under Published, "Three soups for a cold week" (2 weeks ago), "A better pantry list" (4 weeks ago), and "The market opens Saturdays again" (Sep 25th, 2026).](shot:blog "A blog inside a vault, as a group of its own.")

### A blog's drafts and dates

A blog post is a draft when its front matter has `draft: true` or `published: false`, or when `#draft` is on its `#` title heading or on a line of tags. A `working_on:` field shows as the draft's note, as on a Hugo site (see [Draft notes](#draft-notes)), but doesn't make a post a draft.

Posts go newest first by `date:`, then by the date in the file's name, then by when the file last changed.

**Publish** takes the draft mark off, in the form the post uses:

| The post has | Publish makes it |
| --- | --- |
| `draft: true` | `draft: false` |
| `published: false` | `published: true` |
| `#draft` on its title or a tag line | The same line, without `#draft` |

It also adds `date:`, with today's date, when the post has none, making a front matter if there isn't one. **Unpublish** marks the post a draft the way the blog's other posts do, `draft: true` or `published: false`, with a front matter if it needs one. Press <kbd>⌘Z</kbd> to undo either. Publishing your focus asks first, as on a Hugo site (see [Publishing with tasks or a focus](#publishing-with-tasks-or-a-focus)).

## Jekyll, Hexo, Eleventy, and Astro

Jekyll, Hexo, Eleventy, and Astro sites list on Posts as a Hugo site does: drafts first, live drafts, the years, the filter bar, new posts, the site's details, and Preview. Space Command reads the site's files and never runs the site's own code to learn about it.

A site inside a project becomes a project of its own while **Treat sites inside a project as projects** is on, as a Hugo site does (see [Microsites as projects](#microsites-as-projects)). With it off, the site waits on a dashed card until you click **Show Posts**. A Jekyll, Hexo, Eleventy, or Astro folder on its own, outside any project, is a site on Posts but not a project; in a Git repo, the repo is a project as usual.

### Finding the site

| System | Found by | Its posts | Its drafts |
| --- | --- | --- | --- |
| **Jekyll** | `_config.yml` (or `.toml`) and a `_posts/` folder | Files in `_posts/`, or a category's `food/_posts/`, named by date, such as `2026-09-01-soup.md` | Files in `_drafts/` (a category's too), and any post with `published: false` |
| **Hexo** | `_config.yml`, with `hexo` in `package.json` | `source/_posts/` | `source/_drafts/`, and any post with `published: false` |
| **Eleventy** | `eleventy.config.js` (`.mjs`, `.cjs`) or `.eleventy.js` | The folder its data file tags `posts`, or else its one folder of dated posts | `draft: true` or `permalink: false` |
| **Astro** | `astro.config.mjs` (`.ts`, `.js`, `.mts`) | A content collection of Markdown or MDX posts, in `src/content/` | `draft: true`, when the collection's posts use it |

When an Eleventy or Astro site has several folders that could be its blog, each gets a card, as a [Markdown blog](#finding-a-blog) does, and the one you make a blog is the site's. An Astro collection's card says it's one of the site's collections. When two such folders share a name, each card says where it is, as in "notes in astro-two".

A post's date comes from its front matter's `date:` (on Astro, `pubDate:` first, written as `2022-07-08` or `Jul 08 2022`), then the date in its file's name, then when the file last changed.

A draft is a live draft once its page is in the site's build folder, and **View on site** opens the post on the live site:

| System | Build folder | Live address |
| --- | --- | --- |
| **Jekyll** | `_site/` | `url` plus `baseurl`, from the config |
| **Hexo** | `public/` | `url`, from the config |
| **Eleventy** | `_site/` | `url`, in `_data/metadata.json` |
| **Astro** | `dist/` | `site:` plus `base:`, from the config |

Astro doesn't fix where a post's page goes, so Space Command assumes `<collection>/<post>/`, as Astro's blog template has it. A site that routes its posts another way may not read Live or View on site right.

### Publishing on these sites

| System | Publish | Unpublish |
| --- | --- | --- |
| **Jekyll** | Moves the draft from `_drafts/` into `_posts/`, with today's date in its name, as `jekyll publish` does | Moves the post back to `_drafts/`, without the date in its name |
| **Hexo** | Moves the draft from `source/_drafts/` into `source/_posts/`, named as the config's `new_post_name` says, as `hexo publish` does. Its asset folder goes with it. | Moves it back to `source/_drafts/`, keeping its name |
| **Eleventy** | Takes `draft: true` off, and a `permalink: false` line out, and fills in the date when there's none | Marks it `draft: true` |
| **Astro** | Sets `draft: false`, and fills in the date when there's none | Sets `draft: true` |

A Jekyll post in a category folder stays in its category: Unpublish moves `food/_posts/` to `food/_drafts/`, and Publish moves it back. A Jekyll post held back in `_posts/` with `published: false` publishes where it is, as `published: true`.

An Astro collection whose posts have no `draft:` has no drafts: every post goes live on the next build. There, Unpublish changes nothing, and the row says "This collection has no drafts, so the next build publishes it anyway."

Press <kbd>⌘Z</kbd> to undo either, file moves included. Publishing your focus, or a draft with open tasks, asks first (see [Publishing with tasks or a focus](#publishing-with-tasks-or-a-focus)).

### New posts on these sites

| System | The new draft |
| --- | --- |
| **Jekyll** | In `_drafts/`, named from its title |
| **Hexo** | In `source/_drafts/`, from the site's `scaffolds/draft.md` when it has one |
| **Eleventy** | Beside the newest post |
| **Astro** | In the collection's folder, with every field its newest post has, so a strict schema still finds each one: the title, today's date, and the rest left empty. It gets `draft: true` only when the collection keeps drafts; otherwise the row says the post goes live on the next build. |

The line under the field names the whole path inside the site, as in "Makes src/content/blog/pantry-list.md". `hugo` never runs.

## Opening and publishing

| To | Do this |
| --- | --- |
| See a post on its own, with its tasks, note, and front matter | Click the post (see [A post on its own](#a-post-on-its-own)). ‹ comes back. |
| See a post's file | Click the post, then click its summary line. The **File** line shows its path. |
| Open a post in your editor | Double-click the post, or click it and click **Edit**. |
| Publish a draft | Click the draft, then click **Publish**, or right-click it and choose **Publish** (see [Publishing with tasks or a focus](#publishing-with-tasks-or-a-focus)). |
| Unpublish a post | Right-click the post, and choose **Unpublish**. |
| See a post on your Mac, before it's live | Click the post, then click **▶** beside its title, or right-click the post and choose **Preview** (see [Preview](#preview)). Not on a Markdown blog. |
| See a post's live page | Click the post, then click **View on site**. Not on a Markdown blog. |

On a Hugo site, **Publish** sets `draft: false` in the post's front matter, and **Unpublish** sets `draft: true`. Press <kbd>⌘Z</kbd> to undo either. A blog's posts keep their own form (see [A blog's drafts and dates](#a-blogs-drafts-and-dates)), and Jekyll's and Hexo's drafts move between folders (see [Publishing on these sites](#publishing-on-these-sites)).

**View on site** shows only when Hugo has built the post's page in the site's `public/` folder. Its address is the site's `baseURL` plus the post's path, with `slug:` replacing the last part and `url:` the whole path. A draft that's already built shows it too, and a post not built yet doesn't.

A draft's detail ends with **Focus**, **Edit**, and **Publish**. A published post's ends with **Edit**, then **View on site** once its page is built. Preview is the **▶** beside the title.

The right-click menu has **Publish** (or **Unpublish**) and, on a draft, **Focus** (**Remove Focus** on the focus), then **Edit**, **Preview**, **View on site** once the page is built, **Open With**, and **Show in Finder**, then **Copy**, which copies the post's title and its live address, or its file's path while it's a draft. The copy is filed under the site on the Clipboard tab.

## Tasks in a post

A post can hold its own tasks, written as in any note, such as `- [ ] Check the bake times #todo` or `(#todo find link)` in a sentence (see [Tasks and ideas](tasks.md#a-tagged-line)).

A draft with open tasks shows a count beside its title, such as "☐ 3". Click the post to see them in its detail: "Tasks · 3 open" heads them, grouped by their `##` sections, in the order they're written (see [A post on its own](#a-post-on-its-own)).


| To | Do this |
| --- | --- |
| Tick a task off | Click its box. |
| Open the post at the task | Click the task's words. |
| Add a task | Click the **+** beside "Tasks · N open", type it, and press <kbd>Return</kbd>. |
| Choose where it goes | Click where it goes, on the card's first line, such as "New task in What a starter actually is › Top of the post", and pick the top of the post or one of its `##` sections. |
| Make the post your focus | Click **Focus**, press <kbd>F</kbd>, or right-click it and choose **Focus**. The button then reads **Focused**, and the post carries a focus chip (see [A file as the focus](focus.md#a-file-as-the-focus)). |

A task added at the top goes after the front matter, any `#focus` line, and the draft note's comment. One added to a section goes at the section's end. The keys are Add Task's: <kbd>Return</kbd> adds it and closes the card, <kbd>⌘Return</kbd> adds it and opens another, and <kbd>Esc</kbd> cancels.

A task shows its line as written, tags and all, so `(#todo find the link)` in a sentence reads in full, with the tag as its chip in place.

### Notes to self in comments

A task inside an HTML comment never shows on your site, so it's a handy place for a note to self:

```
<!-- #todo find the photo of the jar -->
```

It lists like any other task, without the `<!--` and `-->`.

Ticking it takes it out of the post, rather than marking it `#todone`:

- A comment on a line of its own goes, line and all.
- In a longer comment, only the task's line goes, and the comment goes too once nothing's left in it.
- A comment in the middle of a sentence goes, and the sentence closes up.

<kbd>⌘Z</kbd> puts it back. A tagged line outside a comment is marked `#todone`, as in any file, and so is a task in a comment in any file that isn't a post.

### Publishing with tasks or a focus

Publishing a draft with tasks still open asks first: "3 tasks still open in this post." Click **Publish Anyway** to publish it, or **Cancel**.

Publishing the focus always asks, tasks open or not. The warning says why: "Its title has `#focus`." or "This post is the focus.", after the open tasks' line when there are any.

| Choice | Does |
| --- | --- |
| **Publish and End Focus** | Publishes the post and ends its focus, taking out a `#focus` you typed, as one change: <kbd>⌘Z</kbd> undoes both. |
| **Publish As Is** | Publishes the post and leaves its focus as it is, in case you meant it. |
| **Cancel** | Leaves the draft as it was. |

Publish from a right-click menu asks too, and opens the post's detail to ask there.

A published post lists its tasks only when it has some.

## A post on its own

Click a post to see it on its own, with its tasks and front matter. The header reads "<site> · Post", such as "w42 · Post ▾", with a long site name cut short before the " · Post", and ‹ goes back to where you were. A double-click opens the post in your editor instead, with its detail already open behind it.

When the post is your focus, holds it, or is on a site that's the focus, the focus card folds into the header, leaving a green star after the title, as in "crumb-… · Post ★" (see [Inside the focus](focus.md#inside-the-focus)).

![The post "What a starter actually is" on its own, headed "crumb-… · Post ★", the star green, since it's the focus. A raised card holds the title with Preview's ▶ at its right, then "Draft · Oct 26th · 0 of 3 done" with a bar. Below, "Tasks · 3 open" with a + groups the tasks under The guests and Feeding, each section with a →, and Focused, Edit, and Publish sit at the foot.](shot:post-detail "A post on its own.")

The card leads, with the title in full on its first line and Preview's deck at its right (see [Preview](#preview)). Under the title, one line sums up the post, such as "Draft · Nov 24th · 3 of 7 done", with a bar. Click that line to open the card:

| Row | Shows |
| --- | --- |
| **State** | Draft, Live draft, or Published |
| **Working on** | The draft note (see [Draft notes](#draft-notes)) |
| **Tasks** | How many are done, of how many |
| **Words** | The prose's word count, and its `##` sections |
| The front matter | The post's other fields, such as tags, categories, and slug |
| **Site** | **View on site**, once Hugo has built the page |
| **File** | The post's path. Click it to show the file in the Finder. |

The post's tasks follow, by section, in the order they're written.

| To | Do this |
| --- | --- |
| Open the post at a section | Click the → beside the section's name. |
| Add a task | Click **+**, type it, and press <kbd>Return</kbd>. The card's first line picks where it goes, as in [Tasks in a post](#tasks-in-a-post). |
| Find a task | Press <kbd>⌘F</kbd>, then type. |
| Make the post your focus | Click **Focus**, or press <kbd>F</kbd>. |
| See the post's menu | Right-click the header's title, for **Publish**, **Focus**, **Edit**, **Preview**, **View on site**, **Open With**, and **Show in Finder**. |

## A site's header

With one site picked, the card's header is the site's own control row.

| To | Do this |
| --- | --- |
| Open the live site, from its `baseURL` | Click the site's name. |
| Hide the site's posts | Right-click the site's name, and choose **Hide Posts**. |
| See the site's details | Click **Site info**, under the site's name. |
| Change the site's settings | Click the **⚙** at the right of **Site info**. |
| Start the site's preview server, or stop it | Click **▶** to start it, and **⏹** to stop it (see [Preview](#preview)). A blog has none. |
| See the preview server's address | Open **Site info**: it ends with a **Preview** row (see [The Preview row](#the-preview-row)). |
| Start a new post | Click **+**, always at the header's right (see [New post](#new-post)). |

Right-clicking the site's name, on its card or in the panel's header, opens the same menu: **Open in** your editor, **Open With**, **Show in Finder**, and **Open** the live site by its host, such as **Open example.com**, then **Hide Posts**. A blog's menu ends with **Stop Treating as Blog**.

### Site info

**Site info**, under the site's name, folds out the site's details. Click it again to fold them away.

| Label | Shows |
| --- | --- |
| **Folder** | The site's folder. Click its path to show it in the Finder. |
| **Config** | The site's config file. Click it to open it. Not on a Markdown blog. |
| **Content** | The content folder, only when the site keeps its posts somewhere other than its system's usual place. Click it to show it in the Finder. |
| **Live** | The live site's host, from `baseURL` or the system's own setting (see [Finding the site](#finding-the-site)), beside a dot. Click it to open the site; point at it for the full address. Not on a Markdown blog. |
| **Preview** | The preview server's address, or "Not running", with **Show Log** at its right (see [The Preview row](#the-preview-row)). Not on a Markdown blog. |

The **⚙** at the right of the **Site info** line opens the site's own page in **Settings › Sites**, where **‹**, before its name, goes back to the list.

![The crumb-notes.blog site with Site info open, under its focus card. Beside Site info, a ⚙ at the right. Under it, Folder ~/projects/crumb-notes.blog, Config hugo.toml, Live with a green dot and crumb-notes.example, and Preview with an outlined dot and Not running, with a log icon at its right. Drafts follow.](shot:site-details "Site info, folded out.")

### Site settings

**Settings › Sites** starts with the settings every site shares, in three groups: **Posts**, **Preview**, and **Sites inside projects**. Then it lists your sites under **Site settings**, one row each. A row shows the site's name and, under it, its system, such as "Hugo" or "Markdown blog".

Click a row to open the site's own page. **‹**, before the site's name, goes back to the list, as do <kbd>⌘[</kbd> and clicking **Sites** in the sidebar. To go straight to a site, search Settings for its name (<kbd>⌘F</kbd>) and choose it.

A site's page starts with a card naming its system (**Hugo**, **Jekyll**, **Hexo**, **Eleventy**, **Astro**, or **Markdown blog**) and its folder, such as "Hugo · ~/projects/crumb-notes.blog". Then it has:

| Setting | Does |
| --- | --- |
| **New posts › New posts** | On a Hugo site, how [new posts](#new-post) are laid out: **Match each section** (the default), **Folders**, or **Single files**. Under it, a summary names only the sections that differ, such as "Single files, except recipes/ (folders)". On Jekyll, Hexo, and Astro, the folder new drafts go in, such as `_drafts/` |
| **New posts › Images** | Where [Save to Post](clipboard.md#saving-an-image-to-a-post) puts the site's images. Blank follows what its posts show, or the system's default, and the note under it says which. `.` is beside the post. |
| **New posts › Draft note** | The front-matter field a draft's note comes from (`working_on`, by default; see [Draft notes](#draft-notes)). Not on a Markdown blog |
| **Preview › Command** | The site's own command for ▶. Blank runs the system's own server, and the field shows that command (see [The command](#the-command)). Not on a Markdown blog |
| **Posts › Recent** | How many of the site's published posts show with **All** picked: three. You can't change it yet. |

On Eleventy and on a blog, **New posts** reads "Beside the newest post". A blog's page ends with **Stop Treating as Blog**, under **Posts**, or "Kept in .spacecommand.toml" for a blog named there (see [Finding a blog](#finding-a-blog)).

![Settings › Sites. Its card reads "Show your sites' posts on the Posts tab, and preview them as they'll look. Learn more…". Posts, "Which sites list their posts on the Posts tab.", holds Show posts for sites, with "Off, show each site from the Posts tab." Preview, "Seeing a post as it will look, served by the site's own tools.", holds When Preview starts, set to Open the site in the background, with "Preview on a post always opens its page in front." under it. Sites inside projects, "A docs/ site or blog inside a project, as a project of its own.", holds Treat sites inside a project as projects, with Never treat as sites folded under it, reading 6 folders. Site settings lists five sites, each with its kind under its name and a › at its end: crumb-notes.blog (Hugo), sourdough-book/companion (Astro), sourdough-book/site (Jekyll), starter-timer/blog (Hexo), and starter-timer/docs (Eleventy).](shot:settings-sites "Settings › Sites, with a row for each site.")

![crumb-notes.blog's page in Settings › Sites, with ‹ › before its name. Its card reads Hugo · ~/projects/crumb-notes.blog. Under New posts, New posts is set to Match each section with "Single files everywhere" under it, Images is blank, showing /images/<slug>, with "Where Save to Post puts images. Blank: /images/<slug>/." under it, and Draft note reads working_on. Under Preview, with "The command ▶ runs in the site's folder." above it, Command is blank, showing hugo server -D -F --renderToMemory. Under Posts, Recent reads 3 posts.](shot:settings-site "A site's own page.")

## New post

![The crumb-notes.blog site with the new post card at the top of Drafts. Its first line reads "New post in crumb-notes.blog › posts ▾", the title field reads "Sidebars, revisited", and under it "Makes content/posts/sidebars-revisited.md as a draft, with hugo new.", then Cancel beside Create Post.](shot:new-post "A new post, before it's made.")

To start a post:

1. Click **+** on the site's header, right of ▶.
2. Type its title.
3. Press <kbd>Return</kbd>, or click **Create Post**.

The card opens at the top of Drafts, even when the site has none yet. Press <kbd>Esc</kbd>, or click **Cancel**, to close it.

The card's first line, such as "New post in crumb-notes.blog › posts", names the section the post goes in. Click it to choose another: its menu lists the site's sections, the content folders that hold posts (nested ones too), with the newest post's section first. A site with no posts offers `posts`.

Under the sections, the same menu picks how the post is laid out:

| Choice | Makes |
| --- | --- |
| **Folder** | `content/<section>/<slug>/index.md`, a page bundle, with room for its images |
| **Single file** | `content/<section>/<slug>.md` |

It starts on the section's habit: folders when most of its posts are bundles. To change that for the whole site, choose under **New posts** on its page in **Settings › Sites** (see [Site settings](#site-settings)): **Match each section** (the default), **Folders**, or **Single files**. Its summary names the sections that differ from the rest.

The file it will make shows under the field, as in "Makes content/posts/sidebars-revisited.md as a draft, with hugo new.", and follows the title, section, and layout as you change them. Its name comes from the title, lowercased, with accents dropped, apostrophes left out, and hyphens between words. "Crème Brûlée, Again!" becomes `creme-brulee-again`.

If that file already exists, the field's ring turns Amber, the line under it reads "… is already there.", and <kbd>Return</kbd> waits until you change the title.

### What goes in it

With `hugo` installed, Space Command runs `hugo new content`, so the site's archetypes fill in as Hugo fills them. It then sets the title as you typed it, and adds `draft: true` if the archetype left it out.

If `hugo new` fails, the line under the field names the cause and ends in **Details**, which opens every error, with **Copy**, **Add as Task**, and **Show Log**. Its output goes to the site's [log](#the-log).

Without `hugo`, Space Command writes the front matter itself, in the site's YAML or TOML: the title, the date, and `draft: true`, plus the archetype's fields and body lines that hold no `{{ }}`.

Either way, the new draft shows at the top of Drafts, and opens in your editor. Press <kbd>⌘Z</kbd> to remove it, and a bundle's folder, while you haven't changed it.

### On a blog

A blog's **+** opens the same card, without the section menu. The post goes beside the blog's newest post, as a single file named from the title, and the line under the field names it, from inside the blog's folder, as in "Makes a-good-stew.md as a draft." A blog that starts its file names with the date gets today's, as in `2026-11-05-a-good-stew.md`.

The new post's front matter has its `title:`, the draft mark the blog's posts use, and the other fields its newest post has, left empty. It has no `date:` until you publish it. `hugo` never runs.

On Jekyll, Hexo, Eleventy, and Astro, the card is the same, without the section menu, and the draft goes where that system keeps them (see [New posts on these sites](#new-posts-on-these-sites)).

## Preview

Preview runs the site's own server, so you can read a post as it will look, drafts included, before you publish it. On a Hugo site, it's `hugo server`, which renders in memory, so nothing is written to the site's `public/` folder. Jekyll, Hexo, Eleventy, and Astro run their own servers (see [On other sites](#on-other-sites)).

![crumb-notes.blog on Posts with its preview server running. Under the focus card, the project's line, "Active 3 days ago", ends in a Sage ⏹ beside its activity bars, and the site's header has the same Sage ⏹ beside +. Nothing else in the header changes.](shot:preview "A running preview: ▶ becomes ⏹.")

**▶**, at the right of each site's header, left of **+**, starts it. The button always shows what a click does next:

1. Click **▶**. It becomes a Sage **⏹** that fades quickly while the server starts. Click it now to cancel.
2. Once the server is up, the site opens in your browser, in the background, so the panel keeps the screen. The fade slows. Started from a post's detail, the post's page opens instead, in front.
3. Click **⏹** to stop the server. It goes back to **▶**.

With the system's Reduce Motion on, ⏹ holds still. Point at the button for what it does, such as **Stop Preview**.

**When Preview starts**, in **Settings › Sites › Preview**, sets what your browser does once a site's server is up, started from **▶**:

| Choice | Does |
| --- | --- |
| **Open the site in the background** | Your browser loads the site without coming forward (the default) |
| **Open the site in front** | Your browser comes forward with the site |
| **Don't open it** | Nothing opens. Open the site from the right-click menu's **Open Site**, or the address in [Site info](#site-info). |

Preview on a post always opens its page in front, whatever the choice.

Right-click **▶** or **⏹**, wherever it shows, for:

| Item | Does |
| --- | --- |
| **Start Preview** or **Stop Preview** | Starts or stops the server, as a click does |
| **Open Site** | Opens the site again. Only while the server runs. |
| **Show Server Details** | Opens the site's **Site info** on Posts, at its **Preview** row (see [The Preview row](#the-preview-row)). From another tab, it switches to Posts, and **‹** takes you back to where you were. |
| **Show Log** | Opens the server's [log](#the-log) in Console |

Space Command gives each server a port nothing else is using, so it may not be 1313, and a matching address, so the pages' links stay on the copy running on your Mac.

To preview one post, click the post, then click **▶** beside its title, or right-click the post and choose **Preview**. **Preview** starts the server if it isn't running, then opens the post in front, whatever **When Preview starts** says.

Servers stop when you quit Space Command, when you choose **Hide Posts** on the site, and when the site's folder is gone. A server you started yourself, in Terminal, isn't seen, so ▶ starts one of its own.

### The Preview row

[Site info](#site-info) ends with a **Preview** row, one line that shows the server as it is, with **Show Log** as an icon at its right:

| The server | The row shows |
| --- | --- |
| Stopped | An outlined dot and "Not running". Point at it for the command ▶ runs. |
| Starting | A fading dot and "Starting…" |
| Running | A dot and the server's address on your Mac, with its port, such as 1313. Click it to open the site. Point at it for the full address, the command, and when it started, with "Own command" for a site with its own. The address keeps `baseURL`'s path. |
| Couldn't start | The cause in Terracotta, then its details (see [When it doesn't start](#when-it-doesnt-start)) |

![crumb-notes.blog on Posts with its preview server running. The header's ▶ is now a Sage ⏹, as is the one on the project's line above. In Site info, under Live, the Preview row has a Sage dot and the server's local address on port 1313, with a log icon at its right.](shot:preview-drop "A running preview, in Site info.")

To change the command, click the **⚙** on the **Site info** line (see [The command](#the-command)).

### A change that doesn't build

![crumb-notes.blog's Site info with its preview server running after a change that didn't build. The header's ⏹ has an Amber dot. Under the Preview row's local address on port 1313, an Amber line reads "The last change didn't build: layouts/index.html, line 45. Still serving the build before it."](shot:preview-broken "A change that didn't build.")

On a Hugo site, if a change you make breaks the build while the server is running, an Amber dot shows on **⏹**. The server keeps showing the last build that worked. The Preview row names the error under the address, with its place, such as "layouts/index.html, line 45".

Fix the file and save it: once a change builds, the dot and the error go by themselves. Jekyll, Hexo, Eleventy, and Astro don't get the dot; their errors are in the log.

### On the other tabs

The same **▶** and **⏹**, with its right-click menu, shows on the other tabs for a site that's a project, and one server drives them all, so starting or stopping it shows everywhere at once:

- In the focus's detail, as a **Preview** row, when the focus is in the site's project (see [The focus on its own](focus.md#the-focus-on-its-own)).
- On the site's group on Today and All tasks, left of its **+**, whether the server is running or not, so a site's tasks can start its preview. The ▶ shows dimmed while it's stopped.

The server's details are only on Posts: right-click the button and choose **Show Server Details** to go there.
- In the site's [project card](projects.md#a-projects-card), on its folded line, at the right of the activity bars.

Any site that can preview carries its ▶, even with no posts yet or with its posts hidden on Posts, since a site's tasks may be about its theme before there's any writing. A project with one site inside it, such as a repo's `docs/` site or a theme's `exampleSite`, carries that site's ▶ on its group and card. A project with several sites inside it carries none; each site's ▶ is on Posts. With **Treat sites inside a project as projects** on, a site inside a project is a project of its own, with its own group and ▶ (see [Microsites as projects](#microsites-as-projects)). A Markdown blog never has one.

![The crumb-notes.blog project's card, opened on Tasks, with its preview server running. Its folded line reads "Active 3 days ago", with the activity bars, then a Sage ⏹ at the right. Opened, it shows a folded Project info line.](shot:preview-tasks "Preview on a project's card.")

### The command

`hugo` runs in the site's folder, found on your login shell's `PATH` (fish, zsh, or bash), so it works even when Space Command starts from the Dock.

It's `hugo server -D -F --renderToMemory` by default: `-D` shows drafts, `-F` posts dated in the future, and `--renderToMemory` keeps it out of `public/`.

To change it, such as to add a flag, fill in **Command**, under **Preview** on the site's page (see [Site settings](#site-settings)). Each site has its own; a blank field shows the default and runs it. Clear the field to put the default back.

Earlier versions had one Preview command shared by every Hugo site. If you'd changed it, it's copied into each Hugo site that had no command of its own, so nothing you set is lost.

Either way, a `hugo server` command that doesn't set its own port gets a free one, and a matching address.

### On other sites

▶ on a Jekyll, Hexo, Eleventy, or Astro site runs that system's own server, found on your login shell's `PATH` as `hugo` is, each on a port of its own:

| System | Command |
| --- | --- |
| **Jekyll** | `bundle exec jekyll serve --drafts --future`, or `jekyll serve --drafts --future` when the site has no `Gemfile` |
| **Hexo** | `npx hexo server --draft` |
| **Eleventy** | `npx @11ty/eleventy --serve` |
| **Astro** | `npx astro dev` |

To change one site's command, fill in **Command**, under **Preview** on its page in **Settings › Sites** (see [Site settings](#site-settings)). Blank runs the system's own command.

When the tool isn't found, **▶** turns Terracotta, and the site's [Preview row](#the-preview-row) says so, with how to install it:

| Missing | Install it with |
| --- | --- |
| `jekyll` | `gem install jekyll bundler` |
| `bundle` | `gem install bundler` |
| `npx`, `npm`, or `node` | `brew install node` |

### A preview config

Some sites keep a config just for previewing, such as `tools/hugo.preview.toml`. Space Command looks for `hugo.preview.toml`, or any `*.preview.toml`, `*.preview.yaml`, `*.preview.yml`, or `*.preview.json`, at the site's root or in `tools/`.

The first time you press ▶ on such a site, once the folders the config mounts are there, it asks "Preview with tools/hugo.preview.toml?":

- **Use It** sets the site's own Preview command to layer that config over the site's main one.
- **Not Now** keeps the site's command as it was.

Either answer is remembered. A site's own preview script is never run.

### The log

Each start, and each [new post](#new-post) made with `hugo`, adds to `~/Library/Logs/Space Command/Preview <site>.log`: the search for Hugo, `hugo`'s output, and how the server ended. Earlier starts stay, and the log is trimmed once it passes 1 MB. **Show Log** opens it in Console.

### When it doesn't start

A failed start turns **▶** Terracotta. The first time a site fails to start, Posts opens its **Site info** by itself, at the [Preview row](#the-preview-row); after that, right-click **▶** and choose **Show Server Details**. The row's first line names the cause, such as "Theme “fugu” isn't checked out", with **Show Log** at its right. Under it are:

- A line with the number of errors and how the server ended, such as "2 errors · hugo exited with status 1".
- A hint, when Space Command knows more than Hugo said (see below).
- Each error, with its place, such as "layouts/index.html, line 45".
- **Full error**, folded, with Hugo's original text.
- A link that fits the trouble (below).

Then, at the row's end:

| Link | Does |
| --- | --- |
| **Copy** | Takes a report with the site, command, Hugo version, and errors, ready to paste |
| **Add as Task** | Opens a new task with the cause, in the site's project. Nothing is written until you add it. |

To try again, click **▶**.

The link that fits the trouble:

| The trouble | The link |
| --- | --- |
| `hugo` isn't installed | **Install Help** (see [Installing hugo](#installing-hugo)) |
| The command or a flag is wrong | **Preview Settings…**, which opens the site's page in **Settings › Sites**, to fix its command |
| The site itself has an error, such as a broken config or template | **Posts Help**, this page |

![crumb-notes.blog's Site info after a failed start, with the header's ▶ in Terracotta. The Preview row's first line, in Terracotta, reads "Partial method/is.html not found", with a log icon at its right. Under it, "2 errors · hugo exited with status 1", then a hint: "kind in front matter was removed in Hugo 0.144, and this Mac has Hugo 0.163.0. 7 pages use it:", with the seven pages. Then two errors, each with its place, Front matter and layouts/index.html, line 45, then Full error, open, and Posts Help. Copy and Add as Task are at the end.](shot:preview-details "A failed start, in Site info.")

Hints name what Space Command found. It never changes the site or Hugo, and never runs a command for you.

| The hint | Says |
| --- | --- |
| Hugo removed something | What went, in which version, and the version you have. For a front matter field, it lists the pages that use it, since Hugo doesn't say: five, then "and N more". Click a page to open it at that line. **Copy** has them all. |
| A theme's folder is empty | Which theme. If it's a git submodule, it names the command that fetches it, `git submodule update --init`. |

If your login shell can't run, or takes over ten seconds, the Preview row says Hugo wasn't found for that reason. **The search for Hugo**, in place of **Full error**, shows how it looked.

A start that works clears the error.

### Installing hugo

Preview needs Hugo. Until it's found, **▶** turns Terracotta, and the site's Preview row reads "Preview needs Hugo", with the command that installs it and **Copy**.

To install it with Homebrew:

1. Open Terminal.
2. Run `brew install hugo`.
3. Click **▶** on the site's header.

Without Homebrew, see Hugo's own [installation guide](https://gohugo.io/installation/macos/). Space Command finds `hugo` anywhere on your login shell's `PATH`.
