-- =====================================================================
-- FMW | ARCHITECTURE v0.3 | UNEXECUTED DESIGN DDL (never run; slice 0 must prove it)
-- Becomes supabase/migrations/20261121000400_functions.sql
-- Functions with status 'spec_only' in app_private.rpc_catalogue (list at the end of this file and in ARCHITECTURE Appendix B) have no body yet;
-- everything else carries a body. Global lock order: job row -> application rows (ORDER BY id) -> per-seeker advisory lock.
-- Reputation is never locked in a user txn.
-- Time convention: business timestamps use app_private.clock(); columns that default to now() (created_at) are compared with now().
-- v0.3 summary: D1 enum casts; re-apply after a confirmed cancel -> ALREADY_WITHDRAWN; per-place deterministic published centre (N-01);
--   first-job review until a moderator releases one job (N-02); age-gate cooldown (N-03); reveal-cap lock (N-04); established demotion (N-05);
--   D17: 28 h prompt, unconfirmed swap = Standby with no penalty, compensation-contact exception, 7-day auto-settle, backups default, N+B cap.
-- =====================================================================

-- ====================== guards and shared helpers ======================
create function app_private.assert_active(u uuid) returns void language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if u is null then raise exception 'UNAUTHENTICATED' using errcode = 'PT401'; end if;
  if not app_private.is_active_user(u) then raise exception 'ACCOUNT_INACTIVE' using errcode = 'PT403'; end if;
end $$;

-- H-04: onboarded AND latest terms/privacy consents equal the configured versions. Boolean form is reused by the invoker feed (N-17).
create function app_private.is_onboarded(u uuid) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select u is not null
     and exists (select 1 from public.profiles where id = u and onboarded_at is not null)
     and (select count(*) from (select distinct on (doc_type) doc_type, doc_version, granted from public.consents
            where user_id = u and doc_type in ('terms','privacy') order by doc_type, created_at desc) c
           where c.granted and c.doc_version = case c.doc_type when 'terms' then app_private.cfg('versions') ->> 'terms_version'
                                                               else app_private.cfg('versions') ->> 'privacy_version' end) = 2 $$;

-- H-04: single gate for every RPC except accept_terms / complete_onboarding / get_public_config / cancel_account_deletion.
create function app_private.assert_onboarded(u uuid) returns void language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  perform app_private.assert_active(u);
  if not exists (select 1 from public.profiles where id = u and onboarded_at is not null) then
    raise exception 'ONBOARDING_REQUIRED' using errcode = 'PT412'; end if;
  if not app_private.is_onboarded(u) then raise exception 'CONSENT_OUTDATED' using errcode = 'PT412'; end if;
end $$;

-- N-17: for the INVOKER feed, which cannot raise from LANGUAGE sql. An un-onboarded or inactive caller gets an empty feed.
create function app_private.caller_onboarded() returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select app_private.is_onboarded(app_private.uid()) and app_private.is_active_user(app_private.uid()) $$;
grant execute on function app_private.caller_onboarded() to authenticated;


-- H-08: mass-assignment guard for every jsonb-parameter RPC
create function app_private.assert_keys(p jsonb, p_allowed text[]) returns void language plpgsql immutable as $$
declare k text;
begin
  if p is null or jsonb_typeof(p) <> 'object' then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  for k in select jsonb_object_keys(p) loop
    if k <> all (p_allowed) then raise exception 'UNKNOWN_FIELD' using errcode = 'PT422', hint = k; end if;
  end loop;
end $$;

-- M-03: serialised per (user, action) so parallel calls cannot overshoot the cap.
create function app_private.rate_limit(p_user uuid, p_action text, p_max int, p_window interval) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare n int;
begin
  perform pg_advisory_xact_lock(hashtextextended(p_user::text || ':' || p_action, 0));
  select count(*) into n from app_private.rate_events where user_id = p_user and action = p_action and created_at > now() - p_window;
  if n >= p_max then raise exception 'RATE_LIMITED' using errcode = 'PT429', hint = p_action; end if;
  insert into app_private.rate_events(user_id, action) values (p_user, p_action);
end $$;
-- NOTE: a later RAISE rolls this insert back. Therefore outcomes that must "cost" the caller (screening blocks, age-gate failures,
-- rejected text) are RETURNED as {ok:false, code:...} so the transaction commits (M-03).

create function app_private.enqueue_notification(p_user uuid, p_type notification_type, p_payload jsonb, p_dedupe text default null) returns void
language sql security definer set search_path = public, pg_temp as $$
  insert into public.notifications(user_id, type, payload, dedupe_key) values (p_user, p_type, p_payload, p_dedupe)
  on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing $$;

create function app_private.mark_dirty(p_user uuid, p_role app_mode) returns void language sql security definer set search_path = public, pg_temp as $$
  insert into app_private.reputation_dirty(user_id, role) values (p_user, p_role) on conflict do nothing $$;

-- D-4: fails CLOSED. A missing vault secret must never produce a NULL hash (identity_flags.phone_hmac is part of the key; NULL would skip bans).
-- The secret is created by the hosted rollout checklist (ARCHITECTURE 8.6) and, locally, by 07_seed_local.sql. Never executable by clients.
create function app_private.phone_hmac(p_e164 text) returns bytea language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_pepper text;
begin
  select decrypted_secret into v_pepper from vault.decrypted_secrets where name = 'phone_pepper';
  if v_pepper is null or length(v_pepper) < 32 then raise exception 'PEPPER_MISSING' using errcode = 'PT500'; end if;
  return extensions.hmac(p_e164, v_pepper, 'sha256');
end $$;
revoke execute on function app_private.phone_hmac(text) from public, anon, authenticated;

-- N-01 / D12: the published circle centre is a DETERMINISTIC function of the PLACE, never of the job or the request.
--  1. If a previously published centre exists for an exact point within location.place_reuse_m (50 m) and the same radius, reuse it (same household,
--     slightly different pin; also across repost, edit, employer profile and a second account at the same address).
--  2. Otherwise derive it: cell = exact snapped to a 0.00025 degree grid (about 27 m); offset = HMAC-SHA256(vault 'location_pepper', cell:radius)
--     mapped to (distance = radius x offset_max_fraction x sqrt(u1), bearing = 2 pi u2), applied to the SNAPPED cell point; then stored in place_centres.
-- Averaging any number of posts from one place therefore returns the same published centre: the offset is a constant the scraper cannot know.
-- The true point is always within 0.6 x 750 + ~20 m = about 470 m of the centre, inside the 750 m circle. Per-cell advisory lock stops a double insert.
create function app_private.place_centre(p_exact extensions.geography, p_radius_m int, p_owner uuid default null) returns extensions.geography
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_loc jsonb := app_private.cfg('location'); v_frac double precision := coalesce((v_loc ->> 'offset_max_fraction')::double precision, 0.6);
        v_reuse int := coalesce((v_loc ->> 'place_reuse_m')::int, 50); v_pep text; v_cell text; v_snap extensions.geography; v_h bytea;
        u1 double precision; u2 double precision; v_c extensions.geography;
begin
  v_cell := round(st_y(p_exact::geometry) / 0.00025)::bigint::text || ':' || round(st_x(p_exact::geometry) / 0.00025)::bigint::text;
  perform pg_advisory_xact_lock(hashtextextended('place:' || v_cell, 0));
  select centre into v_c from app_private.place_centres
   where radius_m = p_radius_m and st_dwithin(exact, p_exact, v_reuse) order by st_distance(exact, p_exact), created_at limit 1;
  if v_c is not null then return v_c; end if;
  select decrypted_secret into v_pep from vault.decrypted_secrets where name = 'location_pepper';
  if v_pep is null or length(v_pep) < 32 then raise exception 'PEPPER_MISSING' using errcode = 'PT500'; end if;
  v_h := extensions.hmac(v_cell || ':' || p_radius_m::text, v_pep, 'sha256');
  u1 := (get_byte(v_h,0)*16777216.0 + get_byte(v_h,1)*65536 + get_byte(v_h,2)*256 + get_byte(v_h,3)) / 4294967296.0;
  u2 := (get_byte(v_h,4)*16777216.0 + get_byte(v_h,5)*65536 + get_byte(v_h,6)*256 + get_byte(v_h,7)) / 4294967296.0;
  v_snap := st_snaptogrid(p_exact::geometry, 0.00025)::geography;
  v_c := st_project(v_snap, p_radius_m * v_frac * sqrt(u1), 2 * pi() * u2);
  insert into app_private.place_centres(owner_id, exact, centre, radius_m) values (p_owner, p_exact, v_c, p_radius_m);
  return v_c;
end $$;

-- Helper for the INVOKER feed: the distance band width (km) comes from config without any grant on app_config.
create function app_private.band_km() returns int language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((app_private.cfg('location') ->> 'band_km')::int, 2) $$;
grant execute on function app_private.band_km() to authenticated;

create function app_private.in_pilot_area(p_lat double precision, p_lng double precision) returns boolean language sql stable as $$
  select p_lat between (app_private.cfg('location') -> 'pilot_bbox' ->> 0)::float and (app_private.cfg('location') -> 'pilot_bbox' ->> 2)::float
     and p_lng between (app_private.cfg('location') -> 'pilot_bbox' ->> 1)::float and (app_private.cfg('location') -> 'pilot_bbox' ->> 3)::float $$;

-- M-08: shared text screen (jobs and profile/message text). NFKC, lowercase, strip zero-width EXCEPT ZWJ/ZWNJ (Malayalam shaping), Malayalam digits to ASCII.
create function app_private.screen_text(p_text text, p_kind text default 'job') returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare t text; r record; score int := 0; dec text := 'clear'; m jsonb := '[]';
begin
  t := lower(normalize(coalesce(p_text, ''), NFKC));
  t := regexp_replace(t, E'[\u200B\u2060\uFEFF]', '', 'g');   -- zero-width space, word joiner, BOM (ZWJ/ZWNJ kept for Malayalam shaping)
  t := translate(t, '൦൧൨൩൪൫൬൭൮൯', '0123456789');
  for r in select * from app_private.screening_rules where is_active loop
    if (r.kind = 'keyword' and position(lower(r.pattern) in t) > 0) or (r.kind = 'regex' and t ~* r.pattern) then
      score := score + r.severity; m := m || jsonb_build_object('rule', r.id, 'action', r.action);
      if r.action = 'block' then dec := 'block';
      elsif r.action = 'hold' and dec <> 'block' then dec := 'hold';
      elsif r.action = 'flag' and dec = 'clear' then dec := 'flag'; end if;
    end if;
  end loop;
  if score >= 70 and dec in ('clear','flag') then dec := 'hold'; end if;
  if p_kind <> 'job' and dec in ('hold','block') then dec := 'block'; end if;   -- profile/message text: reject, never "hold"
  return jsonb_build_object('score', score, 'decision', dec, 'matches', m);
end $$;

-- C-02: employer tier is decided by the server. 'verified' is set by an admin who met the employer; 'established' by the nightly job.
create function app_private.employer_tier(u uuid) returns text language sql stable security definer set search_path = public, pg_temp as $$
  select case when exists (select 1 from public.employer_profiles where user_id = u and verification_level = 'verified') then 'verified'
              when exists (select 1 from app_private.employer_trust where user_id = u and established) then 'established'
              else 'new' end $$;

-- C-02 / N-05: nightly. Established = >=3 completed, non-auto-closed jobs that ended >=7 days ago, with >=3 DISTINCT workers whose accounts were >=14 days old
-- at job start, each of whom ALSO attended a job of a DIFFERENT employer who is itself verified or established (rings of sock employers cannot bootstrap),
-- >=2 of whom rated >=3 stars. Demotion (v0.3): an employer loses 'established' on any tier>=2 incident in 180 days, any removed job, any actioned report,
-- an inactive account or an admin freeze (employer_trust.frozen). No self-attested counter is used.
create function app_private.evaluate_employer_trust() returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  with q as (
    select j.employer_id, count(distinct j.id) as jobs, count(distinct a.seeker_id) as workers, count(distinct r.rater_id) filter (where r.stars >= 3) as good_raters
      from public.jobs j
      join public.applications a on a.job_id = j.id and a.status = 'attended'
      join public.profiles sp on sp.id = a.seeker_id and sp.created_at < j.start_at - interval '14 days'
      left join public.ratings r on r.application_id = a.id and r.direction = 'seeker_to_employer'
     where j.status = 'completed' and not j.auto_closed and j.end_at < app_private.clock() - interval '7 days'
       and exists (select 1 from public.applications a2 join public.jobs j2 on j2.id = a2.job_id
                    where a2.seeker_id = a.seeker_id and a2.status = 'attended' and j2.employer_id <> j.employer_id
                      and (exists (select 1 from public.employer_profiles e2 where e2.user_id = j2.employer_id and e2.verification_level = 'verified')
                           or exists (select 1 from app_private.employer_trust t2 where t2.user_id = j2.employer_id and t2.established)))
     group by j.employer_id),
  ok as (
    select q.* from q
     where q.jobs >= 3 and q.workers >= 3 and q.good_raters >= 2
       and not exists (select 1 from app_private.employer_incidents i where i.employer_id = q.employer_id and i.tier >= 2
                        and i.review_status in ('none','upheld') and i.created_at > now() - interval '180 days')
       and not exists (select 1 from public.jobs jx where jx.employer_id = q.employer_id and jx.moderation_status = 'removed')
       and not exists (select 1 from public.reports rp where rp.target_user_id = q.employer_id and rp.status = 'actioned')
       and app_private.is_active_user(q.employer_id)
       and not coalesce((select t.frozen from app_private.employer_trust t where t.user_id = q.employer_id), false)),
  promote as (
    insert into app_private.employer_trust(user_id, established, basis, evaluated_at)
    select ok.employer_id, true, jsonb_build_object('jobs', ok.jobs, 'workers', ok.workers, 'raters', ok.good_raters), app_private.clock() from ok
    on conflict (user_id) do update set established = true, basis = excluded.basis, evaluated_at = excluded.evaluated_at
    returning user_id)
  update app_private.employer_trust t set established = false, evaluated_at = app_private.clock()
   where t.established and not exists (select 1 from ok where ok.employer_id = t.user_id);
