# Posts

The Posts tab lists the posts of every Hugo site among your projects, drafts first. It reads the front matter you already write, and changes a post only when you publish or unpublish it.

## Which sites show

A Hugo site that's a project shows its posts straight away. Space Command reads its config from `hugo.toml` (or `config.toml`, YAML, or JSON) at the top, and from `config/_default/`.

A Hugo site inside another project, such as a theme's example site, waits on a dashed card in that project's site scope, such as "**exampleSite** is a Hugo site inside fugu". Click it for Show Posts.

To hide a site's posts, right-click its name and choose Hide Posts. Its card offers Show Posts again.

Settings › Folders › "Treat microsites as projects" makes a Hugo site inside a project, like a `docs/` site, a project of its own.

## All sites and one site

The scope menu offers All sites, then each site.

- **All sites** shows each site's drafts, then its three most recent posts, under Published. More opens the whole site.
- **One site** shows every post: drafts, then by year, newest first. A row of years over the list jumps to a year's posts.

A hollow Sage ring marks a draft, and a filled Oak dot a published post. Each row shows the post's section and date.

Press <kbd>⌘F</kbd> to find a post by its title, section, or note, within the scope you're in.

### Draft notes

A draft with a `working_on:` field in its front matter shows that note in place of its section and date, so you can see where you left it:

```
---
title: "Proofing in the cold"
draft: true
working_on: "needs the photos from Sunday"
---
```

If a site keeps its notes under another field, such as `status`, name it in the site's ⓘ, under Draft note.

## Opening and publishing

- Click a post to see its opening paragraph, its note, its date, and its file, with Open, and Publish on a draft.
- Double-click a post to open it in your editor.
- Right-click a post for Publish or Unpublish, Open, Open With, and Show in Finder.

Publish sets `draft: false` in the post's front matter, and Unpublish sets `draft: true`. <kbd>⌘Z</kbd> undoes either.

## A site's header

In one site's scope, the card's header is the site's own control row:

- Click the site's name to open the live site, from its `baseURL`.
- Right-click it for Open with the site's address, and Hide Posts.
- The ⓘ shows Site Info: its folder, its config file (click to open it), its content folder, its live address, how many posts Recent shows in All sites, and the Draft note field.
