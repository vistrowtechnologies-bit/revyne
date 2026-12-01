# Match checklist: does what's built match the clone?

Owner's rule (27 Nov 2026): after each thing is built, verify it **visually and in the code** against
`SCREEN_BRIEF.md` and `CLONE_SPEC.md` (sections 1 to 4.1 and 8). The Revyne session verifies; the Browser and APK
sessions build. Nothing is ticked on a builder's word alone.

How a row gets ticked
1. Builder tells Revyne "<item> done on <web|android>, commit/build <id>".
2. **Visual:** Revyne opens it and takes screenshots. Web: browser pane at 390 px (phone) and 1440 px (desktop),
   sample data or real data, saying which. Android: phone over adb, only after APK says the phone is free, RevYne
   app only, header cropped. Compared side by side with the brief and the Dhanda reference image.
3. **Code:** Revyne reads the builder's code read-only: right tab/route, components from the shared set, sizes and
   colours from the tokens (no hard-coded values that differ), do-not-copy rules respected (no auto-post, confirm
   dialog before anything goes to Google, no five-star request text).
4. Result goes in the row: [x] matches, [!] differs (with what to fix, sent to the builder), [ ] not checked yet.
   Builders fix, then ask again.

Legend per cell: [ ] not checked, [x] matches (date), [!] differs (note), n/a.