end $$;

-- N-02: the ONLY way a held first job is released. Used by admin_approve_job (S2, spec-only RPC) and, until then, by audited SQL run by the founder in Studio.
-- Sets first_job_cleared_at so later jobs of a 'new' employer are no longer held. Not executable by clients.
create function app_private.release_held_job(p_job uuid, p_actor uuid default null) returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare v_emp uuid;
begin
  update public.jobs set moderation_status = 'clear', moderation_reason = null where id = p_job and moderation_status = 'held' returning employer_id into v_emp;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  insert into app_private.employer_trust(user_id, first_job_cleared_at) values (v_emp, app_private.clock())
    on conflict (user_id) do update set first_job_cleared_at = coalesce(app_private.employer_trust.first_job_cleared_at, excluded.first_job_cleared_at);
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (p_actor, case when p_actor is null then 'system' else 'admin' end, 'approve_job', 'job', p_job::text, jsonb_build_object('employer', v_emp));
  perform app_private.enqueue_notification(v_emp, 'account_notice', jsonb_build_object('event', 'job_approved', 'job_id', p_job), 'approved:' || p_job);
end $$;

-- The only way an employer becomes 'verified' (C-02). Used by admin_verify_employer (S2). Verified employers skip first-job review, get the 60 min lead time
-- and receive the worker's number on acceptance (D17). Not executable by clients.
create function app_private.set_employer_verified(p_employer uuid, p_assisted boolean default false, p_actor uuid default null) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  update public.employer_profiles set verification_level = 'verified', verified_at = app_private.clock() where user_id = p_employer;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  insert into app_private.employer_trust(user_id, assisted_onboarding, first_job_cleared_at) values (p_employer, p_assisted, app_private.clock())
    on conflict (user_id) do update set assisted_onboarding = excluded.assisted_onboarding,
      first_job_cleared_at = coalesce(app_private.employer_trust.first_job_cleared_at, excluded.first_job_cleared_at);
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (p_actor, case when p_actor is null then 'system' else 'admin' end, 'verify_employer', 'user', p_employer::text, jsonb_build_object('assisted', p_assisted));
end $$;


-- ====================== onboarding and profile writes (C-01, H-04, M-07, M-08, M-15) ======================
-- Slice S0. Non-secret values only (no thresholds that help a gaming user, no pepper, no pilot-internal flags beyond what the client needs).
create function public.get_public_config() returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object('versions', app_private.cfg('versions'), 'features', app_private.cfg('features'),
    'limits', jsonb_build_object('lifecycle', app_private.cfg('lifecycle'), 'cancel_tiers', app_private.cfg('cancel_tiers'), 'jobs', app_private.cfg('jobs'),
                                 'compensation', app_private.cfg('compensation'), 'reminders', app_private.cfg('reminders')),
    'location', jsonb_build_object('approx_radius_m', app_private.cfg('location') -> 'approx_radius_m', 'band_km', app_private.cfg('location') -> 'band_km',
                                   'pilot_bbox', app_private.cfg('location') -> 'pilot_bbox')) $$;

-- Slice S1. Rate-limited (N-25): three consent rows per call.
create function public.accept_terms(p_terms_version text, p_privacy_version text, p_age_confirmed boolean, p_locale text default 'en') returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v jsonb := app_private.cfg('versions');
begin
  perform app_private.assert_active(v_uid);
  perform app_private.rate_limit(v_uid, 'accept_terms', (app_private.cfg('limits') ->> 'accept_terms_per_day')::int, interval '1 day');
  if p_terms_version <> v ->> 'terms_version' or p_privacy_version <> v ->> 'privacy_version' then raise exception 'VERSION_MISMATCH' using errcode = 'PT409'; end if;
  if not p_age_confirmed then raise exception 'AGE_DECLARATION_REQUIRED' using errcode = 'PT422'; end if;
  if p_locale not in ('en','ml') then raise exception 'INVALID_LOCALE' using errcode = 'PT422'; end if;
  insert into public.consents(user_id, doc_type, doc_version, granted, app_locale) values
    (v_uid, 'terms', p_terms_version, true, p_locale), (v_uid, 'privacy', p_privacy_version, true, p_locale), (v_uid, 'age_declaration', 'v1', true, p_locale);
  insert into app_private.profile_private(user_id, age_confirmed_at) values (v_uid, now())
    on conflict (user_id) do update set age_confirmed_at = coalesce(app_private.profile_private.age_confirmed_at, now());
  return jsonb_build_object('ok', true);
end $$;

-- Slice S1. One-shot. A failed age gate is RETURNED (not raised) so the failure commits and is recorded (M-15, H-07).
-- N-03: a failure starts a cooldown (age_gate.cooldown_days, default 30) on BOTH the account (profile_private.age_gate_failed_at) and the phone HMAC
-- (identity_flags 'age_gate_fail', which survives deleting the account); age_gate.max_failures (3) makes it permanent until an admin reset.
-- Self-declared DOB is not verification (counsel note, ARCHITECTURE 3.3).
create function public.complete_onboarding(p_mode app_mode, p_display_name text, p_dob date, p_area_id int, p_lat double precision, p_lng double precision) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_phone text; v_h bytea; v_scr jsonb; v_ag jsonb := app_private.cfg('age_gate'); v_now timestamptz := app_private.clock();
        v_pp app_private.profile_private%rowtype;
begin
  perform app_private.assert_active(v_uid);
  if exists (select 1 from public.profiles where id = v_uid and onboarded_at is not null) then raise exception 'ALREADY_ONBOARDED' using errcode = 'PT409'; end if;
  select * into v_pp from app_private.profile_private where user_id = v_uid;
  if not found or v_pp.age_confirmed_at is null
     or (select count(*) from public.consents where user_id = v_uid and doc_type in ('terms','privacy') and granted) < 2 then
    raise exception 'CONSENT_REQUIRED' using errcode = 'PT412'; end if;
  select '+' || ltrim(phone, '+') into v_phone from auth.users where id = v_uid;
  if v_phone is null then raise exception 'ACCOUNT_INACTIVE' using errcode = 'PT403'; end if;
  v_h := app_private.phone_hmac(v_phone);
  -- N-03: read the failure state BEFORE evaluating the new DOB, so a retry with another DOB can never succeed during the cooldown
  if v_pp.age_gate_failures >= (v_ag ->> 'max_failures')::int
     or (v_pp.age_gate_failed_at is not null and v_pp.age_gate_failed_at > v_now - make_interval(days => (v_ag ->> 'cooldown_days')::int))
     or exists (select 1 from app_private.identity_flags where phone_hmac = v_h and kind = 'age_gate_fail' and (expires_at is null or expires_at > now())) then
    return jsonb_build_object('ok', false, 'code', 'AGE_NOT_ELIGIBLE');
  end if;
  if p_dob is null or p_dob > (v_now::date - interval '18 years')::date or p_dob < date '1920-01-01' then
    update app_private.profile_private set age_gate_failures = age_gate_failures + 1, age_gate_failed_at = v_now where user_id = v_uid;
    insert into app_private.identity_flags(phone_hmac, kind, expires_at) values (v_h, 'age_gate_fail', now() + make_interval(days => (v_ag ->> 'cooldown_days')::int))
      on conflict (phone_hmac, kind) do update set expires_at = excluded.expires_at;
    return jsonb_build_object('ok', false, 'code', 'AGE_NOT_ELIGIBLE');
  end if;
  if p_display_name is null or char_length(trim(p_display_name)) not between 1 and 60 then raise exception 'INVALID_NAME' using errcode = 'PT422'; end if;
  v_scr := app_private.screen_text(p_display_name, 'profile');
  if v_scr ->> 'decision' <> 'clear' or exists (select 1 from app_private.reserved_names where lower(p_display_name) ~ pattern) then
    return jsonb_build_object('ok', false, 'code', 'TEXT_REJECTED'); end if;
  if (p_lat is null) <> (p_lng is null) then raise exception 'INVALID_LOCATION' using errcode = 'PT422'; end if;
  if p_lat is not null and not app_private.in_pilot_area(p_lat, p_lng) then raise exception 'OUTSIDE_PILOT_AREA' using errcode = 'PT422'; end if;
  if p_area_id is not null and not exists (select 1 from public.areas where id = p_area_id and is_active) then raise exception 'INVALID_AREA' using errcode = 'PT422'; end if;
  update app_private.profile_private set date_of_birth = p_dob,
         approx_location = case when p_lat is null then null else st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography end where user_id = v_uid;
  update public.profiles set display_name = left(trim(p_display_name), 60), active_mode = p_mode, onboarded_at = now() where id = v_uid;
  insert into public.seeker_profiles(user_id, home_area_id) values (v_uid, p_area_id) on conflict do nothing;
  return jsonb_build_object('ok', true);
end $$;


create function public.upsert_seeker_profile(p_skills text[], p_languages text[], p_bio text, p_home_area_id int, p_radius_km int) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid();
begin
  perform app_private.assert_onboarded(v_uid);
  if app_private.screen_text(coalesce(p_bio, '') || ' ' || array_to_string(p_skills, ' '), 'profile') ->> 'decision' <> 'clear' then
    return jsonb_build_object('ok', false, 'code', 'TEXT_REJECTED'); end if;
  insert into public.seeker_profiles(user_id, skills, languages, bio, home_area_id, radius_km)
  values (v_uid, coalesce(p_skills, '{}'), coalesce(p_languages, '{}'), p_bio, p_home_area_id, coalesce(p_radius_km, 10))
  on conflict (user_id) do update set skills = excluded.skills, languages = excluded.languages, bio = excluded.bio,
    home_area_id = excluded.home_area_id, radius_km = excluded.radius_km, updated_at = now();
  return jsonb_build_object('ok', true);
end $$;

-- Slice S1. verification_level, stats and the published location are NEVER client inputs. Household => approximate pin forced (H-05, D12).
-- v0.3: the published centre comes from place_centre() on every call (N-01), so it is identical for the profile and every job at that place, and
-- it is recomputed when exposure changes (N-18: household <-> business never leaves an exact point under an 'approx' label).
create function public.upsert_employer_profile(p_business_name text, p_business_type text, p_address_text text, p_lat double precision, p_lng double precision, p_area_id int) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_cfg jsonb := app_private.cfg('location'); v_exact geography; v_approx boolean; v_pub geography;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_business_name is null or char_length(trim(p_business_name)) not between 2 and 80 then raise exception 'INVALID_NAME' using errcode = 'PT422'; end if;
  if p_business_type is null or p_business_type not in ('caterer','restaurant','workshop','shop','farm','event_org','household','other') then
    raise exception 'INVALID_BUSINESS_TYPE' using errcode = 'PT422'; end if;
  if p_lat is null or p_lng is null or not app_private.in_pilot_area(p_lat, p_lng) then raise exception 'OUTSIDE_PILOT_AREA' using errcode = 'PT422'; end if;
  if p_area_id is not null and not exists (select 1 from public.areas where id = p_area_id and is_active) then raise exception 'INVALID_AREA' using errcode = 'PT422'; end if;
  if app_private.screen_text(p_business_name || ' ' || coalesce(p_address_text, ''), 'profile') ->> 'decision' <> 'clear'
     or exists (select 1 from app_private.reserved_names where lower(p_business_name) ~ pattern) then
    return jsonb_build_object('ok', false, 'code', 'TEXT_REJECTED'); end if;
  v_exact := st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography;
  v_approx := (p_business_type = 'household');
  insert into app_private.employer_private(user_id, location, address_text) values (v_uid, v_exact, left(p_address_text, 200))
    on conflict (user_id) do update set location = excluded.location, address_text = excluded.address_text;
  v_pub := case when v_approx then app_private.place_centre(v_exact, (v_cfg ->> 'approx_radius_m')::int, v_uid) else v_exact end;
  insert into public.employer_profiles(user_id, business_name, business_type, area_id, public_location, location_exposure, public_radius_m)
  values (v_uid, left(trim(p_business_name), 80), p_business_type, p_area_id, v_pub, case when v_approx then 'approx' else 'exact' end,
          case when v_approx then (v_cfg ->> 'approx_radius_m')::int else 0 end)
  on conflict (user_id) do update set business_name = excluded.business_name, business_type = excluded.business_type, area_id = excluded.area_id,
    public_location = excluded.public_location, location_exposure = excluded.location_exposure, public_radius_m = excluded.public_radius_m, updated_at = now();
  return jsonb_build_object('ok', true);
end $$;

-- Slice S1. Display name only (photo is deferred, D17). Screened like every profile text.
create function public.update_profile(p_display_name text) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid();
begin
  perform app_private.assert_onboarded(v_uid);
  perform app_private.rate_limit(v_uid, 'update_profile', 20, interval '1 day');
  if p_display_name is null or char_length(trim(p_display_name)) not between 1 and 60 then raise exception 'INVALID_NAME' using errcode = 'PT422'; end if;
  if app_private.screen_text(p_display_name, 'profile') ->> 'decision' <> 'clear'
     or exists (select 1 from app_private.reserved_names where lower(p_display_name) ~ pattern) then
    return jsonb_build_object('ok', false, 'code', 'TEXT_REJECTED'); end if;
  update public.profiles set display_name = left(trim(p_display_name), 60) where id = v_uid;
  return jsonb_build_object('ok', true);
