# Space Command for Obsidian

Space Command for Obsidian is a plugin that brings Space Command into the editor. It suggests tags, dates, and handles as you type, keeps a checkbox and its tag in step, and adds commands for tags, for blocks under tagged headings, and for moving lines between notes. In Space Command's task files, such as `PLAN.md`, `TODO.md`, and `BUGS.md`, any heading with checkboxes gets a button to sort them. It also switches to Space Command at the line you're on, and back.

Space Command opens a note at the item's line only when the plugin is in that vault. Without it, Obsidian opens the note at the top.

You need Obsidian 1.14 or later, on a Mac. The plugin works without Space Command, but most of its point is the two working together.

## Download

[Download Space Command for Obsidian 1.1.0](/help/downloads/space-command-obsidian-1.1.0.zip) (zip, 31 KB)

Its SHA-256 checksum is `c7b683d7244885ebc047fd0b09a0c3e5900aecff87a5fd95886b3ce41dc1e78f`.

## Install the plugin

To install it:

1. Download the zip above.
2. Unzip it. You get a `space-command` folder holding `main.js`, `manifest.json`, and `styles.css`.
3. Move that folder into your vault's `.obsidian/plugins/` folder.
4. In Obsidian, open **Settings › Community plugins**.
5. Turn on **␣⌘ Space Command for Obsidian**.

The `.obsidian` folder is hidden in Finder. Press <kbd>⇧⌘.</kbd> to show it.

## Upgrade from Warped Command

Space Command for Obsidian replaces the Warped Command plugin. It has a new id, `space-command`, so the two don't share a folder or settings.

To upgrade:

1. Delete your vault's `.obsidian/plugins/warped-todo/` folder.
2. Install Space Command for Obsidian, as above.
3. If your team note isn't at `team.md`, set its path again in the plugin's settings.

Settings start over under the new id. Your team note itself isn't touched. The old `Warped Command Help.md` note is yours to keep or delete.
