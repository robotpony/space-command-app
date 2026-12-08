# Licensing plan

The build order for licensing, Phases 19 (Beta) and 22 (Paid launch), in detail. `PLAN.md` stays the work queue: its items there point here, and each step below is ticked there as it lands. The design is in [`proposal.md`](proposal.md).

**Paused for version 2 (the user, 2026-12-08).** Version 1 is free with no limits, so the unticked steps below wait for version 2, planned with the MCP server, and the ticked ones stay built. In version 1 the app's licensing is switched off but kept (the coder); the library, `sc-licence` and the vectors stay as they are; the signer goes offline, its code kept in `signer/`; `find-my-key.html` and `pricing.html` come down from the site. When version 2 is planned, step 1 starts again: the open questions, the merchant, the price, and whether the demo's limit is still one project.

Each step is small enough to build, test and review on its own. Steps 1–4 need no merchant and no server, so they can go first, before a merchant is chosen.

## 1. Decide

- [ ] Answers to the open questions in [`proposal.md`](proposal.md), recorded in `PLAN.md` and `docs/architecture.md` by the commander
- [ ] Check each merchant's fees and seller terms on its own pages: Paddle, Lemon Squeezy, FastSpring. Does each accept a Canadian sole proprietor selling a Mac app?

## 2. `SpaceCommandLicence`, the library

Built 2026-10-21: `Sources/SpaceCommandLicence/`, 22 tests in `Tests/SpaceCommandLicenceTests/`. Beyond the proposal's sketch: `LicenceIssuer` throws on a field over 255 bytes or bad seats; `Licence` carries its `keyID`; `LicenceKeys` holds the published public keys and the revoked list (empty until `sc-licence keygen`); a key ID newer than any this build ships reads as `newerFormat`, one that's been removed as `revoked`.

- [x] New target in `Package.swift`, depending on Foundation and CryptoKit only, with its test target
- [x] The key format: encode and decode the fields, the key ID, the `SPACECOMMAND-1-` text, the signed prefix
- [x] `LicenceReader.read`: finds a key in a bare key, a `spacecommand://licence` link or a whole email, ignoring spaces and line breaks
- [x] Every `LicenceProblem`: no key, another product, changed, a newer format, revoked
- [x] `LicenceIssuer`, for `sc-licence` and the tests
- [x] `DemoLimit.followed`: picks first, then most active, up to `DemoLimit.projects` (one since 2026-10-28, five before); stable when activity changes; never more
- [x] Tests: valid keys of each edition, a tampered byte in each field and in the signature, a key for another product, a format-2 key, a revoked order, a name with accents and emoji, an email with line breaks inside the key, and the demo limit's picks

## 3. `sc-licence`, the tool

Built 2026-10-21, except the `CLAUDE.md` line (sent to the commander). Beyond the proposal: `sc-licence export` prints a key pair's private key for backup and the signer; `issue` makes an order ID (`beta-20261021-3fa2`) unless `--order` gives one, and `--id` picks the key pair; `check` also trusts any key pair in the Keychain, so keys can be checked before the public key ships. The private key is a generic password in the login Keychain, service `ca.space-command.licence`, account `key-1`. The vectors (`Tests/SpaceCommandLicenceTests/vectors.json`, 15 cases) carry each valid key's signed bytes in hex, for the PHP signer to match.

- [x] Executable target beside `sc-snapshot`
- [x] `sc-licence keygen`: makes a key pair, prints the public key as Swift, and saves the private key in the login Keychain
- [x] `sc-licence issue --edition comp|beta|personal|team --name … --email … [--seats n]`: prints a key and its link, signed with the Keychain's private key
- [ ] `sc-licence`'s ledger (the user, 2026-10-28): every `issue` writes a row (order ID, edition, seats, name, email, key ID, date) to SQLite in Application Support, never git; `sc-licence list [--email …] [--edition …]` reads it back
- [x] `sc-licence check <key>`: prints the fields, or the problem
- [x] `sc-licence vectors`: writes `Tests/SpaceCommandLicenceTests/vectors.json`, signed with a test key pair committed for tests only (never the real one)
- [x] Document it in `CLAUDE.md` beside `sc-snapshot`