end $$;

-- Slice S1. Switching mode never creates a profile; the client sends the user to upsert_employer_profile when has_employer_profile is false.
create function public.set_active_mode(p_mode app_mode) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid();
begin
  perform app_private.assert_onboarded(v_uid);
  perform app_private.rate_limit(v_uid, 'set_active_mode', 30, interval '1 day');
  update public.profiles set active_mode = p_mode where id = v_uid;
  return jsonb_build_object('ok', true, 'mode', p_mode,
    'has_employer_profile', exists (select 1 from public.employer_profiles where user_id = v_uid),
    'has_seeker_profile', exists (select 1 from public.seeker_profiles where user_id = v_uid));
end $$;

-- ====================== post_job (H-08 allow-list, M-19 time rules, D12 location, D15 posting block, D17 lead times and backups) ======================
create function public.post_job(p_job jsonb, p_client_request_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare
  v_uid uuid := app_private.uid(); v_tier text; v_loc jsonb := app_private.cfg('location'); v_jobs jsonb := app_private.cfg('jobs');
  v_title text; v_desc text; v_start timestamptz; v_end timestamptz; v_lat float; v_lng float; v_needed int; v_backup int; v_cap int;
  v_kind site_kind; v_exact geography; v_pub geography; v_expo text; v_rad int; v_scr jsonb; v_mod moderation_status := 'clear';
  v_cleared timestamptz; v_id uuid; v_old_mod moderation_status; v_emp public.employer_profiles%rowtype; v_lead int; v_hash text; v_now timestamptz := app_private.clock();
begin
  perform app_private.assert_onboarded(v_uid);
  perform app_private.assert_keys(p_job, array['title','description','requirements','category_slug','pay_type','pay_min_inr','pay_max_inr','start_at','end_at',
    'lat','lng','area_id','address_hint','site_kind','needed_count','backup_count','photo_path']);          -- unknown key => PT422 UNKNOWN_FIELD
  select * into v_emp from public.employer_profiles where user_id = v_uid;
  if not found then raise exception 'EMPLOYER_PROFILE_REQUIRED' using errcode = 'PT412'; end if;
  select id, moderation_status into v_id, v_old_mod from public.jobs where employer_id = v_uid and client_request_id = p_client_request_id;          -- idempotent retry
  if found then return jsonb_build_object('ok', true, 'job_id', v_id, 'moderation', case when v_old_mod = 'clear' then 'clear' else 'held' end, 'replayed', true); end if;   -- N-21
  if exists (select 1 from public.compensation_records where employer_id = v_uid and status in ('owed','employer_marked_paid')) then
    raise exception 'COMPENSATION_OWED' using errcode = 'PT403'; end if;                                             -- D15 posting block
  v_tier := app_private.employer_tier(v_uid);
  perform app_private.rate_limit(v_uid, 'post_job', case when v_tier = 'new' then (v_jobs ->> 'new_employer_posts_per_day')::int else (v_jobs ->> 'posts_per_day')::int end, interval '1 day');
  if v_tier = 'new' and (select count(*) from public.jobs where employer_id = v_uid and status in ('open','filled')) >= (v_jobs ->> 'new_employer_active_jobs')::int then
    raise exception 'TOO_MANY_ACTIVE_JOBS' using errcode = 'PT429'; end if;

  if p_job ->> 'title' is null or p_job ->> 'description' is null or p_job ->> 'start_at' is null or p_job ->> 'end_at' is null or p_job ->> 'lat' is null
     or p_job ->> 'lng' is null or p_job ->> 'needed_count' is null or p_job ->> 'category_slug' is null or p_job ->> 'pay_type' is null
     or p_job ->> 'pay_min_inr' is null or p_job ->> 'pay_max_inr' is null or p_job ->> 'site_kind' is null then
    raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  v_title := trim(p_job ->> 'title'); v_desc := trim(p_job ->> 'description');
  v_start := (p_job ->> 'start_at')::timestamptz; v_end := (p_job ->> 'end_at')::timestamptz;
  v_lat := (p_job ->> 'lat')::float; v_lng := (p_job ->> 'lng')::float;
  v_needed := (p_job ->> 'needed_count')::int;
  v_kind := (p_job ->> 'site_kind')::site_kind;
  -- D17: lead time 120 min (new) / 60 min (verified or established)
  v_lead := case when v_tier = 'new' then (v_jobs ->> 'min_lead_minutes_new')::int else (v_jobs ->> 'min_lead_minutes_trusted')::int end;
  if v_start < v_now + make_interval(mins => v_lead) or v_start > v_now + make_interval(days => (v_jobs ->> 'max_horizon_days')::int) then
    raise exception 'START_OUT_OF_RANGE' using errcode = 'PT422'; end if;                                            -- M-19, C-02
  if v_needed not between 1 and 100 then raise exception 'INVALID_COUNTS' using errcode = 'PT422', hint = 'needed_count'; end if;
  -- D17 backups: the SERVER default is 1 only when N >= backup_default_min_needed (3); a defaulted B is trimmed so that N + B never exceeds the cap;
  -- an EXPLICIT B is validated, never silently changed. Cap: new employers new_employer_max_slots (5), others max_slots (100).
  v_cap := case when v_tier = 'new' then (v_jobs ->> 'new_employer_max_slots')::int else (v_jobs ->> 'max_slots')::int end;
  if p_job ->> 'backup_count' is not null then v_backup := (p_job ->> 'backup_count')::int;
  else v_backup := least(case when v_needed >= (v_jobs ->> 'backup_default_min_needed')::int then (v_jobs ->> 'backup_default')::int else 0 end, greatest(0, v_cap - v_needed)); end if;
  if v_backup not between 0 and 20 then raise exception 'INVALID_COUNTS' using errcode = 'PT422', hint = 'backup_count'; end if;
  if v_needed + v_backup > v_cap then raise exception 'NEW_EMPLOYER_LIMIT' using errcode = 'PT422', hint = 'slots:' || v_cap; end if;
  if v_tier = 'new' and v_end - v_start > make_interval(hours => (v_jobs ->> 'new_employer_max_hours')::int) then
    raise exception 'NEW_EMPLOYER_LIMIT' using errcode = 'PT422', hint = 'hours'; end if;
  if not app_private.in_pilot_area(v_lat, v_lng) then raise exception 'OUTSIDE_PILOT_AREA' using errcode = 'PT422'; end if;

  -- text screening: result is RETURNED so the rate event commits and probing is not free (M-03)
  v_scr := app_private.screen_text(v_title || ' ' || v_desc || ' ' || coalesce(p_job ->> 'requirements', ''), 'job');
  if v_scr ->> 'decision' = 'block' then return jsonb_build_object('ok', false, 'moderation', 'blocked', 'code', 'POLICY'); end if;
  if v_scr ->> 'decision' = 'hold' then v_mod := 'held'; end if;
  -- N-02: first-job review. A 'new' employer's jobs are ALL held until a moderator has released one (employer_trust.first_job_cleared_at).
  -- A held first job therefore also holds the second, third... A 'verified' employer (met in person) skips; 'established' implies a cleared job.
  insert into app_private.employer_trust(user_id) values (v_uid) on conflict do nothing;
  select first_job_cleared_at into v_cleared from app_private.employer_trust where user_id = v_uid;
  if v_tier = 'new' and v_cleared is null and coalesce((v_jobs ->> 'first_job_review')::boolean, true) then v_mod := 'held'; end if;

  -- D12 / N-01: exact point stays private; premises of a non-household business may be exact, everything else gets the PER-PLACE published centre
  v_exact := st_setsrid(st_makepoint(v_lng, v_lat), 4326)::geography;
  if v_kind = 'business_premises' and v_emp.business_type <> 'household' then v_expo := 'exact'; v_rad := 0; v_pub := v_exact;
  else v_expo := 'approx'; v_rad := (v_loc ->> 'approx_radius_m')::int; v_pub := app_private.place_centre(v_exact, v_rad, v_uid); end if;
  v_hash := md5(lower(regexp_replace(v_title || v_desc, '\s+', ' ', 'g')));

  insert into public.jobs(employer_id, client_request_id, category_slug, title, description, requirements, pay_type, pay_min_inr, pay_max_inr,
      start_at, end_at, public_location, public_radius_m, location_exposure, site_kind, area_id, needed_count, backup_count, photo_path,
      status, moderation_status, content_hash, published_at)
  values (v_uid, p_client_request_id, p_job ->> 'category_slug', v_title, v_desc, nullif(trim(p_job ->> 'requirements'), ''), (p_job ->> 'pay_type')::pay_type,
      (p_job ->> 'pay_min_inr')::int, (p_job ->> 'pay_max_inr')::int, v_start, v_end, v_pub, v_rad, v_expo, v_kind, (p_job ->> 'area_id')::int,
      v_needed, v_backup, p_job ->> 'photo_path', 'open', v_mod, v_hash, v_now)
  returning id into v_id;
  insert into app_private.job_private(job_id, location, address_hint) values (v_id, v_exact, left(p_job ->> 'address_hint', 200));
  insert into app_private.job_screening(job_id, score, decision, matches) values (v_id, (v_scr ->> 'score')::int, case when v_mod = 'held' then 'hold' else v_scr ->> 'decision' end, v_scr -> 'matches');
  if v_mod = 'held' then perform app_private.enqueue_notification(v_uid, 'job_held', jsonb_build_object('job_id', v_id), 'held:' || v_id); end if;
  return jsonb_build_object('ok', true, 'job_id', v_id, 'moderation', case when v_mod = 'clear' then 'clear' else 'held' end, 'backup_count', v_backup);
end $$;

-- ====================== reminder scheduling (E-03, D17) ======================
-- All due times are ABSOLUTE and the crons use `due <= clock()`, so a late or missed tick still fires once.
--   prompt  = max(now, start - reminders.confirm_prompt_hours_before)     D17: 28 h, so a worker who answers "I cannot come" is still in the EARLY (>= 24 h) window
--   flag    = prompt + min(flag_grace_max_hours (6 h), (start - prompt) / 4), only if it is still >= flag_min_before_start_minutes (30) before start, else none
--   reminder= start - reminder_hours_before (3 h), only if the prompt is earlier than that, else the prompt IS the reminder
-- Late acceptance (lead < 28 h): the prompt fires at acceptance, doubles as the "Yes, I'm coming" button for the new-employer gate (confirm_attendance works at any time).
create function app_private.schedule_application_reminders(p_app uuid) returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare j public.jobs%rowtype; a public.applications%rowtype; v_r jsonb := app_private.cfg('reminders'); v_prompt timestamptz; v_grace interval; v_flag timestamptz;
        v_now timestamptz := app_private.clock();
begin
  select * into a from public.applications where id = p_app;
  select * into j from public.jobs where id = a.job_id;
  v_prompt := greatest(v_now, j.start_at - make_interval(hours => (v_r ->> 'confirm_prompt_hours_before')::int));
  v_grace  := least(make_interval(hours => (v_r ->> 'flag_grace_max_hours')::int), (j.start_at - v_prompt) / 4);
  v_flag   := v_prompt + v_grace;
  if v_flag > j.start_at - make_interval(mins => (v_r ->> 'flag_min_before_start_minutes')::int) then v_flag := null; end if;
  update public.applications set confirm_prompt_due_at = v_prompt, unconfirmed_flag_due_at = v_flag,
         reminder_due_at = case when v_prompt >= j.start_at - make_interval(hours => (v_r ->> 'reminder_hours_before')::int) then null
                                else j.start_at - make_interval(hours => (v_r ->> 'reminder_hours_before')::int) end,
         confirmation_requested_at = null, unconfirmed_flagged_at = null, reminder_sent_at = null, confirmed_at = null
   where id = p_app;
end $$;

-- ====================== reliability (D13, D17) ======================
-- v0.3: (1) the ledger key is (application_id, kind): a re-apply after a confirmed cancel is refused in apply_to_job (ALREADY_WITHDRAWN), so a second cancel
-- of the SAME application cannot happen; (2) if the insert is skipped as a duplicate, the STORED excused flag is returned (never a fabricated one).
create function app_private.record_reliability_event(p_user uuid, p_app uuid, p_job uuid, p_kind reliability_event_kind) returns boolean
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_ex boolean := false; v_cfg jsonb := app_private.cfg('reliability'); v_ret boolean;
begin
  if p_kind in ('early_cancel','late_cancel') then          -- excused once per rolling 30 days; advisory lock stops two parallel cancels both being excused
    perform pg_advisory_xact_lock(hashtextextended('rel:' || p_user::text, 0));
    v_ex := not exists (select 1 from app_private.reliability_events where user_id = p_user and excused and not voided
                         and event_at > app_private.clock() - make_interval(days => (v_cfg ->> 'excuse_window_days')::int));
  end if;
  insert into app_private.reliability_events(user_id, application_id, job_id, kind, excused, event_at)
  values (p_user, p_app, p_job, p_kind, v_ex, app_private.clock()) on conflict (application_id, kind) where not voided do nothing returning excused into v_ret;
  if not found then
    select excused into v_ret from app_private.reliability_events where application_id = p_app and kind = p_kind and not voided limit 1;
  end if;
  perform app_private.mark_dirty(p_user, 'seeker');
  return coalesce(v_ret, false);
end $$;

-- Idempotent recompute from the ledger. Decay: events older than 90 days count half. Score applies only after >=3 scored events. (D17: no swap weight.)
create function app_private.refresh_seeker(p_user uuid) returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare c jsonb := app_private.cfg('reliability'); s record; v_good numeric; v_pen numeric; v_score numeric; v_state reliability_state; v_paused timestamptz;
        v_prev public.reputation%rowtype; v_now timestamptz := app_private.clock();
begin
  select * into v_prev from public.reputation where user_id = p_user and role = 'seeker';
  with e as (select kind, excused, case when event_at < v_now - make_interval(days => (c ->> 'decay_days')::int) then (c ->> 'decay_factor')::numeric else 1 end as w
               from app_private.reliability_events where user_id = p_user and not voided and not disputed)
  select coalesce(sum(w) filter (where kind = 'attended'), 0) as att_w, coalesce(sum(w) filter (where kind = 'backup_credit'), 0) as cred_w,
         coalesce(sum(w) filter (where kind = 'no_show' and not excused), 0) as ns_w, coalesce(sum(w) filter (where kind = 'late_cancel' and not excused), 0) as late_w,
         coalesce(sum(w) filter (where kind = 'early_cancel' and not excused), 0) as early_w,
         count(*) filter (where kind = 'attended') as att, count(*) filter (where kind = 'no_show') as ns,
         count(*) filter (where kind = 'late_cancel') as late, count(*) filter (where kind = 'early_cancel') as early,
         count(*) filter (where kind = 'backup_credit') as cred,
         count(*) filter (where kind <> 'backup_credit' and not excused) as scored into s from e;
  v_good := s.att_w + (c ->> 'credit_backup')::numeric * s.cred_w;
  v_pen  := (c ->> 'w_no_show')::numeric * s.ns_w + (c ->> 'w_late')::numeric * s.late_w + (c ->> 'w_early')::numeric * s.early_w;
  v_score := round((v_good + (c ->> 'prior_good')::numeric) / (v_good + v_pen + (c ->> 'prior_total')::numeric), 3);
  v_paused := v_prev.paused_until;
  -- 7-day pause starts when a NEW negative event pushes a user with >=3 scored events below the pause line (once; no permanent ban)
  if s.scored >= (c ->> 'min_scored')::int and v_score < (c ->> 'pause')::numeric and exists (
       select 1 from app_private.reliability_events where user_id = p_user and not voided and not disputed and kind in ('no_show','late_cancel','early_cancel')
          and not excused and created_at > coalesce(v_prev.refreshed_at, '-infinity')) then
    v_paused := v_now + make_interval(days => (c ->> 'pause_days')::int);
    perform app_private.enqueue_notification(p_user, 'applications_paused', jsonb_build_object('until', v_paused), 'pause:' || p_user || ':' || v_paused::date);
  end if;
  v_state := (case when s.scored < (c ->> 'min_scored')::int then 'normal'
                   when v_paused is not null and v_paused > v_now then 'paused'
                   when v_score < (c ->> 'restrict')::numeric then 'restricted'
                   when v_score < (c ->> 'warn')::numeric then 'warning' else 'normal' end)::reliability_state;
  insert into public.reputation(user_id, role, jobs_attended, no_shows, early_cancels, late_cancels, backups_released, scored_events,
                                reliability, reliability_state, paused_until, refreshed_at)
  values (p_user, 'seeker', s.att, s.ns, s.early, s.late, s.cred, s.scored, v_score, v_state, v_paused, v_now)
  on conflict (user_id, role) do update set jobs_attended = excluded.jobs_attended, no_shows = excluded.no_shows, early_cancels = excluded.early_cancels,
    late_cancels = excluded.late_cancels, backups_released = excluded.backups_released,
    scored_events = excluded.scored_events, reliability = excluded.reliability, reliability_state = excluded.reliability_state,
    paused_until = excluded.paused_until, refreshed_at = excluded.refreshed_at, updated_at = now();
  update public.reputation r set rating_sum = x.sm, rating_count = x.ct from
    (select coalesce(sum(stars), 0) sm, count(*) ct from public.ratings where ratee_id = p_user and direction = 'employer_to_seeker' and visible_at <= v_now) x
   where r.user_id = p_user and r.role = 'seeker';
end $$;


create function app_private.refresh_employer(p_user uuid) returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare e record; v_now timestamptz := app_private.clock(); rs int; rc int;
begin
  select count(*) filter (where status <> 'draft') posted, count(*) filter (where status in ('filled','completed') and filled_at is not null) filled,
         count(*) filter (where status = 'completed') done, count(*) filter (where status = 'completed' and auto_closed) unmarked into e from public.jobs where employer_id = p_user;
  select coalesce(sum(stars), 0), count(*) into rs, rc from public.ratings where ratee_id = p_user and direction = 'seeker_to_employer' and visible_at <= v_now;
  insert into public.reputation(user_id, role, jobs_posted, jobs_filled, jobs_completed, unmarked_jobs, rating_sum, rating_count, refreshed_at,
      cancels_tier1_180d, cancels_tier2_180d, cancels_tier3_180d, unaccepts_180d, paid_eligible, paid_confirmed)
  select p_user, 'employer'::app_mode, e.posted, e.filled, e.done, e.unmarked, rs, rc, v_now,
    count(*) filter (where i.tier = 1 and i.kind = 'job_cancel'), count(*) filter (where i.tier = 2 and i.kind = 'job_cancel'), count(*) filter (where i.tier = 3 and i.kind = 'job_cancel'),
    count(*) filter (where i.kind = 'unaccept'),
    (select count(*) from public.applications a join public.jobs j on j.id = a.job_id where j.employer_id = p_user and a.status = 'attended'),
    (select count(*) from public.applications a join public.jobs j on j.id = a.job_id where j.employer_id = p_user and a.status = 'attended' and a.paid_confirmed_at is not null)
  from (select 1) _ left join app_private.employer_incidents i on i.employer_id = p_user and i.review_status in ('none','upheld') and i.created_at > v_now - interval '180 days'
  on conflict (user_id, role) do update set jobs_posted = excluded.jobs_posted, jobs_filled = excluded.jobs_filled, jobs_completed = excluded.jobs_completed,
    unmarked_jobs = excluded.unmarked_jobs, rating_sum = excluded.rating_sum, rating_count = excluded.rating_count, refreshed_at = excluded.refreshed_at,
    cancels_tier1_180d = excluded.cancels_tier1_180d, cancels_tier2_180d = excluded.cancels_tier2_180d, cancels_tier3_180d = excluded.cancels_tier3_180d,
    unaccepts_180d = excluded.unaccepts_180d, paid_eligible = excluded.paid_eligible, paid_confirmed = excluded.paid_confirmed, updated_at = now();
  update public.employer_profiles set rating_avg = case when rc > 0 then round(rs::numeric / rc, 2) end, rating_count = rc, jobs_completed = e.done where user_id = p_user;
end $$;

-- cron: drain the dirty queue in user_id order, SKIP LOCKED (M-02). Runs every minute; never inside a user-facing txn.
create function app_private.refresh_dirty() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0;
begin
  for r in select user_id, role from app_private.reputation_dirty order by user_id, role limit 500 for update skip locked loop
    if r.role = 'seeker' then perform app_private.refresh_seeker(r.user_id); else perform app_private.refresh_employer(r.user_id); end if;
    delete from app_private.reputation_dirty where user_id = r.user_id and role = r.role; n := n + 1;
  end loop;
  return n;
end $$;

-- D13 enforcement. restricted: 1 active booking, nothing starting within 24h. paused: no applying/accepting. Returns a reason or null.
create function app_private.seeker_booking_block(p_seeker uuid, p_job_start timestamptz) returns text language plpgsql stable security definer set search_path = public, pg_temp as $$
declare r public.reputation%rowtype;
begin
  select * into r from public.reputation where user_id = p_seeker and role = 'seeker';
  if not found then return null; end if;
  if r.reliability_state = 'paused' and r.paused_until > app_private.clock() then return 'APPLICATIONS_PAUSED'; end if;
  if r.reliability_state = 'restricted' then
    if p_job_start < app_private.clock() + interval '24 hours' then return 'RESTRICTED_SHORT_NOTICE'; end if;
    if exists (select 1 from public.applications a join public.jobs j on j.id = a.job_id
                where a.seeker_id = p_seeker and a.status = 'accepted' and j.start_at > app_private.clock()) then return 'RESTRICTED_ONE_BOOKING'; end if;
  end if;
  return null;
end $$;

-- ====================== apply / decide / promote / withdraw ======================
-- v0.3 (D-2): re-applying after a CONFIRMED cancel (cancel_kind set) raises ALREADY_WITHDRAWN: the cancel is final for that job. This keeps the
-- penalty un-launderable and can never violate applications_cancel_kind_only_withdrawn. Re-apply after withdrawing a pending/backup/free-withdrawn
-- application (cancel_kind null) stays allowed up to apply_max_reapply total applications.
create function public.apply_to_job(p_job_id uuid, p_message text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_job public.jobs%rowtype; v_app public.applications%rowtype; v_block text; v_lim jsonb := app_private.cfg('limits');
begin
  perform app_private.assert_onboarded(v_uid);
  perform app_private.rate_limit(v_uid, 'apply', (v_lim ->> 'apply_per_day')::int, interval '1 day');
  if not exists (select 1 from public.seeker_profiles where user_id = v_uid) then raise exception 'SEEKER_PROFILE_REQUIRED' using errcode = 'PT412'; end if;
  select * into v_job from public.jobs where id = p_job_id for key share;                                         -- L-09: no multixact churn on hot jobs
  -- M-04: blocked, held, removed, inactive employer, own job all look like "not found"
  if not found or v_job.moderation_status <> 'clear' or not app_private.is_active_user(v_job.employer_id)
     or app_private.is_blocked_either(v_uid, v_job.employer_id) then raise exception 'JOB_NOT_FOUND' using errcode = 'PT404'; end if;
  if v_job.employer_id = v_uid then raise exception 'OWN_JOB' using errcode = 'PT403'; end if;
  if v_job.start_at <= app_private.clock() then raise exception 'JOB_STARTED' using errcode = 'PT409'; end if;
  -- E-01: a FILLED job stays applicable while a standby slot is free, until start. This is what makes D9 work in a low-volume pilot.
  if v_job.status = 'filled' and v_job.backup_filled >= v_job.backup_count then raise exception 'JOB_FULL' using errcode = 'PT409'; end if;
  if v_job.status not in ('open','filled') then raise exception 'JOB_NOT_OPEN' using errcode = 'PT409'; end if;
  v_block := app_private.seeker_booking_block(v_uid, v_job.start_at);                                              -- D13
  if v_block is not null then raise exception '%', v_block using errcode = 'PT403'; end if;
  if app_private.screen_text(p_message, 'profile') ->> 'decision' <> 'clear' then return jsonb_build_object('ok', false, 'code', 'MESSAGE_REJECTED'); end if;
  if (select count(*) from public.applications a join public.jobs j on j.id = a.job_id where a.seeker_id = v_uid and a.status = 'pending' and j.status in ('open','filled'))
       >= (v_lim ->> 'apply_pending_max')::int then
    raise exception 'TOO_MANY_PENDING' using errcode = 'PT429'; end if;
  select * into v_app from public.applications where job_id = p_job_id and seeker_id = v_uid for update;
  if found then
    if v_app.status <> 'withdrawn' then raise exception 'ALREADY_APPLIED' using errcode = 'PT409'; end if;
    if v_app.cancel_kind is not null then raise exception 'ALREADY_WITHDRAWN' using errcode = 'PT409'; end if;     -- D-2: a confirmed cancel is final for this job
    if v_app.apply_count >= (v_lim ->> 'apply_max_reapply')::int then raise exception 'APPLY_LIMIT' using errcode = 'PT409'; end if;
    update public.applications set status = 'pending', message = left(p_message, 280), applied_at = app_private.clock(), apply_count = apply_count + 1, decision_reason = null
     where id = v_app.id returning * into v_app;
  else
    begin
      insert into public.applications(job_id, seeker_id, message) values (p_job_id, v_uid, left(p_message, 280)) returning * into v_app;
    exception when unique_violation then raise exception 'ALREADY_APPLIED' using errcode = 'PT409'; end;
  end if;
  perform app_private.enqueue_notification(v_job.employer_id, 'application_received', jsonb_build_object('job_id', p_job_id, 'application_id', v_app.id), 'apply:' || v_app.id || ':' || v_app.apply_count);
  return jsonb_build_object('ok', true, 'application_id', v_app.id, 'standby_only', v_job.status = 'filled');
end $$;


create function public.decide_application(p_application_id uuid, p_decision text) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_job_id uuid; v_job public.jobs%rowtype; v_app public.applications%rowtype; v_out text; v_block text;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_decision not in ('accept','reject') then raise exception 'INVALID_DECISION' using errcode = 'PT422'; end if;
  select job_id into v_job_id from public.applications where id = p_application_id;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_job from public.jobs where id = v_job_id for update;                                          -- lock order: job first
  if v_job.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_app from public.applications where id = p_application_id for update;
  if v_app.status <> 'pending' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  if app_private.is_blocked_either(v_uid, v_app.seeker_id) then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;     -- M-04

  if p_decision = 'reject' then
    update public.applications set status = 'rejected', decided_at = app_private.clock(), decision_reason = 'employer' where id = v_app.id;
    perform app_private.enqueue_notification(v_app.seeker_id, 'application_rejected', jsonb_build_object('job_id', v_job.id, 'application_id', v_app.id), 'rej:' || v_app.id);
    v_out := 'rejected';
  else
    -- C-02: no accepting (and therefore no contact reveal) on a held/removed job or for an inactive seeker
    if v_job.moderation_status <> 'clear' then raise exception 'JOB_UNDER_REVIEW' using errcode = 'PT403'; end if;
    if v_job.status not in ('open','filled') then raise exception 'JOB_NOT_OPEN' using errcode = 'PT409'; end if;
    if v_job.start_at <= app_private.clock() then raise exception 'JOB_STARTED' using errcode = 'PT409'; end if;
    if not app_private.is_active_user(v_app.seeker_id) then raise exception 'SEEKER_UNAVAILABLE' using errcode = 'PT409'; end if;
    v_block := app_private.seeker_booking_block(v_app.seeker_id, v_job.start_at);                                -- D13 (generic code to the employer)
    if v_block is not null then raise exception 'SEEKER_UNAVAILABLE' using errcode = 'PT409'; end if;
    perform pg_advisory_xact_lock(hashtextextended('seeker:' || v_app.seeker_id::text, 0));                      -- M-02: avoid cross-job exclusion deadlock
    if v_job.confirmed_count < v_job.needed_count then
      begin
        update public.applications set status = 'accepted', decided_at = app_private.clock(), decision_reason = 'employer',
               accepted_period = tstzrange(v_job.start_at, v_job.end_at, '[)') where id = v_app.id;
      exception when exclusion_violation then raise exception 'SEEKER_UNAVAILABLE' using errcode = 'PT409'; end;
      update public.jobs set confirmed_count = confirmed_count + 1,
             status = case when confirmed_count + 1 >= needed_count then 'filled' else status end,
             filled_at = case when confirmed_count + 1 >= needed_count then app_private.clock() else filled_at end where id = v_job.id returning * into v_job;
      perform app_private.schedule_application_reminders(v_app.id);
      perform app_private.enqueue_notification(v_app.seeker_id, 'application_accepted', jsonb_build_object('job_id', v_job.id, 'application_id', v_app.id), 'acc:' || v_app.id);
      v_out := 'confirmed';
    elsif v_job.backup_filled < v_job.backup_count then
      update public.applications set status = 'backup', backup_at = app_private.clock(), decided_at = app_private.clock(), decision_reason = 'employer' where id = v_app.id;
      update public.jobs set backup_filled = backup_filled + 1 where id = v_job.id returning * into v_job;
      perform app_private.enqueue_notification(v_app.seeker_id, 'application_backup', jsonb_build_object('job_id', v_job.id, 'application_id', v_app.id), 'bk:' || v_app.id);
      v_out := 'backup';
    else raise exception 'JOB_FULL' using errcode = 'PT409'; end if;
  end if;
  return jsonb_build_object('application_id', v_app.id, 'outcome', v_out, 'job_id', v_job.id, 'job_status', v_job.status,
    'confirmed_count', v_job.confirmed_count, 'spots_left', v_job.needed_count - v_job.confirmed_count, 'backup_spots_left', v_job.backup_count - v_job.backup_filled);
end $$;

-- Internal. Caller holds FOR UPDATE on the job row. Skips backups that are blocked, inactive, restricted/paused, or double-booked (try-lock, M-02).
-- v0.3: p_exclude lets unaccept_worker('unconfirmed') move the swapped-out worker to Standby without that worker being promoted straight back.
create function app_private.promote_next_backup(p_job_id uuid, p_preferred uuid default null, p_exclude uuid default null) returns uuid
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_job public.jobs%rowtype; b record; v_promoted uuid; v_seeker uuid;
begin
  select * into v_job from public.jobs where id = p_job_id;
  if v_job.status not in ('open','filled') or v_job.confirmed_count >= v_job.needed_count or v_job.start_at <= app_private.clock() or v_job.moderation_status <> 'clear' then return null; end if;
  for b in select id, seeker_id from public.applications where job_id = p_job_id and status = 'backup' and (p_exclude is null or id <> p_exclude)
            order by (id = p_preferred) desc, backup_at, id loop
    if app_private.is_blocked_either(v_job.employer_id, b.seeker_id) or not app_private.is_active_user(b.seeker_id)
       or app_private.seeker_booking_block(b.seeker_id, v_job.start_at) is not null
       or not pg_try_advisory_xact_lock(hashtextextended('seeker:' || b.seeker_id::text, 0)) then continue; end if;
    begin
      update public.applications set status = 'accepted', promoted_at = app_private.clock(), decided_at = app_private.clock(), decision_reason = 'backup_promoted',
             accepted_period = tstzrange(v_job.start_at, v_job.end_at, '[)') where id = b.id;
      v_promoted := b.id; v_seeker := b.seeker_id; exit;
    exception when exclusion_violation then continue; end;
  end loop;
  if v_promoted is not null then
    update public.jobs set confirmed_count = confirmed_count + 1, backup_filled = backup_filled - 1,
           status = case when confirmed_count + 1 >= needed_count then 'filled' else status end,
           filled_at = case when confirmed_count + 1 >= needed_count then coalesce(filled_at, app_private.clock()) else filled_at end where id = p_job_id;
    perform app_private.schedule_application_reminders(v_promoted);
    perform app_private.enqueue_notification(v_seeker, 'backup_promoted', jsonb_build_object('job_id', p_job_id, 'application_id', v_promoted), 'prom:' || v_promoted);
  end if;
  return v_promoted;
end $$;

-- Worker cancel (D6, D13, D17). Early >= reliability.late_cancel_hours (24) before start, late below it. Excused once per 30 days (early or late).
-- D17 / N-11 / UX K17: withdrawing within reliability.free_withdraw_hours (2) of being accepted or promoted is penalty-free and leaves no cancel_kind.
create function public.withdraw_application(p_application_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_job_id uuid; v_job public.jobs%rowtype; v_app public.applications%rowtype; v_kind text; v_promoted uuid; v_excused boolean := false;
        v_free boolean := false; v_rel jsonb := app_private.cfg('reliability'); v_now timestamptz := app_private.clock();
begin
  perform app_private.assert_onboarded(v_uid);
  select job_id into v_job_id from public.applications where id = p_application_id and seeker_id = v_uid;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_job from public.jobs where id = v_job_id for update;
  select * into v_app from public.applications where id = p_application_id for update;
  if v_app.status = 'pending' then update public.applications set status = 'withdrawn' where id = v_app.id;
  elsif v_app.status = 'backup' then
    update public.applications set status = 'withdrawn' where id = v_app.id;
    update public.jobs set backup_filled = backup_filled - 1 where id = v_job.id;                                  -- never penalised
  elsif v_app.status = 'accepted' and v_job.status in ('open','filled') and v_job.start_at > v_now then
    v_kind := case when v_job.start_at - v_now < make_interval(hours => (v_rel ->> 'late_cancel_hours')::int) then 'late' else 'early' end;
    v_free := greatest(coalesce(v_app.promoted_at, '-infinity'), coalesce(v_app.decided_at, '-infinity')) > v_now - make_interval(hours => (v_rel ->> 'free_withdraw_hours')::int);
    update public.applications set status = 'withdrawn', accepted_period = null, cancel_kind = case when v_free then null else v_kind end where id = v_app.id;   -- contact revoked (status)
    update public.jobs set confirmed_count = confirmed_count - 1 where id = v_job.id;
    if not v_free then v_excused := app_private.record_reliability_event(v_uid, v_app.id, v_job.id, (v_kind || '_cancel')::reliability_event_kind); end if;
    v_promoted := app_private.promote_next_backup(v_job.id);
    update public.jobs set status = 'open', filled_at = null where id = v_job.id and status = 'filled' and confirmed_count < needed_count;
    perform app_private.enqueue_notification(v_job.employer_id, 'application_withdrawn', jsonb_build_object('job_id', v_job.id, 'application_id', v_app.id,
      'kind', v_kind, 'replaced_by_application_id', v_promoted), 'wd:' || v_app.id);
  else raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  return jsonb_build_object('application_id', v_app.id, 'status', 'withdrawn', 'cancel_kind', case when v_free then null else v_kind end, 'free', v_free,
                            'excused', v_excused, 'backup_promoted', v_promoted is not null);
end $$;


-- ====================== employer-side cancellation tiers, un-accept, rescue (D15) ======================
create function app_private.comp_amount(j public.jobs, p_tier int) returns int language sql stable as $$
  select least((app_private.cfg('cancel_tiers') ->> 'cap_inr')::int,
    round((case j.pay_type when 'per_hour' then j.pay_min_inr * least(8, ceil(extract(epoch from (j.end_at - j.start_at)) / 3600)) else j.pay_min_inr end)
          * (case p_tier when 2 then (app_private.cfg('cancel_tiers') ->> 'pct2')::numeric else (app_private.cfg('cancel_tiers') ->> 'pct3')::numeric end) / 100))::int $$;

create function app_private.cancel_tier(p_hours numeric) returns int language sql stable as $$
  select case when p_hours >= (app_private.cfg('cancel_tiers') ->> 'tier1_hours')::numeric then 0
              when p_hours >= (app_private.cfg('cancel_tiers') ->> 'tier2_hours')::numeric then 1
              when p_hours >= (app_private.cfg('cancel_tiers') ->> 'tier3_hours')::numeric then 2 else 3 end $$;

-- Same-day rescue (D15, D17: trigger = ANY employer cancel or un-accept under 24 h before start, i.e. tier >= 1).
-- Jobs the worker could still take on the SAME IST day as the cancelled job. Used for the push and the feed boost.
-- v0.3: (D-6) the source job is excluded; (N-15) only jobs of verified/established employers, or of an employer who already has a released (cleared) job, qualify.
create function app_private.rescue_job_eligible(p_employer uuid) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select app_private.employer_tier(p_employer) <> 'new'
      or exists (select 1 from app_private.employer_trust t where t.user_id = p_employer and t.first_job_cleared_at is not null) $$;
-- Invoker-feed variant (N-15, N-20): same rule, safe to expose, reveals only a boolean about a public storefront.
create function app_private.rescue_boost_ok(p_employer uuid) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select app_private.rescue_job_eligible(p_employer) $$;
grant execute on function app_private.rescue_boost_ok(uuid) to authenticated;

create function app_private.find_rescue_jobs(p_worker uuid, p_day date, p_exclude_job uuid default null) returns table (job_id uuid)
language sql stable security definer set search_path = public, extensions, pg_temp as $$
  select j.id from public.jobs j
   where j.status = 'open' and j.moderation_status = 'clear' and j.confirmed_count < j.needed_count
     and j.id is distinct from p_exclude_job
     and j.start_at > app_private.clock() + make_interval(mins => (app_private.cfg('rescue') ->> 'min_lead_minutes')::int)
     and (j.start_at at time zone 'Asia/Kolkata')::date = p_day
     and app_private.is_active_user(j.employer_id) and not app_private.is_blocked_either(j.employer_id, p_worker)
     and app_private.rescue_job_eligible(j.employer_id)
     and not exists (select 1 from public.applications a where a.seeker_id = p_worker and a.status in ('accepted','attended','no_show')
                      and a.accepted_period && tstzrange(j.start_at, j.end_at, '[)'))
     and st_dwithin(j.public_location, coalesce((select pp.approx_location from app_private.profile_private pp where pp.user_id = p_worker),
                                                (select ar.centroid from public.seeker_profiles sp join public.areas ar on ar.id = sp.home_area_id where sp.user_id = p_worker)),
                    greatest((app_private.cfg('rescue') ->> 'radius_m')::int, coalesce((select sp.radius_km * 1000 from public.seeker_profiles sp where sp.user_id = p_worker), 0)))
   order by j.start_at limit (app_private.cfg('rescue') ->> 'max_jobs')::int $$;

-- Call AFTER the source job/application rows have been updated (D-6). Pushes only when the count is not zero (ARCH 4.5).
create function app_private.start_rescue(p_worker uuid, p_source_job uuid, p_start timestamptz) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_day date := (p_start at time zone 'Asia/Kolkata')::date; v_n int;
begin
  select count(*) into v_n from app_private.find_rescue_jobs(p_worker, v_day, p_source_job);
  insert into app_private.rescue_windows(user_id, ist_day, source_job_id, expires_at)
  values (p_worker, v_day, p_source_job, ((v_day + 1)::timestamp at time zone 'Asia/Kolkata')) on conflict (user_id, ist_day) do nothing;   -- boosts the feed for that day
  if v_n > 0 then perform app_private.enqueue_notification(p_worker, 'same_day_rescue', jsonb_build_object('count', v_n, 'day', v_day), 'rescue:' || p_worker || ':' || p_source_job); end if;
end $$;

-- D15 / D17. v0.3: (D-1) comp status cast; (D-6) rescue is started after the job row is cancelled; (N-16) the free-text note is screened.
create function public.cancel_job(p_job_id uuid, p_reason_code text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_job public.jobs%rowtype; v_hours numeric; v_tier int := 0; v_emerg boolean := false; v_amt int := 0;
        v_cfg jsonb := app_private.cfg('cancel_tiers'); w record; v_now timestamptz := app_private.clock(); v_rescue uuid[] := '{}'; v_w uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_reason_code not in ('no_longer_needed','weather','venue_unavailable','found_worker_elsewhere','emergency_family','emergency_medical','other') then
    raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  if p_note is not null and app_private.screen_text(p_note, 'profile') ->> 'decision' <> 'clear' then
    return jsonb_build_object('ok', false, 'code', 'TEXT_REJECTED'); end if;                                    -- N-16: applicants can read cancel_reason
  select * into v_job from public.jobs where id = p_job_id for update;
  if not found or v_job.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_job.status not in ('draft','open','filled') or (v_job.status <> 'draft' and v_job.start_at <= v_now) then
    raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;                                             -- after start: complete_job or report
  perform 1 from public.applications where job_id = p_job_id order by id for update;
  v_hours := extract(epoch from (v_job.start_at - v_now)) / 3600.0;
  if v_job.confirmed_count > 0 then v_tier := app_private.cancel_tier(v_hours); end if;
  if v_tier > 0 then
    v_emerg := p_reason_code like 'emergency_%' and (select count(*) from app_private.employer_incidents where employer_id = v_uid and emergency_claimed
                  and created_at > now() - interval '90 days') < (v_cfg ->> 'emergency_claims_per_90d')::int;
    insert into app_private.employer_incidents(employer_id, job_id, kind, hours_before, tier, emergency_claimed, review_status)
    values (v_uid, p_job_id, 'job_cancel', round(v_hours, 2), v_tier, v_emerg, case when v_emerg then 'pending' else 'none' end);
    if v_tier >= 2 then
      v_amt := app_private.comp_amount(v_job, v_tier);
      insert into public.compensation_records(job_id, application_id, employer_id, worker_id, tier, amount_inr, status)
      select p_job_id, a.id, v_uid, a.seeker_id, v_tier, v_amt, (case when v_emerg then 'flagged_review' else 'owed' end)::comp_status      -- D-1: explicit enum cast
        from public.applications a where a.job_id = p_job_id and a.status = 'accepted';
    end if;
  end if;
  -- H-03: release EVERY holder of the booked window so a cancelled job can never block a worker (no penalty to workers or backups)
  for w in select id, seeker_id, status from public.applications where job_id = p_job_id and status in ('accepted','backup','pending') order by id loop
    if w.status = 'pending' then update public.applications set status = 'rejected', decision_reason = 'job_closed', decided_at = app_private.clock() where id = w.id;
    else update public.applications set status = 'job_cancelled', accepted_period = null, decided_at = app_private.clock() where id = w.id; end if;
    perform app_private.enqueue_notification(w.seeker_id, 'job_cancelled', jsonb_build_object('job_id', p_job_id, 'tier', v_tier,
      'compensation_inr', case when w.status = 'accepted' and v_tier >= 2 and not v_emerg then v_amt else 0 end, 'under_review', v_emerg), 'jc:' || w.id);
    if w.status = 'accepted' and v_tier >= 1 then v_rescue := v_rescue || w.seeker_id; end if;
  end loop;
  update public.jobs set status = 'cancelled', cancelled_at = app_private.clock(), cancel_reason_code = p_reason_code, cancel_reason = left(p_note, 300), cancel_tier = v_tier,
         confirmed_count = 0, backup_filled = 0 where id = p_job_id;
  foreach v_w in array v_rescue loop perform app_private.start_rescue(v_w, p_job_id, v_job.start_at); end loop;     -- D15 same-day rescue, AFTER the cancel (D-6)
  perform app_private.mark_dirty(v_uid, 'employer');
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_uid, 'user', 'cancel_job', 'job', p_job_id::text, jsonb_build_object('tier', v_tier, 'reason', p_reason_code, 'emergency_claimed', v_emerg));
  return jsonb_build_object('status', 'cancelled', 'tier', v_tier, 'compensation_per_worker_inr', case when v_emerg then 0 else v_amt end, 'under_review', v_emerg);
end $$;

-- Employer un-accepts a CONFIRMED worker (D15, D17). Allowed any time before start.
--  * Ordinary reasons: the worker is released with NO reliability penalty; the first eligible backup is promoted; the employer record counts an 'unaccept'
--    incident at the tier by time-to-start (24/8/2 h) and compensation applies at tiers 2 and 3 (cancel_tiers.unaccept_compensation); the worker gets the rescue push.
--  * reason 'unconfirmed' (worker flagged unconfirmed and still unconfirmed): the worker goes to STANDBY (status 'backup', last in the queue) with NO penalty,
--    NO compensation and NO rescue flag; a backup must be promotable or the call fails (NO_BACKUP_AVAILABLE). N-14: the "Still coming?" prompt must not have
--    failed to deliver, and an employer incident (no compensation) is logged when this happens under 2 h before start.
create function public.unaccept_worker(p_application_id uuid, p_reason text, p_preferred_backup uuid default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_job_id uuid; v_job public.jobs%rowtype; v_app public.applications%rowtype; v_hours numeric; v_tier int := 0; v_promoted uuid; v_amt int := 0;
        v_cfg jsonb := app_private.cfg('cancel_tiers'); v_now timestamptz := app_private.clock();
begin
  perform app_private.assert_onboarded(v_uid);
  if p_reason not in ('unconfirmed','found_other_worker','schedule_change','worker_concern','other') then raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  select job_id into v_job_id from public.applications where id = p_application_id;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_job from public.jobs where id = v_job_id for update;
  if v_job.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_app from public.applications where id = p_application_id for update;
  if v_app.status <> 'accepted' or v_job.start_at <= v_now then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  v_hours := extract(epoch from (v_job.start_at - v_now)) / 3600.0; v_tier := app_private.cancel_tier(v_hours);

  if p_reason = 'unconfirmed' then
    if v_app.unconfirmed_flagged_at is null or v_app.confirmed_at is not null then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
    if exists (select 1 from public.notifications n where n.user_id = v_app.seeker_id and n.dedupe_key = 'confirm:' || v_app.id and n.push = 'failed' and n.read_at is null) then
      raise exception 'PROMPT_NOT_DELIVERED' using errcode = 'PT409'; end if;                                   -- N-14
    if v_job.backup_filled < 1 then raise exception 'NO_BACKUP_AVAILABLE' using errcode = 'PT409'; end if;
    -- 1) worker becomes a standby row now (counters untouched yet); 2) free the confirmed slot; 3) promote someone else; 4) re-count the standby slot
    update public.applications set status = 'backup', accepted_period = null, backup_at = v_now, decided_at = v_now, decision_reason = 'swapped_unconfirmed',
           confirm_prompt_due_at = null, unconfirmed_flag_due_at = null, reminder_due_at = null, confirmation_requested_at = null, unconfirmed_flagged_at = null,
           reminder_sent_at = null, confirmed_at = null where id = v_app.id;
    update public.jobs set confirmed_count = confirmed_count - 1 where id = v_job.id;
    v_promoted := app_private.promote_next_backup(v_job.id, p_preferred_backup, v_app.id);
    if v_promoted is null then raise exception 'NO_BACKUP_AVAILABLE' using errcode = 'PT409'; end if;          -- rolls the whole swap back
    update public.jobs set backup_filled = backup_filled + 1 where id = v_job.id;
    if v_tier = 3 then
      insert into app_private.employer_incidents(employer_id, job_id, application_id, kind, hours_before, tier) values (v_uid, v_job.id, v_app.id, 'unaccept', round(v_hours, 2), 3);
      perform app_private.mark_dirty(v_uid, 'employer');
    end if;
    perform app_private.enqueue_notification(v_app.seeker_id, 'application_backup', jsonb_build_object('job_id', v_job.id, 'application_id', v_app.id, 'reason', 'unconfirmed_swap'), 'swap:' || v_app.id);
  else
    update public.applications set status = 'released', accepted_period = null, decided_at = v_now, decision_reason = 'employer_unaccepted' where id = v_app.id;
    update public.jobs set confirmed_count = confirmed_count - 1 where id = v_job.id;
    if v_tier > 0 then
      insert into app_private.employer_incidents(employer_id, job_id, application_id, kind, hours_before, tier) values (v_uid, v_job.id, v_app.id, 'unaccept', round(v_hours, 2), v_tier);
      if v_tier >= 2 and coalesce((v_cfg ->> 'unaccept_compensation')::boolean, false) then
        v_amt := app_private.comp_amount(v_job, v_tier);
        insert into public.compensation_records(job_id, application_id, employer_id, worker_id, tier, amount_inr) values (v_job.id, v_app.id, v_uid, v_app.seeker_id, v_tier, v_amt);
      end if;
    end if;
    v_promoted := app_private.promote_next_backup(v_job.id, p_preferred_backup);
    update public.jobs set status = 'open', filled_at = null where id = v_job.id and status = 'filled' and confirmed_count < needed_count;
    if v_tier > 0 then perform app_private.start_rescue(v_app.seeker_id, v_job.id, v_job.start_at); perform app_private.mark_dirty(v_uid, 'employer'); end if;   -- after the row updates (D-6)
    perform app_private.enqueue_notification(v_app.seeker_id, 'worker_unaccepted', jsonb_build_object('job_id', v_job.id, 'application_id', v_app.id, 'compensation_inr', v_amt), 'unacc:' || v_app.id);
  end if;
  return jsonb_build_object('released_application_id', v_app.id, 'worker_status', case when p_reason = 'unconfirmed' then 'backup' else 'released' end,
                            'promoted_application_id', v_promoted, 'tier', v_tier, 'compensation_inr', v_amt);
