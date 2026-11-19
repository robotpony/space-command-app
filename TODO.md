- [x] Add a LICENSE #todone @bruce #p0
- [x] Set up Google Search Console and Bing Webmaster Tools for space-command.ca: verify the domain with a DNS TXT record, then submit the sitemap (PLAN Phase 23) #todone 


## Release items

### Blocking the beta (Phase 19, in order) #todo

1. Settle Keychain access: this needs your decision with the licence agent. After that you run sc-licence keygen once, back the key up with export, and the public key gets committed. LicenceKeys.published is empty until then, so tools/release.sh refuses to run.
2. Beta signups: merge sc-licence signups from the licence-signups branch and reopen signups, which have been paused since 2026-10-28. Both wait on the Keychain answer.
3. Download location and tester note: the content session writes these. The key email's download link is still unset, so testers currently have nowhere to get the app.
4. Slack channel: name it (#space-command-beta is the proposal).
5. Ship it: run tools/release.sh from pushed HEAD, issue keys with sc-licence issue --edition beta, and send the note.

### Planned before the beta (your 2026-10-30 order) #todo
1. Local testing, this week: run the hand tests in TESTING.md, newest first, then the catch-up list. This is the current work.
2. Phase 25 small features, alongside testing: project rename is first, and only the Claude Code plugin has been started. The plugin's help page and install command wait on your answers to questions 128–130.
3. Then one pass of three things: motion review (T70), accessibility (Phase 20) and the licence tasks above.

The help pass to 0.148.0 is also open with the content session (docs/help-pass-0.148.0.md).

## Between the beta and 1.0 #todo
- Phase 18: the long playtest, and an empty BUGS.md Open list. Its one open bug is the VS Code update beachball (T155, #p4), deferred until an update can be simulated, so it still has to be fixed or moved for this phase to close.
- Phase 20: rationalize Settings using the usage counts, remove the usage log, and time search on 4,000 and 100,000 items.
- Phase 21: code and security review, the check that every inference is visible and overridable, the USPTO and CIPO name check, and release readiness.
- Phase 22: the demo limit in the app (only the library's DemoLimit exists), merchant research, pricing details, the buy page, per-email team keys, and a BC lawyer's review of LICENSE.
- Phase 23: the Hugo conversion of space-command.ca, the full site, the download link, a README for users, and search console setup.

My recommendation: settle the Keychain question now, even though your order puts the licence tasks last. It's a short conversation, and it blocks the release script, signups and the key steps of the beta. Nothing else on the list needs your decision as much, apart from questions 128–130.



