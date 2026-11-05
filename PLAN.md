# Plan

Functionality first. Build the major components underneath, then a first usable slice, then the app one tab at a time in priority order, then finish: teaser site, onboarding, docs, testing, review, and the launch site.

- **Components (phases 2–6):** the engine and the shell, built without designing any tab's features. A phase is done when its tests pass, not when something shows on screen.
- **First light (phase 7):** a wide, rough slice through the engine and the shell on real folders, to test assumptions end to end before the tabs are finished.
- **Tabs (phases 8–13):** each tab is a vertical slice, built from its mock through to the parts of Settings it needs. A tab ships when it works against real folders. A tab whose design is incomplete starts with a mock. Each tab gets a solid pass, one at a time; only complex or less important items are deferred, and they're picked as we go rather than planned ahead (2026-10-16).
- **Finishing (phases 14–16):** the teaser site, onboarding and the docs, done.
- **To launch (phases 17–23):** in order of work: wrap-up, playtest, beta, before 1.0, review, paid launch, launch site. Each phase finishes before the next starts, so the user can test Space Command against this file. Phases 24 · Next features and 25 · Small features are discussed and mocked beside them, built as each item is decided.
- **Next (the user, 2026-10-30, updated 2026-11-03):** Projects as a filter first (Phase 25's first item), so testing covers the new layout; then local testing (Phase 18's hand tests), with Phase 25 · Small features built beside it, then one pass of motion (Phase 17's last item) and accessibility (Phase 20). Licensing waits for a release candidate (Phase 19).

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

- [x] App shell done (squashed; 0.6.0–0.32.2 in `CHANGELOG.md`): the direct and sandboxed builds, the menu bar mark and its menu, the dockable panel, the tab bar and scope menu, ⌘F search, the shared row pieces, opening files, Settings and About; then hiding the panel, three tabs (0.18.0), remembered tabs, scopes, width and focus cards, Reset Panel State, per-project editor overrides, one running copy at a time, About's "Recently added", the panel's bottom-edge fade, and the Tasks tab's second click.

## Phase 7 · First light

- [x] First light done (squashed; 0.9.0–0.11.4): a wide, rough slice on real folders (the read path, grouped items, complete with ⌘Z, priority and snooze, the focus card, refusals, the interrupted-write card, Today), used for a few days, with Today's definition checked against real use.

## Phase 8 · Tasks tab

- [x] Tasks tab done (squashed; 0.26.0–0.64.0): the progress line, the tier strip, the keyboard, Add Task with its section picker and Add Task Here, roll-off, ⌘F search across scopes, project names that go to their scope, the ‹ back to Today or All tasks, and a playtest on real folders.

## Phase 9 · Ideas

- [x] Ideas done (squashed; 0.18.0–0.24.0): shown in Tasks' groups behind the Ideas filter, unclaimed tags in groups of their own, tasks before ideas, and Make a Task, Let Go, priority and Snooze through the Writer.

## Phase 10 · Focus

Focus isn't a tab: it's the card that leads every view. The tray is out of scope for now (see Phase 24).

- [x] Focus done (squashed; 0.12.0–0.65.0): the card on every tab and scope, focus per group, the daily prompt, the offer of the next focus, a focus set today leading its card, and focusing adding to the queue (Focus Now · Cancel · Focus Next; `docs/design/focus.md`).

## Phase 12 · Projects

- [x] Projects done (squashed; 0.18.0–0.33.0): nested repos as projects, someone else's repo, the All projects board with weekly bars and news, "Since Oct 8th" as one line on the health and plan card, and Project ⓘ.

## Phase 13 · Clipboard tab

- [x] Clipboard tab done (squashed; 0.35.0–0.71.0; `docs/design/clipboard.md`): watching while the panel is open, access behaviour, detection and transforms, rich Copy, Add as Item, Services and hotkeys, the Slack transform, the project scope with Save as Reference, the Markdown chip's styles, and Open and Clean Link for a copied URL.

## Phase 11 · Posts tab

Moved after the teaser site (the user, 2026-10-20): the Posts tab's later work waits until then, keeping its number so references to Phase 11 still hold.

- [x] Done (squashed; 0.31.0–0.117.0; `docs/design/posts.md`; in full with `git show 897c2ffd:PLAN.md`): detection and Show Posts per site, rows that expand, Publish and Unpublish, Preview's tape deck, New post, a post's detail as its own scope, a post as the focus, tasks in HTML comments, and live drafts.

## Small work, by area

Smaller features and fixes from Phases 6–13 and the wrap-up, gathered by area (2026-10-17) so each group could be built and tested together.

- [x] Done (squashed; 0.34.0–0.131.1; `CHANGELOG.md`, the design log; in full with `git show 897c2ffd:PLAN.md`): chunks 1–17 of small features and fixes across every tab, each with a playtest and a help pass; then Show by kind or file, Settings › Tasks' task files, the Clipboard naming pass, Q&A, the menu bar icon setting, the stoplights, the Settings regroup, activity bars, type sizes, tab places with the filter bar, site details, and the squash notice. Every question waiting on the user up to question 85 is answered and recorded there.

## Phase 14 · Teaser site

- [x] Teaser done (squashed; in full with `git show 897c2ffd:PLAN.md`): designed and deployed to space-command.ca with `/preview` and `/deploy`, real screenshots from the demo world, the privacy page, and `/changelog/` built from `CHANGELOG.md`.

## Phase 15 · Onboarding

- [x] Done (squashed; 0.95.0–0.100.3; `docs/design/settings.md` › Onboarding; in full with `git show 897c2ffd:PLAN.md`): the welcome window, the tour project with its Tour done card, the first scan's wait, Settings as a sidebar of panes with Folders listing each folder's projects, and the one focus rule (T69).

## Phase 16 · Docs

- [x] Done (squashed): docs reorganised into `docs/`, help screenshots from the demo world, the user guide (`docs/help/`, question 29) and the privacy policy (question 28). Left for the launch site: the README for users (Phase 23).

## Phase 17 · Wrap-up

Finish what's open cleanly, with nothing half-built, so the playtest starts from a settled build (the user, 2026-10-19; no deadline).

- [x] Done (squashed; 0.131.2–0.137.0; in full with `git show 897c2ffd:PLAN.md`): a post's buttons and menus, Edit on the Open button, Posts listing every project's writing, Squash in Today, Focus the failed tests, the filter bar setting, the Settings wording pass, and Settings › Integrations.
- [ ] Motion review in the running app with the user (T70), last, once every other open item and bug is closed (`docs/design/motion.md`)

## Phase 18 · Playtest

Weeks of use on real folders, testing Space Command against this plan. Each test is one line in `TESTING.md`, ticked or failed in Show › Tests, with its steps under the same number in `TESTING-STEPS.md`; a failure goes in `BUGS.md` as one line with its T-number, and the coder fixes it before the phase ends.

- [ ] Local testing, once Projects as a filter is in (Phase 25): the hand tests in `TESTING.md`, area by area from the top; its Later group isn't part of this phase (the user, 2026-11-03)
- [ ] Long playtest on real roots across all tabs, under way (the user, 2026-11-05). Work through `docs/design/playtest.md`, and log findings in `BUGS.md`.
- [x] Done (squashed): the Writer under real editors saving at the same time, offscreen (f5b83d2: safe saves, replaced files, undo) and by hand (T113: Obsidian, VS Code, iA Writer; passed, the user, 2026-10-29)
- [x] Help pass to 0.150.0, with the 2026-11-03 audit's 15 items: content session (0a4a6f80, not deployed)
- [x] Make a VS Code update happen on demand, so T155's beachball can be sampled and fixed: done by hand on 2026-11-05 (1.144.0 to 1.145.0, sampled idle, T155 passed); `tools/vscode-update.sh` still needs a short `VSCODE_PORTABLE` path (its socket path is over macOS's 103 characters, so the copy quits at launch) and a cleanup that copes with App Management protecting an updated copy
- [ ] `BUGS.md` › Open is empty: every bug the playtest found is fixed and its test passed, T155's beachball included (the user, 2026-11-05)

