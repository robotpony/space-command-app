# Licensing

How Space Command is bought, how a key is made and checked, and what the demo does. This covers Phase 18 in `PLAN.md`. The build order is in [`plan.md`](plan.md), and the mock is [`../mocks/licence.html`](../mocks/licence.html) (`tools/preview-mocks.sh licence.html`). Part of the [design log](../README.md).

Status: proposed, 2026-10-19. Nothing here is decided unless it says so. The open choices are listed as questions at the end.

## Summary

Buy on space-command.ca through a merchant of record. A small signing function turns each order into a key, which comes back on the thank-you page and by email. The key is a signed block of text that the app checks offline with a public key it ships with. Pasting it in Settings › Licence, or clicking its link in the email, unlocks the app at once with no relaunch. Until then the demo follows five projects fully and lists the rest by name, so it's useful and nothing is ever hidden or lost. The App Store build has none of this.

## Already decided

From `PLAN.md` Phase 18, `docs/architecture.md` (principle 6, Distribution), and the commander:

- **One-time payment:** $10 for one person and $50 for a team (2026-10-16).
- **A kind demo:** limited in scope, not time. It stays useful. Reaching the limit never hides, locks or loses anything, including what's already shown. It says plainly what a licence adds, and it doesn't nag.
- **Offline first:** a failed online check, or no network, falls back to the offline check, never to the demo.
- **Instant unlock:** a licence takes effect at once, with no relaunch.
- **Sandbox-compatible:** the store build uses no keys, so its key path is absent.
- **Settings › Licence:** paste a key, see who it's licensed to, Buy…, and Find My Key.
- **The buy page:** checkout, the key on the thank-you page and by email, and Find My Key for a lost key.
- **Tests:** valid, tampered and wrong-product keys, a key from a later version, and the demo limit.
- **Beta builds:** each lasts 30 days, then asks for a newer one. An expired beta goes read-only, still showing everything, with a banner offering the update. The warning starts 3 days before the end. Betas need a special beta key (2026-10-17).
- **Security review:** the key check and the buy page go through Phase 19's review.

## The pieces

```
  space-command.ca/buy  ->  merchant checkout  ->  webhook  ->  signer
                                                               |
                                 thank-you page  <-  key  <-----+----->  email
                                        |
                  spacecommand://licence?key=...   or   copy and paste
                                        |
                       app: SpaceCommandLicence verifies offline
```

1. **Merchant of record** sells the app, collects and remits sales tax and VAT, and handles refunds.
2. **Signer:** a small serverless function holding the private key. It answers the merchant's webhook and signs one key per order.
3. **`SpaceCommandLicence`:** a new pure library target that reads and checks keys. The app links it; the store build doesn't.
4. **`sc-licence`:** a command-line tool beside `sc-snapshot` for making the signing keys, and for comp, beta and test keys.
5. **The app:** Settings › Licence, the demo's limit where you reach it, About's licence line, and the activation link.

## Merchant

**Recommendation: Paddle.** It's a merchant of record, so a Canadian sole seller never registers for GST/HST, US sales tax or EU VAT. Its checkout is an overlay on our own page, so the buy page stays ours.

| | Paddle | Lemon Squeezy | FastSpring | Stripe + Stripe Tax |
|---|---|---|---|---|
| Merchant of record | Yes | Yes | Yes | No: we register and file |
| Fee (to verify) | 5% + 50¢ | 5% + 50¢, more on some international cards | about 5.9% + 95¢ | about 2.9% + 30¢, plus 0.5% tax |
| Licence keys | None built in; webhook | Built in (random, checked online) | Built in (key generators) | None |
| On a $10 sale | about $1.00 | about $1.00+ | about $1.54 | about $0.64, plus filing |
| Risk | Approval for new sellers | Bought by Stripe in 2024; its future is unclear | Older checkout, higher fee | Tax filing is ours |

The fees come from vendors' and competitors' pages and must be checked on each vendor's own pricing page before deciding. Built-in keys don't matter much: the app checks its own signed keys offline (see below), which no merchant's keys do. Stripe's Managed Payments is a merchant of record too, but it's young, limited to its hosted checkout, and has no licensing, so it isn't in the table.

## The key

**Recommendation: a signed block of text, with a link form for one click.**

A key carries everything needed to check it, so the app needs no network and no lookup:

| Field | Bytes | Notes |
|---|---|---|
| Product | 2 | `SC`, so a key for another app is refused by name |
| Format | 1 | `1` now; a newer format asks you to update the app |
| Edition | 1 | personal, team, beta or comp |
| Seats | 2 | 1 for personal; the team's size |
| Issued | 4 | the day it was issued, in days since 1970 |
| Order | 1 + n | the merchant's order ID, for Find My Key and revocation |
| Name | 1 + n | UTF-8, as entered at checkout |
| Email | 1 + n | UTF-8 |
| Signature | 64 | Ed25519 over `space-command-licence-v1\0` + every field above |

