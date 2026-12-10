# ␣⌘ Space Command for Claude Code

A Claude Code plugin that hands Claude's work to Space Command's Clipboard tab (`docs/design/claude.md` › The plugin; questions 116–121).

- **Copy questions** (a Stop hook, `scripts/copy-questions.py`): when a turn's last message asks numbered questions ("12. Should …?"), it copies them headed `␣⌘ Questions · <session> · <date> · in <folder>`, so the Clipboard tab files them under the project and offers Q&A. The folder is the git folder's path (`~/…`). Nothing is copied when there are no questions, when the clipboard already holds them, or when you copied something during the turn (`copy-questions.py --turn-start`, a UserPromptSubmit hook, notes the pasteboard's change count; macOS keeps a count, not a time, so any copy since the prompt counts), and the message says so. It never blocks the stop.
- **Agent map** (`/space-command:agent-map`): copies a map of every running session as a `␣⌘ Agents` copy, which the Clipboard tab draws as a map.
- **Your edits** (a SessionStart hook, `scripts/sc writes --since 1h`): Space Command 0.146.0 and later log each write they make for the user in `writes.jsonl` beside the index (a week kept, never in a folder; the store build's is in its container). At a session's start the hook prints the last hour's for files in the session's git folder, so the session knows those changes are the user's; it prints nothing when there are none, or in the home folder. Each edit's label, which can carry a task's text from the file, goes out on one line, cut at 120 characters and quoted, as data. In a terminal: `python3 scripts/sc writes [--since 30m|1h|2d] [--in <folder>]`.

## Install

```bash
claude plugin marketplace add robotpony/space-command-app
claude plugin install space-command@space-command
```

Or in a session: `/plugin marketplace add robotpony/space-command-app`, then `/plugin install space-command@space-command`. The marketplace is `.claude-plugin/marketplace.json` at the repo root.

## Develop

- Validate: `claude plugin validate integrations/claude-code` and `claude plugin validate .` (the marketplace).
- Try it without installing: `claude --plugin-dir integrations/claude-code`, then `/reload-plugins` after edits.
- The hook reads the Stop hook's JSON on stdin; try it with `echo '{"last_assistant_message": "1. Ship it?", "cwd": "'$PWD'"}' | python3 scripts/copy-questions.py` (it writes the clipboard).
- The hooks run their scripts through `scripts/python`, which does nothing when there's no usable `python3` (the `/usr/bin/python3` stub without the Command Line Tools would ask to install them on every hook). `sc` logs an unexpected error in `hooks.jsonl` and exits 0, so a session starts as it would without the plugin.
- The version is in `.claude-plugin/plugin.json`; changes go in `CHANGELOG.md`.

A hand-installed copy of the hook in `~/.claude/settings.json` copies twice beside the plugin: take it out once the plugin is in.
