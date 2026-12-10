# Requirements: headless Space Command on Linux

Draft 2, 2026-12-10, for Bruce's review. It says what the first non-Mac Space Command must do, not how. Design specifications follow once these are agreed. Findings behind it: [`README.md`](README.md) and [`watching.md`](watching.md).

## Summary

The first port is headless Space Command on Linux: the engine running as a background service, an MCP server, the `sc` CLI and a simple config tool, with no desktop app. It uses the same rules for reading and writing files as the Mac: the same tags, the same task files, and the same verified, undoable writes.

The same headless engine should also run on macOS, beside or without the app, and should be the base for a hosted (SaaS) version if that goes ahead. Windows waits until there are people willing to test it, or until Bruce has a Windows machine (Bruce, 2026-12-10).

## Problem

Space Command runs only on macOS 26. The files it reads are plain Markdown in git repos, and the same repos are often cloned on Linux machines (workstations, servers, WSL, dev containers), where nothing reads them except the per-file editor integrations. Those keep no index by design, so they can't show tasks across projects, the focus, project health or posts.

Coding agents increasingly run where there's no desktop: over SSH, in containers, in the cloud. An MCP server is how they'd use Space Command, and a server needs no window.

We don't know how many people want this. Nobody has asked for it yet, as far as this study knows.

## Who it's for

1. Developers who use Space Command on a Mac and also work on Linux (a second machine, a server, WSL).
2. Developers who drive Claude Code and other agents on Linux, and want their agents to read and keep plans, tasks and questions in Space Command's formats.
3. Later, a hosted version's users, if Bruce goes ahead with one.

## Definitions

- **Engine:** `SpaceCommandCore` and `SpaceCommandIndex`, plus the app-held state moving into the planned `SpaceCommandEngine` (`docs/design/mcp/architecture.md` › Build plan), run as its own process.
- **MCP server:** the relay each Claude Code session starts, which talks to the engine.
- **Config tool:** whatever the user uses to grant folders, set the few settings the engine needs, and see its state. Its form (CLI commands, a local web page, or both) is for the design spec.

## Requirements

### R1. One set of rules

- R1.1 The engine MUST parse, rank and write files exactly as on the Mac. A file read on Linux and on a Mac MUST give the same items, in the same order, with the same states.
- R1.2 There MUST be one implementation of the parsers and mutations (Swift `SpaceCommandCore`). The port MUST NOT add another copy of the tag rules.
- R1.3 Core's and the index's test suites MUST pass on Linux in CI before a Linux build ships.
- R1.4 The Linux engine and the Mac engine MUST be the same code, with platform back ends behind a seam, not a fork.

### R2. Files stay sacred

- R2.1 Every write MUST follow the Writer's steps (`docs/architecture.md` › Writes): re-read, locate by anchor, journal, splice, re-read again, write in place, re-index.
- R2.2 Writes MUST keep encoding, BOM, line endings and the trailing newline exactly.
- R2.3 A write SHOULD keep the file's inode.
- R2.4 Scanning MUST never write.
- R2.5 Writes from MCP sessions MUST obey the engine's write setting (`docs/design/mcp/brief.md`), and every write MUST go in the write log with the session that made it.

### R3. Folder access

- R3.1 The user MUST name each root through the config tool; the engine reads nothing else.
- R3.2 Symlinks MUST NOT be followed unless the user approves each one, as on the Mac.
- R3.3 A root that's moved, deleted or unmounted MUST show as unavailable, never be silently dropped or re-pointed.
- R3.4 `.spacecommand.toml` MUST mean the same on every platform.

### R4. Watching