| # | Screen / item (SCREEN_BRIEF) | Web visual | Web code | Android visual | Android code | Notes |
|---|---|---|---|---|---|---|
| N1 | Bottom tabs: Home, Reviews, Get Reviews (raised), Posts, Photos; white bar, tint | [x] 27 Nov, sample data | [x] re-checked 27 Nov: aria-current moves with the active tab (commit 10494fd) | [x] 27 Nov, build 2016, real data | [x] AppColors tokens, no hard-coded colours | order, icons, raised Get Reviews, white bar with tint all match |
| N2 | Header on every tab: menu, mark, bell, photo | [!] 27 Nov, sample data | [x] | [x] 27 Nov, build 2016, real data | [ ] | menu, mark, bell, photo present; menu glyph is a 'list' icon until the owner OKs adding the menu icon to the font; Android: real menu icon (web still uses a list icon) |
| N3 | Side drawer items and order (CLONE_SPEC 4.1) | [x] 27 Nov, sample data | [x] | [x] 27 Nov, build 2016, real data | [ ] | drawer items and order exactly as CLONE_SPEC 4.1; react-aria dialog; Android: exact order, business logo and city in the drawer header |
| N4 | Desktop sidebar: white, tint + left bar, same order | [!] 27 Nov, sample data | [x] | n/a | n/a | white 264 px sidebar, tint + 3 px left bar, order matches; extra 'Notifications' item not in the owner's list (owner to decide) |
| H1 | Home: business card + KPI scroller | [!] 27 Nov, sample data | [ ] | [!] 27 Nov, build 2016, real data | [ ] | KPI cards are a 2x2 grid, not a horizontal scroller (minor); Android: same 2x2 grid as web |
| H2 | Home: weekly to-do card + sheet | [!] 27 Nov, sample data | [ ] | [!] 27 Nov, build 2016, real data | [ ] | 5 rows (adds private messages), no 'approve this week's post' row, targets fixed, no floating pill or sheet; Android: 5 rows, one overall bar, no editable targets, no pill |
| H3 | Home: this week's post idea card ("nothing posted until you confirm") | [!] not on Home | [ ] | [x] 27 Nov, build 2016, real data | [ ] | weekly idea card moved to Posts; brief wants it on Home plus a compact banner on Posts; Android: on Home and on Posts, with 'Nothing is posted until you review it and confirm' |
| H4 | Home: next post card ("Scheduled for", no countdown) | [!] 27 Nov, sample data | [ ] | [ ] not checkable (nothing scheduled) | [ ] | 'Scheduled' with date, approval note, Cancel, no countdown: good; no poster thumbnail |
| H5 | Home: performance chart with 7/28/90 filter | [x] 27 Nov, sample data | [ ] | [ ] | [ ] | line chart with 'Date filter' popover: 7 / 28 / 90 days |
| H6 | Home: profile completion bar | [!] not built | [ ] | [ ] | [ ] | Google Score tasks exist instead |
| R1 | Reviews: carousel (per-week chart, rating card) | [!] 27 Nov, sample data | [ ] | [!] 27 Nov, build 2016, real data | [ ] | rating and per-week chart are one card, not a 2-page carousel; Android: one card, not a carousel |
| R2 | Reviews: star filter + All / Needs reply / Replied / Private | [x] 27 Nov, sample data | [ ] | [x] 27 Nov, build 2016, real data | [ ] | Google / Private / Visits tabs, All / Needs reply / Replied, All ratings filter; Android: Google / Private / Visits, All / Needs reply / Replied, All ratings, Reply settings |
| R3 | Reviews: reply flow with editable AI draft and confirm | [x] 27 Nov, sample data | [x] ConfirmDialog before postReply and delete | [ ] | [ ] | editable draft, template chips, Draft with AI, approval note |
| R4 | Reviews: reply settings per rating, realistic sample | [ ] | [ ] | [ ] | [ ] | |
| G1 | Get Reviews: QR + poster + link visits | [!] 27 Nov, sample data | [ ] | [x] 27 Nov, build 2016, real data (QR card only) | [ ] | QR, A5/A4 poster PDF, link present; link-visits card desktop-only; Android: rest of the page not checked |
| G2 | Get Reviews: WhatsApp request with country picker, no stars, no birthday | [!] 27 Nov, sample data | [x] no star wording, no birthday field | [ ] | [ ] | country list not pinned India, US, UK, UAE, Australia |
| G3 | Get Reviews: request log (Ask again, delete, empty state) | [x] 27 Nov, sample data | [ ] | [ ] | [ ] | Ask again, delete, 90-day note; empty-state wording not checked |
| P1 | Posts: chip filters, date filter, count pill | [x] 27 Nov, sample data, 390 + 1440 px (web code now commit 05e2945) | [ ] | [x] 27 Nov, build 2019, real data | [ ] | Ideas / Scheduled / Posted / Not posted, Pending / Approved / Rejected, count pill, date filter; chip row scrolls sideways at 390 px (fine); Android: chips, All time filter, '2 posts' pill seen |
| P2 | Posts: post cards with status line | [x] re-checked 27 Nov, sample data, 390 px (web: commit 05e2945) | [ ] | [x] 27 Nov, build 2019, real data | [ ] | thumbnails, coloured status lines incl. 'Google is checking' and 'Rejected by Google'; scheduled posts show an icon tile (private bucket, on purpose); at the bottom of the list the last card ends 24 px under the floating 'Create post' button (needs bottom padding); FIXED: 36 px clear above the Create post button at the end of Posted; Android: thumbnails, green 'Posted' dates; Create post pill centred (web: right-aligned); web pill centred like Android (re-checked 27 Nov) |
| P3 | Posts: detail, poster studio, schedule, confirm dialog | [x] re-checked 27 Nov, sample data, 390 px (web: commit 05e2945) | [x] Retry now opens 'Post this on Google now?' and calls retryScheduled only on 'Post it' | [ ] Scheduled / failed not seen (none on the account) | [x] re-checked 27 Nov, build 2020: 'Post this on Google now?' inside retryFailedPost, so both the card and detail Retry ask first (not seen on phone: no failed post) | detail sheet with reason, Retry, Write a new post, Cancel/Delete with confirm; live posts can't be edited (Google limit, on purpose); Retry backend not deployed; FIXED in code; Android:  |
| F1 | Photos: explainer, category chips with "x of 3" | [x] re-checked 27 Nov, sample data, 390 px (web: commit 05e2945) | [ ] | [x] re-checked 27 Nov, build 2021, real data | [ ] | explainer with 24 to 48 h, category chips with counts, grid per category, Add photo pill (desktop: header button); explainer text squeezed to 6 lines beside 'What to upload?' at 390 px; 7 categories + Other (backend list, on purpose); FIXED: What to upload? sits under the text; text cites Google's 'at least 3'; 36 px clear above Add photo; Android: explainer, chips with ticks, grouped grid seen; explainer now includes Google's 'at least 3' line (build 2021); web re-checked 27 Nov: PROFILE counts as Logo (code + 'Logo 1 of 1' on screen), ticks on met targets, pill centred 195/390 with 14 px above the raised tab; tick now a filled green check on web too, re-checked 27 Nov |
| F2 | Photos: add sheet, guide with Avoid list, upload checks | [x] re-checked 27 Nov, sample data, 390 px (web: commit 05e2945) | [x] category tap only selects; 'Add this photo to Google?' confirm runs the upload (code read; dialog not shown by me because it needs a real file) | [ ] upload not tried (real profile) | [x] re-checked 27 Nov, build 2020: 'Add this photo to Google?' in the Photos sheet and the old startAddPhoto path (not tried on phone: real upload); old sheet wording fixed in 2021 ('Pick what it shows. You'll confirm before it goes to Google.') | add sheet with What to upload?, gallery, camera on touch devices; upload checks on the original file; FIXED in code; Android:  |
| D1 | Manage Google Profile layout, confirm on save | [ ] not checked | [x] 'Update your Google profile?' confirm before every save (Browser's note was wrong) | [ ] | [ ] | category and opening-date rows read-only or missing (Browser report) |
| D2 | Reports | [ ] | [ ] | [ ] | [ ] | |
| D3 | Keywords (no invented volumes) | [x] 27 Nov, sample data | [ ] | [ ] | [ ] | no invented volumes, Google's '< N' shown honestly, 'Write a post about this' |
| D4 | My plan (no ticker, plain cancel) | [ ] | [ ] | [ ] | [ ] | |
| D5 | Preferences: accordions, fill counters, edit/X/check fields | [ ] | [ ] | [ ] | [ ] | |
| D6 | Account: grouped settings, delete, in-app help (no "Talk to Sales") | [ ] | [ ] | [ ] | [ ] | |
| D7 | Notifications list + empty state | [x] 27 Nov, sample data | [ ] | [ ] | [ ] | list with type icons, Mark all read, 30-day note |
| T1 | Tokens: sizes and type scale per CLONE_SPEC 2.2 to 2.4 | [ ] | [ ] | [ ] | [ ] | |
| H7 | Home: 'Needs your reply' list | [x] re-checked 27 Nov, sample data, 390 px | [ ] | [ ] | [ ] | reviewer names cut to ~4 letters at 390 px ('Asha ...', 'Meer...'); stars and date take the row; fixed in 10494fd: names in full, stars on a second line |
| X1 | Desktop: no sideways scroll | [x] 27 Nov, sample data, 1440 px, 11 pages | n/a | n/a | n/a | home, reviews, get-reviews, posts, photos, google, stats, keywords, account, templates, activity |
| T2 | Do-not-copy rules (CLONE_SPEC section 1) hold everywhere | [x] 27 Nov, sample data (checked parts) | [x] (checked parts) | [ ] | [ ] | confirm before Google on replies and profile edits; no countdown on Home; no star wording in requests. Posts and photos not checked yet |
