-- More reply languages for per-rating AI replies (owner: R4 "More languages", 28 Nov 2026).
-- Adds ten Indian languages to the allowed values of businesses.reply_settings -> language:
--   mr Marathi, gu Gujarati, ta Tamil, te Telugu, kn Kannada, ml Malayalam, bn Bengali, pa Punjabi, or Odia, ur Urdu
-- Everything else is as in 20261127000000_reply_settings.sql (same shape, same CASE guards). Existing rows stay valid:
-- every value that was allowed before still is. The check constraint on businesses already calls this function,
-- so replacing the function is enough. Not applied by the Browser session; needs the owner's OK to run.

create or replace function public.valid_reply_settings(s jsonb) returns boolean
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
        when g.value ? 'language' and coalesce(g.value ->> 'language', '') not in ('same', 'en', 'hi', 'hinglish', 'mr', 'gu', 'ta', 'te', 'kn', 'ml', 'bn', 'pa', 'or', 'ur') then true
        else false
      end
    )
  end
$$;
