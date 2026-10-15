# Space Command Architecture

Early architecture decisions for Space Command (␣⌘). Nothing is built yet. This records what we've decided, why, and what's still open.

## Principles

1. **Smart, but never presumptuous.** The tool notices things (a folder that looks like a project, a tag that matches a repo, docs that have drifted) and *suggests* or *guides*. It does not act on its guesses. Every inference is visible and can be overridden.
2. **The user's files are sacred.** Files are the source of truth and may be work in progress. Every write is verified, minimal, and can be undone. When in doubt, refuse and explain.
3. **Supplementary, not primary.** It's a sidebar and a tray icon. It's quiet by default, with no notifications unless the user opts in.
4. **Cheap at rest.** Near-zero idle CPU. Use macOS change tracking instead of polling or rescanning.
5. **Convention first, configuration second.** Detect by the patterns people already use (`.git`, `PLAN.md`, Hugo config, front-matter). Configuration exists for exceptions and overrides.

## Platform

- **Distribution:** Mac App Store, so the app is sandboxed.
- **Minimum OS:** macOS 26. Swift 6 strict concurrency, Observation, current MenuBarExtra and window APIs, Liquid Glass. No back-compat code.
- **Scale target:** personal. A few roots, around 200 repos, a few thousand Markdown files. Optimise for an instant UI and quiet idle, not for huge monorepos.

## Sandbox consequences

- **Folder access:** the user grants each root (e.g. `~/projects`, `~/notes`) through an open panel. We persist security-scoped bookmarks and start or stop access around use. A parent grant covers everything below it.
- **No `git` binary:** `/usr/bin/git` is an `xcode-select` shim and fails in the sandbox. We don't need git state for v1. Activity comes from reading `.git/HEAD` and the tail of `.git/logs/HEAD` directly. No libgit2.
- **No Accessibility API:** the clipboard tools can't read a selection or paste into other apps. They work through the clipboard, the Services menu, and an in-app panel.
- **No `~/.config`:** user-editable config lives in granted roots (see Configuration).

## Scanning and change detection

- **FSEvents per root** with file-level events. Persist the last event ID per root. On launch, replay events since that ID, so restarts don't need a full walk.
- **Full walk** only on first grant, or when FSEvents reports lost history (`MustScanSubDirs`, IDs wrapped, root changed).
- **Staged checks:** inode, mtime and size are compared against the index first. Hash only when they differ. Parse only when the hash differs.
- **Pruning:** skip `node_modules`, `.build`, `DerivedData`, `.git` internals and similar. Honour `.gitignore`. Only read text types we understand.
- **Cloud placeholders:** iCloud and Dropbox files that have been evicted are never downloaded. They show as "not downloaded" and get indexed once they're local. Writes to them are refused.
- **Own-write echoes:** the hash of every write we make is recorded, so the FSEvents event it causes isn't treated as a user change.

## Storage

- **The index is a disposable cache.** It's SQLite via GRDB, in the app container. Deleting it costs one rescan and loses nothing.
- **Rows:** roots (bookmark, FSEvents ID), files (path, inode, mtime, size, hash, local/evicted), items (parsed, with anchor), projects (detected or promoted).
- **App-side state** lives in the same database, kept apart from the cache tables, because it can't be rebuilt from files. That covers UI state, overrides, dismissed suggestions, and the write journal.

## State: hybrid

- **Meaningful state lives in files as tags:** done (`#todone`, `[x]`, strikethrough), priority (`#p0`–`#p4`), `#focus`, snooze. This keeps plain text authoritative and lets it sync between machines for free.
- **UI-only state lives app-side:** collapsed sections, ordering, dismissed reminders, link overrides. Plain text has no IDs, so this state is keyed by a fuzzy **anchor**: file path, normalized line text, the heading above it, and a hash of the lines around it. App-side state whose item can no longer be found is quietly dropped.

## Writes

Every mutation goes through one Writer, with a serial queue per file:

1. **Re-read** the file and compare its hash with the hash we parsed.
2. **Locate** the target by its anchor (content, not line number). If the file changed, re-parse and re-locate. If the target is missing or matches more than once, **refuse** and say why.
3. **Journal** the original bytes before writing.
4. **Splice** the minimal change, keeping encoding, BOM, line endings (including CRLF) and the trailing newline exactly as they were.
5. **Write in place**, keeping the same inode so hardlinks, xattrs and editors' file identity survive.
6. **Record** the written hash for echo suppression.

