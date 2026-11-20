- [x] Add a LICENSE #todone @bruce #p0
- [x] Set up Google Search Console and Bing Webmaster Tools for space-command.ca: verify the domain with a DNS TXT record, then submit the sitemap (PLAN Phase 23) #todone 


## Release items

Brought up to date with `PLAN.md` on 2026-11-19. Detail lives there; each line names the phase.

### Blocking the beta (Phase 19, in order) #todo

1. Developer ID Application certificate for team 7J49PFSP65, its .p12 backed up (from 2026-11-20). Release builds, /debug-release and tools/release.sh all wait on it.
2. Beta signups: decide where sc-licence signups reads the signer's admin token (the login Keychain is recommended, and signer/deploy.sh already puts it there), then merge the licence-signups branch and reopen signups.
3. Proposal question 41: whether each beta signup is still reviewed by hand (recommended: yes).
4. LICENSE's beta changes, drafted by the licence agent for your approval (proposal §16), and when the lawyer sees them.
5. Discord server for testers, with its invite.
6. Go live: the download URL and Discord invite on /beta/, the host's settings, /beta/ and the signer deployed together, and a link from the teaser.
7. Ship it: tools/release.sh from pushed HEAD, keys issued with sc-licence issue --edition beta, and the tester note sent.

### Before the beta #todo

1. Triage the open hand tests (113 open): retire what's superseded, merge near-duplicates. The coder proposes and you decide each one.
2. Run the rest, area by area, Posts and Preview first. Decide whether the beta waits for every test or starts once Posts, Preview, Focus and Today pass.
3. Accessibility (Phase 20): the offscreen checks first (text sizes, light mode contrast, the menu bar mark), then VoiceOver and keyboard-only use with you.
4. Motion review in the running app with you (T70), last.
5. Debug lag compared with /debug-release, once the certificate is in (Phase 20).

## Between the beta and 1.0 #todo

- Phase 18: the long playtest, and BUGS.md's Open list empty, with T230 and T241 passed.
- Phase 21: code and security review, every inference visible and overridable, and release readiness.
- Phase 22: selling with Paddle, or going open source instead (undecided); pricing details, the buy page, per-email team keys, and a lawyer's review of LICENSE.
- Phase 23: the full site, the teaser for four tabs, the download link, a README for users, and /changelog/ by release. Lighter screenshots are for later.

Done since the last version of this list: Keychain access and keygen (7e2e3902), the name check (the name is okay), the tester note (3b22c071), the /beta/ page written (9772b249), the demo limit (0.169.0), the usage log removed (0.169.2), search timed at scale, the Settings cut, T155, the Claude Code plugin, the help pass to 0.150.0, the Hugo site and Search Console. Slack became Discord.
