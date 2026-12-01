-- Log of review requests the owner sends on WhatsApp (build order step 4; owner approved
-- "Yes, build a log", 27 Nov 2026). RevYne only records that the owner opened WhatsApp with a
-- request; the owner presses send in their own WhatsApp, so a row does not prove a message
-- was delivered. Personal data, so: only the owner can see their rows, rows are deleted
-- after 90 days, the owner can delete any row, and deleting the account removes them all
-- (cascade from businesses).

create table public.review_requests (
  id            uuid primary key default gen_random_uuid(),
  business_id   uuid not null references public.businesses(id) on delete cascade,
  customer_name text check (customer_name is null or char_length(customer_name) between 1 and 80),
  phone         text not null check (phone ~ '^[0-9]{8,15}$'), -- full international number, digits only
  country       text not null default 'IN' check (country ~ '^[A-Z]{2}$'),
  created_at    timestamptz not null default now()
);

create index review_requests_business on public.review_requests (business_id, created_at desc);

alter table public.review_requests enable row level security;

create policy "review_requests: owner reads own" on public.review_requests
  for select to authenticated
  using (exists (select 1 from public.businesses b where b.id = review_requests.business_id and b.owner_id = (select auth.uid())));

create policy "review_requests: owner adds own" on public.review_requests
  for insert to authenticated
  with check (exists (select 1 from public.businesses b where b.id = review_requests.business_id and b.owner_id = (select auth.uid())));

create policy "review_requests: owner deletes own" on public.review_requests
  for delete to authenticated
  using (exists (select 1 from public.businesses b where b.id = review_requests.business_id and b.owner_id = (select auth.uid())));

-- No update: a log entry is either kept or deleted.
grant select, delete on public.review_requests to authenticated;
grant insert (business_id, customer_name, phone, country) on public.review_requests to authenticated;
grant select, insert, update, delete on public.review_requests to service_role;

-- Keep 90 days only (runs daily; same pattern as the 30-day notifications clean-up).
select cron.schedule(
  'review-requests-90-day-cleanup',
  '50 21 * * *',
  $$ delete from public.review_requests where created_at < now() - interval '90 days' $$
);
