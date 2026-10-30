---
name: agent-map
description: "Copy a map of every running Claude Code session (who each is, what it works on, who it hands work to) to the clipboard as a ␣⌘ Agents copy, which Space Command's Clipboard tab draws as a map. Use when invoked via /space-command:agent-map, or when the user asks for the agent list or agent map."
---

# Agent map

Copy a summary of every running Claude Code session, grouped by place, so the user can save it on Space Command's Clipboard tab and look up who's who.

## Steps

1. Run `ListAgents`. Include this session too: its own name is in the listing's first line.
2. Group the sessions by place: the project, site or folder each works in. Find a session's folder by its name: the longest leading part that names a folder under the home folder (search two or three levels deep, e.g. `find ~ -maxdepth 3 -type d -name <part> -not -path '*/.*'`). A session you can't place goes under `elsewhere` with no path.
3. For each place, read its `CLAUDE.md`. Where it has a sessions section (such as `## Sessions`), take each session's role, its lane and who it hands work to from there. Otherwise read the role from the name (`commander` is the product manager, `content` writes content, `agent` builds), and leave the lane empty. Don't message the other sessions, and don't record whether they're busy or idle.
4. Write the text below and copy it with `pbcopy`, then say in one line how many sessions and places it lists.

## The text

```
␣⌘ Agents · <this session's name> · <YYYY-MM-DD>

<place> (<path, with ~ for the home folder>)
- <session name>: <role>. <lane, one short sentence>.
  → <session name>: <what it sends there>
- <session name>: <role>.
```

- One block per place, a blank line between blocks, the place with the most sessions first, then by name.
- One `- name: role.` line per session, its full name as `ListAgents` shows it. Add the lane only when it's written down somewhere.
- One `  → name: what` line (two-space indent) under the sender for each session it hands work to, only when that's written down.
- No `· in <scope>`: the copy is about every project, so it files under All copies.
- Plain text only, no Markdown emphasis.
