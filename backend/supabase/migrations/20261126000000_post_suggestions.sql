-- One suggested Google post per business per week (topic + draft + photo hint).
-- Generated lazily by the gbp-suggestions edge function the first time the
-- owner opens the app that week. Nothing here is ever sent to Google: the owner
-- reviews it and posts through the normal post flow.
create table public.post_suggestions (
  id            uuid primary key default gen_random_uuid(),
  business_id   uuid not null references public.businesses(id) on delete cascade,
  week_start    date not null,          -- the Monday of the week (Asia/Kolkata)
  topic         text,
  kind          text check (kind in ('festival', 'evergreen')),
  festival      text,                   -- festival name when kind = 'festival'
  summary       text,                   -- the draft post text
  image_hint    text,                   -- what photo to attach
  status        text not null default 'new' check (status in ('new', 'dismissed', 'used')),
  refresh_count int not null default 0,
  created_at    timestamptz not null default now(),
  unique (business_id, week_start)
);

alter table public.post_suggestions enable row level security;

-- Owners read their own rows; every write goes through the edge function.
create policy "post_suggestions: owner reads own" on public.post_suggestions
  for select to authenticated
  using (exists (select 1 from public.businesses b where b.id = post_suggestions.business_id and b.owner_id = (select auth.uid())));

grant select on public.post_suggestions to authenticated;
grant select, insert, update, delete on public.post_suggestions to service_role;

-- The activity log also records AI suggestion generations (daily cap).
alter table public.owner_actions drop constraint owner_actions_kind_check;
alter table public.owner_actions add constraint owner_actions_kind_check
  check (kind in ('reply_draft', 'reply_posted', 'reply_deleted', 'profile_edit', 'description_draft',
                  'post_draft', 'post_created', 'post_deleted', 'photo_added', 'photo_deleted',
                  'post_scheduled', 'post_schedule_cancelled', 'suggestion_generated'));
