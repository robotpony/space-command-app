# Posts

The Posts tab lists the posts of every Hugo site among your projects, drafts first. It reads the front matter you already write, and changes a post only when you publish or unpublish it.

## Which sites show

A Hugo site that's a project shows its posts straight away. Space Command reads its config from `hugo.toml` (or `config.toml`, YAML, or JSON) at the top, and from `config/_default/`.

A Hugo site inside another project, such as a theme's example site, waits on a dashed card in that project's site scope, such as "**exampleSite** is a Hugo site inside fugu".

To show a nested site's posts:

1. Choose the project's site from the Posts tab's scope menu.
2. Click the dashed card.
3. Click **Show Posts**.

To hide a site's posts:

1. Right-click the site's name.
2. Choose **Hide Posts**.

Its dashed card offers **Show Posts** again.

### Microsites as projects

To make a Hugo site inside a project, like a `docs/` site, a project of its own, turn on **Settings › Hugo Sites › Treat Hugo sites inside a project as projects**.

Sites that are only test fixtures stay inside their project, with their dashed cards. The "Never treat these as Hugo sites" list under the switch names their folders. Their files are still read, so their tasks still show; to skip a folder's files, add it to that folder's ignores in **Settings › Folders**. It shows only while the switch is on. By default it holds:

- `exampleSite`, a theme's example site
- `tests/`, `test/`, `testdata/`, and `fixtures/`
- `themes/*/`, any site inside a theme

Each entry names a folder at any depth inside the project.

To add a folder, click **+** under "Never treat these as Hugo sites". To take one off, select it and click **−**.

To add entries for one folder only, list them in its `.spacecommand.toml`:

```toml
not_sites = ["demo/"]
```

To make a skipped site a project after all:

1. Open **Settings › Advanced › Hidden**.
2. Find the site, marked "A test site, not a project".
3. Click **Treat as Project**.

Press <kbd>⌘Z</kbd> to take it back, or later choose **Stop Treating as Project** (see [Projects](projects.md)).

## All sites and one site

The scope menu offers **All sites**, then each site, with a nested site indented under its project. With [Quiet Mode](focus.md#quiet-mode) on, quiet sites fold into **Quiet (N) ▸** at the end.

The scope menu's **Show** submenu picks **Drafts and Published**, **Drafts**, or **Published**. Clicking the Posts tab while it's open steps through the same three. The title follows, as in "w42 · Drafts", and each scope keeps its choice. A site with nothing to show says "No drafts." or "No published posts."

Coming from a project on another tab, Posts opens on that project's site.

| Scope | Shows |
| --- | --- |
| **All sites** | Each site's drafts, then its three most recent posts, under Published. **More** opens the whole site. |
| One site | Every post: drafts, then by year, newest first |

A hollow Sage ring marks a draft, and a filled Oak dot a published post. Each row shows the post's section and date.

| To | Do this |
| --- | --- |
| Jump to a year's posts, in one site | Click the year in the row of years over the list. |
| Find a post by its title, section, or note | Press <kbd>⌘F</kbd>, then type. |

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

1. Choose the site from the scope menu.
2. Click the ⓘ in the site's header.
3. Enter the field's name under **Draft note**.

## Opening and publishing

| To | Do this |
| --- | --- |
| See a post's opening paragraph, note, date, and file | Click the post. |
| Open a post in your editor | Double-click the post, or click it and click **Open**. |
| Publish a draft | Click the draft, then click **Publish**. |
| Unpublish a post | Right-click the post, and choose **Unpublish**. |
| See a post's live page | Click the post, then click **View on Site**. |

**Publish** sets `draft: false` in the post's front matter, and **Unpublish** sets `draft: true`. Press <kbd>⌘Z</kbd> to undo either.

**View on Site** shows only when Hugo has built the post's page in the site's `public/` folder. Its address is the site's `baseURL` plus the post's path, with `slug:` replacing the last part and `url:` the whole path. A draft that's already built shows it too, and a post not built yet doesn't.

The right-click menu also has **Open**, **Open With**, and **Show in Finder**.

## A site's header

In one site's scope, the card's header is the site's own control row.

| To | Do this |
| --- | --- |
| Open the live site, from its `baseURL` | Click the site's name. |
| Hide the site's posts | Right-click the site's name, and choose **Hide Posts**. |
| See Site Info | Click the ⓘ. |

Right-clicking the site's name, on its card or in the panel's header, opens the same menu: **Open in** your editor, **Open With**, **Show in Finder**, and **Open** the live site by its host, such as **Open example.com**, then **Hide Posts**.

Site Info shows the site's folder, its config file (click it to open it), its content folder, its live address, how many posts Recent shows in All sites, and the Draft note field.