The prefix in the signed bytes keeps a signature made for anything else from passing as a licence. The key is shown as `SPACECOMMAND-1-` followed by those bytes in base64url, about 170 characters for a typical name and email. That's long, but nobody types it: it's pasted or clicked. The same text rides in `spacecommand://licence?key=…`, on the scheme the Obsidian plugin's reveal links already use.

Reading a key is forgiving. The field takes the bare key, the link, or a whole pasted email, and it ignores spaces and line breaks, since mail clients wrap long lines. A key that doesn't check out says why, in the app's voice:

| Case | Message |
|---|---|
| No key found | "There's no Space Command key in that. It starts with SPACECOMMAND-1-." |
| Another product | "That's a key for another app." |
| Changed since issued | "That key has changed since it was made, so it can't be checked. Copy it again from your email." |
| A newer format | "That key is for a newer Space Command. Update, then add it again." |
| Revoked | "That key was refunded or shared, so it no longer works. Find My Key sends your current one." |

**Edition and version reach.** A personal key covers one person on all their own Macs; a team key covers its seats, on trust. Neither is counted or checked online. A key covers every 1.x release. The issue date travels in the key, so a 2.0 can decide later which keys it honours (for example, those issued in the last year) without a new key format.

**Revocation without a network.** Each release ships a short list of revoked order IDs (refunds and keys found shared), built in at release time. A revoked key stops working at the next update and never sooner. The app never asks a server. This keeps "Nothing leaves this Mac" true, and it's why there's no online check (see question 4).

**Not copy protection.** Anyone can patch out an offline check. The key is for honest people; we don't spend effort or goodwill fighting the rest.

## Signing

**Recommendation: a small function on a serverless host (Cloudflare Workers, say), holding the private key as a secret.** The site stays static. The function:

1. Takes the merchant's "order completed" webhook, checks the merchant's signature, and signs a key from the order's name, email, edition and seats.
2. Answers the thank-you page, which asks for the key by its order ID and shows it with a Copy button and an Open in Space Command link.
3. Emails the key through a sending service (Postmark or Resend), since a merchant's receipt can't carry our key.
4. Runs Find My Key: given an email address, it asks the merchant for that address's orders and emails each key, re-signed. The page always says "If there's a licence for that address, it's on its way", so it never confirms who bought.

Ed25519 signatures are deterministic, so re-signing the same order gives the same key. There's no database: the merchant's records are the only store.

**Keys.** `sc-licence keygen` makes the pair. The private key lives in the function's secrets and in the user's login Keychain for `sc-licence issue`, never in git. The public key is compiled into the app. A leaked private key means a new pair, a new key format number, and new keys sent to every buyer, so the function's secrets need care.

**One key format, two languages.** The function is JavaScript, while the app and `sc-licence` are Swift. `sc-licence vectors` writes test vectors (fields, key text, expected result) to `Tests/SpaceCommandLicenceTests/vectors.json`, and both sides' tests read them.

## The library

A new target, `SpaceCommandLicence`, pure like `SpaceCommandCore`: no files, no network, no UI. It depends only on Foundation and CryptoKit (`Curve25519.Signing`).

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
    public init(publicKey: Data, revoked: Set<String>)
    public func read(_ text: String) -> Result<Licence, LicenceProblem>   // a key, link or pasted email
}

public struct LicenceIssuer {      // sc-licence and the tests only
    public init(privateKey: Data)
    public func issue(edition: Edition, seats: Int, issued: Date,
                      order: String, name: String, email: String) -> String
}

public struct DemoLimit: Sendable {
    public static let projects = 5
    /// The projects the demo follows: the user's picks first, then the most active, up to five.
    public static func followed(byActivity: [String], picked: [String]) -> [String]
}
```

The app side is small: a `LicenceStore` (`@Observable`) that keeps the key's text in `Application Support/Space Command/licence.txt` and reads it at launch. The key isn't a secret, so it doesn't need the Keychain, and a plain file survives Migration Assistant and works in a sandbox container. Adding a key writes the file and updates the store, and every view watching it changes at once.

**Kept apart from the store build.** Only the `SpaceCommand` target in `project.yml` links `SpaceCommandLicence`. The app's licence code sits under `#if canImport(SpaceCommandLicence)`, the same way `Updates.swift` uses `canImport(Sparkle)`. The store build has no Licence tab, no demo limit, and no link handler for `licence`.

## The demo