- R4.1 While running, the engine MUST pick up changes through inotify, without polling.
- R4.2 At launch, and after an inotify overflow, the engine MUST walk each root, comparing stat results with the index, and parse only files that changed.
- R4.3 When the inotify watch limit stops it watching everything, the engine MUST keep working by walking that root on a timer, and MUST tell the user once, with the command that raises the limit. It MUST NOT raise the limit itself.
- R4.4 The engine SHOULD walk every root on a slow timer as a safety net, which also covers network and FUSE filesystems.
- R4.5 Idle CPU SHOULD be near zero. A launch walk at the scale target (about 200 repos, a few thousand Markdown files) SHOULD finish within a budget set after it's measured on Linux.
- R4.6 Watching MUST sit behind one change-source interface shared by every platform, where a token's answer is either the changed paths or "history lost, walk" (`watching.md` › Change sources). On Linux, tokens come from the engine's own journal and last only while it runs.

### R5. Running headless

- R5.1 The engine MUST run without a display, as a systemd user service, and SHOULD also run in the foreground for containers.
- R5.2 Only one engine MUST run per user and data folder.
- R5.3 Its data MUST live in the XDG folders (`$XDG_DATA_HOME`, `$XDG_STATE_HOME`), with the index a disposable cache, as on the Mac.
- R5.4 The engine MUST accept connections only from the same user on the same machine (a Unix socket with user-only permissions). Anything wider waits for the SaaS decision.

### R6. MCP server

- R6.1 The MCP server MUST offer the same tools, instructions and prompts on Linux as on the Mac.
- R6.2 It MUST start from Space Command for Claude Code, so installing the plugin is the whole setup apart from the engine.
- R6.3 When the engine isn't running, it MUST say so and how to start it, never fail silently.

### R7. The `sc` CLI and the plugin

- R7.1 `sc` MUST run on Linux, including `sc writes` and `sc answers`, reading from the XDG folders.
- R7.2 Space Command for Claude Code MUST work on Linux: no `pbcopy`, `osascript` or `~/Library` paths without a Linux replacement. Copying to the clipboard MAY be skipped where there's no display.

### R8. Config tool

- R8.1 It MUST add, list and remove roots, and show each root's state: scanning, watching, partly watched (limit reached), or unavailable.
- R8.2 It MUST set the engine's settings that matter headless: the MCP write setting, ignores, and the stale-after days. Settings that only make sense in the Mac app's UI (panel, appearance, hotkeys) are out.
- R8.3 It MUST explain what it will write before it writes a `.spacecommand.toml`, as Settings › Folders does.
- R8.4 It SHOULD work over SSH, with no display.

### R9. Distribution

- R9.1 The Linux build MUST ship as something that runs without a sandbox around file access: a static binary in a tarball, with `.deb`, `.rpm` or a Homebrew formula as options for the design spec.
- R9.2 Both x86-64 and arm64 MUST be built.
- R9.3 Updates MUST be opt-in, as on the Mac.
- R9.4 The licence terms MUST be the same as the Mac app's unless Bruce decides otherwise.

## Out of scope

- Windows, until there are testers or a Windows machine.
- A Linux desktop app (tray, panel). Revisit after the headless release has users.
- The Clipboard tab, Preview and opening files in editors: they need a desktop.
- A hosted version. These requirements only keep it possible (R1.4, R5.4).
- iPadOS and other mobile platforms.

## Success criteria

- Core's and the index's tests pass on Linux in CI.
- On the demo world, `sc` and the MCP server give the same answers on Linux and on the Mac.
- A Claude Code session on Linux can read the focus, list a project's tasks and tick one, with the write logged.
- A launch walk at the scale target meets the budget from R4.5.
- Reaching the watch limit is reported and the engine keeps working.

## Open questions

1. Does the headless engine on macOS ship with this, or wait for the MCP engine split on the Mac?
2. Should the port wait for the MCP engine split, or should the platform seam go in now?
3. Who builds it: the coder, this session, or a new lane? Who owns Linux CI?
4. May this session start Docker Desktop for Linux builds? It opens a window.
5. What form should the config tool take: `sc` commands, a local web page, or both? A web page would carry over to a hosted version.
6. Does a hosted version change any of these requirements now, for example the licence, accounts, or how roots are named?
7. Is the free, not-open-source licence the same for a Linux build?
8. What counts as enough interest to start Windows, or a Linux desktop app?