end $$;


-- Compensation lifecycle (D15). Posting stays blocked until every 'owed' / 'employer_marked_paid' record is 'received' or 'waived'.
create function public.employer_mark_compensation_paid(p_record_id uuid) returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_w uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  update public.compensation_records set status = 'employer_marked_paid', employer_marked_paid_at = app_private.clock(), updated_at = now()
   where id = p_record_id and employer_id = v_uid and status = 'owed' returning worker_id into v_w;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  perform app_private.enqueue_notification(v_w, 'compensation_paid_prompt', jsonb_build_object('record_id', p_record_id), 'cpp:' || p_record_id);
  return jsonb_build_object('status', 'employer_marked_paid');
end $$;

create function public.confirm_compensation_received(p_record_id uuid) returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_e uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  update public.compensation_records set status = 'received', worker_confirmed_at = app_private.clock(), settled_at = app_private.clock(), updated_at = now()
   where id = p_record_id and worker_id = v_uid and status in ('owed','employer_marked_paid') returning employer_id into v_e;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  perform app_private.enqueue_notification(v_e, 'compensation_received', jsonb_build_object('record_id', p_record_id), 'cr:' || p_record_id);
  return jsonb_build_object('status', 'received');
end $$;
create function public.waive_compensation(p_record_id uuid) returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid();
begin
  perform app_private.assert_onboarded(v_uid);
  update public.compensation_records set status = 'waived', settled_at = app_private.clock(), updated_at = now()
   where id = p_record_id and worker_id = v_uid and status in ('owed','employer_marked_paid');
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  return jsonb_build_object('status', 'waived');
end $$;

