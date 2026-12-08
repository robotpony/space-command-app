# Plan

Functionality first. Build the major components underneath, then a first usable slice, then the app one tab at a time in priority order, then finish: teaser site, onboarding, docs, testing, review, and the launch site.

- **Components (phases 2–6):** the engine and the shell, built without designing any tab's features. A phase is done when its tests pass, not when something shows on screen.
- **First light (phase 7):** a wide, rough slice through the engine and the shell on real folders, to test assumptions end to end before the tabs are finished.
- **Tabs (phases 8–13):** each tab is a vertical slice, built from its mock through to the parts of Settings it needs. A tab ships when it works against real folders. A tab whose design is incomplete starts with a mock. Each tab gets a solid pass, one at a time; only complex or less important items are deferred, and they're picked as we go rather than planned ahead (2026-10-16).
- **Finishing (phases 14–16):** the teaser site, onboarding and the docs, done.
- **To launch (phases 17–23):** in order of work: wrap-up, playtest, before 1.0, beta, review, launch site, with the paid launch moved to version 2 (2026-12-08) (Phase 20 moved ahead of Phase 19 on 2026-11-18, the user; both kept their numbers, as Phase 11 did). Each phase finishes before the next starts, so the user can test Space Command against this file. Phases 24 · Next features and 25 · Small features are discussed and mocked beside them, built as each item is decided.
- **Version 1 is free (the user, 2026-12-08).** No keys or limits; keys, the beta programme and selling move to version 2, with the MCP. **Beta date: 2026-12-08 (the user, 2026-12-07).** The first free build ships before the MCP work starts. The beta no longer waits for the hand tests or accessibility; they run beside it and before 1.0. Phase 20's other items finish before the first build is posted (the user, 2026-12-08). The must-do list is Phase 19's "For 2026-12-08" below, and `TODO.md` › Blocking the beta.
- **Next (updated 2026-11-18):** Phases 24 and 25 have nothing decided left to build, the Settings pass is done (0.166.0–0.166.8, then the panel's colours in 0.168.2–0.168.5), and `BUGS.md` › Open is empty, so the playtest leads (Phase 18): the hand tests, Posts and Preview first (the user, 2026-11-07, question 96), and the long playtest on real roots. The free beta is decided and its app side built (0.169.0), and keygen has run (2026-11-18), so the beta waits on the playtest, `sc-licence signups`, Discord, the beta page and its words (Phase 19).

## Path to release

Where things stand on 2026-11-18, at 0.168.5: every feature planned for 1.0 is built. What's left is checking, deciding and shipping, and nothing on the list below needs new design.

The long pole is the hand tests. `TESTING.md` has 109 open tests outside its Later group, and 59 passed; Reading and writing files, and Today, Tasks and Projects passed in full on 2026-11-13. The count grows as each build adds its tests. At that pace the checklist takes two to three more weeks of steady ticking; at a test a day it takes months. Triage shortens it: many open tests predate 0.150.0 (Projects as a filter) and 0.155.0 (the Settings cut), and some check behaviour that has since been redrawn, so retiring or merging those comes before running them.

The order, each step finishing before the next:

1. Triage the open hand tests: retire what's superseded, merge near-duplicates, keep one per behaviour (the coder, with the user's say on each retirement).
2. Run the rest, area by area, Posts and Preview first; fix what fails (Phase 18).
3. ~~Decide the licensing shape for the first public build.~~ Decided 2026-11-18 (the user): a free beta to gauge interest, with selling after it (Phase 19, below).
4. Generate the signing key (`sc-licence keygen`, Phase 19). `tools/release.sh` refuses without it, and the free beta's keys are signed with it.
5. One pass of motion and accessibility together, then the performance checks and the usage log's removal (Phases 17 and 20).
6. The free beta: an open download, limited to one project without a key, with free beta keys by request (Phase 19).
7. The review: code, security, inferences, name check, release readiness (Phase 21). The name check and a security pass on what faces outward (Sparkle, the signer, the key check) come before the beta; the rest before 1.0.
8. Selling, after the beta (Phase 22), then the launch site, download link and README for users (Phase 23).

