# Licensing proposal

How Space Command is sold, how a licence key is made and checked, what the demo does, and how it all looks in the app and on space-command.ca. This is Phases 19 (Beta) and 22 (Paid launch) in `PLAN.md` (Phase 18 until 2026-10-27); since 2026-12-08 all of it is for version 2 (Phase 22 · Paid launch (version 2)).

- **Status:** proposed 2026-10-19, since partly decided and partly built; `plan.md` says what's built. Nothing here is decided unless it says so. The open choices are the numbered questions at the end, and some have been overtaken without being struck: `pricing.html` set USD and teams of up to 10 (taken down 2026-12-08), and `LICENSE` named Paddle until a12cc09f (2026-12-08), though no decision on Paddle is recorded.
- **Decided 2026-10-20 (the user):** the signer is a PHP script on its own vhost on the existing host, not a serverless function, since the host's vhost tool is easier to reach (section 11).
- **Decided 2026-10-21 (the user):** a keyed beta ships before any merchant is set up. Phase 18 restarts at `plan.md` step 2; beta keys are issued by hand with `sc-licence`, and selling (step 5) waits. (Partly superseded 2026-11-18, below: the read-only keyless beta, the unlisted page and Slack.)
- **Decided 2026-11-18 (the user): a free beta, to gauge interest.** The first public build is a free beta, and selling (`plan.md` step 5, Phase 22) waits until after it. Anyone can download it from the beta page. Without a key, a beta build runs as the demo, following one project (replacing question 10's read-only build). A beta key is free by request through the signup form: the tester gives an email address and gets the key, plus how to report bugs. A beta key lasts a year from its issue date, or until 2.0 ships, whichever comes first (questions 37 and 38, decided the same day). Each beta build runs 90 days, not 30. Testers talk on Discord and by email at support@space-command.ca. Sections 12, 12a, 13 and 16 say what changes.
- **Decided 2026-12-08 (the user): version 1 is free, with no limits; everything here moves to version 2.** Version 1 has no key, demo limit, signup or build expiry, and selling, beta keys and the beta programme wait for version 2, planned with the MCP server (`docs/architecture.md` › Platform). The licence code stays in the app, switched off in version 1 builds, so version 2 can turn it back on: no Demo, no Settings › Licence, no key field and no beta or alpha countdown in version 1. `SpaceCommandLicence` and `sc-licence` stay as they are. The signer at keys.space-command.ca goes offline until version 2 (the user, the same day), its code kept in `signer/`; `find-my-key.html` and `pricing.html` come down from the site. The day's earlier call, a keyless beta following 5 projects, was replaced the same afternoon and never built. Read every section below as the version 2 design, to revisit when version 2 is planned; the free beta of 2026-11-18 below no longer describes what ships.
- **Mock:** [`../mocks/licence.html`](../mocks/licence.html). Open it with `tools/preview-mocks.sh licence.html`.
- **Build order:** [`plan.md`](plan.md).

## 1. Summary

Space Command is sold for a one-time price on space-command.ca, through a merchant of record that handles sales tax worldwide. A small signing script on space-command.ca's host turns each order into a licence key, and shows it on the thank-you page and in an email. The key is a signed block of text that the app checks offline, with a public key it ships with. You add it by clicking the link in the email or pasting the key into Settings › Licence, and the app unlocks at once with no relaunch.

Without a key, the demo is the full app for one project of your choosing, and lists the rest by name. Nothing is hidden, locked or lost, and the app never nags. The App Store build, if it happens, has none of this.

## 2. Goals

1. Buying and adding a licence works the way people expect from other indie Mac apps.
2. The app never needs the network to know it's licensed. "Nothing leaves this Mac" stays true.
3. The demo is useful on its own, and shows plainly what a licence adds.
4. Selling stays cheap and small to run for one person in Canada: no tax filing abroad, no new server or service to look after (one PHP script on the existing host), and no store of its own beyond one small SQLite file on that host (beta signups and a record per team order, sections 9a and 12a; restated 2026-11-18, the user). Any key can still be signed again from the merchant's records.
5. The App Store stays possible: the store build drops licensing without other changes.

## 3. Not goals

- **Copy protection.** Anyone can patch out an offline check. Keys are for honest people, and we don't spend effort or goodwill fighting the rest.
- **Subscriptions, accounts or sign-in.**
- **Counting Macs.** A key works on any Mac its person uses, and the app counts nothing. A team's seats are limited when keys are issued, never checked by the app (section 9a).
- **A trial that runs out.** The demo is limited in scope, never in time.

## 4. Already decided

From `PLAN.md` Phase 18 (now 19 and 22), `docs/architecture.md` (principle 6, Distribution), and the commander:

- **One-time payment:** $10 for one person and $50 for a team (2026-10-16).
- **A kind demo:** limited in scope, not time. It stays useful. Reaching the limit never hides, locks or loses anything, including what's already shown. It says plainly what a licence adds, and it doesn't nag.
- **Offline first:** if there's ever an online check, its failure or no network falls back to the offline check, never to the demo.
- **Instant unlock:** a licence takes effect at once, with no relaunch.
- **Sandbox-compatible:** the store build uses no keys, so its key path is absent.
- **Settings › Licence:** paste a key, see who it's licensed to, Buy…, and Find My Key.
- **The buy page:** checkout, the key on the thank-you page and by email, and Find My Key for a lost key.
- **Tests:** valid, tampered and wrong-product keys, a key from a later version, and the demo limit.
- **Beta builds:** each lasts 90 days (30 until 2026-11-18), then asks for a newer one. An expired beta goes read-only, still showing everything, with a banner offering the update. The warning starts 3 days before the end. A beta build follows every project only with a beta key (2026-10-17); without one it's the demo (2026-11-18, section 13).
- **Alpha builds** (the user, 2026-10-22): until licensing is on, a build with no key is an alpha. It lasts 14 days, then asks for a newer one (Bruce's own `/debug` builds included, since each rebuild starts the count again), ending as a beta does: the warning starts 3 days before, then it goes read-only with a banner. Settings › Licence reads "Alpha", with the note "An early build, for testing. It runs until <date>, then asks for an update.", and a What's New… button that opens https://space-command.ca/changelog/ (the user, 2026-10-22). Once licensing is on, the same state reads "Demo", with the note "Follows one project. A licence follows all of them." and Buy…. The user's call: "Demo", not "Demo mode", since "mode" is a programmer word.
- **Security review:** the key check and the buy page go through Phase 21's review.

## 5. How it works, end to end

```
  space-command.ca/buy/  ->  merchant checkout  ->  "order completed" webhook
                                                              |
                                                           signer
                                                    (private key, small SQLite)
                                                              |
                       thank-you page  <------ key ------>  email
                              |                               |
             Open in Space Command                   the link, or the key text
                              |                               |
                  spacecommand://licence?key=...  or  paste in Settings › Licence
                                              |
                       the app checks it offline with its public key
```

1. **The merchant of record** sells the app, takes payment, collects and pays sales tax and VAT, and handles refunds. It's the seller on the buyer's receipt.
2. **The signer** is a small PHP script on its own vhost on the existing host. It holds the private key, answers the merchant's webhook, and signs one key per order.
3. **`SpaceCommandLicence`** is a new pure library in the Swift package that reads and checks keys. The app links it; the store build doesn't.
4. **`sc-licence`** is a command-line tool, beside `sc-snapshot`, that makes the key pair and issues comp, beta and test keys.
5. **The app** has Settings › Licence, the demo's limit where you reach it, About's licence line, and the `spacecommand://licence` link.

## 6. What people do

**Buy.** On space-command.ca/buy/, pick Personal or Team and click Buy. The merchant's checkout opens over the page, asking for an email, a name and payment. The thank-you page shows the key with Copy Key and Open in Space Command. The same key arrives by email a moment later.

**Add the key.** Click Open in Space Command on the thank-you page, or the link in the email. Settings › Licence opens with the key filled in and asks "Add the licence for Bruce Alderson?", with Cancel and Add Licence. Or copy the key, or the whole email, and paste it into the field in Settings › Licence. Either way, the other projects join Today and the board straight away.

**A new Mac.** Paste the same key, or click the email's link again. A personal key covers all of one person's Macs.

**A lost key.** Find My Key, on the buy page and in Settings › Licence, asks for the email you bought with. It sends every key for that address there. The page gives the same answer whether or not the address bought.

**A team.** Each person gets a key of their own, issued to their email, up to the team's seats (the user, 2026-10-28; section 9a). The buyer types the team's addresses on the buy page before checkout, and each person gets their key by email. Nothing in the app counts them.

**A refund.** The merchant refunds the order. Its order ID joins the revoked list in the next release, and the key stops working after that update, never sooner. The app goes back to the demo, and nothing is deleted.

**A beta tester.** Downloads the beta from the beta page and uses it as the demo, on one project. To follow every project, they ask for a free beta key on the signup form with their email address. Bruce sends the key (`sc-licence signups send`), with how to report bugs, by email or on Discord. See sections 12a and 13.

## 7. The merchant

**Recommendation: Paddle.** It's a merchant of record, so a Canadian sole seller never registers for GST/HST, US sales tax or EU VAT. Its checkout opens as an overlay on our own page, so the buy page stays ours.

| | Paddle | Lemon Squeezy | FastSpring | Stripe + Stripe Tax |
|---|---|---|---|---|
| Merchant of record | Yes | Yes | Yes | No: we register and file |
| Fee (to verify) | 5% + 50¢ | 5% + 50¢, more on some international cards | about 5.9% + 95¢ | about 2.9% + 30¢, plus 0.5% for tax |
| Licence keys | None built in; a webhook | Built in (random, checked online) | Built in (key generators) | None |
| Fee on a $10 sale | about $1.00 | about $1.00 or more | about $1.54 | about $0.64, plus filing |
| Fee on a $50 sale | about $3.00 | about $3.00 or more | about $3.90 | about $2.00, plus filing |
| Risk | Approval for new sellers | Bought by Stripe in 2024; its future is unclear | Older checkout, higher fee | Tax registration and filing are ours |

The fees come from comparison pages by vendors and their competitors, and each must be checked on the vendor's own pricing page before deciding. Built-in keys don't count for much here: the app checks its own signed keys offline, which no merchant's keys allow. Stripe's Managed Payments is also a merchant of record, but it's new, limited to Stripe's hosted checkout, and has no licensing, so it's left out.

At $10, about a tenth of each sale goes to fees. That's the cost of not handling tax ourselves, and it's the same at every merchant of record.

## 8. Pricing

- **Personal, $10:** one person, all their own Macs.
- **Team, $50:** up to 10 people (question 7).
- **Currency:** US dollars, the usual for Mac apps, with the merchant showing local prices at checkout (question 6).
- **Versions:** a key covers every 1.x release. The issue date is in the key, so 2.0 can decide later which keys it honours, for example those issued in its last year, without a new key format (question 8).
- **Education and student pricing:** not at launch (question 11).

## 9. The licence key

**Recommendation: a signed block of text, with a link form for one click.**

A key carries everything needed to check it, so the app needs no network and no lookup. Its fields, in order:

| Field | Bytes | Notes |
|---|---|---|
| Product | 2 | `SC`, so a key for another app is refused by name |
| Format | 1 | `1` now; a newer format asks you to update the app |
| Key ID | 1 | which signing key made it, so a replaced key pair can be told apart |
| Edition | 1 | personal, team, beta or comp |
| Seats | 2 | 1 for personal; the team's size |
| Issued | 4 | the day it was issued, in days since 1970 |
| Order | 1 + n | the merchant's order ID, for Find My Key and revocation |
| Name | 1 + n | UTF-8, as entered at checkout |
| Email | 1 + n | UTF-8 |
| Signature | 64 | Ed25519 over `space-command-licence-v1\0` and every field above |

Each `1 + n` field is a length byte followed by that many bytes, so names and emails can't be longer than 255 bytes. The prefix in the signed bytes means a signature made for anything else can't pass as a licence.

**The text.** The key is written as `SPACECOMMAND-1-` followed by those bytes in base64url, about 170 characters for a typical name and email. That's long, but nobody types it: it's clicked or pasted. The link is `spacecommand://licence?key=` followed by the same text, on the scheme the Obsidian plugin's reveal links already use.

**Reading is forgiving.** The field takes the bare key, the link, or a whole pasted email. It ignores spaces and line breaks, since mail clients wrap long lines, and it finds the key wherever it sits in the text.

**When a key doesn't check out,** one line under the field says why:

| Case | Message |
|---|---|
| No key found | "There's no Space Command key in that. It starts with SPACECOMMAND-1-." |
| Another product | "That's a key for another app." |
| Changed since it was made | "That key has changed since it was made, so it can't be checked. Copy it again from your email." |
| A newer format | "That key is for a newer Space Command. Update, then add it again." |
| Revoked | "That key was refunded or shared, so it no longer works. Find My Key sends your current one." |

**Why the name and email are inside.** It lets the app say who it's licensed to without asking, and a key passed around carries its owner's name, which is most of what stops honest people sharing one. The key stays on the Mac: the app sends it nowhere.

**Why not a short key.** A short code (`SC-4F7Q-…`) can't carry a signature, so it has to be checked against a server, which breaks goals 2 and 4. Typing a key in is rare now; the link covers the rest (question 5).

## 9a. Team keys, one per person

**Decided (the user, 2026-10-28):** a Team purchase issues a key of its own to each person's email, up to its seats, rather than one shared key. `LICENSE` §1 says so, and §2's no-sharing rule covers team keys too. Decided the same day (the user): the buyer types the addresses before checkout, their own address fills the first seat and can be removed, a swapped-out key is revoked at the next release, the key format stays, the buyer's Find My Key resends each member's key to that member's own address, and Team starts as one $50 purchase for up to 10 people (questions 13, 14, 16–19). Adding people later goes through a small record the signer keeps, below; its shape is questions 20–25.

**At the buy page.** Choosing Team opens a short list before checkout: the team's name, then one address per line, up to 10, with the buyer's own address first (removable, for someone buying for others). Any line can stay empty and be filled later. Buy passes the name and addresses to the checkout as Paddle.js `customData`, which comes back on the "transaction completed" webhook (to confirm in Paddle's sandbox).

**At the signer.** The webhook signs one key per address: edition `team`, seats the team's size, Name the team's name, Email that person's address, and the order ID shared by all. It refuses more addresses than seats. Each person gets one email with their own key and link, saying who added them ("Bruce Alderson added you to Warped Visions's Space Command licence"). The thank-you page shows the buyer's own key, if they took a seat, and "Keys sent to 4 people".

**Still no database.** The addresses live only in the order's `customData` at Paddle, so the signer can sign any team key again from the order, as now. (Superseded the same day: a small SQLite record per team order, below.)

**The key format doesn't change.** Format 1 already carries everything: Name holds the team's name and Email the person's, so Settings › Licence reads "Licensed to Warped Visions" with "Team of 10 · ann@example.com", as the mock already shows. Beta keys already issued are untouched.

**Changes after purchase: a small record per team** (the user, 2026-10-28, questions 13 and 15: track a little, so keys can be added later up to the limit). Weighed against keeping nothing:

| | Keep nothing | Count only | Count and addresses |
|---|---|---|---|
| Add people later | By hand, Bruce checks Paddle | Yes, up to the limit | Yes, up to the limit |
| Find My Key resends a later-added member's key | No: support only | No: a hash can't be emailed | Yes |
| Swap someone | By hand | By hand | Support, with the record showing who holds a seat |
| What the host holds | Nothing | Order ID, keys issued | Order ID, keys issued, each address issued |
| Privacy page | Unchanged | One line | A line naming team addresses as kept |

**Decided (the user, 2026-10-28): a record per team order, keyed by order ID, in SQLite on the host, mirrored at Paddle, and kept after a refund.** Keyed by the order ID, not a hash of the team's name: names change and collide, a hash of a short name can be guessed back, and the order ID is already in every key and at Paddle. Every key has an order ID, beta and comp keys included, so the one rule holds everywhere.

- **The working copy:** a SQLite file outside the web root on the signer's vhost, readable only by its user, beside the secrets.
- **The mirror:** the same record in the custom data of the order's customer at Paddle, updated through Paddle's API, so a lost host file can be rebuilt. To confirm in the sandbox that a completed order's customer can be updated this way.
- **A refund** marks the record refunded and keeps it, in case a key needs regenerating or checking (the user, 2026-10-28, question 25). It isn't deleted.

**What the record holds: the buyer re-submits, we don't store addresses** (the user's idea, 2026-10-28, question 21; fingerprints decided, question 26; questions 27 and 28 open, to be mocked up when the work starts). Per order: the order ID, edition, seats, a refunded mark, and for each key issued its date and a fingerprint of its address, an HMAC-SHA256 keyed by a secret beside the signing key. A fingerprint can't be turned back into an address, or guessed from a list of likely ones, without that secret. Whenever an address is needed, the buyer types it again.

- **Add People** (the user, 2026-10-28, question 23: self-serve, ideally). The buyer's key email, and their Find My Key email, carry an Add People link, signed by the signer for that order, so no account or sign-in. It opens a page reading "4 of 10 seats used", with lines for addresses. An address whose fingerprint is already on the order gets its key re-sent and uses no seat; a new one takes a seat and gets its key. A leaked link can at worst fill seats the buyer paid for.
- **Find My Key.** The buyer's address finds their orders at Paddle, as now, and re-sends the keys of the addresses typed at checkout, which Paddle keeps on the order. A member added later who lost their key gets it again when the buyer types their address on Add People. That narrows question 18's answer (the buyer's Find My Key re-sends every member's key) to the checkout addresses.
- **Swaps** stay with support (the user, 2026-10-28, question 24): the buyer names the address leaving, its fingerprint confirms it's on the order, it goes on the revoked list as `order:email`, and its seat goes to the new address.
- **If the key pair is ever replaced,** personal orders and checkout addresses are re-signed and emailed from Paddle's records, and the buyer gets an Add People link to re-send to anyone added later.
- **Count alone isn't quite enough.** With only a count, typing an existing member's address again would use a second seat, and support couldn't confirm who is on an order. The fingerprints fix both without storing an address.

**The privacy page** gains: "For a team licence, I keep the order number, how many keys it has, and a scrambled fingerprint of each address it was sent to, never the address itself, so the buyer can add people and re-send keys. Paddle keeps the addresses typed at checkout with the order. Records are kept after a refund, marked refunded. Ask, and I'll remove your address's fingerprint." Removing it means that key can't be re-sent; a new one comes through support (the user, 2026-10-28, question 29). The page also says hand-issued beta and comp keys are kept in Bruce's own ledger, with the name and email they were issued to (question 30). (How long a refunded record is kept is for the lawyer's review in Phase 22.)

**Hand-issued keys: `sc-licence`'s ledger** (the user, 2026-10-28: "handy for auditing"). Every `sc-licence issue` writes a row to a SQLite ledger on Bruce's Mac, in Application Support beside nothing else and never in git: order ID, edition, seats, name, email, key ID and date. `sc-licence list [--email …] [--edition …]` reads it back, for auditing and for revoking a beta or comp key by its order ID. Beta keys stay one tester per order, with `sc-licence`'s made-up `beta-<day>-<hex>` IDs; a group of testers under one shared `--order` would work the same way as a Paddle team, if it's ever wanted (the user, 2026-10-28: "one per order for now").

**Caps on swaps and re-sends** (the user, 2026-10-28: "an upper limit for swapping out people (something kind, but prevent weird misuse), same for reminders … tracked by key, not address"; decided the same day, questions 31–36, asked as 51–56). Both are counted per key or per order, so the record still holds no address.

- **Swaps:** at most the team's seats per rolling 12 months (10 for a team of 10). Normal turnover never comes near it; cycling one seat through a crowd does. Swaps go through support, so the cap is a line the signer's support tool shows Bruce ("9 of 10 swaps in the last 12 months"), and he can go over it for a good reason.
- **Re-sends:** each key is emailed at most 3 times a day and 10 times in a rolling 30 days, counting Find My Key and Add People together. A key here is the order for a single licence, or the order plus an address's fingerprint for a team member. A first send at purchase, or to a new team member, doesn't count.
- **Where the counts live:** in the order's record on the host, as send and swap times, pruned once they're out of their window. A single licence gets a small record too, made at its first re-send: order ID, refunded mark, send times. Counts stay on the host, not mirrored at Paddle (the user, 2026-10-28: "host only I think"): losing them only resets the limits.
- **Hand-issued keys** (beta, comp) aren't Paddle orders, so Find My Key never sends them, and they need no cap.

**What people see at a cap.** Never an error, and always a way to a person:

- **Find My Key** keeps its one answer for every address ("If that address has a licence, its keys are on their way"), so it never tells anyone whether an address bought. A key at its cap isn't sent; instead, once per window, its address gets one short email: "Your Space Command key has been sent a few times today, so I've paused sending it for now. If it isn't arriving, check your spam folder, or reply to this and I'll sort it out. — Bruce"
- **Add People** is behind the buyer's own link, so it can say so on the page, beside the address: "That key has been sent a few times today. If it isn't arriving, check the spam folder, or write to support@space-command.ca."
- **Swaps over the cap,** in Bruce's reply from support: "Your team has changed people ten times this year, which is as many as a licence covers. If the team has grown, a second Team licence adds ten more seats; if something unusual happened, tell me and I'll sort it out."

**Revocation.** A refund revokes the whole order, so every person's key, at the next release. One person's key revokes as `order:email`. The library's reader checks both forms: a small change to `LicenceReader` and its tests, plus a test vector for a team member.

**What changes where:** the buy page's Team flow and the mock (`../mocks/licence.html`), the signer's webhook and Find My Key, the key email's team wording, `LicenceReader`'s revoked check, `sc-licence vectors`, the privacy page's team line, and the help's licence topic.

## 10. Revocation, without a network

Each release ships a short list of revoked order IDs, for refunds and keys found shared (and, for a team, an order ID with one person's email, `order:email`, to stop just that person's key: section 9a), built into the app at release time from a file in the repo. A revoked key stops working at the next update, never sooner, and the app never asks a server.

This is why there's no online check (question 4). An online check could stop a refunded key sooner and count Macs, but it means the app talks to a server, which "Nothing leaves this Mac" rules out, and a $10 app doesn't lose enough to shared keys to justify it.

## 11. Signing

**Decided (the user, 2026-10-20): one small PHP script on its own vhost on the existing host, at `keys.space-command.ca`.** The site stays static files, rsynced by `tools/deploy.sh`; the signer's vhost is separate, so a deploy never touches it or its secrets. A serverless host (Cloudflare Workers, say) was the first recommendation; PHP won because the host's vhost tool is easier to reach, and it needs nothing outside PHP's standard extensions.

**What it needs from PHP:** ext-sodium (bundled since PHP 7.2) for Ed25519, `hash_hmac` and `hash_equals` for the merchant's webhook signature, read from `php://input` before any JSON decoding, and curl for the merchant's API and the email service. Check `php -m | grep sodium` on the host before building. The vhost must serve HTTPS, since the merchant won't post a webhook to plain HTTP.

What it does:

1. **Webhook:** takes the merchant's "order completed" call, checks the merchant's signature on it, and signs a key from the order's name, email, edition and seats. For a Team order, it signs one key per address the buyer gave (section 9a).
2. **Thank-you page:** the page asks the signer for the key by the order ID the checkout passes it, and shows it.
3. **Email:** sends the key through an email service (Postmark or Resend), since a merchant's receipt can't carry our key.
4. **Find My Key:** given an email address, it asks the merchant's API for that address's orders, re-signs each key, and emails them there. It never shows a key on the page.

There's no database: the merchant's records are the only store, and any order's key can be signed again from them. (Since 2026-10-28 the signer also keeps SQLite for beta signups, section 12a, and a record per team order, section 9a.) The script's signer (libsodium's `sodium_crypto_sign_detached`) follows RFC 8032, whose Ed25519 signatures are deterministic, so the thank-you page, the email and Find My Key all give the same key for an order. `sc-licence` signs with CryptoKit, whose signatures are randomized, so it gives a different (equally valid) key for the same order on each run. Nothing depends on keys matching: revocation goes by order ID.

**The keys.** `sc-licence keygen` makes the key pair. The private key goes into the signer's secrets and into Bruce's login Keychain, for `sc-licence issue`, and never into git. On the host, the secrets (the private key, the merchant's API key and webhook secret, the email service's key) live in one file outside the web root, readable only by the vhost's user, or in environment variables set in the vhost's config. A shared host is a little more exposed than a serverless secret store, which makes the rotation below matter more. The public key is compiled into the app, under its key ID.

**If the private key leaks:** make a new pair with the next key ID, ship the new public key in a release, re-sign every order through the signer, and email the new keys. Keys signed with the old ID then stop working at that release. It's work, so the signer's secrets need care, and only Bruce's Keychain and the signer ever hold the private key.

**One format, two languages.** The signer is PHP, while the app and `sc-licence` are Swift. `sc-licence vectors` writes test vectors (fields, key text, expected result), signed with a test key pair that's committed for tests only, and both sides' tests read them, so the two can't drift.

**Running cost.** The signer runs on the hosting already paid for. The email service is free, or about $15 a month, depending on volume, to be checked before choosing.

## 12. The demo

**Decided (the user, 2026-10-28): the demo follows one project** (five until then). It indexes every granted folder exactly as now, so nothing is scanned again when a licence arrives. It shows the tasks, ideas, posts and health of one project, plus every folder's loose items, and Clipboard in full. It starts as the most active, as a suggestion you can change: Follow Instead swaps it. The rest are listed by name on All projects, never hidden.

The three candidates, all in the mock:

| | B · Followed projects | A · One folder | C · Tasks only |
|---|---|---|---|
| Useful alone | Yes: the projects you're working on now | Too much: grant `~` and it's the full app | Only Tasks; Posts and Clipboard wait |
| Shows what a licence adds | Yes: the board names the others | Barely | Yes, but as a wall |
| Hides or locks anything | No | No | Locks two tabs |
| Fits principle 6 | Best | Fits, but hardly limits | Reads as a lock |

**Where the limit shows.** It shows in places you'd look anyway, never as a pop-up or a count-down (a badge was ruled out too, until the banner below):

- **All projects:** after the one followed, one Dim line, "33 more projects, followed with a licence". Click it for the names, each with Follow Instead, then Buy a Licence… in Sage. It closes again on the next visit, like the Since line.
- **A project you don't follow yet** (reached from a Reveal link or a search) shows its name and health, then "Not followed in the demo", with Follow Instead… and Buy a Licence….
- **The scope menu** lists only the followed project, since it's for moving between what you follow.
- **Today, Tasks, Ideas and Posts** show the followed project and the loose items, and say nothing about the rest.
- **Settings › Licence and About** each say it in one line.
- **A banner and a chip** (the user, 2026-11-23, questions 42–45; `mocks/demo-banner.html` round 3). A `/debug` run on real folders showed a near-empty Today with no word why, so section 12's quiet places weren't enough. A small Sage "Demo" chip sits after every tab's scope title (round 2's "(demo)" in the title, replaced the same day), Clipboard's too, so it reads the same everywhere. Pressing it brings the card back after ✕ hid it (on Clipboard, it opens Today with the card); it turns Amber when the demo falls back. Under the focus card (or the filter bar) on Today, Projects, Tasks and Posts, never Clipboard, a Sage card says "The demo follows one project, <name>, and your loose notes. N more are listed on All projects.", with Choose Another… and the key's action (Get a Beta Key… in a beta, Buy a Licence… once selling). ✕ hides it until the next day; the chip stays. In a beta's last week the beta's line takes its spot.
- **When the demo falls back** (same day): if the chosen project isn't there (removed, ignored, or its folder granted again under a new ID), the demo follows the most active one meanwhile, and the card turns Amber: "<chosen> isn't here any more. The demo follows <fallback> for now.", with Choose Another… and no ✕ until you pick. The choice should also be matched by the folder's path, so a re-granted folder keeps it (`BUGS.md`).

**Adding a licence** brings the other projects into Today and the board in place, with the usual arrival motion. The followed project stays where it was.

**Removing a licence,** or a key revoked by an update, goes back to the demo with the same project. Nothing is deleted, and the projects' files are never touched.

**What isn't limited:** loose items, Clipboard, search in the followed project, every write, Settings, and the number of folders.

**The demo comes first in beta builds** (the user, 2026-11-18). It ships in the free beta, not at the paid launch, so a keyless beta build is the first thing most people see. In a beta build the demo's Buy a Licence… reads Get a Beta Key…, opening the signup form, until selling starts (section 13).

## 12a. Beta signups

**Built, live from 2026-10-28, offline since 2026-12-08 until version 2** (the user; signups paused on 2026-10-28 with `signer/deploy.sh pause`, `plan.md` step 6; routing turned off on 2026-12-08 with the host's files kept, and the form gone with `pricing.html`): the beta form on space-command.ca/pricing/ posted to `https://keys.space-command.ca/beta/signup`, the first piece of the signer (`signer/`, deployed by `signer/deploy.sh`). Its README has the details.

- **What's asked:** name and email (required), what they keep in plain text, how many projects, where they write, and an optional "Anything else?". It answers with a redirect to `/beta/?beta=thanks|check|error#beta` (`/pricing/` until 2026-11-18, when the form moved to the beta page, https://space-command.ca/beta/).
- **Spam, with no CAPTCHA or cookies** (the user): a hidden `website` trap and a form sent back within 3 s are thanked and dropped; a missing `t` (the page's script didn't run) asks again; more than 3 signups an hour from one IP, counted by a keyed hash dropped after a day, is an error; and Bruce reviews every signup before a key goes out.
- **Where it's kept:** SQLite in `~/keys-signer/data`, outside the web root, on the site's own host only. A repeat address is thanked and stored once.
- **Sending a key:** Bruce issues it with `sc-licence` and sends it through the signer, which emails it with PHP's `mail()` from support@space-command.ca and deletes the signup in the same step, never before the send succeeds. That's the only email the signup brings.
- **Declining** (the user): the signup is deleted at once, and only a keyed hash of its address is kept, so a later signup from it is thanked and dropped.
- **The ledger** (the user): `sc-licence`'s ledger keeps a record of each key, with the name and email it was made for, on Bruce's Mac; the page says so.
- **Admin:** `GET /admin/signups`, and `POST /admin/signups/<id>/send|decline|done`, each with the Keychain's token (`ca.space-command.signer`) as `X-Signer-Token`. `sc-licence signups` will wrap them.

**Reopened for the free beta** (the user, 2026-11-18: "request a key, provide email address, get details for bug reporting"). The form becomes the way to get a free beta key, rather than a waiting list, and moves from /pricing/ to the beta page beside the download. What changes:

- **Order:** the form reopens (`signer/deploy.sh open`) only once `sc-licence keygen` has run and `sc-licence signups` is on main, since every key it promises is signed with that key pair and sent through that tool (`plan.md` step 6).
- **The key email** gains the tester note: how to install, Discord's invite link, support@space-command.ca for bugs, the beta key's end (a year from its issue, or 2.0, whichever comes first) and the build's 90 days. Its `beta_download_url` is set to the beta page.
- **Review stays by hand.** Bruce still looks at each signup before its key goes out, so spam never gets a key. Question 41 asks whether that holds at volume.
- **The fields** stay as they are. The name is still needed, since the key carries it. The survey questions stay optional, and tell Bruce who's interested, which is the beta's point.
- **The page's thanks** says a key comes by email once Bruce has looked, usually within a day or two (confirmed by the user, 2026-11-18), and that the download works meanwhile, as the demo.

## 13. Beta builds

Built first, before selling (decided 2026-10-21), and reshaped for the free beta (the user, 2026-11-18):

- The build date is stamped into `Info.plist` at build time, and a beta runs for 90 days from it (30 until 2026-11-18). Counting from the build, not from first launch, means reinstalling doesn't reset it. This holds with or without a key: every beta build ends, so testers stay on a recent one.
- From day 83, the panel shows a banner under the focus card (focus always comes first): "This beta ends Thursday. Update to keep going.", with Check for Updates. The warning starts 7 days before the end, not 3 (the user, 2026-11-18, question 40); an alpha keeps its 3.
- After day 90, the beta is read-only. Everything shows, and every write is refused in place, as in [`../writes.md`](../writes.md): "This beta has ended. Update to make changes."
- **Without a beta key, a beta build is the demo** (the user, 2026-11-18, replacing question 10's read-only build and its "This beta needs a beta key" banner). It follows one project and writes as normal, as in section 12. Its Settings › Licence reads "Demo", with "Follows one project. A beta key follows all of them." and Get a Beta Key…, which opens the signup form.
- **With a beta key** (edition `beta`), it follows every project until the key's end. The key is free, sent by Bruce from a signup (section 12a).
- **When a beta key ends,** the build goes back to the demo with the same followed project, as a removed licence does. Nothing is deleted or locked. Settings › Licence says "Your beta key ended on <date>." with Get a Beta Key…, so a tester can ask for another.
- **Other keys in a beta build.** Decided (the user, 2026-11-18, question 39): any valid key follows every project in a beta build (comp now, personal and team once selling starts), so a paying user can try a beta. That retires today's "That's a licence, not a beta key" message.
- **The beta key's end.** The key already carries its issue date (section 9, `Issued`), so no format change is needed: the app works out the end from it. Decided (the user, 2026-11-18, questions 37 and 38): a year from each key's own issue date, or until 2.0 ships, whichever comes first. Every 1.x build, beta or release, takes a beta key until `issued + 365 days`; a 2.0 build doesn't take beta keys at all, so the "until v2" part needs nothing in the key, as section 8 already lets 2.0 decide for every key. A tester who joins shortly before 2.0 gets only until 2.0, and the key email says so plainly.
- **Alpha builds stop at the first beta.** An alpha is a build with licensing compiled in but no published key (`LicenceKeys.published` empty), so it can't run as the demo. Once `sc-licence keygen` has run and its public key is committed, every direct build, `/debug` builds included, is a beta or the demo, and the alpha's 14 days, banner and "Alpha" state go unused. `tools/release.sh` already refuses without a published key, so no public build is ever an alpha. The alpha code can stay until 1.0 for the gap before keygen, then go.
- Betas ride Sparkle's `beta` channel (`sparkle:channel="beta"`) in the one appcast, `https://space-command.ca/appcast.xml`, and keep the normal `0.x.y` versions. Sparkle offers the next beta well before day 87.
- Testers download from the beta page on space-command.ca, open to anyone (the user, 2026-11-18; it was to be unlisted), and report by email at support@space-command.ca or on Discord (replacing warpedvisions.slack.com).

**What changes in the app** (the coder, from `App/Sources/Licensing.swift`):

| Now | For the free beta |
|---|---|
| `BuildInfo.betaDays = 30`, `warningDays = 3` | 90 days, warning 7 days before; an alpha keeps 3 |
| `.needsBetaKey`: a keyless beta is read-only, with "This beta needs a beta key" | Gone: a keyless beta is the demo, writable, one project |
| `problem(with:)` refuses a non-beta key in a beta build | Any valid key is taken (question 39, decided) |
| A beta key never ends | Ends at `issued + 365 days`, then the demo; 2.0 builds take no beta keys |
| The demo limit isn't built | Built, for beta builds first (`plan.md` step 4) |
| Settings › Licence's Beta state: "This beta runs until <date>" | Also the key's end: "Beta key until <date> · This build runs until <date>" |

## 14. In the app

### Settings › Licence

A new tab after Advanced, since it's set once and a rarely visited tab goes last. Its icon is a key (`key` in SF Symbols). Three states, all in the mock:

```
Demo
  Demo ............................................... [Buy…]
    Follows one project. A licence follows all of them.

  Licence key
    [ Paste your licence key, or the whole email          ]
    "That's a key for another app."         (only on a problem)
    Find My Key…                                [Add Licence]
```

```
Licensed
  Licensed to Bruce Alderson
    Personal · bruce@example.com · Oct 19th, 2026
  Licence key ...................................... [Copy Key]

  Remove licence ........................... [Remove Licence…]
    Space Command goes back to following one project.
```

```
Beta
  Beta key · Bruce Alderson
    Your beta key runs until Nov 18th, 2027
    This build runs until Feb 16th, 2027
  Updates ................................. [Check for Updates]
```

In a beta build, the Demo state's Buy… reads Get a Beta Key… until selling starts (section 13).

- Add Licence is enabled only once the field holds a valid key, so a problem is said once, under the field, never in an alert.
- A team key reads "Licensed to Warped Visions", with "Team of 10 · bruce@example.com · Oct 19th, 2026".
- Remove Licence… asks "Remove this licence?", says the app goes back to one project and nothing is deleted, and has Remove Licence (destructive) and Cancel (the default).
- Buy… opens space-command.ca/buy/, and Find My Key… opens space-command.ca/find-my-key.html, its own page (a placeholder, with the form shown but off, until the signer is built; the user, 2026-10-22). Its URL stays put once shipped: if the form moves, the old address redirects.

### The link

`spacecommand://licence?key=…` opens Settings › Licence with the key in the field and its owner shown: "Add the licence for Bruce Alderson?", with Cancel and Add Licence. It never adds a licence on its own, since a link can come from anywhere.

### About

One line under the version, in Dim: "Licensed to Bruce Alderson", or in the demo "Demo · follows one project" as a Sage link to Settings › Licence. The store build shows no line.

### Clipboard, optional

When a copied piece of text holds a Space Command key, the Clipboard tab could offer Add Licence on that copy. It's a suggestion only (question 9).

### Menus

No new menu items. The mark's and ⋮ menus keep their order. Settings… reaches the Licence tab.

## 15. The library and the code

**`SpaceCommandLicence`** is a new target, pure like `SpaceCommandCore`: no files, no network, no UI. It depends only on Foundation and CryptoKit (`Curve25519.Signing`).

```swift
public enum Edition: UInt8, Sendable { case personal = 1, team, beta, comp }

public struct Licence: Sendable, Equatable {
    public let edition: Edition
    public let seats: Int
    public let issued: Date
    public let order: String
    public let name: String
    public let email: String
    public let text: String          // the key as written, for Copy Key
}

public enum LicenceProblem: Error, Sendable, Equatable {
    case notFound, otherProduct, changed, newerFormat(Int), revoked
}

public struct LicenceReader: Sendable {
    public init(publicKeys: [UInt8: Data], revoked: Set<String>)
    public func read(_ text: String) -> Result<Licence, LicenceProblem>   // a key, a link or a pasted email
}

public struct LicenceIssuer {        // sc-licence and the tests only
    public init(keyID: UInt8, privateKey: Data)
    public func issue(edition: Edition, seats: Int, issued: Date,
                      order: String, name: String, email: String) -> String
}

public struct DemoLimit: Sendable {
    public static let projects = 1
    /// The projects the demo follows: the user's picks first, then the most active, up to one.
    public static func followed(byActivity: [String], picked: [String]) -> [String]
}
```

**`sc-licence`** is an executable target beside `sc-snapshot`:

- `sc-licence keygen` makes a key pair, prints the public key as Swift, and saves the private key in the login Keychain.
- `sc-licence issue --edition comp|beta|personal|team --name … --email … [--seats n]` prints a key and its link.
- `sc-licence check <key>` prints the fields, or the problem.
- `sc-licence vectors` writes the shared test vectors.

**In the app,** a `LicenceStore` (`@Observable`) keeps the key's text in `Application Support/Space Command/licence.txt`, reads it at launch, and checks it with `LicenceReader`. The key isn't a secret, so a plain file is enough: it works in a sandbox container, and Migration Assistant carries it to a new Mac. Adding or removing a key writes the file and updates the store, and every view watching it changes at once. Follow Instead's picks are app-side state, like the panel's other choices.

**Kept apart from the store build.** Only the `SpaceCommand` target in `project.yml` links `SpaceCommandLicence`. The app's licence code sits under `#if canImport(SpaceCommandLicence)`, the same way `Updates.swift` uses `canImport(Sparkle)`. The store build has no Licence tab, no demo limit, no About line and no `licence` link.

**Debug flags,** for `--snapshot`: `--licence <key>` runs with that key without saving it, `--demo` runs as the demo, and `--settings licence` draws the new tab.

## 16. The site and privacy

- **`space-command.ca/buy/`:** the two editions and their prices, Buy for each, and Find My Key. The checkout opens over the page.
- **The thank-you page** shows the key with Copy Key and Open in Space Command.
- **The key email** is plain: the link first, then the key, then a line about Find My Key.
- **The privacy page** names the merchant and the email service, and what each receives (name, email, and a billing address for tax). For a team, it also says the addresses the buyer gives are used only to send each person their key. It says the app still sends nothing.
- About and the site change together, as they already do. The buy pages carry the site footer, with "Built in Canada 🇨🇦".
- The signer means space-command.ca is no longer only static files: `keys.space-command.ca` runs one PHP script, on its own vhost, which `docs/architecture.md` records.

**For the free beta** (2026-11-18), before the beta page goes up:

- **The privacy page** already covers the signup form and the ledger (`#beta`). It changes in two places. The form now lives on the beta page, not /pricing/. And "The email with your key is the only one you get" stays true only if Discord's invite goes in that same email; Discord is its own service with its own privacy policy, joined by the tester's choice, so the page names it and says nothing is shared with it.
- **`LICENSE`** already has no warranty (§4) and a limited run for beta builds (§1). It needs three changes. §1's "Beta and Comp: as Personal" gets the beta key's end ("A beta key is free, and lasts a year from when it's issued, or until 2.0, whichever comes first"). §1's "A key covers every 1.x release" needs "except a beta key" beside it, since a beta key ends sooner. And a short beta clause: beta builds are free, may have bugs that harm files, so keep backups, and may change or stop at any time. Whether this needs the lawyer before the beta, or waits for Phase 22's review, is Bruce's call.
- **/pricing/** says the app is in a free beta, links the beta page, and shows the paid prices as "after the beta", or hides them (the content session's call, with Bruce).

## 17. Security

| Threat | Answer |
|---|---|
| A forged key | Can't be made without the private key; Ed25519 with a signed prefix |
| A changed key (a name or edition edited) | The signature fails: "That key has changed…" |
| A shared or refunded key | The revoked list, in the next release |
| A patched app | Accepted; see Not goals |
| A fake webhook | The signer checks the merchant's signature on every call |
| Find My Key used to find buyers | The same answer for every address, keys only ever emailed to that address, and a rate limit |
| A leaked private key | Rotation by key ID (section 11) |
| The private key in git or a build | Only in the Keychain and the signer's secrets file, outside the web root; Phase 21 checks |
| The private key read off the host | The secrets file is outside the web root and readable only by the vhost's user; rotation if it's ever exposed |

Phase 21's security review covers the key check, the signer, the buy page and Find My Key.

## 18. Testing

- **Library:** valid keys of each edition; one changed byte in each field and in the signature; another product; format 2; an unknown key ID; a revoked order; a name with accents and emoji; a key with line breaks and spaces inside; a whole email; and the demo limit's picks (stable as activity changes, never more than one; five until 2026-10-28).
- **Shared vectors:** the Swift and PHP sides both pass `vectors.json`.
- **App:** hand tests in `TESTING.md` for adding, removing, the link, the demo's line and Follow Instead; `tools/test-folder.sh` gets a folder with more than one project.
- **End to end:** a real purchase, the email, the link, a refund, and the order on the next release's revoked list.

## 19. Risks

- **Paddle may not approve a new sole seller,** or may take weeks. Lemon Squeezy is the fallback, with the same fee.
- **The fees are from secondary sources** until checked on each vendor's own page.
- **One project may feel too tight.** It's a single constant (`DemoLimit.projects`), easy to change after playtest.
- **A long key may confuse someone typing it from a screen.** The link and Find My Key cover that.
- **The signer is the one moving part** we run, and the host's uptime and PHP updates are its uptime. If it's down, checkout still works, the merchant retries the webhook, and the key arrives once it's back; the thank-you page can't show the key until then, and Find My Key covers a key that never came.

## 20. Alternatives considered

- **The merchant's own keys** (Lemon Squeezy, FastSpring): they need an online check, or a generator the merchant hosts. They'd tie the app to one merchant.
- **A serverless function** (Cloudflare Workers, Netlify or Vercel): the first recommendation, with secrets in the host's store and no server to patch, but a new service and account to run. PHP on the existing host was chosen instead (2026-10-20).
- **Sign keys by hand with `sc-licence`:** no server at all, but every buyer waits for Bruce. Kept for comp and beta keys only.
- **A licence file instead of text:** a file is harder to paste and to email around; text plus a link is what people expect.
- **Keychain storage:** the key isn't a secret, and a file is simpler and moves with Migration Assistant.
- **A time-limited trial:** ruled out by principle 6.

## 21. Build order

In [`plan.md`](plan.md): decide (the questions below), the library, `sc-licence`, the app, selling, beta builds, then review. The library, the tool and the app need no merchant and no server, so they can be built while questions 1 and 6 are still open.

## 22. Open questions

1. Should Paddle be the merchant, or should we compare Lemon Squeezy and FastSpring further?
2. ~~Should the demo follow five projects (B), or limit to one folder (A) or to Tasks only (C)?~~ Decided 2026-10-28 (the user): B, following one project (section 12).
3. ~~If the demo follows a set number of projects, is five the right number, or three?~~ Decided 2026-10-28 (the user): one.
4. Should the app stay fully offline, with revocation shipped in each release, rather than having any online check?
5. Should a key be the long signed text plus its link, rather than a short code that needs a server to check?
6. Should prices be in US dollars, with the merchant showing local prices, or in Canadian dollars?
7. Should a team licence cover up to 10 people, or 5?
8. ~~Should a key cover every 1.x release, with 2.0's terms decided then?~~ Decided 2026-10-28 (the user): yes, and `LICENSE` §1 says so.
9. Should the Clipboard tab offer Add Licence when you copy a key?
10. ~~Should a beta build with a paid key, or no key, run as the demo until a beta key is added?~~ Decided 2026-10-21: no, it's read-only with a banner asking for a beta key. Reversed 2026-11-18 (the user): a keyless beta build is the demo (section 13); a paid key is question 39 (any valid key, decided the same day).
11. Should education or student pricing wait until after launch?
12. May this session build `SpaceCommandLicence` and `sc-licence` itself, or should the coder session build them?
13. ~~Should the buyer type the team's addresses on the buy page before checkout, so every key is signed and emailed at once, with no stored state?~~ Decided 2026-10-28 (the user): yes, with a small record for adding later (questions 20–25).
14. ~~Should the buyer's own address fill the first seat by default, removable for someone buying for others?~~ Decided 2026-10-28 (the user): yes.
15. ~~Should team changes after purchase (adding the rest, swapping someone) go by email to support at launch, with Bruce issuing keys by hand, and a self-serve Manage Team page wait until teams ask for it?~~ Superseded 2026-10-28 (the user): adding later goes through a small record, self-serve or by support (questions 20–25).
16. ~~Should swapping someone out revoke their old key at the next release (`order:email` on the revoked list)?~~ Decided 2026-10-28 (the user): yes.
17. ~~Should team keys keep format 1, with the team's name as the key's name and the person's address as its email, rather than a new format that also carries the person's own name?~~ Decided 2026-10-28 (the user): yes, unless a reason to change turns up.
18. ~~Should a team member who lost their key get it through the buyer's Find My Key (which resends every member's key, each to its own address) or support, rather than Find My Key looking up a member's address directly?~~ Decided 2026-10-28 (the user): yes.
19. Should Team stay one $50 purchase for up to 10 people (question 7), rather than a price per person now that each person gets a key? Undecided (the user, 2026-10-28): start at one $50 purchase for up to 10 people.
20. ~~Should a team's record be keyed by its order ID, rather than a hash of the team's name?~~ Decided 2026-10-28 (the user): yes; beta and comp keys keep `sc-licence`'s made-up order IDs, one tester per order.
21. Should the record hold each address issued, as well as the count, so Find My Key can resend a later-added member's key? Undecided (the user, 2026-10-28): the buyer re-submits addresses rather than our storing them; see questions 26–30.
22. ~~Should the record live at Paddle, on the order's customer, with a small file on the signer's host only if Paddle's sandbox shows that can't work?~~ Decided 2026-10-28 (the user): both, SQLite on the host as the working copy, mirrored at Paddle.
23. ~~Should adding people later be self-serve, through an Add People link in the buyer's key and Find My Key emails, rather than through support?~~ Decided 2026-10-28 (the user): yes, ideally.
24. ~~Should swapping someone out stay with support, so the self-serve page only fills empty seats?~~ Decided 2026-10-28 (the user): yes.
25. ~~Should a team's record be deleted when its order is refunded, and on request to support?~~ Decided 2026-10-28 (the user): no; a refund marks the record refunded and keeps it.
26. ~~Should a team's record keep a fingerprint of each address (a keyed hash, never the address), so an address typed again re-sends its key rather than using a second seat?~~ Decided 2026-10-28 (the user): yes.
27. Should a member added after checkout who loses their key get it back through the buyer typing their address on Add People, with the buyer's Find My Key re-sending only the checkout addresses? Open (the user, 2026-10-28): to be mocked up when the work starts.
28. If the key pair is ever replaced, is it fine that members added after checkout get new keys only when the buyer re-sends them through Add People? Open (the user, 2026-10-28).
29. ~~Should a request to be forgotten remove that address's fingerprint (and, for a hand-issued key, its ledger row), while the order's count and refunded mark stay?~~ Decided 2026-10-28 (the user): yes, and once a fingerprint is removed, that key can't be re-sent: a new one goes through support.
30. ~~Should the privacy page also say that hand-issued beta and comp keys are kept in Bruce's own ledger, with the name and email they were issued to?~~ Decided 2026-10-28 (the user): yes.
31. ~~Should swaps be capped at the team's seat count per rolling 12 months (10 for a team of 10), with Bruce free to go over it from support?~~ Decided 2026-10-28 (the user, as question 51): yes.
32. ~~Should each key be re-sent at most 3 times a day and 10 times in a rolling 30 days, Find My Key and Add People counted together?~~ Decided 2026-10-28 (the user, as question 52): yes.
33. ~~When a key reaches its cap through Find My Key, should its address get one kind email saying sending is paused, with a way to reply, while the page keeps the same answer for every address?~~ Decided 2026-10-28 (the user, as question 53): yes.
34. ~~Should Add People say it on the page, beside the address, with the support address?~~ Decided 2026-10-28 (the user, as question 54): yes.
35. ~~Should a single licence get a small record of its own (order ID, refunded mark, send times), made at its first re-send, so its re-sends can be counted?~~ Decided 2026-10-28 (the user, as question 55): yes.
36. ~~Should the counts stay on the host only, not mirrored at Paddle, since losing them only resets the limits?~~ Decided 2026-10-28 (the user, as question 56): yes, host only.
37. ~~A beta key lasts "1 year or until v2" (the user, 2026-11-18). Is that whichever comes first or whichever is later?~~ Decided 2026-11-18 (the user): whichever comes first, against the recommendation (later). A tester who joins shortly before 2.0 gets only until 2.0.
38. ~~Does the year count from each key's issue date, or from the beta's start?~~ Decided 2026-11-18 (the user): from each key's issue date, already in the key.
39. ~~Should any valid key (comp now, personal and team once selling starts) follow every project in a beta build, rather than a beta key only?~~ Decided 2026-11-18 (the user): yes.
40. ~~Should a 90-day beta build warn more than 3 days before it ends?~~ Decided 2026-11-18 (the user): 7 days.
41. Should Bruce keep reviewing each signup by hand before its key goes out, now that the form is open to anyone? Recommended: yes, for the beta. Reviewing keeps spam from getting keys and shows who's interested. If signups pass about 20 a day, the form could send keys on its own after the spam checks.
42. ~~Which form for a demo banner: a line under the focus card, a word in the header, or a card?~~ Decided 2026-11-23 (the user, round 2 of `mocks/demo-banner.html`): the card's format, the line's Sage, and a Demo chip by the scope title that brings the card back (round 3, the same day, after round 2's "(demo)" in the title).
43. ~~Does ✕ hide the card until tomorrow, or for good?~~ Decided 2026-11-23 (the user): until tomorrow.
44. ~~When the demo falls back, Amber, following the fallback, with no ✕ until you pick?~~ Decided 2026-11-23 (the user): yes.
45. ~~Does Clipboard's title say "(demo)" too, though nothing there is limited?~~ Decided 2026-11-23 (the user): yes; since round 3, the chip.
