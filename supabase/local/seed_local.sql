-- =====================================================================
-- FMW | ARCHITECTURE v0.3 | UNEXECUTED (never run) | LOCAL SEED, applied ONLY by the local-only script with psql (ARCHITECTURE 8.6)
-- Lives at supabase/local/seed_local.sql. It is NOT supabase/seed.sql and is NOT in [db.seed] of the default config.toml, so
-- `supabase db reset --linked`, `supabase config push` and CI against a hosted project can never apply it (N-12).
--
-- Run:  psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" -v ON_ERROR_STOP=1 -v fmw_local_confirm=yes-this-is-a-local-database -f supabase/local/seed_local.sql
-- Guards (all must pass, otherwise nothing is written):
--   1. psql meta-command guard below: the file cannot be applied by the Supabase CLI, Studio or any non-psql client (they reject the backslash lines),
--      and psql refuses unless the confirmation variable has the exact value.
--   2. database GUC app.env = 'local' (set by scripts/local/db_reset_local.ps1 AFTER `supabase db reset`, never present in a hosted project).
--   3. no auth.users row exists that is not a seed persona, and no seed persona exists yet (run `supabase db reset` first).
--
-- FIXED IDS (hard-code these in pgTAP and the Flutter dev flavour). Test OTP for every phone below is 123456, from supabase/local/config.local.toml.
--   users      00000000-0000-4000-8000-0000000000NN : 01 employer NEW   919999900001 'Sunil Home Help' (household, Ettumanoor)
--                                                     02 employer TRUSTED (admin-verified) 919999900002 'Hotel Aanandam' (restaurant, exact pin)
--                                                     03 ADMIN          919999900003 (admin_roles row; aal2 is simulated in pgTAP via request.jwt.claims, never by weakening is_admin)
--                                                     11 seeker NEW 919999900011 | 12 RELIABLE 919999900012 | 13 RESTRICTED 919999900013
--                                                     14 PAUSED 919999900014 | 15 BACKUP persona 919999900015 | 16 BLOCKED-PAIR (blocked employer 01) 919999900016
--   jobs       10000000-0000-4000-8000-00000000000N : 1 open exact | 2 open approx (home) | 3 FILLED with one free standby slot (E-01)
--                                                     4 COMPLETED with one attended + one no_show (E-02) | 5 CANCELLED tier 2 with an OWED compensation | 6 HELD (first-job review)
--   applications 20000000-0000-4000-8000-0000000000NN: 01 s11 pending J1 | 02 s12 pending J2 | 03 s11 accepted+confirmed J3 | 04 s12 accepted J3 (unconfirmed)
--                                                     05 s15 backup J3 | 06 s12 attended J4 | 07 s11 no_show J4 | 08 s13 job_cancelled J5
--   compensation 30000000-0000-4000-8000-000000000001: employer 01 owes s13 Rs 200 (tier 2, 'owed') -> employer 01 cannot post (COMPENSATION_OWED)
-- Phones: 99999 000xx numbers are fictional placeholders that never receive SMS locally. They MIGHT belong to real subscribers, so the guards above matter.
-- =====================================================================
\set ON_ERROR_STOP on
select (:'fmw_local_confirm' = 'yes-this-is-a-local-database') as fmw_ok \gset
\if :fmw_ok
\else
  \echo 'SEED ABORTED: confirmation variable missing or wrong. This file is LOCAL ONLY.'
  \quit
\endif

do $$
begin
  if coalesce(current_setting('app.env', true), '') <> 'local' then
    raise exception 'SEED ABORTED: database GUC app.env is not ''local''. Run scripts/local/db_reset_local.ps1, which sets it on the LOCAL stack only.';
  end if;
  if exists (select 1 from app_private.app_config where key = 'runtime' and value ->> 'env' is distinct from 'local') then
    raise exception 'SEED ABORTED: app_config.runtime.env is set and is not local.';
  end if;
  if exists (select 1 from auth.users) then
    raise exception 'SEED ABORTED: auth.users is not empty. Run `supabase db reset` first (this seed never merges into existing data).';
  end if;
end $$;

