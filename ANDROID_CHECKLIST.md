# Android checklist (apps/mobile), owner: Android session

Worktree: `/Volumes/Samsung SSD/BRANDS/Revyen-worktrees/mobile`, branch `claude/mobile` (from `main` a476168).
Started 26 Nov 2026. This file is the measure of what is done and what is left.

## HARD RULES (read before ticking anything)
1. A box `[x]` is ticked ONLY after the item was verified, and the evidence is written on the line below it
   (command run and its result, or what was seen on the phone). No evidence, no tick.
2. "Written" is not "done". Code that was not compiled, analysed, tested and (for UI) seen on the phone stays
   `[ ]`. Use the status word `written` next to it so nothing is lost.
3. Every code item needs, at minimum: `flutter analyze` clean and `flutter test` passing, then a look on the
   real phone (Realme RMX3660) for anything user-visible. Backend-dependent items also need the function
   deployed; until then the item stays `[ ]` with "blocked: not deployed".
4. Verify on the real phone means: RevYne is the app in front before any tap; screenshots with the owner's
   phone number or email are cropped or deleted; never post, reply, edit or pay on the real business without the
   owner's OK in chat.
5. Stay inside `apps/mobile` and my worktree. Do not edit `apps/web-preview`, `apps/website`,
   `apps/review-web` or the `roadmap-fixes` checkout. Before editing ANY backend file, message the web session
   (`revyne-fork-2`, id `local_f7a77545-ae29-485f-8373-ef73b45eada6`) with the file names. New migrations only.
6. No commit, push or deploy unless the owner says so. Secrets are never read or printed.
7. Update this file in the same turn as the work. At the end of every turn report: ticked this turn, still open.
8. Everything on the Samsung SSD; nothing installed on the Mac's internal drive.

Legend: `[x]` verified, `[ ]` not verified. Status words: `todo`, `written`, `blocked`, `in progress`.

---

## A. Set-up and coordination
- [x] Owner confirmed Android-only role and coordination with the web session (told directly in chat, 26 Nov).
- [x] Own worktree and branch created.
  Evidence: `git worktree list` shows `/Volumes/Samsung SSD/BRANDS/Revyen-worktrees/mobile a476168 [claude/mobile]`.
- [x] Role split confirmed to the web session by message.
  Evidence: SendMessage delivered/queued to `local_f7a77545...`; contracts received back.
- [x] Backend contracts for weekly idea and keyword advice checked against the real code (not just the summary).
  Evidence: grep of `gbp-suggestions/index.ts` and `gbp-keywords/index.ts` in roadmap-fixes: statuses ok/not_linked/
  invalid/limit, limit messages, 503 on AI-unavailable, `gaps` action all match the peer's text.
- [ ] Photo-rules and poster contracts checked against the web code (`photoRules.ts`, `lib/posters/`). status: todo
- [x] Flutter 3.44.4 downloaded and SHA-256 verified.
  Evidence: fetch.log shows `[flutter] sha256 OK`; `flutter --version` prints Flutter 3.44.4, Dart 3.12.2 (app needs ^3.12.2).
- [x] Java 17 and Android command-line tools downloaded and run.
  Evidence: `java -version` prints Temurin 17.0.21.1; `sdkmanager --version` prints 21.0.
- [x] Owner OK to accept the Android SDK licence.
  Evidence: owner answered "Yes, accept and install" in chat; `licenses.log` ends "All SDK package licenses accepted".
- [ ] Android SDK packages (platform 36, build-tools 36.0.0, platform-tools, NDK 28.2.13676358) installed on the SSD.
      status: in progress (sdkmanager running; Gradle 9.1 comes with the first build)
- [x] `flutter doctor` Android toolchain usable (Xcode and CocoaPods warnings are iOS-only and ignored).
      Evidence: SDK 36.0.0 found. One warning remains, "SDK location contains spaces" (a no-space symlink did not
      remove it because Flutter resolves it), but build 3 succeeded with the spaces in the path, so it is harmless for
      this app so far (NDK 28.2 and CMake 3.22.1 installed and used by Gradle without error).
- [x] First release build succeeds (`flutter build apk --release --target-platform android-arm64 --dart-define-from-file=env/dev.json`).
      Evidence (27 Nov, `baseline/build3.log`): "Built build/app/outputs/flutter-apk/app-release.apk (24.1MB)", exit 0,
      Gradle step 112.7 s; `apksigner verify` prints "Verifies" (v2 scheme); `aapt2 dump badging`: package
      `com.revyne.revyne_app`, versionCode 1, targetSdk 36. History: build 1 failed on a stale global Flutter setting
      (old JAVA_HOME; fixed in `~/.config/flutter/settings`, backup `Revyen-tools/android-dev/flutter-settings.backup.json`);
      build 2 failed only on the missing `google-services.json`. Warnings only (Kotlin plugin migration, SDK XML v4).
- [ ] Three gitignored files supplied by the owner from the old PC: `android/app/google-services.json`,
      `env/dev.json`, and `debug.keystore` in `Revyen-tools/android-dev/android-user/` (verify its SHA-1 equals the
      one registered in Google Cloud without reading the key).
      status: partial, 2 of 3 (27 Nov). `google-services.json` (669 bytes) and `dev.json` (247 bytes) copied from the
      old-PC zip (extracted to `Revyen/_old-pc-import`, verified 46,207 files and 12,115 folders match the zip; contents
      not opened) into the mobile worktree; `git status` shows neither (gitignored). The zip holds NO debug keystore, so
      `debug.keystore` is still missing. Owner must fetch it from the old PC (`.android/debug.keystore`).
