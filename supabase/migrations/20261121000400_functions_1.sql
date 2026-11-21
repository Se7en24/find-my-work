-- =====================================================================
-- FMW | ARCHITECTURE v0.3 | UNEXECUTED DESIGN DDL (never run; slice 0 must prove it)
-- Becomes supabase/migrations/20261121000400_functions.sql
-- Functions with status spec_only in app_private.rpc_catalogue (list at the end of this file and in ARCHITECTURE Appendix B) have no body yet;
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
--  2. Otherwise derive it: cell = exact snapped to a 0.00025 degree grid (about 27 m); offset = HMAC-SHA256(vault location_pepper, cell:radius)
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

-- C-02: employer tier is decided by the server. verified is set by an admin who met the employer; established by the nightly job.
create function app_private.employer_tier(u uuid) returns text language sql stable security definer set search_path = public, pg_temp as $$
  select case when exists (select 1 from public.employer_profiles where user_id = u and verification_level = 'verified') then 'verified'
              when exists (select 1 from app_private.employer_trust where user_id = u and established) then 'established'
              else 'new' end $$;

-- C-02 / N-05: nightly. Established = >=3 completed, non-auto-closed jobs that ended >=7 days ago, with >=3 DISTINCT workers whose accounts were >=14 days old
-- at job start, each of whom ALSO attended a job of a DIFFERENT employer who is itself verified or established (rings of sock employers cannot bootstrap),
-- >=2 of whom rated >=3 stars. Demotion (v0.3): an employer loses established on any tier>=2 incident in 180 days, any removed job, any actioned report,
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
-- Sets first_job_cleared_at so later jobs of a new employer are no longer held. Not executable by clients.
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

-- The only way an employer becomes verified (C-02). Used by admin_verify_employer (S2). Verified employers skip first-job review, get the 60 min lead time
-- and receive the workers number on acceptance (D17). Not executable by clients.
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
-- (identity_flags age_gate_fail, which survives deleting the account); age_gate.max_failures (3) makes it permanent until an admin reset.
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
-- it is recomputed when exposure changes (N-18: household <-> business never leaves an exact point under an approx label).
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
  -- N-02: first-job review. A new employers jobs are ALL held until a moderator has released one (employer_trust.first_job_cleared_at).
  -- A held first job therefore also holds the second, third... A verified employer (met in person) skips; established implies a cleared job.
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

