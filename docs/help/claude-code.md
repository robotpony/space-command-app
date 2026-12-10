# Space Command for Claude Code

Space Command for Claude Code is a Claude Code plugin that passes work between your sessions and Space Command. It copies a session's numbered questions to the Clipboard tab, and carries your answers back. It also tells a session which changes you made from the panel, and draws a map of your running sessions.

**It's an early test.** Version 0.3.4 is for early testers, and these steps may change. Tell us what works and what doesn't.

**You don't need it.** Space Command reads your folders the same way with or without the plugin, and you can still copy questions and paste answers by hand.

The plugin's hooks never write to your project folders.

You need Claude Code on a Mac, with `python3` installed. Your edits need Space Command 0.146.0 or later, and answers need 0.152.0 or later.

## Download

[Download Space Command for Claude Code 0.3.4](/help/downloads/space-command-claude-code-0.3.4.zip) (zip, 15 KB)

Its SHA-256 checksum is `5ea7590820d0102e8da6758fcce6d1fea796d7fd9c7c070d30688309d3ce78f4`.

## Install the plugin

**The folder has to stay where you put it.** Claude Code keeps reading from it, so moving or deleting it stops the plugin loading. Your Downloads folder is a bad home for it, since one tidy-up breaks the plugin.

To install it:

1. Download the zip above.
2. Unzip it. You get a `space-command-claude-code` folder.
3. Move that folder to your home folder, or somewhere else it can stay.
4. In Terminal, run these two commands:

   ```
   claude plugin marketplace add ~/space-command-claude-code
   claude plugin install space-command@space-command
   ```

5. Start a new Claude Code session.

If you put the folder somewhere else, use its path in the first command.

### Install from Space Command

**Settings › Integrations** can do the moving for you:

1. Click **Download…** beside Space Command for Claude Code.
2. Click **Copy Install Steps**.
3. Paste the steps into Terminal and press <kbd>Return</kbd>.
4. Start a new Claude Code session.

The first step finds the download in Downloads, however your browser left it. It unzips the zip into your home folder, or moves the `space-command-claude-code` folder Safari already unzipped. If it finds neither, it says "No Space Command for Claude Code download found in Downloads."

If you've downloaded it before, Safari names the new folder `space-command-claude-code 2`, and the step moves the older folder instead. Delete the old folder from Downloads first.

If you've added the copy-questions hook to `~/.claude/settings.json` by hand, take it out. Beside the plugin, it copies your questions a second time.

## Update the plugin

Updates are by hand, with a new zip for each version.

To update it:

1. Download and unzip the new version.
2. Replace the old `space-command-claude-code` folder with the new one, in the same place.
3. In Terminal, run these two commands:

   ```
   claude plugin marketplace update space-command
   claude plugin update space-command@space-command
   ```

4. Start a new Claude Code session.

If the folder is in your home folder, **Settings › Integrations** can replace it for you:

1. Click **Update…** beside Space Command for Claude Code.
2. Click **Copy Update Steps**.
3. Paste the steps into Terminal and press <kbd>Return</kbd>.
4. Start a new Claude Code session.

## What the plugin does

### Copies questions

When a session's last message in a turn asks numbered questions, the plugin copies them with a **␣⌘ Questions** line on top. The line names the session, the date, and the Git folder, so the Clipboard tab files the copy under its project and lets you [answer it there](clipboard.md#answering-questions).

Only numbered lines with a question mark count. Nothing is copied when there are no questions, when the clipboard already holds them, or when you copied something yourself while the session was working: your copy stays, and the session says the questions weren't copied.

### Sends your answers to the session

**Send to Session**, on a questions copy, hands your answers to the session that asked. The session reads them with your next prompt to it, or when it starts or resumes, and the plugin then removes them. See [Sending answers to the session](clipboard.md#sending-answers-to-the-session).

### Tells a session about your edits

Ticking a box or adding a task from the panel changes a file, and a session may find a change it didn't make. When a session starts, the plugin tells it which changes in its Git folder you made from Space Command in the last hour, so it knows they're yours. It says nothing when there are none, or when the session is in your home folder.

What the plugin tells a session becomes part of that session, under Claude Code's own terms.

### Draws a map of your sessions

Run `/space-command:agent-map` in any session to copy a map of the sessions running on your Mac. See [Agent maps](clipboard.md#agent-maps).

### Screenshots and files, from Space Command

A session can't read files on your Desktop, or in Documents or Downloads. **Copy for Claude**, on an image's or a file's tile on the Clipboard tab, copies it to `/tmp/space-command/` and puts its path on the clipboard, ready to paste into the session. It works without the plugin too. See [Copy for Claude](clipboard.md#copy-for-claude).

## If the plugin stops loading

To see the plugin's state, run this in Terminal:

```
claude plugin list
```

If it reads `Marketplace space-command failed to load: cache-miss`, the folder has moved. Move it back to where you added it from, and the plugin loads again.

## Check whether it's installed

**Settings › Integrations › Space Command for Claude Code**, in Space Command, shows the plugin's state:

| It reads | Which means |
| --- | --- |
| ● On | You have the version on offer, or a newer one. Point at the dot for your version |
| ● Update available | You have an older version. The dot's tooltip names both |
| ○ Not installed | Claude Code doesn't list the plugin |

**Download…** downloads the zip, and **Copy Install Steps** copies the Terminal commands (see [Install from Space Command](#install-from-space-command)). When an update is available, they're **Update…** and **Copy Update Steps**. Once it's current, the row has **Learn More…**, which opens this page. The row only reads Claude Code's list of plugins, and never installs anything.

## Remove the plugin

To remove it, run these two commands in Terminal, then delete the folder:

```
claude plugin uninstall space-command@space-command
claude plugin marketplace remove space-command
```
