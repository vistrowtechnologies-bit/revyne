# Build log (build session), 26 Nov 2026

Worktree: `/Volumes/Samsung SSD/BRANDS/Revyen-worktrees/roadmap-fixes`, branch `claude/roadmap-fixes`.
Nothing here is committed, pushed or deployed. Research (Dhanda phone study) lives in the main chat; see
`COMPETITOR_STUDY.md` and `ROADMAP.md`. This session only builds. Rule from the owner: everything on the
Samsung SSD, nothing new on the Mac's internal drive.

"Verified" below means a test, type check or build was actually run. "Written" means code exists but was not
run or seen.

## 1. Fixes already in the tree
- `apps/web-preview/src/lib/supabase.ts`, `apps/mobile/lib/core/config/env.dart`: review link default is the
  live website (`https://revyne-pied.vercel.app`) because `revyneai.com` does not resolve yet. Switch back
  when DNS is live. Written.
- `backend/supabase/functions/account-delete/index.ts`: removes the user's `avatars` and `gbp-media` files
  before deleting the user. Written, not run.

## 2. Weekly post suggestions (approve-first)
Files: migration `20261126000000_post_suggestions.sql`, `_shared/post_suggestions.ts` (+ test),
`functions/gbp-suggestions/index.ts`; web: `WeeklyIdea` card in `screens/Home.tsx`, suggestion functions in
`lib/api.ts`, `useSuggestion` in `store.tsx`, prefill in `screens/CreatePost.tsx`.
- Verified: 14 suggestion tests + 7 post_edit tests pass (Deno, `--no-check`); `npx tsc --noEmit` clean.
- Written only: the edge function itself, the migration, the UI in a browser.
- Review (read-only agent) found 8 bugs; fixed 1, 2, 4, 5, 7 (festival repeat on "Another idea"; AI attempts
  now all count toward the daily cap of 6; photo-hint copy; one festival per weekly row, Thu-Sun festivals greet
  in their own week, Mon-Wed in the week before; honest error copy and consistent "This week's idea").
- NOT fixed: (3) second AI call when two devices open at once; (6) AI-text filter gaps (landlines, bare
  domains, flag emoji, Devanagari hashtag stripping); (8) no Android version (parity).
- Not verified: lunar festival dates (Holi 2026-03-04 and 2027-03-22, Raksha Bandhan 2026-08-28, Ganesh
  Chaturthi 2026-09-14, Dussehra 2026-10-20, Diwali 2026-11-08 and 2027-10-29). They were written from memory
  and need an official panchang check.