**Recommendation: the demo follows five projects.** It indexes every granted folder as now, so nothing is rescanned when a licence arrives. It shows the tasks, ideas, posts and health of five projects plus every folder's loose items, and Clipboard in full. The five start as the most active, and the user can swap any of them. The rest are listed by name on All projects, never hidden.

Why five projects rather than the other candidates (all three are in the mock):

| | Five projects (B) | One folder (A) | Tasks only (C) |
|---|---|---|---|
| Useful alone | Yes: the projects you're working on now | Yes, often too much: grant `~` and it's the full app | Only Tasks; Posts and Clipboard are locked |
| What a licence adds is clear | Yes: the board names the others | Weakly | Yes, but it's a wall |
| Hides or locks anything | No | No | Locks two tabs |
| Fits principle 6 | Best | Fits, but barely limits | Reads as a lock |

**Where the limit shows.** It shows in one place you'd look anyway, and never as a pop-up, badge or count-down:

- **All projects:** after the five, one Dim line: "33 more projects, followed with a licence". Click it to open the names, each with Follow Instead, plus Buy a Licence… in Sage. It closes again on the next visit, like the Since line.
- **The scope menu** lists only the five, since it's for moving between what's followed.
- **A project you can't follow yet** (opened from a Reveal link, say) shows its name and health, then "Not followed in the demo" with Follow Instead and Buy a Licence….
- **Settings › Licence** says the same in one line.

When a licence is added, the other projects join Today and the board in place, with the usual arrival motion. The followed five stay as they are. Removing a licence goes back to the demo with the same five, and never deletes anything.

## Settings › Licence

A new tab after Advanced: it's set once, and a tab that's rarely visited goes last. Its icon is a key (`key` in SF Symbols). It has three states, all in the mock:

- **Demo:** a "Demo" row, with "Follows five projects. A licence follows all of them." under it and Buy… (opens space-command.ca/buy). Below it, a key field ("Paste your licence key") with Add Licence, enabled once the text holds a key, and Find My Key… as a link. A problem shows under the field in red, worded as in the table above.
- **Licensed:** "Licensed to Bruce Alderson", with "Personal · bruce@example.com · Oct 19th, 2026" under it. A team key reads "Team of 10 · Warped Visions". Copy Key, and Remove Licence… with a confirmation that says the app goes back to following five projects and nothing is deleted.
- **Beta:** "Beta key · Bruce Alderson", plus "This beta runs until Nov 18th, 2026" and Check for Updates.

**The link.** `spacecommand://licence?key=…` opens Settings › Licence with the key in the field and its owner shown: "Add the licence for Bruce Alderson?" with Cancel and Add Licence. It never adds on its own, since a link can come from anywhere.

**Clipboard, optional.** When a copied piece of text holds a Space Command key, the Clipboard tab could offer Add Licence on that copy. It's a suggestion only, and it's question 9.

## About

One line under the version, in Dim: "Licensed to Bruce Alderson", or "Demo · follows five projects" as a Sage link to Settings › Licence. The store build shows neither.

## Beta builds

Design for this now, build it later:

- The build date is stamped into `Info.plist` at build time. A beta runs for 30 days from it.
- From day 27, the panel shows a banner under the focus card (focus always comes first): "This beta ends Thursday. Update to keep going." with Check for Updates.
- After day 30, the beta is read-only: everything shows, and every write is refused with the refusal pattern in [`../writes.md`](../writes.md), reading "This beta has ended. Update to make changes."
- A beta needs a beta key (edition `beta`). A beta build with a paid key, or none, runs as the demo.
- Sparkle's beta feed offers the next beta well before day 27.

## Site and privacy

- `space-command.ca/buy/`: the two editions, the price, Buy, and Find My Key. Its thank-you page shows the key with Copy and Open in Space Command.
- The privacy page names the merchant and the email service, and says what each receives (name, email, address for tax). It also says the app still sends nothing.
- About and the site change together, as they already do.

## Open questions

1. Should Paddle be the merchant, or should we compare Lemon Squeezy and FastSpring further?
2. Should the demo follow five projects (B), or limit to one folder (A) or to Tasks only (C)?
3. If the demo follows a set number of projects, is five the right number, or three?
4. Should the app stay fully offline, with revocation shipped in each release, rather than having any online check?
5. Should a key be the long signed text plus its link, rather than a short code that needs a server to check?
6. Should prices be in US dollars, as most Mac apps are, with the merchant showing local prices, or in Canadian dollars?
7. Should a team licence cover up to 10 people, or 5?
8. Should a key cover every 1.x release, with 2.0's terms decided then?
9. Should the Clipboard tab offer Add Licence when you copy a key?
10. Should a beta build with a paid key run as the demo until a beta key is added?
11. Should education or student pricing wait until after launch?
12. May this session build `SpaceCommandLicence` and `sc-licence` itself, or should the coder session build them?
