# Requirements: Space Command on Windows and Linux

Draft, 2026-12-10, for Bruce's review. It says what a Windows or Linux Space Command must do, not how. Design specifications follow once these are agreed. Findings behind it: [`README.md`](README.md).

## Summary

Space Command should run on Windows and Linux with the same rules for reading and writing files as on the Mac: the same tags, the same task files, and the same verified, undoable writes. The first goal is the engine and its headless surfaces (a CLI and the MCP server). A desktop app follows only after that, and it doesn't have to look like the Mac app.

## Problem

Space Command runs only on macOS 26. The files it reads are plain Markdown in git repos, and the same repos are often cloned on Windows and Linux machines, where there's nothing to read them except the per-file editor integrations. Those integrations deliberately keep no index, so they can't show tasks across projects, Today's focus, project health or posts.

We don't know how many people want this. Nobody has asked for it yet, as far as this study knows.

## Who it's for

1. Developers who already use Space Command on a Mac and work on Windows or Linux too (a second machine, WSL, a Linux workstation).
2. Developers on Windows or Linux only, who find it through the site, VS Code or Claude Code.

## Definitions

- **Engine:** `SpaceCommandCore` and `SpaceCommandIndex`, plus the app-held state moving into the planned `SpaceCommandEngine` (`docs/design/mcp/architecture.md` › Build plan).
- **Headless surfaces:** the `sc` CLI, the MCP server, and editor integrations that read from the engine.
- **Shell:** a desktop app with a tray icon, a panel and settings.

## Requirements

### R1. One set of rules

- R1.1 The engine MUST parse, rank and write files the same way on every platform. A file read on Windows and on a Mac MUST give the same items, in the same order, with the same states.
- R1.2 There MUST be one implementation of the parsers and mutations (Swift `SpaceCommandCore`). A port MUST NOT add a third copy of the tag rules beside Core and `integrations/shared/`.
- R1.3 Core's test suite MUST pass on Linux and Windows in CI before any build for those platforms ships.

### R2. Files stay sacred

- R2.1 Every write MUST follow the Writer's steps (`docs/architecture.md` › Writes): re-read, locate by anchor, journal, splice, re-read again, write in place, re-index.
- R2.2 Writes MUST keep encoding, BOM, line endings and the trailing newline exactly. CRLF files are common on Windows, so they're the normal case there, not an edge case.
- R2.3 A file in a cloud placeholder state (OneDrive Files On-Demand on Windows) MUST NOT be downloaded by a scan, and writes to it MUST be refused, as on the Mac.
- R2.4 A write SHOULD keep the file's identity (same file ID) where the platform allows it.
- R2.5 Scanning MUST never write.

### R3. Folder access

- R3.1 The user MUST choose each root; the engine reads nothing else.
- R3.2 Symlinks, and Windows junctions and reparse points, MUST NOT be followed unless the user approves each one, as on the Mac.
- R3.3 A moved or renamed root SHOULD be detected and offered for re-granting, never silently dropped or silently re-pointed.
- R3.4 `.spacecommand.toml` MUST mean the same on every platform, with paths in it written with `/`.

### R4. Watching and cost at rest

- R4.1 The engine MUST pick up changes without polling while running: inotify on Linux, `ReadDirectoryChangesW` on Windows.
- R4.2 On Windows, the engine SHOULD resume from a stored change-journal position at launch, falling back to a walk.
- R4.3 On Linux, the engine MUST walk each root at launch, comparing stat results against the index, and parse only changed files.
- R4.4 When a platform limit stops watching (the inotify watch limit, a network share), the engine MUST say so, and MUST fall back to walking on a timer the user can see.
- R4.5 Idle CPU SHOULD be near zero, as on the Mac. A launch walk at the scale target (about 200 repos, a few thousand Markdown files) SHOULD finish within a budget to be set after it's measured.

### R5. Headless surfaces (first release)

- R5.1 The `sc` CLI MUST run on Windows and Linux, including `sc writes` and `sc answers`, with each platform's own data folder (`%APPDATA%`, `$XDG_DATA_HOME`) in place of `~/Library/Application Support`.
- R5.2 The MCP server MUST run on both, with the same tools as on the Mac.
- R5.3 Space Command for Claude Code MUST work on both: no `pbcopy`, `osascript` or Mac paths without a per-platform replacement.
- R5.4 Space Command for VS Code SHOULD gain a cross-project view fed by the engine when one is running, and MUST keep working on its own when none is.

### R6. Desktop shell (later)

- R6.1 A shell MAY follow the headless release. Whether to build one is decided after R5 ships.
- R6.2 If built, it MUST offer Today, Tasks and Posts; the Clipboard tab MAY wait.
- R6.3 It MUST still work on desktops that limit what an app can do: GNOME without a tray, and Wayland, where an app can't place its own windows or always register a global hotkey. Each missing feature MUST be explained to the user, never left out silently.
- R6.4 It MUST NOT make the Mac app worse. The Mac app stays SwiftUI.
- R6.5 Opening files MUST use each platform's editors and URL schemes (VS Code, Cursor, Zed, JetBrains, Obsidian, Typora), with the system default last.
- R6.6 Preview (running `hugo server` and the other site tools) SHOULD work, finding the tools on the user's `PATH`.

### R7. Distribution

- R7.1 Windows builds MUST be code-signed (Authenticode).
- R7.2 Linux builds SHOULD ship in a format that doesn't sandbox file access (AppImage, `.deb`, `.rpm`). A Flatpak MAY come later, only if folder grants work through its portals.
- R7.3 Updates MUST be opt-in, as on the Mac, and send only the version.
- R7.4 The licence terms MUST be the same on every platform unless Bruce decides otherwise.

## Out of scope

- iPadOS and other mobile platforms.
- A web or hosted version: the engine reads local folders only.
- Rebuilding the Mac app in a cross-platform toolkit.
- The Services menu (no counterpart), Liquid Glass, and the menu bar dot's exact look.
- WSL as a separate target: the Linux build covers it, and a Windows build reading files inside WSL is an open question.

## Success criteria

- Core's and the index's tests pass on Linux and Windows in CI.
- On the demo world, `sc` and the MCP server give the same answers on Linux, Windows and the Mac.
- A Linux launch walk at the scale target meets the budget from R4.5.
- A Windows CRLF file round-trips through complete and undo with identical bytes.
- Measured interest: to be defined, for example GitHub issues or downloads, before the shell decision in R6.1.

## Open questions

1. Is a headless first release (CLI, MCP, VS Code view) enough to call it a port, or does Bruce want a desktop app from the start?
2. Should the port wait for the MCP engine split, or should the platform seam go in now?
3. Who builds it: the coder, this session, or a new lane? Who owns Windows and Linux CI?
4. Is a Windows machine or VM available for testing, and may this session start Docker Desktop for Linux builds? (It opens a window.)
5. Should Windows and Linux builds have a separate update feed and release script, or extend `tools/release.sh`?
6. Does the free, not-open-source licence change for other platforms?
7. What counts as enough interest to build the shell?
