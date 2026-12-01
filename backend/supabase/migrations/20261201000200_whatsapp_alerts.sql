-- WhatsApp alerts to the business owner (roadmap row A28). NOT applied until the owner says so.
-- Off by default: nothing is sent unless the owner opts in AND the WhatsApp secrets are set on the edge functions.
--
-- businesses.whatsapp_alert_phone      owner's own WhatsApp number, E.164 (+919876543210). NULL = none.
-- businesses.whatsapp_alerts_enabled   the opt-in switch, default false.
-- businesses.whatsapp_alerts_consent_at when the owner switched it on; set by a trigger, clients cannot write it.
-- whatsapp_alert_log                   audit + rate limiting. Holds no phone numbers and no message text.

create function public.valid_whatsapp_phone(p text) returns boolean
  language sql immutable set search_path = ''
as $$
  select case
    when p is null then true
    else p ~ '^\+[1-9][0-9]{7,14}$'
  end
$$;

alter table public.businesses
  add column whatsapp_alert_phone text
    constraint businesses_whatsapp_alert_phone_valid check (public.valid_whatsapp_phone(whatsapp_alert_phone)),
  add column whatsapp_alerts_enabled boolean not null default false,
  add column whatsapp_alerts_consent_at timestamptz,
  -- Switching alerts on needs a number.
  add constraint businesses_whatsapp_alerts_need_phone check (not whatsapp_alerts_enabled or whatsapp_alert_phone is not null);

-- Consent time is recorded by the database, so an app cannot back-date or skip it.
create function public.whatsapp_consent_stamp() returns trigger
  language plpgsql set search_path = ''
as $$
begin
  if new.whatsapp_alerts_enabled and (tg_op = 'INSERT' or not old.whatsapp_alerts_enabled) then
    new.whatsapp_alerts_consent_at := now();
  elsif tg_op = 'UPDATE' and new.whatsapp_alerts_consent_at is distinct from old.whatsapp_alerts_consent_at
        and coalesce(auth.role(), '') <> 'service_role' then
    new.whatsapp_alerts_consent_at := old.whatsapp_alerts_consent_at;
  end if;
  return new;
end
$$;

create trigger businesses_whatsapp_consent_stamp
  before insert or update on public.businesses
  for each row execute function public.whatsapp_consent_stamp();

-- Select is already granted on the table and RLS "owner updates own" limits rows to the owner.
-- Consent_at is deliberately not in this list.
grant update (whatsapp_alert_phone, whatsapp_alerts_enabled) on public.businesses to authenticated;

revoke execute on function public.valid_whatsapp_phone(text) from public, anon;
grant execute on function public.valid_whatsapp_phone(text) to authenticated, service_role;
revoke execute on function public.whatsapp_consent_stamp() from public, anon, authenticated;

create table public.whatsapp_alert_log (
  id          uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  kind        text not null check (kind in ('new_review', 'private_feedback', 'failed_post', 'google_reconnect_needed')),
  status      text not null check (status in ('sent', 'failed', 'skipped')),
  error       text check (error is null or char_length(error) <= 300),
  created_at  timestamptz not null default now()
);

create index whatsapp_alert_log_business_time on public.whatsapp_alert_log (business_id, created_at desc);

alter table public.whatsapp_alert_log enable row level security;

create policy "whatsapp log: owner reads own" on public.whatsapp_alert_log
  for select to authenticated
  using (exists (
    select 1 from public.businesses b
    where b.id = whatsapp_alert_log.business_id and b.owner_id = (select auth.uid())
  ));

-- Clients may read their own rows; only edge functions (service role) write.
grant select on public.whatsapp_alert_log to authenticated;
grant select, insert, update, delete on public.whatsapp_alert_log to service_role;
