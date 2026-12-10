# Watching files on Linux: how other projects do it

A survey for the Linux port, 2026-12-10, at Bruce's request: the file watcher is the port's biggest risk. Part of the [porting study](README.md).

## Summary

No Linux project we found resumes from a stored position the way FSEvents does, because the kernel doesn't keep a change history. They all do the same thing instead. While running, they watch with inotify, one watch per folder. At start, and after any overflow, they walk the tree and compare what they find with their own database. Most also walk on a timer, as a safety net.

That's the design Space Command's index already has on the Mac for lost history (`MustScanSubDirs`): a stat walk against the index, hashing only what changed. On Linux, that path becomes the normal launch. The risk is cost and limits, not a missing capability, and both look manageable at Space Command's scale.

Recommendation: inotify while running, a stat walk at launch and after an overflow, a slow safety-net walk while running, and a clear message when the watch limit is reached. No Watchman dependency and no fanotify.

## The options on Linux

| Mechanism | History across restarts | Recursive | Privileges | Notes |
|---|---|---|---|---|
| inotify | None | No: one watch per folder, added as folders appear | None | Queue can overflow (`IN_Q_OVERFLOW`); per-user limits on watches and instances |
| fanotify, filesystem marks | None | Yes, a whole filesystem | `CAP_SYS_ADMIN` | Unprivileged users get inode marks only, which are no better than inotify |
| Polling | Not needed | Yes | None | Costs CPU and disk at rest, against principle 4 |
| Watchman (a daemon) | No real history; a restarted Watchman crawls again | Built on inotify | None | A separate install; its clocks only help while the daemon stays up |

