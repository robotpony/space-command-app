# Plan

Functionality first. Build the major components underneath, then a first usable slice, then the app one tab at a time in priority order, then finish: teaser site, onboarding, docs, testing, review, and the launch site.

- **Components (phases 2–6):** the engine and the shell, built without designing any tab's features. A phase is done when its tests pass, not when something shows on screen.
- **First light (phase 7):** a wide, rough slice through the engine and the shell on real folders, to test assumptions end to end before the tabs are finished.
- **Tabs (phases 8–13):** each tab is a vertical slice, built from its mock through to the parts of Settings it needs. A tab ships when it works against real folders. A tab whose design is incomplete starts with a mock. Each tab gets a solid pass, one at a time; only complex or less important items are deferred, and they're picked as we go rather than planned ahead (2026-10-16).
- **Finishing (phases 14–20):** in launch order.

Phases are `##` headings with checkboxes, so Space Command can read this file itself. Design decisions live in `design/README.md`, and architecture in `ARCHITECTURE.md`.

## Phase 1 · Design

- [x] Design done (squashed; details in git history and `design/README.md`): architecture, palette and colour roles, every view mocked in dark and light (panel, tray, Tasks, Ideas, Posts, Projects review, project detail, Clipboard, item actions, Settings, About, onboarding), the scope menu, the menu bar dot, the affordance floor, and this replan.
- [x] Mocks use the real icon: `favicon.svg` for the ␣⌘ mark (title, panel, About, Welcome, teaser), and its glyph paths as the menu bar's template mark, instead of the CSS-drawn badge
- [x] Font tuning pass, before Phase 6 sets the type tokens. Sizes stay as they are; only the faces change. Build a mocks page that shows the same panel (Tasks, a focus card, a refused row, file names) in a few alternates side by side, in dark and light, the way scorekeep's prototypes compared looks before settling on one:
  - UI: SF Pro (today), SF Pro Rounded, and one or two bundled OFL faces (e.g. Inter, IBM Plex Sans)
  - File names and code: SF Mono (today) against one or two bundled OFL monos (e.g. JetBrains Mono, IBM Plex Mono)
  - Still no serif. A bundled face needs its OFL licence in Acknowledgements and must hold up at the panel's small sizes and in the tray.
  - [x] Picked B, SF Pro Rounded with SF Mono (2026-10-16), and recorded under **Type** in `design/README.md`
  - [x] Mocks updated: an `--app` token (`ui-rounded, "SF Pro Rounded", -apple-system, sans-serif`) on the app examples in the UX sketch and teaser site; page chrome stays SF Pro
  - [x] The teaser's headings went back to SF Pro (2026-10-16), after a trial in SF Pro Rounded; Rounded stays on the app examples only

## Phase 2 · Platform spikes

Prove the platform risks on a signed build before building on them. The app ships as a direct download, unsandboxed but kept sandbox-compatible (decided after the first three spikes; see `ARCHITECTURE.md`). Each spike is throwaway code; its outcome goes into `ARCHITECTURE.md`.

- [x] Signed, sandboxed scratch app with an App Store–style entitlements file (`spikes/sandbox-app`)
- [x] Folder access: grant a root through the open panel, persist the security-scoped bookmark, restore it after relaunch, and accept a dropped folder (`spikes/folder-access`)
- [x] FSEvents on a granted root: file-level events, persisted event ID, replay after relaunch (`spikes/fsevents`). Found: every sandboxed write adds `com.apple.quarantine`.
- [x] Developer ID build: hardened runtime, notarized and stapled, opens cleanly through Gatekeeper after a download (`spikes/developer-id/notarize.sh`)
- [x] Sparkle: an EdDSA-signed appcast, and an update from one build to the next (`spikes/sparkle/run.sh`, from a local feed; it moves to space-command.ca near launch)
- [x] Running `hugo`: find it on the login shell `PATH`, run `hugo server -D` from the app, stop it on quit (`spikes/hugo`). Found: pick the port in the app, since hugo's check misses IPv6.
- [x] Clipboard privacy with `EnablePasteboardPrivacyDeveloperPreview` on: the allowed path and the ⌘V fallback (`spikes/clipboard`). Found: under the preview even ⌘V prompts; detection and types don't. Re-test on each macOS update.
- [x] Menu bar dot: a template mark plus a coloured dot, checked on light, dark, tinted and highlighted menu bars (`spikes/menubar-dot`). Chosen: one combined image on an `NSStatusItem`, with lighter glyph strokes.
- [x] Verify the editor URL schemes marked "to verify" in `ARCHITECTURE.md` against each editor's current docs, and open a file at a line from the app (including `xed -l` for Xcode). Found: never use iA Writer's URL scheme; Zed, Windsurf and VSCodium go through their CLIs.