-- ---- vault peppers (D-4 fixed): created BEFORE the first auth.users insert, because handle_phone_confirmed calls phone_hmac ----
-- The description doubles as a marker so CI gate 8 can detect these local peppers in a database that is not local.
do $$
begin
  if not exists (select 1 from vault.secrets where name = 'phone_pepper') then
    perform vault.create_secret('local-only-phone-pepper-0123456789abcdef0123456789abcdef', 'phone_pepper', 'FMW LOCAL SEED PEPPER - never use outside a local stack'); end if;
  if not exists (select 1 from vault.secrets where name = 'location_pepper') then
    perform vault.create_secret('local-only-location-pepper-fedcba9876543210fedcba9876543210', 'location_pepper', 'FMW LOCAL SEED PEPPER - never use outside a local stack'); end if;
  if not exists (select 1 from vault.secrets where name = 'address_seal_key') then      -- C16: key for app_private.seal / unseal (addresses)
    perform vault.create_secret('local-only-address-seal-key-00112233445566778899aabbccddeeff', 'address_seal_key', 'FMW LOCAL SEED PEPPER - never use outside a local stack'); end if;
end $$;

-- ---- runtime flag: with app.env = local this enables app_private.clock() time travel (set local app.test_now = '...') ----
insert into app_private.app_config(key, value) values ('runtime', '{"env":"local"}') on conflict (key) do update set value = excluded.value;

-- ---- reference data (06 is the owner; re-asserted here so a seed run never depends on its row counts) ----
insert into public.categories(slug, admin_label, sort_order) values
 ('catering_waiter','Catering and waiter',10),('kitchen_helper','Kitchen helper',20),('workshop_assistant','Workshop assistant',30),('automotive_helper','Automotive helper',40),
 ('shop_assistant','Shop assistant',50),('delivery','Delivery',60),('event_staff','Event staff',70),('loading_unloading','Loading and unloading',80),
 ('farm_field','Farm and field work',90),('cleaning','Cleaning',100),('other','Other',200) on conflict do nothing;
insert into public.areas(name, centroid) values
 ('Kottayam', st_setsrid(st_makepoint(76.5222, 9.5916), 4326)::geography), ('Changanassery', st_setsrid(st_makepoint(76.5410, 9.4442), 4326)::geography),
 ('Pala', st_setsrid(st_makepoint(76.6850, 9.7140), 4326)::geography), ('Ettumanoor', st_setsrid(st_makepoint(76.5600, 9.6700), 4326)::geography),
 ('Vaikom', st_setsrid(st_makepoint(76.3960, 9.7498), 4326)::geography), ('Kanjirappally', st_setsrid(st_makepoint(76.7897, 9.5585), 4326)::geography)
on conflict (district, name) do nothing;
insert into public.rating_tags(slug, direction, admin_label) values
 ('punctual','employer_to_seeker','Punctual'),('hard_working','employer_to_seeker','Hard working'),('skilled','employer_to_seeker','Skilled'),('respectful','employer_to_seeker','Respectful'),
 ('paid_on_time','seeker_to_employer','Paid on time'),('clear_instructions','seeker_to_employer','Clear instructions'),('safe_workplace','seeker_to_employer','Safe workplace'),('respectful_emp','seeker_to_employer','Respectful')
on conflict do nothing;
-- screening rules: re-assert the 06 set without duplicating (screening_rules has no natural unique key), then add LOCAL-ONLY test rules for pgTAP.
insert into app_private.screening_rules(kind, pattern, severity, action, note)
select v.kind, v.pattern, v.severity, v.action, v.note from (values
 ('regex','(?<!\d)(?:\+?91[\s.\-]?)?[6-9](?:[\s.\-]?\d){9}(?!\d)', 80, 'hold', 'Indian mobile number shape (dates and short groups do not match)'),
 ('regex','(?<!\d)\d{10,}(?!\d)', 80, 'hold', 'bare run of 10 or more digits'),
 ('regex','(wa\.me|t\.me|https?://|www\.)', 80, 'hold', 'link'),
 ('keyword','registration fee', 90, 'block', 'upfront money'), ('keyword','security deposit', 90, 'block', 'upfront money'),
 ('keyword','pay to join', 90, 'block', 'upfront money'), ('keyword','work from home earn', 70, 'hold', 'typical scam'),
 ('keyword','guaranteed income', 70, 'hold', 'typical scam'), ('keyword','whatsapp me', 70, 'hold', 'off-platform contact'),
 ('keyword','റജിസ്ട്രേഷൻ ഫീസ്', 90, 'block', 'Malayalam: registration fee'), ('keyword','paisa adakkanam', 60, 'flag', 'Manglish: must pay money'),
 ('keyword','zz-test-block-zz', 95, 'block', 'LOCAL TEST RULE (pgTAP)'), ('keyword','zz-test-hold-zz', 80, 'hold', 'LOCAL TEST RULE (pgTAP)'), ('keyword','zz-test-flag-zz', 40, 'flag', 'LOCAL TEST RULE (pgTAP)')
) as v(kind, pattern, severity, action, note)
where not exists (select 1 from app_private.screening_rules r where r.pattern = v.pattern);
insert into app_private.reserved_names(pattern) values ('govt'),('government'),('amazon'),('flipkart'),('kerala psc'),('police') on conflict do nothing;