-- D17 / N-08: an unanswered "I received it" auto-settles compensation.auto_settle_days (7) after the employer marked it paid. Cron: hourly.
-- Contact for the pair ends at settlement or compensation.contact_days (7) after the record was created, whichever is first (get_contact).
-- (Deferred to the admin queue, S8: 'owed' records older than 30 days; per-employer cap of compensation per 30 days.)
create function app_private.auto_settle_compensation() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0; v_days int := (app_private.cfg('compensation') ->> 'auto_settle_days')::int;
begin
  for r in update public.compensation_records set status = 'received', auto_settled = true, settled_at = app_private.clock(), updated_at = now()
            where status = 'employer_marked_paid' and employer_marked_paid_at < app_private.clock() - make_interval(days => v_days)
            returning id, employer_id, worker_id loop
    perform app_private.enqueue_notification(r.employer_id, 'compensation_received', jsonb_build_object('record_id', r.id, 'auto', true), 'crauto:' || r.id || ':e');
    perform app_private.enqueue_notification(r.worker_id, 'compensation_received', jsonb_build_object('record_id', r.id, 'auto', true), 'crauto:' || r.id || ':w');
    n := n + 1;
  end loop;
  return n;
end $$;


-- ====================== attendance, completion, contact, location ======================
create function public.confirm_attendance(p_application_id uuid) returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_start timestamptz;
begin
  perform app_private.assert_onboarded(v_uid);
  select j.start_at into v_start from public.applications a join public.jobs j on j.id = a.job_id
   where a.id = p_application_id and a.seeker_id = v_uid and a.status = 'accepted' and j.status in ('open','filled') and j.moderation_status = 'clear';
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_start <= app_private.clock() then raise exception 'JOB_STARTED' using errcode = 'PT409'; end if;
  update public.applications set confirmed_at = coalesce(confirmed_at, app_private.clock()) where id = p_application_id;
  return jsonb_build_object('application_id', p_application_id, 'confirmed', true);