Decisions only the user can make, each blocking the step named:

- Keychain access for `sc-licence` (step 4; `docs/design/licensing/plan.md` step 6).
- Whether the beta waits for every hand test, or starts once the Posts, Preview, Focus and Today areas pass and the rest run beside it (step 6).
- Where `sc-licence signups` keeps the signer's admin token (the licence agent recommends the login Keychain), which blocks merging it.
- Whether each beta signup is still reviewed by hand in the open beta (`docs/design/licensing/proposal.md` question 41; 37–40 answered 2026-11-18, adaaec8c).
- Whether the lawyer sees `LICENSE`'s beta changes before the beta or at Phase 22.

Phases are `##` headings with checkboxes, so Space Command can read this file itself. Design decisions live in `docs/design/` (the design log, one file per area), and architecture in `docs/architecture.md`.

## Between the beta and 1.0

What's left once the free beta is out, from `TODO.md` (brought up to date 2026-11-18). Each line points to its phase, where the items live; the beta's own work is Phase 19, and the name check and the outward-facing security pass come before it (Path to release, step 7), as do Phase 17's motion review and all of Phase 20 (step 5).

- Phase 18: the long playtest on real roots, and `BUGS.md` › Open empty at the end, with T230 and T241 passed.
- Phase 21: the whole-app code and security review, every inference visible and overridable, and release readiness.
- Phase 22: selling, moved to version 2 (2026-12-08).
- Phase 23: the full site, the teaser for four tabs, the download link for 1.0, a README for users, `/changelog/` by release, lighter screenshots, and links in.

Already done since `TODO.md` listed them: Settings rationalized and search timed at scale (0.155.x), T155 (passed 2026-11-05), the demo limit (0.169.0), space-command.ca on Hugo (d10568d6), and Search Console (2026-11-18; Bing skipped).

## Phases 1–16 · Built

Every phase from design to docs, squashed to a line each (in full with `git show 897c2ffd:PLAN.md`, and in git history before that). Phase 11 kept its number when it moved after the teaser site, so references to it still hold.

- [x] Phase 1 · Design: architecture, palette and colour roles, every view mocked in dark and light, the scope menu, the menu bar dot, the affordance floor, the ␣⌘ icon, and type (SF Pro Rounded, SF Mono).
- [x] Phase 2 · Platform spikes (outcomes in `docs/architecture.md`, code in `spikes/`): both builds notarized, folder bookmarks, FSEvents replay, Sparkle, running `hugo`, clipboard privacy, the menu bar dot, editor URL schemes. Re-test clipboard privacy on each macOS update.
- [x] Phase 3 · Core: `SpaceCommandCore`, its parsers, custom task formats, mutations and the anchor cascade.
- [x] Phase 4 · Index: `SpaceCommandIndex`, with the GRDB store, FSEvents, the scanner, projects, tag links and health.
- [x] Phase 5 · Writer: per-file serial writes in place, refusals, undo from the journal, crash recovery.
- [x] Phase 6 · App shell (0.6.0–0.32.2): both builds, the menu bar mark, the dockable panel, tabs and scopes, search, Settings and About.
- [x] Phase 7 · First light (0.9.0–0.11.4): a rough slice on real folders, used for a few days.
- [x] Phase 8 · Tasks tab (0.26.0–0.64.0), Phase 9 · Ideas (0.18.0–0.24.0), Phase 10 · Focus (0.12.0–0.65.0; `docs/design/focus.md`), Phase 12 · Projects (0.18.0–0.33.0), Phase 13 · Clipboard tab (0.35.0–0.71.0; `docs/design/clipboard.md`), and Phase 11 · Posts tab (0.31.0–0.117.0; `docs/design/posts.md`).
- [x] Small work, by area (0.34.0–0.131.1): chunks 1–17 of small features and fixes across every tab, each with a playtest and a help pass, and every question up to 85 answered.
- [x] Phase 14 · Teaser site, Phase 15 · Onboarding (0.95.0–0.100.3; `docs/design/settings.md` › Onboarding) and Phase 16 · Docs (the user guide in `docs/help/`, the privacy policy). The README for users is left for Phase 23.

