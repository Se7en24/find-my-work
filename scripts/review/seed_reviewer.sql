-- =====================================================================
-- FMW | Slice 7 round 2 | REVIEW PROJECT ONLY: two demo reviewer accounts for the store reviewers (one worker, one approved employer).
-- NOT a migration, NOT supabase/seed.sql, NOT in [db.seed]: it never runs in a normal local reset or in CI. Apply by hand with psql against the review project:
--   psql "<review project connection string>" -v ON_ERROR_STOP=1 -v fmw_review_confirm=yes-this-is-the-review-project -f scripts/review/seed_reviewer.sql
-- Guards (all must pass, otherwise nothing is written):
--   1. the psql variable above must have the exact value (a non-psql client rejects the backslash lines);
--   2. app_private.app_config 'runtime' must be {"env":"review"}; an operator sets it on the review project once:
--        insert into app_private.app_config(key, value) values ('runtime', '{"env":"review"}');
--      a local stack (env local), a missing row and a production project all refuse;
--   3. the two phone numbers must not exist yet.
-- Sign-in: the review project's Auth settings hold the two numbers as TEST phone numbers with a fixed code (set there, never in this repository).
--   worker    +91 99999 00101   'Review Worker'    onboarded, seeker space
--   employer  +91 99999 00102   'Review Employer'  onboarded, employer space, approved by phone (D30), may post right away
-- =====================================================================
\set ON_ERROR_STOP on
select (:'fmw_review_confirm' = 'yes-this-is-the-review-project') as fmw_ok \gset
\if :fmw_ok
\else
  \echo 'REVIEW SEED ABORTED: confirmation variable missing or wrong. This file is for the review project only.'
  \quit
\endif

do $$
declare
  w uuid := '00000000-0000-4000-8000-0000000a0101'; e uuid := '00000000-0000-4000-8000-0000000a0102';
  kott int := (select id from public.areas where name = 'Kottayam'); v_loc geography := st_setsrid(st_makepoint(76.5300, 9.5950), 4326)::geography; r record; c text;
begin
  if coalesce((select value ->> 'env' from app_private.app_config where key = 'runtime'), '') <> 'review' then
    raise exception 'REVIEW SEED ABORTED: app_config.runtime.env is not review. Local, production and unmarked projects are refused.'; end if;
  if kott is null then raise exception 'REVIEW SEED ABORTED: reference data is missing (run the migrations first).'; end if;
  if exists (select 1 from auth.users where phone in ('919999900101', '919999900102')) then raise exception 'REVIEW SEED ABORTED: the reviewer numbers already exist.'; end if;
  for r in select * from (values (w, '919999900101'), (e, '919999900102')) as t(id, phone) loop
    insert into auth.users(id, instance_id, aud, role, phone, phone_confirmed_at, created_at, updated_at, raw_app_meta_data, raw_user_meta_data)
    values (r.id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', r.phone, now() - interval '30 days', now() - interval '30 days', now(),
            '{"provider":"phone","providers":["phone"]}', '{}');
  end loop;
  foreach c in array array['confirmation_token','recovery_token','email_change_token_new','email_change','phone_change','phone_change_token','email_change_token_current','reauthentication_token'] loop
    if exists (select 1 from information_schema.columns where table_schema = 'auth' and table_name = 'users' and column_name = c) then
      execute format('update auth.users set %I = '''' where id in (%L, %L) and %I is null', c, w, e, c); end if;
  end loop;
  if exists (select 1 from information_schema.columns where table_schema = 'auth' and table_name = 'identities' and column_name = 'provider_id') then
    insert into auth.identities(id, user_id, identity_data, provider, provider_id, created_at, updated_at, last_sign_in_at)
    select gen_random_uuid(), u.id, jsonb_build_object('sub', u.id::text, 'phone', u.phone, 'phone_verified', true), 'phone', u.phone, now(), now(), now() from auth.users u where u.id in (w, e);
  end if;
  update public.profiles set created_at = now() - interval '30 days' where id in (w, e);
  update public.profiles set display_name = 'Review Worker', active_mode = 'seeker', onboarded_at = now() - interval '29 days' where id = w;
  update public.profiles set display_name = 'Review Employer', active_mode = 'employer', onboarded_at = now() - interval '29 days' where id = e;
  for r in select id from (values (w), (e)) t(id) loop
    insert into app_private.profile_private(user_id, date_of_birth, age_confirmed_at) values (r.id, date '1990-01-01', now() - interval '29 days')
      on conflict (user_id) do update set date_of_birth = excluded.date_of_birth, age_confirmed_at = excluded.age_confirmed_at;
    insert into public.consents(user_id, doc_type, doc_version, granted, app_locale) values (r.id, 'terms', '0.1', true, 'en'), (r.id, 'privacy', '0.1', true, 'en'), (r.id, 'age_declaration', 'v1', true, 'en');
    insert into public.seeker_profiles(user_id, skills, languages, home_area_id, radius_km) values (r.id, array['catering_waiter','kitchen_helper'], array['malayalam','english'], kott, 15) on conflict (user_id) do nothing;
  end loop;
  insert into app_private.employer_private(user_id, location, address_text_enc, key_id) values (e, v_loc, app_private.seal('Review project address, Kottayam'), 1);
  insert into public.employer_profiles(user_id, business_name, business_type, area_id, public_location, location_exposure, public_radius_m) values (e, 'Review Hotel', 'restaurant', kott, v_loc, 'exact', 0);
  insert into app_private.employer_trust(user_id) values (e) on conflict do nothing;
  update app_private.employer_approval set state = 'approved', decided_at = now() where user_id = e;
  insert into app_private.audit_log(actor_kind, action, target_type, target_id, details) values ('system', 'review_seed', 'user', e::text, '{}');
end $$;