The journal covers both undo (any action can be reversed from the app) and crash recovery. On launch, incomplete journal entries are checked against the file, and the user is offered a restore. The app never commits to git.

## Projects

**A project is a folder that was detected or promoted.**

- **Detected:** `.git` directory, Hugo config, and other conventions.
- **Promoted:** any folder the user marks as a project, including a vault or a folder inside one (e.g. a book). This is set in the UI (stored app-side) or in the root `.spacecommand.toml`.
- **Suggested:** non-repo folders with project signals (a `PLAN.md`, chapter-numbered files, a `project:` front-matter note) get a one-time "Treat as project?" suggestion. Promotion is never automatic.
- **Vaults are sources by default.** Their items go to projects through tags.
- **Tag linking:** a tag whose slug exactly matches a project folder name links to that project automatically. The link shows as a chip on the project, and the user can unlink or redirect it (stored app-side). Tags that match no project become lightweight tag-only groups.

## Project health (v1)

- **Recency:** last commit (`.git/logs/HEAD`) or last file change. Flags stale projects.
- **Doc drift:** a `reviewed:` or `updated:` front-matter date in the project's chosen doc, compared with activity. Flagged when activity is N days newer. The fix is to bump the date, and the app offers to do it.
- **Setup conventions:** missing README, LICENSE, CHANGELOG, CLAUDE.md, etc. Shown as suggestions, not errors.

Git working state (dirty, unpushed, branch) is out of scope for v1.

## UI surface

- **Tray popover** (`MenuBarExtra`) for a quick glance.
- **Dockable panel:** a floating, non-activating panel that can attach to a screen edge, for working sessions. A hotkey toggles it.
- **Notifications are off by default.** The tray badge carries signal. Each notification type is opt-in.
- **Settings:** the native Settings window. Short and plain.

## Configuration

- **Global settings** live in the Settings UI.
- **Per-root `.spacecommand.toml`** is optional. It sits inside a granted root, so it can be read and hand-edited, and it carries root-level ignores, promotions and custom task formats.
- **Per-project overrides** are inferred first, then adjusted in the UI and stored app-side. Nothing new is added to repos.

## Clipboard tools

- **Hotkey:** transform the clipboard in place (e.g. reflow Markdown copied from a terminal), then paste.
- **Services menu:** transform selected text in any app.
- **Panel tool:** before/after preview in the sidebar, then copy.

## Modules

```
SpaceCommandCore      pure Swift package, no I/O
  Parsers             tagged lines, ### sections, PLAN.md, front-matter, custom formats
  Mutations           text in → text out (complete, re-prioritize, snooze), anchor matching
  Model               Item, Project, Anchor, HealthSignal

SpaceCommandIndex     actors, file I/O
  RootAccess          security-scoped bookmarks, start/stop access
  Watcher             FSEvents per root, persisted event IDs, replay, MustScanSubDirs
  Scanner             prune → stat check → hash → parse → upsert
  Store               GRDB schema, queries, app-side state and overrides
  Writer              per-file queue, verify → journal → in-place splice → echo suppression
  Health              recency, doc drift, conventions

SpaceCommandApp       SwiftUI
  TrayPopover, DockPanel, Settings, ClipboardTools (hotkey, Services, panel)
```

Testing is concentrated on Core, using a fixture corpus informed by warped-command's `src/__tests__/`. The Writer gets its own adversarial tests: concurrent edits, CRLF, BOM, a file deleted or evicted mid-write, crash between journal and write.

## Open questions

1. **Anchor matching:** the exact fallback order, and how ambiguous matches are shown to the user.
2. **Tag vocabulary:** whether to collapse `#future` / `#snooze` / `#snoozed` into one tag, and whether snoozes carry dates (e.g. `#snooze/2026-11-01`).
3. **Custom task-file formats:** the declarative syntax in `.spacecommand.toml` (glob plus pattern).
4. **Hugo and blog posts:** detection, archetypes, and creating new posts (the first feature that creates files rather than editing them).
5. **Global hotkey defaults:** ⌘Space belongs to Spotlight. Something like ⌥⌘Space?
