# Contributing

Space Command for Obsidian is a companion to Space Command and its workflows reflect that. Its source lives in `integrations/obsidian/` in Space Command's repository, which isn't public yet, so for now the way to help is to report what you find.

## Before you start

- Skim [CLAUDE.md](CLAUDE.md) for build commands, architecture and the release checklist.
- Skim [the design](../docs/design/obsidian-command.md) for the write rules. Every tag write has to match Space Command's, so a change to a rule starts there, not in the plugin.
- Skim [plugin-conventions.md](plugin-conventions.md) for UI patterns, CSS naming and TypeScript conventions.
- For anything beyond a small fix, email support@space-command.ca first to talk through the approach.

## Setup

From `integrations/obsidian/`:

```bash
npm install
npm run dev     # watch mode
npm test        # vitest suite
npm run build   # typecheck + production build
```

To try changes in Obsidian, run `./install.sh` to copy the built plugin into a vault (see the [README](README.md#install)).

## Changes

- Run `npm run build` and `npm test` before committing; both must pass.
- If your change is user-visible, update `README.md` and add a `CHANGELOG.md` entry. Bump the version in `manifest.json` and `package.json` per the [release checklist](CLAUDE.md#release-checklist).
- Keep each commit to one change. Unrelated cleanup goes in its own commit.

## Reporting bugs

Email [support@space-command.ca](mailto:support@space-command.ca) with:

- The plugin version (Settings › Community plugins).
- Your Obsidian version (Settings › About).
- The steps to reproduce it.
- Your Space Command version, if it's about switching between the apps.
