# Porting Space Command to Windows and Linux

A study of whether Space Command can run on Windows and Linux, and how. Bruce picked the two platforms on 2026-12-10. This work lives on the `porting` branch, which is kept up to date with `main`. It starts with requirements ([`requirements.md`](requirements.md)), then design specifications. Nothing in the app has changed.

## Direction (Bruce, 2026-12-10)

Linux first, headless: the engine as a service, an MCP server and a simple config tool, with no desktop app. The same headless engine could run on macOS too, and could be the base for a hosted (SaaS) version. Windows waits until there are people willing to test it, or until Bruce has a Windows machine. The file watcher is the biggest risk, so it has its own survey: [`watching.md`](watching.md).

Decided the same day: the engine gets one change-source interface ("what changed since this token?"), filled by FSEvents on macOS, the engine's own inotify journal on Linux, the USN journal on Windows later, and git commits for a hosted version. A full FSEvents for Linux, a root daemon that keeps history from boot, is out of scope: it would help other projects, but it isn't Space Command's to build (`watching.md` › Change sources).

## Summary of the first study

A port is viable, and should start with the engine. About 18,500 lines of Swift (`SpaceCommandCore` and `SpaceCommandIndex`) should build on Windows and Linux with small, contained changes. The 32,100-line Mac app does not carry over: SwiftUI and AppKit exist only on Apple platforms.

The engine split already planned for the MCP server (`docs/design/mcp/architecture.md` › Build plan) is the right seam. A headless engine with platform back ends for watching and file facts would give Windows and Linux users the CLI, the MCP server and an editor view. A desktop shell can come after that, chosen once we know who uses it.

One core decision doesn't hold on Linux. FSEvents lets a restarted app replay changes from a stored event ID, and Linux has no equivalent. On Linux, every launch walks each root again, comparing stat results against the index. Windows can resume through the NTFS change journal (USN), but that still needs checking without admin rights.

Not yet verified: none of this has been compiled on Linux or Windows. The findings below come from reading the code. A Linux build in Docker is the next check, and starting Docker Desktop opens a window, so it waits for Bruce's go-ahead.

## Sizes

| Part | Swift lines | Carries over |
|---|---|---|
| `SpaceCommandCore` | 10,142 | Yes, with two files moved or changed |
| `SpaceCommandIndex` | 8,396 | Mostly; the watcher, root access and file facts need per-platform back ends |
| Tests (`Tests/`) | 11,452 | Core's should; the index's watcher and writer tests need platform variants |
| App (`App/Sources`, 75 files) | 32,108 | No |
| `integrations/shared` (TypeScript) | 1,875 | Yes |

## 1. What carries over as-is

`SpaceCommandCore` keeps its promise of no I/O. It imports only Foundation, apart from two files, and the Foundation it uses exists in swift-corelibs-foundation on both platforms: `NSRegularExpression`, `DateFormatter`, `ISO8601DateFormatter`, `Calendar`, `Locale`, `CharacterSet`, `URLComponents`, `JSONEncoder`, Swift `Regex`, and `Synchronization.Mutex` (Swift 6).

Apple-only or at-risk uses in Core:

| Where | What | Fix |
|---|---|---|
| `Sources/SpaceCommandCore/PanelToggle.swift:1` | `import CoreGraphics` for `CGRect` | Import Foundation (corelibs defines `CGRect` and `CGFloat`), or move it to the app: it's panel geometry |
| `Sources/SpaceCommandCore/DockedFrame.swift:1` | `import CoreGraphics` | Same; it's the Mac panel's docking maths |
| 52 sites across Core | `(path as NSString).lastPathComponent`, `pathExtension`, `deletingPathExtension`, `deletingLastPathComponent`, `abbreviatingWithTildeInPath` | Present in corelibs. On Windows they handle `\` and drive letters differently, so check every path Core builds by joining with `/` |
| `Sources/SpaceCommandCore/Parsers/HugoNewPost.swift:48` | `String.folding(options:locale:)` | Present in corelibs; check the results match (slugs) |
| `Sources/SpaceCommandCore/Open/Editor.swift` | Editor profiles are Mac apps (Xcode, BBEdit, Nova, iA Writer) | Data, not API: needs a per-platform editor list |

Core's tests use `Bundle.module` fixtures and Swift Testing, both of which work on Linux and Windows.

## 2. What is macOS-bound in SpaceCommandIndex

| Piece | macOS today | Linux | Windows |
|---|---|---|---|
| Watching | FSEvents, `Watcher.swift:1-117` (`CoreServices`) | inotify: one watch per folder, no history. fanotify needs `CAP_SYS_ADMIN` | `ReadDirectoryChangesW`: one handle per root, recursive, no history |
| Resume from a stored ID | `lastEventID` plus volume UUID (`Watcher.swift:19`, `:64-69`) | **None.** Walk every root at launch, with the staged stat check | NTFS USN change journal: store the journal ID and last USN per volume, and walk again if the journal wrapped or was recreated. Not on FAT, exFAT or network shares. Needs checking without admin rights (`FSCTL_READ_UNPRIVILEGED_USN_JOURNAL`) |
| Root access | Security-scoped bookmarks, `RootAccess.swift:15-68` | Plain paths. A moved or renamed root is lost | Plain paths, or a file ID to follow a moved root |
| Hashing | `CryptoKit` `SHA256`, `FileFacts.swift:1`, `:60` | swift-crypto (`Crypto`), same API | swift-crypto |
| File facts | `Darwin` `lstat`, `st_ino`, `st_flags`, `FileFacts.swift:2`, `:34-54` | Glibc `lstat`; same fields, no `st_flags` | No useful `st_ino`; use `GetFileInformationByHandle` for the file ID |
| Evicted cloud files | `SF_DATALESS`, `FileFacts.swift:21`, `:46` | No standard placeholder; treat every file as local | Cloud Files placeholders (OneDrive): `FILE_ATTRIBUTE_RECALL_ON_DATA_ACCESS` |
| Real paths | `Darwin.realpath`, `FileFacts.swift:125` | `realpath` | `GetFinalPathNameByHandleW` |
| Durable writes | `F_FULLFSYNC`, `Writer/FileIO.swift:52` | `fsync` | `FlushFileBuffers` |
| Keep attributes on undo | `listxattr`/`getxattr`/`fsetxattr` with Darwin's signatures, `Writer/FileIO.swift:83-114` | Linux xattr calls take different arguments | Alternate data streams; probably skip |
| Exclusive create, no-follow | `O_EXCL \| O_NOFOLLOW \| O_CLOEXEC`, `Writer/FileIO.swift:30`, `:126` | Same flags | `CreateFileW` with `CREATE_NEW`; Windows has no `O_NOFOLLOW`, so check for reparse points |
| Store | GRDB 7.11.1 on SQLite | GRDB builds against system SQLite (`libsqlite3-dev`). Its README says Linux support comes from contributors and isn't tested by them | No stated support. Unknown; could need a fork, or SQLite through another wrapper |

### What losing resume costs on Linux

The scale target is a few roots, about 200 repos, and a few thousand Markdown files. Bruce's `~/projects`, with the default ignores, has 7,323 folders and 2,042 `.md` and `.txt` files. A launch walk stats each file and hashes only the changed ones, so it should take seconds, not minutes. That still needs measuring on a Linux machine.

Watching 7,323 folders with inotify needs 7,323 watches. Kernels since 5.11 scale `max_user_watches` with memory (up to 1,048,576), so a current distribution has room, but an older one may sit at 8,192. When the limit is hit, the app has to say so and fall back to walking on a timer.

## 3. The app layer

The Mac app is 75 files and 32,108 lines, nearly all SwiftUI views, with AppKit for the panel (`DockPanel.swift`), the menu bar item (`StatusItem.swift`), the clipboard (`NSPasteboard`), opening files (`NSWorkspace`), hotkeys (Carbon), launch at login (`SMAppService`) and updates (Sparkle).

Some Mac features meet platform limits that no toolkit removes:

- **The tray.** Windows has a notification area. GNOME, the default on Ubuntu and Fedora, shows no tray icons without an extension; KDE does.
- **The docked panel.** Windows lets a window place itself at a screen edge. Wayland doesn't let an ordinary window choose its position; only layer-shell does, and GNOME doesn't offer it.
- **Global hotkeys.** Windows has `RegisterHotKey`. Wayland needs the desktop's GlobalShortcuts portal, which isn't on every desktop.
- **The Services menu** has no counterpart on either platform.
- **The clipboard** is easier on Windows (`AddClipboardFormatListener` reports changes) and varies on Linux (X11 and Wayland differ).
- **Distribution.** Windows needs Authenticode signing to get past SmartScreen. Linux packaging choices pull in different directions: Flatpak's sandbox brings back the folder-grant problems the Mac app dropped, while AppImage, `.deb` and `.rpm` don't sandbox.

Three ways to build the shell, with rough sizes (guesses, not estimates):

| Shell | What it takes | Gives up |
|---|---|---|
| Native per platform: WinUI 3 (C#) and GTK 4 | Two new UIs, each near the Mac view layer's size, talking to the engine as a separate process | Largest by far: three UIs to keep in step |
| Swift UI toolkits: swift-cross-ui, Adwaita for Swift, swift-winrt | One language, engine in process; tray, hotkeys and clipboard still per platform | The toolkits are young; it's unclear whether they can carry an app this size |
| Tauri (or Electron) over the engine process | One web UI for both platforms. Tauri's plugins cover the tray, global shortcuts, clipboard, autostart and updates. The design mocks are already HTML | Native look and Liquid Glass; a second UI codebase beside the Mac one; Electron adds about 100 MB |

## 4. Can the integrations cover it without a native app?

Partly. They run anywhere today, but they can't replace the app, because they're built not to index anything ("No index. A command reads the open document when it runs", `integrations/README.md`). They help on the open file; they don't gather tasks across 200 repos.

- `integrations/shared/` (1,875 lines) is a second copy of the line-level tag rules in TypeScript: completing, priority, focus, snooze and where a tag starts. It doesn't hold the parsers, task files, projects or health. It's a model for keeping two implementations in step, and a warning about what that costs (code review CR-9 and CR-10 are both drift between the copies).
- Space Command for VS Code runs on Windows and Linux as it is, and Obsidian runs there too.
- Space Command for Claude Code has Mac-only parts: `scripts/sc:39` reads `~/Library/Application Support/Space Command/writes.jsonl`; `copy-questions.py:38` uses `osascript`, and `:199` and `skills/agent-map/SKILL.md:15` use `pbcopy`. Each needs a per-platform path or command.

With a headless engine behind them, they could cover most of the daily value. VS Code would get a cross-project tasks view from the engine, and Claude Code would get the MCP server, without a desktop app.

## 5. Recommendation

Port the engine, then decide on a shell.

1. **Core in CI on Linux and Windows.** Fix the two `CoreGraphics` imports and the path handling, and run Core's tests on both. Small, and useful even if the port stops there.
2. **The engine, with platform back ends.** Do this as part of the MCP engine split, so there's one engine. Hide the watcher, root access and file facts behind protocols. Linux first (inotify, a walk at launch), then Windows (`ReadDirectoryChangesW`, with USN resume if it works without admin rights).
3. **Headless surfaces first.** A cross-platform `sc` CLI and the MCP server, plus a VS Code view fed by the engine.
4. **A desktop shell last**, once the headless engine has users. Tauri is the likeliest fit, because it's one UI for both platforms and the mocks are already HTML.

Trade-offs accepted: Linux users pay a walk at every launch; the Windows and Linux apps won't feel like the Mac app; and the engine's platform seam adds a layer to the code the Mac app depends on.

What can be reversed: steps 1 to 3 are cheap, and they help the Mac app too (the MCP engine, CI). Step 4 is where the cost lies, and it's where a wrong choice is hardest to undo, which is why it waits.

## What we don't know yet

- Whether Core and the index actually build on swift-corelibs-foundation. This is the next check: a Linux build in Docker, then a Windows build on a Windows machine or VM.
- Whether GRDB works on Windows.
- Whether the USN journal can be read without admin rights.
- How long a launch walk takes on Linux at the scale target.
- Who would use it. Nobody has asked for a Windows or Linux build yet, as far as this study knows; the GitHub Issues would say.
- Whether a Windows or Linux build changes the free, not-open-source licence or the release process (signing, a second update feed).

## Files

- [`requirements.md`](requirements.md): what headless Space Command on Linux must do. Draft 2, for Bruce's review.
- [`watching.md`](watching.md): how other projects watch files on Linux, and the proposed watcher.
- Design specifications follow once the requirements are agreed.
