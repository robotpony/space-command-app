# Space Command Architecture

Architecture decisions for Space Command (␣⌘): what we've decided, why, and what's still open. `SpaceCommandCore`, `SpaceCommandIndex` with its Writer, and the app are built (0.121.2); where a section says "as built", the decision above it was revised in building.

## Principles

1. **Smart, but never presumptuous.** The tool notices things (a folder that looks like a project, a tag that matches a repo, docs that have drifted) and *suggests* or *guides*. It does not act on its guesses. Every inference is visible and can be overridden.
2. **The user's files are sacred.** Files are the source of truth and may be work in progress. Every write is verified, minimal, and can be undone. When in doubt, refuse and explain.
3. **Supplementary, not primary.** It's a sidebar and a menu bar icon. It's quiet by default, with no notifications unless the user opts in.
4. **Cheap at rest.** Near-zero idle CPU. Use macOS change tracking instead of polling or rescanning.
5. **Convention first, configuration second.** Detect by the patterns people already use (`.git`, `PLAN.md`, Hugo config, front-matter). Configuration exists for exceptions and overrides.
6. **A kind demo.** Without a licence the app is still useful, limited in scope rather than time. Reaching the limit never hides, locks or loses anything, it says plainly what a licence adds, and it doesn't nag.
7. **Tasks before ideas.** Ideas usually wait until the tasks are done, so wherever both appear, tasks lead and ideas follow. Ideas are kept in view, never ranked above the work (2026-10-17).

## Platform