## Phase 3 · Core

`SpaceCommandCore`: pure Swift, no I/O, and where most of the tests live.

- [x] Swift package scaffold. Add build, test and single-test commands to `CLAUDE.md`. Start `CHANGELOG.md` at `0.1.0`.
- [x] Fixture corpus, informed by warped-command's `src/__tests__/` (cases, not conformance)
- [x] Snapshot diff against warped-command 0.55.0+ on real folders: emit its JSON shape and compare, as a second opinion rather than the truth (`design/warped-command-snapshot.md`). Done on `~/writing/me` and `~/writing/not-a-chef`; the repo side waits for a vault that points at `~/projects` and for Phase 4's project detection.
- [x] Model: `Item`, `Project`, `Anchor`, `HealthSignal`
- [x] Tag extraction with code-block safety (fenced blocks and inline backticks)
- [x] Parsers: tagged `###` sections, tagged lines (strikethrough counts as done), `PLAN.md` phases, `header-report` (`BUGS.md`), `checkbox-list`, front-matter
- [x] Custom task formats: glob to shape, and the named-group regex escape hatch
- [x] Mutations, text in and text out: complete (`[x]` or `#todone`, matching the source), set and clear priority, snooze (and its aliases), focus, `draft:` toggle
- [x] Anchor and the location cascade: same text under the same heading, same text anywhere, same neighbours, then tie-break or refuse

## Phase 4 · Index

`SpaceCommandIndex`: the disposable cache and everything that reads the disk.

- [x] GRDB store: cache tables (roots, files, items, projects) apart from app-side state (overrides, dismissed suggestions, UI state, journal)
- [x] Root access: bookmarks, start and stop access around use
- [x] Watcher: FSEvents per root, replay from the persisted ID, full walk on `MustScanSubDirs` or wrapped IDs
- [x] Scanner: prune, stat check, hash, parse, upsert. Global ignores, `.gitignore`, per-root `.spacecommand.toml`, evicted cloud files left alone.
- [x] Projects: detection (`.git`, Hugo config), promotion, "Treat as project?" suggestions, tag linking by slug and its overrides
  - [x] `sc-snapshot` emits projects, taskFiles and linkedItems from a projects root, for the repo-side diff against warped-command (needs a warped vault whose Projects base folder is `~/projects`)
- [x] Health: recency from `.git/logs/HEAD`, doc drift against the threshold, missing setup files
- [x] Rebuild Index from scratch matches the incremental result

## Phase 5 · Writer

Every write goes through one place, so it's built and attacked once.

- [x] Per-file serial queue: re-read and compare hash, locate, journal, splice, write in place (same inode), record the hash for echo suppression
- [x] Keep encoding, BOM, line endings and the trailing newline exactly
- [x] Refusals: missing target, ambiguous match (candidates by line and section), evicted file
- [x] Undo from the journal, including two-line changes (moving focus) as one entry
- [x] Crash recovery: unfinished journal entries found on launch, with Keep File and Restore Original
- [x] File creation (new posts, the first `.spacecommand.toml`): never overwrite, and undo removes the file only if it's unchanged
- [x] Adversarial tests: concurrent edits, CRLF, BOM, file deleted or evicted mid-write, crash between journal and write

## Phase 6 · App shell

`SpaceCommandApp`: the frame every tab plugs into.