## Phase 19 · Beta

A keyed beta for a few testers, before any merchant is set up (2026-10-21; `docs/architecture.md` › A keyed beta first), with beta keys made by hand. The licence agent leads the key steps, the content session the page.

Delayed until there's a release candidate (the user, 2026-11-03): whether and how to license is still undecided, so this phase and Phase 22 wait, and the tests in `TESTING.md`'s Later group that need them. A candidate needs one thing settled first: `tools/release.sh` refuses while `LicenceKeys.published` is empty, and it only publishes to the `beta` channel.

- [x] Done (squashed; 0.94.0–0.100.0; `docs/design/licensing/plan.md`; in full with `git show 897c2ffd:PLAN.md`): `SpaceCommandLicence` and `sc-licence`; the app side, with Settings › Licence, beta expiry and the read-only banner; alpha expiry; `tools/release.sh`, into the `beta` channel; beta signups on keys.space-command.ca and /pricing/ (2026-10-28, paused the same day); and the feed's address, `https://space-command.ca/appcast.xml`, in the app and the script, with the EdDSA key backed up (the file appears with the first release).
- [ ] Settle Keychain access with the user, then the user runs `sc-licence keygen` once, backs the private key up with `export`, and the published public key is committed; until then `LicenceKeys.published` is empty and `tools/release.sh` refuses (`docs/design/licensing/plan.md` step 6; the licence agent walks through it)
- [ ] Name the Slack channel on warpedvisions.slack.com (`#space-command-beta` proposed)
- [ ] `sc-licence signups`, parked on the `licence-signups` branch, and reopening beta signups, both after the Keychain answer (`docs/design/licensing/plan.md` step 6)
- [ ] Where testers download from, and a tester note (how to install, report by email or Slack): content session. /pricing/ takes signups only, and the key email's download link is unset, so this is still needed
- [ ] The first beta: `tools/release.sh` from pushed HEAD (notarized, into Sparkle's `beta` channel, tagged `beta-<version>`), keys issued with `sc-licence issue --edition beta`, and the tester note sent

## Phase 20 · Before 1.0

What the beta's feedback and the 1.0 build need: fewer settings, no Debug-only scaffolding, and speed and accessibility checked.

- [x] Done (squashed; in full with `git show 897c2ffd:PLAN.md`): the Debug-only usage log (question 86), the index's background benchmark, within budget (`tools/bench.sh`), and search under a second a keystroke (question 60).
- [ ] Settings rationalised before 1.0: review every setting with the usage counts, then combine, default or cut (`docs/design/settings.md` › Settings rationalised before 1.0)
- [ ] Remove the usage log entirely before the 1.0 release, code and stored counts alike (question 86; checked in Phase 21 · Review)
- [ ] Performance: idle CPU, first scan and relaunch replay are within budget (the background benchmark, above). Left:
  - Lag seen in Debug (2026-10-18): compare with a Release build (`/debug-release`) on the same folders; if it stays, profile in Instruments (Time Profiler, SwiftUI, Hangs) and log it in `BUGS.md`. Search was the main case, and is fast in Release.
  - [ ] Search at scale, before release (question 13): time it on 4,000 and 100,000 items in Release, typing and deleting alike, against 40–50 ms a keystroke, with `--search-bench`; move the list build off the main thread (question 74) only if a larger index needs it.
  - UI: signposts around the list build, search filtering and the completion hold, and a scripted run (scroll, search, tick, switch scope) under `xctrace` on the demo world, reporting hitches and main-thread time; budgets set from the first runs.
- [ ] Accessibility: VoiceOver, keyboard-only use, Reduce Motion, light mode contrast (meta's 11 pt Faint lines first, question 24), the panel at larger system text sizes, and the menu bar mark under Increase Contrast, Reduce Transparency and tinted wallpapers

## Phase 21 · Review

- [ ] Code review and security review of the whole app (deferred here, decided 2026-10-18; today's work had its own review)
- [ ] Every inference visible and overridable, nothing written without the user's say
- [ ] Licensing: the key check and the buy page in the security review
- [x] Done (squashed): the doc pass on what the app reads (question 6): the privacy page and the teaser's "Nothing leaves your Mac" line cover "Keep copies while the panel is closed" (b1d242e, deploy-2026-10-21-3)
- [ ] Name check before 1.0 or an App Store listing: search USPTO and CIPO for live "space command" marks in classes 9 and 42 (`docs/design/site.md` › Name check)
- [ ] Release readiness: Developer ID signing, notarization, the Sparkle appcast, update checks opt-in through Sparkle's first-run question, sending only the version (`SUEnableSystemProfiling` off), privacy manifest, the privacy page (`docs/design/mocks/privacy.html`; signed off and live at space-command.ca/privacy.html, deploy-2026-10-17), screenshots (real ones replace the teaser's HTML panel, Phase 14), download page copy

## Phase 22 · Paid launch

The alternative to the App Store: a licence key bought from space-command.ca and entered in Settings, working the way people expect from other indie Mac apps. The demo is limited in scope, not time, and it's kind: the app is useful without a licence, nothing is ever locked or lost, and it doesn't nag (Principles in `docs/architecture.md`). The design and build order live in `docs/design/licensing/` (`proposal.md`, `plan.md`, and its `README.md`), owned by the "space-command license agent" session, which builds the licence library too (question 2). The user approved the approach and plan on 2026-10-19. A keyed beta comes first (2026-10-21; `docs/architecture.md` › A keyed beta first), with beta keys made by hand. keys.space-command.ca is live for beta signups only; Paddle and the signer's selling side (`plan.md` step 5) wait.

- [x] Done (squashed): the demo's limit decided, one project (the user, 2026-10-28; `mocks/licence.html` B), and Updates moved into Settings › Licence and Updates (0.136.3, 307a13e8; `docs/design/settings.md` › Updates).
- [ ] The demo limit in the app: only the library's `DemoLimit` exists so far (`docs/design/licensing/plan.md` step 4)
- [ ] Answer the licensing proposal's open questions (`docs/design/licensing/proposal.md`)
- [ ] Research: how indie Mac apps sell direct today. Compare merchants of record (Paddle, Lemon Squeezy, FastSpring) and Stripe with its tax add-on, for a Canadian seller: sales tax and VAT, fees, built-in licence keys, webhooks, refunds, and the checkout's look.
- [ ] Pricing details, within the direction (one-time, $10 for one person and $50 for a team, decided 2026-10-16): the currency, what a key covers (major versions, number of Macs), a team's size, and whether education or kid pricing happens
- [ ] Buy page on space-command.ca: checkout, the key on the thank-you page and by email, Find My Key (`docs/architecture.md` › Platform)
- [ ] Tests: valid, tampered and wrong-product keys, a key from a later version, and the demo limit
- [ ] Team keys per email (the user, 2026-10-28): a Team purchase issues a key of its own to each person's email, up to its seat limit, rather than one shared key; `LICENSE` §1 already says so. With the license agent.
- [ ] A BC lawyer reviews `LICENSE`, the terms of sale and the refund policy together, before selling opens, chiefly the warranty and liability clauses and whether the buyer sees the licence before paying (the buy page or checkout links to it) (the user, 2026-10-28, later).

## Phase 23 · Launch site

- [ ] Grow the teaser into the full site: features, screenshots, docs, privacy policy
- [ ] Teaser for four tabs, once the layout settles in testing: redraw its shots, then its tab hit areas, `projects` and `project` alt text, and script's Projects views (0.150.0; `docs/design/panel.md` › Projects is a filter)
- [ ] Convert space-command.ca to Hugo: teaser, help, changelog, privacy and the staged pages, with `/preview` and `/deploy` on top (the user, 2026-11-03; content session; `docs/design/site.md` › Hugo conversion)
- [x] hugo-warped-product: shapes and type sizes as tokens, "Built in Canada" in the theme (8d11af67; `docs/design/site.md` › Hugo conversion)
- [ ] hugo-warped-product: its own repo after the first Hugo deploy (`docs/design/site.md` › Hugo conversion)
- [ ] Add the download link, on the site and in the setup help (`docs/help/setup.md`, decided 2026-10-18, question 29). The appcast's move is Phase 19's, for the beta.
- [ ] Publish the series' first post on warpedvisions.org after the warped updates (the link 404s until then)
- [ ] More teaser-line variants for the palette image (2026-10-17, content session)
- [ ] README rewritten for users (`CHANGELOG.md` is kept current with every build since 2026-10-24)

- [x] Done (squashed): help for custom task formats (`docs/help/tasks.md`)

**Search and sharing (reviewed 2026-10-18; to settle with the user once the www redirect is tested)**

- [x] Done (squashed; b1d242e, deploy-2026-10-21-3): the www redirect, canonical links, `robots.txt` and `sitemap.xml`, page titles and descriptions, Open Graph and Twitter tags, `WebSite` JSON-LD (`SoftwareApplication` waits for launch), a 404 page, and help descriptions per doc.
- [ ] At launch, `/changelog/` lists releases rather than builds (`docs/changelog-style.md`)
- [ ] Google Search Console and Bing Webmaster Tools: verify the domain by DNS TXT and submit the sitemap (the user's accounts)
- [ ] Lighter screenshots: WebP in the existing `<picture>`, `loading="lazy"` below the fold, and a long cache for `shots/` and the icons (now `max-age=600`)
- [ ] Links in: the warpedvisions.org series and the repo's README link the site; at launch, AlternativeTo and MacUpdate listings

## Helper · obsidian-command

An optional download for Obsidian: warped-command cut down to authoring help (tags, dates, checklists), replacing `warped-todo` in place. Named ␣⌘ Space Command for Obsidian (id `space-command`) since its 1.0.0, in `integrations/obsidian/` in this repo since 2026-10-20 (folded in with `git subtree`; its own `integrations/obsidian/CLAUDE.md` covers building it). Version 1.1.0 is published at space-command.ca/help/obsidian/. Design in `docs/design/obsidian-command.md`. Not on the launch path.

- [x] Done (squashed; `docs/design/obsidian-command.md`): the keep/drop list settled and forked to the plugin's repo (2026-10-19); Space Command's side, the `spacecommand://reveal` link and opening vault notes through the plugin (0.72.0); the plugin stripped to authoring help with Space Command's tag rules; Space Command for Obsidian 1.0.0 released with its zip and install steps (2026-10-20), its hand tests run (W1–W15, T15); the download page live (deploy-2026-10-20, 1.1.0); and the plugin's repo folded into `integrations/obsidian/` with `git subtree` (questions 23, 47, 91).

## Phase 24 · Next features

What was Future, made a phase of its own (the user, 2026-10-29) so each item can be discussed and mocked where needed, starting now, beside the playtest. Each is built once it's decided, and none blocks Phases 18–23. Accessibility isn't here: it's Phase 20, before 1.0.

- [x] Done (squashed; 0.80.0–0.145.0; in full with `git show 897c2ffd:PLAN.md`, steps in `git show f8637cb4:PLAN.md`): triage lists, simpler focus blocks, Focus the `#p0`s, Pick anything, Preview with a site's own config, Squash Phase, the one edit card, Today's filters, test rounds, Today's budget, the focus queue's peek, focusing a group, tag levels, and Space Command for VS Code (from 2026-10-28, in its own session).

**Claude-friendly** (a group, the user's call 2026-10-19): Space Command working well beside Claude Code sessions in the same repos.

- [ ] Claude knows the user's own edits made in Space Command (`docs/design/claude.md` › The user's edits): built in 0.146.0, waiting on T175
- [ ] Send to a running Claude Code session through a channel (`docs/design/claude.md` › Channels)

**Plans and projects**

- [ ] Onboarding inside the panel, after review (moved from Phase 15, 2026-10-27)

**Posts and Clipboard**

- [ ] Blogging systems other than Hugo: a plain Markdown folder first, then Jekyll, Eleventy and Astro, each with fixtures and hand tests (decided, question 93; `docs/design/posts.md`)
- [ ] Images and files on the Clipboard tab, with Save to Post: decided (questions 105–115; `docs/design/clipboard.md` › Images, files and Save to Post, `mocks/clipboard-images.html`)

**The tray** (out of scope since 2026-10-16; its design stays in `docs/design/panel.md`)

- [ ] Tray popover: focus, the next few items by priority, one "needs a look" health row, and the header ⋮
- [ ] Tray only: a setting that makes the tray popover the app's only window, with no panel
- [ ] Once the tray is back, a setting for what a left-click on the menu bar mark opens: the panel (as now) or the tray's Today drop-down. Playtesting decides the default (see `docs/design/playtest.md`)

## Phase 25 · Small features

Next (the user, 2026-10-30): the small, decided items from Phase 24, gathered so they can be picked off beside the local testing, before the motion, accessibility and licence pass. Build in this order. All are decided but the last, a stretch. Only the plugin has been started.

- [x] Projects is a filter, not a tab: four tabs, a project's card on each, the board on Today and in the picker; before the local testing (decided, questions 131–134; `docs/design/panel.md` › Projects is a filter)
- [x] A project's page shows its next tasks, draft and latest copy (0.149.0; `docs/design/projects.md` › A project's page shows what's next)
- [x] Rename a project without renaming its folder, also from its right-click menu (0.151.0–0.153.0; decided, questions 87–88; `docs/design/projects.md` › Rename a project)
- [x] Space Command for Claude Code (`docs/design/claude.md` › The plugin): plugin 0.3.0 installs from its zip on the site (deploy-2026-11-05), with its Settings row (0.154.0) and help page (0b85c78b); T190 passed (the user, 2026-11-05)
- [x] Answers sent straight to a session: a file the session reads first (0.152.0; plugin 0.3.0); channels later (decided, question 90; `docs/design/claude.md`)
- [x] A session points the user at an item in the panel: a `CLAUDE.md` snippet in the help for `spacecommand://reveal` links, content session (d6f07954; `docs/help/tips.md`; decided, question 91; `docs/design/claude.md`)
- [x] Stretch: links in an opened copy's preview underline on hover, on an AppKit text view (question 6; 0.153.5, T189).

## Future

Ideas not yet in a phase. New ones land here, and move into a phase once the user picks them up.


## 2.0 candidates

Features to consider for 2.0, not committed and not before 1.0 (the user, 2026-11-03). New ones land here with a pointer to their notes.

- [ ] System Reminders as a special project, read in with completion only (`docs/design/tasks.md` › System Reminders)
- [ ] The current focus in VS Code's status bar: the app writes the file since 0.152.2, the extension's side is unbuilt (moved from Phase 25, the user, 2026-11-05; `docs/design/claude.md` › The focus file)