-- ---- personas, profiles, jobs, applications, ledger (one transaction-like block; any error aborts the whole DO) ----
do $$
declare
  e1  uuid := '00000000-0000-4000-8000-000000000001'; e2  uuid := '00000000-0000-4000-8000-000000000002'; adm uuid := '00000000-0000-4000-8000-000000000003';
  s11 uuid := '00000000-0000-4000-8000-000000000011'; s12 uuid := '00000000-0000-4000-8000-000000000012'; s13 uuid := '00000000-0000-4000-8000-000000000013';
  s14 uuid := '00000000-0000-4000-8000-000000000014'; s15 uuid := '00000000-0000-4000-8000-000000000015'; s16 uuid := '00000000-0000-4000-8000-000000000016';
  j1 uuid := '10000000-0000-4000-8000-000000000001'; j2 uuid := '10000000-0000-4000-8000-000000000002'; j3 uuid := '10000000-0000-4000-8000-000000000003';
  j4 uuid := '10000000-0000-4000-8000-000000000004'; j5 uuid := '10000000-0000-4000-8000-000000000005'; j6 uuid := '10000000-0000-4000-8000-000000000006';
  a01 uuid := '20000000-0000-4000-8000-000000000001'; a02 uuid := '20000000-0000-4000-8000-000000000002'; a03 uuid := '20000000-0000-4000-8000-000000000003';
  a04 uuid := '20000000-0000-4000-8000-000000000004'; a05 uuid := '20000000-0000-4000-8000-000000000005'; a06 uuid := '20000000-0000-4000-8000-000000000006';
  a07 uuid := '20000000-0000-4000-8000-000000000007'; a08 uuid := '20000000-0000-4000-8000-000000000008';
  d0 timestamptz := (date_trunc('day', now() at time zone 'Asia/Kolkata') at time zone 'Asia/Kolkata');    -- IST midnight today
  kott int := (select id from public.areas where name = 'Kottayam'); ettu int := (select id from public.areas where name = 'Ettumanoor');
  chng int := (select id from public.areas where name = 'Changanassery');
  r record; c text; v_e1_exact geography := st_setsrid(st_makepoint(76.5600, 9.6700), 4326)::geography;
  v_e2_exact geography := st_setsrid(st_makepoint(76.5300, 9.5950), 4326)::geography;
  v_j2_exact geography := st_setsrid(st_makepoint(76.5420, 9.4450), 4326)::geography;
  v_j3_exact geography := st_setsrid(st_makepoint(76.5250, 9.5930), 4326)::geography;
  v_rad int := (app_private.cfg('location') ->> 'approx_radius_m')::int;