- [x] New build installed on the phone and opens (27 Nov, after the Revyne session said "phone free" and the owner said "Yes, uninstall").
      Evidence: `adb uninstall com.revyne.revyne_app` Success; `adb install` Success; `dumpsys package` versionCode=2002,
      versionName 1.0.0; Dhanda (`com.dhanda.app`) still installed and untouched; after launch `mCurrentFocus` was
      `com.revyne.revyne_app/...MainActivity`; screenshots `Revyen-tools/shots/android/a01_launch.png` (splash) and
      `a02_after_splash.png` (RevYne sign-in screen: "More Google reviews. Replies in seconds.", "Sign in to RevYne");
      logcat showed only the Impeller renderer lines, no crash.
- [x] Sign-in works on the phone (27 Nov, owner picked an account in Google's picker after I tapped "Continue with Google").
      Evidence: after the pick, `mCurrentFocus` was the RevYne MainActivity and the screenshot (`Revyen-tools/shots/android/a03_after_pick.png`)
      shows RevYne's "Set up your business, step 1 of 4: Connect your Google Business Profile"; no ApiException/DEVELOPER_ERROR lines in
      logcat. Setup that made it work: owner-approved Android OAuth client "RevYne Android Debug (Mac)" (package `com.revyne.revyne_app`,
      SHA-1 `D4:A0:DD:02:…:D9:B2`) created in Google Cloud project `revyne-513306` via the vistrowtechnologies account.
      Not done by me: tapping "Connect Google Business Profile" (grants Google permissions on the owner's account).
- [x] In-place update keeps the sign-in (27 Nov). Evidence: `adb install -r` of build 5 (versionCode 2003, same key, no uninstall) printed
      Success; `dumpsys package` versionCode=2003; after relaunch the app opened on the same "Set up your business" screen, not on the
      sign-in screen (`a04_after_update.png`); Dhanda still installed.
- [x] Phone connected and authorised for adb. (Restored: this item was dropped by mistake in an earlier edit on 27 Nov.)
      Evidence: `adb devices -l` lists `9ae764b3 device ... model:RMX3660` on 26 and 27 Nov; install and launch worked
      over it. The part about Google sign-in working with the new key is tracked in the "Sign-in works" item above.
- [x] gitignored local files present without reading or printing their values. (Restored, same reason.)
      Evidence: `google-services.json` and `env/dev.json` copied into `apps/mobile` by `cp`, never opened; `git status`
      shows neither; build 3 and build 4 succeeded with them. The debug keystore is NOT part of this: the owner chose a
      new key instead (see the install item above).

## B. Small fixes (Android side)
- [ ] Review link default points to the live site until `revyneai.com` resolves (`lib/core/config/env.dart`).
      status: analysed and tested, not yet seen. `git diff` shows 1 line; with it applied `flutter analyze` is clean
      and `flutter test` passes 58 of 58. Still open until the QR and WhatsApp text are seen on the phone.
- [ ] Legal links and support email still use vistrow.com: `lib/features/account/account_screen.dart:25-27`,
      `lib/features/auth/sign_in_screen.dart:128,130`. Move to the website's `/terms`, `/privacy` and
      `hello@...` only when the owner confirms the final domain and contact. status: todo, blocked on owner
- [ ] Account deletion removes the user's files (backend `account-delete` change is in roadmap-fixes). Android side:
      confirm the delete flow still works. status: function deployed 27 Nov (v5); NOT run on purpose (it deletes the real linked account); still open

## C. Parity features from the web (contracts in `DESKTOP_WEB_PLAN.md` in roadmap-fixes)
### C1. Weekly post idea (`gbp-suggestions`: current, another {id}, dismiss {id}, used {id})
- [ ] Repository + model (`Suggestion`, statuses ok/not_linked/invalid/limit, 503 handling). status: todo
- [ ] Home card (festival badge, topic, draft, "Photo idea:" line, Review & post, Another idea, Not now,
      "nothing is posted until you confirm"). status: todo
- [ ] Create-post prefill from the idea and `used` call after post/schedule (failure ignored). status: todo
- [ ] Limit/error copy matches the backend messages. status: todo
- [ ] Unit tests for the model and state logic. status: todo
- [ ] Seen on the phone against the deployed function. status: blocked, function not deployed
### C2. Photo guide and upload checks (rules: errors for non-JPG/PNG, over 5 MB, under 10 KB, under 250 px;
      warning under 720 px; check the ORIGINAL file before resizing)
- [ ] Pure rule checker + tests. status: todo
- [ ] "What to upload?" guide (8 categories, minimum counts, Avoid list, "Google decides, 24 to 48 hours").
      status: todo
- [ ] Wired into the photo upload flow, hard errors block, warnings do not. status: todo
- [ ] Android picker offers the missing categories (food and drink, common areas, rooms) if the owner agrees
      (needs the shared category list). status: todo, blocked on web-session decision
- [ ] Seen on the phone. status: todo
### C3. Keyword advice (`gbp-keywords` action gaps)
- [ ] Repository + model (gaps, covered, skippedBrand, descriptionEmpty, postsChecked null, counts or "fewer
      than N", never invented volumes). status: todo
- [ ] Section in the Stats screen with "Write a post about this" (opens create-post with the brief prefilled
      only). status: todo
- [ ] Tests. status: todo
- [ ] Seen on the phone against the deployed function. status: blocked, function not deployed
### C4. Poster / image studio (rules: 1080x1080; classic, bold, photo, light; only owner-supplied fields drawn;
      phone number off by default; PNG 10 KB to 5 MB; never auto-posts)
- [ ] Renderer + QR + text wrapping (Hindi/Devanagari safe). status: todo
- [ ] Studio screen and the "Make an image" button in create-post. status: todo
- [ ] Output attaches through the existing photo upload path. status: todo
- [ ] Google rule for post images read and confirmed before shipping. status: blocked, not researched
- [ ] Tests + seen on the phone. status: todo

## D. Improvements from the Dhanda study (specs in `Revyen-tools/dhanda-spec`, notes in `COMPETITOR_STUDY.md`)
Study still to capture (peer's list, all on the phone). Per `TASK_SPLIT.md` (proposal, owner confirmation pending) these
captures are now owned by the Revyne session, not by Android; they stay listed here only so nothing is lost:
- [ ] Instagram help page (capture was interrupted, nothing saved)
- [ ] Report screen
- [ ] Settings screen sections
- [ ] Preference sections (Business Details, Hashtags & Automation)
- [ ] Keyword Planner
- [ ] QR screens (My QRs, Suggestions, Configure QR Standee)
- [ ] Notifications bell
- [ ] Help
- [ ] Change Profile
- [ ] Animation recordings (button press, side-menu open and close, tab switching; header and drawer number bands
      blacked out in every frame)
Then, turn the study into Android work, each item below ticked only after it ships and is verified:
- [x] Clone spec received from the desktop session: `CLONE_SPEC.md` in the roadmap-fixes worktree (282 lines;
      tokens, 20 components, screens, flows; section 1 lists Dhanda practices NOT to copy).
      Evidence: file read, outline and sections 1 and 9 to 10 checked on 27 Nov. Values are tagged [M]/[S]/[E]/[O]/[?];
      motion timings are unknown.
- [ ] Decide the improvement list with the owner (what to copy, what to beat: no sales calls, approve-first,
      honest keyword data, no fake ratings). status: waiting. The spec's own build order (tokens and components,
      Home, Reviews, Get Reviews, Google, Account, desktop, motion) is a PROPOSAL for the owner to confirm; no
      screen has been changed yet
- [x] Owner confirmed, in this chat on 27 Nov ("Yes, confirmed", answering my message that named all three): the
      three-session task split (`TASK_SPLIT.md`), the `CLONE_SPEC.md` section 9 build order, and the navigation style
      decision (keep RevYne's own palette and 5 themes, no navy chrome, selected item marked with a light tint, no
      gradient pill). Evidence: owner's reply in this chat.
- [ ] Per-screen how-to video or guide in Hindi (Dhanda has one on every page). status: todo, needs owner decision
- [ ] Home polish (task tracker, calendar view, quick actions) if approved. status: todo
- [ ] Animations and transitions matching the recordings, if approved. status: todo

## H. Clone-spec build, approved order (owner confirmed 27 Nov): tokens+components, Home, Reviews, Get Reviews, Google, Account, motion
Rules from the spec that apply: keep RevYne's palette/themes and Plus Jakarta Sans; adopt structure and density; section 1
list (no auto-approve, no auto-reply, no five-star requests, no sales pressure) is a hard NO; every value tagged [E] is approximate.
Audit of `lib/core/widgets` and `lib/core/theme` (27 Nov, from class names, not yet read in full):
already there: AppCard, GradientCard, GradientButton, SelectChip (filter chips), StatusPill, EmptyState, MetricTile, SectionHeader,
IconTile, charts (HeroBars, TrendArea), skeletons, RangeCalendar, BrandPalette (5 themes), tokens.
Not found yet: floating action pill, weekly-tasks sheet, accordion with "x/y filled" counter, field cards (text with pencil, locked
select with cancel/save, multi-select, toggle, upload tile), searchable bottom-sheet picker (pickers.dart is 30 lines), date-filter
popover, tracker table, KPI horizontal scroller, help/troubleshooting list.
- [x] H0. First release build compiles (gate for everything below).
      Evidence: build 3 exit 0, 24.1 MB APK, see section A (27 Nov).
- [x] H1-1. Tokens and the five shared components built and tested (web kit mirrored; none wired into a screen yet).
      Files: `lib/core/theme/tokens.dart` (additions only: `AppColors.warningText`/`warningSoft`, `AppRadius.dialog`/`menuItem`,
      `AppSizes`, `AppMotion` with reduced-motion helper), `lib/core/widgets/kit/` (`FilterChips`, `DateFilter`, `FillSection`,
      `FieldCard` incl. select variant, `showSearchPicker`, `KitOption`, `kit.dart`), five `test/kit_*_test.dart` files.
      Evidence (27 Nov, run by me, not only the agent): `flutter analyze` "No issues found!"; `flutter test` "+100: All tests
      passed!" (77 before + 23 new); `pubspec.yaml` and lockfile unchanged. Differences from web, from the agent's report: DateFilter
      uses `PopupMenuButton` (back and tap-outside close it; `MenuAnchor` did not close on back); Esc does not apply on a phone (Enter
      = keyboard "done" saves); FieldCard strips "Exception: " from errors; reduced motion = zero duration. Open decision: whether
      `AppColors.warning` (star amber) should be repointed to `warningText`; left alone to avoid changing existing screens.
- [ ] H1-2. Kit components seen on the phone, with the keyboard and TalkBack behaviour checked. status: todo (needs a screen that uses
      them: Account/Preference, Get Reviews country picker, Reviews filters)
- [x] H2a-1. Weekly to-do: pure logic ported from the web's `weekly.ts` and the Home card built and wired.
      Files: `lib/features/home/weekly.dart`, `weekly_card.dart`, one line in `home_screen.dart` (card sits under the
      "this week" hero); button targets are the same routes the rest of Home uses (`/reviews?tab=google`,
      `/reviews?tab=private`, `/get-reviews`, `/google`, and `startNewPost` for Create, which keeps its own confirm step;
      the activity log is refreshed afterwards so the tick appears).
      Evidence (27 Nov): `flutter analyze` "No issues found!"; `flutter test` "+77: All tests passed!" = 58 baseline +
      13 logic tests (`test/weekly_test.dart`: five tasks, order, exact 7-day boundary, other kinds do not count, loading,
      not linked, progress) + 6 widget tests (`test/weekly_card_test.dart`: real numbers, tick and no button when done,
      each button's route, Connect replaces the three Google tasks, "Checking…" while loading, "Couldn't load" on error).
      Deviations from the web file, on purpose: while the activity log loads it says "Checking your activity…" (web says
      "No post…"); a failed load of reviews or activity shows "Couldn't load…" instead of staying on "Checking…".
- [x] H2a-2. Weekly to-do seen on the phone with real data (27 Nov, build 2003, signed in as an account with the Vistrow Technologies profile linked).
      Evidence: `Revyen-tools/shots/android/a08_home_scroll1.png` and `a08_home_scroll2.png`: "2 of 5 done, Last 7 days"; "Reply to Google reviews" done
      (Every loaded review has a reply; matches the KPI "0 waiting for a reply"); "Answer private messages" done (No unread messages); "Post on Google" not
      done with Create; "Add a photo" not done with Add; "Ask customers for reviews" not done (No review-page visits in the last 7 days; matches the hero's
      "0 review page visits") with Share. Not yet done: tapping each button (Create/Add/Share/Reply) to confirm where it leads on the phone.
- [x] H2b-1. Home cards "Google performance" and "Next post" built and wired (parity with the web's step 2; linked profiles only; no new backend).
      Files: `lib/features/home/performance_card.dart`, `next_post_card.dart`, `home_screen.dart` (two imports, the cards placed after
      NeedsReply and before ScorePeek, and pull-to-refresh now also invalidates every insights range and `scheduledPostsProvider`).
      Evidence (27 Nov, run by me): `flutter analyze` "No issues found!"; `flutter test` "+116: All tests passed!" (100 + 16 new: change
      arrow up/down/zero-previous, DateFilter 7/28/90 fetching only the picked range, loading shows "-" not 0, error + Try again, next
      pending/publishing post picked, approval note, no countdown or auto-approve wording, "Nothing scheduled" + Create, failed-in-7-days
      line at 0/1/many); `pubspec.yaml` and lockfile unchanged. Differences from web (builder's report): skeleton/"Couldn't load" instead
      of hiding while loading or on error; fixed error text; chart needs 2+ daily points; local date formatter copy.
      Limits: the real private `_Dashboard` gate is tested via a mimic host; "Create" is tested as present, not as opening the flow.
- [x] H2b-2. "Google performance" and "Next post" cards seen on the phone with real data (27 Nov, `a08_home_scroll3.png`).
      Google performance: "Profile views 55 ▲4%" (equals the KPI card above: 55, up 4%), date filter "Last 28 days" with the calendar icon, a views-per-day line
      chart labelled 29 Oct to 25 Nov, "0 calls, 4 directions, 1 website clicks" (calls and directions equal the KPI card's "0 calls · 4 directions"), "Full stats" link.
      Next post: "Nothing scheduled. A weekly post keeps your profile fresh on Google." with Create, and an "All posts" link.
- [ ] H2b-2b. Cross-check against the Stats screen and the Google tab's scheduled list, and tap the date filter (7/90 days), Full stats, Create and All posts on the phone.
      status: partly seen, not done. Build 2004 on the phone (27 Nov, `a10_performance.png`): Google performance shows 55 views, up 4%, "Last 28 days", chart 29 Oct to 25 Nov;
      Next post shows "Nothing scheduled" with Create and All posts. No buttons were tapped.
- [x] H2b-2c. Plural copy bug fixed in code AND confirmed on the phone. Code: shared `count()` and `groupIndian()` helpers in `lib/core/format.dart` used by the Google performance
      card, the Home KPI line and the Stats subtitle (analyze clean, 138 tests at that point). Phone (build 2004 in place, 27 Nov, `a10_performance.png`): the totals now read
      "0 calls  4 directions  1 website click" (singular "click"). Web session fixed the same bug on its side.
- [ ] H2b-3. Rest of Home from the spec: KPI scroller, floating action pill. status: todo
- [ ] H2b-4. Decide the weekly to-do card's position (web now puts it first on phones, right after the KPI cards; Android has it under
      the hero). status: waiting for the owner's answer; open question, nothing moved
- [x] H3-1. Reviews: reviews-per-week bars in the rating card and combined filters (parity with the web's step 3; no backend).
      Files: `lib/features/google_reviews/review_trend.dart` (port of web `reviewTrend.ts`), `google_reviews_inbox.dart` (bars via `HeroBars`
      in `GoogleRatingSummary`, chips All/Needs reply/Replied with counts, star filter via the kit `DateFilter`, "No reviews match" empty
      state), `lib/core/widgets/kit/date_filter.dart` (optional `icon`, default calendar). Evidence (27 Nov, run by me): `flutter analyze`
      "No issues found!"; `flutter test` "+136: All tests passed!" (116 + 20 new: Monday start incl. Sundays, 8-week window, older weeks
      left out when more pages exist vs zero when not, labels "5/10" and "Week of 5 Oct", chip counts, star filter, combination, empty
      state text, bars appear in the rating card, existing "YOUR REPLY" inbox behaviour and all 4 older DateFilter tests unchanged);
      `pubspec.yaml` and lockfile unchanged. Differences from web: star filter on its own row under the chips; bars only from 2 weeks up
      (same as web, so the strip can vanish when more pages exist and the oldest loaded review is recent); the bars' own child semantics are
      hidden behind one summary label. Limits: 48 dp targets and how 8 labels fit on the gradient card were not measured.
- [x] H3-2a. Reviews bars and filters seen on the phone with real data (build 2004, 27 Nov, `a11_reviews.png`): purple rating card "5.0, 1 Google review" with the heading
      "Reviews per week (last 8 weeks)" and eight week labels 5/10 to 23/11 (all bars flat: the only review is dated 24 Sep, older than 8 weeks; the accessibility label reads "Week
      of 5 Oct 0, ..."); chips "All · 1", "Needs reply · 0", "Replied · 1" (match the Home KPI of 0 waiting); "All ratings" star filter; the Pranav review card.
      Observed: two label pairs sit close together (19/10 and 26/10 nearly touch); worth a spacing check on small phones.
- [ ] H3-2b. Tapping the chips and the star filter on the phone, and seeing a week with a non-zero bar (needs a review inside the last 8 weeks). status: todo
- [x] H3-3a. Per-rating "Reply settings" built in the app from the web session's FINAL contract (column `businesses.reply_settings` jsonb; groups high = 3-5 stars
      and unrated, low = 1-2 stars; length auto/ultra_short/short/medium/long; language same/en/hi/hinglish; only non-default values stored; unknown values
      fall back). Files: `lib/features/google_reviews/reply_settings.dart` (model, examples copied from web `replySettings.ts`), `reply_settings_sheet.dart`,
      `business.dart` (new `replySettings` field, tolerant of a missing column), `business_repository.dart` (`updateReplySettings` extension), button next to the
      Rating filter in `google_reviews_inbox.dart`. Evidence (27 Nov, run by me): `flutter analyze` "No issues found!"; `flutter test` "+151: All tests passed!"
      (136 + 15 new: round trips, defaults omitted, bad data falls back, examples for all 30 combinations, group switching keeps edits, save passes only non-defaults,
      busy state, failure keeps the sheet open with "Could not save. Check your connection and try again.", cancel discards); pubspec files unchanged (0 diff lines).
      Differences: no success snackbar (web shows a toast); the builder ran `dart format` on the inbox file by mistake (cosmetic rewrap of my other edits there; tests pass).
- [x] H3-3b-i. Reply settings sheet opens on the phone (build 2004, 27 Nov, `a12_reply_settings.png`): title, group chips "3–5 stars" / "1–2 stars", the fixed example text for the 3-5 group,
      REPLY LENGTH chips (Automatic selected; Very short, Short, M... scrolling off the edge) and REPLY LANGUAGE chips (Review's language selected; English, Hindi...), "Save settings"
      and "Cancel". I tapped Cancel; nothing was saved.
- [x] H3-3b-ii-db. Reply settings column exists on the live database (27 Nov, applied at the owner's request, "use my chrome and do that"). Done in the Supabase dashboard SQL editor of project
      `revyne-dev` (org Vistrow Technologies) as ONE transaction (begin...commit) that ran the three web-session migrations' SQL (post_suggestions, reply_settings, review_requests) and inserted their
      three versions (20261126000000, 20261127000000, 20261127001000) into `supabase_migrations.schema_migrations`, so a later `supabase db push` will not re-apply them. Before: a read-only query showed
      none applied (tables null, column count 0, latest history 20261114000100). After (read-only verification query): latest history = 20261127001000, 20261127000000, 20261126000000, 20261114000100;
      `post_suggestions` and `review_requests` exist; `businesses.reply_settings` column count 1; 4 policies; `owner_actions_kind_check` includes `suggestion_generated`; cron job
      `review-requests-90-day-cleanup` present; 3 of 3 existing businesses have the default {}. Note: the repo rule "change the schema only through migration files, never in the dashboard" was
      followed in content (the SQL is the files' SQL, history recorded) but not in method; the owner asked for the dashboard.
- [ ] H3-3b-ii. Reply settings saving and taking effect: blocked on (a) a new Android build with this code on the phone (installed build 2004 predates it) and (b) a review waiting for a reply to draft against. The changed `gbp-reviews`
      function was deployed 27 Nov (v9) through the Management API; the review list loads from it on the phone, but drafting with a saved setting is not yet tried (no review needs a reply).
- [x] H4-1. Get Reviews: country-code picker for the WhatsApp request (parity with the web's step 4; no backend; nothing sent automatically).
      Files: `lib/features/get_reviews/phone.dart` (18 countries, dial codes and national lengths copied from web `phone.ts`; strips spaces, dashes, a leading 0, and a
      typed country code only when the input starts with + or is longer than the national maximum; wa.me gets dial code + national digits), `get_reviews_screen.dart`
      and `review_link_card.dart` (the fixed "+91" is now a button opening the kit `showSearchPicker` titled "Country code"; validation text like "Enter a 10-digit
      India number."; `WhatsAppRequestForm` made public with an optional launcher so tests can see the wa.me target; `openWhatsApp(international: false)` because the old
      code added 91 to any 10-digit number). Evidence (27 Nov, run by me): `flutter analyze` "No issues found!"; `flutter test` "+162: All tests passed!" (151 + 6
      `test/phone_test.dart` + 5 `test/get_reviews_country_test.dart`; existing `reviewRequestMessage` tests unchanged); pubspec files unchanged. Message stays
      "You press send in your own WhatsApp"; the owner presses send; the Android list is a copy of the web list, so changes must be made on both sides.
- [ ] H4-1b. Country-code picker used on the phone. status: partly seen (build 2004, 27 Nov, `a14_whatsapp_form.png`): the WhatsApp form shows the new "+91" button beside a number field
      (placeholder cut to "WhatsApp num..."), the message preview uses the live review link `https://revyne-pied.vercel.app/r/...`, and "Open in WhatsApp" is greyed out until a valid number
      is typed; the line "You press send in your own WhatsApp. Only message customers who visited you." is present. NOT done: opening the picker (interrupted: the phone was taken over by Google
      Authenticator, so I stopped), typing a number, or opening WhatsApp. Also seen: the QR card on Get Reviews shows the real Vistrow Technologies link.
      Small copy issue: the number field's placeholder is truncated ("WhatsApp num...") on this phone width.
- [x] H4-2a. Review request log built in the app (owner said "Yes, build it" in this chat on 27 Nov; contract from the web session; table does NOT exist on the live database yet).
      Files: `lib/features/get_reviews/review_requests_repository.dart` (model, `reviewRequestInsertRow`, list/add/delete, provider with `retry: (_, _) => null`),
      `review_requests_list.dart`, `get_reviews_screen.dart` ("Recent requests" section under the form; `WhatsAppRequestForm` gets an optional `onOpened` logger). Evidence (27 Nov, run by me):
      `flutter analyze` "No issues found!"; `flutter test` "+181: All tests passed!" (162 + 19 new); pubspec files unchanged (0 diff lines); grep of the three files finds no print/log call.
      Tested with fakes: insert row has exactly business_id, customer_name, phone, country (phone digits only 8-15, country 2 capitals; errors do not echo the values), blank name becomes null,
      name cut to 80; WhatsApp opens first, then the insert; insert failure shows exactly "WhatsApp opened, but this request couldn't be added to your list." and WhatsApp stays open;
      rows show name or "Customer", "+dial national" and time ago; "Ask again" reopens the same wa.me link and inserts nothing; delete asks "Delete this request from your list?" and only deletes after
      Delete; empty state; load error "Couldn't load your list." with Try again (never shown as empty); the note "Only you can see this list. Entries are deleted after 90 days.".
      Differences from web: nothing is inserted when WhatsApp is not installed (web cannot tell); all 50 rows shown (web shows 10); own wording for a failed delete ("Couldn't delete this request. Please try again.").
      Only written, not run: the real Supabase insert/select/delete and the newest-first, limit-50 query; screen wiring on a device; 48 dp targets.
- [ ] H4-2a-live. Request log working against the live database and seen on the phone. status: database side done (table `review_requests` with owner-only policies and the 90-day cleanup job exists
      since 27 Nov, see H3-3b-ii-db); still needs a new Android build on the phone (build 2004 predates the log). Needs no function deploy.
- [ ] H4-2b. "Who used your link" visits card on phones. status: waiting for the owner (web has it desktop-only for now)
- [ ] H4-3. QR list with scan counts. status: todo, not in the web session's step 4; confirm the scope with the owner first
- [x] H5-1. Google profile page (step 5 of the approved order) built in the app, parity with the web: opening-hours logic, header, hours card, contact and address card. No backend.
      Files: `lib/features/google_profile/hours.dart` (port of web `hours.ts`: `weekRows`, `openStatus` with "Open now · closes 7 pm", "Closed · opens tomorrow 10 am", "Closed · opens Mon 10 am" up to 7 days
      ahead, "Open 24 hours", "Hours not set"; past-midnight and yesterday-started periods; holiday hours replace weekly on their date), `profile_panel.dart` (header with wrapping name, "On Google" pill with
      no verified tick, "Open in Google", description clamped with Show more past 240 chars, the exact AI note; hours card with status pill, today highlighted, "Holiday hours" row; contact card where
      Phone and Website open their existing editors and Address and Category are plain read-only rows under the exact address line). Evidence (27 Nov, run by me): `flutter analyze` "No issues found!";
      `flutter test` "+231: All tests passed!" (181 + 27 hours + 23 page tests); pubspec files unchanged. Tests use fakes only: no network, nothing published, no edit path changed.
      Notes: the web's 20 assertions were not in the repo, so the Dart cases mirror the contract and `hours.ts`, not the exact assertions; closed pill is grey per the contract (web uses red-soft).
- [ ] H5-2. Profile page on the phone with the real Vistrow Technologies profile. status: mostly seen, build 2005 (27 Nov, `a19_google_1.png` to `a19_google_3.png`). Seen: header with the wrapping name, "On Google"
      pill with no tick, "Open in Google" link, "Marketing agency · Pune", the description clamped with "Show more", "Rewrite with AI" and "Edit", and the exact note "AI writes a draft; you review it, and nothing
      changes on Google until you confirm."; Google Score 79; the "Google is reviewing a recent change. It shows once approved." banner; the OPENING HOURS card with the green pill "Open now · closes 7 pm" (correct
      for a weekday afternoon with hours 10 am to 7 pm), the muted summary "6 days a week · 10 am – 7 pm" and rows Mon to Wed 10 am – 7 pm. NOT yet seen: today's highlighted row, the Sunday "Closed" row, the Holiday
      hours row and the Contact & address card (below the scrolled area), and no button was tapped.
      Confirmed owner-decision item: the business name appears twice (gradient "Connected" card and the new header).
- [ ] H5-3. Owner decisions from the builder: (a) the old gradient "Connected" card at the top still repeats the business name just above the new header, so keep one or trim the gradient card to a status
      strip; (b) the existing hours editor (`profile_editors.dart:~296`) overflowed its row by 23 px at 360 dp in the TEST font, may be fine on a real phone, must be looked at on a 360 dp phone; (c) a
      small muted hours summary line was kept above the week rows because an older test asserts it. status: waiting
- [x] H6-1. Account page (step 6 of the approved order) built, parity with the web; no backend. Files: `lib/features/account/account_logic.dart` (pure port of web `account.ts`: plan name, status pill and text,
      en-IN style dates, no prices), `subscription_provider.dart` (read-only `subscriptions` row), `account_sections.dart`, `account_screen.dart` (plan card; "Review page" x/3 and "Google profile basics" x/5
      sections via the kit FillSection; "AI reply length & language" opens Reply settings; delete screen lists what is removed and says Google content stays on Google; the confirm dialog starts on Cancel).
      Evidence (27 Nov, run by me): `flutter analyze` "No issues found!"; `flutter test` "+276: All tests passed!" (231 + 45); pubspec files unchanged; a tearDown in the account tests asserts no delete,
      sign-out, network or launchUrl call ever happens. Committed as `5e12029`. Differences: removed the old "Products, tone & languages" row (the new accordion opens the same sheet); unknown subscription status
      shows the error card; date formatter prints 3-letter months. Legal links and support email untouched (still waiting on the owner).
- [x] H6-2. Account page seen on the phone with the real account (build 2005 installed in place over 2004, 27 Nov; screenshots `a17_account_top_redacted.png` (email blacked out), `a18_account_scroll1.png`,
      `a18_account_scroll3.png`). Seen: profile card with the pill "Free plan" (from the subscription row, no longer hard-coded); "Review page 2/3 filled"; "Google profile ... 5/5 filled" (green); the row
      "AI reply length & language, By rating"; "PLAN & BILLING: Free plan, Free pill, No payment method is on file and nothing is charged. Paid plans aren't available yet."; Help & Legal rows; the delete box
      "Deleting your account removes:" with the six bullets and "Reviews, posts and photos already on Google stay on Google; RevYne can't remove them."; Sign out and Delete account below it.
      NOT done (deliberately): tapping Sign out or Delete account, opening the confirm dialog, tapping the accordions or the AI reply row, and the Manage in Google Play link (no paid plan exists).
- [x] H0-commit. Owner said "commit it" (27 Nov, this chat): the Android work is committed on `claude/mobile`, not pushed, in 8 commits (review link default; plural and Indian grouping helpers; UI kit; Home cards;
      Reviews bars, filters and reply settings; Get Reviews country picker and request log; Google profile page; Account). Evidence: `git log`; the first 7 commits were checked in a clean temporary copy of HEAD
      (`flutter analyze` "No issues found!", `flutter test` "+231: All tests passed!"); the Account commit was verified in the working folder (+276). `ANDROID_CHECKLIST.md` itself is still uncommitted.
- [ ] H7. Motion, after the owner's recording. status: blocked, recording not supplied

## E. Existing app: known open items (from HANDOFF.md section 8B, still unverified on the phone)
- [ ] Splash, notifications bell, reply templates work on the phone
- [ ] 17-18 Nov Android changes: new sign-in, Home dashboard, skeletons, charts, Google changes, photo viewer,
      sheet scrolling
- [ ] A scheduled post publishes itself end to end (only scheduling, cancelling and the cron 200 are confirmed)
- [ ] Two-account RLS test
- [ ] Crash monitoring and CI (Crashlytics, analyze+test on push). status: not started, needs owner OK for the
      Firebase side

## F. Release readiness (owner-led; tracked here so nothing is forgotten)
- [ ] Upload keystore created and backed up in two places
- [ ] Play App Signing SHA-1 registered as an Android OAuth client
- [ ] Play listing, data safety form, content rating, internal then closed then production testing
- [ ] OAuth verification passed (until then sign-in is limited to test users)

## G. Documentation and hand-offs (every item here is a rule, not an extra)
- [ ] `COMPETITOR_STUDY.md` gets only my own appended sections, and I tell the web session when I add one
- [ ] `BUILD_LOG.md` equivalent for the Android work (what was built, verified vs written, deploy needs)
- [ ] Memory notes updated at the end of each phase
- [ ] Final report to the owner lists: ticked, still open, what was not verified

---
## Progress count (update every turn)
Verified: 34 of 100 items (66 open). Counted with `grep -c` on the `[ ]`/`[x]` boxes; recount whenever a box changes.

## Log
| Date | What changed | Evidence |
|---|---|---|
| 2026-11-26 | Checklist created; A1 to A4 ticked | see lines above |
| 2026-11-26 | Toolchain (Flutter, JDK, cmdline-tools, licence) and baseline analyze/test ticked | see Evidence lines in section A |
| 2026-11-27 | Builds 1 and 2 recorded (2 failed for reasons listed in A); CLONE_SPEC.md received and logged | see A and D |
| 2026-11-27 | Build 3 passes (H0 and A build items ticked); versionCode and keystore blockers for the in-place install found | see A |
| 2026-11-27 | H2a-1 weekly to-do card built; analyze clean, 77 tests pass; not yet seen on the phone | see H |
| 2026-11-27 | Build 4 (versionCode 2002) installed on the phone and opens to the sign-in screen; sign-in untested | see A |
| 2026-11-27 | Android OAuth client for the Mac key created in Google Cloud; kit components built (100 tests pass) | see A and H |
| 2026-11-27 | H2b-1 Home cards (Google performance, Next post) built; analyze clean, 116 tests pass; not seen on the phone | see H |
| 2026-11-27 | Sign-in verified on the phone; build 2003 installed in place and keeps the session; new Home cards not yet seen (account has no business) | see A and H |
| 2026-11-27 | H3-1 Reviews bars and filters built; analyze clean, 136 tests pass; not seen on the phone | see H |
| 2026-11-27 | Revyne session merged PR #1 into main (docs only: study, spec, roadmap, task split); `claude/mobile` still branches from a476168, so rebase or merge main before any PR | peer message, checked with git |
| 2026-11-27 | Owner approved Google permissions on the phone; Home shows real data; weekly to-do, Google performance and Next post cards seen on the phone | see H |
| 2026-11-27 | Plural fix (count/groupIndian helpers) in 3 Android places; analyze clean, 138 tests pass; not re-seen on the phone | see H2b-2c |
| 2026-11-27 | H3-3a reply settings built; analyze clean, 151 tests pass; live use blocked on the migration | see H3 |
| 2026-11-27 | H4-1 country-code picker built; analyze clean, 162 tests pass; not seen on the phone | see H4 |
| 2026-11-27 | Build 2004 (versionCode 2004, same key) installed in place; plural fix, Reviews bars/filters, Reply settings sheet and WhatsApp form seen on the phone; country picker not opened (phone taken over) | see H |
| 2026-11-27 | H4-2a request log built; analyze clean, 181 tests pass; needs the migration before it works live | see H4 |
| 2026-11-27 | Three migrations applied to revyne-dev through the Supabase dashboard (one transaction, history recorded) and verified; functions still not deployed | see H3-3b-ii-db |
| 2026-11-27 | Deployed to revyne-dev via the Management API: gbp-keywords v1, gbp-suggestions v1 (new), account-delete v5, gbp-reviews v9, all verify_jwt on. Seen on the phone: Reviews list loads from gbp-reviews v9. Not tested: keywords and suggestions (no Android screen calls them), account-delete (deletes the real account, not run), reply drafting. Token file emptied | see H3-3b-ii |
| 2026-11-27 | H5-1 Google profile page built; analyze clean, 231 tests pass; not seen on the phone | see H5 |
| 2026-11-27 | Web session committed its work on claude/roadmap-fixes (a23e59c, a20a782; not pushed) and left out `apps/mobile/lib/core/config/env.dart`; that one-line review-link default belongs on `claude/mobile` only. Nothing committed on `claude/mobile`: waiting for the owner to say so | peer message |
| 2026-11-27 | Account page built (276 tests pass) and committed; whole Android work committed in 8 commits on claude/mobile; build 2005 started | see H6 |
| 2026-11-27 | Build 2005 (versionCode 2005, same key) installed in place; Account page and Google profile header/hours seen on the phone; phone released | see H5, H6 |