## Phase 17 · Wrap-up

Finish what's open cleanly, with nothing half-built, so the playtest starts from a settled build (the user, 2026-10-19; no deadline).

- [x] Done (squashed; 0.131.2–0.137.0; in full with `git show 897c2ffd:PLAN.md`): a post's buttons and menus, Edit on the Open button, Posts listing every project's writing, Squash in Today, Focus the failed tests, the filter bar setting, the Settings wording pass, and Settings › Integrations.
- [x] Motion review in the running app with the user (T70), last, once every other open item and bug is closed (`docs/design/motion.md`)

## Phase 18 · Playtest

Weeks of use on real folders, testing Space Command against this plan. Each test is one line in `TESTING.md`, ticked or failed in Show › Tests, with its steps under the same number in `TESTING-STEPS.md`; a failure goes in `BUGS.md` as one line with its T-number, and the coder fixes it before the phase ends.

- [x] Done (squashed): Local testing; Long playtest on real roots across all tabs, under way (the user, 2026-11-05). Work through `docs/design/playtest.md`, and log findings in `BUGS.md`; the Writer under real editors saving at once (f5b83d2; T113 passed 2026-10-29), the help pass to 0.150.0 (0a4a6f80, deploy-2026-11-05), and VS Code updates on demand with `tools/vscode-update.sh` (T155 passed 2026-11-05; df9f21e2); `BUGS.md` › Open is empty at the phase's end

## Phase 20 · Before 1.0

What the 1.0 build needs: fewer settings, no Debug-only scaffolding, and speed and accessibility checked. It finishes before the first beta build is posted (the user, 2026-12-08), except accessibility, which moves to after the beta (Phase 21).

- [x] Done (squashed; in full with `git show 897c2ffd:PLAN.md` and `git show 6e2f8b93:PLAN.md`): the Debug-only usage log (question 86), the index's background benchmark, within budget (`tools/bench.sh`), search under a second a keystroke (question 60), and Settings rationalized in 0.155.0–0.155.1 (T191; `docs/design/settings.md` › The review).
- [x] Remove the usage log entirely before the 1.0 release, code and stored counts alike (question 86; checked in Phase 21 · Review); gone in 0.169.2, its 34 counts judged too few to keep (the user, 2026-11-19)
- [x] Remove the copy log entirely before release, code and log file alike (`App/Sources/CopyLog.swift` and its call in `ClipboardController.check`; `docs/design/clipboard.md` › The copy log); gone in 0.171.7, its file deleted at launch (Bruce, 2026-12-08)
- [x] Performance: idle CPU, first scan and relaunch replay are within budget (the background benchmark). Left:
  - [x] Done (squashed): search at scale, off the main thread and accepted for 1.0 at 19–65 ms a keystroke on 4,000 items, in 0.155.2–0.155.5 (T192; `docs/design/tasks.md` › Search at scale, timed; rerun with `tools/search-bench.sh`)
  - [x] Debug lag (seen 2026-10-18): compare with `/debug-release` on the same folders; if it stays, profile in Instruments and log it in `BUGS.md`. Search, the main case, is fast in Release. Offscreen on 2026-11-19, Debug without the optimizer built lists 2–4× slower but within a frame (`tools/ui-timing.sh --onone`: 3.8 ms at the 95th percentile on 4,000 items), and a search keystroke settled no slower than the optimized build's; complete (the user, 2026-12-08), with no hands-on comparison.
  - [x] UI timing: signposts around the list build, search filtering and the completion hold, and a scripted run under `xctrace` on the demo world, with budgets set from the first runs; in 0.169.3, `tools/ui-timing.sh` on the demo world and 4,000 items, all within budget (list build 1.7 ms and search build 0.9 ms at the 95th percentile on 4,000 items, a hold 0.65 s in place and 1.03 s when its row moves). Each tick builds the list about 50 times during its hold, cheap at this size.

## Phase 19 · Beta