begin
  -- auth users (phone confirmed) -> handle_phone_confirmed creates profiles
  for r in select * from (values (e1,'919999900001'),(e2,'919999900002'),(adm,'919999900003'),(s11,'919999900011'),(s12,'919999900012'),(s13,'919999900013'),
                                 (s14,'919999900014'),(s15,'919999900015'),(s16,'919999900016')) as t(id, phone) loop
    insert into auth.users(id, instance_id, aud, role, phone, phone_confirmed_at, created_at, updated_at, raw_app_meta_data, raw_user_meta_data)
    values (r.id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', r.phone, now() - interval '60 days', now() - interval '60 days', now(),
            '{"provider":"phone","providers":["phone"]}', '{}');
  end loop;
  -- GoTrue scans token columns into non-null strings; rows written by SQL need '' not NULL (VERIFY column list on the installed version)
  foreach c in array array['confirmation_token','recovery_token','email_change_token_new','email_change','phone_change','phone_change_token','email_change_token_current','reauthentication_token'] loop
    if exists (select 1 from information_schema.columns where table_schema = 'auth' and table_name = 'users' and column_name = c) then
      execute format('update auth.users set %I = '''' where phone like ''9199999000%%'' and %I is null', c, c); end if;
  end loop;
  -- phone identity rows (only where the installed auth.identities has provider_id; VERIFY)
  if exists (select 1 from information_schema.columns where table_schema = 'auth' and table_name = 'identities' and column_name = 'provider_id') then
    insert into auth.identities(id, user_id, identity_data, provider, provider_id, created_at, updated_at, last_sign_in_at)
    select gen_random_uuid(), u.id, jsonb_build_object('sub', u.id::text, 'phone', u.phone, 'phone_verified', true), 'phone', u.phone, now(), now(), now()
      from auth.users u where u.phone like '9199999000%';
  end if;
  -- profiles are created at the point of seed time (profiles.created_at = now()): accounts older than 14 days matter for 'established' tests
  update public.profiles set created_at = now() - interval '60 days' where id in (e1, e2, adm, s11, s12, s13, s14, s15, s16);

  -- onboarding written directly (the seed runs as the owner role; RPCs need a JWT): names, mode, DOB, consents, coarse location
  for r in select * from (values (e1,'Sunil Home Help','employer'),(e2,'Hotel Aanandam Owner','employer'),(adm,'FMW Admin','seeker'),(s11,'Anu New','seeker'),
                                 (s12,'Binu Reliable','seeker'),(s13,'Charly Restricted','seeker'),(s14,'Divya Paused','seeker'),(s15,'Esha Backup','seeker'),
                                 (s16,'Farook Blocked','seeker')) as t(id, name, mode) loop
    update public.profiles set display_name = r.name, active_mode = r.mode::app_mode, onboarded_at = now() - interval '59 days' where id = r.id;
    insert into app_private.profile_private(user_id, date_of_birth, age_confirmed_at)
      values (r.id, date '1995-01-01', now() - interval '59 days')
      on conflict (user_id) do update set date_of_birth = excluded.date_of_birth, age_confirmed_at = excluded.age_confirmed_at;
    insert into public.consents(user_id, doc_type, doc_version, granted, app_locale) values
      (r.id, 'terms', '0.1', true, 'en'), (r.id, 'privacy', '0.1', true, 'en'), (r.id, 'age_declaration', 'v1', true, 'en');
    insert into public.seeker_profiles(user_id, skills, languages, home_area_id, radius_km)
      values (r.id, array['catering_waiter','kitchen_helper'], array['malayalam','english'], kott, 15) on conflict (user_id) do nothing;
  end loop;

  -- employers. 01 household (approximate, per-place published centre), 02 restaurant (exact). 02 is verified by the audited helper (skips first-job review).
  insert into app_private.employer_private(user_id, location, address_text_enc, key_id) values (e1, v_e1_exact, app_private.seal('Local seed household, Ettumanoor'), 1), (e2, v_e2_exact, app_private.seal('Local seed hotel, Kottayam'), 1);
  insert into public.employer_profiles(user_id, business_name, business_type, area_id, public_location, location_exposure, public_radius_m)
    values (e1, 'Sunil Home Help', 'household', ettu, app_private.place_centre(v_e1_exact, v_rad, e1), 'approx', v_rad),
           (e2, 'Hotel Aanandam', 'restaurant', kott, v_e2_exact, 'exact', 0);
  insert into app_private.employer_trust(user_id) values (e1) on conflict do nothing;      -- 'new': first_job_cleared_at stays NULL (N-02)
  perform app_private.set_employer_verified(e2, true, null);
  update app_private.employer_approval set state = 'approved', decided_at = now() where user_id = e1;      -- D30: approved by phone, still tier 'new' (not met in person)
  insert into app_private.admin_roles(user_id, role) values (adm, 'admin');

  -- jobs (inserted directly; moderation and counters set to the states the tests need)
  insert into public.jobs(id, employer_id, client_request_id, category_slug, title, description, pay_type, pay_min_inr, pay_max_inr, start_at, end_at, public_location, public_radius_m,
                          location_exposure, site_kind, area_id, needed_count, backup_count, confirmed_count, backup_filled, status, moderation_status, published_at, filled_at, completed_at, cancelled_at,
                          cancel_reason_code, cancel_tier, moderation_reason) values
    (j1, e2, 'c0000000-0000-4000-8000-000000000001', 'catering_waiter', 'Wedding hall waiters', 'Serve at a wedding lunch. Uniform provided.', 'per_day', 800, 900,
       d0 + interval '2 days 8 hours', d0 + interval '2 days 17 hours', v_e2_exact, 0, 'exact', 'business_premises', kott, 3, 1, 0, 0, 'open', 'clear', now(), null, null, null, null, null, null),
    (j2, e2, 'c0000000-0000-4000-8000-000000000002', 'kitchen_helper', 'Home function kitchen help', 'Help in a home kitchen for a family function.', 'per_day', 700, 700,
       d0 + interval '2 days 14 hours', d0 + interval '2 days 20 hours', app_private.place_centre(v_j2_exact, v_rad, e2), v_rad, 'approx', 'private_or_home', chng, 2, 0, 0, 0, 'open', 'clear', now(), null, null, null, null, null, null),
    (j3, e2, 'c0000000-0000-4000-8000-000000000003', 'catering_waiter', 'Canteen helpers', 'Canteen service, one day.', 'per_day', 750, 750,
       d0 + interval '1 day 9 hours', d0 + interval '1 day 17 hours', v_j3_exact, 0, 'exact', 'business_premises', kott, 2, 2, 2, 1, 'filled', 'clear', now(), now(), null, null, null, null, null),
    (j4, e2, 'c0000000-0000-4000-8000-000000000004', 'catering_waiter', 'Reception staff (past job)', 'Completed job used by the E-02 and reliability tests.', 'per_day', 800, 800,
       d0 - interval '3 days' + interval '9 hours', d0 - interval '3 days' + interval '17 hours', v_e2_exact, 0, 'exact', 'business_premises', kott, 2, 0, 2, 0, 'completed', 'clear',
       now() - interval '5 days', now() - interval '4 days', d0 - interval '3 days' + interval '18 hours', null, null, null, null),
    (j5, e1, 'c0000000-0000-4000-8000-000000000005', 'cleaning', 'House cleaning (cancelled)', 'Cancelled by the employer 5 hours before start: tier 2.', 'per_day', 800, 800,
       d0 + interval '1 day 10 hours', d0 + interval '1 day 16 hours', app_private.place_centre(v_e1_exact, v_rad, e1), v_rad, 'approx', 'private_or_home', ettu, 1, 0, 0, 0, 'cancelled', 'clear', now() - interval '2 days', null, null, now(),
       'no_longer_needed', 2, null),
    (j6, e1, 'c0000000-0000-4000-8000-000000000006', 'loading_unloading', 'House shifting helpers', 'Move furniture to a new house.', 'per_day', 900, 900,
       d0 + interval '3 days 9 hours', d0 + interval '3 days 17 hours', app_private.place_centre(v_e1_exact, v_rad, e1), v_rad, 'approx', 'private_or_home', ettu, 2, 0, 0, 0, 'open', 'held', now(), null, null, null,
       null, null, 'first_job_review');
  insert into app_private.job_private(job_id, location, address_hint_enc, key_id) values
    (j1, v_e2_exact, app_private.seal('Hotel Aanandam, main road'), 1), (j2, v_j2_exact, app_private.seal('Seed house, Changanassery'), 1), (j3, v_j3_exact, app_private.seal('Canteen block, Kottayam'), 1),
    (j4, v_e2_exact, app_private.seal('Hotel Aanandam, main road'), 1), (j5, v_e1_exact, app_private.seal('Seed house, Ettumanoor'), 1), (j6, v_e1_exact, app_private.seal('Seed house, Ettumanoor'), 1);
  insert into app_private.job_screening(job_id, score, decision, matches) select id, 0, case when moderation_status = 'held' then 'hold' else 'clear' end, '[]' from public.jobs;

  -- applications in every state the tests need
  insert into public.applications(id, job_id, seeker_id, status, message, decision_reason, accepted_period, backup_at, applied_at, decided_at, confirmed_at, attendance_marked_at) values
    (a01, j1, s11, 'pending',       'I can start on time.', null, null, null, now() - interval '2 hours', null, null, null),
    (a02, j2, s12, 'pending',       null, null, null, null, now() - interval '1 hour', null, null, null),
    (a03, j3, s11, 'accepted',      null, 'employer', tstzrange(d0 + interval '1 day 9 hours', d0 + interval '1 day 17 hours', '[)'), null, now() - interval '1 day', now() - interval '20 hours', now() - interval '10 hours', null),
    (a04, j3, s12, 'accepted',      null, 'employer', tstzrange(d0 + interval '1 day 9 hours', d0 + interval '1 day 17 hours', '[)'), null, now() - interval '1 day', now() - interval '20 hours', null, null),
    (a05, j3, s15, 'backup',        null, 'employer', null, now() - interval '19 hours', now() - interval '22 hours', now() - interval '19 hours', null, null),
    (a06, j4, s12, 'attended',      null, 'employer', tstzrange(d0 - interval '3 days' + interval '9 hours', d0 - interval '3 days' + interval '17 hours', '[)'), null, now() - interval '5 days', now() - interval '4 days', now() - interval '3 days', d0 - interval '3 days' + interval '18 hours'),
    (a07, j4, s11, 'no_show',       null, 'employer', tstzrange(d0 - interval '3 days' + interval '9 hours', d0 - interval '3 days' + interval '17 hours', '[)'), null, now() - interval '5 days', now() - interval '4 days', now() - interval '3 days', d0 - interval '3 days' + interval '18 hours'),
    (a08, j5, s13, 'job_cancelled', null, 'employer', null, null, now() - interval '2 days', now() - interval '1 day', null, null);
  perform app_private.schedule_application_reminders(a03);     -- absolute due times for the two accepted rows on J3 (resets confirmed_at, restored below)
  perform app_private.schedule_application_reminders(a04);
  update public.applications set confirmed_at = now() - interval '10 hours' where id = a03;

  -- D15 outcome: J5 was cancelled 5 h before start with one confirmed worker (s13): tier-2 incident, Rs 200 owed (25% of 800), employer 01 blocked from posting
  insert into app_private.employer_incidents(employer_id, job_id, kind, hours_before, tier, emergency_claimed, review_status) values (e1, j5, 'job_cancel', 5.00, 2, false, 'none');
  insert into public.compensation_records(id, job_id, application_id, employer_id, worker_id, tier, amount_inr, status)
    values ('30000000-0000-4000-8000-000000000001', j5, a08, e1, s13, 2, 200, 'owed');

  -- block pair: seeker 16 blocked employer 01 (T7, M-04)
  insert into public.blocks(blocker_id, blocked_id) values (s16, e1);

  -- reliability ledger (D13). Expected after refresh: s11 'New' (1 scored), s12 0.900+ normal, s13 5/12=0.417 restricted, s14 4/14=0.286 paused, s15 0.800 New
  perform app_private.record_reliability_event(s12, a06, j4, 'attended');
  perform app_private.record_reliability_event(s11, a07, j4, 'no_show');
  insert into app_private.reliability_events(user_id, kind, event_at) select s12, 'attended', now() - make_interval(days => g * 5) from generate_series(1, 5) g;
  insert into app_private.reliability_events(user_id, kind, event_at) values
    (s13, 'attended', now() - interval '30 days'), (s13, 'no_show', now() - interval '20 days'), (s13, 'no_show', now() - interval '10 days'),
    (s14, 'no_show', now() - interval '15 days'), (s14, 'no_show', now() - interval '10 days'), (s14, 'no_show', now() - interval '5 days');
  perform app_private.mark_dirty(s12, 'seeker'); perform app_private.mark_dirty(s13, 'seeker'); perform app_private.mark_dirty(s14, 'seeker');
  perform app_private.mark_dirty(e1, 'employer'); perform app_private.mark_dirty(e2, 'employer');
  perform app_private.refresh_dirty();
  raise notice 'FMW local seed done: 9 personas, 6 jobs, 8 applications, 1 owed compensation. Test OTP 123456 (config.local.toml).';
end $$;
