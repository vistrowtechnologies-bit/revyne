# RevYne features vs Dhanda: the build list

Written 27 Nov 2026 at the owner's request: every feature RevYne plans, next to what Dhanda does, so the
Browser (web and desktop) and APK (Android) sessions can build them. Sources: `COMPETITOR_STUDY.md`,
`CLONE_SPEC.md`, `ROADMAP.md`. Status comes from the sessions' own reports and checklists (Android statuses from APK's report of 27 Nov, build 2010, "seen" = on the owner's phone with real data); "sample data" means
not yet tested against the owner's real account. Every feature lands in web and Android (feature parity).

**Updated 1 Dec 2026** from MATCH_CHECKLIST.md (web rows verified by Revyne on sample data at desktop width) and APK's build 2028/2029 reports (Android phone checks pending).

Rules that apply to every row: nothing goes public on Google without the owner's confirm; AI output is an
editable draft; no review gating and never ask for 5 stars; no sales calls or bundled promo consent.

## A. Features Dhanda has, and RevYne's version

| # | Feature | Dhanda | RevYne plan | Roadmap | Status (1 Dec) |
|---|---|---|---|---|---|
| A1 | Weekly to-do | Growth Action: 4 tasks with weekly targets (profile, 15 review requests, 5 media, 5 approvals) | Weekly to-do card on Home: reviews to answer, one post idea, one photo, requests; owner can change targets | Spec flow 2 | Web verified 28 Nov (4 rows, targets sheet, sample data). Android built (build 2028/2029), phone check pending. Account sync written: migration 20261128000100 not applied |
| A2 | Done-for-you weekly posts | AI posters auto-approved 2 h before posting; one went live on the owner's real profile unapproved | One AI post idea a week, festival-aware, owner edits and confirms; never auto-posts | 2.1 | Web and backend built, gbp-suggestions deployed, Android card seen on phone with a real AI draft; nothing posted |
| A3 | Image posters from templates | 15 poster styles filled with brand name, logo, item, phone, address | Poster studio: own templates, real business name and logo, phone off by default, no fake offers | 2.1 | Web built (4 styles, photo style, phone off by default). Android poster studio exists in code (same 4 styles, opened from Create post); APK finishing parity, then phone check (owner asked 1 Dec) |
| A4 | Festival posts by religion | Religious festive posts with toggles (Hindu, Muslim, Christian, Sikh, Jain, Buddhist) | Indian festival calendar with religion toggles, greetings only, owner confirms each | 2.1 | Festival calendar in backend (lunar dates still to check against a panchang); religion toggles not built |
| A5 | Post approval flow | Calendar, pending list, Approve / Reject, countdown to auto-post | Pending ideas list, Approve opens the confirm dialog, "Scheduled for" instead of a countdown | Spec flow 3 | Web verified 28 Nov: Next post card with thumbnail, Edit and Cancel with confirm, "Scheduled for", no countdown. Android built with signed-link thumbnail, phone check pending |
| A6 | AI review replies | Auto-reply ON by default; SEO keywords injected | AI draft per review, owner approves each; no keyword stuffing | existing | Live (built before this work) |
| A7 | Per-rating reply settings | 3-5 stars and 1-2 stars: reply length, language; generic sample reply | Same split, with a realistic sample for the business type and rating | Spec 5 | Web verified 28 Nov (length slider, samples by business type and rating). 4 languages live; 10 more hidden until migration 20261128000000 is applied and gbp-reviews redeployed. Android built (4 languages). Effect on real drafts not checked |
| A8 | Keyword planner | Keyword list with unverified search volumes, 20 search credits | Keyword advice from Google's real data: which searches you appear for, which your description and posts miss; never invented volumes | 2.2 | Web verified 28 Nov (every term with description and posts ticks). Android built (full list, covered-terms bug fixed), phone check pending |
| A9 | Google Score audit | Score gauge (9% on pitch, 48 to 49% on Home for the same business) | RevYne Google Score with fix-it tasks | existing | Live; nearby comparison not built (A10) |
| A10 | Competitor analysis | Advertised, not shown in the free app | Nearby businesses by category: rating and review count, gap list | 2.3 | Not started (needs Places API and billing) |
| A11 | Photo upload guide | "What to upload" 8 cards, no "what to avoid" | Guide with Google's do and don't rules, minimum counts, size checks before upload | 2.4b | Web built. Android guide with 8 AI-made example photos (source recorded; owner to confirm commercial use), phone check pending |
| A12 | Review requests by WhatsApp | Form (phone, country, name, birthday) sent from personal WhatsApp, request log | Same flow without birthday by default, request log, country picker | Spec flow 4 | Web verified 28 Nov (pinned countries, no stars, no birthday, request log and empty state). Android built (pins, empty state), phone check pending |
| A13 | QR codes with scan counts | Up to 50 QRs, scan counts, review location from a Maps link | QR list with scan counts per QR | Spec 4 | Not built. One link per business; both apps show link visits (this week, went to Google, total) and Share |
| A14 | Assisted review after a scan | 2-3 quick questions then an AI draft for the customer | Already RevYne's review page; Google button for every rating | existing | Live |
| A15 | QR / NFC standee | Standee pairing by printed code (NFC not seen) | Sell a standee with NFC chip + QR; pair by code; scan and tap counts | 3b | Waiting on owner decisions (chip, supplier, price) |
| A16 | Business website | Locked Pro feature ("Create your own website") | Free one-page site from profile data, owner publishes | 2.4c | Not started |
| A17 | Reports | Growth and performance reports, PDF download, data updated daily | Monthly report PDF plus Google performance charts (7/28/90 days) | existing + Home | Web verified 28 Nov (Growth and Performance tabs, filter, PDF; sample data). Android tabs and PDF built, phone check pending. Real-data check pending on both |
| A18 | Profile completion | "Complete your profile" 6 steps with progress bar | Profile completion with progress and next step | Spec 5 | Not built as a step flow. Fill counters in Preferences and Google Score fix-it tasks only |
| A19 | Preferences | Business details, hashtags, posting time slot, poster styles, business story | Products, tone, languages, brand colour, founder photo, posting time; no ethnicity targeting | Spec 6 | Web verified 28 Nov (accordions, fill counters, pencil/X/tick, posting time prefills Schedule). Android built on its own Preferences page, phone check pending |
| A20 | Hindi UI | One page translates on tap, not saved | Full app language picker: Hindi then 8 more Indian languages, reviewed by native speakers | 2.4 | Not started |
| A21 | Plans and billing | 999/month, 16,000/year, 36,000/3 years; autopay; refunds minus 25% + 3% + 18% | Plans, billing history, plain in-app cancel, terms shown up front | 2.5 | Plan page built on both, no prices (web verified 28 Nov). Prices and billing not started: owner decision |
| A22 | Account deletion | Present; keeps contact in DND list | In-app delete that removes data and stored files | 0.2 | Web shows what deletion removes; account-delete v5 deployed; not run end to end on a real account |
| A23 | Notifications | Bell, empty list | Bell with new reviews, messages, post results + push | existing | Live |
| A24 | Help | Only "Talk to Sales" | In-app support ticket + WhatsApp help, no sales line | 1.4 | Built on both: in-app Help sheet, email form, quick answers, no sales line (web verified 28 Nov). WhatsApp button hidden until the owner gives a support number |
| A25 | Desktop browser app | None | Full desktop web app: white sidebar, two-pane pages from 1100 px | Spec 8 | Web is desktop only since 28 Nov (phones get a "use the Android app" page). 13-item list verified; committed 6e65555, PR #2 open (not merged). Motion (step 8) not started |
| A26 | Per-screen how-to videos | Floating Hindi video bubble on each page | Short how-to video per screen, owner-recorded, mute and close | - | Not built: owner to record videos; player buildable once videos exist |
| A27 | Several businesses per account | Change Profile shows a business count; RevmeAI franchise plan (+2 businesses) | Switch between businesses in one account | - | Not built: needs a backend contract and a pricing decision |
| A28 | Owner alerts on WhatsApp | Sends the owner WhatsApp messages after login | Optional WhatsApp alerts for new reviews (never sales) | - | Not built: needs WhatsApp Business API and owner OK |
| A29 | Voice assistant | Mic button (did not connect on the free plan) | Not planned unless the owner asks | - | Owner decision |
| A30 | Facebook and Instagram posting | Shows FB/IG "not posted yet" next to Google | Out of scope for now (ROADMAP) | - | Owner decision |

