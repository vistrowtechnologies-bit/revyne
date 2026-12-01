-- Festival posts (FEATURE_PLAN A4): which religions' festivals the owner wants greeting drafts for.
-- Not applied until the owner says so.
--
-- festival_religions: any of hindu | muslim | christian | sikh | jain | buddhist, at most 6.
--   '{}' (the default) means the owner has not picked any: gbp-suggestions then suggests no religious festival,
--   only national days. Used only to choose the weekly greeting draft; the owner edits and confirms every post.

create function public.valid_festival_religions(r text[]) returns boolean
  language sql immutable set search_path = ''
as $$
  select case
    when r is null then false
    when cardinality(r) > 6 then false
    else not exists (
      select 1
      from unnest(r) x
      where case
        when x is null then true
        when x not in ('hindu', 'muslim', 'christian', 'sikh', 'jain', 'buddhist') then true
        else false
      end
    )
  end
$$;

alter table public.businesses
  add column festival_religions text[] not null default '{}'
    constraint businesses_festival_religions_valid check (public.valid_festival_religions(festival_religions));

-- Same rule as the other owner preferences: select is already granted on the table, RLS "owner updates
-- own" limits rows to the owner. Edge functions use service_role.
grant update (festival_religions) on public.businesses to authenticated;

revoke execute on function public.valid_festival_religions(text[]) from public, anon;
grant execute on function public.valid_festival_religions(text[]) to authenticated, service_role;
