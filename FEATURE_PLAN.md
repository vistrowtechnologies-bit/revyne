# RevYne features vs Dhanda: the build list

Written 27 Nov 2026 at the owner's request: every feature RevYne plans, next to what Dhanda does, so the
Browser (web and desktop) and APK (Android) sessions can build them. Sources: `COMPETITOR_STUDY.md`,
`CLONE_SPEC.md`, `ROADMAP.md`. Status comes from the sessions' own reports and checklists (Android statuses from APK's report of 27 Nov, build 2010, "seen" = on the owner's phone with real data); "sample data" means
not yet tested against the owner's real account. Every feature lands in web and Android (feature parity).

Rules that apply to every row: nothing goes public on Google without the owner's confirm; AI output is an
editable draft; no review gating and never ask for 5 stars; no sales calls or bundled promo consent.

## A. Features Dhanda has, and RevYne's version

| # | Feature | Dhanda | RevYne plan | Roadmap | Status (27 Nov) |
|---|---|---|---|---|---|
| A1 | Weekly to-do | Growth Action: 4 tasks with weekly targets (profile, 15 review requests, 5 media, 5 approvals) | Weekly to-do card on Home: reviews to answer, one post idea, one photo, requests; owner can change targets | Spec flow 2 | Web built (sample data); Android built and seen on phone (real data) |
| A2 | Done-for-you weekly posts | AI posters auto-approved 2 h before posting; one went live on the owner's real profile unapproved | One AI post idea a week, festival-aware, owner edits and confirms; never auto-posts | 2.1 | Web and backend built (sample data), migration applied; Android card seen on phone with a real AI draft, prefill seen; nothing posted. gbp-suggestions v1 deployed |
| A3 | Image posters from templates | 15 poster styles filled with brand name, logo, item, phone, address | Poster studio: own templates, real business name and logo, phone off by default, no fake offers | 2.1 | Web built (headless-checked); Android not started |
| A4 | Festival posts by religion | Religious festive posts with toggles (Hindu, Muslim, Christian, Sikh, Jain, Buddhist) | Indian festival calendar with religion toggles, greetings only, owner confirms each | 2.1 | Calendar in backend (lunar dates need checking against a panchang); toggles not built |
| A5 | Post approval flow | Calendar, pending list, Approve / Reject, countdown to auto-post | Pending ideas list, Approve opens the confirm dialog, "Scheduled for" instead of a countdown | Spec flow 3 | Web Home "Next post" card built (sample data); Android card built |
| A6 | AI review replies | Auto-reply ON by default; SEO keywords injected | AI draft per review, owner approves each; no keyword stuffing | existing | Live (built before this work) |
| A7 | Per-rating reply settings | 3-5 stars and 1-2 stars: reply length, language; generic sample reply | Same split, with a realistic sample for the business type and rating | Spec 5 | Web built (Reviews > Reply settings, realistic samples), migration 20261127000000 applied; Android sheet built, save not tried. gbp-reviews v9 deployed; effect of settings on drafts not yet checked |
| A8 | Keyword planner | Keyword list with unverified search volumes, 20 search credits | Keyword advice from Google's real data: which searches you appear for, which your description and posts miss; never invented volumes | 2.2 | Web and backend built (sample data); Android built, only the "Nothing missing" state seen. gbp-keywords v1 deployed |
| A9 | Google Score audit | Score gauge (9% on pitch, 48 to 49% on Home for the same business) | RevYne Google Score with fix-it tasks | existing | Live; nearby comparison not built (A10) |
| A10 | Competitor analysis | Advertised, not shown in the free app | Nearby businesses by category: rating and review count, gap list | 2.3 | Not started (needs Places API and billing) |
| A11 | Photo upload guide | "What to upload" 8 cards, no "what to avoid" | Guide with Google's do and don't rules, minimum counts, size checks before upload | 2.4b | Web built (rules tested); Android not started |
| A12 | Review requests by WhatsApp | Form (phone, country, name, birthday) sent from personal WhatsApp, request log | Same flow without birthday by default, request log, country picker | Spec flow 4 | Web built: 18-country picker, request log with Ask again and delete, 90-day clean-up (sample data), migration 20261127001000 applied; Android picker built, log built but not seen |
| A13 | QR codes with scan counts | Up to 50 QRs, scan counts, review location from a Maps link | QR list with scan counts per QR | Spec 4 | Not built. One link per business, so web shows link visits only (this week, went to Google, total); per-QR scan counts need several QRs and backend work |
| A14 | Assisted review after a scan | 2-3 quick questions then an AI draft for the customer | Already RevYne's review page; Google button for every rating | existing | Live |
| A15 | QR / NFC standee | Standee pairing by printed code (NFC not seen) | Sell a standee with NFC chip + QR; pair by code; scan and tap counts | 3b | Waiting on owner decisions (chip, supplier, price) |
| A16 | Business website | Locked Pro feature ("Create your own website") | Free one-page site from profile data, owner publishes | 2.4c | Not started |
| A17 | Reports | Growth and performance reports, PDF download, data updated daily | Monthly report PDF plus Google performance charts (7/28/90 days) | existing + Home | Monthly PDF live and seen on Android; Home performance card built (sample data) |
| A18 | Profile completion | "Complete your profile" 6 steps with progress bar | Profile completion with progress and next step | Spec 5 | Not built as a step flow. Web has fill counters in Account > Preferences and the Google Score fix-it tasks |
| A19 | Preferences | Business details, hashtags, posting time slot, poster styles, business story | Products, tone, languages, brand colour, founder photo, posting time; no ethnicity targeting | Spec 6 | Web: Account preferences with fill counters built (sample data); Android Account page with fill counts built; new fields not built on either |
| A20 | Hindi UI | One page translates on tap, not saved | Full app language picker: Hindi then 8 more Indian languages, reviewed by native speakers | 2.4 | Not started |
| A21 | Plans and billing | 999/month, 16,000/year, 36,000/3 years; autopay; refunds minus 25% + 3% + 18% | Plans, billing history, plain in-app cancel, terms shown up front | 2.5 | Not started. Web Plan & billing reads the real subscription row (Free plan, paid states ready); no prices or billing yet |
| A22 | Account deletion | Present; keeps contact in DND list | In-app delete that removes data and stored files | 0.2 | Web shows what deletion removes. account-delete v5 deployed; not run on the real account |
| A23 | Notifications | Bell, empty list | Bell with new reviews, messages, post results + push | existing | Live |
| A24 | Help | Only "Talk to Sales" | In-app support ticket + WhatsApp help, no sales line | 1.4 | Not started |
| A25 | Desktop browser app | None | Full desktop web app: white sidebar, two-pane pages from 1100 px | Spec 8 | Browser built steps 1 to 7 plus accessibility and performance passes (sample data); motion (step 8) not started |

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

## D. Needs a decision from the owner before building

| Item | Decision |
|---|---|
| A10 competitor comparison | OK to enable Places API and billing in Google Cloud |
| A15 NFC standee | chip type, supplier, print, price, shipping |
| A16 business website | free or paid; which domain |
| A21 plans | prices; Play Billing alone or with Razorpay |
| A12 birthdays | collect or not (privacy) |
| Video posts | whether to offer short video posts at all (Dhanda sells "viral videos") |
