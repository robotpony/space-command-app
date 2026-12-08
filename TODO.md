- [x] Add a LICENSE #todone @bruce #p0
- [x] Set up Google Search Console and Bing Webmaster Tools for space-command.ca: verify the domain with a DNS TXT record, then submit the sitemap (PLAN Phase 23) #todone 


## Release items

Brought up to date with `PLAN.md` on 2026-11-19. Detail lives there; each line names the phase.

### Blocking the beta, version 1 free with no limits (Phase 19, in order) #todo

1. Release blockers (the coder): licensing off (0.172.0, done), Updates in Settings › General (0.172.1, done), betas ask before update checks, and the build warnings fixed.
2. Developer ID Application certificate for team 7J49PFSP65, its .p12 backed up, and the space-command notarytool profile checked. Nothing else can ship without it.
3. A dry run of tools/release.sh, then a smoke test of that build: welcome, every project followed with no key, Sparkle's first-run question and an update check.
4. A narrow security check of the feed and the download page.
5. Go live: the release on /download/, the site deployed.
6. Ship it: tools/release.sh from pushed HEAD.

Phase 20 is done (0.171.7, 2026-12-08); accessibility moved after the beta. Keys, the beta programme, Discord and selling moved to version 2.

### Beside the beta, before 1.0 #todo

1. Triage the open hand tests (113 open): retire what's superseded, merge near-duplicates. The coder proposes and you decide each one.
2. Run the rest, area by area, Posts and Preview first. Decide whether the beta waits for every test or starts once Posts, Preview, Focus and Today pass.
3. Accessibility, after the beta (Phase 21): the offscreen checks first (text sizes, light mode contrast, the menu bar mark), then VoiceOver and keyboard-only use with you.

## Between the beta and 1.0 #todo

- Phase 18: the long playtest, and BUGS.md's Open list empty, with T230 and T241 passed.
- Phase 21: accessibility, code and security review, every inference visible and overridable, and release readiness.
- Phase 22: selling, moved to version 2 with the keys (2026-12-08).
- Phase 23: the full site, the teaser for four tabs, the download link, and /changelog/ by release. Lighter screenshots are for later.

Done since the last version of this list: Keychain access and keygen (7e2e3902), the name check (the name is okay), the tester note (3b22c071), the /beta/ page written (9772b249), the demo limit (0.169.0), the usage log removed (0.169.2), search timed at scale, the Settings cut, T155, the Claude Code plugin, the help pass to 0.150.0, the Hugo site and Search Console. Slack became Discord, then Discord moved to version 2.