**Version 1 is free, with no limits (the user, 2026-12-08; `docs/architecture.md` › Platform).** The first builds are 0.x betas of version 1 on Sparkle's `beta` channel, downloaded from space-command.ca/download/ with no key, signup or expiry. Bugs and ideas go to GitHub Issues and Discussions on the public repo, `robotpony/space-command-app`. Keys, a beta programme and selling move to version 2, with the MCP server; the licence code stays in the app, switched off. This replaces the free beta of 2026-11-18 and the keyed beta of 2026-10-21, kept below as history.

**Ships once Phase 20 is done (the user, 2026-12-08).** In order:

1. Licensing switched off in version 1 builds: no demo limit, Demo chip or banner, Settings › Licence or build expiry, and no /beta/ links (the coder).
2. The Developer ID Application certificate in the login Keychain, its `.p12` backed up, and the `space-command` notarytool profile checked (Bruce; the item below).
3. `tools/release.sh dry-run`, then a smoke test of that build on a test index: the welcome, every project followed with no key, Sparkle's first-run question and an update check.
4. A narrow security check of what faces outward: the feed over HTTPS with its EdDSA signature, `SUEnableSystemProfiling` off, and the download page (the rest of Phase 21 stays before 1.0).
5. Go live and ship: the release on /download/, the site deployed, and the first build announced.

