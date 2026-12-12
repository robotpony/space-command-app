# Shared rules

Space Command's tag and block rules in TypeScript, used by the integrations that run inside other editors: Space Command for Obsidian (`../obsidian/`) and Space Command for VS Code (`../vscode/`). Each bundles these files into its own build. Space Command's rules win: a rule that differs from the Mac app's is a bug here, and rule questions go to the Space Command commander session.

| File | What it holds |
|------|---------------|
| `src/tags.ts` | The tag vocabulary and line-in/line-out write rules (complete, reopen, priority, focus, snooze and snooze dates, tidy, convert, anchor text) |
| `src/levels.ts` | Tags at the block and file levels |
| `src/taskFiles.ts` | The well-known task files (`PLAN.md`, `TODO.md`, …) |
| `src/blocks.ts` | The block model: a heading and its lines |
| `src/blockOps.ts` | Block operations: sort, cut and append for moves, progress |
| `src/lineOps.ts` | Targeting for tag commands and their per-line edits |
| `src/landing.ts` | Line finding for switching to and from Space Command |
| `src/mentions.ts` | `@handle` extraction and the team note's line format |
| `src/types.ts` | `TeamMember` |

## Rules

- Pure: `string[]` lines and 0-based line numbers in, plain values out. No runtime dependencies, and never an `obsidian` or `vscode` import.
- Integrations import by relative path (`../../shared/src/tags` from `obsidian/src/`), so no alias or package link is needed.
- The Obsidian helper session owns this folder. Another session changes it with its OK.
- Change it only with this folder's tests and every integration's tests passing, and tell the other sessions what changed. A change here bumps each integration's version, since it ships inside them.

## Commands

```bash
npm install
npm test             # vitest
npm run typecheck    # tsc, no emit
```

The Obsidian plugin's `npm install` installs this folder too, and its `npm test` runs these tests after its own.
