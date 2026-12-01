# RevYne desktop browser app: plan

Owner: the "Revyne" session (desktop browser only). Split confirmed by the APK
session on 26 Nov 2026; it works in `Revyen-worktrees/mobile` on `claude/mobile`. The "APK" session owns the
Android app (`apps/mobile`), the phone and the Dhanda phone study.
Written 26 Nov 2026 from a look at the live app at 1440 x 900
(https://revyne-app.vercel.app, signed in, read-only).

## Scope and file ownership

| Area | Owner |
|---|---|
| `apps/web-preview` (owner web app, desktop and narrow layouts) | Revyne (this session) |
| `apps/website`, `apps/review-web` | Revyne |
| `apps/mobile`, phone, adb, Dhanda study | APK |
| `backend/supabase` | Shared: announce file names to the other session before editing; new migrations only |

Feature parity rule from `CLAUDE.md` stays: a user-facing feature lands in both
apps. Each side sends the other the API contract (function, actions, response
shape) when it adds one.

## Where the desktop app stands today (seen, not assumed)

- A desktop layout already exists above 900 px: left sidebar (Home, Reviews,
  Get Reviews, Google, Account, account chip at the bottom), KPI row of four
  cards, two-column Home (week hero, needs reply, activity on the left; Google
  Score, customer actions, reports on the right). No horizontal overflow on any
  page checked.
- Most other pages are a single narrow column inside a 1168 px content area:
  Reviews 760 px, Account / Activity / Notifications / Templates 680 px, Get
  Reviews / Google / Stats / Report 1080 px. On a 1440 px screen the review list
  uses about half the width and the right side stays empty.
- Profile views and calls showed "-" on first paint of Home (loading state; not
  investigated further).
- New uncommitted work in this worktree (weekly idea card, photo guide, keyword
  advice, poster studio) is built and type-checked but has never been opened in
  a browser: there is no `apps/web-preview/.env.local` here, so it cannot run
  against Supabase until the owner copies one in (template `.env.example`).

## Plan

### D0. Make it runnable (needs the owner)
- Owner copies `apps/web-preview/.env.local` into this worktree (the values are
  secrets; Claude does not read or paste them).
- Then run `npm run dev` (port 5175) and check every new screen at 1440, 1280,
  1024 and 390 px. Nothing posts to Google during checks without the owner's OK.

### D1. Desktop layouts that use the width
- **Reviews: list and detail side by side.** Left: filterable list (All, Needs
  reply, rating, date). Right: the selected review with the AI draft, templates
  and the reply box, so replying needs no page change. Keyboard: up/down to move,
  R to reply, Esc to close.
- **Get Reviews:** QR and poster preview on the left, WhatsApp request and
  review-page settings on the right.
- **Google profile:** profile fields on the left, Google Score and fix-it tasks
  pinned on the right; posts and photos as a grid (3 to 4 columns).
- **Account and settings pages:** two columns (settings groups on the left,
  the chosen group's form on the right) instead of a 680 px stack.
- **Notifications:** a slide-over panel from the bell on desktop, the full page
  on narrow screens.

### D2. Desktop-only helpers
- Weekly checklist on Home (reviews to answer, this week's post idea, photos to
  add), without a sales pitch. Based on Dhanda's Growth Action, which has one.
- Content calendar (month view) for scheduled and published posts, with drag to
  reschedule. Scheduling already exists in the backend.
- Bulk actions where safe: mark private messages read, delete reply templates.
  No bulk replying to Google reviews (each reply still needs its own confirm).

### D3. Polish and checks
- Motion: one shared easing and duration set for hover, press, panel open and
  close, and page change, with `prefers-reduced-motion` respected (the app
  already does this for skeletons).
- Accessibility pass: focus rings, keyboard order in the side panels, contrast.
- Performance: the build already splits charts, PDF and canvas code; keep heavy
  screens lazy.

## Contracts to send to the APK session (for Android parity)
- `gbp-suggestions` (weekly post idea): actions `current`, `another {id}`,
  `dismiss {id}`, `used {id}`; suggestion shape `{id, weekStart, topic, kind,
  festival, summary, imageHint, status}`.
- `gbp-keywords` (keyword advice): action `gaps`; returns `gaps` and `covered`
  (each `{keyword, count, below, inDescription, inPosts, partialDescription,
  partialPosts, missing, reason}`), plus `skippedBrand`, `descriptionEmpty`,
  `postsChecked`, `keywordMonths`, `keywordsSeen`.
- Photo rules (client-side only): `apps/web-preview/src/lib/photoRules.ts`
  (JPG/PNG, 10 KB to 5 MB, at least 250 x 250 px; warn under 720 x 720).

## Not done or not verified
- None of D0 to D3 is built yet.
- The new web features have not run in a browser or against the backend.
- Nothing is committed, pushed or deployed.
