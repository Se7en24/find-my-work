-- =====================================================================
-- FMW | Slice 1 identity backend | D19: one account, two separate spaces (seeker, employer)
-- Applied on top of the slice 0 migrations (local phase, D14). New objects only; replaced functions keep their grants through grant_rpc_catalogue().
--   * complete_onboarding(p_mode, ...) creates the HOME space profile only (employer home no longer gets a seeker row)
--   * set_active_mode never creates a profile and never silently succeeds for an unset-up space: PT412 NEEDS_SETUP, hint = the space
--   * setup_space(p_mode, p_details) is the one-time, deliberate creation of the second space (DOB and consent are never asked again)
--   * get_me() = account state for app start / login (last active space, which spaces exist, summaries, consent to accept)
--   * upsert_seeker_profile / upsert_employer_profile become EDIT-only (NEEDS_SETUP when the space does not exist) and now validate in SQL
--     (a 13th skill or radius 99 used to surface as a raw 23514, an unknown area as a raw 23503)
--   * applications trigger: a user can never apply to their own job, even by a direct write (contact between a user's own two spaces is impossible)
-- =====================================================================

-- ---------- BUG FIX: profile_private_guard resolved geography/st_* through the CALLER search_path ----------
-- accept_terms (search_path public, pg_temp) upserts profile_private; for a user who already has a stored location the guard then failed with
-- 'type "geography" does not exist' (raw 42704), so re-accepting a new terms version was impossible for every onboarded seeker with a location.
create or replace function app_private.profile_private_guard() returns trigger language plpgsql set search_path = public, extensions, pg_temp as $$
begin
  if tg_op = 'UPDATE' and old.date_of_birth is not null and new.date_of_birth is distinct from old.date_of_birth
     and coalesce(current_setting('app.admin_dob_fix', true), '') <> 'on' then
    raise exception 'DOB_IMMUTABLE' using errcode = 'PT409'; end if;
  if new.approx_location is not null then
    new.approx_location := st_snaptogrid(new.approx_location::geometry, 0.01)::geography; end if;   -- ~1.1 km grid
  return new; end $$;

-- ---------- helpers ----------
create function app_private.consents_current(u uuid) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select u is not null
     and (select count(*) from (select distinct on (doc_type) doc_type, doc_version, granted from public.consents
            where user_id = u and doc_type in ('terms','privacy') order by doc_type, created_at desc, id desc) c
           where c.granted and c.doc_version = case c.doc_type when 'terms' then app_private.cfg('versions') ->> 'terms_version'
                                                               else app_private.cfg('versions') ->> 'privacy_version' end) = 2 $$;

-- is_onboarded used created_at alone: two consent rows written in ONE transaction (same now()) tied and the older version could win. Same tie-break (id desc).
create or replace function app_private.is_onboarded(u uuid) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select u is not null
     and exists (select 1 from public.profiles where id = u and onboarded_at is not null)
     and app_private.consents_current(u) $$;

-- Validates and writes a seeker profile. Raises PT422 INVALID_* for bad input, RETURNS {ok:false, code:'TEXT_REJECTED'} before any write.
create function app_private.write_seeker_profile(p_uid uuid, p_skills text[], p_languages text[], p_bio text, p_area_id int, p_radius_km int) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_sk text[] := coalesce(p_skills, '{}'); v_lg text[] := coalesce(p_languages, '{}'); v_r int := coalesce(p_radius_km, 10); s text;
begin
  if cardinality(v_sk) > 12 then raise exception 'INVALID_SKILLS' using errcode = 'PT422'; end if;
  foreach s in array v_sk loop
    if s is null or char_length(trim(s)) not between 1 and 40 then raise exception 'INVALID_SKILLS' using errcode = 'PT422'; end if; end loop;
  if cardinality(v_lg) > 6 then raise exception 'INVALID_LANGUAGES' using errcode = 'PT422'; end if;
  foreach s in array v_lg loop
    if s is null or char_length(trim(s)) not between 1 and 30 then raise exception 'INVALID_LANGUAGES' using errcode = 'PT422'; end if; end loop;
  if p_bio is not null and char_length(p_bio) > 280 then raise exception 'INVALID_BIO' using errcode = 'PT422'; end if;
  if v_r not between 1 and 50 then raise exception 'INVALID_RADIUS' using errcode = 'PT422'; end if;
  if p_area_id is not null and not exists (select 1 from public.areas where id = p_area_id and is_active) then raise exception 'INVALID_AREA' using errcode = 'PT422'; end if;
  if app_private.screen_text(coalesce(p_bio, '') || ' ' || array_to_string(v_sk, ' '), 'profile') ->> 'decision' <> 'clear' then
    return jsonb_build_object('ok', false, 'code', 'TEXT_REJECTED'); end if;
  insert into public.seeker_profiles(user_id, skills, languages, bio, home_area_id, radius_km)
  values (p_uid, v_sk, v_lg, p_bio, p_area_id, v_r)
  on conflict (user_id) do update set skills = excluded.skills, languages = excluded.languages, bio = excluded.bio,
    home_area_id = excluded.home_area_id, radius_km = excluded.radius_km, updated_at = now();
  return jsonb_build_object('ok', true);
end $$;

-- Validates and writes an employer profile (same rules as the old upsert_employer_profile body, see N-18, N-01, H-05, D12).
create function app_private.write_employer_profile(p_uid uuid, p_business_name text, p_business_type text, p_address_text text,
                                                   p_lat double precision, p_lng double precision, p_area_id int) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_cfg jsonb := app_private.cfg('location'); v_exact geography; v_approx boolean; v_pub geography;
begin
  if p_business_name is null or char_length(trim(p_business_name)) not between 2 and 80 then raise exception 'INVALID_NAME' using errcode = 'PT422'; end if;
  if p_business_type is null or p_business_type not in ('caterer','restaurant','workshop','shop','farm','event_org','household','other') then
    raise exception 'INVALID_BUSINESS_TYPE' using errcode = 'PT422'; end if;
  if p_lat is null or p_lng is null then raise exception 'INVALID_LOCATION' using errcode = 'PT422'; end if;
  if not app_private.in_pilot_area(p_lat, p_lng) then raise exception 'OUTSIDE_PILOT_AREA' using errcode = 'PT422'; end if;
  if p_address_text is not null and char_length(p_address_text) > 200 then raise exception 'INVALID_ADDRESS' using errcode = 'PT422'; end if;
  if p_area_id is not null and not exists (select 1 from public.areas where id = p_area_id and is_active) then raise exception 'INVALID_AREA' using errcode = 'PT422'; end if;
  if app_private.screen_text(p_business_name || ' ' || coalesce(p_address_text, ''), 'profile') ->> 'decision' <> 'clear'
     or exists (select 1 from app_private.reserved_names where lower(p_business_name) ~ pattern) then
    return jsonb_build_object('ok', false, 'code', 'TEXT_REJECTED'); end if;
  v_exact := st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography;
  v_approx := (p_business_type = 'household');
  insert into app_private.employer_private(user_id, location, address_text) values (p_uid, v_exact, left(p_address_text, 200))
    on conflict (user_id) do update set location = excluded.location, address_text = excluded.address_text;
  v_pub := case when v_approx then app_private.place_centre(v_exact, (v_cfg ->> 'approx_radius_m')::int, p_uid) else v_exact end;
  insert into public.employer_profiles(user_id, business_name, business_type, area_id, public_location, location_exposure, public_radius_m)
  values (p_uid, left(trim(p_business_name), 80), p_business_type, p_area_id, v_pub, case when v_approx then 'approx' else 'exact' end,
          case when v_approx then (v_cfg ->> 'approx_radius_m')::int else 0 end)
  on conflict (user_id) do update set business_name = excluded.business_name, business_type = excluded.business_type, area_id = excluded.area_id,
    public_location = excluded.public_location, location_exposure = excluded.location_exposure, public_radius_m = excluded.public_radius_m, updated_at = now();
  return jsonb_build_object('ok', true);
end $$;

-- ---------- complete_onboarding: the home space is created here, and only the home space ----------
drop function public.complete_onboarding(app_mode, text, date, int, double precision, double precision);
create function public.complete_onboarding(p_mode app_mode, p_display_name text, p_dob date, p_area_id int, p_lat double precision, p_lng double precision,
                                           p_skills text[] default null, p_radius_km int default null,
                                           p_business_name text default null, p_business_type text default null, p_address_text text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_phone text; v_h bytea; v_scr jsonb; v_ag jsonb := app_private.cfg('age_gate'); v_now timestamptz := app_private.clock();
        v_pp app_private.profile_private%rowtype; v_r jsonb;
begin
  perform app_private.assert_active(v_uid);
  if p_mode is null then raise exception 'INVALID_MODE' using errcode = 'PT422'; end if;
  if exists (select 1 from public.profiles where id = v_uid and onboarded_at is not null) then raise exception 'ALREADY_ONBOARDED' using errcode = 'PT409'; end if;
  select * into v_pp from app_private.profile_private where user_id = v_uid;
  if not found or v_pp.age_confirmed_at is null or not app_private.consents_current(v_uid) then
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
  -- the home space profile. Validation and screening happen inside the helper BEFORE its writes; a returned rejection therefore leaves nothing behind.
  if p_mode = 'seeker' then
    v_r := app_private.write_seeker_profile(v_uid, p_skills, null, null, p_area_id, p_radius_km);
  else
    v_r := app_private.write_employer_profile(v_uid, p_business_name, p_business_type, p_address_text, p_lat, p_lng, p_area_id);
  end if;
  if (v_r ->> 'ok')::boolean is not true then return v_r; end if;
  -- the coarse location is a SEEKER attribute (rescue radius); an employer pin lives in employer_private only
  update app_private.profile_private set date_of_birth = p_dob,
         approx_location = case when p_lat is null or p_mode <> 'seeker' then null else st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography end where user_id = v_uid;
  update public.profiles set display_name = left(trim(p_display_name), 60), active_mode = p_mode, onboarded_at = now() where id = v_uid;
  return jsonb_build_object('ok', true, 'mode', p_mode, 'has_seeker_profile', p_mode = 'seeker', 'has_employer_profile', p_mode = 'employer');
end $$;

-- ---------- edit-only profile RPCs ----------
create or replace function public.upsert_seeker_profile(p_skills text[], p_languages text[], p_bio text, p_home_area_id int, p_radius_km int) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid();
begin
  perform app_private.assert_onboarded(v_uid);
  if not exists (select 1 from public.seeker_profiles where user_id = v_uid) then raise exception 'NEEDS_SETUP' using errcode = 'PT412', hint = 'seeker'; end if;
  return app_private.write_seeker_profile(v_uid, p_skills, p_languages, p_bio, p_home_area_id, p_radius_km);
end $$;

create or replace function public.upsert_employer_profile(p_business_name text, p_business_type text, p_address_text text, p_lat double precision, p_lng double precision, p_area_id int) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid();
begin
  perform app_private.assert_onboarded(v_uid);
  if not exists (select 1 from public.employer_profiles where user_id = v_uid) then raise exception 'NEEDS_SETUP' using errcode = 'PT412', hint = 'employer'; end if;
  return app_private.write_employer_profile(v_uid, p_business_name, p_business_type, p_address_text, p_lat, p_lng, p_area_id);
end $$;

-- ---------- switching and one-time setup ----------
create or replace function public.set_active_mode(p_mode app_mode) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid();
begin
  perform app_private.assert_onboarded(v_uid);
  if p_mode is null then raise exception 'INVALID_MODE' using errcode = 'PT422'; end if;
  if not exists (select 1 from public.seeker_profiles where user_id = v_uid) and p_mode = 'seeker' then
    raise exception 'NEEDS_SETUP' using errcode = 'PT412', hint = 'seeker'; end if;
  if not exists (select 1 from public.employer_profiles where user_id = v_uid) and p_mode = 'employer' then
    raise exception 'NEEDS_SETUP' using errcode = 'PT412', hint = 'employer'; end if;
  perform app_private.rate_limit(v_uid, 'set_active_mode', 30, interval '1 day');
  update public.profiles set active_mode = p_mode where id = v_uid;
  return jsonb_build_object('ok', true, 'mode', p_mode,
    'has_employer_profile', exists (select 1 from public.employer_profiles where user_id = v_uid),
    'has_seeker_profile', exists (select 1 from public.seeker_profiles where user_id = v_uid));
end $$;

-- p_details keys. seeker: skills (1 to 12 strings, required), radius_km (1 to 50, required), languages, bio, area_id, lat, lng (coarse location, optional).
-- employer: business_name, business_type, lat, lng (all required), address_text, area_id. Anything else (for example date_of_birth) is UNKNOWN_FIELD.
create function public.setup_space(p_mode app_mode, p_details jsonb) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_r jsonb; v_sk text[]; v_lg text[]; v_lat double precision; v_lng double precision; v_rad int; v_area int; v_el jsonb;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_mode is null then raise exception 'INVALID_MODE' using errcode = 'PT422'; end if;
  if exists (select 1 from public.seeker_profiles where user_id = v_uid) and p_mode = 'seeker'
     or exists (select 1 from public.employer_profiles where user_id = v_uid) and p_mode = 'employer' then
    raise exception 'ALREADY_SET_UP' using errcode = 'PT409', hint = p_mode::text; end if;
  perform app_private.assert_keys(p_details, case p_mode when 'seeker' then array['skills','radius_km','languages','bio','area_id','lat','lng']
                                                         else array['business_name','business_type','address_text','lat','lng','area_id'] end);
  perform app_private.rate_limit(v_uid, 'setup_space', 10, interval '1 day');
  if p_details ? 'area_id' then
    if jsonb_typeof(p_details -> 'area_id') <> 'number' or (p_details ->> 'area_id') !~ '^[0-9]{1,9}$' then raise exception 'INVALID_AREA' using errcode = 'PT422'; end if;
    v_area := (p_details ->> 'area_id')::int; end if;
  if p_details ? 'lat' or p_details ? 'lng' then
    if jsonb_typeof(p_details -> 'lat') is distinct from 'number' or jsonb_typeof(p_details -> 'lng') is distinct from 'number' then
      raise exception 'INVALID_LOCATION' using errcode = 'PT422'; end if;
    v_lat := (p_details ->> 'lat')::double precision; v_lng := (p_details ->> 'lng')::double precision; end if;
  if p_mode = 'seeker' then
    if jsonb_typeof(p_details -> 'skills') is distinct from 'array' or jsonb_array_length(p_details -> 'skills') not between 1 and 12
       or exists (select 1 from jsonb_array_elements(p_details -> 'skills') e where jsonb_typeof(e) <> 'string') then
      raise exception 'INVALID_SKILLS' using errcode = 'PT422'; end if;
    select array_agg(e) into v_sk from jsonb_array_elements_text(p_details -> 'skills') e;
    if p_details ? 'languages' then
      if jsonb_typeof(p_details -> 'languages') <> 'array' or exists (select 1 from jsonb_array_elements(p_details -> 'languages') e where jsonb_typeof(e) <> 'string') then
        raise exception 'INVALID_LANGUAGES' using errcode = 'PT422'; end if;
      select array_agg(e) into v_lg from jsonb_array_elements_text(p_details -> 'languages') e; end if;
    if jsonb_typeof(p_details -> 'radius_km') is distinct from 'number' or (p_details ->> 'radius_km') !~ '^[0-9]{1,3}$' then raise exception 'INVALID_RADIUS' using errcode = 'PT422'; end if;
    v_rad := (p_details ->> 'radius_km')::int;
    if p_details ? 'bio' and jsonb_typeof(p_details -> 'bio') <> 'string' then raise exception 'INVALID_BIO' using errcode = 'PT422'; end if;
    if v_lat is not null and not app_private.in_pilot_area(v_lat, v_lng) then raise exception 'OUTSIDE_PILOT_AREA' using errcode = 'PT422'; end if;
    v_r := app_private.write_seeker_profile(v_uid, v_sk, v_lg, p_details ->> 'bio', v_area, v_rad);
    if (v_r ->> 'ok')::boolean is not true then return v_r; end if;
    if v_lat is not null then
      update app_private.profile_private set approx_location = st_setsrid(st_makepoint(v_lng, v_lat), 4326)::geography where user_id = v_uid and approx_location is null; end if;
  else
    if jsonb_typeof(p_details -> 'business_name') is distinct from 'string' then raise exception 'INVALID_NAME' using errcode = 'PT422'; end if;
    if jsonb_typeof(p_details -> 'business_type') is distinct from 'string' then raise exception 'INVALID_BUSINESS_TYPE' using errcode = 'PT422'; end if;
    if p_details ? 'address_text' and jsonb_typeof(p_details -> 'address_text') <> 'string' then raise exception 'INVALID_ADDRESS' using errcode = 'PT422'; end if;
    v_r := app_private.write_employer_profile(v_uid, p_details ->> 'business_name', p_details ->> 'business_type', p_details ->> 'address_text', v_lat, v_lng, v_area);
    if (v_r ->> 'ok')::boolean is not true then return v_r; end if;
  end if;
  update public.profiles set active_mode = p_mode where id = v_uid;       -- the user has just set the space up deliberately: they are now in it
  return jsonb_build_object('ok', true, 'mode', p_mode,
    'has_employer_profile', exists (select 1 from public.employer_profiles where user_id = v_uid),
    'has_seeker_profile', exists (select 1 from public.seeker_profiles where user_id = v_uid));
end $$;

-- ---------- get_me: account state for app start and login ----------
-- Works for any signed-in user (including banned, suspended, un-onboarded, outdated consent) so the app can pick the right screen.
-- Returns nothing the caller does not already own: no date of birth, no phone, no coordinates, no moderation or reliability internals.
create function public.get_me() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); p public.profiles%rowtype; v_active boolean; v_cur boolean; v_onb boolean; v_age boolean; v_next text;
        v_sk jsonb; v_em jsonb; v_phone text; v jsonb := app_private.cfg('versions'); v_ag jsonb := app_private.cfg('age_gate'); v_pp app_private.profile_private%rowtype;
begin
  if v_uid is null then raise exception 'UNAUTHENTICATED' using errcode = 'PT401'; end if;
  select * into p from public.profiles where id = v_uid;
  if not found then
    return jsonb_build_object('ok', true, 'account_status', 'unknown', 'next_step', 'blocked', 'onboarded', false, 'active_mode', null,
      'spaces', jsonb_build_object('seeker', false, 'employer', false), 'terms_to_accept', null, 'terms_version', v ->> 'terms_version', 'privacy_version', v ->> 'privacy_version');
  end if;
  v_active := app_private.is_active_user(v_uid);
  v_cur := app_private.consents_current(v_uid);
  v_onb := p.onboarded_at is not null;
  select * into v_pp from app_private.profile_private where user_id = v_uid;
  v_age := found and (v_pp.age_gate_failures >= (v_ag ->> 'max_failures')::int
                      or (v_pp.age_gate_failed_at is not null and v_pp.age_gate_failed_at > app_private.clock() - make_interval(days => (v_ag ->> 'cooldown_days')::int)));
  if not v_onb and not v_age then   -- the failure also survives a deleted account: it is keyed by the phone HMAC (H-07), same test as complete_onboarding
    select '+' || ltrim(u.phone, '+') into v_phone from auth.users u where u.id = v_uid;
    v_age := v_phone is not null and exists (select 1 from app_private.identity_flags f where f.phone_hmac = app_private.phone_hmac(v_phone)
                                               and f.kind = 'age_gate_fail' and (f.expires_at is null or f.expires_at > now()));
  end if;
  v_next := case when not v_active then 'blocked'
                 when not v_onb and v_age then 'age_blocked'
                 when not v_cur then 'accept_terms'
                 when not v_onb then 'complete_onboarding'
                 else 'home' end;
  select jsonb_build_object('skills', to_jsonb(s.skills), 'languages', to_jsonb(s.languages), 'bio', s.bio, 'area_id', s.home_area_id, 'radius_km', s.radius_km)
    into v_sk from public.seeker_profiles s where s.user_id = v_uid;
  select jsonb_build_object('business_name', e.business_name, 'business_type', e.business_type, 'area_id', e.area_id, 'verification_level', e.verification_level,
                            'location_exposure', e.location_exposure)
    into v_em from public.employer_profiles e where e.user_id = v_uid;
  return jsonb_build_object('ok', true, 'user_id', v_uid, 'account_status', p.account_status, 'can_use_app', v_active, 'next_step', v_next,
    'onboarded', v_onb, 'display_name', p.display_name,
    'active_mode', case when v_onb then p.active_mode end,
    'spaces', jsonb_build_object('seeker', v_sk is not null, 'employer', v_em is not null),
    'seeker', v_sk, 'employer', v_em,
    'terms_to_accept', case when v_cur then null else jsonb_build_object('terms_version', v ->> 'terms_version', 'privacy_version', v ->> 'privacy_version') end,
    'terms_version', v ->> 'terms_version', 'privacy_version', v ->> 'privacy_version');
end $$;

-- ---------- a user can never apply to their own job, whatever the path ----------
create function app_private.applications_no_self() returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if exists (select 1 from public.jobs j where j.id = new.job_id and j.employer_id = new.seeker_id) then raise exception 'OWN_JOB' using errcode = 'PT403'; end if;
  return new; end $$;
create trigger applications_no_self before insert or update of seeker_id, job_id on public.applications for each row execute function app_private.applications_no_self();

-- ---------- catalogue ----------
insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('get_me','written','S1',true), ('setup_space','written','S1',true)
  on conflict (name) do update set status = excluded.status, slice = excluded.slice, in_scope = excluded.in_scope;
select app_private.grant_rpc_catalogue();
