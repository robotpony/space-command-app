# Space Command for Obsidian

Space Command for Obsidian is a plugin that brings Space Command into the editor. It suggests tags, dates, and handles as you type, keeps a checkbox and its tag in step, and adds commands for tags, for blocks under tagged headings, and for moving lines between notes. In Space Command's task files, such as `PLAN.md`, `TODO.md`, and `BUGS.md`, any heading with checkboxes gets a button to sort them. It also switches to Space Command at the line you're on, and back.

Space Command opens a note at the item's line only when the plugin is on in that vault. Without it, or with Warped Command older than 0.60.0, Obsidian opens the note at its top. The first time that happens, a card at the top of Tasks or Posts suggests the plugin, with **Not Now** and **Get Plugin**. Either one puts the card away for good, until **Settings › Advanced › Reset panel state** brings it back.

You need Obsidian 1.14 or later, on a Mac. The plugin works without Space Command, but most of its point is the two working together.

## Download

[Download Space Command for Obsidian 1.1.1](/help/downloads/space-command-obsidian-1.1.1.zip) (zip, 31 KB)

Its SHA-256 checksum is `c977c7f18391d3b4c16f55b890653a64a270ce46379ddf15908f8d3a72aebc9e`.

## Install the plugin

To install it:

1. Download the zip above.
2. Unzip it. You get a `space-command` folder holding `main.js`, `manifest.json`, and `styles.css`.
3. Move that folder into your vault's `.obsidian/plugins/` folder.
4. In Obsidian, open **Settings › Community plugins**.
5. Turn on **␣⌘ Space Command for Obsidian**.

The `.obsidian` folder is hidden in Finder. Press <kbd>⇧⌘.</kbd> to show it.

## Check which vaults have it

**Settings › Advanced › Space Command for Obsidian** shows where the plugin is on:

| It reads | Which means |
| --- | --- |
| On in 2 vaults | The plugin is on in two of your vaults |
| On in 2 vaults · 1 needs an update | One of them has a version too old to open notes at their line |
| Not installed | None of your vaults has it on |

**Get Plugin…** opens this page. Space Command only reads your vaults to fill in this row. It never installs or updates the plugin for you.

## Upgrade from Warped Command

Space Command for Obsidian replaces the Warped Command plugin. It has a new id, `space-command`, so the two don't share a folder or settings.

To upgrade:

1. Delete your vault's `.obsidian/plugins/warped-todo/` folder.
2. Install Space Command for Obsidian, as above.
3. If your team note isn't at `team.md`, set its path again in the plugin's settings.

Settings start over under the new id. Your team note itself isn't touched. The old `Warped Command Help.md` note is yours to keep or delete.
