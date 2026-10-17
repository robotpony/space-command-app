# Plan

Functionality first. Build the major components underneath, then a first usable slice, then the app one tab at a time in priority order, then finish: teaser site, onboarding, docs, testing, review, and the launch site.

- **Components (phases 2–6):** the engine and the shell, built without designing any tab's features. A phase is done when its tests pass, not when something shows on screen.
- **First light (phase 7):** a wide, rough slice through the engine and the shell on real folders, to test assumptions end to end before the tabs are finished.
- **Tabs (phases 8–13):** each tab is a vertical slice, built from its mock through to the parts of Settings it needs. A tab ships when it works against real folders. A tab whose design is incomplete starts with a mock. Each tab gets a solid pass, one at a time; only complex or less important items are deferred, and they're picked as we go rather than planned ahead (2026-10-16).
- **Finishing (phases 14–20):** in launch order.

Phases are `##` headings with checkboxes, so Space Command can read this file itself. Design decisions live in `docs/design/` (the design log, one file per area), and architecture in `docs/architecture.md`.

## Phase 1 · Design

- [x] Design done (squashed; details in git history and `docs/design/`): architecture, palette and colour roles, every view mocked in dark and light, the scope menu, the menu bar dot, the affordance floor, the real ␣⌘ icon in the mocks, and type (SF Pro Rounded for the UI, SF Mono for files, picked 2026-10-16).

## Phase 2 · Platform spikes

- [x] Platform spikes done (squashed; outcomes in `docs/architecture.md`, code in `spikes/`): sandboxed and Developer ID builds (notarized), folder grants with bookmarks, FSEvents replay, Sparkle updates, running `hugo`, clipboard privacy, the menu bar dot, and the editor URL schemes. Re-test clipboard privacy on each macOS update.

## Phase 3 · Core

- [x] `SpaceCommandCore` done (squashed): the package scaffold, fixtures, the snapshot diff against warped-command, the model, tag extraction with code-block safety, the parsers, custom task formats, mutations, and the anchor cascade.

## Phase 4 · Index

- [x] `SpaceCommandIndex` done (squashed): the GRDB store, root access, the FSEvents watcher, the scanner with its ignores, projects and suggestions, tag linking, health, and Rebuild Index. `sc-snapshot` emits projects for the repo-side diff.

## Phase 5 · Writer

- [x] The Writer done (squashed): per-file serial writes in place, encodings and line endings kept, refusals, undo from the journal (two-line changes as one), crash recovery, file creation, and adversarial tests.

## Phase 6 · App shell

`SpaceCommandApp`: the frame every tab plugs into.

