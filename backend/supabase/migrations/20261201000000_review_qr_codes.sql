-- Several QR codes per business, each with its own scan count (FEATURE_PLAN A13). Owner approved the feature 1 Dec 2026.
-- NOT applied until the owner says so.
--
--   review_qr_codes   a named QR for one business ("Counter", "Table 4"). `code` is a short random id that goes in the
--                     link: https://<review page>/r/<slug>?q=<code>. The plain link without ?q= still works and is
--                     counted as "no QR".
--   review_sessions.qr_code_id   set by the review-page edge function when the visit came from a QR link.
--
-- "Scans" = visits (review_sessions), the same thing the Home and Reports "review page opened" numbers count.
-- Owners manage their own QR codes through RLS; only the service role (edge function) writes qr_code_id on sessions.
-- Deleting a QR keeps its past visits (qr_code_id becomes null and they count as "no QR").

create table public.review_qr_codes (
  id          uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  name        text not null check (char_length(btrim(name)) between 1 and 40),
  code        text not null unique check (code ~ '^[a-z0-9]{6,12}$'),
  created_at  timestamptz not null default now()
);

create index review_qr_codes_business_idx on public.review_qr_codes (business_id, created_at);

-- At most 20 QR codes per business.
create function public.review_qr_codes_limit() returns trigger
  language plpgsql set search_path = ''
as $$
begin
  if (select count(*) from public.review_qr_codes where business_id = new.business_id) >= 20 then
    raise exception 'A business can have at most 20 QR codes.' using errcode = '23514';
  end if;
  return new;
end
$$;

create trigger review_qr_codes_limit_trg
  before insert on public.review_qr_codes
  for each row execute function public.review_qr_codes_limit();

alter table public.review_qr_codes enable row level security;

create policy "review_qr_codes: owner reads own"
  on public.review_qr_codes for select to authenticated
  using (exists (select 1 from public.businesses b where b.id = review_qr_codes.business_id and b.owner_id = (select auth.uid())));

create policy "review_qr_codes: owner adds own"
  on public.review_qr_codes for insert to authenticated
  with check (exists (select 1 from public.businesses b where b.id = review_qr_codes.business_id and b.owner_id = (select auth.uid())));

create policy "review_qr_codes: owner renames own"
  on public.review_qr_codes for update to authenticated
  using (exists (select 1 from public.businesses b where b.id = review_qr_codes.business_id and b.owner_id = (select auth.uid())))
  with check (exists (select 1 from public.businesses b where b.id = review_qr_codes.business_id and b.owner_id = (select auth.uid())));

create policy "review_qr_codes: owner deletes own"
  on public.review_qr_codes for delete to authenticated
  using (exists (select 1 from public.businesses b where b.id = review_qr_codes.business_id and b.owner_id = (select auth.uid())));

-- Clients add (name, code, business_id) and rename; nothing else is editable.
grant select, insert (business_id, name, code), delete on public.review_qr_codes to authenticated;
grant update (name) on public.review_qr_codes to authenticated;
grant select, insert, update, delete on public.review_qr_codes to service_role;

alter table public.review_sessions
  add column qr_code_id uuid references public.review_qr_codes (id) on delete set null;

create index review_sessions_qr_idx on public.review_sessions (qr_code_id) where qr_code_id is not null;

-- Scan counts for the signed-in owner's QR codes. security invoker: RLS on both tables limits rows to the owner.
-- Returns one row per QR (scans = visits, opened_google = visits that went on to Google).
create function public.review_qr_stats(p_business uuid)
  returns table (qr_code_id uuid, scans bigint, opened_google bigint, last_scan timestamptz)
  language sql stable security invoker set search_path = ''
as $$
  select q.id, count(s.id), count(s.opened_google_at), max(s.created_at)
  from public.review_qr_codes q
  left join public.review_sessions s on s.qr_code_id = q.id
  where q.business_id = p_business
  group by q.id
$$;

revoke execute on function public.review_qr_stats(uuid) from public, anon;
grant execute on function public.review_qr_stats(uuid) to authenticated, service_role;
revoke execute on function public.review_qr_codes_limit() from public, anon, authenticated;
