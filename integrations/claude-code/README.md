# ␣⌘ Space Command for Claude Code

A Claude Code plugin that hands Claude's work to Space Command's Clipboard tab (`docs/design/claude.md` › The plugin; questions 116–121).

- **Copy questions** (a Stop hook, `scripts/copy-questions.py`): when a turn's last message asks numbered questions ("12. Should …?"), it copies them headed `␣⌘ Questions · <session> · <date> · in <folder>`, so the Clipboard tab files them under the project and offers Q&A. The folder is the git folder's path (`~/…`). Nothing is copied when there are no questions, or when the clipboard already holds them. It never blocks the stop.
- **Agent map** (`/space-command:agent-map`): copies a map of every running session as a `␣⌘ Agents` copy, which the Clipboard tab draws as a map.
- **Edit log** (to come, question 89): a SessionStart hook printing `sc writes --since 1h`, once that command exists.

## Install

```bash
claude plugin marketplace add robotpony/warped-space-command
claude plugin install space-command@space-command
```

Or in a session: `/plugin marketplace add robotpony/warped-space-command`, then `/plugin install space-command@space-command`. The marketplace is `.claude-plugin/marketplace.json` at the repo root.

## Develop

- Validate: `claude plugin validate integrations/claude-code` and `claude plugin validate .` (the marketplace).
- Try it without installing: `claude --plugin-dir integrations/claude-code`, then `/reload-plugins` after edits.
- The hook reads the Stop hook's JSON on stdin; try it with `echo '{"last_assistant_message": "1. Ship it?", "cwd": "'$PWD'"}' | python3 scripts/copy-questions.py` (it writes the clipboard).
- The version is in `.claude-plugin/plugin.json`; changes go in `CHANGELOG.md`.

A hand-installed copy of the hook in `~/.claude/settings.json` copies twice beside the plugin: take it out once the plugin is in.