- [x] App shell done (squashed; 0.6.0–0.9.1 in `CHANGELOG.md`): the direct and sandboxed builds, the menu bar mark and its menu, the dockable panel (non-activating, at the normal window level), the tray shell, palette tokens, the tab bar and scope menu, ⌘F search, the shared row pieces, the header ⋮ and badge, opening files (resolution order, profiles, the root's `editor` key, Open With), Settings (General, Folders, Open In, Advanced), and About, with a blurb that follows the site's hero (0.11.2).
- [ ] Per-project editor overrides, with Project ⓘ (Phase 12) #focus
- [ ] Panel hotkey, unbound, with the recorder
- [ ] Tab bar hover: brighten the hovered tab's icon (no background highlight)
- [ ] Remember the panel's width across launches
- [ ] Settings › General: "Keep panel in front", off by default, for people who do want it pinned (2026-10-17)
- [x] Easier to hide the panel, all of these (decided 2026-10-17): a small › at the header's screen-edge end, a double-click on the header's empty space, ⌘M (Minimize, in Mac terms) and ⌘W (Close). All hide, never quit; ⌘W still closes Settings and About when they're in front. If these don't work out, the fallback is window stoplights, which the user would rather avoid
- [x] Header room for the scope name (decided 2026-10-17, `docs/design/mocks/header-alternates.html` B): take out the ›, put Hide Panel (⌘W) at the top of the ⋮ menu, and narrow the tabs to 24×28 (glyphs unchanged, 2 pt apart). Double-click, ⌘W and ⌘M still hide
- [x] Header tune-up (2026-10-17): panel about 380 pt wide, more room for the scope title, the ⋮'s dots lined up with the cards' right edge
- [x] An open focus card stays open across launches (2026-10-17)
- [x] Finishing a focus offers the next one (2026-10-17, design log): another `#focus` in the group, the next-ranked focus elsewhere (Today, All tasks), then the next open item after it; Not Now or Make It the Focus
- [ ] Scopes persist across launches, per tab, falling back to the tab's first option when the saved one is gone (2026-10-17)
- [ ] Debug `--reset-state`: clear the app-side UI state before launch, leaving folders, editor settings and the index (2026-10-17)
- [ ] The open tab persists across launches (2026-10-17)
- [ ] Settings › Advanced: Reset Panel State…, with a confirmation naming what goes and what stays (2026-10-17)
- [ ] Debug `--reset-all`: also removes granted folders and editor settings; explicit and separate, never part of the panel reset (2026-10-17)
- [ ] Focus offer, from 0.14 in use (2026-10-17): completing a `#focus` row in a list offers too; the offer stays until answered, not dropped on leaving the view; the candidate stays in its list
- [ ] Every tab leads with the focus card, Posts and Clipboard included (Today's top focus on a tab with no scope of its own) (2026-10-17)
- [ ] Settings › Folders sorted by folder path, case-insensitive (2026-10-17, for now)
- [ ] Focus offer follow-ups (2026-10-17): show the offer in All tasks when another group's focus is checked off there; the daily prompt on every tab, with Select a #todo jumping to Tasks › Today
- [x] Three tabs: Tasks (with Ideas as a filter and Projects as scopes), Posts, Clipboard (decided 2026-10-17; spec in `docs/design/panel.md`, Three tabs; 0.18.0)
- [x] Stale projects read "Quiet since Aug 3rd" (Amber), not "Active 2 months ago", on the board and in a project's health card (2026-10-17; 0.18.1)
- [ ] All projects board, the rest of its mock: the eight weekly bars, the news by the name, and "Since Oct 8th" (2026-10-17)
- [ ] One running copy at a time, so two copies never index or write the same folders at once (2026-10-17). A second launch brings the running copy's panel forward and quits. It covers both builds, since the direct (`ca.space-command.SpaceCommand`) and Store (`….store`) builds have different bundle IDs but share your folders. Debug runs with `--store` are exempt, so test runs can sit beside the dogfooding copy
- [ ] Motion: the design log's rules in one place (system springs, Reduce Motion fallbacks), then review its proposed rows in the running app with the user and settle each one

## Phase 7 · First light

Something usable on real folders as early as possible, to test assumptions end to end: scanning, the read path, writes, undo and refusals. Wide and deliberately rough; the tab phases fill in around it. It writes to real files, so start with folders in git. Two steps, with a `/clear` between them (decided 2026-10-16).

- [x] Built (squashed; 0.9.0–0.11.4): step 1, by project: the read path, real items grouped by project, complete with ⌘Z, priority and snooze from the right-click menu, the focus card and moving focus, refusals on the row, the interrupted-write card, and opening an item at its line. Step 2, Today: `#focus`, `#p0`, `#p1`, and items in files changed in the last two days, grouped by project, snoozed items left out. Since then, from use: vaults get their own group (0.11.3), and a section's file is a → that opens it (0.11.4). The docs follow the phase renumbering.
- [ ] Use it for a few days on real folders; log findings in `BUGS.md` and `docs/design/playtest.md`
- [ ] Check the definition of Today against real use

Not in this phase: Ideas (their own tab, Phase 9), the Projects tab (built mostly in one pass in Phase 12; here projects show only as groups in Tasks, decided 2026-10-16), the tray's content, keyboard, the tier strip, the line picker, roll-off, Settings › Tasks.

## Phase 8 · Tasks tab

Fills in the Tasks tab around Phase 7's slice.

- [ ] Progress line, and the scope menu's polish
- [ ] Tier strip on the row
- [ ] The line picker for ambiguous matches
- [ ] An undo refused out of view switches to the row's view and shows the refusal there (it beeps for now)
- [ ] Keyboard: arrows, Space, 0–4, S, Return; taught by the right-click menu
- [ ] Settings › Tasks: task files and their shapes
- [ ] Roll-off: record when each item is first seen done (app-side), fade finished items and fully done sections from Today and the tray after a delay; they stay in project detail and search
- [ ] Playtest on real folders. Try the one-day roll-off delay (see `docs/design/playtest.md`).

## Phase 9 · Ideas tab

- [x] Design: mock the Ideas view and log its decisions
- [ ] Groups by project, unlinked tag, and vault; ordered by priority, section, then date
- [ ] Make a Task (`#idea` to `#todo` in place), Let Go, priority, and Snooze through the Writer

## Phase 10 · Focus

Focus isn't a tab: it's the card that leads every view. This phase makes it real everywhere. The tray is out of scope for now (2026-10-16): testing happens in the panel, and the tray comes back later (see Future).

- [ ] Focus card at the top of every scope that has one, the item left out of the lists below, project and source on click (the card, moving focus and the interrupted-write card start in Phase 7)
- [x] Focus per group: projects and vaults hold one or more `#focus` items (a tagged `###` heading counts for every item under it); the card shows one, by priority, then newest file, then list order; rows keep the `#focus` chip; moving focus replaces only within the group (see `design/README.md`)
- [x] Today and All tasks show only the top-ranking focus (yesterday's focus, priority, group activity), with no other focus rows in Today
- [x] No-focus prompt: "What is your focus today?" with Later and Select a #todo, at most once a day per group and in Today and All tasks; gone for the day once answered or once the day's focus is done; Select a #todo makes the next clicked task the focus (Esc cancels); prompt state kept app-side across launches
- [ ] Menu bar mark as one image (the glyph in the label colour), with a Terracotta dot when any `#p0` exists

## Phase 11 · Posts tab

- [ ] Hugo site detection, turned on per site
- [ ] All sites: drafts, then the most recent posts (Recent count), with More
- [ ] One site: drafts, then by year, the year row, ⌘F within the site
- [ ] Post detail: rendered post, status dot and date, front-matter in ⓘ
- [ ] New post: sections from `archetypes/`, single file or folder by section habit, Create draft through the Writer
- [ ] Publish and Unpublish through the Writer
- [ ] Preview: tape-deck control, `hugo server -D` run by the app (it says how to install `hugo` when it can't find it), port and pulsing dot, ■ to stop, stop on quit
- [ ] View on site: build live URLs from `baseURL` and permalinks, checked against real sites (open in `docs/design/posts.md`)
- [ ] Settings › Posts: Preview command, defaults, per-site ⓘ

## Phase 12 · Projects tab

- [ ] Tagged for another project: editable in the tagged project, read-only where the line lives (done state shown), and a click there switches to the tagged project with the item in view (`docs/architecture.md` › Projects)
- [ ] Granted folders that are themselves a repo or vault count as projects, with scope entries
- [ ] Vaults as projects in the index: vaults join `snapshot.projects`, so the Projects tab, health and momentum include them (decided 2026-10-17; only Tasks treats them as projects as of 0.13.0)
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

- [x] Teaser done (squashed): designed, deployed to space-command.ca with `/preview` and `/deploy`, `favicon.ico` shipped with the host's `.dh-diag` and `favicon.gif` left alone, and Follow along pointing at the Space Command series on warpedvisions.org (`/blog/space-command/`, not live yet) with its feed beside it
- [ ] Publish the series' first post on warpedvisions.org after the warped updates (the link 404s until then)
- [ ] Changelog page at `/changelog/`, built from `CHANGELOG.md`, and a Privacy page at `/privacy/` matching the promise in About (the full policy is Phase 16). About links to both.
- [x] Social media snapshot of the palette (2026-10-17): approved ("overall it looks fab"), revised without colour names and with shorter swatches; source and PNGs in `marketing/`, exported by `tools/social-png.sh`
- [ ] More teaser-line variants for the palette image (2026-10-17, content session)
- [ ] Swap the mock panel for real screenshots once the Tasks tab runs. Until then the mock panel's spacing is approximate: tightening the page's line height (2026-10-16) shifted it a little, and that's accepted rather than tuned. Until the screenshots, the mock panel follows the design: if the three-tab merge lands (`docs/design/playtest.md`), its tabs change with it (2026-10-17)

## Phase 15 · Onboarding

Waits until the tabs have been playtested.

- [x] Design: mock the first run
- [ ] Welcome window: folders, what was found (Hugo sites, suggestions), hotkey and Open at login
- [ ] Tour note, offered and written through the Writer, never recreated
- [ ] Later, after review: consider onboarding inside the panel

## Phase 16 · Docs

- [x] Reorganise the project docs (done 2026-10-17). The design log has grown to ~9,400 words in one list, so split it by area, and move the docs into `docs/`:
  - `docs/architecture.md` → `docs/architecture.md`; `design/` → `docs/design/`, mocks included.
  - The design log becomes `docs/design/README.md` (principles, palette, type, terms, links), plus `panel.md` (shell, header, tabs, scope menu, search, hiding), `focus.md`, `tasks.md`, `ideas.md`, `posts.md`, `projects.md`, `clipboard.md`, `settings.md` (Settings, About, onboarding), `writes.md`, `motion.md` and `site.md` (teaser and privacy page). `playtest.md` and `warped-command-snapshot.md` move as they are.
  - `README.md`, `CLAUDE.md`, `CHANGELOG.md`, `PLAN.md` and `BUGS.md` stay at the root: convention, and the app reads PLAN and BUGS as this repo's task files.
  - In the same commit, update every path: `tools/preview-mocks.sh`, `tools/deploy.sh`, `CLAUDE.md`, the `/preview-mocks` skill, cross-links in the docs, and the commander's memory notes.
  - Before starting, ask the coder and content sessions to push and pause; after, tell them to pull. Confirm the split with the user first (open questions 39–41).
- [ ] User guide: tags, task files and shapes, `.spacecommand.toml`, custom formats, updates, and following symlinked folders (offered per link, never on its own)
- [ ] Privacy policy, matching the promise in About
- [ ] README rewritten for users, and `CHANGELOG.md` brought up to date

## Phase 17 · Testing

- [ ] Long playtest on real roots across all tabs. Work through `docs/design/playtest.md`, and log findings in `BUGS.md`.
- [ ] Performance: idle CPU, first scan of about 200 repos, relaunch replay
- [ ] Accessibility: VoiceOver, keyboard-only use, Reduce Motion, light mode contrast, and the menu bar mark under Increase Contrast, Reduce Transparency and tinted wallpapers
- [ ] Writer under real editors saving at the same time (Obsidian, VS Code, iA Writer)

## Phase 18 · Licensing

The alternative to the App Store: a licence key bought from space-command.ca and entered in Settings. Keep it as standard as possible, so it works the way people expect from other indie Mac apps. The demo is limited in scope, not time, and it's kind: the app is useful without a licence, nothing is ever locked or lost, and it doesn't nag (see Principles in `docs/architecture.md`). The research items are for the agent and the user alike.

- [ ] Research: how indie Mac apps sell direct today. Compare merchants of record (Paddle, Lemon Squeezy, FastSpring) and Stripe with its tax add-on, for a Canadian seller: sales tax and VAT, fees, built-in licence keys, webhooks, refunds, and the checkout's look.
- [ ] Research: the key and how it's checked. Hybrid, with offline as the base: a key signed with Ed25519 (name, email, edition, date) that the app checks with the public key it ships with, and needs no network. On top of that, an optional online check, and what it would add (refunded or shared keys, a device count) against the cost to "Nothing leaves this Mac". Any failure or no network falls back to the offline check, never to demo.
- [ ] Research: the demo's limit. Candidates: one folder, a few projects, or one tab's worth of features. It must leave the app useful, and reaching it must never hide or lock anything already shown.
- [ ] Pricing details, within the direction (one-time, $10 for one person and $50 for a team, decided 2026-10-16): the currency, what a key covers (major versions, number of Macs), a team's size, and whether education or kid pricing happens
- [ ] Design: mock Settings › Licence (paste a key, who it's licensed to, Buy…, Find My Key), and how the demo's limit shows where you reach it, in the app's voice
- [ ] Licence mechanism: verify the key, store it, unlock at once with no relaunch. Sandbox-compatible, and kept apart from a future App Store build, which wouldn't use keys.
- [ ] Buy page on space-command.ca: checkout, the key on the thank-you page and by email, and Find My Key for a lost one. Where keys are signed (the merchant's own keys, or a small webhook holding the private key) follows from the research. The site is static today.
- [ ] Tests: valid, tampered and wrong-product keys, a key from a later version, and the demo limit
- [ ] Beta mode (future, 2026-10-17): a beta build lasts 30 days, then asks for a newer one. Leaning: count from the build date stamped into the app (not first launch, so reinstalling doesn't reset it), and have Sparkle's beta feed offer the newer build well before the end. Decided 2026-10-17: an expired beta goes read-only, still showing everything, with a banner offering the update; the warning starts 3 days before; betas need a special beta key, so the beta also tests how keys work

## Phase 19 · Review

- [ ] Code review and security review of the whole app
- [ ] Every inference visible and overridable, nothing written without the user's say
- [ ] Licensing: the key check and the buy page in the security review
- [ ] Name check (the user's own research, 2026-10-17): the name may change to avoid a clash with other projects. Candidates: "Warped Space Command" or "Text Space Command". Nothing changes until the user decides. If it does, it touches the bundle and display name, About, the site and domain (space-command.ca), the social images (`marketing/`), the Sparkle feed URL and the README; the content session updates the site and images, and the coder the app
- [ ] Release readiness: Developer ID signing, notarization, the Sparkle appcast, update checks opt-in through Sparkle's first-run question, sending only the version (`SUEnableSystemProfiling` off), privacy manifest, the privacy page (`docs/design/mocks/privacy.html`; signed off and live at space-command.ca/privacy.html, deploy-2026-10-17), screenshots (real ones replace the teaser's HTML panel, Phase 14), download page copy

## Phase 20 · Launch site

- [ ] Grow the teaser into the full site: features, screenshots, docs, privacy policy
- [ ] Add the download link, and move the appcast to `https://space-command.ca/appcast.xml`. Back up the Sparkle EdDSA key first.

## Future

Ideas past launch, not yet scheduled.

- [ ] Tray popover, out of scope since 2026-10-16: focus, the next few items by priority, one "needs a look" health row, and the header ⋮. Its design stays in `docs/design/panel.md`.
- [ ] Tray only: a setting that makes the tray popover the app's only window, with no panel
- [ ] Once the tray is back, a setting for what a left-click on the menu bar mark opens: the panel (as now) or the tray's Today drop-down. Playtesting decides the default (see `docs/design/playtest.md`)
