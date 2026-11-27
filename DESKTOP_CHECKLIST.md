# Desktop browser app: task checklist

Hard rule (owner, 26 Nov 2026): every task is listed here. A box is ticked
**only after it is verified**, and the tick says how and when. "Built" is not
"done". Anything not ticked is still open. Plan details: `DESKTOP_WEB_PLAN.md`.

Legend: `[x]` verified · `[~]` built, verification pending (reason given) · `[ ]` not started

## D0. Make it runnable
- [ ] Owner copies `apps/web-preview/.env.local` into this worktree (secrets; Claude does not handle them)
- [ ] `npm run dev` starts on port 5175 and signs in
- [ ] Every new screen checked at 1440, 1280, 1024 and 390 px

## Carried over (built earlier in this worktree, never seen in a browser)
- [~] Weekly idea card on Home + Create Post prefill (type-checks and builds; needs D0)
- [~] Photo guide + upload checks on the Google screen (12 rule assertions passed; UI needs D0)
- [~] Keyword advice on Stats (10 tests passed; UI needs D0; backend not deployed)
- [~] Poster studio in Create Post (renders checked headless; browser and upload need D0)
- [ ] Photo picker has 7 categories, guide lists 8 (food and drink, common areas, rooms missing in `PHOTO_CATEGORIES`)
- [ ] Check Google's rules for designed images in posts before promoting the poster studio
- [x] `npm run build` icon check passes again: the URL key `'topic'` was flagged as an icon name; added a `// not-an-icon` line marker to `scripts/check-icons.mjs`. Verified 26 Nov: `check-icons` OK (107 icons), `tsc -b` exit 0, `vite build` OK.

## D1. Desktop layouts that use the width
### D1.0 Desktop menu rework (owner: "one menu is big, one is small")
- [x] Problem confirmed on the live app (1440 px, 26 Nov, zoomed screenshot): Get Reviews was a large gradient button, the other four items small plain rows; stats, report, activity, notifications, templates and create post had no menu entry.
- [x] Code: new `components/Sidebar.tsx` + `styles.sidebar.css`; old sidebar markup removed from `App.tsx`. One row style for all 11 items, five labelled groups (Overview, Customers, Google profile, Reports, Settings), business card with Google status at the top, account chip at the bottom, badges for unread private messages and notifications (RevYne tables only, no Google API calls). Phone bottom bar unchanged. Verified 26 Nov: icon check OK, `tsc -b` exit 0, `vite build` OK.
- [x] Seen in a browser (Chrome, 1440 px wide, real component on a temporary test page with sample data; test page deleted after): all 11 items measure 40 px high, 14 px, weight 700; clicking "Monthly report" moved the highlight and set `aria-current`; no overflow at 839 px tall.
- [x] Narrow window hides the menu: seen at 390 px inside a 390 px frame (26 Nov), sidebar `display: none`; at 1024 px it shows.
- [~] Short window (about 700 px tall) scrolls the menu: checked by reading the CSS only (`overflow-y: auto`).
- [~] Badges show real counts when signed in (needs D0)

