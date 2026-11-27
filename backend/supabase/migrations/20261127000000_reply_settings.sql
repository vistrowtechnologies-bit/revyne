-- Per-rating AI reply settings (build order step 3, owner approved 27 Nov 2026).
-- Two groups: "high" = 3 to 5 stars (and reviews without a rating), "low" = 1 to 2 stars.
-- Each group may set a reply length and a reply language for the AI draft. The owner
-- still edits and approves every reply before it is posted; this only shapes the draft.
--
-- Shape: {"high": {"length": "...", "language": "..."}, "low": {...}}
--   length:   auto | ultra_short | short | medium | long   (auto = previous behaviour)
--   language: same | en | hi | hinglish                    (same = the review's own language)
-- Missing groups or keys mean auto / same, so existing businesses are unchanged.

-- CASE guards keep jsonb_object_keys away from non-objects (AND / OR order is not guaranteed).
create function public.valid_reply_settings(s jsonb) returns boolean
  language sql immutable set search_path = ''
as $$
  select case
    when s is null or jsonb_typeof(s) <> 'object' then false
    when exists (select 1 from jsonb_object_keys(s) k where k not in ('high', 'low')) then false
    else not exists (
      select 1
      from jsonb_each(s) g
      where case
        when jsonb_typeof(g.value) <> 'object' then true
        when exists (select 1 from jsonb_object_keys(g.value) k where k not in ('length', 'language')) then true
        when g.value ? 'length' and coalesce(g.value ->> 'length', '') not in ('auto', 'ultra_short', 'short', 'medium', 'long') then true
        when g.value ? 'language' and coalesce(g.value ->> 'language', '') not in ('same', 'en', 'hi', 'hinglish') then true
        else false
      end
    )
  end
$$;

alter table public.businesses
  add column reply_settings jsonb not null default '{}'::jsonb
  constraint businesses_reply_settings_valid check (public.valid_reply_settings(reply_settings));

-- Owners may edit it like the other RevYne-only preferences (select is already granted
-- on the whole table; RLS "owner updates own" limits rows). Edge functions use service_role.
grant update (reply_settings) on public.businesses to authenticated;

-- The validator runs inside the check constraint when owners or edge functions save the row;
-- nobody else needs to call it through the API.
revoke execute on function public.valid_reply_settings(jsonb) from public, anon;
grant execute on function public.valid_reply_settings(jsonb) to authenticated, service_role;