- [x] Done (squashed; 0.94.0–0.100.0; `docs/design/licensing/plan.md`; in full with `git show 897c2ffd:PLAN.md`): `SpaceCommandLicence` and `sc-licence`; the app side, with Settings › Licence, beta expiry and the read-only banner; alpha expiry; `tools/release.sh`, into the `beta` channel; beta signups on keys.space-command.ca and /pricing/ (2026-10-28, paused the same day); and the feed's address, `https://space-command.ca/appcast.xml`, in the app and the script, with the EdDSA key backed up (the file appears with the first release).
- [x] Keychain access settled and `sc-licence keygen` run (the user, 2026-11-18; 7e2e3902): key pair 1's public key is in `LicenceKeys.published`, its private key in the login Keychain, backed up by the user with `export`. Direct builds are betas or the demo, no longer alphas.
- [x] Licensing design updated for the free beta (8a0564a2; `docs/design/licensing/proposal.md` §12a, §13, §16, questions 37–41). The order: the Keychain answer, then keygen, then the app changes and `sc-licence signups` on main, then the form reopens and the beta page goes up.
- [x] The demo limit in the app, one project without a key, for beta builds (moved from Phase 22; the library's `DemoLimit` exists; `docs/design/licensing/plan.md` step 4) (0.169.0)
- [x] A keyless beta build is the demo, writable: the beta-key refusal and its banner go, and Get a Beta Key… opens the signup form (proposal §13) (0.169.0)
- [x] A beta key lasts a year from its own issue date or until 2.0, whichever comes first (the user, 2026-11-18, questions 37–38): every 1.x build takes it until issued + 365 days, then the demo, and a 2.0 build takes none; Settings › Licence shows the key's end and the build's (0.169.0; proposal §13)
- [x] The key email says a late joiner's key ends at 2.0, with the tester note (3b22c071)
- [x] Beta builds run 90 days and warn 7 days before, from day 83; an alpha keeps 3 (question 40) (0.169.0)
- [x] Any valid key unlocks a beta build, comp now and paid later (question 39) (0.169.0)
- [x] Licensing switched off in version 1 builds, kept in the code for version 2: the demo limit, the Demo chip and banner, Settings › Licence, beta and alpha expiry, and Get a Beta Key… (the user, 2026-12-08); switched off in 0.172.0 by `Licensing.on` in `App/Sources/Licensing.swift` (Debug: `--licensing`)
- [x] The beta page written (9772b249, not deployed): /beta/ with the download card and Discord invite as disabled placeholders and the signup form moved from /pricing/ (checked against the signer's redirect and fields); /pricing/ free during the beta, with the planned prices marked as for after it; the privacy page names Discord
- [x] The download page: /download/ replaces /beta/ (301), free with no key form, with an On GitHub card; /pricing/ taken down (301 to /download/); the privacy page drops the beta signup and buying sections (26c6a5c0, 84c5db16, the user, 2026-12-08)
- [x] `LICENSE` rewritten as free to use, not open source: no keys, Paddle or refunds; the source public to read; copying, changing and redistributing reserved; the integrations still MIT (the user, 2026-12-08; with the licence agent, Bruce approves the text) (a12cc09f; the Claude Code plugin MIT too, f5499060)
- [ ] Go live: the first release's download URL on /download/, then the site deployed, linked from the teaser and the README
- [x] Demo follow-ups (the user, 2026-11-18; 0.169.1, Get a Beta Key… opening /beta/ too): Settings › Sites lists every site in the demo, as Folders does, and the Reveal card's "Not followed in the demo" clears on a scope change
- [x] The demo's banner: a Demo chip by every tab's scope title that brings the card back, and a Sage card under the focus card that ✕ hides until the next day, Amber when the demo falls back (the user, 2026-11-23; `docs/design/licensing/proposal.md` › 12, questions 42–45; `mocks/demo-banner.html`) (0.170.0; T247, T248)
- [x] The beta's words (/pricing/ and privacy done in 9772b249): `LICENSE`'s beta changes (a beta key's end in §1, "except a beta key" in what a key covers, and a short beta clause: free, may have bugs, keep backups, may change or stop; proposal §16), before the page goes up (31402c65, 2026-11-23; the lawyer sees them at Phase 22)
- [ ] A Developer ID Application certificate for team `7J49PFSP65` in the login Keychain, its `.p12` backed up (the user, from 2026-11-20): Release builds, `/debug-release` and `tools/release.sh` all sign with it, and this Mac has none (Xcode › Settings › Accounts › Manage Certificates…, Account Holder only)
- [ ] The first beta: `tools/release.sh` from pushed HEAD (notarized, into Sparkle's `beta` channel, tagged `beta-<version>`)

## Phase 21 · Review

- [ ] Accessibility, after the beta (moved from Phase 20, the user, 2026-12-08): VoiceOver, keyboard-only use, Reduce Motion, light mode contrast (meta's 11 pt Faint lines first, question 24), the panel at larger system text sizes, and the menu bar mark under Increase Contrast, Reduce Transparency and tinted wallpapers
- [ ] Code review and security review of the whole app (deferred here, decided 2026-10-18; planned 2026-11-11 in `docs/design/review.md`)
- [ ] Every inference visible and overridable, nothing written without the user's say
- [ ] Licensing: the key check and the buy page in the security review
- [x] Done (squashed): the doc pass on what the app reads (question 6): the privacy page and the teaser's "Nothing leaves your Mac" line cover "Keep copies while the panel is closed" (b1d242e, deploy-2026-10-21-3)
- [x] Name check before 1.0 or an App Store listing: USPTO and CIPO searched for live "space command" marks in classes 9 and 42, and the name is clear (done weeks before 2026-11-19, the user; `docs/design/site.md` › Name check)
- [ ] Release readiness: Developer ID signing, notarization, the Sparkle appcast, update checks opt-in through Sparkle's first-run question, sending only the version (`SUEnableSystemProfiling` off), privacy manifest, the privacy page (`docs/design/mocks/privacy.html`; signed off and live at space-command.ca/privacy.html, deploy-2026-10-17), screenshots (real ones replace the teaser's HTML panel, Phase 14), download page copy

## Phase 22 · Paid launch (version 2)

Moved to version 2, planned with the MCP server, with the keys and beta programme (the user, 2026-12-08). Nothing here blocks version 1. Discord and `sc-licence signups` (the `licence-signups` branch) wait here too.

The alternative to the App Store: a licence key bought from space-command.ca and entered in Settings, working the way people expect from other indie Mac apps. The demo is limited in scope, not time, and it's kind: the app is useful without a licence, nothing is ever locked or lost, and it doesn't nag (Principles in `docs/architecture.md`). The design and build order live in `docs/design/licensing/` (`proposal.md`, `plan.md`, and its `README.md`), owned by the "space-command license agent" session, which builds the licence library too (question 2). The user approved the approach and plan on 2026-10-19. A keyed beta comes first (2026-10-21; `docs/architecture.md` › A keyed beta first), with beta keys made by hand. keys.space-command.ca is live for beta signups only; Paddle and the signer's selling side (`plan.md` step 5) wait. After the free beta (the user, 2026-11-18): only the demo limit, moved to Phase 19, comes before it.

- [x] Done (squashed): the demo's limit decided, one project (the user, 2026-10-28; `mocks/licence.html` B), and Updates moved into Settings › Licence and Updates (0.136.3, 307a13e8; `docs/design/settings.md` › Updates).
- [ ] Answer the licensing proposal's open questions (`docs/design/licensing/proposal.md`)
- [x] Research: how indie Mac apps sell direct today, merchants of record (Paddle, Lemon Squeezy, FastSpring) against Stripe with its tax add-on, for a Canadian seller. Paddle is picked (the user, recorded 2026-11-19; `docs/design/licensing/paddle-setup.md`).
- [ ] Open source instead of selling: the user is weighing it as the alternative to Paddle, undecided (2026-11-19; `docs/architecture.md` › Platform)
- [ ] Pricing details, within the direction (one-time, $10 for one person and $50 for a team, decided 2026-10-16): the currency, what a key covers (major versions, number of Macs), a team's size, and whether education or kid pricing happens
- [ ] Buy page on space-command.ca: checkout, the key on the thank-you page and by email, Find My Key (`docs/architecture.md` › Platform)
- [ ] Tests: valid, tampered and wrong-product keys, a key from a later version, and the demo limit
- [ ] Team keys per email (the user, 2026-10-28): a Team purchase issues a key of its own to each person's email, up to its seat limit, rather than one shared key; `LICENSE` §1 already says so. With the license agent.
- [ ] A BC lawyer reviews `LICENSE`, the terms of sale and the refund policy together, before selling opens, chiefly the warranty and liability clauses and whether the buyer sees the licence before paying (the buy page or checkout links to it) (the user, 2026-10-28, later).

## Phase 23 · Launch site

- [ ] Grow the teaser into the full site: features, screenshots, docs, privacy policy
- [ ] Teaser for four tabs, once the layout settles in testing: redraw its shots, then its tab hit areas, `projects` and `project` alt text, and script's Projects views (0.150.0; `docs/design/panel.md` › Projects is a filter)
- [x] Done (squashed): help for custom task formats (`docs/help/tasks.md`), hugo-warped-product's shapes and type sizes as tokens with "Built in Canada" (8d11af67), and space-command.ca built with Hugo (d10568d6), first deployed as deploy-2026-11-05 (`docs/design/site.md` › Hugo conversion). The teaser, privacy, pricing, 404 and find-my-key pages are still whole HTML files, not on the theme.
- [ ] hugo-warped-product: its own repo once a second brochure site would share it, not before (the user, 2026-11-18; `docs/design/site.md` › Hugo conversion) #snooze
- [ ] Add the download link, on the site and in the setup help (`docs/help/setup.md`, decided 2026-10-18, question 29). The appcast's move is Phase 19's, for the beta.
- [x] The series on warpedvisions.org, live at /projects/space-command/ with its feed, where the teaser's Follow along and feed links point (ec326a0c, checked 2026-11-09)
- [ ] More teaser-line variants for the palette image (2026-10-17, content session)
- [ ] README rewritten for users (`CHANGELOG.md` is kept current with every build since 2026-10-24)


**Search and sharing (reviewed 2026-10-18; to settle with the user once the www redirect is tested)**

- [x] Done (squashed; b1d242e, deploy-2026-10-21-3): the www redirect, canonical links, `robots.txt` and `sitemap.xml`, page titles and descriptions, Open Graph and Twitter tags, `WebSite` JSON-LD (`SoftwareApplication` waits for launch), a 404 page, and help descriptions per doc.
- [ ] At launch, `/changelog/` lists releases rather than builds (`docs/changelog-style.md`)
- [x] Google Search Console: domain verified by DNS TXT and the sitemap submitted (the user, 2026-11-18). Bing Webmaster Tools skipped as unimportant (the user, 2026-11-18); if wanted later, import the site from Search Console.
- [ ] Lighter screenshots: WebP in the existing `<picture>`, `loading="lazy"` below the fold, and a long cache for `shots/` and the icons (now `max-age=600`)
- [ ] Links in: the warpedvisions.org series and the repo's README link the site; at launch, AlternativeTo and MacUpdate listings

## Helper · obsidian-command

An optional download for Obsidian: warped-command cut down to authoring help (tags, dates, checklists), replacing `warped-todo` in place. Named ␣⌘ Space Command for Obsidian (id `space-command`) since its 1.0.0, in `integrations/obsidian/` in this repo since 2026-10-20 (folded in with `git subtree`; its own `integrations/obsidian/CLAUDE.md` covers building it). Version 1.1.0 is published at space-command.ca/help/obsidian/. Design in `docs/design/obsidian-command.md`. Not on the launch path.

- [x] Done (squashed; `docs/design/obsidian-command.md`): the keep/drop list settled and forked to the plugin's repo (2026-10-19); Space Command's side, the `spacecommand://reveal` link and opening vault notes through the plugin (0.72.0); the plugin stripped to authoring help with Space Command's tag rules; Space Command for Obsidian 1.0.0 released with its zip and install steps (2026-10-20), its hand tests run (W1–W15, T15); the download page live (deploy-2026-10-20, 1.1.0); and the plugin's repo folded into `integrations/obsidian/` with `git subtree` (questions 23, 47, 91).

## Phase 24 · Next features

What was Future, made a phase of its own (the user, 2026-10-29) so each item can be discussed and mocked where needed, starting now, beside the playtest. Each is built once it's decided, and none blocks Phases 18–23. Accessibility isn't here: it's Phase 20, before 1.0.

- [x] Done (squashed; 0.80.0–0.161.0; in full with `git show 897c2ffd:PLAN.md` and `git show 6e2f8b93:PLAN.md`, steps in `git show f8637cb4:PLAN.md`): triage lists, simpler focus blocks, Focus the `#p0`s, Pick anything, Preview with a site's own config, Squash Phase, the one edit card, Today's filters, test rounds, Today's budget, the focus queue's peek, focusing a group, tag levels, Space Command for VS Code (from 2026-10-28, in its own session), blogs other than Hugo (plain Markdown, Jekyll, Hexo, Eleventy and Astro, 0.156.1–0.161.0; `docs/design/posts.md`), and images and files on the Clipboard tab with Save to Post (0.157.0; `docs/design/clipboard.md`).

**Claude-friendly** (a group, the user's call 2026-10-19): Space Command working well beside Claude Code sessions in the same repos.

- [ ] Claude knows the user's own edits made in Space Command (`docs/design/claude.md` › The user's edits): built in 0.146.0, waiting on T175
- [ ] An MCP server for Claude Code, in the plugin, in six phases: finish the spec, split out the engine, the engine process with reads and questions, file writes, the agent loop, then recap and presentation (`docs/design/mcp/architecture.md` › Build plan); spec in the MCP session
- [ ] Space Command for Claude Code logs every `sc writes` and `sc answers` run, empty ones included (`docs/design/mcp/research.md` › Gaps the transcripts can't answer)
- [ ] The app counts how each ␣⌘ Questions copy is answered: Copy Answers, Send to Session, or not at all (`docs/design/mcp/research.md` › Gaps the transcripts can't answer)

**The tray** (out of scope since 2026-10-16; its design stays in `docs/design/panel.md`)

- [ ] Tray popover: focus, the next few items by priority, one "needs a look" health row, and the header ⋮
- [ ] Tray only: a setting that makes the tray popover the app's only window, with no panel
- [ ] Once the tray is back, a setting for what a left-click on the menu bar mark opens: the panel (as now) or the tray's Today drop-down. Playtesting decides the default (see `docs/design/playtest.md`)

## Phase 25 · Small features

The small, decided items from Phase 24, built beside the local testing (the user, 2026-10-30).

- [x] Done (squashed; 0.147.0–0.168.5; in full with `git show 0baf2957:PLAN.md`, `git show 420ad0e2:PLAN.md`, `git show 6e2f8b93:PLAN.md` and `git show ec326a0c:PLAN.md`): Projects as a filter, with four tabs (questions 131–134); a project's page showing what's next (0.149.0); renaming a project without its folder (0.151.0–0.153.0); Space Command for Claude Code, plugin 0.3.0 from its zip on the site (T190 passed 2026-11-05); answers sent straight to a session (0.152.0); the `CLAUDE.md` snippet for reveal links (`docs/help/tips.md`); links that underline on hover (0.153.5, T189); Copy for Claude on file and image tiles (0.159.0); no second click on a tab; a click on a post opening its detail (0.162.0); the focus folding into the header, and its flash on entering; the Sites settings covering every kind of site, each with its own page (0.163.2–0.163.3, T227, T228); ▶ on every site's group and project card (0.163.4, T229); Preview's running server as one control (0.164.0, T232; `docs/design/posts.md`); Settings in System Settings' style, with watched folders on pages of their own (0.165.0–0.165.1, T233, T234); and Settings said in fewer words: folder names, Ignored paths, no counts, a line under every group, status as a dot and a word, and no "This folder" row (0.166.0–0.166.8, T238, T239; `docs/design/settings.md` › A folder's page, reworded, and › Settings said in fewer words); Preview as start and stop, Site info and When Preview starts (0.167.0–0.168.1, T232, T241, T242; `docs/design/posts.md` › Preview as start and stop, › Site info, line by line); and Settings in the panel's colours (0.168.2–0.168.5, T243; `docs/design/settings.md` › Window colours).

- [x] Project info and Site info open by default on every card (`docs/design/projects.md` › Project info and Site info open by default) (0.170.1, T249)
- [x] A project's focus is its project page, with the focus's box, Remove Focus and every task by phase (`docs/design/focus.md` › A project's focus is its project page) (0.170.3, T251)
- [x] A click on a project's name opens its project page on Today (`docs/design/tasks.md` › One place for a project) (0.170.4, T253)
- [x] Tasks with a project picked leads with the page's line and count (`docs/design/tasks.md` › One place for a project) (0.170.4, T254)
- [x] The focus card stays on top everywhere, never folded into the header (`docs/design/focus.md` › The focus card stays on top in a project's view, › The focus card never folds) (0.170.5, T256)
- [x] The copy log: Debug builds log every copy, its app, types and text, to find what the password filter misses (`docs/design/clipboard.md` › The copy log) (0.170.6)
- [x] Snooze dates: `#snooze/<date>`, S for a default length, a Snoozed choice on Tasks and Today, and Unsnoozed today in Today › New (`docs/design/tasks.md` › Snooze dates, rounds 1 and 2; `mocks/snooze-dates.html`) (0.171.0, T259–T262)
- [x] A snoozed row's moon in the checkbox's place (`docs/design/tasks.md` › The moon takes the box's place) (0.171.4, T264)
- [ ] Snooze dates in Space Command for Obsidian and for VS Code, through the shared tag rules (`docs/design/tasks.md` › Snooze dates, round 1)
- [x] Copies squash after 5 minutes by default; question copies tied to a project, and image or file copies filed under one, stay (`docs/design/clipboard.md` › Copies squash sooner) (0.171.1, T263)

## Future

Ideas not yet in a phase. New ones land here, and move into a phase once the user picks them up.


## 2.0 candidates

Features to consider for 2.0, not committed and not before 1.0 (the user, 2026-11-03). New ones land here with a pointer to their notes.

- [ ] System Reminders as a special project, read in with completion only (`docs/design/tasks.md` › System Reminders)
- [ ] The current focus in VS Code's status bar: the app writes the file since 0.152.2, the extension's side is unbuilt (moved from Phase 25, the user, 2026-11-05; `docs/design/claude.md` › The focus file)
- [ ] Send to a running Claude Code session through a channel (moved from Phase 24, the user, 2026-11-07; `docs/design/claude.md` › Channels)
- [ ] Sleeper agents: Send to Agent queues a task for a session that isn't running, delivered when it next starts (the user, 2026-12-07; `docs/design/mcp/brief.md` › Decided › Send to agent)
