# How each RevYne screen should look (build brief)

For the Browser (web) and APK (Android) sessions. Written 27 Nov 2026 by the Revyne session from the Dhanda study.
One page per screen: what it contains top to bottom, which Dhanda screenshot to look at, and what RevYne does
differently. Read together with `CLONE_SPEC.md` (sizes, colours, components: sections 2 and 3; navigation: 4.1;
do-not-copy list: section 1) and `FEATURE_PLAN.md` (status per feature).

Reference screenshots (owner's number and email blacked out):
`/Volumes/Samsung SSD/BRANDS/Revyen-tools/dhanda-spec/<name>_img_NN.png`. Open them; don't rely on this text alone.

Global rules on every screen
- **Look and feel to copy from Dhanda:** dense, card-based, one idea per card; big friendly numbers; a filter
  popover on every chart (funnel icon + "This Week"); empty states with an icon, a bold line and one hint; a
  floating action pill above the tab bar on main tabs; fill counters ("2/16 filled") on settings groups.
- **Keep RevYne's own:** brand colours and 5 themes, Plus Jakarta Sans, white tab bar with tint (owner's choice),
  white desktop sidebar. Size scale from CLONE_SPEC 2.2 to 2.4 (margins 16 dp, header 72 dp, list rows 62 dp,
  titles about 18 to 20 sp, body 14 sp, labels 11 to 12 sp, tab labels 10 sp).
- **Never copy:** auto-approve, auto-reply, countdown to auto-post, five-star request images, fake Google-result
  posters, sales-only Help, pressure banners and "special offer" tickers.
- **Header (all tabs):** menu, RevYne mark, bell, profile photo. **Tabs:** Home, Reviews, Get Reviews (raised),
  Posts, Photos. **Drawer:** see CLONE_SPEC 4.1.
- Desktop (900 px and up): same content, laid out per CLONE_SPEC section 8 (sidebar, two columns, right rail).
- **Web is desktop only (owner, 28 Nov 2026):** phones opening the web app get a "use the Android app" page. Phone
  layouts in this brief are for the Android app; on web they only matter for narrow desktop windows.

---

## Visual polish from Blinkit and Zepto (owner, 28 Nov 2026)

