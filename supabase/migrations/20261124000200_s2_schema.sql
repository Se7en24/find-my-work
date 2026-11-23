-- =====================================================================
-- FMW | Slice 2 backend | part 2: schema (category labels, activity_days, pay flag, verification records, pay config)
-- New objects only; applied non-destructively (npx supabase migration up).
-- =====================================================================

-- ---------- categories.label_en: the display name the app shows (ARB text is only the fallback); slug stays the immutable key ----------
alter table public.categories add column if not exists label_en text;
update public.categories set label_en = case slug
  when 'catering_waiter' then 'Catering and waiting' when 'kitchen_helper' then 'Kitchen helper' when 'workshop_assistant' then 'Workshop assistant'
  when 'automotive_helper' then 'Vehicle workshop helper' when 'shop_assistant' then 'Shop assistant' when 'delivery' then 'Delivery helper'
  when 'event_staff' then 'Event helper' when 'loading_unloading' then 'Loading and unloading' when 'farm_field' then 'Farm and field work'
  when 'cleaning' then 'Cleaning helper' when 'other' then 'Other' else admin_label end
 where label_en is null;
alter table public.categories alter column label_en set not null;
alter table public.categories add constraint categories_label_en_len check (char_length(label_en) between 2 and 40);

create function app_private.categories_defaults() returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.label_en is null then new.label_en := new.admin_label; end if;     -- old inserts (seed, Studio) that know no label_en keep working
  return new;
end $$;
create trigger categories_defaults before insert on public.categories for each row execute function app_private.categories_defaults();

-- a slug is the key that jobs and seeker skills point at: it can never change once used
create function app_private.categories_slug_immutable() returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.slug is distinct from old.slug and (exists (select 1 from public.jobs where category_slug = old.slug)
       or exists (select 1 from public.seeker_profiles where old.slug = any (skills))) then
    raise exception 'SLUG_IMMUTABLE' using errcode = 'PT409';
  end if;
  return new;
end $$;
create trigger categories_slug_immutable before update of slug on public.categories for each row execute function app_private.categories_slug_immutable();

-- ---------- metric M10: one row per user, IST day and role ----------
create table app_private.activity_days (
  user_id uuid not null references public.profiles(id) on delete cascade,
  day date not null, role app_mode not null,
  primary key (user_id, day, role));
alter table app_private.activity_days enable row level security;       -- no policy: clients cannot read it; S7 purge note: the cascade removes it with the profile
comment on table app_private.activity_days is 'M10 activity. No content, no location. Deleted with the profile (purge_user must keep deleting by user_id).';

-- ---------- pay flag (soft guard rails never block) ----------
alter table app_private.job_screening add column if not exists pay_flag text check (pay_flag in ('low','high'));

-- ---------- private record of the founder's verification decisions (the note lives here, the audit row says only that one exists) ----------
create table app_private.employer_verification_records (
  id bigint generated always as identity primary key,
  employer_id uuid not null references public.profiles(id) on delete cascade,
  decision text not null check (decision in ('verified','unverified','rejected')),
  reason_code text check (reason_code in ('not_met','cannot_confirm_business','duplicate_account','unsuitable_business','other')),
  note text check (char_length(note) <= 64),
  actor_id uuid not null, created_at timestamptz not null default now());
create index employer_verification_records_ix on app_private.employer_verification_records (employer_id, id desc);
alter table app_private.employer_verification_records enable row level security;

-- ---------- pay guard rails (D23 G16) and a clients-readable copy through get_public_config ----------
insert into app_private.app_config(key, value) values
  ('pay', '{"hard_max_inr": 50000, "per_day_low": 400, "per_day_high": 2000, "per_hour_low": 60, "per_hour_high": 400}')
on conflict (key) do nothing;

create or replace function public.get_public_config() returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object('versions', app_private.cfg('versions'), 'features', app_private.cfg('features'),
    'limits', jsonb_build_object('lifecycle', app_private.cfg('lifecycle'), 'cancel_tiers', app_private.cfg('cancel_tiers'), 'jobs', app_private.cfg('jobs'),
                                 'compensation', app_private.cfg('compensation'), 'reminders', app_private.cfg('reminders'), 'pay', app_private.cfg('pay')),
    'location', jsonb_build_object('approx_radius_m', app_private.cfg('location') -> 'approx_radius_m', 'band_km', app_private.cfg('location') -> 'band_km',
                                   'pilot_bbox', app_private.cfg('location') -> 'pilot_bbox'),
    'languages', app_private.cfg('languages')) $$;
