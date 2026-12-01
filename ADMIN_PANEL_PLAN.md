# RevYne admin panel: plan

Written 1 Dec 2026 at the owner's request. Planning only: no code, schema, deploy or commit came with it.

**Read first:** `HANDOFF.md`, `CLAUDE.md`, `FEATURE_PLAN.md`, `ROADMAP.md`,
`COMPETITOR_STUDY.md`, `MATCH_CHECKLIST.md`, `backend/README.md`, all 24 files in
`backend/supabase/migrations/` (up to `20261201000200_whatsapp_alerts.sql`) and the
edge functions in `backend/supabase/functions/`.

**Code read for Part 1** (read-only, 1 Dec 2026):

| Code | Where | State when read |
|---|---|---|
| Web app | `apps/web-preview/src` in `Revyen-worktrees/roadmap-fixes` | HEAD `6302b78`, branch `claude/web-next` |
| Backend | `backend/supabase/functions` and `migrations` in `Revyen-worktrees/roadmap-fixes` | Same branch |
| Customer review page | `apps/review-web` in `Revyen-worktrees/roadmap-fixes` | Same branch |
| Android app | `apps/mobile/lib` in `Revyen-worktrees/mobile` | Branch `claude/mobile`, HEAD `332262d`, **plus uncommitted edits** in `features/account/*` and `activity_screen.dart` |

Android statuses describe that working tree and may change before APK commits.

**How this plan is laid out:**

- **Part 1:** the verified feature inventory.
- **Part 2:** the tracking matrix (what the admin panel shows for every feature).
- **Part 3:** the admin panel plan (sections 1 to 11; areas 4.12 to 4.23 and section 11
  were **added on 1 Dec 2026** after the owner asked "are you sure we only need this?").

**How to read this plan:**

- Real tables and columns are named as they are in the migrations.
- Anything that doesn't exist yet is marked **(new)**.
- Policy and legal points I couldn't check against a primary source today are marked
  **verify**. They are collected in section 9.

**House rules this plan keeps:**

- The admin panel has **no Google write path at all.** Staff never reply, post, upload or
  edit a profile on Google, and never act as an owner. Anything that goes public on Google
  stays the owner's own action, with its confirm step.
- No review gating. Nothing staff send (broadcasts, templates, campaigns) asks for five
  stars or offers an incentive for a review.
- AI output is always an editable draft. That includes AI help for staff, such as
  suggested ticket replies.
- Schema changes only through new files in `backend/supabase/migrations/`, following the
  RLS and grant rules in `backend/README.md`.
- No secrets in this doc. Secret names appear only where a design needs them.

---

# Part 1: Verified feature inventory

**How it was made:**

- Each row comes from reading the code itself: the screen or component, the API call
  (`lib/api.ts`, the Dart repositories), the edge function's `action` and the migration.
- FEATURE_PLAN.md and MATCH_CHECKLIST.md were used only to cross-check. Where they
  disagree with the code, the code wins and the row says so.
- "Not found" means I searched for it and it isn't in that codebase.

**Path prefixes:**

- Web paths are under `apps/web-preview/src/`.
- Android paths are under `apps/mobile/lib/`.
- Functions are under `backend/supabase/functions/`.

**Status values:**

- **Both:** built on web and Android.
- **Web only** or **Android only.**
- **Backend only:** no screen in either app.

"Built" means the code exists. This inventory does not test the features: Revyne's
MATCH_CHECKLIST records what was seen on screen.

## P1.1 Account, sign-in and settings

