# keys.space-command.ca

The signer's PHP, on its own DreamHost vhost (proposal: `docs/design/licensing/proposal.md` › Beta signups, and section 11). Offline since 2026-12-08 until version 2 (the user): version 1 is free with no keys, so the routing to the vhost is off, and the host's files (the code, the SQLite file and `secrets.php`) are left in place. Until then it took beta signups, paused since 2026-10-28; selling's webhook, key page and Find My Key join it in version 2 (Phase 22 · Paid launch (version 2)). Everything below describes it as it stood, for version 2.

- `public/`: the web root, `index.php` and `.htaccess` only.
- `lib/`: the code, deployed outside the web root to `~/keys-signer/lib`.
- `~/keys-signer/data/signer.sqlite` and `~/keys-signer/secrets.php` exist only on the host.

Deploy with `signer/deploy.sh` (committed files only; `dry-run` shows what would change). It makes the secrets on the first run. `signer/deploy.sh token` copies the admin token into the login Keychain (`ca.space-command.signer`); it's the only step that touches the Keychain, so it's run only with Bruce's go-ahead.

For version 2: the key email reads two optional entries in the host's `secrets.php`, edited there by hand: `beta_download_url` (the beta page, which now redirects to /download/) and `discord_url` (the testers' invite). Each line is left out of the email while its entry is empty or missing. A `secrets.php` made before 2026-11-18 has no `discord_url`; add it.

`signer/deploy.sh pause` closes beta signups (a flag file, `~/keys-signer/paused`): `POST /beta/signup` answers 503 with `Retry-After: 86400` and "Beta signups are paused. They open again soon.", storing nothing and sending no notice. `signer/deploy.sh open` removes the flag. The admin calls work either way.

## Beta signups

`POST /beta/signup` takes the form on space-command.ca/beta/ (on /pricing/ until 2026-11-18; name, email, `keeps[]`, `projects`, `editors[]`, `use`, the `website` trap and `t`, the page's open time in ms) and redirects to `/beta/?beta=thanks|check|error#beta`, so the page needs `id="beta"` on the form's section.

- The trap filled, or the form sent back within 3 s: thanks, nothing stored.
- `t` missing, a name or email missing, or an email that doesn't parse: check.
- More than 3 signups an hour from one IP (counted by a keyed hash, dropped after a day): error.
- A repeat or declined address: thanks, nothing stored.
- A stored signup emails support@space-command.ca "New beta signup (N waiting)": a count only, never a name, address or answer, since that mailbox is another company's service (the user, 2026-10-28). If the mail server refuses, the signup is kept and the failure logged.

## Admin

Each call sends the Keychain's token as `X-Signer-Token`. `sc-licence` will wrap these; until then:

```sh
TOKEN=$(security find-generic-password -s ca.space-command.signer -a admin -w)
curl -s -H "X-Signer-Token: $TOKEN" https://keys.space-command.ca/admin/signups
curl -s -H "X-Signer-Token: $TOKEN" -X POST --data-urlencode "key=SPACECOMMAND-1-…" https://keys.space-command.ca/admin/signups/<id>/send
curl -s -H "X-Signer-Token: $TOKEN" -X POST https://keys.space-command.ca/admin/signups/<id>/decline
curl -s -H "X-Signer-Token: $TOKEN" -X POST https://keys.space-command.ca/admin/signups/<id>/done
```

- `send` emails the key with PHP's `mail()` from support@space-command.ca, then deletes the signup. If the mail server refuses, the signup is kept.
- `decline` deletes the signup at once and keeps only a keyed hash of its address, so it's turned away later.
- `done` deletes a signup whose key went out another way.