end $$;

create function public.complete_job(p_job_id uuid, p_attendance jsonb) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_job public.jobs%rowtype; r record; v_missing int;
begin
  perform app_private.assert_onboarded(v_uid);
  if jsonb_typeof(p_attendance) <> 'array' or jsonb_array_length(p_attendance) > 200 then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;   -- L-10
  select * into v_job from public.jobs where id = p_job_id for update;
  if not found or v_job.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_job.status not in ('open','filled') or v_job.confirmed_count < 1 or v_job.moderation_status <> 'clear' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  if app_private.clock() < v_job.end_at then raise exception 'NOT_ENDED' using errcode = 'PT409'; end if;                  -- C-02: not before the end
  perform 1 from public.applications where job_id = p_job_id order by id for update;
  select count(*) into v_missing from public.applications a where a.job_id = p_job_id and a.status = 'accepted'
     and not exists (select 1 from jsonb_to_recordset(p_attendance) x(application_id uuid, attended boolean) where x.application_id = a.id);
  if v_missing > 0 then raise exception 'ATTENDANCE_INCOMPLETE' using errcode = 'PT422'; end if;
  for r in select x.application_id, x.attended from jsonb_to_recordset(p_attendance) x(application_id uuid, attended boolean) order by x.application_id loop
    -- E-02: accepted_period is KEPT for attended AND no_show (see applications_period_when_booked), so this UPDATE cannot violate the CHECK
    update public.applications set status = case when r.attended then 'attended'::application_status else 'no_show' end, attendance_marked_at = app_private.clock()
     where id = r.application_id and job_id = p_job_id and status = 'accepted';
    if found then perform app_private.record_reliability_event(a.seeker_id, a.id, p_job_id, case when r.attended then 'attended' else 'no_show' end::reliability_event_kind)
                    from public.applications a where a.id = r.application_id; end if;
  end loop;
  update public.applications set status = 'rejected', decision_reason = 'job_closed', decided_at = app_private.clock() where job_id = p_job_id and status = 'pending';
  update public.applications set status = 'released', decision_reason = 'unused_backup', decided_at = app_private.clock() where job_id = p_job_id and status = 'backup';
  update public.jobs set status = 'completed', completed_at = app_private.clock(), backup_filled = 0 where id = p_job_id;
  perform app_private.enqueue_notification(a.seeker_id, 'rate_prompt', jsonb_build_object('job_id', p_job_id, 'application_id', a.id), 'rate:' || a.id) from public.applications a where a.job_id = p_job_id and a.status = 'attended';
  perform app_private.enqueue_notification(a.seeker_id, 'paid_prompt', jsonb_build_object('job_id', p_job_id, 'application_id', a.id), 'paid:' || a.id) from public.applications a where a.job_id = p_job_id and a.status = 'attended';
  perform app_private.enqueue_notification(v_uid, 'rate_prompt', jsonb_build_object('job_id', p_job_id), 'rate:emp:' || p_job_id);
  perform app_private.mark_dirty(v_uid, 'employer');
  return jsonb_build_object('job_id', p_job_id, 'status', 'completed');