fanotify's unprivileged mode (from the 2021 patch series) excludes mount and filesystem marks, the features that would make it worth using ([kernel patch](https://lore.kernel.org/r/20210304112921.3996419-3-amir73il@gmail.com), [follow-up](https://lore.kernel.org/all/YL9gzn71T82YOdbF@kroah.com/t/), [fanotify_mark(2)](https://man7.org/linux/man-pages/man2/fanotify_mark.2.html)). Git's Linux fsmonitor patches chose inotify for the same reason ([git mailing list](https://lore.kernel.ime.usp.br/git/pull.2147.v6.git.git.1772050636.gitgitgadget@gmail.com/)).

## What other projects do

| Project | While running | At start | Safety net | Watch limit reached |
|---|---|---|---|---|
| Syncthing | inotify (built-in watcher) | Full scan against its database | Full rescan hourly when the watcher is on ([config](https://docs.syncthing.net/users/config.html), [forum](https://forum.syncthing.net/t/linux-are-periodic-full-rescans-really-needed-when-fs-watcher-is-enabled/12548)) | A folder whose watch fails isn't watched; scans still run ([forum](https://forum.syncthing.net/t/filesystem-watcher-error-debian-buster/15944)) |
| GNOME Tracker (LocalSearch) | inotify | Recursive crawl, comparing mtimes with its database ([list](https://lists.gnome.org/archives/tracker-list/2010-September/msg00013.html)) | Crawl interval setting | Turns monitors off during the crawl on large trees, about 4 times faster ([commit](https://mail.gnome.org/archives/commits-list/2017-July/msg03218.html)) |
| KDE Baloo | inotify | Checks its index | | Logs "reached the inotify folder watch limit" and ignores changes ([source](https://api.kde.org/frameworks/baloo/html/filewatch_8cpp_source.html)) |
| @parcel/watcher (VS Code and others) | inotify | `getEventsSince` a snapshot: a brute-force walk on Linux, fast only through Watchman ([README](https://unpkg.com/@parcel/watcher@2.6.0/README.md)) | | Errors |
| Rust `notify` (used by many Rust tools) | inotify, recursive by adding a watch per folder | Not covered | `PollWatcher` for filesystems without events ([docs](https://docs.rs/notify/9.0.0-rc.6)) | Errors with "no space left on device" |
| Git fsmonitor | inotify (patches in review, v15 in April 2026) | Rebuilds its state | | A clearer error message ([docs](https://www.kernel.org/pub/software/scm/git/docs/git-fsmonitor--daemon.html)) |
| Watchman | inotify | Crawls again; restart is slow on large trees ([Wez Furlong](https://lore.kernel.org/linux-fsdevel/8486261f-9cf2-e14e-c425-d9df7ba7b277@fb.com/)) | Recrawls after overflow | Errors |
| VS Code, JetBrains | inotify, through their watchers | | | A warning that asks the user to raise `max_user_watches` ([JetBrains](https://intellij-support.jetbrains.com/hc/en-us/articles/15268113529362)) |

Lessons from these:

1. **A walk at start is normal.** Nobody avoids it; they make it cheap by comparing stat results with a database.
2. **A folder's mtime doesn't help much.** It changes only when an entry in that folder is added, removed or renamed, not when a file in it is edited or something deeper changes. So a walk still has to stat every file it cares about ([Tracker list](https://lists.gnome.org/archives/tracker-list/2009-April/msg00062.html)).
3. **The watch limit is the common failure.** Every project above has a support page or error about it. The ones that handle it well say so plainly and keep working by scanning.
4. **Races during the walk.** Tracker misses files made while its first crawl runs ([issue](https://gitlab.gnome.org/GNOME/tracker-miners/issues/79)). Set up watches before or during the walk, and queue events that arrive while it runs.
5. **Inotify has no file IDs for renames.** A rename arrives as two events joined by a cookie, or as two unrelated events if one side is outside the watch. `notify`'s file-ID cache works only on FSEvents and Windows. Space Command already treats every event path as a hint to stat, which covers this.

## Limits on a current distribution

- `max_user_watches`: 8,192 until kernel 5.11; since then, 1% of memory, between 8,192 and 1,048,576 ([kernel patch](https://lore.kernel.org/lkml/20201029194256.7954-1-longman@redhat.com/)). Some distributions set their own value (65,536 is common).
- `max_user_instances`: 128 per user. One inotify instance can hold every root's watches, so Space Command needs one.
- The limits are per user, shared with VS Code, JetBrains, Syncthing and the rest. An IDE can use tens of thousands of watches on its own ([Cursor forum](https://forum.cursor.com/t/linux-extensionhost-filewatcher-exhaust-inotify-limit-65k-blocks-vite-dev-tools-enospc/162635)).

## Space Command's size

On Bruce's Mac, `~/projects` with the default ignores (dot folders, `node_modules`, `.build`, `DerivedData`) has 7,323 folders, so it needs about 7,300 watches. That's under every limit since 5.11, but close to the old 8,192 and a large share of a busy developer's budget. Honouring `.gitignore`, as the scanner already does, would cut it further.

A warm walk of the same tree with `find` (listing about 622,000 entries, statting none of them) took 0.45 s on the Mac. The real launch walk stats only the text files in scope: about 2,000 `.md` and `.txt` files here. A cold cache on Linux will be slower. It needs measuring on Linux before setting the budget in requirements R4.5.

## Proposed design for the Linux watcher

This sketches the shape for the design spec; it isn't the spec yet.

1. **One inotify instance** for all roots. Add a watch per folder the scanner would enter, using the same ignore rules, so ignored trees cost no watches.
2. **At launch:** start the watches, then walk each root with the staged check (stat, then hash, then parse). Events that arrive during the walk go into the same queue.
3. **On `IN_Q_OVERFLOW`,** or when a watched folder is replaced: walk that root again, as `MustScanSubDirs` does today.
4. **On a full watch limit (`ENOSPC`):** keep the watches already made, mark the root as partly watched, walk it on a timer (every 10 minutes, say; to be decided), and tell the user once in the config tool and the CLI, with the `sysctl` line to fix it. Never raise the limit ourselves.
5. **A safety-net walk** every few hours while running, cheap because it's stat only. This also covers network filesystems (NFS, SMB) and FUSE mounts, where inotify doesn't see changes made from other machines.
6. **Tokens come from the engine's own journal** (Change sources, below). They're good only while the engine runs; at launch every root's token reads as lost, so the index's "lost history" path becomes the launch path.

## Change sources (decided, Bruce, 2026-12-10)

The engine gets one change-source interface instead of a Linux copy of FSEvents. A change source does two things: it starts watching a root, and it answers "what changed since this token?" A token is a saved position in a change history. The answer is either a set of paths to stat, or "history lost, walk this root", which is today's `MustScanSubDirs` case. Every client (the index, the MCP server, `sc`, any later app) asks the same question the same way on every platform.

| Platform | Source | Resumes across restarts |
|---|---|---|
| macOS | FSEvents, as today | Yes, from the stored event ID |
| Linux | inotify, written by the engine to its own journal (a table in the index, with increasing IDs) | Only while the engine runs. Logout to login, a crash or an overflow reads as "history lost" |
| Windows, later | NTFS change journal (USN) | Yes, if it reads without admin rights |
| Hosted, if built | Git commits | Yes, from the last commit seen |

What this gives up: Linux still walks every root at login. A system daemon started at boot, watching whole filesystems with fanotify and keeping a persistent log, would cover that gap and be a real FSEvents for Linux. It needs root, a system service and kernel 5.9 or later, and it's a product of its own. Here, all it would save is a walk of about 2,000 files at login, so it's out of scope. A full FSEvents for Linux would be valuable to other projects, but Space Command isn't the place to build it (Bruce).

Reversible: yes. A system daemon could become another change source behind the same interface later, without changing its clients.

## Outside this design

- **A hosted (SaaS) engine** wouldn't watch files at all. Its files would come from git (clones updated on push, through webhooks or polling), so change detection would be git's, not the kernel's. If the SaaS idea goes further, git becomes another change source (above).
- **A headless engine on macOS** keeps FSEvents and its resume.

## What we don't know

- How long a cold launch walk takes on Linux at this scale.
- How the watch count behaves with several large roots and `.gitignore` honoured.
- Whether Swift on Linux has a maintained inotify wrapper, or whether we write our own (about 200 lines over Glibc).
- Whether the Git fsmonitor's Linux backend has shipped, and whether its approach is worth copying.