| # | Feature | Web | Android | Backend | Writes | Reads | Status |
|---|---|---|---|---|---|---|---|
| F01 | Google sign-in | `screens/SignIn.tsx` (Supabase OAuth, PKCE) | `features/auth/sign_in_screen.dart`, `auth_repository.dart` | Supabase Auth; trigger `handle_new_user()` | `auth.users`; `profiles` (`full_name`, `email`, `avatar_url`); `subscriptions` row (`plan` `free`) | n/a | Both |
| F02 | Connect Google profile (onboarding) | `screens/Onboarding.tsx`; `lib/api.ts` `exchangeCode`, `gbpLocations`, `claimLocation` | `features/onboarding/*`, `features/gbp/gbp_repository.dart` | `gbp-connect` actions `exchange`, `locations`, `claim` | `gbp_connections` (encrypted tokens, `google_email`, `scope`); `businesses` (`gbp_account`, `gbp_location`, `verified_at`, name, category, city…) | Google account and location list (live) | Both. `claim` returns `already_has_business` when the owner already has one, so **one business per owner is enforced in code** today |
| F03 | Onboarding preferences (products, review languages, tone) | `screens/Onboarding.tsx`, `api.ts` `updatePreferences` | onboarding steps, `features/business/business_repository.dart:34` | n/a | `businesses.products`, `review_languages`, `reply_tone` | n/a | Both |
| F04 | Reconnect Google when access expires | `components/ReconnectGoogle.tsx` | `features/home/google_reconnect_banner.dart` | `gbp-*` functions return status `reconnect`; `gbp-connect` `exchange` again | `gbp_connections` (replaced) | n/a | Both |
| F05 | Sign out | `Sidebar.tsx`, `PhoneMenu.tsx`, `Account.tsx`, `Onboarding.tsx` | `features/account/account_screen.dart` | Supabase Auth | n/a | n/a | Both |
| F06 | Delete account | `screens/Account.tsx` → `api.ts` `deleteAccount` | `features/account/account_screen.dart` (`invoke('account-delete')`) | `account-delete` | Revokes the Google token, deletes storage files in `gbp-media` and `avatars`, deletes the user (cascade) | `gbp_connections`, `businesses` | Both |
| F07 | Profile photo (own or Google's) | `api.ts` `setProfilePhoto`, `myPhotoUrl` | `features/profile/user_avatar.dart` | Storage bucket `avatars` | `profiles.avatar_url`, `avatars/<user_id>/…` | `profiles.avatar_url` | Both |
| F08 | Colour theme (5 palettes) | `theme.ts` (localStorage) | `core/theme/palettes.dart` (shared_preferences) | n/a | **Device only** | n/a | Both |
| F09 | App language: English or Hindi (beta) | `i18n/index.ts` (localStorage `revyne.lang`), picker in `screens/Account.tsx:266` | `core/i18n/app_language.dart` (shared_preferences `app_language`) | n/a | **Device only.** `profiles.app_language` exists in the schema but **neither app reads or writes it** | n/a | Both |
| F10 | My plan (free plan, no prices) | `screens/Account.tsx`, `api.ts` `mySubscription` | `features/account/plan_screen.dart`, `subscription_provider.dart` | n/a | n/a | `subscriptions` (`plan`, `status`, `current_period_end`, `provider`) | Both |
| F11 | Help and contact | `components/HelpSheet.tsx` (`mailto:`; WhatsApp only if `SUPPORT_WHATSAPP` is set in `lib/appLinks.ts`) | `features/account/help_screen.dart` (`mailto:`) | n/a | **Nothing**: the owner's email app sends it | n/a | Both |
| F12 | Activity log | `screens/Activity.tsx`, `api.ts` `activity` | `features/activity/activity_screen.dart` | n/a | n/a | `owner_actions` | Both |
| F13 | Notifications list (bell) | `screens/Notifications.tsx` | `features/notifications/notifications_screen.dart` | written by `_shared/fcm.ts` `notifyUser` | `notifications.read_at`; delete | `notifications` | Both |
| F14 | Push notifications | **Not found** (no `device_tokens` code on web) | `features/notifications/push_service.dart`, `push_prompt.dart`, `alert_notifier.dart` | `_shared/fcm.ts`; sent by `gbp-review-watch`, `gbp-scheduler`, `review-page` | `device_tokens` (`token`, `platform`) | n/a | Android only |
| F15 | WhatsApp alerts to the owner (A28) | **Not found** | **Not found** | migration `20261201000200_whatsapp_alerts.sql`; `_shared/whatsapp.ts`, `whatsapp_rules.ts`, `whatsapp_notify.ts`; called from `gbp-review-watch` (`new_review`), `review-page` (`private_feedback`), `gbp-scheduler` (`failed_post` or `google_reconnect_needed`) | `whatsapp_alert_log` (`kind`, `status`, `error`) | `businesses.whatsapp_alert_phone`, `whatsapp_alerts_enabled`, `whatsapp_alerts_consent_at` | Backend only. The migration header says it is not applied until the owner says so; whether it is applied on revyne-dev was not checked |
| F16 | Preferences page (products, tone, review languages, posting time) | `components/Preferences.tsx`, `lib/postingTimeStore.ts` → `api.ts` `updateRhythm` | `features/account/preferences_screen.dart`, `posting_time.dart`, `business_repository.dart:68` | n/a | `businesses.products`, `reply_tone`, `review_languages`, `posting_time` (both apps also keep a device copy) | same | Both |
| F17 | Festival posts: religion switches | `components/FestivalPosts.tsx`, `lib/festivalReligions.ts` | `features/account/festival_religions.dart` | read by `gbp-suggestions` | `businesses.festival_religions` (plus a device copy) | same | Both |

## P1.2 Home

| # | Feature | Web | Android | Backend | Writes | Reads | Status |
|---|---|---|---|---|---|---|---|
| F18 | Dashboard figures and 7-day chart | `screens/Home.tsx`, `api.ts` `dashboardStats` | `features/home/dashboard.dart`, `performance_card.dart` | RPC `get_dashboard_stats`; `gbp-insights` for the Google chart | n/a | `review_sessions`, `private_feedback`; Google performance (live) | Both |
| F19 | Weekly to-do and targets | `screens/Home.tsx`, `lib/weekly.ts`, `lib/weeklyTargets.ts`, `components/WeeklyTargets.tsx` | `features/home/weekly.dart`, `weekly_card.dart`, `weekly_sheet.dart`, `weekly_targets.dart` | n/a | `businesses.weekly_targets` (plus a device copy) | `owner_actions`, `review_requests`, live reviews waiting | Both |
| F20 | "This week" strip, hide for the week | `screens/Home.tsx:446` (localStorage `weekStripHidden`) | `features/home/progress_strip.dart` (shared_preferences) | n/a | **Device only** | n/a | Both |
| F21 | Weekly AI post idea | `components/WeeklyIdea.tsx`, `api.ts` `currentSuggestion`, `anotherSuggestion`, `dismissSuggestion`, `markSuggestionUsed`, `suggestionHistory` | `features/home/weekly_idea.dart`, `weekly_idea_card.dart`, `features/posts/post_data.dart` | `gbp-suggestions` actions `current`, `another`, `dismiss`, `used`, `list` | `post_suggestions` (`status`, `refresh_count`, `topic`, `kind`, `festival`); `owner_actions.kind = 'suggestion_generated'` | `businesses.festival_religions`, `products` | Both |
| F22 | Next scheduled post card (Edit, Cancel) | `screens/Home.tsx` | `features/home/next_post_card.dart` | `gbp-content` `schedule_cancel` | see F36 | `scheduled_posts`; signed link from `gbp-media` | Both |
| F23 | Profile completion steps | `components/ProfileSteps.tsx`, `lib/profileSteps.ts` | `features/home/profile_completion*.dart` | `gbp-profile` `get` | n/a | Google profile (live) | Both |

## P1.3 Reviews and private messages

| # | Feature | Web | Android | Backend | Writes | Reads | Status |
|---|---|---|---|---|---|---|---|
| F24 | Google reviews inbox (live), carousel, filters | `screens/Reviews.tsx`, `lib/reviewTrend.ts` | `features/google_reviews/google_reviews_inbox.dart`, `review_carousel.dart`, `review_trend.dart` | `gbp-reviews` `list` | **Nothing stored** (read live) | Google reviews | Both |
| F25 | AI reply draft | `Reviews.tsx`, `api.ts` `draftReply` | `features/google_reviews/reply_sheet.dart` | `gbp-reviews` `draft` (60 a day per business, `DRAFTS_PER_DAY`) | `owner_actions.kind = 'reply_draft'` (`review_id`) | `businesses.reply_settings`, `reply_tone` | Both |
| F26 | Post or delete a reply (confirm first) | `api.ts` `postReply`, `deleteReply` | `reply_sheet.dart` | `gbp-reviews` `reply`, `unreply` | `owner_actions` `reply_posted`, `reply_deleted` | n/a | Both |
| F27 | Reply templates (incl. starter set) | `screens/Templates.tsx`, `api.ts` `templates`, `saveTemplate`, `deleteTemplate`, `addStarterTemplates` | `features/templates/reply_templates.dart` | n/a | `reply_templates` | `reply_templates` | Both |
| F28 | Reply settings per rating, reply languages | `components/ReplySettings.tsx`, `lib/replySettings.ts` | `features/google_reviews/reply_settings.dart`, `reply_settings_sheet.dart`, `language_picker_sheet.dart`, `reply_samples.dart` | read by `gbp-reviews` | `businesses.reply_settings` | same | Both |
| F29 | Private messages inbox (read, delete, call or WhatsApp back) | `screens/Reviews.tsx` (Private tab), `api.ts` `feedback`, `markFeedbackRead`, `deleteFeedback` | `features/reviews/reviews_screen.dart`, `reviews_repository.dart` | n/a | `private_feedback.read_at`; delete | `private_feedback` | Both. Call or WhatsApp back opens `tel:` or `wa.me` and records nothing |
| F30 | Review-page visits list | `screens/Reviews.tsx` (Visits), `api.ts` `visits` | `features/reviews/reviews_repository.dart` | n/a | n/a | `review_sessions` | Both |

## P1.4 Get Reviews

| # | Feature | Web | Android | Backend | Writes | Reads | Status |
|---|---|---|---|---|---|---|---|
| F31 | Review link: copy, share, open | `screens/GetReviews.tsx`, `lib/options.ts` (share sheet or clipboard) | `features/get_reviews/review_link_card.dart` | n/a | **Nothing** | `businesses.public_slug` | Both |
| F32 | QR poster PDF (A5, A4) | `lib/pdf.ts:83` (`revyne-poster-<size>.pdf`) | `features/get_reviews/poster_pdf.dart` | n/a | **Nothing** | n/a | Both |
| F33 | Several QR codes with scan counts | `components/QrCodes.tsx`, `api.ts` `listReviewQrs`, `addReviewQr`, `renameReviewQr`, `deleteReviewQr` | `features/get_reviews/qr_codes_section.dart`, `qr_codes_repository.dart` | RPC `review_qr_stats`; `review-page` sets `qr_code_id` | `review_qr_codes` | `review_qr_codes`, `review_sessions.qr_code_id` | Both |
| F34 | WhatsApp review request with request log | `screens/GetReviews.tsx`, `lib/phone.ts`, `lib/options.ts` (`wa.me`), `api.ts` `logReviewRequest`, `reviewRequests`, `deleteReviewRequest` | `features/get_reviews/review_requests_list.dart`, `review_requests_repository.dart`, `country_picker.dart`, `phone.dart` | cron `review-requests-90-day-cleanup` | `review_requests` (`customer_name`, `phone`, `country`) | same | Both. A row means WhatsApp was opened, not that a message was sent |

## P1.5 Posts and photos

| # | Feature | Web | Android | Backend | Writes | Reads | Status |
|---|---|---|---|---|---|---|---|
| F35 | Posts list with filters | `screens/Posts.tsx`, `lib/postsFilter.ts` | `features/posts/posts_screen.dart`, `post_filters.dart`, `post_cards.dart` | `gbp-content` `posts` | n/a | Google posts (live), `scheduled_posts` | Both |
| F36 | Create post (AI text, photo, button), post now or schedule | `screens/CreatePost.tsx`, `api.ts` `draftPost`, `createPost`, `schedulePost`, `uploadMedia` | `features/google_content/create_post_screen.dart`, `content_repository.dart` | `gbp-content` `post_draft`, `post_create`, `post_schedule` | `owner_actions` `post_draft`, `post_created`, `post_scheduled`; `scheduled_posts`; `gbp-media` file | n/a | Both |
| F37 | Scheduled post: cancel, retry; publishing by cron | `Posts.tsx`, `Home.tsx`, `api.ts` `cancelScheduled`, `retryScheduled` | `features/posts/post_detail_screen.dart`, `post_data.dart` | `gbp-content` `schedule_cancel`, `schedule_retry`; `gbp-scheduler` (cron every 5 min) | `scheduled_posts.status`, `error`, `google_name`, `published_at`; `owner_actions` `post_schedule_cancelled`, and `post_created` when published; `notifications` (`post`) and push on failure; WhatsApp `failed_post` (F15) | n/a | Both. A retry is logged as `owner_actions.kind = 'post_scheduled'` (`gbp-content` `schedule_retry`), so it looks like a new schedule and can't be told apart from one |
| F38 | Delete a post | `api.ts` `deletePost` | `post_detail_screen.dart` | `gbp-content` `post_delete` | `owner_actions.kind = 'post_deleted'` | n/a | Both |
| F39 | Poster studio (image from an idea) | `components/PosterStudio.tsx`, `lib/posters/*` | `features/poster/poster_studio_screen.dart`, `poster_templates.dart`, `poster_renderer.dart` | n/a | **Nothing** until the image is used in a post (then F36) | `businesses` name and city | Both |
| F40 | Photos by category | `screens/Photos.tsx`, `lib/photoCategories.ts` | `features/photos/photos_screen.dart`, `photo_widgets.dart`, `photo_categories.dart` | `gbp-content` `photos` | n/a | Google photos (live) | Both |
| F41 | Add or delete a photo, with upload checks | `Photos.tsx`, `lib/photoRules.ts`, `api.ts` `uploadMedia`, `addPhoto`, `deletePhoto` | `features/photos/add_photo_sheet.dart`, `features/google_content/photo_screens.dart`, `photo_rules.dart` | `gbp-content` `photo_add`, `photo_delete` | `owner_actions` `photo_added`, `photo_deleted`; `gbp-media` file | n/a | Both |
| F42 | Photo guide ("What to upload") | `components/PhotoGuide.tsx` | `features/google_content/photo_guide_sheet.dart` | n/a | **Nothing** | n/a | Both |

## P1.6 Google profile, stats and reports

| # | Feature | Web | Android | Backend | Writes | Reads | Status |
|---|---|---|---|---|---|---|---|
| F43 | Manage Google Profile and Google Score | `screens/Google.tsx`, `lib/scoreText.ts` | `features/google_profile/google_profile_screen.dart`, `profile_panel.dart`, `business_logo.dart` | `gbp-profile` `get` | **Nothing** | Google profile (live) | Both |
| F44 | Edit description, hours, holiday hours, phone, website (confirm first) | `screens/Editors.tsx`, `lib/hours.ts`, `api.ts` `updateProfile` | `features/google_profile/profile_editors.dart`, `hours.dart` | `gbp-profile` `update` | `owner_actions.kind = 'profile_edit'` (`detail` = field name) | n/a | Both |
| F45 | AI description draft | `api.ts` `draftDescription` | `profile_editors.dart` | `gbp-profile` `draft_description` (daily cap) | `owner_actions.kind = 'description_draft'` | n/a | Both |
| F46 | "Google changed your profile": keep or accept | `api.ts` `googleChanges` | `features/google_profile/google_changes_sheet.dart` | `gbp-profile` `google_changes` (read); accepting uses `update` | Viewing: nothing. Accepting: `profile_edit` | Google profile (live) | Both |
| F47 | Google stats (7, 28, 90 days or custom range) | `screens/Stats.tsx`, `screens/RangeCalendar.tsx`, `api.ts` `insights` | `features/insights/insights_screen.dart`, `insights_repository.dart` | `gbp-insights` | **Nothing** | Google performance (live) | Both |
| F48 | Keyword advice | `screens/Keywords.tsx`, `components/KeywordAdvice.tsx`, `lib/api_keywords.ts` | `features/insights/keywords_screen.dart`, `keyword_advice.dart` | `gbp-keywords` | **Nothing** | Google keywords, description and posts (live) | Both |
| F49 | Monthly report and PDF | `screens/Report.tsx`, `lib/pdf.ts:170`, `api.ts` `monthlyReport` | `features/reports/report_screen.dart`, `report_pdf.dart` (share sheet), `report_kpis.dart` | `gbp-report` `get` | **Nothing** | `review_sessions`, `private_feedback`, Google performance (live) | Both |

## P1.7 Customer page, background jobs, web-only parts

| # | Feature | Where | Backend | Writes | Reads | Status |
|---|---|---|---|---|---|---|
| F50 | Customer review page `/r/<slug>`: rate, highlights, AI draft, copy and post on Google, private message | `apps/review-web/app.js` (synced into `apps/website`) | RPC `get_review_page`; `review-page` actions `draft`, `event` (`copied`, `opened_google`), `feedback` | `review_sessions` (`rating`, `highlights`, `customer_words`, `language`, `draft`, `drafts_generated`, `copied_at`, `opened_google_at`, `visitor_hash`, `qr_code_id`); `private_feedback`; `notifications` (`message`) and push; WhatsApp `private_feedback` (F15) | `businesses` public fields | Live. **Just opening the page is not recorded**: a `review_sessions` row starts only at a draft, a copy or a private message, so "visits" undercount real page opens |
| F51 | New-review alerts | cron `gbp-review-watch` every 10 min | `gbp-review-watch` | `businesses.review_watch_at`; `notifications` (`review`) and push; WhatsApp `new_review` (F15) | Google reviews (live) | Backend only |
| F52 | Clean-up jobs | crons `notifications-30-day-cleanup`, `review-requests-90-day-cleanup` | n/a | deletes rows | n/a | Backend only |
| F53 | How-to video per screen | Web `components/HowToPlayer.tsx`, `lib/howto.ts` (`HOWTO_VIDEOS` is empty; "Don't show again" is kept in localStorage). Android: **not found** (only i18n strings) | n/a | **Device only** | n/a | Web only, no videos configured |
| F54 | "Use the Android app" notice for phones on the web | Web `components/PhoneNotice.tsx`, `lib/device.ts` (`mailto:` when there's no app link) | n/a | **Nothing** | n/a | Web only |
| F55 | Side drawer navigation | Web `components/Sidebar.tsx`, `PhoneMenu.tsx`; Android `features/shell/app_drawer.dart` | n/a | n/a | n/a | Both (navigation only, no data) |

**Not inventoried:**

- **Sample-data demo:** `demo/`, `demo.html`. It's for screenshots, not tenants.
- **Static website pages** in `apps/website` (home, pricing, about, privacy, terms,
  delete-account). They write no data, except the review page, which is F50.

**Differences from the docs, found in code:**

- **Language (F09):** `profiles.app_language` is unused. The language lives on the device
  in both apps.
- **WhatsApp alerts (F15):** code exists in the backend, but neither app has a screen to
  switch them on.
- **Push (F14):** Android only.
- **How-to videos (F53):** web only, and there are no videos yet.
- **One business per owner (F02):** enforced in `gbp-connect` `claim`, not only assumed by
  the apps.

---

# Part 2: Tracking matrix

**What it is:** one row per feature. Each row names:

- what the admin panel shows or counts for that feature, per tenant;
- where the number comes from;
- whether that data exists today.

**What the status values mean:**

- **Exists:** the data is already written today.
- **Exists (partial):** some of it is written; the note says what's missing.
- **New event needed:** nothing is written today. The row proposes an event.

## P2.1 The event log this needs: `app_events` (new)

Many features write nothing (PDF downloads, link shares, stats and keyword checks,
language, theme, help, how-to videos), so one small event table covers them.

**Columns:** `id`, `at`, `user_id`, `business_id`, `source` (`web`, `android`, `server`),
`app_version`, `event`, `props jsonb`.

**What goes in `props`:**

- No personal data: no phone numbers, no message or review text, no customer names.
- Only things like `{"size": "A4"}`, `{"range_days": 28}` or `{"field": "regularHours"}`.

**How it's written:**

- **Server events:** edge functions write them with the service role. These are the reads
  that already go through a function: stats, keywords, report, profile, Google changes,
  photos and posts lists.
- **Client-only events:** the apps write them through an RPC `log_app_event(event, props)`
  (new, security definer). It:
  - accepts only event names that are enabled in `app_event_types` (below);
  - sets `user_id` from `auth.uid()` and `business_id` from the owner's business;
  - enforces each event's own daily cap (`max_per_day`), plus a high overall ceiling per
    user as a safety net (for example 500 a day). Over the cap, the call is dropped
    silently: logging must never show an error to the owner.
- **Preference changes:** a trigger on `businesses` (new) writes `setting_changed`. It
  records the column name, plus the new value only for non-personal columns:
  - with value: `reply_tone`, `review_languages`, `reply_settings`, `weekly_targets`,
    `posting_time`, `festival_religions`, `whatsapp_alerts_enabled`;
  - name only: `products`;
  - **never** `whatsapp_alert_phone`.

  Today only the current value is kept, with no history.

**The event list is data, not code: `app_event_types` (new).**

- **Problem:** with a hard-coded allowlist, every new event name would need a migration.
- **Table:** `app_event_types`: `name` (primary key), `description`, `source`
  (`client`, `server`, `both`), `enabled` (bool), `max_per_day` (per user), `props_schema`
  (the allowed prop keys, so nothing else is stored), `retention_days` (default 395),
  `updated_by`, `updated_at`.
- **Who edits it:** staff edit it from a "Tracking" page in the admin panel through
  `admin-api`, and every change is an audit row. Who may edit: ops_admin and super_admin.
- **Security:** RLS on, no client grants, `service_role` only. Apps never read the table
  directly. The `log_app_event()` RPC (security definer) reads it to check `enabled`,
  `max_per_day` and the allowed prop keys. The server-side `logEvent()` helper in
  `_shared/` checks the same table, cached for about a minute so a toggle takes effect
  quickly without a query per event.
- **Seeding:** the first migration inserts every event named in the matrix below, so the
  panel starts complete. Adding a genuinely new kind of event still needs app code, but
  turning one off, or changing its cap, needs no release.
- **Kill switch:** a disabled event costs one cheap check and writes nothing, so staff can
  stop a noisy event at once.

**Keep events coarse: actions, not screen views.**

- **Rule:** log things an owner did or that the system did (a report downloaded, a
  poster made, a check run, a setting changed). Do **not** log every screen view.
- **Why:** a user opens many screens a day. Screen views would hit any per-user cap, bury
  the useful events, and cost storage for little insight.
- **What replaces screen views:**
  - `app_opened` once a day per device. The apps' own session start gives "active today".
  - Features that already log an action (replies, posts, photos, edits) need no view event.
  - Where a view is the only signal (for example "report opened"), it is capped low (1 to
    5 a day per user) in `app_event_types`.
- **In the matrix:** every `*_viewed` and `*_opened` event below (for example `home_viewed`,
  `posts_viewed`, `reviews_viewed`, `stats_viewed`, `activity_viewed`, `profile_viewed`,
  `nav_opened`) is **optional, low priority and capped at 1 to 5 a day**. They ship
  disabled by default and staff switch on only the ones they actually use. Action events
  (downloads, checks, deletes, taps that start something) get caps of about 20 to 100 a
  day.

**Privacy wording needed.** Usage logging is personal data processing. See 4.10: the
privacy policy must say what is logged, why and for how long, before any of this ships.

**Why `owner_actions` isn't used for this:** the owner's Activity log shows those rows, so
read events would clutter it.

**Retention and access:** keep 13 months (or the event's `retention_days`). RLS on, no client select. The admin panel reads
it through `admin-api`.

## P2.2 Matrix

**Reading the "new event needed" rows:**

- Events are **coarse**: actions, not screen views (see P2.1).
- Any event ending in `_viewed` or `_opened` is **optional and capped at 1 to 5 a day per
  user**, and ships disabled in `app_event_types`.
- Each event name is a row in `app_event_types` with its own `enabled` flag and daily cap.
  Staff change them from the Tracking page, with no release.
- The ones that matter most for tenant health are the action events and the server-side
  records (`owner_actions`, `scheduled_posts`, `ai_usage`, `function_errors`).

| # | Feature | Admin panel shows per tenant | Source | Today |
|---|---|---|---|---|
| F01 | Sign-in | Signup date, last sign-in, sign-ins in 30 days, platform | `auth.users.created_at`, `last_sign_in_at`; `app_events` `app_opened` (`source`, `app_version`), once a day per device | Exists (partial): `last_sign_in_at` changes only on a fresh sign-in, not on session refresh, so "last active" **needs a new event** (`app_opened`) |
| F02 | Connect Google | Connected yes or no, when, Google email, location claimed, failed tries and why | `gbp_connections.created_at`, `google_email`; `businesses.verified_at`, `gbp_location`; `app_events` `gbp_connect_failed` (`status`: `not_found`, `already_has_business`, `reconnect`, `api_not_approved`, no locations) written by `gbp-connect` | Exists (partial): success exists; **failures need a new event** |
| F03 | Onboarding preferences | Filled yes or no, products count, languages, tone | `businesses.products`, `review_languages`, `reply_tone`; `setting_changed` trigger | Exists (current value); history **needs a new event** (trigger) |
| F04 | Reconnect Google | Link status, last OK, last error, reconnects count | `gbp_connections.last_ok_at`, `last_error_code`, `last_error_at` (new columns, section 4.1); `app_events` `gbp_reconnected` from `gbp-connect` `exchange` when a row already existed | **New event needed** (no record today) |
| F05 | Sign out | Sign-outs (rarely useful; keep for support) | `app_events` `signed_out` (client) | **New event needed** |
| F06 | Delete account | Deleted accounts per day, reason if given, by owner or staff | `admin_audit_log` for staff deletes; `app_events` can't be used (the cascade deletes the user), so `account_deletions` (new: `at`, hashed email, `source` app or staff, platform, days since signup, plan) written by `account-delete` before it deletes | **New event needed** (today nothing remains after a delete) |
| F07 | Profile photo | Own photo or Google's | `profiles.avatar_url` (an `avatars` bucket URL means own photo) | Exists |
| F08 | Colour theme | Chosen palette (for design decisions) | `app_events` `theme_changed` (`palette`) | **New event needed** (device only) |
| F09 | App language | Current language per tenant; Hindi users count | Write `profiles.app_language` from both apps when the language changes (the column already exists); `app_events` `language_changed` | **New event needed** (column exists but unused) |
| F10 | My plan | Plan, status, period end, provider; plan page views | `subscriptions`; `app_events` `plan_viewed` | Plan exists; **views need a new event** |
| F11 | Help and contact | Help requests per tenant, topic, channel | `support_tickets` (new, section 4.7) once Help sends tickets; until then `app_events` `help_email_opened` (`topic`) | **New event needed** (today the email leaves no trace) |
| F12 | Activity log | Times opened (low value) | `app_events` `activity_viewed` | **New event needed** (optional) |
| F13 | Notifications | Sent by kind, unread count, read rate | `notifications` (`kind`, `created_at`, `read_at`), within the 30-day window | Exists (30 days only; counts older than 30 days are lost, so the nightly `metrics_daily` rollup keeps totals) |
| F14 | Push | Has push yes or no, devices, platform, sends and failures | `device_tokens` (`platform`, `updated_at`); `app_events` `push_sent`, `push_failed` from `_shared/fcm.ts`; `push_prompt_dismissed` (client) | Tokens exist; **sends, failures and prompt dismissals need new events** (today only `console.error`) |
| F15 | WhatsApp alerts | Opted in, consent time, sent, failed or skipped by kind | `businesses.whatsapp_alerts_enabled`, `whatsapp_alerts_consent_at`; `whatsapp_alert_log` (`kind`, `status`, `error`) | Exists in the migration file (applied state unknown); phone shown masked |
| F16 | Preferences | Posting time set, tone, languages, products filled; change history | `businesses.*` columns; `setting_changed` trigger | Current value exists; **history needs a new event** |
| F17 | Festival switches | Which religions are on; change history | `businesses.festival_religions`; `setting_changed` | Current value exists; **history needs a new event** |
| F18 | Dashboard | Home opens per week | `app_events` `home_viewed` | **New event needed** |
| F19 | Weekly to-do | Targets; weekly progress (tasks done of 4) | `businesses.weekly_targets`; progress computed nightly from `owner_actions` and `review_requests` into `admin_tenant_health_daily`; `app_events` `weekly_targets_changed` via the trigger | Targets exist; **progress history needs the nightly rollup** |
| F20 | Weekly strip hidden | Hidden this week yes or no | `app_events` `week_strip_hidden` | **New event needed** (device only) |
| F21 | Weekly AI idea | Ideas generated, refreshed, dismissed, used; festival ideas | `post_suggestions` (`status`, `refresh_count`, `kind`, `festival`); `owner_actions` `suggestion_generated`; AI cost from `ai_usage` (new, 4.2) | Exists; AI cost **needs `ai_usage`** |
| F22 | Next post card | (Covered by F37) | `scheduled_posts` | Exists |
| F23 | Profile completion | Steps done of 6 (snapshot) | Computed in `gbp-profile` `get`; `app_events` `profile_completion` (`done`, `total`) written by the function | **New event needed** (computed live, never stored) |
| F24 | Reviews inbox | Inbox opens; review count and average over time; unanswered count | `app_events` `reviews_viewed`; `business_daily_stats` (new, 4.2) from `gbp-review-watch` | **New event and new snapshot needed** (reviews are read live, not stored) |
| F25 | AI reply draft | Drafts per day, cap hits, AI cost | `owner_actions` `reply_draft`; `app_events` `reply_draft_capped` from `gbp-reviews`; `ai_usage` | Drafts exist; **cap hits and cost need new logging** |
| F26 | Post or delete reply | Replies posted, deleted; reply rate (posted ÷ reviews) | `owner_actions` `reply_posted`, `reply_deleted`; `business_daily_stats` | Exists; rate needs the snapshot |
| F27 | Reply templates | Templates count; starter set added; templates used in a reply | `reply_templates` (count); `app_events` `template_used` (client, when a template is inserted) | Count exists; **use needs a new event** |
| F28 | Reply settings | Current settings per group, languages chosen | `businesses.reply_settings`; `setting_changed` | Current value exists; **history needs a new event** |
| F29 | Private messages | Received, unread, read, deleted; call or WhatsApp back tapped | `private_feedback` (`created_at`, `read_at`); `app_events` `feedback_deleted`, `feedback_call_back`, `feedback_whatsapp_back` | Received and read exist; **deletes and call-backs need new events** (a delete removes the row) |
| F30 | Visits list | (Counts come from F50) | `review_sessions` | Exists |
| F31 | Review link | Copies, shares, opens | `app_events` `link_copied`, `link_shared`, `link_opened` | **New event needed** |
| F32 | QR poster PDF | Downloads by size | `app_events` `poster_pdf_downloaded` (`size`) | **New event needed** |
| F33 | QR codes | QR codes count; scans and went-to-Google per QR; adds, renames, deletes | `review_qr_codes`; `review_qr_stats()` (or the same SQL in `admin-api`); `app_events` `qr_deleted` | Codes and scans exist; **deletes need a new event** (the row is removed) |
| F34 | WhatsApp review requests | Requests opened per week, deleted, request-to-review conversion (approximate) | `review_requests` (count only, never phone or name); `app_events` `review_request_deleted` | Count exists for 90 days; **deletes and the long-term total need a new event and the rollup** |
| F35 | Posts list | Opens | `app_events` `posts_viewed` (server, from `gbp-content` `posts`) | **New event needed** |
| F36 | Create post | AI drafts, posted now, scheduled, with photo or not, post type, AI cost | `owner_actions` `post_draft`, `post_created`, `post_scheduled`; `scheduled_posts`; `app_events` `post_created` (`type`, `has_photo`, `from_idea`, `from_poster`); `ai_usage` | Counts exist; **type, photo and source details need a new event**; cost needs `ai_usage` |
| F37 | Scheduled posts | Pending, published, failed (with reason), cancelled, retried; stuck in queue | `scheduled_posts` (`status`, `error`, `publish_at`, `published_at`); `owner_actions` `post_schedule_cancelled`; `app_events` `post_retry` from `gbp-content` | Exists, except **retries, which are logged as `post_scheduled` and need their own event** |
| F38 | Delete post | Posts deleted | `owner_actions` `post_deleted` | Exists |
| F39 | Poster studio | Opened, style chosen, image used in a post | `app_events` `poster_opened`, `poster_used` (`style`) | **New event needed** |
| F40 | Photos | Photo count by category (snapshot) | `app_events` `photos_snapshot` (`counts` by category) from `gbp-content` `photos`, once a day at most | **New event needed** (read live) |
| F41 | Add or delete photo | Photos added, deleted; upload checks that failed (size, format, too small) | `owner_actions` `photo_added`, `photo_deleted`; `app_events` `photo_check_failed` (`rule`) | Adds and deletes exist; **failed checks need a new event** |
| F42 | Photo guide | Opens | `app_events` `photo_guide_opened` | **New event needed** |
| F43 | Google profile and Score | Google Score over time; profile views | `app_events` `profile_viewed` with `score` from `gbp-profile` `get`, once a day at most | **New event needed** (score is computed live) |
| F44 | Profile edits | Edits by field; failed or invalid edits | `owner_actions` `profile_edit` (`detail`); `app_events` `profile_edit_failed` (`field`, `status`) | Edits exist; **failures need a new event** |
| F45 | AI description | Drafts, cap hits, cost | `owner_actions` `description_draft`; `ai_usage`; `app_events` `description_draft_capped` | Drafts exist; **cap and cost need new logging** |
| F46 | Google changes | Times Google changed the profile; kept vs accepted | `app_events` `google_changes_seen` (`fields` count) from `gbp-profile` `google_changes`; accept already logs `profile_edit` | **New event needed** for "seen" and "kept" |
| F47 | Google stats | Opens, range used | `app_events` `stats_viewed` (`range_days`) from `gbp-insights` | **New event needed** |
| F48 | Keyword advice | Checks, number of missing terms, "write a post about this" taps | `app_events` `keywords_checked` (`gaps`, `covered`) from `gbp-keywords`; `keyword_post_started` (client) | **New event needed** |
| F49 | Monthly report | Report views by month; PDF downloads or shares | `app_events` `report_viewed` (`month`) from `gbp-report`; `report_pdf_downloaded` (client; Android: `report_pdf_shared`) | **New event needed** |
| F50 | Customer review page | Page opens, ratings given, drafts generated, copied, opened Google, private messages, per QR; customer AI cost; rate-limit hits | `review_sessions` (`created_at`, `rating`, `drafts_generated`, `copied_at`, `opened_google_at`, `qr_code_id`); `private_feedback`; **new:** `app_events` `review_page_opened` (server, from a new `review-page` action `open`, keyed by `visitor_hash`, no IP) and `review_page_rate_limited`; `ai_usage` (feature `customer_draft`) | Exists (partial): **page opens without an action, rate-limit hits and cost need new logging** |
| F51 | New-review alerts | Alerts sent; watcher lag | `notifications` (`review`); `businesses.review_watch_at`; `app_events` `review_alert_sent` (count, from `gbp-review-watch`) | Exists for 30 days; long-term count **needs the event or rollup** |
| F52 | Clean-up jobs | Rows deleted per run, last run | `cron.job_run_details` | Exists (ops page, 4.2) |
| F53 | How-to videos | Video shown, played, finished, "don't show again", per screen | `app_events` `howto_shown`, `howto_played`, `howto_completed`, `howto_dismissed` (`screen`) | **New event needed** (the player records nothing; Android has no player yet) |
| F54 | Phone notice on web | Times a phone hit the web app; "get the app" taps | `app_events` `phone_notice_shown`, `phone_notice_tapped` (may be signed out, so `user_id` is null) | **New event needed** |
| F55 | Side drawer | Item taps (shows which pages people find) | `app_events` `nav_opened` (`target`) | **New event needed** (optional, low priority) |

**Account-level fields** shown on every tenant profile (from P1.1):

- plan (F10);
- language (F09, once the app writes `profiles.app_language`);
- theme (F08);
- reply settings, weekly targets, festival choices and posting time (F16, F17, F19, F28);
- WhatsApp opt-in (F15);
- push yes or no (F14).

**Build note:** these events are one new migration (`app_events`, the `log_app_event()`
RPC and the `businesses` trigger) plus small edits in each function and both apps (parity,
as `CLAUDE.md` requires). They belong in phase A2 (section 7), so every feature is tracked
from the MVP on.

---

# Part 3: Admin panel plan

## 1. Summary

RevYne staff need one place to:

- see every tenant (an owner account and its businesses);
- tell whether Google, AI, cron jobs and billing are healthy;
- answer support;
- run the few account actions that must never be done by hand in the Supabase dashboard
  (extend a plan, disconnect Google, delete or export an account);
- later, run billing, standee orders, broadcasts and content.

**The MVP (phases A0 to A4, about 4 to 5 weeks for one builder):**

- A separate admin web app (`apps/admin`, new) whose staff sign in apart from tenants,
  with two-factor authentication.
- One server entry point (`admin-api` edge function, new), the only code that uses the
  service role on behalf of staff.
- An append-only admin audit log.
- A tenants list and tenant profile, with Google link status, plan, usage and a simple
  health score.
- An ops page for scheduled-post queue health, cron runs, function errors, AI usage and
  Google API calls.
- Support tickets that replace today's `mailto:` Help sheet, in web and Android.
- Internal notes, and a read-only "view as tenant".
- Manual plan extend and cancel, Google disconnect, audited account delete, data export,
  and an Android minimum-version switch.

**Not in the MVP:** billing and the standee shop. Billing waits on prices and the Play
decision, and the standee shop waits on the owner's standee decisions. Both get their own
phase.

---

## 2. What exists today (the ground the admin panel stands on)

### 2.1 Tables (from the migrations)

| Table | Admin-relevant columns | Notes for the admin panel |
|---|---|---|
| `auth.users` | `id`, `email`, `created_at`, `last_sign_in_at` | Readable only with the service role. The source for "signed up" and "last sign-in" |
| `profiles` | `id`, `full_name`, `email`, `avatar_url`, `app_language`, `created_at` | One per user, made by the `handle_new_user()` trigger |
| `subscriptions` | `user_id` (PK), `plan` (text, default `free`), `status` (`active`, `pending`, `past_due`, `cancelled`, `expired`), `current_period_end`, `provider` (`google_play`, `razorpay`), `provider_ref` | **Per user, not per business.** Clients can read it; only the service role writes it. Made for every new user |
| `businesses` | `id`, `owner_id`, `name`, `category`, `city`, `address`, `phone`, `google_place_id`, `google_review_url`, `public_slug`, `gbp_account`, `gbp_location` (unique), `verified_at`, `review_watch_at`, `products`, `review_languages`, `reply_tone`, `reply_settings`, `weekly_targets`, `posting_time`, `festival_religions`, `created_at` | Created only by `gbp-connect`. No unique key on `owner_id`, so the schema already allows several businesses per owner; the apps assume one (A27) |
| `gbp_connections` | `user_id` (PK), `google_email`, `refresh_token_enc`, `access_token_enc`, `access_token_expires_at`, `scope`, `created_at`, `updated_at` | **The admin panel must never select the two `*_enc` columns.** One Google account per user |
| `review_sessions` | `business_id`, `rating`, `highlights`, `customer_words`, `language`, `draft`, `drafts_generated`, `copied_at`, `opened_google_at`, `visitor_hash`, `qr_code_id`, `created_at` | Review-page visits. Customer text lives here, so it counts as personal data |
| `private_feedback` | `business_id`, `session_id`, `rating`, `message`, `contact_name`, `contact`, `read_at` | Customer personal data. Masked in the admin panel by default |
| `owner_actions` | `business_id`, `kind` (`reply_draft`, `reply_posted`, `reply_deleted`, `profile_edit`, `description_draft`, `post_draft`, `post_created`, `post_deleted`, `photo_added`, `photo_deleted`, `post_scheduled`, `post_schedule_cancelled`, `suggestion_generated`), `review_id`, `detail`, `created_at` | The existing activity log, and the best usage signal there is. Holds no review text |
| `scheduled_posts` | `business_id`, `publish_at`, `status` (`pending`, `publishing`, `published`, `failed`, `cancelled`), `error`, `google_name`, `published_at` | The queue that `gbp-scheduler` drains every 5 minutes |
| `device_tokens` | `token`, `user_id`, `platform` (`android`, `ios`, `web`), `updated_at` | Push reach. Holds no app version |
| `notifications` | `user_id`, `kind` (`review`, `message`, `post`, `profile`, `system`), `title`, `body`, `route`, `read_at` | 30-day purge cron. `system` can carry staff announcements |
| `reply_templates` | `business_id`, `title`, `body` | Owner content |
| `post_suggestions` | `business_id`, `week_start`, `kind`, `festival`, `status` (`new`, `dismissed`, `used`), `refresh_count` | Weekly AI idea, one per business per week |
| `review_requests` | `business_id`, `customer_name`, `phone`, `country`, `created_at` | Customer personal data, kept 90 days by cron. Shown in the admin panel as counts only |
| `review_qr_codes` | `business_id`, `name`, `code`, `created_at` | At most 20 per business (trigger). Scan stats come from `review_qr_stats()` |

**Storage buckets:** `gbp-media` (private) and `avatars` (public read).

**Cron jobs:**

| Job | Schedule | What it does |
|---|---|---|
| `gbp-publish-scheduled` | every 5 min | Calls `gbp-scheduler` |
| `gbp-review-watch` | every 10 min | Calls `gbp-review-watch` |
| `notifications-30-day-cleanup` | daily | Deletes old notifications |
| `review-requests-90-day-cleanup` | daily | Deletes old review requests |

Their run history is in `cron.job_run_details`, and the HTTP results are in `net._http_response`.

### 2.2 Edge functions

`account-delete`, `gbp-connect`, `gbp-content`, `gbp-insights`, `gbp-keywords`,
`gbp-profile`, `gbp-report`, `gbp-review-watch`, `gbp-reviews`, `gbp-scheduler`,
`gbp-suggestions`, `review-page`, plus `_shared/` (`gbp_auth.ts`, `openai.ts`, `fcm.ts`,
`http.ts` and others).

### 2.3 Gaps that shape the admin panel

1. **No staff concept.** There's no staff table, staff role or admin audit log. Every
   policy is "owner reads own".
2. **No record of Google link health.** A broken refresh token (the "Reconnect" card) is
   seen by the app only at request time. Nothing is stored that staff could list.
3. **No AI cost record.** `_shared/openai.ts` `generateText()` drops the `usage` block of
   the OpenAI response.
   - `owner_actions` counts owner drafts.
   - `review_sessions.drafts_generated` counts customer drafts.
   - Neither records tokens or cost.
4. **No error record.** Functions only `console.error`, so errors exist only in the
   Supabase logs.
5. **No Google API call counter**, although the GBP quota is 300 QPM (HANDOFF section 4).
6. **Help is an email link.** `HelpSheet.tsx` opens `mailto:` with the topic and message,
   and the WhatsApp button is hidden until there's a support number. Nothing reaches a
   database.
7. **No billing tables** beyond `subscriptions`: no plans, payments, invoices, coupons or
   webhook log.
8. **No app-version record** and no remote config. Flags such as `MORE_LANGUAGES_LIVE` and
   `HOWTO_VIDEOS` are constants in app code.
9. **Account delete is a hard cascade.** That's right for tenant data. Invoices and the
   admin audit log must outlive it (see 4.10), so those tables can't have cascading
   foreign keys to `auth.users`.

---

## 3. Architecture

### 3.1 Shape

```
Staff browser
  apps/admin (new, React + Vite + TS, same stack as apps/web-preview)
  holds: staff session JWT + public anon key only. Never the service key.
        │  HTTPS, CORS allowlist ADMIN_APP_ORIGINS (new secret name)
        ▼
admin-api edge function (new)                    ┌───────────────────────────┐
  1. verify staff JWT (staff auth, see 3.2)      │ Postgres (main project)   │
  2. require MFA (aal2)                          │  tenant tables: RLS as    │
  3. load admin_staff row, check role → action   │  today, unchanged         │
  4. validate input, apply column allowlist ────►│  admin_* tables (new):    │
  5. do the work with the service role           │  RLS on, no client grants │
  6. write admin_audit_log (append-only)         │  service_role only        │
        │                                        └───────────────────────────┘
        ├──► account-delete logic (shared module), Google token revoke only
        ├──► Razorpay / Play Developer API (billing phase)
        └──► FCM (push broadcasts, later)
```

### 3.2 Staff auth, kept apart from tenant auth

Today tenants sign in to the main Supabase project with Google. Staff must not hold a
session that the tenant APIs would accept, and no tenant session may reach admin
endpoints.

**Recommended: staff sign in to a separate Supabase project used only for auth**
(`revyne-admin-auth`, new, Mumbai).

- **Sign-in:** Google sign-in, restricted to an allowlist of staff emails, plus TOTP
  two-factor that is **required**. Supabase Auth MFA marks the session `aal2`.
- **How `admin-api` checks it:** it is deployed with `--no-verify-jwt`, like the cron
  functions, and verifies the staff JWT itself against that project's JWKS (asymmetric
  signing keys).
- **What that gives:** a staff token means nothing to `gbp-*` or PostgREST in the main
  project, and an owner token means nothing to `admin-api`.
- **Cost:** a third Supabase project (dev, prod, admin auth). On the Free plan an
  organisation gets 2 active projects (**verify**), so this may need the paid organisation
  that `revyne-prod` needs anyway.

**Fallback if a third project is unwanted: same project, separate rules.**

- Staff use a dedicated email domain or allowlist.
- `admin-api` checks `admin_staff` and `aal2`.
- `gbp-connect` refuses staff emails, so a staff account can never own a business.
- **Weaker:** a staff JWT would still pass the tenant RLS as an ordinary user with no
  rows.

**Rule for both options:** no RLS policy ever gets an `is_staff()` exception. Staff power
lives only in `admin-api`, so the tenant API surface never grows. Tenant RLS stays exactly
as it is.

### 3.3 Where admin data lives

- **Tables:** in `public`, with an `admin_` prefix, following the house pattern that
  `owner_actions` already uses:
  - RLS enabled, no policies;
  - no grants to `anon` or `authenticated`;
  - explicit grants to `service_role` only.
- **Alternative:** a separate `admin` schema that PostgREST doesn't expose, reached over
  `SUPABASE_DB_URL`. It's stronger, but it breaks the supabase-js pattern used everywhere
  else. Worth it only if the security review asks for it.
- **The audit log:**
  - `service_role` gets `insert, select` only, with no update or delete;
  - a trigger raises on update and delete, as a second lock;
  - v2 adds a `prev_hash` column (a hash chain) so tampering is detectable.

### 3.4 Admin action flow and logging

1. The admin app calls `admin-api` with `{action, target, params, reason}`.
2. `admin-api` checks the staff member's role against the permission matrix (section 5).
   Some actions need a reason (marked "R" there). Some need a typed confirmation, such as
   typing the business name before a delete.
3. **Reads:**
   - Allowlisted columns only. `*_enc` and raw customer contact fields are never returned
     unmasked.
   - Plain reads are logged at a lighter level (`admin_audit_log.kind = 'read'`), with
     target and staff only.
   - Reads of personal data ("reveal") are always logged with a reason.
4. **Writes:**
   - Inside Postgres: a single RPC does the change and the audit insert in one
     transaction.
   - With an external call (Google token revoke, Razorpay refund, Play cancel): first an
     audit row `requested`, then the call, then a row `succeeded` or `failed` carrying the
     provider's reference.
5. **Bulk actions** (broadcasts, plan changes for a segment) write one parent audit row
   plus a row per target.

**Logged fields** (`admin_audit_log`, new): `id`, `at`, `staff_id`, `staff_email`, `role`,
`action`, `kind` (`read`, `reveal`, `write`, `external`), `target_type`, `target_id`,
`tenant_user_id` (no foreign key, so it survives deletion), `reason`,
`params_redacted jsonb`, `result`, `provider_ref`, `ip_hash`, `user_agent`.

### 3.5 Hosting and hardening

- **Hosting:**
  - Vercel project `revyne-admin` (new) at `admin.revyneai.com`, once DNS is live.
  - Until then, a Vercel preview URL with Vercel Deployment Protection.
  - `noindex`, a strict CSP, and no third-party scripts.
- **Vercel env:** only the main project's URL and anon key, plus the staff-auth project's
  URL and anon key. **No service key, ever.**
- **Rate limits:** `admin-api` rate-limits per staff member.
- **Session length:** staff sessions are short (for example 8 hours), and re-auth is
  required before destructive actions.
- **A CI test** (when CI exists, ROADMAP 1.5) fails if `admin-api` imports the Google
  write helpers. That makes "no Google writes from admin" mechanical, not a promise.

---

## 4. Areas

Each area lists purpose, pages and screens, data, roles, priority and open questions.
Role names are defined in section 5.

### 4.1 Tenants and accounts

**Purpose:** find any owner fast, see whether they're set up and healthy, and see what
they pay.

**Pages and screens:**

- **Tenants list:** a table with owner name and email, business name(s), city, category,
  plan and status, Google link, signed-up date, last active, health score and platform
  (Android or web).
  - **Search:** email, owner name, business name, phone, `public_slug`, `gbp_location`,
    `google_place_id`.
  - **Filters:** plan; subscription status; Google link state; city; category; signup
    range; last active; health band; has push token; app language; number of businesses.
  - **Saved filters** become segments (4.5).
- **Tenant profile page.** Tabs:
  - Overview: owner, businesses, plan, health, last active, flags.
  - Businesses: each business's Google fields, review link, QR codes, preferences.
  - Google: link status and history.
  - Usage: 30 and 90 days.
  - Billing.
  - Support: tickets.
  - Notes.
  - Audit: every staff action on this tenant.
- **Google link status:**

  | Status | Meaning |
  |---|---|
  | Connected | Refresh worked recently |
  | Needs reconnect | The token was revoked or expired (`invalid_grant`) |
  | Not connected | No `gbp_connections` row |
  | Location problem | Google returned 403 or 404 for `gbp_location`, or the location is unverified |

  Next to it: when it last worked, the last error code and time, `google_email`, `scope`.
- **Health score v0 (0 to 100), shown with its parts so staff can see why:**

  | Signal | Points |
  |---|---|
  | Google connected and working | 25 |
  | Owner active in the last 7 days | 20 |
  | At least one reply posted in 30 days (`owner_actions.kind = 'reply_posted'`) | 15 |
  | At least one post in 30 days (`post_created` or a `scheduled_posts` row `published`) | 15 |
  | At least one review-page visit in 30 days (`review_sessions`) | 15 |
  | Push token present (`device_tokens`) | 10 |

  Bands: green 70 or more, amber 40 to 69, red under 40. Tune the weights after a month
  of real data.

**Data needed:**

- **Existing:**
  - `auth.users.created_at`, `last_sign_in_at`
  - `profiles`, `businesses`, `subscriptions`
  - `gbp_connections` (non-secret columns only)
  - `device_tokens.platform`, `updated_at`
  - `owner_actions`, `review_sessions`, `scheduled_posts`, `review_qr_codes`,
    `review_requests` (count only)
- **New:**
  - `gbp_connections.last_ok_at`, `last_error_code`, `last_error_at` (new columns),
    written by `_shared/gbp_auth.ts` on every refresh.
  - `businesses.google_status` (new, `ok`, `location_missing`, `unverified`), written when
    a function gets 403 or 404 for the location.
  - `admin_tenant_health_daily` (new): user_id, day, score, parts jsonb. Filled by a
    nightly cron, so the list doesn't compute joins live and the trend can be charted.
  - `device_tokens.app_version` (new column) or `app_sessions` (new, see 4.9) for
    "platform and version".

**Who can do it:**

- support, ops_admin, super_admin: full list and profile.
- billing: list and billing tab.
- marketing and analyst: list with aggregates. Owner email is masked for analyst.

**Priority:** MVP (list, profile, link status, health v0). v2: health trend chart and
segments.

**Open questions for the owner:**

1. Is a tenant an account (today's model: billing on the user) or a business? This
   decides A27 and billing (see 4.11).
2. Should staff see owner phone and email in the list, or only on the profile page?

### 4.2 Tracking

**Purpose:** know, before owners do, when something is broken or getting expensive.

**Pages and screens (one "Ops" area with these tabs):**

- **Activity:** a feed of `owner_actions` across all tenants, filterable by kind, tenant
  and date. Per-day counts by kind.
- **Reviews:** replies drafted, posted and deleted (`owner_actions`). Review counts and
  averages per business come from a daily snapshot (new, below). Live Google reads aren't
  used for admin views: they would spend quota and copy Google content.
- **Posts and photos:**
  - `scheduled_posts` by status;
  - failure reasons (`error`) grouped;
  - `post_created`, `photo_added`, `photo_deleted` counts.
- **AI usage and cost:**
  - per tenant, per feature (reply draft, description, post, suggestion, customer review
    draft) and per model;
  - tokens in and out, estimated cost in rupees, and the 60-a-day reply cap hits;
  - a month-to-date total against the OpenAI spend limit, which the owner hasn't set yet
    (HANDOFF section 8C).
- **Errors:** function errors grouped by function, code and message prefix, with count,
  first seen, last seen and the tenants affected.
- **Edge-function logs:**
  - MVP: a link out to the Supabase log explorer for the function and time window.
  - v2: a server-side read through the Supabase Management API analytics endpoint. That
    needs a management token as an edge-function secret, so ask first.
- **Cron and queue health:**
  - last run, duration and status per job from `cron.job_run_details`, and the HTTP status
    from `net._http_response`;
  - "stuck" alerts: `scheduled_posts` with `status = 'pending'` and `publish_at` more than
    15 minutes ago, or `publishing` for more than 10 minutes;
  - review-watch lag: businesses whose `review_watch_at` is far behind.
- **Google API quota:**
  - calls per minute and hour by function, against 300 QPM;
  - counts of 429 and 5xx responses;
  - the busiest tenants.

**Data needed:**

- **Existing:** `owner_actions`, `scheduled_posts`, `review_sessions.drafts_generated`,
  `cron.job_run_details`, `net._http_response`, `businesses.review_watch_at`.
- **New:**
  - `ai_usage` (new): id, at, business_id (nullable for customer drafts with no owner
    session), feature, model, input_tokens, output_tokens, cost_inr_est, ok.
    `generateText()` gets a small context argument and writes one row per call from the
    `usage` block OpenAI already returns. A price table for the estimate lives in
    `app_config` (4.9).
  - `function_errors` (new): id, at, function, code, message (first 300 characters, no
    personal data), business_id, request_id. Written by a `_shared/log.ts` `logError()`
    (new) that replaces bare `console.error` at the existing call sites. Kept 90 days by
    cron.
  - `google_api_calls_hourly` (new): hour, function, endpoint_group, status_class, count.
    Incremented by a wrapper in `_shared/google.ts` with one upsert per call (cheap at
    current volume; batch later).
  - `business_daily_stats` (new): business_id, day, review_count, avg_rating,
    unanswered_count. Written by `gbp-review-watch`, which already lists reviews. Only
    counts are stored, never review text; check this against the GBP data policy
    (**verify**).
  - `admin_alerts` (new, v2): rule, threshold, last_fired_at, channel. For example: stuck
    queue, error spike, AI spend over budget, 429 spike.

**Who can do it:** ops_admin and super_admin see everything. support sees the activity and
errors of tenants they hold a ticket for. analyst sees aggregates only.

**Priority:**

- MVP: queue and cron health, errors, AI usage logging and view, Google call counts.
- v2: daily review snapshots, alerts, the Management API log reader.

**Open questions:**

1. Monthly AI budget and the alert threshold?
2. Who gets alerts, and where (email, WhatsApp, push)?

### 4.3 Support and editing actions

**Purpose:** let staff fix account problems safely, without the Supabase dashboard and
without ever acting on Google for an owner.

**Pages and screens:**

- **View as tenant (read-only):**
  - Renders the tenant's RevYne-stored data in the admin app's own read-only pages, with a
    fixed banner: "Viewing <business> as staff. Read only."
  - Covers Home figures (the same RPC logic as `get_dashboard_stats`), activity, scheduled
    posts, QR codes, preferences, reply settings and notifications.
  - **No impersonation tokens:** staff never get a tenant JWT. Every view-as read is an
    audit row.
  - **Masked by default:** `private_feedback.message`, `contact`, `contact_name`,
    `review_requests.phone` and `customer_name`, `review_sessions.customer_words`.
    "Reveal" needs a reason and is logged.
  - **Live Google data** (reviews, profile) isn't shown by default. The plan is to show it
    only while the owner has granted support access from the app ("Let RevYne support see
    my Google data for 7 days"). Google's API user-data policy limits people reading
    users' Google data to cases such as the user's consent, security or legal needs
    (**verify** the exact Limited Use wording for the `business.manage` scope before
    building).
- **Google: disconnect or reset:**
  - Revokes the stored token (the same call `account-delete` makes) and deletes the
    `gbp_connections` row.
  - The owner then sees Reconnect and connects again themselves.
  - Staff can't connect a Google profile for anyone.
- **Release a claimed location:**
  - Use case: a location claimed by the wrong RevYne account, which blocks the rightful
    owner because `businesses_gbp_location_key` is unique.
  - Staff clear `businesses.gbp_location` after checking proof. super_admin only, reason
    required.
  - v2: a second approver.
- **Plan actions** (until billing exists, and after):
  - extend the period (comp days); grant a plan for N days; cancel at period end; cancel
    now; reactivate;
  - for Play or Razorpay subscriptions, the action goes through the provider's API (4.4),
    not only the table.
- **Delete account:**
  - Calls the same deletion code as `account-delete`, refactored into a `_shared` module
    so there's one deletion path. It covers token revoke, storage files in `gbp-media` and
    `avatars` (ROADMAP 0.2), and the user.
  - Needs: a reason; typing the business name; an export offered first; a check that no
    Play or Razorpay subscription is still active (cancel it first).
  - The audit row keeps a hash of the email, not the email.
  - Invoices are kept (4.10).
- **Data export:**
  - A JSON-in-zip file of the tenant's RevYne data: profile, businesses, preferences,
    `owner_actions`, `review_sessions`, `private_feedback`, `review_requests`,
    `scheduled_posts`, `reply_templates`, `review_qr_codes`, `notifications`.
  - Written to a private bucket `exports` (new) with a 24-hour signed link, sent to the
    owner's email, not handed to staff.
  - The owner can also request it in the app (v2). This is the DPDP right to access
    (4.10).
- **Internal notes:** free text with tags (billing, bug, VIP, complaint), pinned notes,
  and staff name and time. Never shown to the tenant.

**Data needed:**

- **Existing:** all tenant tables (read), `gbp_connections` (delete), `subscriptions`
  (write), `businesses.gbp_location` (write).
- **New:**
  - `admin_tenant_notes` (new): id, tenant_user_id, business_id, staff_id, body, tags,
    pinned, created_at.
  - `support_access_grants` (new): user_id, granted_at, expires_at, scope, revoked_at.
    Written by the owner from the app through an edge function.
  - `data_requests` (new): id, user_id, type (`access`, `correction`, `erasure`,
    `grievance`), status, due_at, completed_at, staff_id.
  - Bucket `exports` (new, private).

**Who can do it:**

| Action | Roles |
|---|---|
| View as tenant | support, ops_admin, super_admin |
| Reveal personal data | support with a ticket, super_admin |
| Disconnect Google | support, ops_admin |
| Release location, delete account | super_admin |
| Plan actions | billing, super_admin |
| Export | support, super_admin |

Notes can be read and written by all staff except analyst.

**Priority:**

- MVP: view-as on stored data, masking and reveal, notes, Google disconnect, plan extend
  and cancel (manual, on `subscriptions`), audited delete, export.
- v2: support-access grants with live Google reads, second approver, in-app export
  request.

**Open questions:**

1. Should account delete have a grace period (for example 7 days to undo) or stay
   immediate, as the in-app delete is today?
2. Who may release a claimed location, and what proof is enough?
3. OK to add the "Let support see my Google data" switch to both apps?

### 4.4 Billing

**Purpose:** sell plans, keep entitlements right on web and Android, issue GST invoices,
and handle refunds and failed payments.

**The policy point to settle first: Google Play Billing**

- **The rule:** Google Play's Payments policy requires Play Billing for digital goods and
  subscriptions sold inside an app distributed on Play. A RevYne plan is a digital
  subscription, so **inside the Android app it must be sold with Play Billing.**
- **Razorpay is fine:**
  - on the web app (`apps/web-preview` and the website);
  - inside the Android app for **physical goods**, such as the Rs 499 standee, which Play
    Billing doesn't cover.
- **Anti-steering:** the Android app must not link to or advertise the web checkout as a
  way around Play. That rule loosens only if RevYne enrols in Google's India user-choice
  or alternative billing programme. Those programmes exist for India after the CCI
  rulings, with a reduced Play service fee, but the terms and fees change, so **verify**
  before deciding.
- **Fees:**
  - Play's fee on auto-renewing subscriptions is 15% (**verify** the current rate and any
    India user-choice discount).
  - Razorpay's standard rate is about 2% plus GST (**verify** the plan RevYne gets).
- **Cross-platform access:**
  - One entitlement per account (or per business, see 4.11), whichever store sold it.
  - A web purchase unlocks Android, and the Android app simply shows "Your plan: Pro, paid
    on the web". Play generally allows that for a subscription bought elsewhere
    (**verify**).

**Pages and screens:**

- **Plans:** name, price, interval, limits, Play product id, Razorpay plan id, active.
  Prices aren't final (about Rs 249 a month and Rs 1,499 a year were discussed, in line
  with RevmeAI's public prices).
- **Subscriptions:** list and filter by status and provider. Detail shows the provider
  timeline (from webhook events), invoices, payments and actions.
- **Payments and invoices:**
  - each payment, with its GST invoice PDF;
  - invoice numbers in series by financial year, for example `RVN/2027-28/000123`
    (format to confirm with the CA);
  - seller GSTIN, buyer GSTIN if given, place of supply, CGST and SGST or IGST, SAC code
    (the CA to confirm the code), amount in words.
- **Coupons:**
  - Razorpay offers or own codes (percent or flat, max redemptions, expiry, plan scope).
  - Play side: promo codes and offers are made in Play Console, so the admin panel only
    mirrors their ids.
- **Refunds:**
  - Razorpay refunds through its API. Play refunds through the Play Developer API or Play
    Console.
  - Always a full refund of what was paid. **No deductions**: that's Dhanda's 25% + 3% +
    18%, which FEATURE_PLAN section C says not to copy.
- **Failed payments and dunning:**
  - Razorpay subscription states (`pending`, `halted`) and Play grace period and account
    hold.
  - A dunning queue showing day 0, 3 and 7 reminders (push and email; WhatsApp later),
    then downgrade to free at the end of grace.
  - No sales calls.
  - The owner sees one plain in-app message with a fix-payment button: Play's subscription
    centre on Android, Razorpay on web.

**Data needed:**

- **Existing:** `subscriptions` (`plan`, `status`, `current_period_end`, `provider`,
  `provider_ref`). The provider values already allow `google_play` and `razorpay`.
- **New:**
  - `plans` (new): id, name, price_inr_paise, interval, gst_inclusive, limits jsonb,
    play_product_id, play_base_plan_id, razorpay_plan_id, active.
  - `subscriptions` new columns: `plan_id` (references `plans`), `trial_ends_at`,
    `cancel_at_period_end`, `grace_until`, `business_id` (only if billing moves to the
    business, 4.11).
  - `billing_events` (new): provider, event_id (unique, for idempotency), type, payload
    (redacted), received_at, processed_at, error.
  - `payments` (new): id, user_id (no cascade), provider, provider_payment_id, amount,
    currency, status, method, created_at.
  - `invoices` (new): id, number (unique), user_id (no cascade), buyer_name, buyer_gstin,
    buyer_state, seller_gstin, place_of_supply, taxable_value, cgst, sgst, igst, total,
    pdf_path, issued_at. The buyer fields are a **snapshot**, because invoices must
    survive account deletion.
  - `refunds` (new): id, payment_id, amount, reason, provider_refund_id, staff_id, status.
  - `coupons` (new), `coupon_redemptions` (new).
  - Edge functions (new):
    - `billing-razorpay-webhook`: checks the signature, writes `billing_events`, updates
      `subscriptions`.
    - `billing-play-rtdn`: Play Real-time Developer Notifications through Pub/Sub push.
      It re-fetches the purchase from the Play Developer API before trusting it.
    - `billing-checkout`: makes a Razorpay subscription for the web.
    - Webhook secrets are set by the owner, as with the other secrets.

**Who can do it:**

- billing: everything except plan price edits and refunds over a limit.
- super_admin: plan prices and large refunds.
- support: read-only.

**Priority:**

- MVP: read-only subscription view plus manual comp and extend (4.3).
- v2: everything else, and it must be live before RevYne charges anyone. Order: plans,
  then Play Billing and RTDN (Android is the main product), then Razorpay for web, then
  invoices and dunning, then coupons.

**Open questions:**

1. Final prices, and whether they include GST.
2. Is RevYne GST-registered yet, and from which state?
3. Who issues the tax invoice for Play purchases: Google or RevYne (**verify** with the
   CA)?
4. Play Billing only on Android, or enrol in India user-choice billing?
5. Free trial: length, and does it need a card or mandate?
6. Refund window (for example 7 days, no questions)?
7. Is the yearly plan also an auto-renewing subscription, or a one-time 12-month pass?

### 4.5 Marketing

**Purpose:** bring owners in, get them set up, keep them active, and sell the standee,
without spam, sales calls or bundled consent.

**Pages and screens:**

- **Segments:** saved tenant filters (4.1). Examples: "connected but no reply in 14 days",
  "free plan, active 3 weeks", "red health".
- **Broadcasts and campaigns:**
  - Channels:
    - push (FCM through `device_tokens`, already built);
    - in-app (a `notifications` row of `kind = 'system'`, plus an announcement banner,
      4.9);
    - email (no provider yet; open question);
    - WhatsApp (Cloud API, later).
  - Each campaign has an audience segment, channel, message, an optional deep link
    (`route`), a schedule, and send, open and click counts.
  - A test send to staff comes first.
  - Sending to more than 50 tenants needs a second staff approval (v2).
- **Consent:**
  - Marketing messages only to owners who opted in, per channel, with an unsubscribe in
    every message.
  - Service messages (billing, security, the owner's own alerts) are separate and not
    marketing.
  - Matches "no bundled promo consent" (FEATURE_PLAN rules).
  - WhatsApp alerts to owners are a product feature (A28), off by default, owner opts in.
- **Onboarding funnel:**
  - Steps: signed up (`auth.users.created_at`), then Google connected
    (`gbp_connections.created_at`), then location claimed (`businesses.verified_at`), then
    first review-page visit (first `review_sessions`), then first reply posted, then first
    post, then paid.
  - Conversion and median time per step.
  - Click a step to list the tenants stuck there.
  - Nudges are drafts staff choose to send, not automatic.
- **Referral and affiliate:**
  - Owner referral codes (for example one free month for both sides).
  - Affiliate partners (CA firms, local agencies) with a tracked link and a commission
    ledger.
  - Commissions may need TDS under section 194H (**verify** with the CA).
  - Rewards never depend on reviews or ratings.
- **Festival campaigns:**
  - Reminders to owners before big festivals ("Diwali is in 7 days. Your greeting draft
    is ready").
  - They point at the existing weekly idea flow (`post_suggestions`), where the owner
    edits and confirms. Nothing auto-posts.
  - Respects `businesses.festival_religions`.
- **Standee orders (Rs 499, QR plus NFC):**
  - **Order queue** with these statuses: paid, then to print, then encoded, then packed,
    then shipped (courier, AWB, tracking link), then delivered; plus returned and
    refunded.
  - **Batch tools:**
    - generate N standee codes for a print run (CSV plus QR SVGs for the printer);
    - record each NFC chip's UID against its code;
    - packing slip and invoice PDF;
    - bulk "mark shipped" from a courier CSV.
  - **Inventory:** codes in stock, assigned, shipped, paired, lost, retired.
  - **Support actions:** unpair, replace (a new code; the old one stops counting), mark
    lost.
  - **Flows:** the app's pairing flow and `/s/<code>` redirect are in ROADMAP 3b. Payment
    is Razorpay, in the app too (physical goods). Shipping is through a courier aggregator
    (open question).
  - **The rules on the standee:** its printed text follows the brand rules: no "5 stars",
    no incentive, and the Google button shows for every rating on the page it opens.

**Data needed:**

- **Existing:** `device_tokens`, `notifications`, `post_suggestions`,
  `businesses.festival_religions`, funnel timestamps (above).
- **New:**
  - `segments` (new): id, name, filter jsonb, created_by.
  - `campaigns` (new): id, name, segment_id, channel, title, body, route, scheduled_at,
    status, approved_by.
  - `campaign_deliveries` (new): campaign_id, user_id, sent_at, opened_at, clicked_at,
    error.
  - `marketing_consents` (new): user_id, channel, granted_at, source, withdrawn_at.
  - `signup_attribution` (new): user_id, source, utm jsonb, play_install_referrer,
    referral_code.
  - `referral_codes` (new), `referrals` (new), `affiliates` (new), `affiliate_payouts`
    (new).
  - `standee_orders` (new): id, user_id, business_id, qty, amount, gst, payment_id,
    ship_name, ship_phone, ship_address, pincode, status, courier, awb, tracking_url, and
    a timestamp per status.
  - `standees` (new; ROADMAP 3b): code (unique), business_id, order_id, nfc_uid, status,
    paired_at.
  - The standee scan and tap counts come from `review_sessions` with a standee reference
    (new column, as with `qr_code_id`).

**Who can do it:**

- marketing: segments and campaigns (sending needs approval in v2), funnel, referrals.
- ops_admin (fulfilment): standee orders.
- billing: standee refunds and affiliate payouts.
- super_admin: all.

**Priority:**

| Item | Priority |
|---|---|
| Funnel view (read-only) | MVP-lite: fits in the A1 tenants work |
| Push and in-app broadcasts, segments, consents | v2 |
| Standee orders | v2, after the owner's standee decisions (chip, supplier, print, shipping, returns) |
| Email | v2 |
| WhatsApp broadcasts, referral, affiliate | later |

**Open questions:**

1. Email provider (for example Amazon SES, Resend, Zoho ZeptoMail) and a sending domain on
   revyneai.com.
2. Courier aggregator (for example Shiprocket) or a local courier?
3. Standee GST rate and HSN code (CA); shipping included in Rs 499 or extra?
4. Standee returns policy; is a lost standee replaced at a price?
5. Referral reward: free month, or a cash or affiliate commission?
6. WhatsApp Business number for marketing vs support (keep them separate?).

### 4.6 Analytics

**Purpose:** one honest view of growth and product use.

**Pages and screens (Analytics dashboard):**

- **Acquisition:** signups per day by source (`signup_attribution`), and Google-connect
  rate.
- **Activation:**
  - Definition: Google connected **and**, within 7 days, either a review-page visit or a
    reply posted.
  - Percent of each week's signups activated.
- **Retention:** weekly active owners (any `owner_actions` row or app session), plus
  week-N retention by signup cohort.
- **Churn:** paid to cancelled or expired, monthly; both logo churn and revenue churn.
- **MRR:** sum of active paid subscriptions normalised to a month (yearly divided by 12),
  split by provider and plan. Also new, expansion, contraction and churned MRR.
- **Cohorts:** a signup-week grid of retention and paid conversion.
- **Feature usage:**
  - `owner_actions` by kind per week;
  - review-page funnel: visits, then draft generated, then copied (`copied_at`), then
    opened Google (`opened_google_at`), from `review_sessions`;
  - QR scans (`review_qr_stats`);
  - weekly idea used vs dismissed (`post_suggestions.status`).
- **Review growth per tenant:** review count and average over time from
  `business_daily_stats` (4.2), and the change since joining RevYne. This is the number to
  show in sales material, aggregated and anonymised.
- **NPS:**
  - An in-app 0 to 10 survey at most every 90 days, after 30 days of use, with optional
    text.
  - It's about RevYne and never tied to Google reviews.
  - Results by plan and cohort.

**Data needed:**

- **Existing:** `auth.users`, `subscriptions`, `owner_actions`, `review_sessions`,
  `review_qr_codes`, `post_suggestions`.
- **New:**
  - `metrics_daily` (new): day, metric, dimension jsonb, value. Filled nightly by cron
    from SQL, so dashboards don't scan raw tables.
  - `app_sessions` (new, 4.9).
  - `business_daily_stats` (new, 4.2).
  - `nps_responses` (new): user_id, score, comment, asked_at, answered_at.
  - `signup_attribution` (new, 4.5).
  - `plans` (new, 4.4) for MRR.
- **Tools:** first-party data only. No third-party analytics SDK in the apps without a
  privacy-policy update and the owner's OK.

**Who can do it:** analyst, marketing, super_admin. billing sees MRR. support sees nothing
here.

**Priority:**

- MVP: a small KPI strip on the admin home (signups, connected, active in 7 days, paid,
  errors today, AI spend month to date).
- v2: the full dashboard, cohorts, MRR.
- Later: NPS.

**Open questions:**

1. Is the activation definition right?
2. OK to add `signup_attribution` and the Play install referrer to the apps (a
   privacy-policy line)?

### 4.7 Support desk

**Purpose:** answer owners quickly in one queue, keeping RevYne's promise of support
without sales calls.

**Pages and screens:**

- **Inbox:**
  - Tickets by status (open, waiting on owner, solved, closed), priority, channel,
    assignee, and SLA time left.
  - Ticket view: the thread, the tenant panel (plan, health, Google status, recent
    errors), notes, and actions (4.3).
- **Owner side** (both apps, for parity):
  - The Help sheet keeps its topic and message form. "Send" now creates a ticket through a
    new `support` edge function instead of opening `mailto:`.
  - The owner sees a "My requests" list with staff replies, and gets a push when staff
    answer.
  - Email stays as a fallback link.
- **Canned replies:** per topic, in English and Hindi, with placeholders (`{name}`,
  `{business}`). Staff edit before sending.
- **AI-suggested reply (v2):** a draft from the ticket text and the tenant's state. Staff
  must edit or accept it, and nothing sends automatically.
- **SLA (proposal):**
  - Paid plans: first response within 4 working hours.
  - Free plans: 1 working day.
  - Working hours: 10:00 to 19:00 IST, Monday to Saturday.
  - Breach warnings in the inbox.
- **WhatsApp inbox (later):**
  - WhatsApp Cloud API webhook into tickets, replies within the 24-hour service window,
    templates after that.
  - Needs the support WhatsApp number (FEATURE_PLAN D) and Meta business verification.
- **Email inbox (v2):** inbound email parsing into tickets.

**Data needed:**

- **Existing:** today the topic list and message come from `HelpSheet.tsx` (web) and the
  Android Help screen.
- **New:**
  - `support_tickets` (new): id, user_id, business_id, topic, status, priority, channel
    (`in_app`, `email`, `whatsapp`), assignee_staff_id, sla_due_at, first_response_at,
    solved_at, app_platform, app_version, created_at.
  - `support_messages` (new): ticket_id, author_type (`owner`, `staff`, `system`),
    author_id, body, internal (bool), attachment_path, created_at.
  - `canned_replies` (new): id, topic, language, title, body.
  - Owners read their own tickets and non-internal messages through RLS. Staff go through
    `admin-api`.
  - Attachments go to a private bucket `support-files` (new).

**Who can do it:** support, ops_admin and super_admin answer. Others can read a ticket
when linked from a tenant they can see.

**Priority:**

- MVP: in-app tickets on both apps, staff replies with push, canned replies, assignment.
- v2: SLA timers, AI drafts, email inbox.
- Later: WhatsApp inbox.

**Open questions:**

1. Support hours and SLA numbers?
2. The support WhatsApp number?
3. Hindi support from day one?

### 4.8 Content

**Purpose:** let staff change content that today needs an app release.

**Pages and screens:**

- **Festival calendar:**
  - Festivals with date per year, religion (matching `festival_religions` values),
    region, greeting guidance for the AI, and a "dates checked" status with source and
    checker.
  - Lunar dates still need checking against a panchang (FEATURE_PLAN A4 and E2).
  - Eid depends on moon sighting, so staff can move a date close to the day.
  - The festival list lives in the backend code today and moves to a table read by
    `gbp-suggestions`.
- **Post templates:**
  - Poster styles (4 exist in app code) and post text templates by business category.
  - Guardrails apply to every template:
    - no fake offers or prices;
    - no five-star imagery;
    - nothing that imitates Google results or AI chat answers;
    - no meme or TV-character templates (owner decision);
    - phone number off by default.
  - Video posts: yes, but only as owner-made or template-based short clips, never meme
    templates. Templates for them come later.
- **Language packs:**
  - A status board per language: keys total, translated, reviewed by a native speaker.
    Hindi: about 841 web keys plus 45 shared with Android, all "needs native check" in
    `I18N_REVIEW.md`.
  - Strings stay in the repo (`i18n/*.ts` and Android ARB or Dart files). The admin panel
    tracks review status and reviewer, and doesn't push strings over the air at first.
- **How-to videos:**
  - One short video per screen and language: upload, preview, active switch.
  - Today `lib/howto.ts` `HOWTO_VIDEOS` is an empty constant. Moving it to a table lets
    the owner add videos without a release.
  - Files go in a public bucket `howto` (new), small MP4s with captions.

**Data needed:**

- **New:**
  - `festivals` (new): id, name, date, year, religion, region, guidance, source,
    checked_by, checked_at, active.
  - `post_templates` (new): id, kind (`poster`, `text`, `video`), category, language, spec
    jsonb, active, reviewed_by.
  - `i18n_status` (new): language, key_count, translated, reviewed, reviewer, updated_at.
  - `howto_videos` (new): screen_key, language, url, duration_s, active.
  - A public RPC `get_howto_videos()` (new, security definer, public fields only) for the
    apps.
- **Existing:** `businesses.festival_religions`, `post_suggestions.festival`.

**Who can do it:** content edits; super_admin publishes festival dates and templates (a
second check, because they reach owners' drafts).

**Priority:** v2 (festival calendar and how-to videos first, since the owner is recording
videos). Later: templates and language board.

**Open questions:**

1. Who checks festival dates each year?
2. Who are the native reviewers for Hindi (and later languages)?
3. Are video posts an owner upload only at first?

### 4.9 Platform

**Purpose:** change app behaviour safely without a release, and make old builds update.

**Pages and screens:**

- **Feature flags:**
  - Key, description, on or off, rollout percent, allowlist of user ids, platforms, and a
    minimum app version.
  - Candidates today: `MORE_LANGUAGES_LIVE`, how-to videos, poster studio, Hindi beta.
- **Remote config:** key and value for things like the AI model name shown, reply-cap
  text, support hours, and the price table for AI cost estimates. Not for secrets.
- **Plan limits:**
  - These are code constants today:
    - AI reply drafts: 60 a day per business (`gbp-reviews`);
    - QR codes: 20 per business (trigger in `20261201000000`);
    - review-page rate limits.
  - Move them to `plans.limits` (4.4) so a plan change updates limits. Functions read
    limits through one cached helper.
- **App version and force update:**
  - Per platform: `min_supported_version`, `latest_version`, message, store link.
  - Android checks on start: below the minimum, it shows a blocking "Update RevYne" screen
    (with Play In-App Updates where available); below the latest, a soft banner.
  - Web checks the build hash and offers a reload.
  - **This has to ship in the first Play build, or old installs can never be forced.**
- **Announcements:**
  - Banner or card in the apps (title, body, link), by segment and platform, with start
    and end dates and dismissible or not.
  - Example: "Google is slow to show new reviews today."
- **Maintenance mode:** a flag the apps read to show a calm notice when the backend is
  down for a migration.

**Data needed:**

- **New:**
  - `feature_flags` (new).
  - `app_config` (new): key, value jsonb, public (bool).
  - `app_versions` (new): platform, min_supported, latest, message.
  - `announcements` (new).
  - `app_sessions` (new): user_id, platform, app_version, os_version, started_at. Written
    once a day per device by the apps through an RPC.
  - A public RPC `get_app_bootstrap(platform, version)` (new, security definer) that
    returns flags, public config, version rules and active announcements in one call.

**Who can do it:**

- ops_admin: flags and config.
- super_admin: force-update minimum and maintenance mode.
- marketing: announcements, with approval.

**Priority:**

- MVP: `app_versions` and the force-update check in both apps.
- v2: flags, config, announcements, limits in plans.

**Open questions:**

1. OK to add a blocking update screen to Android before the first Play release?

### 4.10 Security, privacy and compliance

**Purpose:** staff access that is small, provable and lawful.

**Staff roles and permissions:** see the matrix in section 5. Roles live in `admin_staff`
(new): id (staff auth id), email, name, role, active, mfa_required (always true),
created_by, created_at, last_seen_at.

**SSO and two-factor:**

- Google sign-in (Vistrow accounts) plus required TOTP. A hardware security key is
  optional later.
- Removing a staff member: set `active = false` and their sessions die on the next call.
- A quarterly access review lists staff and roles for the owner to confirm.

**The admin audit log:** as in 3.4.

- Pages: search by staff, tenant, action and date; export for an investigation
  (super_admin only, itself logged).
- Retention: at least 1 year (see the retention table below).

**Personal data handling:**

| Class | Where | Admin default |
|---|---|---|
| Owner data | `profiles`, `businesses`, `gbp_connections.google_email` | Visible to support and above; masked for analyst |
| Customer data | `private_feedback`, `review_requests`, `review_sessions.customer_words` and `draft` | Masked; reveal with a reason, logged |
| Google content | live reviews and profile; `notifications` text for 30 days | Not shown without the owner's support-access grant |
| Secrets | `gbp_connections.*_enc`, vault | Never selected |

**Further handling rules:**

- No personal data in admin URLs or query strings (ids only).
- No CSV export of customer data.
- Exports go to the owner, not staff.
- Staff laptops: disk encryption and a screen lock (policy, not code).

**India's DPDP Act 2023 and DPDP Rules 2025** (**verify** with a lawyer; summary from
what I know as of 2026):

- **Roles:**
  - For owners' data, RevYne is a **Data Fiduciary**.
  - For customers' data on the review page (private messages, review requests), RevYne
    probably acts for the owner as a **Data Processor**. The terms and privacy drafts
    should say so (legal review is already a launch blocker).
- **What the admin panel needs:**
  - **Data requests** (`data_requests`, new): access, correction, erasure, grievance, with
    due dates and status.
  - **Grievance contact:** a named grievance contact published on the website.
  - **Breach response:** a runbook (it fits `SECURITY_LAUNCH_RUNBOOK.md`), an incident
    log, and owner notifications through push and email. Under the Rules, the Board and
    affected people are told without delay, with a fuller report to the Board within 72
    hours (**verify**).
  - **CERT-In:** its 2022 directions ask for cyber incidents to be reported within 6 hours
    and for logs to be kept 180 days (**verify** whether they apply).
  - **Consent records** for marketing (`marketing_consents`, 4.5), separate from service
    messages.
- **Privacy-policy wording for usage logging (needed before `app_events` ships):**
  - **What is logged:**
    - action events (a report downloaded, a poster made, a keyword check run, a setting
      changed, a help request opened), with the app platform and version;
    - error and AI-usage records (`function_errors`, `ai_usage`);
    - the sign-in and last-active times.
  - **What is never logged:** review or message text, customer names and phone numbers,
    the owner's WhatsApp alert number, the content of posts, or IP addresses (the review
    page already stores only a hash).
  - **Why:** to run and secure the service, fix errors, answer support, control AI cost,
    and understand which features are used. Not for advertising, and no third-party
    analytics SDK.
  - **How long:** the event table 13 months; errors 90 days; the support and audit
    records per the retention table above.
  - **Who can see it:** RevYne staff with a role that allows it. The audit log records
    each look at an individual tenant.
  - **The owner's rights:** access, correction and erasure through `data_requests`.
  - **Where:** the same wording goes in the in-app privacy link and `apps/website`
    privacy page, and the Play Data safety form must match (it asks about "app activity"
    and "diagnostics"). Legal review is already a launch blocker, so this joins it.
- **Timing:** the Rules were notified in November 2025 with most duties starting about 18
  months later, around May 2027 (**verify**). Build to them now; it costs little.

**Retention (proposal; owner and lawyer to confirm):**

| Data | Today | Proposed |
|---|---|---|
| `notifications` | 30 days (cron) | Keep |
| `review_requests` | 90 days (cron) | Keep |
| `review_sessions` | No limit | 24 months, then delete or strip `customer_words` and `draft` |
| `private_feedback` | Until the owner deletes | 24 months |
| `owner_actions` | Until account delete | Keep while the account exists |
| `ai_usage`, `google_api_calls_hourly` | (new) | 13 months |
| `function_errors` | (new) | 90 days |
| `support_tickets` | (new) | 2 years after closing |
| `admin_audit_log` | (new) | 3 years (at least 1, for the DPDP Rules and CERT-In logs, **verify**). No foreign keys, survives tenant delete |
| `invoices`, `payments`, `refunds` | (new) | 8 years: GST records about 6 years, Companies Act books 8 years (**verify** with the CA). Snapshot buyer details, no cascade |
| `exports` bucket files | (new) | 7 days |
| Deleted accounts | Hard delete now | Keep only invoices, payments and a hashed audit trail |

**Who can do it:** super_admin manages staff and roles, the audit-log export and data
requests. support handles access and correction requests.

**Priority:**

- MVP: staff table, roles, MFA, audit log, masking and reveal, `data_requests`.
- v2: hash chain, second approver, quarterly access review page, retention crons for the
  new tables.

**Open questions:**

1. Lawyer for the DPDP and terms review?
2. Who is the grievance officer?
3. Retention periods above?
4. Staff count for the next 6 months (it decides how fine the roles need to be)?
5. Usage logging: OK to log action events for every owner (see the wording above), with
   the privacy policy and Play Data safety form updated first? Any event you never want
   logged?

### 4.11 Several businesses per account, franchise, agency, white-label, API

**Purpose:** grow beyond one owner with one shop without rebuilding the data model later.

**Today:**

- `businesses.owner_id` has no unique key, so several businesses per owner already fit in
  the table.
- But `gbp_connections` is one Google account per user, `subscriptions` is one per user,
  and both apps assume one business.
- Every RLS policy is "`owner_id = auth.uid()`".

**The plan:**

- **A27, several businesses (v2):**
  - The apps get a business switcher.
  - `gbp-connect` claims more than one location for the same Google account.
  - Decide whether a plan covers one business, with add-ons per extra business, before
    billing ships. RevmeAI sells a franchise plan as +2 businesses.
  - Admin: a businesses tab per tenant, already in 4.1.
- **Team members and agencies (later):**
  - `business_members` (new): business_id, user_id, role (`owner`, `manager`, `staff`),
    invited_by, created_at.
  - A helper `is_business_member(business_id, min_role)` (new, security definer).
  - Every tenant policy moves from `owner_id` to that helper, in **one** carefully tested
    migration with the two-account RLS test (ROADMAP 0.8) extended to three roles.
  - Google side: each member who connects Google brings their own token, so
    `gbp_connections` would become per user and location.
- **Franchise and agency accounts (later):**
  - `organizations` (new): id, name, type (`franchise`, `agency`), billing owner, GSTIN.
  - `organization_businesses` (new).
  - Admin: org page with businesses, seats, one invoice.
  - Moving a business between accounts always needs the new owner to prove Google access
    by connecting, never a staff move alone.
- **White-label (later):**
  - The review page on the agency's domain, with its logo and colours.
  - RevYne still keeps the no-gating, every-rating Google button on the page.
  - `organizations.branding` (new jsonb) and a custom-domain list.
- **API and webhooks (later):**
  - `api_keys` (new, hashed, scoped, per organisation), `webhook_endpoints` (new),
    `webhook_deliveries` (new, with retries).
  - Events: `review_page.visit`, `private_feedback.created`, `post.published`,
    `subscription.changed`.
  - Never send Google review text beyond what Google's terms allow (**verify**).
  - Admin: key list and revoke, delivery log.

**Who can do it:** super_admin (org and white-label setup), support (view), billing (org
invoices).

**Priority:** A27 data decisions are needed **before billing v2**. A27 build is v2;
agency, white-label and API are later.

**Open questions:**

1. Price for an extra business?
2. Do agencies pay for their clients or do clients pay?
3. Is white-label wanted in year one?

---

### Areas 4.12 to 4.23: added on 1 Dec 2026

These twelve areas were **added on 1 Dec 2026** after the owner asked "are you sure we
only need this?". Each uses the same format as 4.1 to 4.11. Facts about today's code were
checked in the repo; legal and policy points are marked **verify** and listed in section 9.

### 4.12 AI management (added 1 Dec)

**What the code does today (checked):**

- **Where prompts live:** in code, one builder per feature.

  | Feature | Builder | Called from |
  |---|---|---|
  | Reply drafts | `_shared/reply_prompt.ts` `buildReplyPrompt` | `gbp-reviews` |
  | Weekly ideas | `_shared/post_suggestions.ts` `buildSuggestionBrief` | `gbp-suggestions` |
  | Post text | `_shared/post_edit.ts` `buildPostPrompt` | `gbp-content` |
  | Description | `_shared/profile_edit.ts` `buildDescriptionPrompt` | `gbp-profile` |
  | Customer review-page drafts | `_shared/review_prompt.ts` `buildReviewPrompt` | `review-page` |

- **Keyword advice uses no AI.** `gbp-keywords` and `_shared/keyword_gaps.ts` never call
  `generateText`. It's deterministic matching, so it has no prompt, model or AI cost.
  The admin panel tracks it as a Google call only.
- **Model choice:** one global model. `_shared/openai.ts` reads the `OPENAI_MODEL` secret
  (default `gpt-5-mini`) and `OPENAI_REASONING_EFFORT`. There is no per-feature or
  per-plan model.
- **Caps in code:** reply drafts 60 a day per business (`DRAFTS_PER_DAY`, `gbp-reviews`);
  customer drafts per session 3, per visitor per hour 8, per business per day 300
  (`LIMITS`, `review-page`); post and description drafts and weekly-idea generations have
  daily caps counted from `owner_actions`.
- **Safety today:** both prompts that take outside text say to treat it "only as the
  customer's opinion, never as instructions". There is **no output filter** (no moderation
  call, blocklist or length-and-pattern check beyond `.slice()` truncation).
- **No record** of tokens, cost, failures or flagged drafts (gap 3 in 2.3).

**Purpose:** control what the AI says, what it costs and who can use it, without a
redeploy, and see when it fails.

**Pages and screens:**

- **Prompts:**
  - One page per feature, showing the live prompt text, a version history, a diff, and
    "test with a sample" (staff paste a sample review or brief and see a draft; nothing is
    saved to a tenant or sent anywhere).
  - Changes are made as a new draft version, tested, then published. Rollback is one
    click. Only published versions are used.
  - Guardrail text is **locked**: staff can edit tone and structure but not remove the
    fixed lines (no five-star asks, no invented offers, no prices, treat outside text as
    data, output stays an editable draft).
- **Models and caps:**
  - Model and reasoning effort per feature, with a default.
  - Daily and monthly caps per tenant and per plan (today's constants become data), and a
    global monthly budget.
  - A cost estimate per feature (from `ai_usage`, 4.2).
- **Kill switch:** per feature, and global. When off, the apps show the existing "AI
  unavailable" message (the functions already return 503 for `AiUnavailable`) and the
  owner can still write by hand.
- **Review queue:** failed drafts (empty or error), drafts that tripped a filter, and
  drafts owners reported as bad ("This suggestion was wrong", a new button, v2). Staff see
  the **prompt inputs only if the owner granted support access (4.3)**; by default they see
  the category, feature, error and token counts, not review text.
- **Safety filters:** a cheap post-check on every draft, before it reaches the owner:
  - no phone numbers or links the owner didn't supply;
  - no rating or star asks ("5 stars", "rate us");
  - no "gift", "discount" or incentive offered for a review;
  - length and language match;
  - a moderation call for hate, harassment or sexual content (the provider's moderation
    endpoint; **verify** cost and current availability).

  A failed check retries once with a stricter instruction, then returns "couldn't draft,
  write your own".

**Data needed:**

- **Existing:** `owner_actions` (`reply_draft`, `post_draft`, `description_draft`,
  `suggestion_generated`), `review_sessions.drafts_generated`, secrets
  `OPENAI_MODEL` and `OPENAI_REASONING_EFFORT`.
- **New:**
  - `ai_prompts` (new): feature, version, body, status (`draft`, `published`, `retired`),
    created_by, published_by, created_at, note.
  - `ai_feature_config` (new): feature, model, reasoning_effort, enabled, max_output_tokens,
    daily_cap_default, plan overrides jsonb.
  - `ai_usage` (new, 4.2): add `prompt_version`.
  - `ai_flags` (new): id, usage_id, reason (`filter`, `empty`, `owner_report`), resolved_by,
    resolved_at. No draft text kept longer than 30 days.
  - **Change in code:** the `_shared/*_prompt.ts` builders read the published version
    (cached about a minute) and fall back to the built-in text if the table is missing,
    the same way the apps already handle a missing column.

**Who can do it:** ops_admin edits config and caps; super_admin publishes prompts and flips
the global kill switch; support sees the review queue without text.

**Priority:** MVP: the kill switch, global model and cap config, and `ai_usage` (already in
A2). v2: prompt versions, the review queue and safety filters. Later: per-plan models and
A/B prompts (4.19).

**Open questions:**

1. Monthly AI budget and per-tenant daily caps by plan?
2. Is a second AI provider wanted as a fallback if OpenAI is down?
3. OK to add a "this suggestion was wrong" button to both apps?
4. OpenAI data terms: does the account have zero-retention, and does the privacy policy
   say customer words go to an AI provider outside India (4.10, **verify**)?

### 4.13 Policy and abuse (added 1 Dec)

**What the code does today:**

- **Gating can't be built into the review page.** `apps/review-web/app.js` shows the
  Google button for every rating, and the rule is in `CLAUDE.md`. So the realistic
  policy risk is **how tenants use RevYne around the page**, not the page itself.
- **Rate limits exist** on the review page (`LIMITS` in `review-page`), keyed by a hashed
  visitor id.
- **No tenant status.** There is no `suspended` flag on `businesses`, `profiles` or
  `subscriptions`; the only block is deleting the account.

**Purpose:** protect RevYne's Google access (OAuth app and API quota are shared by all
tenants, so one abusive tenant can hurt everyone) and stay inside Google's review policy.

**What to watch for, and from which data:**

| Signal | Source | Note |
|---|---|---|
| Review requests sent in bulk, or the same numbers again and again | `review_requests` (`business_id`, `created_at`, `country`; hashed number to count repeats, new) | Google treats mass solicitation and fake engagement as policy breaches (**verify** wording) |
| Rating pattern that looks filtered: nearly all 5-star visits go to Google while low ratings rarely do | `review_sessions` (`rating`, `opened_google_at`) per business | RevYne never blocks the button, but a business telling customers "only good ones" is outside the page. Flag for a human look, never auto-act |
| Review-page visits with no real traffic (bots, one visitor many times) | `review_sessions.visitor_hash`, counts per hash | Rate limit already caps drafts |
| Replies posted in unusual volume or copy-paste text | `owner_actions` `reply_posted` count per hour | Google may read bulk replies as spam (ROADMAP competitor notes) |
| Posts with incentive or offer wording | not stored (post text isn't kept) | Only through the post draft filter (4.12) and the owner's own confirm |
| Customer-written text with abuse in `private_feedback` | `private_feedback.message` | Owner's own inbox; staff look only on a complaint (4.14) |
| A location claimed by someone else (dispute) | `businesses.gbp_location` unique key | See "release claimed location" in 4.3 |

**Pages and screens:**

- **Abuse queue:** flagged tenants with the signal, the numbers, the date, and an action
  list. Rules are simple thresholds that staff tune (stored in `app_config`), never an AI
  verdict.
- **Tenant action:** warn (an in-app notice and email), limit (turn off bulk features such
  as review requests above a daily number), suspend (below), or no action with a note.
- **Suspend or ban:**
  - **What suspend does:** the tenant's apps show a calm notice and read-only data; the
    server refuses write actions (`gbp-reviews` reply, `gbp-content`, `gbp-profile`
    update, `review-page` still works for customers so printed QR codes don't break and
    the Google button stays). The scheduler skips their posts.
  - **Reasons:** a list (policy breach, payment fraud, abuse of staff, legal request,
    security), with a free-text note, a staff name and a date. Always an audit row.
  - **What the owner sees:** the reason in plain words, what they can still do (export and
    delete their data), and how to appeal.
  - **Ban:** suspend plus the Google email and `gbp_location` blocked from reconnecting.
    Only super_admin.
- **Appeals:** a ticket type (4.7) linked to the suspension. A second staff member
  decides; the outcome and time are logged. Target: answer within 3 working days (to
  confirm).
- **Google policy compliance page:** a checklist for staff (the owner-approves-everything
  rule, no gating, no incentives, no fake reviews, data storage limits), with the date it
  was last reviewed, plus links to the policies. It isn't automation: it's the record that
  RevYne checked.
- **Google-side flags:** when Google rejects a post or photo (`scheduled_posts.error`,
  `google_changes`, "Rejected by Google" states) or removes a review, count them per tenant
  and show the trend.

**Data needed:**

- **Existing:** `review_requests`, `review_sessions`, `owner_actions`, `scheduled_posts`,
  `private_feedback`.
- **New:**
  - `tenant_status` (new): user_id, status (`active`, `limited`, `suspended`, `banned`),
    reason_code, note, since, set_by, appeal_ticket_id. No cascade to `auth.users`.
  - `abuse_flags` (new): id, business_id, signal, value, window, status, reviewed_by.
  - `review_requests.phone_hash` (new column): hash of the number plus a secret, for repeat
    counts without keeping extra personal data.
  - `blocked_identities` (new): hashed Google email or `gbp_location`, reason, set_by.
  - Server checks: one shared `_shared/tenant_gate.ts` (new) called by every writing
    function.

**Who can do it:** support flags and warns; ops_admin limits; super_admin suspends or
bans and decides appeals (with a second approver in v2).

**Priority:** MVP: `tenant_status` and the suspend check in the functions (a tenant may
need stopping on day one), plus manual flagging with notes. v2: abuse queue, thresholds
and appeals. Later: Google-side removal trends.

**Open questions:**

1. Which behaviours get a warning first, and which an immediate suspend?
2. How long may an appeal take, and who decides?
3. Should a suspended tenant keep their review page live? (The plan says yes so printed
   QR codes keep working.)
4. Limits on review requests per day (for example 50)?

### 4.14 End-customer data (not tenants) (added 1 Dec)

**Who they are:** the people who scan a QR or open a review link: a business's customers.
They never sign up. RevYne holds some of their data on the business's behalf.

**What exists today (from the migrations):**

| Data | Table and columns | Retention today | Who sees it |
|---|---|---|---|
| Customer's rating, highlights, own words, language, AI draft, whether they copied it or opened Google | `review_sessions` (`rating`, `highlights`, `customer_words`, `language`, `draft`, `copied_at`, `opened_google_at`) | **No limit** | Owner (RLS) |
| Hashed visitor id (not the IP) | `review_sessions.visitor_hash`, `private_feedback.visitor_hash` (sha256 of IP, business and day) | No limit | Nobody in the apps |
| Private message, optional name and phone or email | `private_feedback` (`message`, `contact_name`, `contact`) | Until the owner deletes | Owner |
| Request log: customer's phone and first name | `review_requests` (`phone`, `customer_name`, `country`) | 90 days by cron | Owner |
| Customer's number in WhatsApp alerts | none: `whatsapp_alert_log` holds no numbers | n/a | n/a |

**Purpose:** treat customers' data with the care DPDP asks for, even though they aren't
RevYne's users, and have a way for a customer to ask for their data to be deleted.

**Pages and screens:**

- **Customer data requests (staff):** a queue for requests from a customer to the
  business or to RevYne ("delete what you hold about me"):
  - Intake: a form on `apps/website` ("Customer privacy request": phone or email used, the
    business name, what they want) and the privacy email. There's no way to find a customer
    by name, so staff search by the contact they gave across `private_feedback.contact`,
    `review_requests.phone` and `contact_name`.
  - Action: show matching rows (masked), the owner's business, then delete or correct on
    the customer's verified request, and tell the owner. Every step is an audit row.
  - Time: acknowledge within days and complete within a set period (**verify** the DPDP
    Rules' timelines).
- **Customer-data inventory** (read-only page): the table above, kept up to date, so
  anyone can answer "what do we hold and for how long".
- **Retention controls:** the retention values (4.10) as data, not constants, with a
  nightly job for each.

**Handling rules:**

- **Role:** RevYne is most likely the data processor for what a customer gives a business.
  The owner is the data fiduciary and decides; the terms and privacy pages must say so
  (**verify** with a lawyer, 4.10).
- **Minimise:**
  - Review requests: keep 90 days as today. Store `phone_hash` for the repeat check and
    drop the number itself on schedule.
  - `customer_words` and `draft`: after 24 months (4.10), delete or blank them; keep the
    counts and rating.
  - `private_feedback.contact`: encourage the owner to delete after replying; blank after
    24 months.
- **Mask in the admin panel:** names, numbers and messages show masked
  (`+91 98••• ••210`), reveal needs a reason and a ticket or request (4.3).
- **No customer data in exports to staff, logs, events or error messages** (4.2, P2.1).
- **Deletion cascades:** deleting a business or account already removes all of the above;
  a customer's own request removes only their rows.
- **Notice on the review page:** a short line under the private-message form saying who
  receives it and how long it's kept, with a link to the customer privacy request page.
  (Review-page change in `apps/review-web`, then sync to `apps/website`.)

**Data needed:**

- **Existing:** the tables above.
- **New:**
  - `customer_requests` (new): id, type (`access`, `erasure`, `correction`), contact_hash,
    business_id (when known), status, received_at, due_at, completed_at, staff_id, result
    note. No customer's contact kept after completion (only the hash).
  - `review_requests.phone_hash` (new, also 4.13).
  - Retention jobs (cron) for `review_sessions` and `private_feedback` (new).

**Who can do it:** support handles requests; super_admin approves deletions of data the
owner wants kept and sets retention. Owners can delete their own rows today.

**Priority:** MVP: the intake form and a manual queue (`customer_requests`), masking and
reveal rules. v2: retention jobs and the review-page notice. Later: a customer self-service
link.

**Open questions:**

1. Is RevYne the processor, and does the owner's terms acceptance cover it?
2. Retention for `review_sessions` and `private_feedback` (24 months is a proposal)?
3. Should the review page show a privacy line today (even before the DPDP deadline)?
4. Who answers customers who write to RevYne directly: staff or forward to the owner?

### 4.15 External platform approvals (added 1 Dec)

**Purpose:** RevYne depends on approvals outside its control. Losing one stops the product
for every tenant, so the admin panel tracks them like infrastructure.

**What exists today (HANDOFF section 4, 8C):**

- **Google OAuth app:** project `revyne-513306`, consent screen External, **status
  Testing**, so only listed test users (up to 100) can sign in. Verification with a demo
  video is a launch blocker.
- **Business Profile API:** approved, 300 queries per minute (QPM) for the project.
- **WhatsApp:** code for owner alerts exists (`_shared/whatsapp*.ts`; templates
  `revyne_*`), off unless the WhatsApp secrets are set. No Business account state is
  recorded anywhere.
- **Meta (Facebook and Instagram):** out of scope for now (A30).
- **Places API:** not enabled (A10).

**Pages and screens (a "Platforms" page):**

| Platform | What staff track | Source |
|---|---|---|
| Google OAuth verification | Status (testing, in review, verified), consent screen branding done, scopes approved, test-user count (of 100), demo-video link, reviewer emails and dates | A manual form (these live in the Google Cloud console and have no API RevYne reads); staff update it |
| Business Profile API access | Project, QPM limit, 429 count (from `google_api_calls_hourly`, 4.2), last quota increase request | Manual plus the Google call counter |
| Token revocations | Tokens revoked by owners in Google, expired refresh tokens (`invalid_grant`), per day and per tenant | `gbp_connections.last_error_code` (new, 4.1); `app_events` `gbp_reconnected` |
| Google OAuth test-user list | Who is on it, so staff don't lose count before verification | Manual |
| WhatsApp Business (WABA) | Number, display-name status, quality rating (green, yellow, red), messaging limit tier, template list with approval status (approved, pending, rejected), per-category pricing | Meta's WhatsApp Business Management API, read on a schedule (**verify** the endpoints); manual until then |
| WhatsApp delivery | Sent, delivered, failed, blocked counts | `whatsapp_alert_log` (`status`) today; delivery receipts from the webhook later |
| Meta app review (later) | Permissions requested, review state, business verification | Manual |
| Places API (later) | Billing enabled, key restrictions, monthly spend | Manual |
| Play Console | See 4.16 | n/a |

- **Alerts:** a banner for any platform that's red or about to expire. WhatsApp quality
  dropping to yellow pauses non-essential sends automatically.
- **Renewals and expiries:** domain (`revyneai.com`), certificates, Google Cloud billing,
  Play developer fee, WhatsApp template re-approvals: a list with owner and due date.

**Data needed:**

- **Existing:** `gbp_connections`, `whatsapp_alert_log`, secret names only (never values).
- **New:**
  - `platform_status` (new): platform, item, status, detail, link, updated_by,
    updated_at, due_at.
  - `platform_status_history` (new, append-only).
  - `whatsapp_templates` (new): name, language, category, status, last_checked_at.
  - A scheduled function (new, v2) reading WhatsApp quality with the owner-held token. **Ask
    before creating any secret** (CLAUDE.md).

**Who can do it:** super_admin and ops_admin edit; everyone on staff can read the status.

**Priority:** MVP: the manual Platforms page and the OAuth status and test-user count (a
verification launch blocker). v2: Google call quota view, WhatsApp status read.
Later: Meta, Places.

**Open questions:**

1. Who owns each approval, and where are the passwords and sign-ins kept (a password
   manager, not this panel)?
2. WhatsApp: separate numbers for owner alerts, support and marketing?
3. Is a Google Business Profile quota increase needed before launch?

### 4.16 App store and app quality (added 1 Dec)

**What exists today (checked in code):**

- **Crash and error reporting: none.**
  - **Android:** `apps/mobile/pubspec.yaml` has `firebase_core` and `firebase_messaging`
    only, no Crashlytics, no Sentry. `android/app/build.gradle.kts` applies the
    `google-services` plugin (for push), and there's no `FlutterError.onError`,
    `runZonedGuarded` or `PlatformDispatcher.onError` handler in `lib/`.
  - **Web:** no error reporter (search found only image `onError` handlers, no Sentry and no
    global `window.onerror` handler).
  - **Backend:** only `console.error` (gap 4 in 2.3).
  - ROADMAP 1.5 and HANDOFF 8D both list "crash monitoring (Crashlytics) and CI" as not
    done.
- **App version:** not recorded anywhere (2.3 gap 8).
- **Play Console:** RevYne isn't on the Play Store yet (HANDOFF 8C), so no store reviews
  exist.

**Purpose:** know whether the app is crashing or disliked, and release carefully.

**Pages and screens (a "Quality" page):**

- **Crashes and ANRs (Application Not Responding):**
  - Crash-free users and sessions by app version, top crash clusters with a stack summary,
    ANR rate, and which tenants are affected (by an anonymous user id, then the tenant).
  - Source options: Firebase Crashlytics (free, the project already uses Firebase for
    push, `revyne-234e1`), or Sentry. Recommended: **Crashlytics for Android** and a small
    web error reporter that posts to `function_errors`-style storage.
  - Also Play Console's own Android vitals (crash and ANR rates against Play's bad-behaviour
    thresholds, **verify**).
- **Play Console reviews and ratings** (after launch):
  - Rating over time, new reviews with a reply box. Replies are **public**, so staff draft
    here and a person posts them in Play Console; the panel doesn't post.
  - Source: the Play Developer API reviews endpoint, read-only (**verify** limits), or
    manual until then. Reviews are linked to a ticket (4.7) when they report a problem.
  - Rule kept: **never ask for five stars** in the app, in replies or in any message.
- **Staged rollouts:** a release table (version, date, track, percent of users, status
  `halted`, `rolling`, `full`), with a "halt" note and the crash-free rate next to each
  percent. The rollout itself is changed in Play Console. Pairs with force-update (4.9).
- **Releases and changelog:** version, what changed (plain words), date, and the
  migrations and function versions that shipped with it. Today those are tracked in
  chat (for example "gbp-reviews v10 deployed by APK"); this page is the record.
- **Web:** release hash of `revyne-app`, and web error rate.

**Data needed:**

- **Existing:** `device_tokens.platform`, `updated_at`.
- **New:**
  - `app_sessions` (new, 4.9): version, OS, device model band.
  - `app_releases` (new): platform, version, build, released_at, track, rollout_percent,
    status, notes, migrations text[], functions jsonb.
  - `client_errors` (new, web): at, version, route, message (trimmed), stack hash. Written
    through a rate-limited RPC (no personal data).
  - Crashlytics and Play data are read in their consoles or by API, and only aggregates
    are copied into the panel.
- **Code work needed (not in the admin panel):** add Crashlytics to the Android app and
  the three error handlers, and a global error handler on web.

**Who can do it:** ops_admin and super_admin; support reads crash info for a ticket.

**Priority:** MVP: crash reporting added to Android and web (cheap, and needed before the
Play launch), `app_releases`, version in `app_sessions`. v2: Play reviews, Android
vitals on the panel. Later: automated halt suggestions.

**Open questions:**

1. Crashlytics (free, Google) or Sentry (paid, more detail)?
2. Does the privacy policy and Play Data safety form need a "crash logs" line? (Yes if
   Crashlytics is added, **verify**.)
3. Who replies to Play reviews, and in which languages?

### 4.17 Reliability (added 1 Dec)

**What exists today:**

- **Project:** `revyne-dev` on the **Free plan** in Mumbai. `revyne-prod` doesn't exist yet
  (HANDOFF section 3).
- **Backups:** nothing documented in the repo. Supabase Free has **no** point-in-time
  recovery and its backup options are limited (**verify** current plan details). The Pro
  plan has daily backups; point-in-time recovery is a paid add-on (**verify**).
- **Restore tests:** none.
- **Status page, incident log:** none. `SECURITY_LAUNCH_RUNBOOK.md` exists for launch
  security.
- **Monitoring:** only the cron history (`cron.job_run_details`) and the Supabase
  dashboard.

**Purpose:** a tenant's data survives mistakes and outages, and owners are told the truth
when something is down.

**Pages and screens (a "Reliability" page):**

- **Backups:**
  - Last backup time and size, retention, and the last **restore test** result (date, who,
    how long it took, what was checked).
  - Source: a scheduled check through the Supabase Management API (read-only) or manual
    entry until then. **Ask before creating a management token** (CLAUDE.md).
  - Rules to set before launch: daily backups on `revyne-prod` (Pro plan), point-in-time
    recovery if the recovery-point target needs it, and an **off-Supabase copy** (a
    nightly `pg_dump` of the tables that matter to a private bucket elsewhere, encrypted,
    kept for 30 days).
  - Never copy `gbp_connections` refresh tokens to an unencrypted place. They're already
    encrypted with `GBP_TOKEN_KEY`; the key and the data must be backed up in **different**
    places, and a lost key means every owner has to reconnect.
- **Disaster-recovery drill:** a scheduled drill (quarterly), a written runbook (restore to
  a new project, re-point the apps and functions, re-deploy, re-set secrets, re-create
  cron jobs and the vault `scheduler_secret`), and a record of each drill with timings.
  Targets to agree: recovery time (for example 4 hours) and recovery point (for example 24
  hours).
- **Status page:**
  - A public page (for example `status.revyneai.com`, or a simple page on `apps/website`)
    showing app, sign-in, Google connection, AI, review page and scheduled posts.
  - Staff set the state and write updates; automated health checks (a function that pings
    each service) can flip a component to "degraded".
  - Also feeds the in-app announcement banner (4.9): "Google is slow to show new reviews
    today."
- **Incident log:**
  - Fields: started, detected, resolved, severity, affected tenants, cause, fix,
    follow-ups, and whether personal data was involved (starts the DPDP breach clock,
    4.10).
  - A post-incident review for every severe one.
- **Health checks:** an uptime ping on each edge function and the review page, with alerts
  to staff (email now, WhatsApp later). Cron lag and queue alarms already in 4.2.
- **Capacity and limits:** the Supabase plan limits (database size, egress, edge-function
  invocations, auth monthly active users), and the OpenAI and Google quotas, against the
  current use, with a "days until limit" estimate.

**Data needed:**

- **Existing:** `cron.job_run_details`, `net._http_response`.
- **New:**
  - `backup_checks` (new): at, kind (`daily`, `pitr`, `offsite`, `restore_test`), status,
    size, duration, note, checked_by.
  - `incidents` (new), `incident_updates` (new): public flag and text for the status page.
  - `service_status` (new): component, state, since, message, public.
  - `health_checks` (new): component, at, ok, latency_ms.
  - `platform_limits` (new, or `app_config`): limit name, ceiling, last value.

**Who can do it:** ops_admin runs and records checks and incidents; super_admin signs off
the DR drill and public statements; support reads the status.

**Priority:** MVP: the backup and restore-test record (manual), the incident log, and the
decision to run `revyne-prod` on Pro with backups. v2: the public status page, health
checks. Later: automated restore tests, capacity forecasts.

**Open questions:**

1. Recovery targets: how much data loss and how much downtime can RevYne accept?
2. Pro plan with point-in-time recovery, or Pro daily backups plus an off-site dump?
3. Who is on call, and how are they reached out of hours?
4. A public status page address (a subdomain needs DNS, which isn't pointed yet)?

### 4.18 Sales and leads (added 1 Dec)

**What exists today (checked):**

- **"Get early access"** on `apps/website` and on the web app's phone notice is a
  `mailto:hello@vistrow.com` link with a prefilled subject and body ("Business name,
  City"). Nothing is stored; the email lands in an inbox. The contact page and the
  footer link to the same address.
- There is no signup form, no lead table and no trial.
- The brand promise: **no sales calls** and no bundled promo consent (FEATURE_PLAN rules,
  CLONE_SPEC section 1).

**Purpose:** don't lose a lead, and answer every lead once, politely, by the channel they
chose, without pressure.

**Pages and screens:**

- **Leads inbox:** every early-access and contact request, with name, business, city,
  category, how they found RevYne (`utm`, `?ref=`, referral code), status (new, replied,
  onboarding, signed up, not now, spam), and the staff reply history. Sources:
  - a real form on the website posting to a small edge function (new) instead of `mailto:`,
    so leads are stored;
  - hello@ inbound email (parsed into the inbox, v2);
  - the phone notice "Get early access" on web.
- **Follow-ups:** a reminder list: reply within one working day, one follow-up after 3
  days **only if the lead asked to be contacted**, then stop. No calls unless the lead
  asked for a call in writing. No dialler.
- **Trials:** a trial is a `subscriptions` row with a plan and `trial_ends_at` (4.4). The
  panel shows trial start, days left, activation (4.6), and the standard reminders (a
  plain "your trial ends on <date>", never urgent countdowns or "bonus days" banners, a
  pattern the RevmeAI study says to avoid).
- **Waitlist and invite codes:** until OAuth verification, only 100 test users can sign in,
  so the panel manages an **invite list** (email, status, invited date, Google test-user
  added yes or no). This ties to 4.15.
- **Conversion view:** leads to signups to activated to paid, by source (4.6).
- **Consent:** each lead states what they agree to (reply to this request; marketing only
  if ticked, separate, default off). Stored with the lead (`marketing_consents`, 4.5).

**Data needed:**

- **Existing:** none (email only).
- **New:**
  - `leads` (new): id, name, business_name, city, category, phone, email, source, utm
    jsonb, message, status, consent_reply, consent_marketing, assigned_to, created_at.
  - `lead_events` (new): lead_id, type, staff_id, note, at.
  - `waitlist_invites` (new): email, status, invited_at, test_user_added_at, user_id when
    they sign up.
  - A `lead-capture` edge function (new, public, rate-limited, CORS for the website
    origins, honeypot field for spam).

**Who can do it:** marketing and support; super_admin sees all. Contact details are
masked in lists.

**Priority:** MVP: the lead form storing leads and the inbox (because hello@ email is the
only channel today and it's easy to lose), plus the invite list for the 100-test-user
limit. v2: follow-up reminders, conversion view. Later: email inbox parsing.

**Open questions:**

1. Is a form on the website OK in place of `mailto:` (it needs a privacy line)?
2. Trial length, and does a trial need a card or mandate?
3. Who answers leads and in what hours, and in which languages?
4. Is a call ever offered, and only if the lead asks in writing?

### 4.19 Experiments (added 1 Dec)

**What exists today:** nothing. Flags such as `MORE_LANGUAGES_LIVE` and `HOWTO_VIDEOS`
are constants in app code. 4.9 plans `feature_flags` but only as on or off with an optional
percent.

**Purpose:** roll features out to a few tenants first, and compare versions with real data,
without breaking the house rules.

**Pages and screens:**

- **Rollouts:** a flag with a rollout percent, an allowlist of tenants, platform and
  minimum version, and a **ramp plan** (5%, 25%, 50%, 100%) with a "halt" button. The
  percent bucket is a stable hash of `user_id` plus the flag name, so a tenant doesn't flip
  between versions.
- **A/B tests:** an experiment has a hypothesis, variants (A, B), the audience, the
  metric (an activation step, an event from `app_events`, a retention measure), a start
  and end date, and a result page (counts per variant, difference, and a plain "not
  enough data yet" until each variant has a stated minimum sample).
- **Guard rails (fixed in the product rules):**
  - Never test **gating, five-star asks, incentives, auto-posting, or a lower rating
    prompt**. The experiment form has a checklist that blocks a variant that touches
    those.
  - Never vary **prices or terms between owners** without the owner's OK (some jurisdictions
    treat it as unfair; **verify**).
  - Review-page experiments (copy, order of questions) are allowed only if the Google
    button stays visible for every rating.
  - A test on AI prompts (4.12) compares two published prompt versions; owners still edit
    and approve every draft.
- **Exposure log:** which tenants saw which variant, so support knows what an owner sees.
- **Kill switch:** one click ends an experiment and returns everyone to control.

**Data needed:**

- **New:**
  - `feature_flags` (new, 4.9) with `rollout_percent`, `allow_user_ids`.
  - `experiments` (new): id, name, hypothesis, flag, variants jsonb, metric, audience,
    min_sample, started_at, ended_at, status.
  - `experiment_exposures` (new): experiment_id, user_id, variant, at.
  - `get_app_bootstrap()` (new, 4.9) returns the flags and variants for the signed-in user.
  - Results are computed from `app_events` and the activation definition (4.6).

**Who can do it:** ops_admin runs rollouts; marketing proposes experiments; super_admin
approves any experiment that touches money, the review page or AI text.

**Priority:** v2 for percentage rollouts (they ship with flags). Later for A/B tests. An
experiment needs enough tenants to mean anything, so wait for volume.

**Open questions:**

1. OK to test review-page copy at all, given the sensitivity?
2. What's the minimum number of tenants before experiments are worthwhile?

### 4.20 Admin usability (added 1 Dec)

**Purpose:** make the panel quick and safe for a small team handling many tenants.

**Pages and screens:**

- **Global search (a command bar, `Ctrl+K`):** one box that finds a tenant by owner name,
  email, phone, business name, city, `public_slug`, `gbp_location`, `google_place_id`,
  Razorpay or Play order id, ticket number, standee code or invoice number, and jumps to
  the right page. Also staff, flags, releases and incidents.
  - Implementation: a Postgres search over a `admin_search_index` view (new) or `pg_trgm`
    and `tsvector` indexes on the searched columns. Results are masked the same way as
    lists, and a search for a phone or email is an audit row ("search", not the result
    count).
- **Saved views:** any list's filters, columns and sort can be saved per staff member or
  shared (these become the segments in 4.5).
- **Bulk actions:** select rows in a list, choose an action (add tag, assign, send a
  broadcast to a segment, extend a plan, export). A bulk action:
  - shows a **preview** ("This will extend 14 tenants by 7 days. Names listed.");
  - needs a typed confirmation when destructive or over a size (for example more than 20),
    and a reason;
  - writes one parent audit row and one row per tenant (3.4);
  - is **never** available for delete, release location or suspend.
- **CSV export:**
  - **Never** exports customer data or secrets. Tenant lists export a fixed set of columns
    (owner and business are personal data, so export is limited to super_admin, ops_admin
    and billing), with the filter used and a watermark of who exported it and when.
  - Each export is an audit row, and the file is deleted after 24 hours.
- **Quality of life:** keyboard shortcuts, a recent-tenants list, copy buttons for ids,
  a clear "environment" badge (dev or prod) so nobody edits prod by mistake, dark mode,
  and IST by default with UTC shown on hover.
- **Undo window:** actions that can be undone (a tag, a note, a plan extension within an
  hour) show an Undo.

**Data needed:**

- **Existing:** the tenant tables.
- **New:**
  - `admin_saved_views` (new): staff_id, scope, name, filter jsonb, columns, shared.
  - `admin_search_index` (new view or materialised view) and trigram indexes.
  - `admin_exports` (new): id, staff_id, kind, filter, row_count, created_at, file_path,
    expires_at.

**Who can do it:** all staff search. Export is limited as above. Bulk actions follow each
action's role.

**Priority:** MVP: global search and the environment badge (needed from day one) and a
simple CSV export of tenants. v2: saved views, bulk actions with preview. Later: undo,
keyboard shortcuts.

**Open questions:**

1. Which columns may a CSV hold, and who may export?
2. Should search results ever show a full phone number without a reveal?

### 4.21 Staff management (added 1 Dec)

**Purpose:** the right people have the least access they need, and access ends the day
someone leaves.

**What exists today:** nothing (4.10 adds `admin_staff`, roles and MFA). This area covers
the life cycle around it.

**Pages and screens:**

- **Staff directory:** name, email, role, status (invited, active, suspended, offboarded),
  MFA enrolled, last sign-in, who invited them, device list.
- **Onboarding:**
  - Invite by email (a one-time link that expires in 48 hours); the person signs in with
    Google and enrols TOTP before any page loads.
  - A **checklist**: privacy and confidentiality acknowledgement, DPDP basics read,
    role training done, laptop encrypted and screen-locked (self-declared), added to the
    right shared channels.
  - Starts with the least role; extra access is a request with a reason.
- **Role requests and time-boxed access:** "I need billing for 7 days" is approved by a
  super_admin, expires automatically, and is audit-logged. No permanent upgrades by chat.
- **Offboarding:** one button that:
  - sets `admin_staff.active = false` and kills all sessions;
  - reassigns their tickets, notes and campaigns;
  - lists everything they had access to (the panel, the Supabase and Vercel and Google
    Cloud consoles, Razorpay, WhatsApp, Play Console, shared inboxes, password manager) as
    a checklist, because most of those are **outside** the panel;
  - rotates what the person could read, where needed (for example an API token they held).
  The offboarding is complete only when every item is ticked.
- **Access reviews:** a quarterly page listing every staff member, role and last sign-in,
  and every shared account (for example the Supabase org owner). A super_admin confirms
  or removes each row; the result is stored. Staff who haven't signed in for 60 days are
  flagged.
- **Least privilege checks:** a report of who holds the sensitive permissions (reveal
  personal data, delete account, release location, refunds, suspend), the number of
  reveals per person per month, and unusual patterns (a lot of reveals, searching many
  phone numbers, bulk exports).
- **Staff activity:** each person's own audit trail, visible to super_admin and to the
  person themselves.
- **Shared accounts:** the panel keeps a **register** (names only, never passwords) of
  accounts owned by the company, such as the Vistrow Google account, Vercel, Supabase,
  Razorpay and the WhatsApp Business account, with the owner, backup owner and MFA method.

**Data needed:**

- **Existing:** none.
- **New:**
  - `admin_staff` (new, 4.10) plus `status`, `invited_by`, `offboarded_at`, `last_review_at`.
  - `admin_staff_checklist` (new): staff_id, item, kind (`onboard`, `offboard`), done_by,
    done_at.
  - `admin_access_grants` (new): staff_id, permission or role, reason, granted_by,
    starts_at, expires_at.
  - `admin_access_reviews` (new): id, date, reviewed_by, result jsonb.
  - `shared_accounts` (new): service, purpose, owner_staff_id, backup_owner_staff_id,
    mfa_method, last_reviewed_at. No credentials.

**Who can do it:** super_admin only. A second super_admin is needed so one person can't
approve their own access.

**Priority:** MVP: invite and offboard (with the checklist) and `admin_staff`. v2: time-boxed
grants, access reviews, reveal-count reports. Later: automated alerts on unusual access.

**Open questions:**

1. Who is the second super_admin?
2. Are contractors and agencies given staff accounts, and with which role?
3. A written confidentiality agreement for staff with personal-data access?

### 4.22 Standee operations (added 1 Dec)

This extends the standee-orders section in 4.5 (the Rs 499 QR plus NFC product) with the
**device side**: what a physical standee is, how it's activated and how it's supported.
Link: each order row in `standee_orders` (4.5) creates one or more `standees` rows here.

**What exists today:** nothing in code. The plan is in ROADMAP 3b and COMPETITOR_STUDY
("Owner plan: standee with NFC chip"): a printed short code, a QR and an NFC chip, all
opening the business's review link; app-side pairing by code; scan and tap counts. The
owner hasn't decided the chip, supplier, price details or returns.

**Purpose:** every standee that leaves the office works, belongs to the right business,
and can be replaced without a mess.

**Pages and screens (a "Standees" area):**

- **Batches:** a print run (batch id, quantity, supplier, date, cost), with the generated
  codes (4.5). A code has a check character and avoids look-alike characters (as
  `review_qr_codes` does).
- **Per-standee page:** code, batch, NFC chip UID, state, order, business (when paired),
  dates, scans and taps, and its history. State flow:
  `in_stock` then `reserved` (to an order) then `shipped` then `delivered` then
  `paired` (owner scans or enters the code in the app) then `active`. Other states:
  `unpaired`, `replaced`, `lost`, `returned`, `retired`, `defective`.
- **Pairing and activation:**
  - **Pairing** needs the owner signed in and the code (printed under the QR and read
    from the QR). The server binds code to business once, and a second business can't claim
    it. Unpairing is the owner's action in the app, or a staff action with a reason.
  - **Until paired:** the standee's link shows a friendly page ("This standee isn't set up
    yet. Ask the shop to set it up with the RevYne app"), not an error and not another
    business's page.
  - **Activation test:** staff tap each NFC chip with a phone before packing and record
    pass or fail (the check is the same URL as the QR).
- **NFC and counting:** the URL carries a source marker (`?s=qr` vs `?s=nfc`, new) so taps
  and scans are counted separately (an open question in the study). The `/s/<code>`
  redirect (ROADMAP 3b) logs a visit through the `review-page` function (the same
  `review_sessions` path as `qr_code_id`, with a new `standee_id`, 4.5).
- **Inventory:** counts by state, low-stock alert, reorder level, and what's with each
  courier.
- **Returns and replacement:**
  - A return reason list (damaged, wrong item, changed mind, defective chip), a return
    window (open question), a refund (full amount, no deductions, 4.4), and a replacement
    that issues a **new code** and retires the old one so the old link points to the new
    business setup, or to the "not set up" page if the old standee was lost.
  - Lost standee: the old code stops counting and can't be re-paired to a different
    business without staff and the owner's confirmation.
  - Courier returns: RTO (return to origin) marked on the order and the code returned to
    stock **only after** a test.
- **Security:** codes are random, not sequential, and not guessable. A code that gets many
  failed pair attempts is locked (rate limit). Reassigning a standee to another business
  needs the previous owner's unpair or a staff reason (audit).
- **Review-page rules on the standee:** the printed text and the page it opens follow the
  brand rules: no stars wording, no incentive, the Google button for every rating.

**Data needed:**

- **Existing:** `review_qr_codes` and `review_sessions.qr_code_id` as the model.
- **New** (extends 4.5):
  - `standees` (new): code (unique), batch_id, nfc_uid, status, business_id, order_id,
    paired_at, paired_by, last_scan_at, tested_at, tested_by.
  - `standee_batches` (new): id, qty, supplier, cost, received_at, note.
  - `standee_events` (new): standee_id, type, staff_id or user_id, reason, at.
  - `review_sessions.standee_id` and `source` (`qr`, `nfc`, `link`) (new columns).
  - `standee_returns` (new): order_id, standee_id, reason, courier_status, refund_id,
    received_at, tested_ok.
  - **Public RPC** `resolve_standee(code)` (new, security definer): returns only the
    business slug or "not set up" (public fields, the existing pattern).

**Who can do it:** ops_admin runs inventory, testing, shipping and returns; billing
approves refunds; support unpairs or replaces on a ticket; super_admin changes batch or
supplier records.

**Priority:** later than MVP. It starts after the owner's standee decisions (4.5), and its
data model must be agreed before the first print run so the codes work from day one. v2.

**Open questions:**

1. Chip type (NFC tag model), locked read-only or rewritable, and the supplier?
2. Are NFC taps and QR scans counted separately and shown to owners?
3. What happens to a lost standee's link, and may a replaced standee be re-used?
4. Return window and who pays return shipping?

### 4.23 Website content and legal versions (added 1 Dec)

**What exists today (checked):**

- `apps/website` is static HTML: home, pricing ("coming soon"), about, contact, privacy,
  terms, delete-account, review page. Privacy and terms are **drafts**, and a search found
  **no version number or effective date** in them (HANDOFF section 3).
- **Acceptance isn't recorded:** the sign-in screen links to the terms and privacy pages
  (Android `sign_in_screen.dart`, web `SignIn.tsx`), but no table stores which version a
  user accepted or when. `profiles` has no such column.
- The app's legal links still point to `vistrow.com` (HANDOFF section 7, ROADMAP 0.4).

**Purpose:** be able to prove which terms and privacy text a user agreed to, change them
safely, and update the pricing page without a code release.

**Pages and screens:**

- **Legal documents:** each document (terms, privacy policy, refund and cancellation
  policy, customer privacy notice, standee policy) has versions with a version number,
  effective date, change summary (plain words), published by, and the full text. A new
  version is a draft, reviewed (legal sign-off recorded), then published.
- **Acceptance records:**
  - On sign-in, the app checks `get_app_bootstrap()` (4.9). If a **material** new version
    exists, the owner sees it once with a plain summary and a button "I agree", with the
    old version still available.
  - Every acceptance writes a row: user, document, version, time, platform, app version.
    Not a bundle: the marketing consent (4.5) is a separate switch, never pre-ticked or
    bundled into the terms.
  - A report: how many tenants haven't accepted the latest version, and which.
  - Non-material edits (typos) publish without a re-accept, and are logged.
- **Public pages:** the website pages read the published version, with "Last updated
  <date>, version <n>" at the top, and an archive page of past versions. (Static site: the
  publish step regenerates the pages, in the same way `apply-config.mjs` does.)
- **Pricing page:** plans and prices come from `plans` (4.4), so a price change on the
  page and in the app is one edit with a date. Shows GST clearly. **Not published** until
  the owner confirms prices.
- **Other content:** FAQ, about, and contact details (the support email and WhatsApp
  number, `site.config.js`) as editable data with review before publish. The review-page
  customer privacy line (4.14) lives here too.
- **Changes need approval:** anything that reaches the public site has a second check
  (house rule: public changes need the owner's OK). The panel stores who approved and when.

**Data needed:**

- **Existing:** static files in `apps/website`, `site.config.js`.
- **New:**
  - `legal_documents` (new): id, kind, locale.
  - `legal_versions` (new): document_id, version, effective_at, summary, body, material
    (bool), approved_by, published_at.
  - `legal_acceptances` (new): user_id (no cascade, kept for the legal period, with a
    hashed email after deletion), document_id, version, accepted_at, platform,
    app_version.
  - `site_content` (new): key, locale, body, status, approved_by, published_at.
  - `plans` (new, 4.4) feeding the pricing page.
  - **Accept flow in both apps** (parity) through `get_app_bootstrap()` and an RPC
    `accept_legal(document, version)` (new, security definer).

**Who can do it:** content edits; super_admin publishes legal documents (with the lawyer's
sign-off recorded). Everyone on staff can read the history.

**Priority:** MVP: version and effective date on the privacy and terms pages, and
`legal_acceptances` for sign-in (cheap now, impossible to back-fill later), before the
first non-test user signs in. v2: the editor, publish flow and pricing from `plans`.
Later: more locales.

**Open questions:**

1. Lawyer for the terms and privacy text (a launch blocker already), including the
   customer privacy notice (4.14) and the AI-provider disclosure (4.12)?
2. What counts as a "material" change that needs re-acceptance?
3. Hindi versions of legal text, and which prevails?

## 5. Roles and permissions

| Action | super_admin | ops_admin | support | billing | marketing | content | analyst |
|---|---|---|---|---|---|---|---|
| Tenants list and profile | ✓ | ✓ | ✓ | ✓ | ✓ (aggregates) | n/a | ✓ (masked) |
| View as tenant (stored data) | ✓ | ✓ | ✓ | n/a | n/a | n/a | n/a |
| Reveal customer data (R) | ✓ | n/a | ✓ (ticket) | n/a | n/a | n/a | n/a |
| Internal notes | ✓ | ✓ | ✓ | ✓ | ✓ | n/a | n/a |
| Disconnect Google (R) | ✓ | ✓ | ✓ | n/a | n/a | n/a | n/a |
| Release claimed location (R) | ✓ | n/a | n/a | n/a | n/a | n/a | n/a |
| Extend or cancel plan (R) | ✓ | n/a | n/a | ✓ | n/a | n/a | n/a |
| Refund (R) | ✓ | n/a | n/a | ✓ (up to a limit) | n/a | n/a | n/a |
| Delete account (R) | ✓ | n/a | n/a | n/a | n/a | n/a | n/a |
| Export tenant data (R) | ✓ | n/a | ✓ | n/a | n/a | n/a | n/a |
| Ops: queue, errors, AI, quota | ✓ | ✓ | read | n/a | n/a | n/a | aggregates |
| Support inbox | ✓ | ✓ | ✓ | read | n/a | n/a | n/a |
| Campaigns and broadcasts | ✓ (approve) | n/a | n/a | n/a | ✓ (draft) | n/a | n/a |
| Standee fulfilment | ✓ | ✓ | read | refunds | n/a | n/a | n/a |
| Festivals, templates, videos | ✓ (publish) | n/a | n/a | n/a | n/a | ✓ (edit) | n/a |
| Flags and config | ✓ | ✓ | n/a | n/a | n/a | n/a | n/a |
| Force update, maintenance | ✓ | n/a | n/a | n/a | n/a | n/a | n/a |
| Analytics | ✓ | ✓ | n/a | MRR | ✓ | n/a | ✓ |
| Staff and roles, audit export | ✓ | n/a | n/a | n/a | n/a | n/a | n/a |
| Staff invite, offboard, access review (4.21) | ✓ | n/a | n/a | n/a | n/a | n/a | n/a |
| AI: kill switch, caps, model (4.12) | ✓ | ✓ (caps, model) | review queue (no text) | n/a | n/a | n/a | n/a |
| AI: publish a prompt version (4.12) | ✓ | n/a | n/a | n/a | n/a | n/a | n/a |
| Abuse: flag, warn, limit (4.13) | ✓ | ✓ (limit) | ✓ (flag, warn) | n/a | n/a | n/a | n/a |
| Suspend, ban, decide an appeal (R) (4.13) | ✓ | n/a | n/a | n/a | n/a | n/a | n/a |
| Customer data requests (R) (4.14) | ✓ | n/a | ✓ | n/a | n/a | n/a | n/a |
| Platform approvals and status (4.15) | ✓ | ✓ | read | n/a | n/a | n/a | n/a |
| Quality, releases, crashes (4.16) | ✓ | ✓ | read | n/a | n/a | n/a | n/a |
| Backups, incidents, status page (4.17) | ✓ (sign off) | ✓ | read | n/a | n/a | n/a | n/a |
| Leads inbox (4.18) | ✓ | n/a | ✓ | n/a | ✓ | n/a | n/a |
| Experiments and rollouts (4.19) | ✓ (approve) | ✓ (rollouts) | n/a | n/a | ✓ (propose) | n/a | n/a |
| Global search (4.20) | ✓ | ✓ | ✓ | ✓ | ✓ (masked) | n/a | ✓ (masked) |
| Bulk actions and CSV export (4.20) | ✓ | ✓ | n/a | ✓ (own area) | n/a | n/a | n/a |
| Standee devices and returns (4.22) | ✓ | ✓ | unpair, replace | refunds | n/a | n/a | n/a |
| Legal documents and acceptances (4.23) | ✓ (publish) | n/a | read | n/a | n/a | ✓ (edit) | n/a |
| **Any write to Google** | **never** | **never** | **never** | **never** | **never** | **never** | **never** |

**R** = a reason is required, and the action is shown in the tenant's audit tab.

**Early staffing:** with 1 to 3 staff, start with three roles (super_admin, support,
analyst) and split the rest as people join. The code checks permissions, not role names,
so splitting later is a data change.

---

## 6. New schema at a glance (all **new**, each through its own migration file)

| Migration (suggested name) | Tables, columns and functions |
|---|---|
| `admin_foundation` | `admin_staff`, `admin_audit_log` (append-only trigger), `admin_tenant_notes`, `data_requests`; bucket `exports` |
| `app_events` | `app_events`, `app_event_types` (editable allowlist with `enabled`, `max_per_day`, `props_schema`), RPC `log_app_event()` (checks `app_event_types`, per-event daily cap), trigger on `businesses` writing `setting_changed`, `account_deletions`; `profiles.app_language` written by both apps (Part 2) |
| `ops_tracking` | `ai_usage`, `function_errors`, `google_api_calls_hourly`; `gbp_connections.last_ok_at`, `last_error_code`, `last_error_at`; `businesses.google_status`; retention crons |
| `tenant_health` | `admin_tenant_health_daily`, nightly cron |
| `support_desk` | `support_tickets`, `support_messages`, `canned_replies`, `support_access_grants`; bucket `support-files` |
| `app_platform` | `app_versions`, `app_config`, `feature_flags`, `announcements`, `app_sessions`, `get_app_bootstrap()` |
| `billing` | `plans`, `billing_events`, `payments`, `invoices`, `refunds`, `coupons`, `coupon_redemptions`; new `subscriptions` columns |
| `marketing` | `segments`, `campaigns`, `campaign_deliveries`, `marketing_consents`, `signup_attribution` |
| `standees` | `standees`, `standee_orders`, standee column on `review_sessions` |
| `analytics` | `metrics_daily`, `business_daily_stats`, `nps_responses` |
| `content` | `festivals`, `post_templates`, `i18n_status`, `howto_videos`, `get_howto_videos()`; bucket `howto` |
| `referrals` (later) | `referral_codes`, `referrals`, `affiliates`, `affiliate_payouts` |
| `orgs` (later) | `business_members`, `organizations`, `organization_businesses`, `is_business_member()`, RLS rewrite |
| `public_api` (later) | `api_keys`, `webhook_endpoints`, `webhook_deliveries` |
| `ai_management` (added 1 Dec) | `ai_prompts`, `ai_feature_config`, `ai_flags`; `ai_usage.prompt_version` |
| `tenant_status` (added 1 Dec) | `tenant_status`, `abuse_flags`, `blocked_identities`, `review_requests.phone_hash`, `_shared/tenant_gate.ts` check in every writing function |
| `customer_data` (added 1 Dec) | `customer_requests`; retention crons for `review_sessions` and `private_feedback` |
| `platforms` (added 1 Dec) | `platform_status`, `platform_status_history`, `whatsapp_templates` |
| `app_quality` (added 1 Dec) | `app_releases`, `client_errors` (plus `app_sessions` from `app_platform`) |
| `reliability` (added 1 Dec) | `backup_checks`, `incidents`, `incident_updates`, `service_status`, `health_checks`, `platform_limits` |
| `leads` (added 1 Dec) | `leads`, `lead_events`, `waitlist_invites`; edge function `lead-capture` |
| `experiments` (later, added 1 Dec) | `experiments`, `experiment_exposures` (flags come from `app_platform`) |
| `admin_usability` (added 1 Dec) | `admin_saved_views`, `admin_search_index`, `admin_exports` |
| `staff_lifecycle` (added 1 Dec) | `admin_staff_checklist`, `admin_access_grants`, `admin_access_reviews`, `shared_accounts`; extra `admin_staff` columns |
| `standees` (extended 1 Dec) | `standee_batches`, `standee_events`, `standee_returns`, `review_sessions.standee_id` and `source`, RPC `resolve_standee()` |
| `legal` (added 1 Dec) | `legal_documents`, `legal_versions`, `legal_acceptances`, `site_content`, RPC `accept_legal()` |
| `ops_misc` (added 1 Dec, section 11) | `admin_tenant_flags` (internal tenant), `deploy_log`, `cost_daily`, `processors`, `legal_requests`, `ownership_transfers`, `help_articles` |

**Rules for every one of these** (`backend/README.md`):

- RLS on.
- `(select auth.uid())` in owner policies.
- Column-level grants for clients only where owners need them (support tickets,
  `support_access_grants`, `app_sessions` insert through an RPC).
- `grant select, insert, update, delete … to service_role`, except `admin_audit_log`
  (insert and select only).
- Billing and plan data is client read-only.
- Anonymous access only through `security definer` RPCs that return public fields.
- Tables that must outlive account deletion (`admin_audit_log`, `invoices`, `payments`,
  `refunds`) have no cascading foreign key to `auth.users`.

---

## 7. Build order

Each phase ends with a check in the admin app on revyne-dev, then on `revyne-prod` when
it exists.

**MVP (before the Play production launch and before the first paying owner):**

| Phase | Scope | Size (one builder) |
|---|---|---|
| **A0 Foundation** | Owner decisions on 3.2 (staff auth option) and section 5 roles. Migration `admin_foundation`. Staff auth with required TOTP. `admin-api` skeleton: JWT and `aal2` check, permission check, audit write, CORS for `ADMIN_APP_ORIGINS`. `apps/admin` skeleton (sign-in, layout, audit page). Vercel project with deployment protection | 3 to 4 days |
| **A1 Tenants** | Tenants list, search and filters; tenant profile (Overview, Businesses, Google, Usage, Notes, Audit); Google link columns written by `gbp_auth.ts`; health v0 with nightly table; KPI strip; funnel (read-only) | 1 week |
| **A2 Ops and tracking** (after A0) | In this order:<br>1. Migrations `app_events` (with `app_event_types`, `log_app_event()` and the `businesses` trigger) and `ops_tracking`.<br>2. **Web `logEvent()` helper** (one small module that calls `log_app_event`, never throws, never blocks the UI), and the Android equivalent in the same phase (parity).<br>3. `_shared/log.ts` `logError()` replacing bare `console.error` at the existing call sites.<br>4. `ai_usage` written from `_shared/openai.ts` `generateText()`.<br>5. The Google call counter in `_shared/google.ts`.<br>6. Link-health columns (`last_ok_at`, `last_error_code`, `last_error_at`) written from `_shared/gbp_auth.ts`.<br>7. **Parity task: sync the app language to the account.** Web keeps the language only in localStorage `revyne.lang` (`i18n/index.ts`), and Android only in shared_preferences `app_language`. Both apps write `profiles.app_language` (column exists, unused today) and read it on sign-in.<br>8. The Tracking page (edit `app_event_types`) and the Ops pages for queue, cron, errors, AI and quota.<br>The privacy-policy wording (4.10) must be approved before step 2 ships. | 1 to 1.5 weeks |
| **A3 Support** | Support tables; `support` edge function; Help sheet sends tickets in **web and Android** (parity); "My requests" in both apps; staff inbox with canned replies and push on reply; view-as on stored data with masking and reveal | 1 to 1.5 weeks |
| **A5 Added on 1 Dec: safety nets for launch** (can run alongside A2 to A4 by a second builder) | (1) **Crash reporting** on Android (Crashlytics) and a web error handler (4.16). (2) `tenant_status` and the suspend check in every writing function (4.13). (3) AI kill switch and global caps (4.12). (4) Global search and the environment badge (4.20). (5) Lead form storing leads plus the invite list (4.18). (6) Backup and restore-test record, incident log, `revyne-prod` on Pro with backups (4.17). (7) Platforms page: OAuth status and test-user count (4.15). (8) Staff invite and offboard checklist (4.21). (9) Version and date on privacy and terms, and `legal_acceptances` at sign-in (4.23). (10) Customer-privacy-request form and manual queue (4.14). (11) Internal-tenant flag (section 11) | 1.5 to 2 weeks |
| **A4 Actions and platform** | Google disconnect; plan extend and cancel (manual, `subscriptions`); deletion refactored into one shared module used by `account-delete` and `admin-api`; data export to the owner's email; `data_requests` queue; `app_versions` and force-update screen in both apps | 1 week |

**v2 (in this order, each after its owner decision):**

1. **Billing:** plans, Play Billing with RTDN, Razorpay web, invoices with GST, dunning,
   refunds, coupons. **Billing stays v2, and it must be finished before RevYne charges
   anyone.** Needs prices, the GST registration and the Play programme choice. A27
   (per-account vs per-business plan) is decided first. **Open owner decision:** Play
   Billing alone, Play Billing plus Razorpay on the web, or Google's India user-choice
   programme. Google Play requires Play Billing for digital subscriptions sold inside the
   Android app, so Razorpay may be usable on the web only (4.4).
2. **Platform:** flags, config, announcements, plan limits from `plans`.
3. **Analytics:** `metrics_daily`, MRR, cohorts, `business_daily_stats`.
4. **Standee orders and fulfilment:** after the chip, supplier, price, shipping and
   returns decisions; pairs with the ROADMAP 3b app work.
5. **Marketing:** segments, push and in-app broadcasts with approval, consents, email.
6. **Content:** festival calendar table, how-to videos table.
7. **Support v2 and security v2:** SLA timers, AI-drafted replies, email inbox; second
   approver, hash chain, access review.
8. **A27:** several businesses per account.
9. **Added 1 Dec, v2 parts of the new areas:** AI prompt versions, review queue and safety
   filters (4.12); abuse queue, appeals (4.13); retention jobs and customer notice (4.14);
   WhatsApp quality read and Google quota view (4.15); Play reviews and vitals (4.16);
   public status page and health checks (4.17); follow-ups and conversion view (4.18);
   percentage rollouts (4.19, with flags); saved views and bulk actions (4.20); time-boxed
   access and access reviews (4.21); standee device side, once the standee decisions are
   made (4.22); legal editor and pricing from `plans` (4.23).

**Later:** WhatsApp inbox and broadcasts (Cloud API, Meta verification); referral and
affiliate; NPS; teams, agencies and organisations; white-label; public API and webhooks;
the Management API log reader.

**Who builds:**

- Browser session: the admin web app and the edge functions.
- APK session: the Android sides (Help tickets, My requests, force update,
  support-access switch, later bootstrap and announcements).
- Revyne session: checks each phase against this plan and records it in a checklist, as
  with MATCH_CHECKLIST.

---

## 8. Risks

| Risk | Why it matters | Mitigation |
|---|---|---|
| Service key leaks to a browser | Full database access | Service key only in edge functions; admin app env holds anon keys only; a review checks the Vercel env and the bundle for the key before each deploy |
| Staff act on Google as an owner | Breaks the core rule and Google's policies; the test profile is a real business | No Google write code reachable from `admin-api` (CI check); view-as is read-only with no tenant JWT |
| Staff read Google data or customer messages without cause | Google user-data policy, DPDP, trust | Masking, reveal with reason, owner-granted support access for live Google data, audit log the owner can review |
| Staff and tenant auth mixed | A staff token reaching tenant APIs, or the reverse | Separate auth project (3.2); no `is_staff()` in RLS; `gbp-connect` refuses staff emails |
| Audit log edited or lost on delete | No proof after an incident | Insert-only grants, update and delete trigger, no foreign keys, v2 hash chain, monthly export |
| Play Billing policy breach | App removed or suspended | Play Billing for plans in the Android app; no web-checkout links in the app unless enrolled in a programme; Razorpay in the app only for the standee |
| Entitlement drift between Play, Razorpay and `subscriptions` | Owners lose access or get it free | Webhooks with idempotency (`billing_events.event_id`), a nightly reconcile job against both providers, admin "re-sync" action |
| GST invoice mistakes | Tax notices | CA signs off the invoice format and numbering before the first sale; invoices are immutable (credit notes for corrections) |
| WhatsApp or broadcast spam | Number banned, owners annoyed, breaks the no-spam promise | Opt-in only, frequency caps, approval over 50 recipients, unsubscribe everywhere |
| AI cost runaway | OpenAI spend with no limit set | `ai_usage` with a monthly budget alert; owner sets the OpenAI spend limit (HANDOFF 8C) |
| Personal data in logs or exports | DPDP exposure | `logError()` trims messages and drops personal fields; exports go only to the owner's email with expiring links |
| Scope too large for the team | The admin panel delays the launch | The MVP is 4 to 5 weeks; billing and the standee shop are separate phases gated by decisions |
| A27 decided after billing | Subscription rows on the wrong key | Decide per-account vs per-business before billing v2 (4.11) |
| Health score misleads | Staff chase the wrong tenants | Show its parts; tune after a month of data |
| No crash reporting today (added 1 Dec) | A bad Android build could crash for many owners and nobody would know; Play vitals can hurt visibility | Crashlytics and a web handler in A5, before the Play launch (4.16) |
| No backups or restore test documented (added 1 Dec) | Losing the database or the `GBP_TOKEN_KEY` loses every tenant or forces every owner to reconnect | `revyne-prod` on Pro with backups, off-site dump, key kept apart, quarterly restore drill (4.17) |
| OAuth app still in Testing (added 1 Dec) | Only up to 100 listed test users can sign in; verification can take weeks and can be refused | Track it on the Platforms page; start the demo video early (4.15) |
| One abusive tenant harms all (added 1 Dec) | Google quota and policy standing are shared | Abuse queue, per-tenant limits, suspend check in every function (4.13) |
| No legal acceptance record (added 1 Dec) | Can't prove what a user agreed to, and can't back-fill it | Record acceptance from the first real sign-in (4.23) |
| Customer data kept without a limit (added 1 Dec) | `review_sessions` and `private_feedback` have no retention today | Retention jobs and a customer request path (4.14) |
| Supabase plan limits | A third project, log retention, cron load | Decide the plan with `revyne-prod`; rollups nightly instead of live joins |

---

## 9. Research notes to verify before building

These come from my own knowledge (as of mid-2026), not from a source read today. Check
each before the phase that relies on it.

1. **Google Play Payments policy:** Play Billing is required for in-app digital
   subscriptions; physical goods are exempt. Also check: the India user-choice or
   alternative billing terms and fees, the anti-steering rules, and the current
   subscription service fee (15%?).
2. **Google API Services User Data Policy (Limited Use)** and the GBP API policies: when
   people at RevYne may read an owner's Google data, and whether storing daily review
   counts (no text) is allowed.
3. **DPDP Act 2023 and DPDP Rules 2025:** commencement dates, breach-notice timing (72
   hours?), log retention (1 year?), grievance response time, and whether RevYne is a
   processor for customers' data.
4. **CERT-In directions (April 2022):** 6-hour incident reporting and 180-day logs,
   whether they apply to RevYne.
5. **GST:** SAC code for RevYne's service; who invoices Play purchases; record-keeping
   period; standee HSN and rate.
6. **Razorpay:** subscriptions with UPI Autopay; RBI e-mandate rules (pre-debit notice,
   extra authentication above the limit); fees.
7. **TDS 194H** on affiliate commissions.
8. **Supabase:** the number of free projects per organisation; whether a third-party JWT
   can be verified from an edge function with asymmetric signing keys and JWKS; how long
   the log explorer keeps logs on each plan.
9. **WhatsApp Cloud API:** pricing per message category for India, opt-in rules, and
   business verification steps.
10. **Added 1 Dec:** Google's Business Profile and Maps policy on review solicitation and
    fake engagement (4.13); Play Developer API reviews and Android vitals access and
    thresholds (4.16); Supabase backup and point-in-time recovery by plan (4.17); WhatsApp
    quality rating and template status API (4.15); OpenAI moderation endpoint, retention
    and cross-border disclosure (4.12); DPDP timelines for customer requests (4.14);
    e-invoicing and GST return data (section 11).

---

## 10. Decisions needed from the owner (short list)

1. **Staff auth:** a separate auth project (recommended) or the same project? (A0 comes
   first and needs this answer.)
2. **Roles to start with:** super_admin, support, analyst?
3. **What a tenant is:** a plan per account or per business (A27)? Price of an extra
   business?
4. **Pricing:** final prices; GST inclusive or not; GST registration; free trial; refund
   window.
5. **Play:** Play Billing only, or enrol in India user-choice billing?
6. **Live Google data:** OK to add an owner "let support see my Google data" switch? Until
   then, staff see only RevYne-stored data.
7. **Account delete:** keep it immediate, or add a 7-day grace?
8. **Support:** WhatsApp number, hours, SLA, and Hindi support from day one.
9. **Email provider** and sending domain.
10. **Standee:** chip, supplier, printing, courier, GST and shipping in the Rs 499, returns.
11. **Retention periods** (4.10), and a lawyer for the DPDP and terms review.
12. **Force update:** OK to add a blocking update screen to Android before the first Play
    release?
13. **Usage logging:** OK to log coarse action events for every owner, with privacy-policy
    and Play Data safety wording approved first (4.10)?
14. **Added 1 Dec, AI:** monthly AI budget, per-tenant daily caps by plan, and a "this
    suggestion was wrong" button in both apps (4.12). OpenAI retention and a privacy line
    that customer words go to an AI provider outside India.
15. **Added 1 Dec, abuse:** what earns a warning vs an immediate suspend, appeal time and
    who decides, a daily limit on review requests (4.13).
16. **Added 1 Dec, customers:** is RevYne the processor for review-page data, retention for
    `review_sessions` and `private_feedback`, a privacy line on the review page now (4.14).
17. **Added 1 Dec, platforms:** who owns the Google OAuth verification (demo video) and the
    WhatsApp Business account, and which numbers are used for alerts, support and
    marketing (4.15).
18. **Added 1 Dec, quality:** Crashlytics or Sentry, and a "crash logs" line in the privacy
    policy and Play Data safety form (4.16). There is **no crash reporting in either app
    today.**
19. **Added 1 Dec, reliability:** recovery time and data-loss targets, Pro plan with
    point-in-time recovery or Pro plus an off-site dump, who is on call (4.17).
20. **Added 1 Dec, leads:** OK to replace the `mailto:` "Get early access" link with a
    stored form, trial length, who answers and when (4.18).
21. **Added 1 Dec, staff and legal:** second super_admin, contractor access, version and
    re-accept rules for terms and privacy, the lawyer (4.21, 4.23).

---

## 11. Gaps found on review (added 1 Dec 2026)

After adding areas 4.12 to 4.23, I re-read the whole plan as the admin team of an Indian
multi-tenant SaaS and looked for what's still missing. These are the gaps I found. Each is
small enough to live inside the panel without its own full area; the table says what it is,
why it matters and where it sits. The **areas added at the owner's request** are listed
first so the reply can be checked against the file.

### 11.1 Areas added on 1 Dec (the twelve requested)

| Area | Section | MVP part |
|---|---|---|
| AI management | 4.12 | Kill switch, global model and caps, `ai_usage` |
| Policy and abuse | 4.13 | `tenant_status` and the suspend check |
| End-customer data | 4.14 | Customer request intake and queue, masking |
| External platform approvals | 4.15 | Manual Platforms page, OAuth status and test-user count |
| App store and app quality | 4.16 | Crash reporting (none today), `app_releases` |
| Reliability | 4.17 | Backup and restore-test record, incident log |
| Sales and leads | 4.18 | Stored lead form and the invite list |
| Experiments | 4.19 | Later (percent rollouts ship with flags in v2) |
| Admin usability | 4.20 | Global search, environment badge, simple CSV |
| Staff management | 4.21 | Invite and offboard checklist |
| Standee operations | 4.22 | After the standee decisions; model agreed before print |
| Website content and legal versions | 4.23 | Version and date, `legal_acceptances` |

### 11.2 Further gaps found on the re-read

| # | Gap | Why an Indian multi-tenant SaaS admin team needs it | Where it sits | Data (new) | Priority |
|---|---|---|---|---|---|
| G1 | **Internal and test tenants** | The linked test profile is a **real business** (Arthaleads), and staff and test accounts would pollute MRR, funnels, health and abuse numbers. Staff also need safe demo tenants for training so nobody practises on a real one | A tenant flag shown everywhere; metrics and campaigns exclude flagged tenants by default; demo tenants seeded from `backend/supabase/dev-seed/` on dev only | `admin_tenant_flags` (user_id, flag `internal`, `test`, `demo`, `vip`, note) | MVP |
| G2 | **Deploy, migration and secret register** | Today "which function version and which migration is live" is known only from chat (for example "gbp-reviews v10 deployed by APK", migrations "applied by APK"); 24 migrations exist and one (`20261201000200`) has unknown state. FEATURE_PLAN also asks the owner to revoke a Supabase token used for deploys | A page listing, per environment, the applied migrations, deployed function versions with date and who, and a **secrets register by name only** (never values) with last-rotated date and owner | `deploy_log` (environment, kind, name, version, at, by); `secret_register` (name, purpose, rotated_at, owner) | MVP-lite (manual), v2 automated |
| G3 | **Unit cost and margin per tenant** | The plan has prices (Rs 249 a month, Rs 1,499 a year) but costs per tenant are unknown: OpenAI, WhatsApp messages, push, Supabase, email, courier for a standee. Without it pricing is a guess | A cost view per tenant and per plan, fed by `ai_usage`, WhatsApp send counts, and monthly invoices entered by hand for fixed costs | `cost_daily` (day, kind, tenant, amount_inr_est) | v2 |
| G4 | **Account ownership transfer, merge and change of Google account** | A shop is sold, a staff member who connected Google leaves, or an owner signs in with a second Google account and ends up with two RevYne accounts. Today `businesses_gbp_location_key` blocks a second claim, and one business per owner is enforced in `gbp-connect` | A guided, audited transfer: the new owner connects Google themselves, the old account's data is exported or deleted, history is kept as the business's, staff never move a business alone | `ownership_transfers` (from_user, to_user, business_id, status, evidence note, approved_by) | v2 |
| G5 | **Transactional messaging (email, SMS, push) separate from marketing** | Receipts, trial and payment notices, security alerts and ticket replies are **service** messages with their own provider, domain authentication (SPF, DKIM, DMARC), templates and delivery log. In India, SMS needs DLT registration (**verify**) | A messages page: templates per event and language, send log with status, bounces, and a suppression list | `message_templates`, `message_log`, `suppressions` (new) | v2 (MVP needs one provider for ticket replies and data exports) |
| G6 | **Processor and cross-border register** | DPDP asks where personal data goes. Today it goes to OpenAI (customer words and review text for drafts), Firebase, Meta WhatsApp and Google; some are outside India (**verify** transfer rules). The privacy policy must name them | A page listing each processor: what data, purpose, location, contract and DPA status, and the date reviewed | `processors` (name, purpose, data_kinds, region, contract_ref, reviewed_at) | MVP-lite (a table filled by hand) |
| G7 | **Finance operations** | GST returns need invoice data exported by period; chargebacks and disputed payments need a queue; yearly plans need revenue spread over the term; affiliates need TDS (**verify**); the GST **e-invoicing** threshold may apply as turnover grows (**verify**); Razorpay and Play payouts need reconciling to bank credits | A finance page: GST summary export by month (by state, for the CA), payment reconciliation, disputes and chargebacks, refunds ledger, affiliate payouts | `payment_disputes`, `payouts`, `gst_exports` (new) | v2, with billing |
| G8 | **Legal and government requests** | Courts, police or regulators may ask for data; a takedown or trademark complaint may arrive. Each needs a logged procedure and a lawyer's check before anything is handed over | A register of requests, who handled them, what was provided, the legal basis, and the date | `legal_requests` | MVP-lite (a simple log), later workflow |
| G9 | **Owner notification preferences and quiet hours** | RevYne will send push, in-app and (optionally) WhatsApp. Owners need per-channel and per-kind controls, and quiet hours in IST. Staff need to see what a tenant has turned off before they wonder why nobody got an alert | `businesses` columns or a `notification_prefs` table; the tenant profile shows them; broadcasts (4.5) respect them | `notification_prefs` (user, kind, channel, enabled, quiet_from, quiet_to) | v2, in both apps |
| G10 | **Help centre and feedback board** | Support volume falls when owners can find answers (how to reconnect Google, why a post is pending 24 to 48 hours). Feature requests need one place with votes, and NPS comments (4.6) need somewhere to go | Articles (English and Hindi) linked from the Help sheet and from error messages; a feedback list staff triage into the roadmap | `help_articles`, `feature_requests` (new) | v2 (articles first) |
| G11 | **Repair and re-run tools** | When something fails halfway, support needs safe buttons: retry a failed scheduled post for the owner (already an owner action), re-generate a weekly idea, re-run a missing migration backfill, re-send a data export, re-sync a subscription from Play or Razorpay | A short list of "repair" actions with a reason and an audit row, each limited to one tenant | Uses `admin_audit_log`; no new tables | v2 |
| G12 | **Support calendar: Indian holidays and hours** | SLA clocks (4.7) must pause outside working hours and on Indian public holidays; festival campaigns (4.5, 4.8) must avoid sending on a festival morning at the wrong time | A holiday and working-hours table used by the SLA and the scheduler | `support_calendar` (date, kind, note) | v2 |
| G13 | **Website analytics and cookies** | If the marketing site gets analytics or a chat widget, DPDP and consent apply. Today the apps use no third-party analytics SDK; keep it that way and say so in the privacy policy | Decision recorded under Platform; a consent banner only if a tracker is ever added | None | Decision only |
| G14 | **Partner and reseller onboarding** | The plan lists affiliates (CA firms, local agencies) in 4.5 and agencies in 4.11, but not their onboarding: agreement, KYC for payouts, a tracked link, a training page | Part of 4.5 referral and 4.11 organisations; add a partner onboarding checklist | `affiliates` (4.5) plus `partner_checklist` | Later |
| G15 | **Admin panel own testing and staging** | The panel itself changes real data. It needs its own tests (role checks, masking, audit rows) and a staging environment with fake tenants, run in CI once CI exists (ROADMAP 1.5) | A test plan: every permission in section 5 has a test, and "no Google write path" is checked automatically (3.5) | n/a (tests) | MVP |

### 11.3 Facts found while checking the code that changed the plan

- **Keyword advice has no AI.** It's deterministic (`_shared/keyword_gaps.ts`), so it has
  no prompt, model or AI cost (4.12), although the request for 4.12 listed "keyword advice"
  among the prompts. The admin panel tracks it as a Google call only.
- **No crash or error reporting exists** in the Android app, the web app or the backend
  (4.16). The `google-services` plugin and `firebase_messaging` are there for push only.
- **"Get early access" stores nothing.** It's a `mailto:` link (4.18).
- **Privacy and terms have no version or effective date, and acceptance isn't recorded**
  (4.23).
- **No tenant status exists**, so suspending a tenant isn't possible today except by
  deleting them (4.13).
- **Review-page opens aren't recorded** (Part 1, F50), which makes "visits" an
  undercount, and abuse signals based on visits weaker until the `review_page_opened`
  event (P2.1) exists.
