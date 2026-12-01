# WhatsApp alerts to the business owner (row A28)

Status: code written, **off, not applied, not deployed, never run against Meta.**

## What it is
An optional WhatsApp copy of four owner alerts that already exist as in-app/push alerts:
`new_review`, `private_feedback`, `failed_post`, `google_reconnect_needed`.
It goes to the owner's own number only (never to customers). Message text carries only what the owner
already sees in the app: business name, rating, an excerpt of at most 100 characters, and a link to open the app.
No star ask, no gating by rating, no AI text.

Files: `migrations/20261201000200_whatsapp_alerts.sql`, `functions/_shared/whatsapp.ts` (sender),
`whatsapp_rules.ts` (pure rules, tested), `whatsapp_notify.ts` (`notifyOwnerWhatsApp`, never throws).
Wired next to `notifyUser` in `gbp-review-watch`, `gbp-scheduler` (failed post / Google access expired) and
`review-page` (private feedback).

It sends nothing unless ALL are true: the three secrets are set, the owner opted in, a consent time is recorded,
the number is valid E.164, and the rate limit allows it (1 per kind per business per 10 minutes, 20 per business per 24 hours).
With secrets missing the helper returns immediately with no database calls, so current behaviour is unchanged.

## Turning it on later
1. Meta: create a WhatsApp Business Account and phone number, verify the business, create a system-user permanent token.
2. In WhatsApp Manager create and get approved four UTILITY templates, language `en`
   (names and variables are documented on `TEMPLATES` in `whatsapp_rules.ts`):
   `revyne_new_review` (4 vars), `revyne_private_message` (3), `revyne_post_failed` (2), `revyne_reconnect` (2).
   Template wording must not ask for stars or reviews.
3. Set secrets `WHATSAPP_ACCESS_TOKEN`, `WHATSAPP_PHONE_NUMBER_ID` (optional `WHATSAPP_API_VERSION`, default v21.0)
   with a script that never echoes values (model it on `scripts/set-fcm-secret.ps1`; not written yet). The owner pastes the values.
4. Apply the migration (`supabase db push`), then deploy `gbp-review-watch`, `gbp-scheduler`, `review-page`.
5. Build the opt-in UI (below), then test with the owner's own number.

## Opt-in rules
- Off by default per business. The owner sets their number and switches it on; the database stamps
  `whatsapp_alerts_consent_at` itself (clients cannot write it) and refuses "on" without a number.
- Switching off (`whatsapp_alerts_enabled = false`) stops sends immediately. Consent time is kept as a record.
- A WhatsApp STOP reply from the owner must also switch it off: needs an inbound webhook, not built.
- Link shown to the owner must make the switch and a "Delete my number" option easy to find.

## Cost
Meta bills per template message by category (utility is the cheaper tier; India rates are per message, a few paise to under a rupee).
Check current Meta pricing before launch. The 10-minute and daily caps bound the worst case per business.
Meta may also impose per-number quality and messaging-tier limits.

## Privacy (DPDP)
Only the owner's own number is stored, with consent time and purpose (alerts). `whatsapp_alert_log` stores kind, status and a short
error, no numbers and no message text. Customer names/phones are never sent; excerpts of customer text go to Meta (a processor)
only after the owner opts in, so the privacy policy and consent wording must say so. Logs are cascade-deleted with the business.

## Not built
- Web and Android opt-in UI (number entry, switch, consent text, test message).
- Admin panel switches (global on/off, per-business view of the log).
- The secret-setting script, STOP/inbound webhook, Hindi templates, delivery-status webhooks.
- Nothing has been tested against Meta, a real number, or a real database.