Source: `/Volumes/Samsung SSD/BRANDS/Revyen-tools/ui-study/BLINKIT_ZEPTO_NOTES.md` (APK's browse-only study; sizes in dp).
Apply on every screen, web and Android, on top of the rules above. Sizes stay on the type scale (CLONE_SPEC 2.2 to 2.4).

1. **One strong action per card.** Each card has exactly one primary button in the brand colour (Reply, Review & post,
   Ask on WhatsApp, Add photo, Do it); everything else is a text link or icon. Primary in-card button: outlined,
   bold label, ~40 dp tall, a slightly heavier bottom edge so it reads as pressable (Zepto's ADD). Full-width screen
   actions stay the 48 dp gradient button.
2. **The number is the loudest thing.** On KPI, rating, score and report cards, the figure is the biggest, boldest
   text; the change ("+11%") sits next to it in green (up) or red (down); the label is small and grey.
3. **Image first where there is one.** Post cards, photo tiles and the weekly idea lead with the picture (or the
   poster preview), then the text. Category chips on Photos may use a small thumbnail of the latest photo.
4. **Small trust lines** under key facts, short and true: "From your Google profile", "Updated today", "Google checks
   photos: 24 to 48 hours". Never invented claims.
5. **Pinned main action.** On long lists (Reviews, Posts, Photos) the main action stays reachable: the floating pill on
   phones, the header button on desktop. Sheets and detail pages keep their confirm button in a sticky bottom bar.
6. **Progress strip** (Zepto's "unlock free delivery"): a thin strip above the tab bar on Home showing this week's
   to-do progress ("3 of 5 done this week"), tapping opens the to-do. Calm wording, no pressure, dismissible.
7. **Generous radius and white space:** cards 12 to 16 dp radius, 16 dp side margins, 12 to 16 dp gutters, light tint
   behind images, very little chrome.
8. **Tab bar:** keep the tint pill behind the selected tab (matches Zepto); selected icon filled, label bold.

Do not copy: ads inside lists, urgency or pressure copy, fake-looking discounts, anything that hides real numbers.

## Tab 1: Home  (Dhanda refs: 01_home, 24_dd_tracker_week, 26_growth_action_sheet, 07_complete_profile)
Top to bottom:
1. Greeting + business card (name, category, city, "On Google" badge).
2. KPI cards, horizontal scroller: Google rating, reviews waiting for a reply, profile views (28 days, change %),
   calls and directions. Big number, small label, green/red change arrow.
3. **Weekly to-do** card (Dhanda's Growth Action, made calm): 4 rows with icon, progress bar and one button each:
   reply to reviews, ask for reviews, add a photo, approve this week's post. Owner can change targets. No sales copy.
4. **This week's post idea** card: topic, festival badge if any, draft text, "Add a photo of ...", buttons Review & post,
   Another idea, Not now. Line: "Nothing is posted until you confirm."
5. **Next post** card: poster thumbnail, caption, "Scheduled for <date>" (not a countdown), Edit.
6. Google performance: line chart with a 7 / 28 / 90-day filter popover.
7. Private messages (unread count) and Recent activity.
8. Profile completion bar (Dhanda's "Complete your profile": segments, "2 of 6 steps, Next: ...") linking to the
   missing item.
Floating pill: "Weekly to-do" opens the to-do sheet (Dhanda 26: page dims, cards stack above the pill).

## Tab 2: Reviews  (refs: 03_review_replies, 27_review_filter, 27b_google_ratings_card, 03b_review_settings, 29_reply_settings_1_2, 29b_select_language)
1. Two-page card carousel: reviews per week (bar or line) and a Google rating card (stars, "Based on N ratings").
2. Star filter popover (All, 5 to 1 star) + segmented tabs: All, Needs reply, Replied, Private.
3. Review cards: avatar, name, stars, age, text with Read more; owner reply below with edit and delete.
4. Tapping a review: AI draft (editable), template chips, Post reply -> confirm dialog.
5. Header button "Reply settings": 3-5 stars / 1-2 stars tabs, length slider (Ultra short, Short, Medium, Long),
   language chips + "More languages" sheet, sample reply that matches the business and the rating (Dhanda shows the
   same cheerful retail text for bad reviews; we must not).
Floating pill: "Ask for reviews" -> Get Reviews.

## Tab 3: Get Reviews (raised centre)  (refs: 17_review_qr_myqrs, 17b_review_qr_suggestions, 28_request_review_form, 28b_country_picker, 28c_review_request_log)
1. QR card with Download poster (A5/A4) and Share link.
2. Link visits (this week, went to Google, total).
3. Ask one customer on WhatsApp: phone with country picker (bottom sheet with search; India, US, UK, UAE,
   Australia pinned), optional name, message preview, "Open in WhatsApp" (owner sends it themselves).
   No birthday field unless the owner decides otherwise.
4. Request log: list with Ask again and delete; empty state "Start collecting reviews: send your first request".
5. Review page settings (products, tone, languages) and the review-page preview.
Never: stars in the request message.

## Tab 4: Posts  (refs: 04_ai_post, 04a_ai_posted, 04b_ai_not_posted, 04f_post_detail, 31_ai_post_posted_lifetime, 05_google_post)
1. Top: "This week's idea" banner (same as Home card, compact).
2. Segmented chips row 1: Ideas, Scheduled, Posted, Not posted. Row 2 for Ideas: Pending, Approved, Rejected.
   Posted has a date filter (This week, This month, Last 3 months, All time) and a count pill.
3. Post cards: poster thumbnail left, caption (3 lines) right, status line ("Scheduled for 3 Dec" in amber,
   "Posted 27 Nov" in green, "Failed" in red with retry).
4. Post detail: caption editable, image with expand, "Make an image" (poster studio), schedule picker, then
   Post / Schedule -> confirm dialog. Reject = "Not this one".
5. Floating pill: "Create post".
Never: auto-post countdown, viral meme videos.

## Tab 5: Photos  (refs: 06_google_media, 06b_google_media_gm_know, 06b_google_media_gm_upload, 06b_google_media_gm_what, 06b_google_media_what_all)
1. Explainer strip: "These photos go to your Google profile. Google checks them; it can take 24 to 48 hours."
2. Category chips: Cover, Logo, Exterior, Interior, Products, At work, Team, Food and drink, Common areas, Rooms,
   each with "x of 3" (Google's minimums).
3. Photo grid per category with full-size view and delete.
4. Floating pill "Add photo" -> sheet: What to upload?, Gallery, Camera. "What to upload?" shows the guide with
   good examples AND an "Avoid" list (stock photos, screenshots, collages, heavy filters, added text, people
   without consent). Upload checks: JPG or PNG, 10 KB to 5 MB, at least 250 x 250 px.

## Drawer pages
- **Manage Google Profile** (refs: 10_mgp_01-04): cover card with logo, name, Open in Google, category and city,
  description with "Rewrite with AI"; then rows of 62 dp (phone, primary and extra categories, opening date) with
  edit; Regular hours card with "Open now" pill and Edit; Contact and address. Every save -> confirm dialog.
- **Reports** (refs: 14_report_growth, 14b, 14c): month summary KPI scroller, Growth / Performance tabs, bar and
  line charts with filters, Download PDF in the header.
- **Keywords** (ref: 16_keyword_planner for layout only): list of searches people used to find you, ticks for "in
  your description" and "in your recent posts", "Write a post about this". No invented search volumes, no credits.
- **My plan** (refs: 21_my_plan, 21b_billing_details, 12_plan_compare): current plan card, plan comparison table,
  billing details, payments list, Cancel plan. No ticker, no refund deductions.
- **Preferences** (refs: 22_preference, 22b_business_details, 23_dd_target_age): accordion groups with fill
  counters; field cards with the pencil -> edit -> X / check pattern; posting time slot picker. Skip Dhanda's
  ethnicity targeting and religious toggles until the owner decides.
- **Reply templates, Activity log, Account** (refs: 15_settings, 19_change_profile): settings list grouped as
  Dhanda's (Account, Privacy, Legal), plus RevYne's in-app Delete account and an in-app Help (support ticket and
  WhatsApp), never "Talk to Sales" (ref 33 shows what not to do).
- **Notifications** (ref: 25_notifications): list with icons by type; empty state "No notifications yet".

## Behaviour to copy
- Bottom sheets with search for long lists (country, language).
- Popover filters anchored to their label; Back or tap outside closes them.
- Single-choice fields locked until the pencil is tapped, then cancel (X) and save (check) in the card.
- Pull to refresh on every tab; skeletons while loading.
- Motion is RevYne's own (owner's decision); keep it short and calm.