## 4. The app

- [x] Link `SpaceCommandLicence` to the `SpaceCommand` target only; check that `SpaceCommandStore` still builds without it
- [x] `LicenceStore`: reads `licence.txt` at launch, adds and removes a licence, observable so views change at once
- [x] The revoked list: a file in the repo, compiled into each release
- [x] Settings › Licence: Demo, Licensed and Beta states, as in `docs/design/mocks/licence.html`
- [x] `spacecommand://licence?key=…` opens Settings › Licence with the key filled and a confirmation
- [x] The demo limit: one followed project (the user, 2026-10-28) in Today, Tasks, Ideas, Posts and the scope menu; the board's "more projects" line; Follow Instead; the unfollowed-project view. Needed for the free beta, since a keyless beta build is the demo (the user, 2026-11-18) (0.169.0, 200b9d6e)
- [x] About's licence line
- [x] Debug flags: `--licence <key>` and `--settings licence`, so `--snapshot` can draw each state
- [x] Debug flag: `--demo` (0.169.0, 200b9d6e)
- [ ] Help: a Licence page in `docs/help/` (through the content session)
- [x] Hand tests in `TESTING.md` (T51–)
- [ ] A case in `tools/test-folder.sh` with more than one project

## 5. Selling

- [ ] Merchant account, products for Personal and Team, and the webhook
- [ ] The signer, in PHP on the `keys.space-command.ca` vhost: the webhook, the thank-you page's key, the key email, and Find My Key, with test vectors from step 3
- [ ] `space-command.ca/buy/` with the merchant's checkout, its thank-you page, and Find My Key, staged by `tools/deploy.sh`
- [ ] The privacy page names the merchant and the email service; About's links match
- [ ] Team keys per person (proposal §9a, the user, 2026-10-28): the buy page's Team list (team name, up to 10 addresses, the buyer's first and removable) passed as Paddle.js `customData`, confirmed in the sandbox to return on the webhook
- [ ] The signer signs one team key per address (shared order ID, seats the team's size), refuses more than the seats, and emails each person their own key, naming who added them; the thank-you page shows the buyer's key and how many were sent
- [ ] The buyer's Find My Key resends each member's key, each to its own address
- [ ] `order:email` entries on the revoked list stop one person's key: `LicenceReader`, its tests, and a team-member vector from `sc-licence vectors`
- [ ] The team's record (proposal §9a): SQLite outside the web root on the signer's vhost, mirrored to the Paddle customer's custom data (confirm in the sandbox)
- [ ] The Add People page (self-serve, the user, 2026-10-28): seats used, re-send for an address already on the order, a new key for a new one; addresses kept only as keyed fingerprints (question 26); lost keys for later-added members and re-keying (questions 27, 28) to be mocked up when the work starts
- [ ] A refund marks the team's record refunded and keeps it
- [ ] Caps on swaps and re-sends (proposal §9a, the user, 2026-10-28): swaps up to the team's seats per rolling 12 months (Bruce can go over), each key re-sent at most 3 a day and 10 in a rolling 30 days, the paused-sending email, Add People's line, and a small record for a single licence at its first re-send; the counts stay on the host, not mirrored at Paddle
- [ ] The privacy page's team line (fingerprints, refunded records kept, removal on request, after which a key can't be re-sent) and its line on the `sc-licence` ledger of beta and comp keys; the licence mock's Team flow
- [ ] A real purchase end to end, then a refund, then the order on the next release's revoked list

## 6. Beta builds

Moved ahead of step 5 (2026-10-21). Since the free beta (the user, 2026-11-18; proposal §13), the first beta needs steps 2 and 3, all of step 4's demo limit, and this step; only selling (step 5) follows.

The order: settle Keychain access, then `keygen`, then the app changes and `signups` on main, then reopen the form and put the beta page up.

