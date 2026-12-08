# Paddle setup for Space Command

Written 2026-10-20, for setting up the merchant account away from this Mac. A copy lives on claude.ai: https://claude.ai/code/artifact/f8f2e126-8996-438b-b4f2-9947ec802ae7

**Paused for version 2 (the user, 2026-12-08).** Version 1 is free with no limits, so nothing is sold and no merchant is needed until version 2. Keep this for then; its facts will need checking again.

## Before you start

Applying to Paddle commits you to nothing, so it's safe to start whenever version 2's Phase 22 (Paid launch) is near.

- **Not decided yet:** Paddle is the recommendation in [`proposal.md`](proposal.md) (section 7), but open question 1 (Paddle, or compare Lemon Squeezy and FastSpring further) is still yours to answer.
- **Use Paddle Billing.** New accounts get Billing, not Paddle Classic. Billing has no built-in licence keys, which fits the plan: our own signer makes the keys.
- **Facts here come from memory, not a fresh check.** Confirm fees, payout terms and any small-price surcharge on Paddle's own pages before deciding.

## Step 1: Apply and get the domain approved

This is the slowest step (days, and it can be refused), so do it first.

1. Sign up for a Paddle Billing account at paddle.com.
2. Choose sole proprietor, Canada, as the business type.
3. Complete the identity check (government ID and business details).
4. Before review, make sure space-command.ca shows what reviewers look for:
    - what the product is, with its price ($10 Personal, $50 Team)
    - terms of sale
    - a refund policy
    - a privacy page that names Paddle as the merchant of record
5. In Checkout settings, add space-command.ca under website (domain) approval.
6. Wait for approval before building anything that depends on the live account.

A "coming soon" teaser may not pass review. If it doesn't, put up the buy page and policies first, with Buy not yet working. The site footer keeps "Built in Canada 🇨🇦".

## Step 2: Sandbox, keys, products and prices

Sandbox and live are separate accounts, each with its own keys, products, prices and webhook secret. Build everything in the sandbox first.

1. Create a sandbox account at sandbox-vendors.paddle.com.
2. Create a server-side API key (the signer needs it to look up customers and transactions).
3. Create a client-side token (Paddle.js on the buy page uses it).
4. Create one product, Space Command.
5. Add two one-time prices: Personal at $10 USD and Team at $50 USD.
6. Turn on local-currency display at checkout, if you keep prices in USD (open question 6).
7. Note each price ID; the buy page passes them to the checkout.

Store every secret in the signer's secrets file on the host (outside the web root) and your login Keychain. None go in git.

## Step 3: Checkout, webhooks and the signer

The buy page opens Paddle's overlay; a small PHP script signs one key per order from Paddle's records; its only store is a small SQLite file for beta signups and team orders (`proposal.md` › 9a, 12a).

**Host the signer** (decided 2026-10-20: PHP on its own vhost):

1. Make a vhost for `keys.space-command.ca` with the host's vhost tool, separate from the static site.
2. Turn on HTTPS for it (Paddle won't post to plain HTTP).
3. Check `php -m | grep sodium` shows sodium, for Ed25519.
4. Put the secrets in one file outside the web root, readable only by the vhost's user (or in the vhost's environment variables).

**The buy page**

1. Load Paddle.js (v2) on space-command.ca/buy/ only.
2. Initialize it with the client-side token.
3. Open the overlay with the chosen price ID.
4. Collect the buyer's name on our page and pass it as `customData` (the checkout doesn't ask for a name by default).
5. On the `checkout.completed` event, send the transaction ID to the thank-you page.

**The webhook**

1. In Notifications, add a destination: the signer's webhook URL (on `keys.space-command.ca`).
2. Subscribe to `transaction.completed` (Billing's name for "order completed").
3. Subscribe to `adjustment.created` and `adjustment.updated`, so refunds can feed the revoked list.
4. Copy the destination's secret into the signer's secrets file.
5. In the signer, check the `Paddle-Signature` header: HMAC-SHA256 over `ts:rawbody` with that secret (`hash_hmac`, compared with `hash_equals`), on the raw body from `php://input` before any JSON parsing.
6. The transaction carries a `customer_id`, not the email: fetch the customer with the server-side API key.
7. Sign the key from order ID, name, email, edition and seats, and send the key email.

Paddle retries failed deliveries. That's harmless: Ed25519 signing is deterministic, so a retry gives the same key.

**The thank-you page:** call the signer with the transaction ID. It fetches that transaction from Paddle and, if it's completed, signs and returns the key, so the page never waits on the webhook.

**Find My Key:** look up the customer by email, list that customer's transactions, re-sign each key, and email them to that address only.

## Step 4: Apple Pay and going live

Apple Pay needs one file served from the site; everything else is repeating the sandbox setup in live.

**Apple Pay**

1. Download Paddle's domain association file from the dashboard.
2. Serve it at `space-command.ca/.well-known/apple-developer-merchantid-domain-association`.
3. Change `tools/deploy.sh` to stage `.well-known/` (it doesn't today), and check the host serves dotted folders.

**Going live**

1. Test a full purchase, refund and Find My Key in the sandbox with Paddle's test cards.
2. Create the same product and prices in the live account.
3. Swap in the live client-side token, price IDs, API key and webhook secret.
4. Add the live webhook destination with the same three events.
5. Make one real purchase yourself, then refund it.

## Money and tax

Paddle takes about 5% + 50¢ a sale (roughly $1 on $10) and handles all sales tax; these figures are approximate, from memory.

- **Fees:** check the current rate and whether low-priced items carry a surcharge.
- **Payouts:** monthly, above a minimum balance. Check the threshold, currency (USD or CAD), and method for a Canadian bank account.
- **Sales tax:** Paddle collects and remits GST/HST, US sales tax and EU VAT. You don't charge buyers tax.
- **Your income:** Paddle's payouts are your income, with Paddle invoicing you for them.
- **Ask an accountant:** do sales to Paddle (a non-resident buyer) count toward your GST small-supplier threshold?
- **Card statements** show Paddle's name. Say so on the thank-you page and in the key email, to head off "what's this charge?" refunds.

## Gaps and open decisions

The proposal needs four small fixes once Paddle is chosen, plus your answers to its open questions.

- Decide the merchant: Paddle, or compare further (proposal question 1)
- Decide currency: USD with local display, or CAD (question 6)
- Proposal: rename "order completed" to `transaction.completed`
- Proposal: collect the buyer's name on our page and pass it in `customData`
- Proposal: note the signer needs a server-side API key as well as the webhook secret
- Deploy: stage `.well-known/` for Apple Pay
- Choose the email service (Postmark or Resend); the signer is PHP on a `keys.` vhost (decided 2026-10-20)
- Privacy page: name Paddle and the email service once chosen (the content session has the facts)