- [x] Xcode project: a direct configuration (Developer ID, hardened runtime, Sparkle) and a sandboxed one that keeps building, so the store stays possible. Menu bar icon with its right-click menu (Settings, About, Quit)
- [x] Dockable panel: floating, non-activating, attaches to a screen edge, opaque charcoal
- [x] Tray popover shell (content arrives with Focus, phase 10)
- [x] Palette as colour tokens, dark and light
- [x] Tab bar (four file views, a divider, Clipboard), the title as the scope menu (⌘1, ⌘2), ⌘F search that slides in and Esc puts away
- [x] Shared pieces: the item row (one shape everywhere), section heading with its source file, click-to-reveal, friendly dates, Sage suggestion card
- [ ] Opening files: editor resolution order, editor profiles, Open with…
  - [x] Resolution order, built-in profiles, the root's `editor` key, and Settings › Open In (0.8.0)
  - [ ] Open with… and the resolved editor on rows, with the Tasks tab's rows (Phase 8); per-project overrides with Project ⓘ (Phase 12)
- [ ] Panel hotkey, unbound, with the recorder
- [x] Clicking the menu bar mark while the panel is open hides the panel; the next click opens the tray popover (on trial, see the design log's Tray popover). The user is retesting it
- [x] The header cog in the panel (after the tabs, past a divider) and the tray popover (a slim header: the badge, then the cog), opening the right-click menu (see the design log's cog decision)
- [ ] Settings window with its toolbar tabs and the rows shared by all tabs: General, Folders, Open In, Advanced
  - [x] General, Folders (granted roots, +/−, drop) and Advanced (global ignores, Honour `.gitignore`, Rebuild Index), with the index started at launch and stopped at quit (0.7.0)
  - [x] Open In (0.8.0)
- [x] About window
  - [ ] Changelog and Privacy link to their planned pages, https://space-command.ca/changelog/ and https://space-command.ca/privacy/, which don't exist yet (Phase 14)
- [ ] Motion: the design log's rules in one place (system springs, Reduce Motion fallbacks), then review its proposed rows in the running app with the user and settle each one

## Phase 7 · First light

Something usable on real folders as early as possible, to test assumptions end to end: scanning, the read path, writes, undo and refusals. Wide and deliberately rough; the tab phases fill in around it. It writes to real files, so start with folders in git. Two steps, with a `/clear` between them (decided 2026-10-16).

**Step 1: by project.** The Tasks tab shows real items, with All and one-project scopes only. Today stays blank or shows sample data until step 2.

- [ ] Read path: the index's snapshot feeds a model the app observes, refreshed after each scan and each write. If a row lags its own write, add an optimistic update.
- [ ] Real items in Tasks, grouped by project with the health dot and source file, snoozed items left out. The scope menu: All and each project.
- [ ] The box completes through the Writer; completed rows stay until you leave; ⌘Z undoes
- [ ] Priority (0–4) and Snooze from the right-click menu
- [ ] Focus card at the top; moving focus asks first, names the item it replaces, and undoes as one change
- [ ] Refused writes on the row in plain text, with Open (no line picker yet)
- [ ] Interrupted-write card under the focus card, with Keep File and Restore Original
- [ ] A click opens the item's line in the resolved editor
- [ ] Use it for a few days on real folders; log findings in `BUGS.md` and `design/playtest.md`

**Step 2: Today.**

- [ ] Today scope, first cut: `#focus`, `#p0`, `#p1`, and items in files changed in the last two days, grouped by project, snoozed items left out
- [ ] Use it for a few days; check the definition of Today against real use

- [ ] Docs: update phase numbers in `ARCHITECTURE.md`, `design/README.md` and `design/playtest.md` for the renumbering (2026-10-16); leave `CHANGELOG.md` as history

Not in this phase: Ideas (their own tab, Phase 9), the Projects tab (built mostly in one pass in Phase 12; here projects show only as groups in Tasks, decided 2026-10-16), the tray's content, keyboard, the tier strip, the line picker, roll-off, Settings › Tasks.

## Phase 8 · Tasks tab

Fills in the Tasks tab around Phase 7's slice.

- [ ] Progress line, and the scope menu's polish
- [ ] Tier strip on the row
- [ ] The line picker for ambiguous matches
- [ ] Keyboard: arrows, Space, 0–4, S, Return; taught by the right-click menu
- [ ] Settings › Tasks: task files and their shapes
- [ ] Roll-off: record when each item is first seen done (app-side), fade finished items and fully done sections from Today and the tray after a delay; they stay in project detail and search
- [ ] Playtest on real folders. Try the one-day roll-off delay (see `design/playtest.md`).

## Phase 9 · Ideas tab

- [x] Design: mock the Ideas view and log its decisions
- [ ] Groups by project, unlinked tag, and vault; ordered by priority, section, then date
- [ ] Make a Task (`#idea` to `#todo` in place), Let Go, priority, and Snooze through the Writer

## Phase 10 · Focus and the tray

Focus isn't a tab: it's the card that leads every view. This phase makes it real everywhere, and fills the tray, which is mostly a focus glance.

- [ ] Focus card at the top of every scope that has one, the item left out of the lists below, project and source on click (the card, moving focus and the interrupted-write card start in Phase 7)
- [ ] Tray popover: focus, the next few items by priority, one "needs a look" health row, and the header cog (built with the panel's, in Phase 6)
- [ ] Menu bar mark as one image (the glyph in the label colour), with a Terracotta dot when any `#p0` exists

## Phase 11 · Posts tab

- [ ] Hugo site detection, turned on per site
- [ ] All sites: drafts, then the most recent posts (Recent count), with More
- [ ] One site: drafts, then by year, the year row, ⌘F within the site
- [ ] Post detail: rendered post, status dot and date, front-matter in ⓘ
- [ ] New post: sections from `archetypes/`, single file or folder by section habit, Create draft through the Writer
- [ ] Publish and Unpublish through the Writer
- [ ] Preview: tape-deck control, `hugo server -D` run by the app (it says how to install `hugo` when it can't find it), port and pulsing dot, ■ to stop, stop on quit
- [ ] View on site: build live URLs from `baseURL` and permalinks, checked against real sites (open in `design/README.md`)
- [ ] Settings › Posts: Preview command, defaults, per-site ⓘ

## Phase 12 · Projects tab

- [x] Design: mock the Projects tab as project review
- [ ] Momentum board: busiest first, eight weeks of activity, current phase, news shown by the name
- [ ] Since you last looked: done, new, health flags; Review Complete kept app-side
- [ ] Project detail: focus card, health card, `PLAN.md` phases with progress, task files by section, "Tagged #tag" sections
- [ ] Health rows that expand to evidence and choices; Mark Reviewed through the Writer
- [ ] Suggestions: Treat as Project and Not Now; tag-link chips with unlink and redirect; Hidden in Settings › Advanced brings them back
- [ ] Project ⓘ and the name's right-click menu
- [ ] Settings › Folders: per-root ignores written to `.spacecommand.toml`, submodule suggestions, and the offer to follow symlinked folders (per link; a target outside the grant is a new grant)
- [ ] Settings: "Treat microsites as projects" (off by default)
- [ ] Tag clashes: the pick-a-project suggestion leads with the project inferred from scope

## Phase 13 · Clipboard tab

- [ ] Watching while the panel is open: `changeCount`, history in memory only, concealed and transient types never read
- [ ] Access behaviour: rows on their own when allowed, the ⌘V card otherwise
- [ ] Detection and suggested transform
- [ ] Transforms: Unwrap and clean-up, Markdown or Plain, Verbatim, Typography
- [ ] Copy writes plain, HTML and rich text at once
- [ ] Add as Item into the last-used file through the Writer
- [ ] Services menu entries and Settings › Shortcuts › Clipboard: every transform can take a hotkey. Default the obvious ones after playtesting; ⌘V may paste the barest form (plain) by default.
- [ ] Later: Save as Reference, to keep a clipboard item to look up again (e.g. a list of agents). History stays in memory, so a saved item becomes a Markdown file in a folder you choose, written through the Writer. Decide where it lives and how it's found again before designing.

## Phase 14 · Teaser site

- [x] Teaser designed, deployed to space-command.ca with `/preview` and `/deploy`, and a Space Command series set up on warpedvisions.org (`/blog/space-command/`, not live yet) (squashed)
- [x] Follow along points at https://warpedvisions.org/blog/space-command/, with its feed beside it
- [ ] Publish the series' first post on warpedvisions.org after the warped updates (the link 404s until then)
- [x] `favicon.ico` shipped; the host's `.dh-diag` and `favicon.gif` are left alone by `rsync --delete`
- [ ] Changelog page at `/changelog/`, built from `CHANGELOG.md`, and a Privacy page at `/privacy/` matching the promise in About (the full policy is Phase 16). About links to both.
- [ ] Swap the mock panel for real screenshots once the Tasks tab runs. Until then the mock panel's spacing is approximate: tightening the page's line height (2026-10-16) shifted it a little, and that's accepted rather than tuned

## Phase 15 · Onboarding

Waits until the tabs have been playtested.

- [x] Design: mock the first run
- [ ] Welcome window: folders, what was found (Hugo sites, suggestions), hotkey and Open at login
- [ ] Tour note, offered and written through the Writer, never recreated
- [ ] Later, after review: consider onboarding inside the panel

## Phase 16 · Docs

- [ ] User guide: tags, task files and shapes, `.spacecommand.toml`, custom formats, updates, and following symlinked folders (offered per link, never on its own)
- [ ] Privacy policy, matching the promise in About
- [ ] README rewritten for users, and `CHANGELOG.md` brought up to date

## Phase 17 · Testing

- [ ] Long playtest on real roots across all tabs. Work through `design/playtest.md`, and log findings in `BUGS.md`.
- [ ] Performance: idle CPU, first scan of about 200 repos, relaunch replay
- [ ] Accessibility: VoiceOver, keyboard-only use, Reduce Motion, light mode contrast, and the menu bar mark under Increase Contrast, Reduce Transparency and tinted wallpapers
- [ ] Writer under real editors saving at the same time (Obsidian, VS Code, iA Writer)

## Phase 18 · Licensing

The alternative to the App Store: a licence key bought from space-command.ca and entered in Settings. Keep it as standard as possible, so it works the way people expect from other indie Mac apps. The demo is limited in scope, not time, and it's kind: the app is useful without a licence, nothing is ever locked or lost, and it doesn't nag (see Principles in `ARCHITECTURE.md`). The research items are for the agent and the user alike.

- [ ] Research: how indie Mac apps sell direct today. Compare merchants of record (Paddle, Lemon Squeezy, FastSpring) and Stripe with its tax add-on, for a Canadian seller: sales tax and VAT, fees, built-in licence keys, webhooks, refunds, and the checkout's look.
- [ ] Research: the key and how it's checked. Hybrid, with offline as the base: a key signed with Ed25519 (name, email, edition, date) that the app checks with the public key it ships with, and needs no network. On top of that, an optional online check, and what it would add (refunded or shared keys, a device count) against the cost to "Nothing leaves this Mac". Any failure or no network falls back to the offline check, never to demo.
- [ ] Research: the demo's limit. Candidates: one folder, a few projects, or one tab's worth of features. It must leave the app useful, and reaching it must never hide or lock anything already shown.
- [x] Pricing direction: one-time, $10 for one person and $50 for a team (decided 2026-10-16). Maybe education or kid pricing.
- [ ] Pricing details: the currency, what a key covers (major versions, number of Macs), a team's size, and whether education or kid pricing happens
- [ ] Design: mock Settings › Licence (paste a key, who it's licensed to, Buy…, Find My Key), and how the demo's limit shows where you reach it, in the app's voice
- [ ] Licence mechanism: verify the key, store it, unlock at once with no relaunch. Sandbox-compatible, and kept apart from a future App Store build, which wouldn't use keys.
- [ ] Buy page on space-command.ca: checkout, the key on the thank-you page and by email, and Find My Key for a lost one. Where keys are signed (the merchant's own keys, or a small webhook holding the private key) follows from the research. The site is static today.
- [ ] Tests: valid, tampered and wrong-product keys, a key from a later version, and the demo limit

## Phase 19 · Review

- [ ] Code review and security review of the whole app
- [ ] Every inference visible and overridable, nothing written without the user's say
- [ ] Licensing: the key check and the buy page in the security review
- [ ] Release readiness: Developer ID signing, notarization, the Sparkle appcast, privacy manifest, screenshots, download page copy

## Phase 20 · Launch site

- [ ] Grow the teaser into the full site: features, screenshots, docs, privacy policy
- [ ] Add the download link, and move the appcast to `https://space-command.ca/appcast.xml`. Back up the Sparkle EdDSA key first.

## Future

Ideas past launch, not yet scheduled.

- [ ] Tray only: a setting that makes the tray popover the app's only window, with no panel
- [ ] A setting for what a click on the menu bar mark opens: the tray's Today drop-down (as now) or the panel. The panel may turn out more useful as the default; playtesting decides (see `design/playtest.md`)