**Deploy status (resolved 27 Nov, from APK's report).** On revyne-dev, deployed by APK on 27 Nov at about 14:00 IST
through the Supabase Management API: `gbp-keywords` v1, `gbp-suggestions` v1, `account-delete` v5, `gbp-reviews` v9
(all with JWT checks on). Source was Browser's own `backend/supabase/functions` in `roadmap-fixes` (HEAD `4330b91`,
folder unchanged since `a23e59c`), so the live code matches Browser's source. Seen on the phone: review list, a real
weekly-idea draft, keyword advice ("Nothing missing" state). `account-delete` has not been run.
Still not seen: the web app against the live functions (needs `apps/web-preview/.env.local`), and whether drafts
follow the saved reply settings. **Owner action:** revoke the Supabase access token APK used for these deploys
(Supabase dashboard > Account > Access Tokens) once no more deploys are planned.

## A+. Added on Android, not in the plan above (APK report, 27 Nov)

Dhanda-style side drawer (Reports, Stats, Plan, Preferences, Templates, Activity, Manage Google Profile, Sign out),
the business's real Google logo from its profile photo, and pages that keep the bottom tabs. Web parity to check.

## B. RevYne features Dhanda does not have (keep and promote)

- Reads real Google reviews live and replies only with the owner's approval.
- Connect-only onboarding that proves the owner manages the profile.
- Customer review page that shows the Google button for every rating; private messages to the owner.
- Activity log of every change (verify it records everything: roadmap 1.2).
- "Google changed your profile" screen (push alert still to add: 1.3).
- No sales calls, no promo-call consent at sign-up.

