-- Weekly to-do targets and preferred posting time, stored on the account so phone and web share them
-- (owner approved 28 Nov 2026: "Yes, sync them"). Not applied until the owner says so.
--
-- weekly_targets: {"reply": n, "ask": n, "photo": n, "post": n}, each a whole number 1 to 50.
--   '{}' means "never set": apps then use their defaults (reply 3, ask 5, photo 1, post 1).
--   Missing keys also mean the default for that row.
-- posting_time: none | morning | afternoon | evening  (about 10:00, 13:00, 18:00). NULL = never set.
--   Only used to prefill the time when the owner schedules a post; nothing is posted automatically.

create function public.valid_weekly_targets(t jsonb) returns boolean
  language sql immutable set search_path = ''
as $$
  select case
    when t is null or jsonb_typeof(t) <> 'object' then false
    when exists (select 1 from jsonb_object_keys(t) k where k not in ('reply', 'ask', 'photo', 'post')) then false
    else not exists (
      select 1
      from jsonb_each(t) e
      where case
        when jsonb_typeof(e.value) <> 'number' then true
        when (e.value #>> '{}')::numeric <> trunc((e.value #>> '{}')::numeric) then true
        when (e.value #>> '{}')::numeric not between 1 and 50 then true
        else false
      end
    )
  end
$$;

alter table public.businesses
  add column weekly_targets jsonb not null default '{}'::jsonb
    constraint businesses_weekly_targets_valid check (public.valid_weekly_targets(weekly_targets)),
  add column posting_time text
    constraint businesses_posting_time_valid check (posting_time in ('none', 'morning', 'afternoon', 'evening'));

-- Same rule as the other owner preferences: select is already granted on the table, RLS "owner updates
-- own" limits rows to the owner. Edge functions use service_role.
grant update (weekly_targets, posting_time) on public.businesses to authenticated;

revoke execute on function public.valid_weekly_targets(jsonb) from public, anon;
grant execute on function public.valid_weekly_targets(jsonb) to authenticated, service_role;