### D1.1 Reviews: list and reply side by side (>= 1100 px)
- [x] Code: `GoogleInbox` shows list + sticky reply panel when wide; the phone layout keeps the bottom sheet. Reply form shared (`ReplyBody`), same AI-draft and confirm-before-posting rules. Files: `screens/Reviews.tsx`, `lib/useMedia.ts`, `styles.reviews.css`. Verified 26 Nov: `tsc --noEmit` exit 0, `vite build` OK.
- [x] Keyboard: up/down (or j/k) move, R focuses the reply box, Esc closes the panel; ignored while typing or while a dialog is open. Verified by code reading only (see next item).
- [x] Unsaved reply guard: switching review with an edited reply asks "Discard your reply?". Verified by code reading only.
- [~] Seen in a browser at 1440 / 1280 / 1100 / 1024 / 390 px with real reviews (needs D0)
- [~] Keyboard and discard guard tried by hand in a browser (needs D0)
- [~] Posting a reply from the panel works end to end (needs D0 and the owner's OK for a real reply; the linked profile is a real business)
### D1.2 Get Reviews: QR and poster left, WhatsApp and settings right
- [x] Found already two columns on desktop (live app at 1440 px, 26 Nov, screenshot): poster left, WhatsApp right; right column ended halfway down and the link was not shown as text.
- [x] Code: right column on desktop (>= 900 px) adds "Your review link" (link text, copy, open) and "Review page" (products, tone & languages, opens the existing settings sheet, now exported from `Account.tsx`). Phones unchanged (`show-wide`). Verified 26 Nov: icon check OK, `tsc -b` exit 0, `vite build` OK.
- [~] Seen in a browser at 1440 / 1024 / 390 px, copy and open buttons tried, settings sheet opens and saves (needs D0)
### D1.3 Google profile: fields left, Score and tasks pinned right; posts and photos as a grid
- [x] Problem confirmed on the live app (1440 px, 26 Nov): two rows of two columns did not line up, leaving an empty gap under "Google reviews"; posts were one long column.
- [x] Code: `screens/Google.tsx` + new `styles.google.css`. Desktop (>= 1100 px): main column (profile fields, posts, photos) and a sticky right rail (Google Score with tasks, Google stats, reviews). Posts in a 2-column grid with equal-height rows; photos 4 per row, 8 shown. Below 1100 px one column in the old phone order. Verified 26 Nov: icon check OK, `tsc -b` exit 0, `vite build` OK.
- [x] Seen in a browser with sample data (real `GoogleScreen` + `Sidebar` on a temporary test page, cache seeded through the new `prime()` helper in `lib/query.ts`; test pages deleted after). At 1456 px: rail stays 24 px from the top while scrolling, posts 2 columns, photos 4 columns with 8 tiles and "See all 10", no horizontal overflow. Fixed during the check: ragged gaps between post cards (rows now stretch). At 390 px: phone order stats, score, profile, reviews, posts, photos; 3 photos per row (9 tiles); no overflow. At 1024 px: one column with the sidebar shown.
- [~] Seen with real Google data, and edit buttons tried (needs D0; edits to the real profile need the owner's OK)
### D1.4 Account and settings: two-pane layout
- [x] Problem confirmed on the live app (1440 px, 26 Nov): one 680 px column of rows; settings, colours and photo open as phone-style sheets.
- [x] Code: `screens/Account.tsx` + new `styles.account.css`. Desktop (>= 1100 px): section list on the left (Profile, Review page, App colour, Help & legal, Sign out & delete), chosen section on the right; review-page settings and app colours edit in place; sections deep-link as `#/account?section=...`. Shared pieces extracted (`ThemeList`, `BusinessSettingsForm`); the phone list and the Get Reviews settings sheet use the same form. Delete account keeps its confirm dialog. Verified 26 Nov: icon check OK (section ids renamed so they are not icon names), `tsc -b` exit 0, `vite build` OK.
- [x] Seen in a browser with sample data (real `AccountScreen` + `Sidebar` on a temporary test page; deleted after). At 1495 px: all 5 sections switch, highlight and update the address; Review page shows products, tone and 13 languages with Save; picking a colour applies at once without a sheet (set back to Royal after); no horizontal overflow. At 390 and 1024 px: the original single list (12 rows), no overflow.
- [~] Saving review-page settings against the real backend (needs D0)
### D1.5 Notifications: slide-over panel on desktop, page on phone
- [x] Code: `screens/Notifications.tsx` split into a shared `NotificationList`, the phone page and a desktop `NotificationsPanel` (React Aria modal, slides in from the right, 420 px); new `styles.notifications.css`; panel state `notifOpen` in `store.tsx`; panel mounted in `App.tsx`. On desktop (>= 900 px) the bell (`widgets.tsx`) and the sidebar's Notifications item open the panel; phones still open the Notifications page; `#/notifications` still works as a page. Verified 27 Nov: icon check OK, `tsc -b` exit 0, `vite build` OK.
- [x] Seen in a browser with sample data (real panel, bell and sidebar on a temporary test page; deleted after). At 1710 px: sidebar item and bell both open it; badge showed 2 unread; focus moves into the panel; Esc closes; a click outside closes; clicking a notification closes the panel and goes to its screen (`#/reviews?tab=private`); the page under it does not change. Fixed during the check: the panel opened in the middle of the screen (base pop-up style won) and had a violet outline; now flush right, full height, no outline. Error state ("Couldn't load notifications", Try again) also seen, because the test page has no backend. At 390 px: the bell opens the Notifications page (3 items), no overflow.
- [~] Mark one / mark all read against the real backend (needs D0)

## Build order step 1: shared tokens and components (owner: "Shared tokens & components", 27 Nov)
- [x] Mapped CLONE_SPEC sections 2-3 to existing code. Already present and kept: colour tokens and 5 themes (`styles.css`, `theme.ts`), Card, GradientButton, StatusPill, SelectChip, EmptyState, IconTile, Sheet (bottom sheet on phones, centred dialog max 560 px on desktop), ConfirmDialog, KPI cards on Home, skeletons.
- [x] Tokens: new `src/design/tokens.json` (single source for Android: semantic colours, type scale 10/12/15/17/18/20, spacing, sizes 62/40/36/48, radii, breakpoints 900/1100, motion) with the owner's decisions; matching CSS variables added to `:root` in `styles.css` (`--fs-*`, `--h-*`, `--r-*`, `--t-*`, `--ease`, `--warning`, `--link`). Verified 27 Nov: JSON parses; `tsc -b` exit 0; `vite build` OK.
- [x] Components: new `components/kit/` (`index.tsx`, `kit.css`) on React Aria: `FilterChips` (spec 7), `DateFilter` (spec 8), `FillSection` (spec 9), `FieldCard` text and select (spec 10), `SearchPicker` (spec 11). Icon check OK (date filter uses `calendar_month`; `filter_list` is not in the app's icon font).
- [x] Seen and used in Chrome on a temporary gallery page (deleted after), with real clicks and keys: chips select by click and by arrow key, 36 px high, radio-group role; date filter opens anchored, picking closes and updates, Esc closes and returns focus; section expands (`aria-expanded`), "1/5 filled" violet and "15/15 on" green; field edits in place, Esc cancels without change, Enter saves, a failing save keeps the edit open with the error and a disabled save button with spinner; select field saves; picker searches ("mar" -> Marathi, "zzz" -> "No match"), picking closes and applies, first Esc clears the search, second closes. Fixed during the check: doubled focus box in the search field, and no focus colour on its border. At 390 px: chips wrap, no overflow, picker is a full-width bottom sheet.
- [ ] Use the kit in the remaining screens (spec steps 3-6: Reviews, Get Reviews, Google, Account).

## Build order step 2: Home (owner: "Yes, step 2", 27 Nov)
- [x] Compared with the spec: KPI cards (already there), weekly task tracker (Weekly to-do, built in D2), next-post card and Google performance chart (missing; built below). Spec's auto-post countdown replaced by "Scheduled for" (approve-first).
- [x] Code in `screens/Home.tsx` + `styles.home.css`: `GooglePerformance` (profile views with change vs the previous period, line chart, calls / directions / website clicks, kit `DateFilter` with 7 / 28 / 90 days; 28 reuses the KPI data, 7 and 90 are fetched only when picked; chart library stays lazily loaded) and `NextPost` (next pending or publishing scheduled post from RevYne's own table: type, "Scheduled for" date, text, note that the owner approved it and can cancel; "Nothing scheduled" with Create; a red line when a post failed in the last 7 days). Both shown when Google is linked. Verified 27 Nov: icon check OK (`info` used; `error` is not in the font), `tsc -b` exit 0, `vite build` OK (Home 32.6 KB; chart library a separate lazy file).
- [x] Seen in Chrome with sample data (temporary page; deleted after): performance card 420 views, +11 %, chart drawn, totals line; filter to 7 days shows 110 views, -15 %, 7-day chart; 90 days (no sample data) shows "Could not reach Google right now" with Try again while the KPI card stays on 28 days; back to 28 shows 420. Next post shows the scheduled offer with its date and the failed-post line. "Full stats" goes to `#/stats`, "All posts" and the failed line to `#/google`. At 390 px: chart and filter fit inside the card, no overflow.
- [~] Both cards with real Google data (needs D0)
- [x] Singular/plural fix (found by the APK session on Android: "1 website clicks"): new `count()` in `lib/format.ts` ("1 call", "2 calls", Indian digit grouping), used in Home's performance totals and KPI card and the Google page stats card. Verified 27 Nov: 4 Node assertions, icon check OK, `tsc -b` exit 0, `vite build` OK. Not re-checked in a browser (text-only change).

## Build order step 3: Reviews (owner: "Yes, step 3", 27 Nov)
- [x] Compared with the spec (weekly trend, filters, per-rating reply settings). Trend and filters built below. Per-rating reply settings need backend work (new settings columns and a change to the AI reply prompt in `gbp-reviews`, which is not one of this session's functions); asked the owner before building.
- [x] Weekly trend: new pure `lib/reviewTrend.ts` (reviews per week, Monday start, last 8 weeks; when more pages exist, weeks older than the oldest loaded review are left out instead of shown as zero). 13 Node assertions passed (week starts, counts per week, 8-week window, empty, partial pages). Shown as bars inside the purple rating card (`HeroBars`, lazily loaded), labels day/month, hover "Week of 5 Oct".
- [x] Filters: kit `FilterChips` All / Needs reply / Replied with counts, plus a star filter (kit `DateFilter`, now with an `icon` prop: All ratings, 5 to 1 stars); both combine; empty state "No reviews match" for an empty combination. Replaces the old two `SelectChip`s. Verified 27 Nov: icon check OK, `tsc -b` exit 0, `vite build` OK.
- [x] Seen in Chrome with 8 sample reviews (temporary page; deleted after): chips show All 8 / Needs reply 3 / Replied 5; each filter and the 5-star + Needs reply combination return exactly the right reviews; 3-star + Needs reply shows "No reviews match"; chart counts 0,1,1,0,1,1,2,2 match the sample dates; desktop reply panel still beside the list. At 390 px: filters wrap, chart fits, no overflow. Fixed during the check: crowded week labels on phones (now "5/10" style).
- [~] Trend and filters with real reviews (needs D0)
- [x] Owner approved per-rating reply settings (27 Nov, "Yes, build it"). Backend files announced to APK before editing.
- [x] Migration `backend/supabase/migrations/20261127000000_reply_settings.sql`: `businesses.reply_settings jsonb` (default `{}`), validated by `public.valid_reply_settings` (only `high`/`low` groups, `length` in auto/ultra_short/short/medium/long, `language` in same/en/hi/hinglish; CASE-guarded so bad input returns false instead of erroring); owners may update the column (column grant, existing RLS); validator callable by authenticated and service_role only. Applied to revyne-dev on 27 Nov by the APK session (owner's request, in the owner's Chrome, Supabase dashboard SQL editor, one transaction, version inserted into schema_migrations; not via `supabase db push`). APK's read-only check: `businesses.reply_settings` exists, 3 of 3 businesses default `{}`. Not re-checked from this session. Don't edit this file now; a change needs a new migration and a note to APK.
- [x] Prompt: `_shared/reply_prompt.ts` takes `settings`; group by rating (1-2 low; 3-5 and unrated high); length and language rules per group; unknown values fall back. With no settings the prompt is exactly as before. All safety rules (no 5-star asks, no offers or refunds, apologise on negative) stay for every setting. `gbp-reviews/index.ts` reads `reply_settings` and passes it (no action or response change). Verified 27 Nov: `reply_prompt.test.ts` 12 of 12 (7 old + 5 new); all 11 shared test files pass (81 tests); `deno check` on `gbp-reviews` exit 0. Not run against Supabase or OpenAI; not deployed.
- [x] App: `lib/replySettings.ts` (types, normalise, store only non-defaults, fixed example sentences in English / Hindi / Hinglish; 14 Node assertions incl. "no star requests or offers in any example"); `Business.replySettings` + `updateReplySettings` in `lib/api.ts`; `components/ReplySettings.tsx` (lazy, 2.3 KB) opened by a "Reply settings" button on the Google reviews tab: group chips 3-5 / 1-2 stars, live example, length and language chips, Save / Cancel. Verified: icon check OK, `tsc -b` exit 0, `vite build` OK.
- [x] Seen in Chrome (temporary page; deleted after): stored "1-2 stars: Medium" loads as Medium; groups keep separate choices; example changes with length (Very short = 1 sentence) and language (Hindi, Hinglish); save without a backend shows "Could not save..." and keeps the sheet and choices; Cancel closes. At 390 px: bottom sheet full width, scrolls inside, chips wrap, no overflow.
- [~] Saving and AI drafts following the settings, against the real backend (migration applied 27 Nov; still needs D0 and `gbp-reviews` deployed, which needs the CLI; owner's call)
- [ ] Hindi and Hinglish example sentences checked by a native speaker before launch

## Build order step 4: Get Reviews (owner: "Yes, step 4", 27 Nov)
- [x] Compared with the spec (request log, country picker, QR list with scan counts). Built the country picker and link-visit numbers. Separate per-QR counts need several links and backend work; RevYne has one link, so QR scans and link opens are shown together. The request log needs storing customers' names and numbers (privacy decision): asked the owner.
- [x] Country code: new pure `lib/phone.ts` (18 countries, India default; national-number lengths; drops spaces, dashes, a leading 0 and a typed country code; does not cut a national number that starts with the dial digits). 15 Node assertions passed. WhatsApp form: "+91" is now a button opening the kit `SearchPicker` (search by name or code); per-country validation message; `wa.me` gets the full international number.
- [x] "Who used your link" card on desktop Get Reviews: visits this week, went on to Google, visits in total (RevYne's dashboard data, no Google calls); opens Reviews > Visits. Verified 27 Nov: icon check OK, `tsc -b` exit 0, `vite build` OK.
- [x] Seen in Chrome with sample data (temporary page, `window.open` captured instead of opening WhatsApp; deleted after): 9 digits shows "Enter a 10-digit India number." with the button disabled; 10 digits opens `wa.me/919876543210` with the message and the working review link, and the form clears; picker search "emir" finds United Arab Emirates, button shows +971; "050 000 0000" opens `wa.me/971500000000`; visits card shows 4 / 3 / 40 and opens `#/reviews?tab=visits`. At 390 px: country button and number box share a row, no overflow.
- [x] Owner approved a request log (27 Nov, "Yes, build a log"). Retention not specified; default chosen and shown in the app: 90 days. Backend file announced to APK first.
- [x] Migration `20261127001000_review_requests.sql`: `review_requests` (business, optional name up to 80 chars, phone digits 8-15 with country code, ISO country, created_at); owner-only RLS for select / insert / delete (no update); column-limited insert grant; service_role grants; daily pg_cron delete after 90 days; cascades on account deletion. Applied to revyne-dev on 27 Nov by the APK session (same transaction). APK's read-only check: table, 4 policies and the cron job `review-requests-90-day-cleanup` exist. Not re-checked from this session. Don't edit this file now.
- [x] App: `logReviewRequest` / `reviewRequests` (latest 50) / `deleteReviewRequest` in `lib/api.ts`, `useReviewRequests` in `store.tsx`; WhatsApp opens first (inside the click so the browser allows it), then the entry is saved; a failed save says so. "Recent requests" list on Get Reviews (all widths): name or "Customer", number with country code, time, "Ask again", delete with confirmation; note "Only you can see this list. Entries are deleted after 90 days."
- [x] Bug fixed while building: `openWhatsApp` treated any 10-digit number as Indian, so Singapore (65 + 8) and New Zealand numbers would have got a wrong 91 prefix. It now takes `{ international: true }` for full numbers; Indian 10-digit replies to private messages unchanged. 6 Node assertions.
- [x] Seen in Chrome (temporary page; deleted after): two sample entries listed correctly; "Ask again" opens `wa.me/919876500000` with "Namaste Asha!"; Singapore via the picker opens `wa.me/6580000000`; without a backend the save fails with "WhatsApp opened, but this request couldn't be added to your list."; delete asks to confirm and a failed delete keeps the entry with "Could not delete right now." At 390 px: rows and buttons fit, note shown, no overflow. Verified 27 Nov: icon check OK, `tsc -b` exit 0, `vite build` OK.
- [~] Saving, listing and deleting against the real backend, and the 90-day clean-up running (migration applied 27 Nov; needs D0 `.env.local` and a signed-in owner)
- [ ] **owner** "Who used your link" is desktop-only (like the link and review-page cards from D1.2). Show it on phones too?
- [x] Contract sent to APK (27 Nov).

## Build order step 5: Google profile (owner: "Yes, step 5", 27 Nov)
- [x] Opening hours logic in new pure `lib/hours.ts`: `weekRows` (Monday first; "10 am – 7 pm", "Closed", "24 hours", several periods joined) and `openStatus` ("Open now · closes 7 pm", "Closed · opens tomorrow 10 am", "Open 24 hours", "Hours not set"; handles split hours, hours past midnight and holiday overrides). 20 Node assertions passed.
- [x] Profile header (when linked): cover band, logo tile, name, "On Google" pill (not a verified tick, so it doesn't look like Google's own badge), "Open in Google" link from `mapsUri` (new tab), category · city, description clamped with Show more, "Rewrite with AI" and Edit both open the description editor, note that AI writes a draft and nothing changes on Google until the owner confirms. The old gradient card now shows only when Google is not linked.
- [x] Opening hours card: open-now pill, Monday to Sunday rows with today highlighted and closed days muted, holiday hours row. Contact & address card: Phone and Website open their editors; Address (from RevYne's record) and Category are read-only, with "Change your address on Google Maps; Google verifies address changes."
- [x] Seen in Chrome with sample data (temporary page; deleted after), Friday 27 Nov: pill "Open now · closes 7 pm", Fri row highlighted, Sun "Closed"; Open in Google goes to the maps link with `target=_blank`; Show more / Show less works; Rewrite with AI, both Edit buttons, Holiday hours, Phone and Website open "Business description", "Opening hours", "Holiday hours", "Phone number", "Website"; no console errors.
- [x] Fixed while checking: at 390 px the "On Google" pill covered the business name (the name could shrink to nothing); the name now keeps a 200 px minimum and the pill wraps. Read-only Address and Category were disabled buttons (screen readers call them "dimmed"); now plain rows. The two Edit buttons got labels ("Edit description", "Edit opening hours"). Re-checked at 390 px: header, hours and contact fit, no sideways scroll. Verified 27 Nov: icon check OK, `tsc -b` exit 0, `vite build` OK.
- [~] With the real Google profile (hours, holiday hours, `mapsUri`, address): needs `.env.local` and a signed-in owner; not tested against real Google data.
- [x] Contract sent to APK (27 Nov; queued, APK was mid-turn).

## Build order step 6: Account (owner: "Start step 6", 27 Nov)
- [x] Compared with the spec (Preference accordions with fill counters, plan, billing, refund, delete). No payment system exists yet and prices and refund terms are not decided (HANDOFF "Plans and billing"), so nothing about prices or refunds is invented; the plan comes from RevYne's existing `subscriptions` row (client read-only). No migration needed.
- [x] New pure `lib/account.ts`: `planView` (free or no row: "No payment method is on file and nothing is charged. Paid plans aren't available yet."; paid: active with next billing date, confirming, payment failed, cancelled with access-until date, ended; "Manage in Google Play" link only for Play subscriptions, otherwise "contact support"), `reviewPageItems` and `googleItems` fill counters from real data. 16 Node assertions passed.
- [x] App: `mySubscription()` in `lib/api.ts` (RLS returns only the owner's row), `useSubscription` (key `'subscription'`) in `store.tsx`. Profile card pill now shows the real plan name instead of a hard-coded "Free plan".
- [x] Preferences (desktop section and phone list): kit `FillSection` "Review page" (products, languages, tone; x/3 filled; opens the existing save form), "Google profile basics" when linked (description, phone, website, hours, category; x/5 filled; missing ones say "Not added yet"; button to the Google profile page, where edits are made), and "AI reply length & language" opening the per-rating reply settings sheet. Old link `section=review` lands on Preferences; an unknown section falls back to Profile.
- [x] Plan & billing section (desktop) and card (phone) from `planView`.
- [x] Delete: "Sign out & delete" lists what deletion removes, matching the `account-delete` function and table cascades, and says reviews, posts and photos already on Google stay on Google. The confirm dialog text says the same; focus starts on Cancel.
- [x] Seen in Chrome with sample data (temporary page; deleted after): counters 2/3 (no languages) and 4/5 (no phone, shown "Not added yet"); accordions open; reply settings sheet opens and closes; free plan text; Pro plan active shows "Next billing date: 27 Dec 2026." and Manage in Google Play (new tab); payment failed shows its message; delete list and dialog text shown, dialog cancelled (nothing deleted); 390 px and 1024 px: no sideways scroll; no console errors. Verified 27 Nov: icon check OK (`workspace_premium` not in the font, `stars` used), `tsc -b` exit 0, `vite build` OK.
- [~] With real data (the owner's subscriptions row, real Google profile): needs `.env.local` and a signed-in owner; not tested.
- [ ] **owner** Prices, refund terms and the payment provider (Play Billing alone or with Razorpay). Until then the Plan section shows only the real plan row; no refund page is built.
- [x] Contract sent to APK (27 Nov).

## D2. Desktop helpers
- [x] Owner decisions (27 Nov, "Keep current, start D2"): keep the white menu, the tint + left-bar active style, and breakpoints 900 / 1100 px. Passed to the APK and "Revyne" sessions.
- [x] Weekly to-do card on Home: logic in new `lib/weekly.ts` (pure), card `ThisWeek` in `screens/Home.tsx`, styles in new `styles.home.css`. Tasks: reply to Google reviews, post on Google, add a photo, answer private messages, ask customers for reviews (not linked: a "Connect your Google profile" task instead). Built only from data Home already loads (dashboard numbers, RevYne's activity log, Google reviews): no extra Google calls, no invented targets; "done" means the real number says so in the last 7 days. Verified 27 Nov: 15 Node assertions on the logic (all done, none done, activity older than 7 days ignored, scheduling counts as posting, loading state, not linked); icon check OK; `tsc -b` exit 0; `vite build` OK.
- [x] Weekly to-do seen in a browser with sample data (real `HomeScreen` + `Sidebar` on a temporary test page; deleted after). At 1495 px: top of the right column, "2 of 5 done", bar at 40%, row texts and buttons right for the sample; a photo added 12 days ago correctly not counted; Reply, Add and Open go to `#/reviews?tab=google`, `#/google`, `#/reviews?tab=private`. Fixed during the check: renamed from "This week" because the purple card beside it is also labelled "This week". At 390 and 1024 px: 5 rows, no overflow; it sits below the main column there.
- [~] Weekly to-do with real data (needs D0)
- [x] Owner asked (27 Nov, "Yes, move it up") to move the card higher on phones. Now first in every one-column layout (phones and up to 1150 px), right after the KPI cards and above the purple "This week" card; top of the right column above 1150 px (matches the `.home-grid` breakpoint). Rendered in both places, shown once by CSS (same cached data, no extra calls). Verified 27 Nov: icon check OK, `tsc -b` exit 0, `vite build` OK; in Chrome with sample data at 390 and 1024 px the card starts right under the KPIs (390: KPIs end 496 px, card 552, purple card 1017) with 5 visible rows; at 1710 px 5 visible rows (10 in the page, half hidden) inside the right column; no overflow.
- [ ] Content calendar (month view) with drag to reschedule
- [ ] Safe bulk actions (mark messages read, delete templates; no bulk Google replies)

## D3. Polish and checks
- [ ] Shared motion tokens (hover, press, panel open and close, page change) with reduced motion respected
- [ ] Accessibility pass (focus rings, keyboard order, contrast)
- [ ] Performance check (heavy screens stay lazy)

## CLONE_SPEC.md section 8 vs what is built (compared 27 Nov, from reading the spec and the code)
Matches already (no work): reply panel beside the review list (D1.1); two-column settings with a sticky
section list (D1.4); sheets show as centred pop-ups of at most 560 px on desktop (existing `.sheet-modal`);
KPI cards 4 in a row (existing `.stat-grid.four`).

Differences. Items marked **owner** need a decision before building; the rest are planned work.
- [ ] **owner** Breakpoints: spec says phone < 768, collapsed icon sidebar 768-1279, full sidebar + right rail >= 1280. Built: phone < 900, full sidebar >= 900, two-pane pages >= 1100. No collapsed icon sidebar yet.
- [ ] **owner** Sidebar chrome colour: spec suggests Dhanda-style navy chrome; RevYne's sidebar is white with violet accents. Spec section 2.1 itself says keep RevYne's own palette, so the default is to keep it.
- [ ] **owner** Active menu item: spec says brand-gradient pill; built is a light tint plus a left bar, chosen after the owner's "one menu is big, one is small" complaint. A gradient pill of the same size as the other rows would stay uniform.
- [ ] Sidebar entries the spec lists that do not exist yet: review requests log, QR and standees, separate Posts / Photos / Keywords pages, Plan and billing. Each needs its screen first (D2 or later).
- [ ] Page-header primary action (spec: the phone's floating pill becomes a top-right button such as "Request review"). Not built.
- [ ] "This week" right-rail card with the four tasks always visible (spec's version of Growth Action). This is D2 "weekly checklist on Home"; build it as a right-rail card.
- [ ] Post lists: spec says 3 columns of poster cards; built 2 columns on the Google page (main column is 681 px at 1456 px wide, too narrow for 3). Revisit with the posts page.
- [ ] Charts side by side on desktop (Stats page): not checked yet.
- [ ] Field cards with edit / cancel / save in place (spec component 10): settings use one Save button per form instead.
- [ ] Content width: spec max 1200 px and 24-32 px gutters; built 1240 px (Reviews, Google), 1040 px (Account), 1080 px elsewhere, 40-48 px padding. Align in D3.
- [ ] Motion (spec section 7): unknown until the owner's screen recording; D3.

## Coordination
- [x] Task split with the APK session agreed (26 Nov; it confirmed after the owner told it directly)
- [x] `TASK_SPLIT.md` confirmed by the owner in this chat (27 Nov, "Yes, confirm split"), with additions for this session: `apps/website`, `apps/review-web`, the `account-delete` storage clean-up, and `DESKTOP_WEB_PLAN.md`. Told the "Revyne" and APK sessions.
- [x] API contracts for weekly idea, keyword advice, photo rules and posters sent to APK (26 Nov; read from code)
- [ ] Owner decides whether to commit the roadmap-fixes work so APK can branch from it

## Release (owner's call; nothing done without the owner's word)
- [ ] Commit
- [x] Migrations `20261126000000_post_suggestions`, `20261127000000_reply_settings`, `20261127001000_review_requests` applied to revyne-dev (27 Nov). Applied by the APK session in the owner's Chrome at the owner's request ("use my chrome and do that"), pasted into the Supabase dashboard SQL editor as one transaction, with the three versions inserted into supabase_migrations.schema_migrations. Not run with `supabase db push` or any CLI. APK then checked the result with a read-only query.
- [ ] Deploy edge functions `gbp-suggestions`, `gbp-keywords`, `gbp-reviews` (reads reply_settings), `account-delete` (needs the Supabase CLI)
- [ ] Deploy the web app