## C. Dhanda features we will not build

Auto-approve and auto-reply by default; five-star imagery in review requests; posters that imitate Google results or
AI chat answers; meme and TV-character video templates; stale "free till" offers; Model Ethnicity targeting;
customer birthdays by default; refund deductions; a sales-only Help button. (CLONE_SPEC section 1.)

## D. Owner decisions

Decided 1 Dec 2026 (owner, in the Browser session's chat; relayed and recorded by Revyne):

| Item | Decision | Next step |
|---|---|---|
| A15 NFC/QR standee | **Sell it, Rs 499** | Chip, supplier, print and shipping still to choose; order and fulfilment flow goes in the admin panel (ADMIN_PANEL_PLAN.md) |
| A16 business website | **Wait until the domain is bought** | Blocked on domain and app rename |
| A21 plans and billing | **Razorpay** | CONFLICT for the owner: Google Play requires Play Billing for digital subscriptions sold inside the Android app, so Razorpay can be web-only (or the owner accepts the Play policy risk). Prices not final (about Rs 249/month and Rs 1,499/year discussed) |
| Video posts | **Yes, like Dhanda** | Never meme or TV-character templates; owner confirms every post |
| A28 WhatsApp alerts to the owner | **Yes: write the code now, turn it on later** | Browser building it, off by default; needs WhatsApp Business API before it goes live |
| A29 Voice assistant | **Yes** | Not started; scope to define |
| A30 Facebook and Instagram posting | **Yes** | Not started; needs Meta app review; ROADMAP's "out of scope" no longer applies |
| A4 festival dates | **Check each calendar and compare with Dhanda** | Browser checking calendars; Revyne reported what Dhanda shows |
| A22 account deletion | **Approved: section E proposal with a 30-day grace period** (owner, 3 Dec, in APK's chat); no "pause account" | Browser builds the backend contract first (disable at once, restore on sign-in within 30 days showing the deletion date, export first, purge after 30 days, revoke Google tokens, emails); Android follows |
| H4 real scheduled post | **OK to test** | Browser schedules one and cancels it before it publishes |
| Hindi native review | **Owner will make a video later** | Hindi stays "beta" until then |
| App rename | **Wait** | Names and free domains listed in chat 1 Dec |
| A10 nearby competitor comparison | **Still open** | Places API cost |
| Weekly to-do week | **Monday to Sunday** (owner, 2 Dec) | Android done (header "Mon to Sun"); web still counts a rolling 7 days (weekly.ts:44-45), Browser asked to match |
| Admin panel | **Plan it** | ADMIN_PANEL_PLAN.md being written in its own session |

Still open from before:

| Item | Decision needed |
|---|---|
| A12 birthdays | collect or not (privacy); default no |
| iPhone users on the web | web is desktop only; iPhones get "use the Android app" but there is no iPhone app |
| Support WhatsApp number | needed to show the WhatsApp button in Help |
| Android app link | Play listing or APK address for the phone notice (now an email to hello@vistrow.com) |
| Guide photos | confirm the AI image generator's terms allow commercial use |
| revyneai.com | the .com registry shows no registration; check with the registrar |

Done since 28 Nov: migrations 20261128000000, 20261128000100, 20261201000000 and 20261201000100 applied on revyne-dev; gbp-reviews v10, gbp-suggestions v3, review-page v11 deployed; Vercel project `revyne` Root Directory set to apps/website.

## E. Notes for the 1 Dec decisions

**A4 festival dates: what Dhanda does (from COMPETITOR_STUDY, Preference screen, 26 Nov).** Dhanda has "Religious
Festive Posts" toggles (Hindu, Muslim, Christian, Sikh, Jain, Buddhist), **all on by default**, and "Publish Festive
Posts On" Facebook, Instagram and Google, all on, with auto-approve on by default. The app never shows a festival list
or dates, so Dhanda's date source can't be checked from the app; no festival poster was seen in the study period.
RevYne keeps all religions off until the owner picks, and checks its dates against published calendars
(drikpanchang/timeanddate, plus the Government of India holiday list when the 2027 list is out). Moon-dependent dates
(Eid, Muharram) are marked "may shift by a day" and suggested a few days early, so a draft is never late.

**A22 account deletion: proposal (best practice of other apps + Google Play rules), for the owner to confirm.**
1. Two ways in, both required by Google Play: in the app (Account > Delete account) and on the web without the app
   (apps/website /delete-account, already live). Both explain exactly what is deleted and what is kept.
2. Confirm twice: a clear screen, then type the business name or "DELETE". Ask an optional "why are you leaving?"
   (one tap, never a guilt trip).
3. Grace period: account is disabled at once and fully deleted after 30 days; signing in again within 30 days
   restores it. Shown with the exact deletion date. (Common practice; the owner can choose 7, 14 or 30 days.)
4. Before deleting: offer a data export (reviews, replies, posts, requests, reports as CSV/PDF) and say plainly
   that a Google Play subscription is not cancelled by deleting the account; link to Play subscriptions (and
   cancel a Razorpay subscription automatically).
5. What is deleted: account, business profile in RevYne, reply settings and templates, review requests and phone
   numbers, QR codes and review-page visits, AI drafts, uploaded files in storage, push tokens, and the stored
   Google tokens (revoked at Google, not just removed).
6. What stays, and why, shown to the user: reviews, replies, posts and photos already on Google (they belong to the
   Google profile); invoices and payment records kept as long as tax law requires (GST), with nothing else attached;
   anonymous totals with no name or contact; a minimal deletion record (date, not the content) for the audit log.
7. Confirmation by email when the grace period starts and when deletion is done.
8. India DPDP Act: deletion on request unless the law requires keeping something; the privacy policy lists the
   retention periods. Admin panel: staff can see the request and its date, never undo a finished deletion, and
   every staff action is logged (ADMIN_PANEL_PLAN.md).
Decided 3 Dec: 30-day grace period; no "pause account".