- **Distribution:** a direct download from space-command.ca. It's signed with a Developer ID, built with the hardened runtime, notarized, and updated through Sparkle. It isn't sandboxed. Decided after the Phase 2 spikes showed that the sandbox costs more than it gives this app: the command-line helper, quarantine marks on every file it writes, and no pasting into other apps. Licensing (Phases 19 and 22) is a key bought from space-command.ca, as an alternative to the App Store, with a demo limited in scope. The key is checked offline, and an optional online check is under research. The licence library is built by its own session ("space-command license agent"), in a repo of its own for its tools (decided 2026-10-19). Pricing is open.
- **A keyed beta first (decided 2026-10-21, the user, through the licence agent).** The first testers get beta keys made by hand with `sc-licence issue --edition beta`; Paddle and the keys.space-command.ca signer wait. A beta build without a beta key is read-only, with a clear banner asking for one (the licensing proposal's question 10, replacing "runs as the demo"), so the demo's limit isn't needed for the first beta. Betas come from an unlisted page on space-command.ca, the public site staying a teaser, and ride Sparkle's `beta` channel (`sparkle:channel="beta"`) in the one appcast at `https://space-command.ca/appcast.xml`, with ordinary 0.x.y versions. Testers report bugs by email and on Slack (warpedvisions.slack.com, channel to be named; `#space-command-beta` proposed).
- **Licence keys are signed on keys.space-command.ca (decided 2026-10-20, the user, through the licence agent).** A separate HTTPS vhost on the existing host runs one PHP script: the Paddle webhook, the thank-you page's key, the key email and Find My Key. It uses only PHP's standard extensions: ext-sodium for Ed25519 and hash_hmac for the webhook's signature. Its secrets live in a file outside the web root, never in git. space-command.ca itself stays static files rsynced by `tools/deploy.sh`, and the app still never talks to a server. Why PHP on the host rather than a serverless function: the user has easier access to the host's simple vhost tool. Detail: `docs/design/licensing/` (proposal sections 11, 16, 17, 19 and 20; `paddle-setup.md` step 3; `plan.md` step 5).
- **The signer and `sc-licence` keep state (decided 2026-10-28, the user, through the licence agent; this replaces "no database, Paddle's records are the only store").** Per-email Team keys need a record per team: keyed by order ID, it holds the seat count, so people can be added later (self-serve, through an Add People link) up to the limit; whether it also keeps the addresses issued, or the buyer re-submits them when needed, is open. Swaps go through support, and a refunded order's record is marked refunded and kept, not deleted, in case anything needs regenerating. It lives in SQLite on the signer's host, outside the web root, mirrored to the Paddle customer's custom data so a lost file can be rebuilt (whether Paddle allows that update after a sale is to be checked in its test account). `sc-licence` keeps a SQLite ledger of every key it issues, on the user's Mac in Application Support, never in git, for auditing; `sc-licence list` reads it back. The app itself still never talks to a server. The privacy page names both the host and Paddle as places team addresses are kept. Detail: proposal §9a, `plan.md` steps 2 and 5.
- **Swaps and key re-sends are capped (decided 2026-10-28, the user, questions 51–56, through the licence agent).** A team gets at most its seat count in swaps per rolling 12 months, and you can go over that from support, where the support tool shows the count ("9 of 10 swaps in the last 12 months"). Each key is emailed at most 3 times a day and 10 times in a rolling 30 days, counting Find My Key and Add People together, with the first send not counted. When Find My Key reaches the cap, the page gives the same answer for every address, and the address gets one kind email per window saying sending is paused, with a way to reply. Add People says so on the page, beside the address, with support@space-command.ca. A single licence gets a small record of its own (order ID, refunded mark, send times), made the first time its key is re-sent. Hand-issued beta and comp keys are never sent by Find My Key, so they have no cap. The counts stay on the host only, not mirrored at Paddle, since losing them only resets the limits (question 56, "host only I think"). Detail: proposal §9a, `plan.md` step 5.
- **The App Store stays possible.** The app is kept sandbox-compatible (see below), so a store build later is a second configuration, not a redesign.
- **Minimum OS:** macOS 26. Swift 6 strict concurrency, Observation, current window APIs, an AppKit `NSStatusItem` for the menu bar (see UI surface), Liquid Glass. No back-compat code.
- **Scale target:** personal. A few roots, around 200 repos, a few thousand Markdown files. Optimise for an instant UI and quiet idle, not for huge monorepos.

## File access, and staying sandbox-compatible

The direct build isn't sandboxed, but nothing in `SpaceCommandCore` or `SpaceCommandIndex` relies on that. Anything that does (running `hugo`, and Accessibility later) sits behind one seam in the app, with a fallback that works in a sandbox. That's what keeps a store build possible.

- **Folder access:** the user still grants each root (e.g. `~/projects`, `~/notes`) through an open panel or a drop, and the app reads only what it's been given. We persist security-scoped bookmarks and start or stop access around use, as a sandboxed build needs. Outside the sandbox those calls cost almost nothing, and bookmarks also follow a root that's been moved or renamed. A parent grant covers everything below it.
- **Privacy prompts still apply.** macOS asks once before any app, sandboxed or not, reads `~/Documents`, `~/Desktop`, iCloud Drive or a removable volume. Granting a root inside one through the open panel covers it.
- **No `git` binary:** we don't need git state for v1. Activity comes from reading `.git/HEAD` and the tail of `.git/logs/HEAD` directly, which works in both builds and doesn't need the Command Line Tools. No libgit2.
- **Running tools:** the app runs `hugo server` itself with `Process`. It finds `hugo` through the user's login shell `PATH`, since an app launched from the Finder gets a minimal environment, and it says so when it can't find it. It picks the port itself and passes `--port` and `--bind 127.0.0.1`, and it runs `hugo` under a small watchdog so the server stops even if the app crashes (see Spike findings).
- **Accessibility:** available outside the sandbox with the user's permission, so reading a selection and pasting into other apps become possible. v1 doesn't use it. If it's added later, it's an extra on top of flows that work through the clipboard alone.
- **Config:** per-root `.spacecommand.toml` stays the place for user-editable config (see Configuration), not `~/.config`. It works in both builds and travels with the folder.
- **Writes aren't quarantined** outside the sandbox (verified in Spike findings), so a write changes exactly the bytes we meant to change.
- **For a store build only, the command-line helper:** the one way out of the sandbox. A sandboxed app can't launch `hugo` (or any tool outside its bundle), but it can run scripts in `~/Library/Application Scripts/<bundle-id>/` through `NSUserUnixTask`. It can't write there on its own, so Settings › Advanced offers Install…, which opens a save panel on that folder; the user's click is the grant. All terminal commands would live in this one helper script, plain and readable, and it would only run `hugo server` for Preview. The task gets a minimal environment, so the script finds `hugo` through the user's login shell `PATH` and says so when it can't.

## Scanning and change detection

- **FSEvents per root** with file-level events. Persist the last event ID per root. On launch, replay events since that ID, so restarts don't need a full walk.
- **Full walk** only on first grant, or when FSEvents reports lost history (`MustScanSubDirs`, IDs wrapped, root changed).
- **Staged checks:** inode, mtime and size are compared against the index first. Hash only when they differ. Parse only when the hash differs.
- **Pruning:** a global ignore list in Settings › Advanced, defaulting to dot folders (`.*`, which covers `.git` and `.obsidian` internals), `node_modules`, `.build` and `DerivedData`. Each root adds its own in its `.spacecommand.toml`. Honour `.gitignore` (a setting, on by default). Git submodules (from `.gitmodules`) are suggested as ignores, never ignored on their own. Only read text types we understand.
- **Cloud placeholders:** iCloud and Dropbox files that have been evicted are never downloaded. They show as "not downloaded" and get indexed once they're local. Writes to them are refused.
- **Own-write echoes:** right after a write, the Writer re-indexes the file, which records the new hash. When the FSEvents echo arrives, the stat check finds nothing new, so it isn't treated as a user change. The watcher's `OwnEvent` flag isn't needed.
- **Event IDs** are saved after every batch, as well as at quit.
- **Ignores are absolute.** The global ignores and a root's `ignore` entries can't be brought back by a `.gitignore` `!` rule.
- **Symlinks aren't followed**, so links can't loop and can't reach outside a grant. Settings › Folders counts the symlinked folders each root skips, and the user guide says so; to include one, grant its target as a root. The root's line offers to follow them, approved per link; a target outside the grant is requested in the open panel, so following it is a grant (decided 2026-10-16). The choice to follow a link is kept in the root's `.spacecommand.toml` (`follow = ["shared/"]`), beside its ignores, so it travels with the folder; the grant for a target outside it is app-side (decided 2026-10-17).
- **Text types:** `.md`, `.markdown` and `.txt`, plus whatever a custom format's glob names. Read as UTF-8, or as UTF-16 when it has a BOM.
- **Evicted files keep their items** if they were read before: eviction doesn't change the text.

## Storage

- **The index is a disposable cache.** It's SQLite via GRDB, in the app container. Deleting it costs one rescan and loses nothing.
- **Rows:** roots (FSEvents ID, scan state), files (path, inode, mtime, size, hash, local/evicted), items (parsed, with anchor), projects (detected or promoted).
- **App-side state** lives in the same database, kept apart from the cache tables, because it can't be rebuilt from files. That covers granted roots and their bookmarks (so Rebuild Index never loses a grant), UI state, overrides, dismissed suggestions, and the write journal.

## State: hybrid

- **Meaningful state lives in files as tags:** done (`#todone`, `[x]`, strikethrough), priority (`#p0`–`#p4`), `#focus`, snooze. This keeps plain text authoritative and lets it sync between machines for free.
- **Snooze is one tag, `#snooze`, with no dates.** `#future` and `#snoozed` are read as aliases and left alone unless the user acts on that item. Unlike warped-command, where `#future` replaced the priority tag, snooze is independent of priority, so a snoozed `#p1` stays `#p1`.
- **UI-only state lives app-side:** collapsed sections, ordering, dismissed reminders, link overrides. Plain text has no IDs, so this state is keyed by a fuzzy **anchor**: file path, normalized line text, the heading above it, and a hash of the lines around it. App-side state whose item can no longer be found is quietly dropped.
- **Roll-off clock:** an app-side table, keyed by anchor, records when the scanner first reads each item as done, so it survives Rebuild Index and nothing is written to the file. Reopening an item, or deleting its file, drops the record, so finishing it again restarts the clock. An item already done the first time its file is read has no real finish time and is flagged done-before-first-read (every existing `#todone` on first launch); the views roll these off at once. Known limits: renaming or moving a file restarts the clock for its done items, and an item finished while the app was closed, followed by Rebuild Index before the app sees it, reads as done-before-first-read.

## Writes

Every mutation goes through one Writer. The index actor runs it, so writes are serial with each other and with scanning (not a queue per file). A change that touches several files, like moving focus, is one journal change: all of it is written or none of it, and it undoes as one step.

1. **Re-read** the file and compare its hash with the hash we parsed.
2. **Locate** the target by its anchor (content, not line number). If the file changed, re-parse and re-locate using the cascade below. If the target is missing or still ambiguous, **refuse** and say why.
3. **Journal** the original bytes before writing.
4. **Splice** the minimal change, keeping encoding, BOM, line endings (including CRLF) and the trailing newline exactly as they were.
5. **Re-read again** just before writing. If another app saved in between, the attempt is dropped (anything it already wrote is rolled back) and starts over from a fresh read. After 3 tries it refuses with "changed during write".
6. **Write in place**, keeping the same inode so hardlinks, xattrs and editors' file identity survive.
7. **Re-index** the file at once, which records the new hash for echo suppression.

**Exact bytes.** The file is decoded with its own encoding: UTF-8, UTF-8 with a BOM, or UTF-16 LE/BE with a BOM. If the decoded text wouldn't encode back to the same bytes, the write is refused, so the Writer can never touch bytes it didn't mean to.

**New files** (a new post, a first `.spacecommand.toml`) are created with `O_EXCL` and never overwrite anything. Missing folders are made. Undo removes the file, and the folders it made, only if the file is unchanged.

### Anchor cascade

The anchor holds the file path, normalized line text, the heading above, and a hash of the neighbouring lines. Location tries, in order:

1. **Same text under the same heading.** Line numbers don't matter (lines added elsewhere are fine).
2. **Same text anywhere in the file**, if it's unique (the item moved to another section).
3. **Same neighbours**, if unique (the item was reworded in place). This writes without asking.

When step 1 or 2 finds several matches, the neighbour hash breaks the tie. If matches are still tied, the app refuses and shows a picker (each candidate's line number, plus Open file). If nothing matches, it refuses with "no longer in <file>" and offers Open file.

### What each change writes

Mutations live in Core as text in, text out (`Mutator`), and touch only the characters they must: no whitespace is collapsed and other lines don't move.

- **Complete** writes in the form the item already uses. A tagged line swaps `#todo` for `#todone`, and also gets `[x]` if it has a box. A checkbox under a tagged heading gets `[x]` only. A plain bullet gets `[x]` inserted. An idea or principle without a box is struck through (Let Go); one with a box gets `[x]`. A header-report item (`BUGS.md`) moves its whole block to the end of the first closed section (`## Fixed`), replacing a lone `_None._` placeholder there, and adding `## Fixed` at the end if there's none. A `## Issue: ...` heading with no status section gets ` ✅ RESOLVED`. A tagged heading with items under it can't be completed itself; it's done when they all are.
- **No date stamp** (decided 2026-10-16). warped-command wrote `#todone @2026-10-16`; that was the only reasonable choice inside Obsidian, and the user never liked it. No strike-through is added either: editors and the app already decorate done items. If "done since you last looked" needs dates later, they come from the index (when the line changed), and this can be revisited.
- **Reopen** reverses each of those. An item that's done only because of the section it's in (a plain bullet under `## Done`) can't be reopened in place, so it's refused.
- **Priority** replaces an existing tag where it stands, or appends one. **Snooze, focus and Make a Task** add, remove or rename one tag.
- **Front-matter** (`draft:` for Publish, `reviewed:` for Mark Reviewed) changes only the value, keeping the key, its spacing and its quotes.

### Reading never writes

warped-command fixed files while scanning (adding `#todone` to a checked `[x]`, stripping `#idea` from a checked idea). Space Command never does: a mismatch between a box and a tag reads as done, and the file is left alone.

### Undo and the journal

The journal covers both undo (any action can be reversed from the app) and crash recovery. The app never commits to git.

- **Undo:** if the file is still as we left it, its original bytes come back exactly. If it was edited since, only our lines go back, each found by its content plus one line of context either side and matched exactly once. Otherwise undo refuses with "changed since". The undo itself isn't on the ⌘Z stack.
- **Retention:** the journal keeps the last 200 changes. Entries still waiting on the user are never pruned.
- **Crash recovery** runs at launch, for each pending entry. If the file still matches the original, the entry is dropped silently. If it matches what we meant to write, it's marked written and stays undoable. Anything else is "interrupted" and waits for the user to choose Keep File or Restore Original. Entries on roots that aren't available stay pending until a later launch.

## Projects

**A project is a folder that was detected or promoted: a repo, an Obsidian vault, or a plain collection of files.** A granted folder (a root, like `~/projects`) is a handy way to add many projects at once, not a project because it holds them; a granted folder that is itself a repo or a vault (say `~/notes`) is a project like any other. Loose items, the files in a granted folder outside every project, are their own kind of project, since that's how work often starts (decided 2026-10-17).

- **Detected:** `.git` directory, `.obsidian/` (a vault is an Obsidian project), Hugo config, and other conventions. A repo nested inside another project (a submodule, or any nested clone, like a theme inside a site) is a project of its own, detected, with no suggestion step (decided 2026-10-17, replacing "Treat as project?" for nested repos). Its files leave the parent's group: the parent's scope shows only its own tasks, the nested repo gets its own scope (listed under its parent, "fugu (in not-a-chef)"), group and focus card. A Hugo site nested in a repo (a `docs/` site) still isn't a project by itself: it gets the suggestion. A setting, "Treat Hugo sites inside a project as projects" (Settings › Hugo Sites, off by default), promotes nested Hugo sites without the suggestion step; turning it on is the user's say (decided 2026-10-16).
- **Someone else's repo (decided 2026-10-17).** A nested repo is yours if its remote's owner (host and owner, as in `github.com/robotpony`) matches the parent's, or its reflog has `commit:` entries made here; a nested repo with no remote is yours too. Otherwise it's someone else's (a vendored theme, say), and it's a project with its health checks off: no stale, drift or setup flags for a repo you don't maintain. It shows in Tasks only if it has tasks. The ⓘ says which it is and why ("Someone else's: nunocoracao on GitHub, no commits here") and can flip it, kept app-side. Checked on not-a-chef: `themes/fugu` (robotpony, 123 commits here) is yours, `themes/blowfish` (nunocoracao, none) isn't. A submodule's reflog lives in the parent's `.git/modules/<path>/logs/HEAD`, since its `.git` is a file pointing there.
- **Nested repos, as built (0.33.0):** as above. Known gap: a submodule commits into the parent's `.git/modules/…`, so its git facts refresh on the next full walk, not live.
- **Test folders are offered out (decided 2026-10-17).** Fixture files carry real-looking tags (fugu's `tests/sites/*` food logs). When a project has tasks under `tests/`, `Tests/`, `fixtures/` or `Fixtures/`, it gets a one-time suggestion: "3 tasks are in tests/. Leave test folders out?" Yes writes the ignore to the project's `.spacecommand.toml`; Not Now is kept app-side. Nothing is left out until the user says so.
- **Test folders, as built (0.34.0).** The suggestion is a card in the project's Tasks scope, under the health and plan card, with Not Now (kept app-side) and Leave Out (primary). Leave Out adds the folders it found to the `ignore` array of the project's own `.spacecommand.toml` through the Writer, creating the file if needed, so ⌘Z undoes it, and a refusal shows on the card. Comments and layout in the file are kept. The scanner now honours a nested folder's `.spacecommand.toml` `ignore` entries under that folder, as a `.gitignore` there would, and changing one walks again. Only `ignore` is read from nested files; every other key still comes from the root's. On the cookbook, fugu shows no card: its `tests/sites` logs hold no tagged items, and its 3 stray items come from `exampleSite/`, which isn't a test folder.
- **Example sites are offered out too (decided 2026-10-17).** A theme's `exampleSite/` (Hugo's convention) and `examples/` folders hold demo content with real-looking tags, as fugu's does, so they join the folders the card offers to leave out. When it finds only examples, the card names them: "3 tasks are in exampleSite/. Leave example folders out?"; with both kinds, "Leave test and example folders out?". The rest is unchanged: one card, Not Now or Leave Out, written to the project's `.spacecommand.toml`.
- **Promoted:** any folder the user marks as a project, such as Markdown files that predate source control, Obsidian or Hugo, or a folder inside a vault (e.g. a book). This is set in the UI (stored app-side) or in the root `.spacecommand.toml`.
- **Suggested:** non-repo folders with project signals (a `PLAN.md`, chapter-numbered files, a `project:` front-matter note) get a one-time "Treat as project?" suggestion. Promotion is never automatic. Folders inside a project aren't suggested. Chapter-numbered means 3 or more `.md` or `.txt` files named like `01 …`, `Chapter 3` or `ch2…`; date-named notes don't count.
- **Vaults are projects (decided 2026-10-17).** Until then they were only sources; their tagged items still go to other projects through tags. Decided 2026-10-17, for the index side: vaults join the projects list, sorted in by name with no separate section, and named "(vault)" only when a name clashes. A vault inside a project (a repo's `docs/` vault) stays part of that project. A vault's health is recency and doc drift only, with no setup-file flags. Vaults never take part in tag linking (decided 2026-10-17): a tag matching a vault's folder name stays an ordinary tag, since vault names are often generic (`notes`, `wiki`) and tags point out of a vault, not into it. As built (0.49.0): `.obsidian/` is a project signal; a vault outside every project is a project (a granted folder that is a vault is named after the folder), with a scope, the daily prompt, a place on the board, and "Obsidian vault · .obsidian/" in its ⓘ. A vault inside a project stays part of it. Vault-only projects take no tags, by slug or redirect (a redirect to one falls back to matching); a repo that is also a vault still links as a repo. Setup-file health flags skip vaults. A vault's group now lists lines tagged for other projects read-only, as every project does (before, it left them out). Existing installs pick up their vaults at the next launch, without a full rescan.
- **A tag files an item with another project (decided 2026-10-17).** A line in project A tagged `#b` means "add this to B, which relates to A". It's editable in B, where it belongs. In A it shows read-only, so you can see it's tracked and whether it's done, and clicking it switches to B with the item in view. This holds for any project, vaults included. As built (0.44.0): links come from the tag links, so an unlinked or ambiguous tag makes nothing read-only. The read-only row looks like any other; its box shows done or not but isn't a button, it has no actions or tier strip, and its tooltip reads "Tracked in B. Click to go there." A click or Return goes to B (search put away, Tasks › B, the row selected); the right-click menu has Go to B, Open, Open With and Show in Finder. Not covered: a `#focus` line in A tagged `#b` still acts on A's focus card. **Then (decided 2026-10-17):** that `#focus` line is B's focus, not A's: it counts on B's card and in B's ranking, and A's card leaves it out. The read-only row's text is drawn in Dim, so it reads as tracked elsewhere before you hover. As built (0.44.1): A's card skips an open `#focus` whose tags link to another project; B's group lists it through its tag, so it's B's card and counts in B's ranking, which Today and All tasks follow. The Dim is the one section labels use.
- **Tag linking:** a tag whose slug exactly matches a project folder name links to that project automatically. The link shows as a chip on the project, and the user can unlink or redirect it (stored app-side). Tags that match no project become lightweight tag-only groups. A slug that matches two or more project folders links to neither: it stays a tag-only group, with a Sage suggestion to pick the project. The suggestion infers the likeliest project from scope (where the note lives, which root it's in) and leads with it, but nothing links until the user picks (decided 2026-10-16). Dismissing that suggestion is stored app-side, keyed by the tag. The card (decided 2026-10-17): Sage, above the groups in Today and All tasks, reading "#app matches 2 projects. Which does it mean?", then a button per project, the likeliest first and primary (the project holding most of the tag's lines, then the one in the same root), then Not Now. A redirect to a project that no longer exists falls back to slug matching. As built (0.50.0): one dashed Sage card per undismissed clash, under the interrupted-write cards and above the groups, in Today and All tasks only (not in the Since card or project scopes). A click opens the reason ("Its lines link to none of them until you pick one.") and the choices in HIG order: the other projects, then Not Now, then the likeliest last as the primary. Projects are named as the scope menu names them ("app (projects/home)"). Likeliest is the project holding most of the tag's lines, then the one in the root holding most of them, then by path (`IndexSnapshot.tagCandidates`). The pick and Not Now are both kept app-side, keyed by the tag. A suggestion card's choices now stack, right-aligned, when they don't fit on one line.

## Project health (v1)

- **Recency:** last commit (`.git/logs/HEAD`) or last file change. A project is stale (Amber) after N days with neither (Settings › General, default 30). Branch checkouts (`checkout:` reflog entries) aren't activity, and neither are evicted files.
- **Doc drift:** a `reviewed:` or `updated:` front-matter date, compared with activity. By default it checks the Markdown files at the project's top level that carry either key; deeper files, such as blog posts, are left out. A doc the user chooses (app-side) replaces the default. Edits to the doc itself don't count as activity. Flagged when activity is N days newer (Settings › General, default 30). The fix is to bump the date, and the app offers to do it.
- **Setup conventions:** missing README, LICENSE, CHANGELOG, CLAUDE.md, etc. Shown as suggestions, not errors, and checked only on git projects, so a promoted folder (a book, say) isn't nagged for a LICENSE.

Git working state (dirty, unpushed, branch) is out of scope for v1.

## Blog posts (Hugo)

- **Detection:** a project with `hugo.*` at its top level is tagged Hugo. A `config.*` counts only when `content/`, `archetypes/` or `themes/` sits beside it, since plenty of non-Hugo projects have a config file. A config folder counts too: `config/_default/hugo.*` (or `config.*` there), as `~/writing/not-a-chef` uses. Hugo's environment folders (`config/production`, `config/development`) don't make a folder a site. A site that is a project shows its posts without asking, as Tasks shows every project's items; a Hugo site nested inside another project (a theme's `exampleSite`, a repo's `docs/` site) stays quiet behind a Show Posts suggestion, so theme and demo repos don't fill the tab (decided 2026-10-17; until then every site waited for Show Posts). Any number of sites can be enabled (warped-command assumed one).
- **Listing:** posts under the site's `contentDir` (default `content`), with title, date and draft status. `_index.md` section pages are excluded; leaf-bundle `index.md` files are included.
- **New posts:** the first feature that creates files. The template is `archetypes/<section>.md`, then `archetypes/default.md`, then a minimal built-in one (`title`/`date`/`draft: true`). Only the common tokens are substituted (`.Name`, `.Date`, `.TranslationBaseName`, the `replace .Name "-" " " | title` idiom); everything else is left as-is. Posts can be a single file (`<section>/<slug>.md`) or a leaf bundle (`<section>/<slug>/index.md`). The default follows each section's existing habit, since sites can be mixed (e.g. `posts/` as bundles, `notes/` as single files). A site can set its own default, and any post can be flipped before it's created. The path and rendered front-matter are shown before anything is created. The app never overwrites an existing file. Creation is journalled, and undo removes the file only if it's unchanged since creation.
- **Draft toggle:** Publish/Unpublish flips `draft:` in front-matter through the Writer, like any other mutation. The app doesn't run `hugo` or deploy.

## UI surface

These decisions are directional; mocks are needed to verify utility.

- **Menu bar item:** an AppKit `NSStatusItem`, not SwiftUI's `MenuBarExtra`, so left- and right-click can differ: left-click shows the panel, and right-click opens a menu (Show or Hide Panel, Quiet Mode, Settings, About, Help, Quit). The tray popover once planned for left-click is deferred (`PLAN.md` › Future).
- **Dockable panel:** a floating panel (activating since 2026-10-22: any window of ours that takes the keyboard makes the app active first; see `docs/design/panel.md` › One focus rule) that can attach to a screen edge, for working sessions. A hotkey toggles it.
- **Hotkeys ship unbound.** Onboarding suggests ⌃⌥Space (⌘Space is Spotlight, and ⌥⌘Space is Finder search), with a recorder to change it.
- **Notifications are off by default.** A Terracotta dot beside the menu bar mark carries the signal, shown when any `#p0` exists. The mark and dot are one non-template image, drawn at display time: the glyph in the label colour and the dot in Terracotta (the bright tone on a dark menu bar, the deeper one on a light one). That's the look chosen in the menu bar spike, over a template mark with the dot as a separate view. No count. Each notification type is opt-in.
- **Panel header and filter bar (0.123.0–0.124.0):** the title is the scope menu (places, then projects or sites); a click on the open tab steps through its places; the filter bar under the header holds search and the tab's choices, and can be hidden (`docs/design/panel.md` › Tab places, The filter bar).
- **Settings:** one window, a sidebar of panes with Search at its top. Short and plain.

## Configuration

- **Global settings** live in the Settings UI.
- **Per-root `.spacecommand.toml`** is optional. It sits inside a granted root, so it can be read and hand-edited, and it carries root-level ignores (`ignore = [...]`), promotions (`promote = [...]`) and custom task formats. A bad entry is listed as a problem for Settings to show; the rest of the file still applies. Settings › Folders edits a root's ignores in place: only the `ignore` array changes, comments and layout are kept, and the write goes through the journalled writer like any other. Adding the first ignore to a root without the file creates it, and the Settings row says so before it happens.
- **Per-project overrides** are inferred first, then adjusted in the UI and stored app-side. Nothing new is added to repos.
- **Custom task-file formats** map a glob to a built-in shape (`checkbox-list`, `header-report`, `tagged-lines`, `plan`), with an optional `kind` (`todo`, `idea`, `principle`, `bug`). A root's formats are tried first, in order; then the well-known names (`PLAN.md`, `BUGS.md`, `ISSUES.md`, `TODO.md`, `TODOS.md`, `IDEAS.md`, in any folder, ignoring case); then tagged lines. A well-known list file reads as a header report when it has `###` items and either a status section or no top-level bullets. Globs are gitignore-style: one without a `/` matches the file name in any folder. A regex with named groups (`text`, `done`, `priority`) is the escape hatch for files no shape fits:

```toml
[[tasks]]
glob  = "**/BUGS.md"
shape = "header-report"

[[tasks]]
glob    = "notes/*.txt"
pattern = '^\s*\[(?<done> |x)\] (?<text>.+)$'
```

## Opening files

Every item, post and project can be opened in its source file, in the editor that fits its context rather than whatever app owns `.md`. Resolution order, first match wins:

1. **Per-project override** set in the UI (app-side).
2. **Root `.spacecommand.toml`** editor setting.
3. **Vault Markdown:** a Markdown file inside an Obsidian vault (an ancestor has `.obsidian/`) opens in Obsidian. Other file types in a vault fall through. This settles overlaps by file type: a `docs/` vault inside a repo, or a repo inside a vault, sends Markdown to Obsidian and everything else to the code editor.
4. **Apple projects:** source files (`.swift`, `.m`, `.h`, `.c`, `.cpp`, `.metal`) in a project with `.xcodeproj`, `.xcworkspace` or `Package.swift` open in Xcode. Everything else in those projects, Markdown, scripts and config (`.sh`, `.yml`, `.toml`, `.json`) included, goes to the code editor (narrowed 2026-10-16).
5. **Project markers:** `.vscode/` points to VS Code (or the fork the user picked), and `.idea/` points to a JetBrains IDE. The marker is shown as the reason ("detected from .vscode/").
6. **Code editor** from Settings, pre-filled from the installed editors and marked "detected" until the user confirms or changes it. A separate Markdown-editor setting (e.g. iA Writer, Typora) covers Markdown outside vaults.
7. **System default** via `NSWorkspace`.

The resolved editor is named on the Open button ("Open in Obsidian"), with an Open with… menu to override it. Opening through a URL scheme, or with a specific app, works in both builds. If a URL scheme fails (e.g. Obsidian doesn't know the vault), the app falls back to the next rule.

As built (0.8.0):

- **The root's key** is `editor = "<id>"` in `.spacecommand.toml`. The ids are `vscode`, `cursor`, `windsurf`, `vscodium`, `zed`, `bbedit`, `nova`, `xcode`, `obsidian`, `ia-writer`, `typora`, `markedit` and `jetbrains`. An unknown id is a config problem, shown on the root's row in Settings › Folders.
- **The home folder's own entries are never project markers.** `~/.vscode` is VS Code's settings folder; counting it sent every file to VS Code.
- **The detected code editor** is the first installed of VS Code, Cursor, Zed, Windsurf, VSCodium, Nova, BBEdit and Xcode. System default is a choice too.
- **The Markdown editor** defaults to "Same as code editor" and isn't detected, so it can't presume. Obsidian isn't offered for Markdown outside vaults, since it only opens notes in its own vaults.
- **Per-project overrides (rule 1, 0.20.0):** set in Settings › Open In and in Project ⓘ (0.22.0). They're UI state, stored app-side in UserDefaults (`projectEditors`, keyed by folder path), not written to files. They cover vaults as well as projects, and `--reset-all` clears them.

### Built-in editor profiles

| Editor | Opens via | Line | Notes |
|---|---|---|---|
| VS Code | `vscode://file/<path>:<line>:<col>` | yes | Verified (1.142): lands on the line, with a space in the path (percent-encoded) |
| Cursor | `cursor://file/<path>:<line>:<col>` | yes | VS Code's form under Cursor's scheme, from Cursor's forum; not tested |
| Windsurf, VSCodium | `windsurf -g` / `codium -g <path>:<line>:<col>` | yes | Their URL schemes aren't documented, so use the CLI when it's on the login shell `PATH`, else open without a line |
| Zed | `zed <path>:<line>:<col>` | yes | Zed documents line numbers for its CLI only, not for `zed://`; same `PATH` rule |
| BBEdit | `x-bbedit://open?url=file://…&line=N&column=C` | yes | Documented since BBEdit 12.1.4; not tested |
| Nova | `nova://open?path=…&line=L:C` | yes | Documented; column since Nova 13; not tested |
| Obsidian | `obsidian://open?path=<abs path>` | no | Verified (1.13.7): opens the note in its vault. Line needs the Advanced URI plugin |
| Xcode | `xed -l <line> <path>` | yes | Verified (Xcode 27). Always brings Xcode to the front. A store build uses `NSWorkspace`, without the line |
| iA Writer | app via `NSWorkspace` | no | Verified (8.0.6). Never its URL scheme: `ia-writer://open?path=` with a path outside its library opened an empty, unsaved document instead |
| Typora, MarkEdit | app via `NSWorkspace` | no | |

Verified by opening a numbered test file at line 42 on 2026-10-15; the rest are from each editor's docs ([BBEdit 12.1.4 notes](https://www.barebones.com/support/bbedit/notes-12.1.4.html), [Nova URL schema](https://help.nova.app/projects/url-schema/), [Zed CLI](https://zed.dev/docs/reference/cli.md), [Cursor forum](https://forum.cursor.com/t/does-cursor-have-a-unique-open-scheme/3659)). Opening a file from a click brings the editor forward, which is what the user asked for. Anything that opens files without a click (none in v1) would use `open -g`-style background opening, since apps jumping in front are disruptive.

Any other installed app (Sublime Text, JetBrains IDEs, …) is reachable through Open with…, built from `NSWorkspace.urlsForApplications(toOpen:)`. It opens the file, but can't jump to a line.

## Clipboard tools

- **Hotkey:** transform the clipboard in place (e.g. reflow Markdown copied from a terminal), then paste.
- **Services menu:** transform selected text in any app.
- **Panel tool:** the Clipboard tab, the third of three, with a scope menu (All copies, or a project's or site's) and the filter bar's All, Q&A, Links and Saved. It holds recent text copies as tiles, searchable. Opening one shows a preview with the suggested transforms as chips, then Copy.
- **Watching:** only while the panel is open, unless Settings › Clipboard › Keep copies while the panel is closed is on (off by default). Opening the panel picks up the current copy, and `NSPasteboard.changeCount` is polled while watching. Copies made while it's closed are otherwise missed, except the latest one. There's no clipboard-change notification on macOS.
- **History:** recent text copies, in memory only, cleared on quit, and squashed after Settings › General › Squash › Squash copies' delay (the next day by default). This is a tool for fixing what you just copied, not a clipboard manager. Text only in v1: no images or files.
- **Clipboard privacy:** macOS 15.4 added a prompt for reading the clipboard without a user paste. On macOS 26 it's still an opt-in developer preview, but Apple will enforce it, and reading on panel open isn't a paste. So the tab checks `NSPasteboard.accessBehavior`:
  - **Allowed** (Allow, or not yet enforced): rows appear on their own, as above.
  - **Ask or Deny:** the tab never reads on its own. `changeCount`, the type list and `detectedPatterns(for:)` don't prompt (verified), so it can still say that a new copy is waiting and what kind it is. Under the macOS 26 preview every read prompted, a real ⌘V included, despite Apple's docs (see Spike findings), so a ⌘V-only fallback would mean an alert per copy.
  - **So the tab offers Allow up front** (decided 2026-10-16, reversing the earlier "don't push Allow" rule). Reading the clipboard is the tab's whole job, so the first time it's opened without access, it says so once, plainly: macOS asks every time an app reads what you copied, and Allow in System Settings › Privacy & Security › Paste from Other Apps stops that for Space Command. It offers to open that pane, and it's never repeated as a nag. Until then, each read is the user's click and macOS's alert. The app only appears in that pane after its first alert, and the pane's deep link is still to verify.
  - Re-run `spikes/clipboard` on each macOS update: if a real paste stops prompting, as documented, ⌘V becomes the quiet path again.
- **Sensitive copies:** anything marked `org.nspasteboard.ConcealedType` or `TransientType` (password managers) is never read or listed.
- **Markdown is the working format.** Plain text is treated as Markdown, which covers it reasonably. Incoming rich text or HTML is converted to Markdown (lossy: tables and nested lists suffer). On copy, the app writes plain/Markdown, HTML and rich text together, so the app you paste into takes the format it understands.
- **Transforms** (most important first): clean-up and reflow (un-wrap terminal hard-wrapping, remove the common indent, strip `$ ` prompts, trim trailing whitespace), format conversion to clean text or Markdown, verbatim (line art, terminal output and code examples keep every space and character: a fenced code block in Markdown, a monospaced block in HTML and rich text; it can't combine with unwrap or typography), ligatures and typography (and the reverse, straight quotes for code), and capture to `#todo` / `#idea` in a chosen file through the normal writer and undo journal.
- **Suggest, never apply.** The app detects what was copied and suggests the likely transform in the preview. It never rewrites the clipboard on its own.
- **Can't paste for you (v1):** without Accessibility, every flow ends at "on your clipboard." Only the Services menu changes text in place. The direct build could paste for you later, with permission (see File access).

## Spike findings

Phase 2 spikes live in `spikes/`, one folder each, generated with XcodeGen (`xcodegen generate`, then `xcodebuild`). They're throwaway; what they prove is recorded here.

- **Sandboxed build (`spikes/sandbox-app`):** a Development-signed app (team `7J49PFSP65`) with three entitlements: `app-sandbox`, `files.user-selected.read-write` and `files.bookmarks.app-scope`. It runs in its container (`~/Library/Containers/<bundle-id>/Data`) and can't list `~/projects` without a grant. No provisioning profile is needed for these entitlements. Debug signing adds `get-task-allow`, which App Store export strips. Still to do: an Apple Distribution certificate and the App Store Connect record, before the review phase. `--selftest` prints the checks and quits, so later spikes can be checked from a shell.
- **Folder access (`spikes/folder-access`):** roots granted through the open panel (`~/projects`, `~/writing/me`) and by dropping a folder from Finder (`~/writing/not-a-chef`) both make app-scoped security-scoped bookmarks. SwiftUI's `dropDestination(for: URL.self)` carries the grant, so nothing lower-level is needed. After a relaunch, and after a rebuild with a new code signature (new CDHash, same team), every bookmark resolves, isn't stale, and allows listing, reading a deep descendant by a fresh path, and writing and deleting a file. Access ends when `stopAccessingSecurityScopedResource()` is called, and an ungranted folder (`~/Documents`) stays closed. Resolving and probing three roots took under 0.1 s. Not yet tested: a root that's moved or renamed (the stale-bookmark path), and a change of signing certificate (Apple Distribution to Developer ID), which matters only if we ship outside the store.
- **FSEvents (`spikes/fsevents`):** shares the folder-access spike's bundle ID, so it reuses those grants. One stream per granted root, with file-level events, works in the sandbox while the root's security scope is held. Each root's last event ID is saved on quit (with its volume UUID, since IDs are per device), and the next launch replays from it: changes made while the app was closed came back, and `HistoryDone` arrived about 12 ms after start on every root, including 82 events of unrelated activity under `~/projects`. Things the watcher has to allow for:
  - **Flags are hints, not facts.** They accumulate per path (a second write to a new file still says `Created,Modified`), a rename arrives as two unpaired events (old path and new), an editor's atomic save shows as a temp file renamed over the original, and replay merges each path's history into one event (`Created,Removed,Modified`). So every event path is stat-checked against the index, which is the staged check already planned, rather than trusting the flags.
  - **Replay isn't in ID order.** Sort by event ID, or treat the batch as a set of paths.
  - **Save the current ID for quiet roots too**, at quit, so their replay window doesn't grow forever.
  - **The app's own writes are marked.** With `kFSEventStreamCreateFlagMarkSelf`, events from our process carry `OwnEvent`, and an outside write to the same file doesn't. That's a cheap first filter for echo suppression, alongside the written hash, since an editor can save the same file moments later. (Not used in the end: re-indexing right after each write is enough. See Writes.)
  - Not forced in the spike: `MustScanSubDirs`, dropped events, wrapped IDs and `RootChanged`. The watcher handles them with a full walk of that root, as planned.
- **Every write is quarantined.** A file the sandboxed app writes gets `com.apple.quarantine` (`0082;…;<app name>`), including an existing file written in place: same inode, but the xattr is added. `LSFileQuarantineEnabled = false` doesn't change this for a sandboxed app, and the app can't remove the xattr itself (`removexattr` fails with `EPERM`). Markdown, TOML and plain text aren't executable, so Gatekeeper doesn't act on them, and git, Hugo and editors ignore the xattr. But it's a change to the user's file beyond the bytes we meant to write, and it also shows up as an `Xattr` event. This is a cost of the sandbox only: the same spike built without it (empty entitlements) left no quarantine on new or existing files. It's one of the reasons the app ships unsandboxed. A store build would accept it, and its helper script, which the app writes and then runs, would need testing against it.
- **Running `hugo` (`spikes/hugo`):** an unsandboxed, hardened-runtime build runs `hugo server -D` with no extra entitlements. Launched with a Finder-like environment (`PATH=/usr/bin:/bin:…`), it finds `/opt/homebrew/bin/hugo` by asking the login shell from the directory service (`pw_shell`, fish here, not `$SHELL`) with `-l -i -c 'command -v hugo'`, between markers so greetings don't get in the way. That took about 65 ms with fish and 130 ms with zsh. The server was up and answering in about 0.9 s on `~/writing/not-a-chef` (546 pages).
  - **Pick the port in the app.** Hugo's own free-port check only tries IPv4. With another hugo already on IPv6 `*:1313`, a second one bound `127.0.0.1:1313` too, and `localhost` reached the *other* site. So the app finds a port free on both `127.0.0.1` and `::1` (from 1313 up), passes `--port N --bind 127.0.0.1`, and opens `http://127.0.0.1:N/`. A port just released can stay unbindable for a moment (TIME_WAIT), so successive previews may step to the next port; that's fine.
  - **Stop it even if the app crashes.** `hugo` runs under `/bin/sh -c '"$0" server … & pid=$!; read _; kill $pid; wait $pid'`, with a pipe from the app as its stdin. A normal quit closes the pipe; so does a crash (tested with `abort()`). Either way `read` returns and hugo is stopped, with no stray processes left. Check that the port has closed with a plain TCP connect, not an HTTP request: `URLSession.shared` answered from its cache or a kept-alive connection after the server had gone.
- **Developer ID and notarization (`spikes/developer-id/notarize.sh`):** builds a spike in Release with the `Developer ID Application: Bruce Alderson (7J49PFSP65)` identity, the hardened runtime, a secure timestamp and no `get-task-allow` (`CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO`), as a universal binary. It submits a zip with `notarytool` using the `space-command` keychain profile (an app-specific password, stored with `xcrun notarytool store-credentials`, never in the repo), staples the ticket, then zips the app again, marks it quarantined as a browser would, and asks Gatekeeper. The `hugo` spike was accepted in about 20 s, `spctl` reports `accepted, source=Notarized Developer ID`, `syspolicy_check distribution` passes, and the downloaded copy runs `hugo` with no extra entitlements. Unnotarized, the same build is `rejected, source=Unnotarized Developer ID`.
  - **The clock has to be right.** With the Mac's clock about an hour fast (set by hand), the timestamp server refused to sign and the notary service returned `RequestTimeTooSkewed`. Release builds need network time, or a hand-set clock that's correct in UTC.
  - **Grants survive the signing change.** The folder-access spike re-signed with Developer ID resolved all three bookmarks made by the Development build, not stale, with reads and writes working.
- **Sparkle updates (`spikes/sparkle/run.sh`):** Sparkle 2.9.6 through Swift Package Manager, in an unsandboxed, Developer ID–signed app. The EdDSA key was made with `generate_keys --account space-command`: the private key is in the login keychain under that account, and the public key (`SUPublicEDKey`, `Crt55RblGnXPetKWpBeT2D6TFL9r552Ey13SxjEZwZQ=`) is in the spike's `project.yml`. `generate_appcast --account space-command` signs the zipped build into `appcast.xml`. Build 0.0.1 (1), with `SUAutomaticallyUpdate` on, checked in the background against a local feed (`http://127.0.0.1:1317/appcast.xml`, allowed by `NSAllowsLocalNetworking`), downloaded 0.0.2 (2), installed it on quit, and left a valid Developer ID–signed 0.0.2 on disk. With the appcast signature altered, the same check stopped with "The update is improperly signed" and 0.0.1 stayed.
  - **Clean builds for releases.** An incremental build after a failed one left a `Sparkle.cstemp` inside the embedded framework, which broke its seal, and `generate_appcast` refused the archive. Release builds start clean.
  - **Update checks are opt-in (decided 2026-10-17).** Sparkle's own first-run question ("Check for updates automatically?") asks, and nothing is checked until the user says yes. A check sends only the app's version (no system profile). The site, README and privacy page say so: "if you allow it, the app checks for updates, sending only its version". **Betas check on their own (the user, 2026-10-21):** a beta build turns automatic checks on, so a tester is offered the next beta before day 27; the beta page says so. Release builds keep the first-run question. Needs testing.
  - **Before launch:** move the feed to `https://space-command.ca/appcast.xml`, notarize each release before it goes in the feed, and back up the EdDSA key (`generate_keys --account space-command -x <file>`; Sparkle's tools aren't on the `PATH`; use the app build's, in `.build/xcode/SourcePackages/artifacts/sparkle/Sparkle/bin/` after an `xcodebuild`, so they always match the Sparkle version in `project.yml` (the user, 2026-10-21, through the licence agent; a release script builds first anyway), and `-f <file>` imports the key on another Mac). Losing it means existing installs can't verify updates any more. The key is backed up (the user, 2026-10-21).

- **Menu bar mark (`spikes/menubar-dot`):** five builds of the mark side by side on a real menu bar. A template image can't carry a colour, and SwiftUI's `MenuBarExtra` drops the dot when the label is a template mark plus a dot image (it kept it when the label was one combined image). Chosen: one non-template image on an `NSStatusItem`, with the glyph drawn in `labelColor` and the dot in an appearance-aware Terracotta, both at display time. It keeps the dot in light, dark and highlighted states. The glyph needs lighter strokes than the app icon: at the icon's widths (3.6 and 2.6 in the 49×28 view box, about 2pt) the ⌘ filled in next to Wi-Fi and the battery, and 2.3 and 1.75 (about 1.3pt) matched them. A non-template image doesn't get the system's own treatment, so check it under Increase Contrast, Reduce Transparency and tinted wallpapers in Phase 20's accessibility pass. Menu bar items aren't placed in creation order, so tests name each item rather than rely on position.

- **Clipboard privacy (`spikes/clipboard`), macOS 26.6.2 (25G83):** the preview is turned on per app, with `defaults write <bundle-id> EnablePasteboardPrivacyDeveloperPreview -bool yes`, and off again with `defaults delete`. Without it, `accessBehavior` reports `alwaysAllow`. With it, `default` until the first alert, then `ask`. What prompted, under `ask`, with an alert each time even for the same clipboard contents:
  - **No prompt:** `changeCount`, the type list (enough for the concealed and transient check), and `detectedPatterns(for:)` (it reported a web URL or a web search without reading the text).
  - **Prompt:** a programmatic `string(forType:)`. And, contrary to the SDK's own note that user-originated paste access is always allowed: ⌘V through SwiftUI's `onPasteCommand`, through an AppKit `paste(_:)` reading synchronously, and into a plain system `TextField`. Denied, each returned nothing.
  - **Faceless runs never prompted.** Reads from the same binary run without UI (from a shell, or `open` with no window) got the text with no alert. The alert needs a running app with UI, so tests must use a window.
  - **SwiftUI's `PasteButton` reads the clipboard when it's created.** Under the preview, that read deadlocked behind its own alert (`dispatch_sync` onto the main queue) and crashed the app. Don't use `PasteButton`.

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
  Writer              serial on the index actor: verify → journal → splice → re-verify → write in place → re-index
  Health              recency, doc drift, conventions

SpaceCommandApp       SwiftUI
  Panel (Tasks, Posts, Clipboard tabs), Welcome, Settings, About, ClipboardTools (hotkeys, Services)
```

Testing is concentrated on Core, using a fixture corpus informed by warped-command's `src/__tests__/`. The Writer gets its own adversarial tests: concurrent edits, CRLF, BOM, a file deleted or evicted mid-write, crash between journal and write.