end $$;

-- Correction within lifecycle.correction_hours (48) of the FIRST marking. Period is retained, so the flip needs no exclusion re-check (E-02).
-- N-09: attendance_marked_at is NOT reset on a flip (the window cannot be slid by flipping); no flip once a rating on the application is visible;
-- flipping to attended clears a dispute that is now moot.
create function public.mark_attendance(p_application_id uuid, p_attended boolean) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_a public.applications%rowtype; v_j public.jobs%rowtype; v_now timestamptz := app_private.clock();
begin
  perform app_private.assert_onboarded(v_uid);
  select * into v_j from public.jobs where id = (select job_id from public.applications where id = p_application_id) for update;
  if not found or v_j.employer_id <> v_uid or v_j.status <> 'completed' then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_a from public.applications where id = p_application_id for update;
  if v_a.status not in ('attended','no_show') or v_a.attendance_marked_at < v_now - make_interval(hours => (app_private.cfg('lifecycle') ->> 'correction_hours')::int)
     or exists (select 1 from public.ratings where application_id = v_a.id and visible_at <= v_now) then
    raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  if (v_a.status = 'attended') = p_attended then return jsonb_build_object('status', v_a.status); end if;
  update public.applications set status = case when p_attended then 'attended'::application_status else 'no_show' end,
         paid_confirmed_at = case when p_attended then paid_confirmed_at else null end,
         disputed_at = case when p_attended then null else disputed_at end where id = v_a.id;
  update app_private.reliability_events set voided = true where application_id = v_a.id and kind in ('attended','no_show') and not voided;
  perform app_private.record_reliability_event(v_a.seeker_id, v_a.id, v_j.id, case when p_attended then 'attended' else 'no_show' end::reliability_event_kind);
  perform app_private.mark_dirty(v_uid, 'employer');
  return jsonb_build_object('status', case when p_attended then 'attended' else 'no_show' end);
end $$;

-- M-09 / N-09: worker disputes a no_show within lifecycle.dispute_window_days (7). Freezes the penalty (event ignored while disputed) and routes to the
-- admin queue. At most lifecycle.max_open_disputes (2) open disputes per worker.
create function public.dispute_attendance(p_application_id uuid) returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_l jsonb := app_private.cfg('lifecycle'); v_now timestamptz := app_private.clock(); v_job uuid; v_emp uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  perform pg_advisory_xact_lock(hashtextextended('dispute:' || v_uid::text, 0));
  if (select count(*) from public.applications where seeker_id = v_uid and disputed_at is not null and dispute_resolved_at is null) >= (v_l ->> 'max_open_disputes')::int then
    raise exception 'TOO_MANY_DISPUTES' using errcode = 'PT429'; end if;
  update public.applications a set disputed_at = v_now from public.jobs j
   where a.id = p_application_id and a.seeker_id = v_uid and a.status = 'no_show' and a.disputed_at is null and j.id = a.job_id
     and a.attendance_marked_at > v_now - make_interval(days => (v_l ->> 'dispute_window_days')::int) returning a.job_id, j.employer_id into v_job, v_emp;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  update app_private.reliability_events set disputed = true where application_id = p_application_id and kind = 'no_show' and not voided;
  perform app_private.mark_dirty(v_uid, 'seeker');
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id) values (v_uid, 'user', 'dispute_attendance', 'application', p_application_id::text);
  return jsonb_build_object('disputed', true);
end $$;

create function public.confirm_paid(p_application_id uuid) returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_e uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  update public.applications a set paid_confirmed_at = coalesce(a.paid_confirmed_at, app_private.clock()) from public.jobs j
   where a.id = p_application_id and a.seeker_id = v_uid and a.status = 'attended' and j.id = a.job_id and j.status = 'completed' returning j.employer_id into v_e;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  perform app_private.mark_dirty(v_e, 'employer');
  return jsonb_build_object('paid_confirmed', true);          -- trust signal only; it never gates rating (D7 clarified)
end $$;

-- Contact reveal. The window rule (until job.end_at + 48h) has exactly THREE documented exceptions, listed in ARCHITECTURE 2.4:
--   (a) exact address: end_at + location.exact_after_end_hours (6 h), see get_job_location;
--   (b) D17 compensation contact: when an employer cancel or un-accept left an UNSETTLED compensation record for THIS pair (application), the two keep each other's
--       number until the record is settled or compensation.contact_days (7) after it was created, whichever is first; block, deactivation and a non-clear job still revoke it;
--   (c) the new-employer gate: an unproven ('new') employer receives a worker's number only after that worker taps "Yes, I'm coming" (confirmed_at), also in (b).
-- N-04: the distinct-worker daily cap is taken under a per-employer advisory lock, so parallel calls cannot overshoot it.
create function public.get_contact(p_application_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); a public.applications%rowtype; j public.jobs%rowtype; v_other uuid; v_phone text; v_c jsonb := app_private.cfg('contact');
        v_comp jsonb := app_private.cfg('compensation'); v_exp timestamptz; v_n int; v_now timestamptz := app_private.clock(); v_cr public.compensation_records%rowtype; v_via text := 'window';
begin
  perform app_private.assert_onboarded(v_uid);
  select * into a from public.applications where id = p_application_id;
  select * into j from public.jobs where id = a.job_id;
  if a.id is null or v_uid not in (a.seeker_id, j.employer_id) or app_private.is_blocked_either(a.seeker_id, j.employer_id) then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if a.status in ('accepted','attended') and j.status <> 'cancelled' and j.moderation_status = 'clear' then
    v_exp := j.end_at + make_interval(hours => (v_c ->> 'window_hours_after_end')::int);
    if v_now > v_exp then raise exception 'CONTACT_EXPIRED' using errcode = 'PT403'; end if;
  else
    select * into v_cr from public.compensation_records where application_id = a.id and status in ('owed','employer_marked_paid');      -- exception (b)
    v_exp := v_cr.created_at + make_interval(days => (v_comp ->> 'contact_days')::int);
    if v_cr.id is null or v_now > v_exp or j.moderation_status <> 'clear' then raise exception 'NOT_ACCEPTED' using errcode = 'PT403'; end if;
    v_via := 'compensation';
  end if;
  v_other := case when v_uid = a.seeker_id then j.employer_id else a.seeker_id end;
  if not app_private.is_active_user(v_other) then raise exception 'NOT_ACCEPTED' using errcode = 'PT403'; end if;                     -- M-05, C-02
  if v_uid = j.employer_id then
    if coalesce((v_c ->> 'new_employer_gate')::boolean, true) and app_private.employer_tier(v_uid) = 'new' and a.confirmed_at is null then
      raise exception 'WORKER_NOT_CONFIRMED' using errcode = 'PT403'; end if;      -- exception (c)
    perform pg_advisory_xact_lock(hashtextextended('reveal:' || v_uid::text, 0));    -- N-04
    if not exists (select 1 from app_private.contact_reveals where viewer_id = v_uid and subject_id = v_other and created_at > now() - interval '1 day') then
      select count(distinct subject_id) into v_n from app_private.contact_reveals where viewer_id = v_uid and created_at > now() - interval '1 day';
      if v_n >= case when app_private.employer_tier(v_uid) = 'new' then (v_c ->> 'daily_distinct_cap_new')::int else (v_c ->> 'daily_distinct_cap_established')::int end then
        raise exception 'RATE_LIMITED' using errcode = 'PT429', hint = 'contact_reveal'; end if;        -- DISTINCT seekers, not calls
    end if;
  end if;
  select u.phone into v_phone from auth.users u where u.id = v_other;
  if v_phone is null then raise exception 'NOT_ACCEPTED' using errcode = 'PT403'; end if;
  insert into app_private.contact_reveals(viewer_id, subject_id, application_id, via) values (v_uid, v_other, p_application_id, v_via);
  return jsonb_build_object('phone_e164', '+' || ltrim(v_phone, '+'), 'whatsapp_url', 'https://wa.me/' || ltrim(v_phone, '+'), 'expires_at', v_exp, 'via', v_via);
end $$;

-- D12: exact address unlocks on acceptance (confirmed slot only; backups get nothing until promoted).
create function public.get_job_location(p_application_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); a public.applications%rowtype; j public.jobs%rowtype; jp app_private.job_private%rowtype;
begin
  perform app_private.assert_onboarded(v_uid);
  select * into a from public.applications where id = p_application_id and seeker_id = v_uid;
  select * into j from public.jobs where id = a.job_id;
  if a.id is null or a.status not in ('accepted','attended') or j.status = 'cancelled' or j.moderation_status <> 'clear'
     or app_private.is_blocked_either(v_uid, j.employer_id)
     or app_private.clock() > j.end_at + make_interval(hours => (app_private.cfg('location') ->> 'exact_after_end_hours')::int) then
    raise exception 'NOT_ACCEPTED' using errcode = 'PT403'; end if;
  select * into jp from app_private.job_private where job_id = j.id;
  return jsonb_build_object('lat', st_y(jp.location::geometry), 'lng', st_x(jp.location::geometry), 'address_hint', jp.address_hint);
end $$;

