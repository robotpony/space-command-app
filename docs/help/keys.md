---
description: "Every Space Command shortcut: anywhere in the app, your own keyboard shortcuts, the panel, a Tasks list, Settings, the welcome, and About."
---

# Key commands

Space Command's keys, by where they work. The panel's keys work while it has the keyboard: click it first if another app is in front.

## Anywhere in the app

| Keys | Does |
| --- | --- |
| <kbd>⌘,</kbd> | Open Settings |
| <kbd>⌘W</kbd> | Close Settings or About, or hide the panel |
| <kbd>⌘Q</kbd> | Quit Space Command |

With **Settings › Appearance › Menu bar and Dock › Show in Dock and app switcher** on, the menu bar has the app's own menus, and these keys:

| Keys | Does |
| --- | --- |
| <kbd>⌘H</kbd> | Hide Space Command |
| <kbd>⌥⌘H</kbd> | Hide other apps |
| <kbd>⌘1</kbd> to <kbd>⌘4</kbd> | Show a tab, also in **View** |
| <kbd>⌘F</kbd> | Search, also in **Edit › Find › Find…** |
| <kbd>⌘?</kbd> | Open these help pages |

## Your own keyboard shortcuts

These are unbound until you set them. They work from any app.

| Setting | Does |
| --- | --- |
| **Settings › General › Panel › Show or hide the panel** | Shows the panel, brings it forward when it's covered, and hides it when it's in front |
| **Settings › General › Projects › Quiet**, beside its switch | Turns [Quiet](focus.md#quiet) on or off |
| **Settings › Clipboard**, one per clean-up | Changes what's on the clipboard in place, ready to paste |

To set one:

1. Open **Settings › General**, or **Settings › Clipboard** for a clean-up.
2. Click **Record Shortcut** beside the setting.
3. Press the keys. A shortcut needs <kbd>⌘</kbd>, <kbd>⌃</kbd>, or <kbd>⌥</kbd>. <kbd>⌃⌥Space</kbd> is free on most Macs.

| Key | While recording |
| --- | --- |
| <kbd>Esc</kbd> | Cancel the recording |
| <kbd>Delete</kbd> | Clear the shortcut |

A shortcut that another app already holds is turned down with "In use elsewhere". The ⓧ beside a shortcut you've set clears it.

## In the panel

| Keys | Does |
| --- | --- |
| <kbd>⌘1</kbd> | Show the Today tab |
| <kbd>⌘2</kbd> | Show the Tasks tab |
| <kbd>⌘3</kbd> | Show the Posts tab |
| <kbd>⌘4</kbd> | Show the Clipboard tab |
| <kbd>⌥⌘1</kbd> | Pick All, in place of a project, on every tab. On the projects board, go to All today. |
| <kbd>⌘F</kbd> | Show the filter bar, then search, then hide the bar (see [Search and the filter bar](#search-and-the-filter-bar)) |
| <kbd>Esc</kbd> | Step back one level: from the list to search's field, from search to the bar, then from the bar to hidden |
| <kbd>⌘Z</kbd> | Undo the last change: a tick, a priority, a publish, a Squash Done, Squash in Today or Squash Phase, a triage choice, a promotion or its stop, or a squashed or removed copy |
| <kbd>⌘M</kbd> or <kbd>⌘W</kbd> | Hide the panel |
| <kbd>⌘C</kbd> | On the Clipboard tab, with a copy open, copy it as you see it: with its clean-ups, your answers when Q&A is on, or your choices on a triage list. With text selected in a field, copy the selection. |

## In the project picker

Click the title at the top of the panel to pick a project. The picker opens with its field ready, so you can type straight away.

| Key | Does |
| --- | --- |
| Type | Narrow the list to the projects whose names match |
| <kbd>↑</kbd> <kbd>↓</kbd> | Move through All, **All projects**, Today's projects, and the rest |
| <kbd>Return</kbd> | Pick the one marked |
| <kbd>Esc</kbd> | Close the picker without changing the pick |

## Search and the filter bar

The filter bar, under the header on every tab, holds search and the tab's choices. Each choice is an icon, and only the one that's on is named, **All** included; point at the others for their names. <kbd>⌘F</kbd> and <kbd>Esc</kbd> move through it a level at a time:

| Press | With the bar hidden | With the bar shown | While you search |
| --- | --- | --- | --- |
| <kbd>⌘F</kbd> | Show the bar | Open search | Close search and hide the bar |
| <kbd>Esc</kbd> | | Hide the bar | Clear and close search |

From the list, <kbd>⌘F</kbd> or <kbd>Esc</kbd> goes back to search's field first. In a Tasks list, <kbd>Esc</kbd> folds an opened row and clears the selection before it reaches the bar, and in a focus's detail, it goes back.

You can click too:

- The magnifier opens search, over the choices.
- Search's ⓧ clears it and folds it back. With nothing typed, it goes back to **All**.
- The small faint ⓧ at the bar's right end goes back to **All** when another choice is on, and hides the bar from **All**.

The bar stays as you left it, after you quit too. **Settings › Advanced › Reset the panel** brings it back. While it's hidden, the title still names the choice, as in "All tasks · Ideas".

On Tasks, search shows only the focus card and the results. The other cards come back when you clear the search.

Search covers only the tab, project, and choice you're in, quiet projects included:

- On Today and Tasks, it finds items by their text, tags, `@handles`, section heading, or file name, at any age: done, rolled-off, and snoozed items too.
- On the projects board, it finds a project by name or folder.
- On the Posts tab, it finds a post by title, section, or note.
- On the Clipboard tab, it finds a copy by its text, and on **Saved**, a reference by its title or text.

With several words, an item must match them all. Case and accents don't matter, and what matched is marked in Sage.

## In a Tasks list

| Key | Does |
| --- | --- |
| <kbd>↑</kbd> <kbd>↓</kbd> | Select the previous or next item |
| <kbd>Space</kbd> | Complete or reopen it (on an idea, Let Go) |
| <kbd>0</kbd> to <kbd>4</kbd> | Set its priority, `#p0` to `#p4`. The same number again clears it. |
| <kbd>F</kbd> | Make it the focus, or take its focus away |
| <kbd>S</kbd> | Snooze it until tomorrow, or for the length set in **Settings › Tasks › Snooze for**; on a snoozed item, unsnooze it |
| <kbd>Return</kbd> | Open it at its line in your editor |
| <kbd>⌥←</kbd> <kbd>⌥→</kbd> | Peek back and ahead through the focus queue on the card |
| <kbd>Esc</kbd> | Fold an opened row, or clear the selection. While you peek, return the focus card to the front. |

The selected item gets a Sage ring. The keys don't work on the [projects board](projects.md#the-projects-board), or while search's field has the keyboard. To use them on what search found, click an item or press <kbd>↓</kbd> from the field; search stays open. The right-click menu on any item shows its keys beside each action, so you can learn them as you go.

On the Posts tab, <kbd>F</kbd> makes the post in its detail the focus, or takes its focus away.

When you focus something while you already have a focus, Space Command asks **Focus Now** or **Focus Next** under it:

| Key | Does |
| --- | --- |
| <kbd>Return</kbd> | Focus Next |
| <kbd>Esc</kbd> | Cancel |

While you're picking a focus, after **Select your `#focus`**:

| Key | Does |
| --- | --- |
| <kbd>Return</kbd> | Pick the selected item |
| <kbd>Esc</kbd> | Cancel |

## Adding a task

After clicking the **+** on a group's line, in the card that opens:

| Key | Does |
| --- | --- |
| <kbd>Return</kbd> | Add the task and close the card |
| <kbd>⌘Return</kbd> | Add the task and open the card again for the next one |
| <kbd>Esc</kbd> | Cancel |

Type `#p0` to `#p4` in the text to set its priority as you go.

## Settings

| Keys | Does |
| --- | --- |
| <kbd>⌘F</kbd> | Search Settings |
| <kbd>⌘[</kbd> <kbd>⌘]</kbd> | Go back and forward, as ‹ and › do |
| <kbd>⌘Z</kbd> | Take back the last change to a folder's ignores, follows, or task formats |

In an ignore you're editing on a folder's page in **Settings › Folders**, <kbd>Return</kbd> saves it and <kbd>Esc</kbd> cancels.

## The welcome

| Keys | Does |
| --- | --- |
| <kbd>Esc</kbd> or <kbd>⌘W</kbd> | Close the welcome |

## About

| Keys | Does |
| --- | --- |
| <kbd>Esc</kbd> or <kbd>⌘W</kbd> | Close About |

Its red button, at the top left, closes it too, as does a click anywhere outside it, until you follow one of its links. Then it stays open behind the browser until you press <kbd>Esc</kbd> or <kbd>⌘W</kbd>, or click its red button.