- [x] Beta signups on keys.space-command.ca (the user, 2026-10-28; proposal §12a): the form endpoint, SQLite outside the web root, the trap, the time check and the IP rate limit, and admin calls to list, send, decline and mark done; `signer/deploy.sh`
- [ ] `sc-licence signups` (list, `send <id>` issuing a beta key from the signup and writing the ledger, `decline <id>`, `done <id>`), with the Keychain's admin token
- [ ] Discuss Keychain access with Bruce before going on (the user, 2026-10-28: "reading from a key chain needs consideration"). The built tool is parked on the `licence-signups` branch (ecbf5658), not on main. To settle:
  - Whether `sc-licence signups` may read the signer's admin token (`ca.space-command.signer`) through `security` on each run, or should keep it some other way (asked each time, a file, or no token on the Mac).
  - ~~Whether `sc-licence keygen` makes the signing key pair now, who runs it, and how it's backed up.~~ Done 2026-11-18 (the user): the licence agent ran `keygen`, key pair 1's private key is in the login Keychain (`ca.space-command.licence` / `key-1`), its public key in `LicenceKeys.published` (7e2e3902), and Bruce backed it up with `export` the same day.
  - Recommended to Bruce (2026-11-18): the admin token stays in the login Keychain for terminal use; automatic sending on the host, if wanted later, signs with its own key pair 2, so a host leak retires only the keys it signed. Awaiting his answer.
  - Until then: signups stay paused (`signer/deploy.sh pause`), and only `signer/deploy.sh token` touches the Keychain, with Bruce's go-ahead.
- [x] The build date in `Info.plist`, the 30-day count, the day-27 banner, read-only after day 30
- [x] A beta build needs a beta key; without one it's read-only, with a banner asking for one (reversed 2026-11-18, below)
- [x] Beta builds run 90 days (`BuildInfo.betaDays`), warning 7 days before (question 40; an alpha keeps 3) (the coder) (0.169.0, 200b9d6e)
- [x] A keyless beta build is the demo, writable, following one project; `.needsBetaKey` and its banner go; the demo's Buy… reads Get a Beta Key… and opens the signup form (the coder; proposal §13) (0.169.0, 200b9d6e)
- [x] A beta key ends at `issued + 365 days` or at 2.0, whichever comes first (questions 37, 38), then the build goes back to the demo; Settings › Licence shows the key's end and the build's (the coder; proposal §13, §14) (0.169.0, 200b9d6e)
- [x] Any valid key follows every project in a beta build (question 39) (the coder) (0.169.0, 200b9d6e)
- [x] Tests: the demo in a keyless beta, a beta key's last day and the day after, a comp key in a beta; hand tests for the same (0.169.0, 200b9d6e)
- [x] `tools/release.sh` (the coder): a clean Release build, notarized and stapled, zipped, and signed into the appcast with the app build's Sparkle tools (`.build/xcode/SourcePackages/artifacts/sparkle/Sparkle/bin/`)
- [ ] Sparkle's `beta` channel in `https://space-command.ca/appcast.xml`: the app and `tools/release.sh` use the address, and the file appears with the first release
- [ ] `sc-licence signups` merged to main from `licence-signups`, then signups reopened (`signer/deploy.sh open`), only once `keygen` has run (proposal §12a)
- [ ] The key email's tester note: how to install, Discord's invite, support@space-command.ca for bugs, the key's end and the build's 90 days; `beta_download_url` set to the beta page
- [ ] The beta page with the open download and the signup form (the content session); /pricing/ says it's a free beta
- [ ] The privacy page (the form's new place, Discord named) and `LICENSE` (a beta key's end, "except a beta key" beside 1.x, a beta clause) (proposal §16)
- [ ] Set up the Discord server for testers (Bruce)

## 7. Review (Phase 21)

- [ ] Security review of the key check, the signer, the buy page and Find My Key
- [ ] The private key isn't in git, in a build, or in a log