create function public.submit_rating(p_application_id uuid, p_stars int, p_tag text default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_a public.applications%rowtype; v_j public.jobs%rowtype; v_dir rating_direction; v_ratee uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  select * into v_a from public.applications where id = p_application_id for update;                       -- M-02: serialises the two raters, reveal cannot be missed
  select * into v_j from public.jobs where id = v_a.job_id;
  if v_a.id is null or v_uid not in (v_a.seeker_id, v_j.employer_id) then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_j.status <> 'completed' or v_a.status <> 'attended' then raise exception 'NOT_RATEABLE' using errcode = 'PT409'; end if;   -- completed + attended; PAID is NOT required
  if app_private.clock() >= v_j.completed_at + make_interval(days => (app_private.cfg('lifecycle') ->> 'rating_window_days')::int) then raise exception 'RATING_WINDOW_CLOSED' using errcode = 'PT409'; end if;
  if p_stars not between 1 and 5 then raise exception 'INVALID_STARS' using errcode = 'PT422'; end if;
  if v_uid = v_j.employer_id then v_dir := 'employer_to_seeker'; v_ratee := v_a.seeker_id; else v_dir := 'seeker_to_employer'; v_ratee := v_j.employer_id; end if;
  if p_tag is not null and not exists (select 1 from public.rating_tags where slug = p_tag and direction = v_dir and is_active) then raise exception 'INVALID_TAG' using errcode = 'PT422'; end if;
  begin
    insert into public.ratings(application_id, job_id, rater_id, ratee_id, direction, stars, tag_slug, visible_at)
    values (p_application_id, v_j.id, v_uid, v_ratee, v_dir, p_stars, p_tag, v_j.completed_at + make_interval(days => (app_private.cfg('lifecycle') ->> 'rating_window_days')::int));
  exception when unique_violation then raise exception 'ALREADY_RATED' using errcode = 'PT409'; end;
  if exists (select 1 from public.ratings where application_id = p_application_id and rater_id <> v_uid) then
    update public.ratings set visible_at = app_private.clock() where application_id = p_application_id;
    perform app_private.mark_dirty(v_ratee, case when v_dir = 'employer_to_seeker' then 'seeker' else 'employer' end::app_mode);
    perform app_private.mark_dirty(v_uid, case when v_dir = 'employer_to_seeker' then 'employer' else 'seeker' end::app_mode);
    perform app_private.enqueue_notification(v_ratee, 'rating_revealed', jsonb_build_object('application_id', p_application_id), 'revealed:' || p_application_id || ':' || v_ratee);
    perform app_private.enqueue_notification(v_uid, 'rating_revealed', jsonb_build_object('application_id', p_application_id), 'revealed:' || p_application_id || ':' || v_uid);
  end if;
  return jsonb_build_object('submitted', true);
end $$;

-- D-9: ratings that became visible by TIME (7 days, one-sided) are never marked dirty by submit_rating, so reputation would never include them.
-- Cron every 10 minutes. Idempotent.
create function app_private.fold_visible_ratings() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0; v_now timestamptz := app_private.clock();
begin
  for r in select id, ratee_id, direction from public.ratings where visible_at <= v_now and reputation_applied_at is null order by id limit 500 for update skip locked loop
    perform app_private.mark_dirty(r.ratee_id, (case when r.direction = 'employer_to_seeker' then 'seeker' else 'employer' end)::app_mode);
    update public.ratings set reputation_applied_at = v_now where id = r.id;
    n := n + 1;
  end loop;
  return n;
end $$;

-- ====================== feed ======================
-- N-20: no argument (an argument would be an oracle on other users' rescue windows).
create function app_private.active_rescue_day() returns date language sql stable security definer set search_path = public, pg_temp as $$
  select ist_day from app_private.rescue_windows where user_id = app_private.uid() and expires_at > app_private.clock() order by ist_day limit 1 $$;
grant execute on function app_private.active_rescue_day() to authenticated;

-- SECURITY INVOKER: RLS applies. Reads only column-granted fields (public_location, never the exact point). Needs NO access to reputation (employer stats are on employer_profiles).
-- D12: distance and band are computed from the PUBLISHED point, so band edges can only ever triangulate the published centre. Band width = location.band_km (2).
-- E-01: filled jobs with a free standby slot are listed (listing_state = 'standby_open'). D15/N-15: rescue-day jobs rank first, but ONLY for employers that are
-- verified/established or already have a released job. N-17: an un-onboarded or inactive caller gets an empty feed.
create function public.nearby_jobs(
  p_lat double precision, p_lng double precision, p_radius_m integer default 10000,
  p_date_from date default null, p_date_to date default null, p_category_slugs text[] default null,
  p_pay_min integer default null, p_pay_type pay_type default null, p_limit integer default 20,
  p_after_rank int default null, p_after_day date default null, p_after_dist integer default null, p_after_id uuid default null)
returns table (job_id uuid, title text, category_slug text, pay_type pay_type, pay_min_inr int, pay_max_inr int, start_at timestamptz, end_at timestamptz,
  listing_state text, spots_left int, backup_spots_left int, location_exposure text, public_radius_m int, lat double precision, lng double precision,
  distance_m int, band_lo_km int, band_hi_km int, area_id int, employer_id uuid, employer_name text, employer_rating numeric, employer_rating_count int,
  photo_path text, ist_day date, rescue_rank int)
language sql stable security invoker set search_path = public, extensions, pg_temp as $$
  with me as (select st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography g,
                     app_private.active_rescue_day() rday, app_private.band_km() bk, app_private.clock() t0)
  select q.id, q.title, q.category_slug, q.pay_type, q.pay_min_inr, q.pay_max_inr, q.start_at, q.end_at, q.listing_state, q.spots_left, q.backup_spots_left,
         q.location_exposure, q.public_radius_m, q.lat, q.lng, q.distance_m, q.band_lo_km, q.band_hi_km, q.area_id, q.employer_id, q.employer_name,
         q.employer_rating, q.employer_rating_count, q.photo_path, q.ist_day, q.rescue_rank from (
    select j.id, j.title, j.category_slug, j.pay_type, j.pay_min_inr, j.pay_max_inr, j.start_at, j.end_at,
           case when j.status = 'open' then 'open' else 'standby_open' end,
           (j.needed_count - j.confirmed_count)::int, (j.backup_count - j.backup_filled)::int, j.location_exposure, j.public_radius_m,
           st_y(j.public_location::geometry), st_x(j.public_location::geometry),
           case when j.location_exposure = 'exact' then (round(st_distance(j.public_location, me.g) / 100) * 100)::int end,
           (floor(st_distance(j.public_location, me.g) / 1000.0 / me.bk) * me.bk)::int, (floor(st_distance(j.public_location, me.g) / 1000.0 / me.bk) * me.bk + me.bk)::int,
           j.area_id, j.employer_id, ep.business_name, ep.rating_avg, ep.rating_count, j.photo_path, (j.start_at at time zone 'Asia/Kolkata')::date,
           case when me.rday is not null and (j.start_at at time zone 'Asia/Kolkata')::date = me.rday and j.status = 'open' and app_private.rescue_boost_ok(j.employer_id) then 0 else 1 end,
           st_distance(j.public_location, me.g)::int
      from me, public.jobs j join public.employer_profiles ep on ep.user_id = j.employer_id
     where app_private.caller_onboarded()
       and j.status in ('open','filled') and j.moderation_status = 'clear' and j.start_at > me.t0
       and (j.status = 'open' or j.backup_filled < j.backup_count)
       and st_dwithin(j.public_location, me.g, least(p_radius_m, 50000))
       and (p_date_from is null or j.start_at >= (p_date_from::timestamp at time zone 'Asia/Kolkata'))
       and (p_date_to   is null or j.start_at <  ((p_date_to + 1)::timestamp at time zone 'Asia/Kolkata'))
       and (p_category_slugs is null or j.category_slug = any (p_category_slugs))
       and (p_pay_min is null or j.pay_max_inr >= p_pay_min) and (p_pay_type is null or j.pay_type = p_pay_type)
  ) q(id, title, category_slug, pay_type, pay_min_inr, pay_max_inr, start_at, end_at, listing_state, spots_left, backup_spots_left, location_exposure, public_radius_m,
      lat, lng, distance_m, band_lo_km, band_hi_km, area_id, employer_id, employer_name, employer_rating, employer_rating_count, photo_path, ist_day, rescue_rank, dist)
  where (p_after_id is null or (q.rescue_rank, q.ist_day, q.dist, q.id) > (p_after_rank, p_after_day, p_after_dist, p_after_id))
  order by q.rescue_rank, q.ist_day, q.dist, q.id
  limit least(p_limit, 50)
$$;

-- ====================== lifecycle (cron targets) ======================
-- Releases unused backups at job start (credit, no penalty). Job lock first, status re-checked after the lock (L-03c).
create function app_private.release_unused_backups() returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare j record; r record; v_status job_status;
begin
  for j in select id from public.jobs where status in ('open','filled') and start_at <= app_private.clock() and backup_filled > 0 order by id loop
    select status into v_status from public.jobs where id = j.id for update;
    if v_status not in ('open','filled') then continue; end if;
    for r in update public.applications set status = 'released', decision_reason = 'unused_backup', decided_at = app_private.clock()
              where job_id = j.id and status = 'backup' returning id, seeker_id loop
      perform app_private.record_reliability_event(r.seeker_id, r.id, j.id, 'backup_credit');
      perform app_private.enqueue_notification(r.seeker_id, 'backup_released', jsonb_build_object('job_id', j.id, 'application_id', r.id), 'brel:' || r.id);
    end loop;
    update public.jobs set backup_filled = 0 where id = j.id;
  end loop;
end $$;

-- D11: reminders to the employer at end+24h and end+48h; at end+72h the job auto-completes: accepted workers stay 'accepted', NO reliability
-- event, NO ratings, NO paid prompt. Also: open job whose start passed with nobody confirmed -> cancelled (expired, no incident).
create function app_private.run_job_lifecycle() returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare j record; v_l jsonb := app_private.cfg('lifecycle'); v_now timestamptz := app_private.clock(); v_status job_status;
begin
  for j in select id, employer_id, end_at, confirmed_count, start_at from public.jobs where status in ('open','filled') order by id loop
    select status into v_status from public.jobs where id = j.id for update;
    if v_status not in ('open','filled') then continue; end if;
    if j.confirmed_count = 0 and j.start_at <= v_now then
      update public.applications set status = 'rejected', decision_reason = 'job_closed', decided_at = app_private.clock() where job_id = j.id and status = 'pending';
      update public.applications set status = 'job_cancelled', decided_at = app_private.clock() where job_id = j.id and status = 'backup';
      update public.jobs set status = 'cancelled', cancelled_at = app_private.clock(), cancel_reason_code = 'expired', auto_closed = true, backup_filled = 0 where id = j.id;
    elsif j.confirmed_count > 0 then
      if v_now >= j.end_at + make_interval(hours => (v_l -> 'attendance_reminder_hours' ->> 0)::int) then
        perform app_private.enqueue_notification(j.employer_id, 'mark_attendance_reminder', jsonb_build_object('job_id', j.id, 'n', 1), 'attn1:' || j.id); end if;
      if v_now >= j.end_at + make_interval(hours => (v_l -> 'attendance_reminder_hours' ->> 1)::int) then
        perform app_private.enqueue_notification(j.employer_id, 'mark_attendance_reminder', jsonb_build_object('job_id', j.id, 'n', 2), 'attn2:' || j.id); end if;
      if v_now >= j.end_at + make_interval(hours => (v_l ->> 'auto_complete_hours')::int) then
        update public.applications set status = 'rejected', decision_reason = 'job_closed', decided_at = app_private.clock() where job_id = j.id and status = 'pending';
        update public.applications set status = 'released', decision_reason = 'unused_backup', decided_at = app_private.clock() where job_id = j.id and status = 'backup';
        update public.jobs set status = 'completed', completed_at = app_private.clock(), auto_closed = true, backup_filled = 0 where id = j.id;
        perform app_private.enqueue_notification(j.employer_id, 'job_auto_completed', jsonb_build_object('job_id', j.id), 'autoc:' || j.id);
        perform app_private.mark_dirty(j.employer_id, 'employer');
      end if;
    end if;
  end loop;
end $$;

-- ====================== RPC catalogue (the ONLY public functions granted to `authenticated`) ======================
-- status 'written' = body in this file; 'spec_only' = signature and rules in ARCHITECTURE section 5 / Appendix B, body written in `slice` with pgTAP first.
-- CI gate 9 keeps this honest: a 'written' row without a function, or a 'spec_only' row that already has one, is a violation.
insert into app_private.rpc_catalogue(name, status, slice, in_scope) values
  -- written
  ('get_public_config','written','S0',true),('accept_terms','written','S1',true),('complete_onboarding','written','S1',true),
  ('upsert_seeker_profile','written','S1',true),('upsert_employer_profile','written','S1',true),('update_profile','written','S1',true),('set_active_mode','written','S1',true),
  ('post_job','written','S2',true),('nearby_jobs','written','S3',true),
  ('apply_to_job','written','S4',true),('decide_application','written','S4',true),('withdraw_application','written','S4',true),('unaccept_worker','written','S4',true),
  ('get_contact','written','S4',true),('get_job_location','written','S4',true),('confirm_attendance','written','S4',true),
  ('cancel_job','written','S5a',true),('complete_job','written','S5a',true),('mark_attendance','written','S5a',true),
  ('employer_mark_compensation_paid','written','S5a',true),('confirm_compensation_received','written','S5a',true),('waive_compensation','written','S5a',true),
  ('confirm_paid','written','S6',true),('submit_rating','written','S6',true),('dispute_attendance','written','S6',true),
  -- spec_only, in scope
  ('get_my_admin_role','spec_only','S2',true),('admin_verify_employer','spec_only','S2',true),('admin_approve_job','spec_only','S2',true),('admin_remove_job','spec_only','S2',true),
  ('get_job','spec_only','S3',true),
  ('my_applications','spec_only','S4',true),('list_applicants','spec_only','S4',true),('list_my_contact_reveals','spec_only','S4',true),
  ('edit_job','spec_only','S5a',true),('respond_job_edit','spec_only','S5a',true),('my_compensation','spec_only','S5a',true),
  ('register_device','spec_only','S5b',true),('unregister_device','spec_only','S5b',true),('rescue_jobs','spec_only','S5b',true),
  ('list_notifications','spec_only','S5b',true),('mark_notifications_read','spec_only','S5b',true),('delete_notifications','spec_only','S5b',true),('unread_count','spec_only','S5b',true),
  ('pending_ratings','spec_only','S6',true),('get_ratings','spec_only','S6',true),('get_public_profile','spec_only','S6',true),('admin_resolve_dispute','spec_only','S6',true),
  ('report_content','spec_only','S7',true),('block_user','spec_only','S7',true),('unblock_user','spec_only','S7',true),('list_blocks','spec_only','S7',true),
  ('export_my_data','spec_only','S7',true),('request_account_deletion','spec_only','S7',true),('cancel_account_deletion','spec_only','S7',true),('admin_resolve_report','spec_only','S7',true),
  ('admin_review_queue','spec_only','S8',true),('admin_user_action','spec_only','S8',true),('admin_get_contact','spec_only','S8',true),('admin_flag_minor','spec_only','S8',true),
  ('admin_resolve_cancel_review','spec_only','S8',true),('admin_upsert_reference','spec_only','S8',true),('admin_metrics','spec_only','S8',true),
  -- spec_only, deferred out of the pilot (SPEC section 12, D17)
  ('set_photo','spec_only','Deferred',false),('map_jobs','spec_only','Deferred',false),('repost_job','spec_only','Deferred',false),
  ('upsert_saved_search','spec_only','Deferred',false),('delete_saved_search','spec_only','Deferred',false);
select app_private.grant_rpc_catalogue();

-- Internal functions still without a body (not RPCs; listed in ARCHITECTURE Appendix B): purge_user (S7), match_saved_searches (Deferred),
-- the full apply_retention (24-month blanking, counsel figures; S7), the Edge-side account-purge/photo-reencode/push-dispatcher (S5b/S7).
-- Written in v0.3 because earlier slices need them: reconcile_counters, apply_retention (short-lived data only), kick_account_purge (guarded no-op locally),
-- fold_visible_ratings, auto_settle_compensation, release_held_job, set_employer_verified (05_cron_auth.sql and above).