## 3. Photo guide + upload checks (web)
Files: `lib/photoRules.ts`, `components/PhotoGuide.tsx`, `styles.photoguide.css`; one marked block in
`PhotoAdder` inside `screens/Google.tsx`.
- Rules come only from `COMPETITOR_STUDY.md` (Google's photo and video rules). Hard errors: not JPG or PNG,
  over 5 MB, under 10 KB, a side under 250 px, undecodable. Advisory: under 720x720.
- Verified: tsc clean; 12 node assertions on the pure rules. Written: UI.
- Gaps: "What to upload?" button only appears after a photo is picked; the check runs on the original file but
  `shrinkImage` re-encodes it afterwards; video limits not applied; picker has 7 categories vs 8 in the guide
  (`PHOTO_CATEGORIES` in `api.ts`).

## 4. Keyword advice (web + backend)
Files: `_shared/keyword_gaps.ts` (+ test), `functions/gbp-keywords/index.ts`, `lib/api_keywords.ts`,
`components/KeywordAdvice.tsx`, `styles.keywords.css`; one commented edit in `screens/Stats.tsx`.
- Real data: Performance API monthly keywords, 3 whole months before the current one, first page of up to 50,
  each an exact count or only "fewer than N"; top 10 kept; no rank, no competitor data. So no volumes are
  invented.
- Verified: 10 node tests; `deno check --no-npm --no-remote` on the function; tsc; scratch vite build.
  Written: live behaviour, UI, the `topic=` hand-off.
- Unknown: whether Google's count covers the 3 months or one; no Hinglish transliteration matching.

## 5. Poster studio (web)
Files: `lib/posters/{text,qr,templates,render}.ts`, `components/PosterStudio.tsx`, `styles.posters.css`;
"Make an image" button and `?topic=<text>` in `screens/CreatePost.tsx` (topic prefills the brief only).
- Rules: no placeholder labels, phone off by default, no offers or prices, never posts, owner still confirms.
- Verified: tsc; scratch vite build; 24 PNGs rendered headlessly (33 KB to 591 KB), 8 inspected.
  Written only: browser canvas path, QR scan, over-5 MB JPEG fallback, upload and post.
- NOT verified: that posters are allowed as Google POST images. `COMPETITOR_STUDY.md` does not cover post
  images, so the UI makes no claim; Google's post-specific image rules still need reading.

## 6. Graphify (installed 26 Nov 2026)
- Source: `https://github.com/Graphify-Labs/graphify`, cloned shallow to
  `/Volumes/Samsung SSD/BRANDS/Revyen-tools/repos/graphify` and installed from that clone (version 0.9.120,
  PyPI name `graphifyy`). Needs Python 3.11.5 or newer, so uv fetched its own Python.
- Everything is on the SSD under `/Volumes/Samsung SSD/BRANDS/Revyen-tools/uv` (python, tools, bin, cache; 257 MB).
  Binary: `/Volumes/Samsung SSD/BRANDS/Revyen-tools/uv/bin/graphify`. Not on PATH; use the full path or
  `export PATH="/Volumes/Samsung SSD/BRANDS/Revyen-tools/uv/bin:$PATH" UV_CACHE_DIR=".../uv/cache"`.
- Graph: `graphify update .` (code only, no model, local) produced 3,451 nodes, 6,572 links, 178 communities
  from 287 files, in `graphify-out/` (git-excluded via `.git/info/exclude`; do not commit it). Includes the
  legacy root app and the Flutter app.
- SQL support added later the same day: reinstalled with `uv tool install --python 3.12 --force ".[sql]"`
  from the clone (adds `tree-sitter-sql`, tool folder now 292 MB). Rebuilt graph: 3,593 nodes, 6,766 links,
  208 communities. All 40 `.sql` files have nodes (121 SQL nodes, e.g. `public.post_suggestions`); 8 of them
  are grants/policies only and have no table or function symbols. Still not in the graph: 72 unclassified
  files (.xml, .css and others). Community names are placeholders or hub names; `graphify label` would
  name them with a model and was not run.
- Commands: `graphify query "<question>"`, `graphify path "A" "B"`, `graphify explain "X"`,
  `graphify update .` after code changes. Tested: `query "weekly post suggestion"` finds the right nodes.
- Project-scoped skill: `.claude/skills/graphify/SKILL.md`, `.claude/CLAUDE.md`, `.claude/settings.json`
  (`.claude/` is gitignored). The settings add advisory PreToolUse hooks on Bash/Grep/Read/Glob and a
  SessionStart compact hook. I changed their command to the absolute binary path because a bare `graphify`
  is not on PATH. Undo with `graphify uninstall` (plus delete `graphify-out/`).
- Graphify also appended a "graphify" rules section to the tracked root `CLAUDE.md` (query the graph before
  any search; tells reviewers not to flag graph churn). I removed that block so the owner rules file is as the
  owner wrote it. Ask the owner before adding any graphify rules to `CLAUDE.md`.
- Semantic extraction of docs/PDFs/images needs a model or API key; not run. Cloud product: not used.

## 7. Owner deploy commands (none run)
```
cd backend
npx supabase db push                                   # post_suggestions migration
npx supabase functions deploy gbp-suggestions
npx supabase functions deploy gbp-keywords
npx supabase functions deploy account-delete
cd ../apps/web-preview && npm run build                # then the usual Vercel deploy
```

## 8. Open items
- Look at the web UI in a browser (never done for 2 to 5). Test on a real device.
- Android parity for suggestions, photo guide, keyword advice, posters.
- Read Google's post-specific image rules before shipping posters.
- Check the lunar festival dates against a panchang.
- Fix findings 3 and 6 from the review.
- Switch the review-link default back to `revyneai.com` once DNS is live.
- Scratch/test files: `Revyen-tools/scratch-fix`, `Revyen-tools/shots` (Dhanda screenshots; some show the
  owner's phone number and were cropped or deleted), `Revyen-tools/dump.sh`, `shot.sh`, `tapc.sh`.

## 9. Demo mode (26 Nov 2026) - how to see the new screens without a backend
- Files (outside the repo): `/Volumes/Samsung SSD/BRANDS/Revyen-tools/demo` (vite.demo.config.ts, mock/supabase.ts,
  README.md, server.log). It swaps `src/lib/supabase.ts` for an in-memory mock with fake data ("Demo Bakery",
  Pune) and a "DEMO MODE" banner. No network calls, nothing saved, state resets on reload.
- Start: `cd "/Volumes/Samsung SSD/BRANDS/Revyen-worktrees/roadmap-fixes/apps/web-preview" && NPM_CONFIG_CACHE="/Volumes/Samsung SSD/BRANDS/Revyen-tools/npm-cache" npx vite --config "/Volumes/Samsung SSD/BRANDS/Revyen-tools/demo/vite.demo.config.ts"`, then http://localhost:5180/.
- Seen in a browser (desktop and phone width, console clean): Home "This week's idea" card (festival badge, draft,
  "Photo idea:" line, Another idea gave a different topic, Not now / Review & post); Create Post prefilled from
  the idea and from `?topic=wedding%20cake` (brief only, post text empty); Poster studio (4 templates, live
  preview, headline wraps, QR plate, logo/photo optional, QR on, phone number off by default, "Use this image"
  attaches it as the post photo without posting); Stats "Keywords to use" (sample counts, honest footnote);
  photo check (a generated 200x200 PNG was refused with the reason) and the "What to upload?" guide with the
  eight categories, the Avoid list and the "Google decides, 24 to 48 hours" note.
- Bug found by looking and fixed: `KeywordAdvice.tsx` used icon `edit_square`, which is not in the app's icon font,
  so the button showed the text "_SQUARE". Changed to `edit`. A scan of all 64 icon names used in the app found
  no others missing. The repo's `npm run check-icons` needs the network and was not run.
- Not seen: the real backend, real Google data, the over-5 MB and 720 px advisory paths, Hindi text in a poster,
  logo/photo upload in the poster studio, the "limit" message after three "Another idea" presses, the festival
  vs evergreen swap with a real date.
