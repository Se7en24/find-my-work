-- =====================================================================
-- FMW | PII change list (D22) | part 2 of 3: functions
-- Every replaced function keeps its signature (and therefore its grant) unless stated. What the app sends stays accepted:
--   complete_onboarding / setup_space still accept lat and lng for a seeker (validated, never stored; they only pick the nearest area when no area is given),
--   setup_space / upsert_seeker_profile still accept a bio (length-checked, discarded), cancel_job still accepts a note (screened, not stored).
-- =====================================================================

-- ---------- C8: phone_hmac(p_e164, p_v default 1). v1 = secret phone_pepper (unchanged), v>1 = phone_pepper_v<v> (key management itself stays deferred, D21) ----------
drop function app_private.phone_hmac(text);
create function app_private.phone_hmac(p_e164 text, p_v int default 1) returns bytea language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_pepper text;
begin
  select decrypted_secret into v_pepper from vault.decrypted_secrets where name = case when p_v = 1 then 'phone_pepper' else 'phone_pepper_v' || p_v end;
  if v_pepper is null or length(v_pepper) < 32 then raise exception 'PEPPER_MISSING' using errcode = 'PT500'; end if;
  return extensions.hmac(p_e164, v_pepper, 'sha256');
end $$;
revoke execute on function app_private.phone_hmac(text, int) from public, anon, authenticated;

-- ---------- C3: place_centre stores the snapped cell point; reuse radius 75 m (the snap adds up to about 20 m) ----------
-- The lookup compares the TRUE new point with the stored snapped point (error at most one snap), so a pin 44 m away still reuses the centre.
-- The offset is still computed from the same snapped cell point as before: every published centre is unchanged.
create or replace function app_private.place_centre(p_exact extensions.geography, p_radius_m int, p_owner uuid default null) returns extensions.geography
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_loc jsonb := app_private.cfg('location'); v_frac double precision := coalesce((v_loc ->> 'offset_max_fraction')::double precision, 0.6);
        v_reuse int := coalesce((v_loc ->> 'place_reuse_m')::int, 75); v_pep text; v_cell text; v_snap extensions.geography; v_h bytea;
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
  insert into app_private.place_centres(owner_id, exact, centre, radius_m) values (p_owner, v_snap, v_c, p_radius_m);          -- C3: never the true point
  return v_c;
end $$;

-- ---------- C9: notification payload allow-list ----------
-- Keys used by the code today plus the designed list. A value must be a scalar (or null) and a string at most 64 characters: ids, counts, codes, dates only.
create or replace function app_private.enqueue_notification(p_user uuid, p_type notification_type, p_payload jsonb, p_dedupe text default null) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare k text; v jsonb;
begin
  p_payload := coalesce(p_payload, '{}'::jsonb);
  if jsonb_typeof(p_payload) <> 'object' then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  for k, v in select * from jsonb_each(p_payload) loop
    if k <> all (array['job_id','application_id','record_id','n','count','day','tier','auto','event','has_backup','until',
                       'kind','replaced_by_application_id','compensation_inr','under_review','reason']) then
      raise exception 'NOTIFICATION_KEY_NOT_ALLOWED' using errcode = 'PT422', hint = k; end if;
    if jsonb_typeof(v) in ('object','array') or (jsonb_typeof(v) = 'string' and char_length(v #>> '{}') > 64) then
      raise exception 'NOTIFICATION_VALUE_NOT_ALLOWED' using errcode = 'PT422', hint = k; end if;
  end loop;
  insert into public.notifications(user_id, type, payload, dedupe_key) values (p_user, p_type, p_payload, p_dedupe)
  on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing;
end $$;

-- ---------- C10: who may publish an exact pin ----------
-- A business pin is exact only when the employer is admin-verified OR a moderator has released their first job. Households are always approximate.
create function app_private.may_expose_exact(u uuid) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.employer_profiles where user_id = u and verification_level = 'verified')
      or exists (select 1 from app_private.employer_trust where user_id = u and first_job_cleared_at is not null) $$;
revoke execute on function app_private.may_expose_exact(uuid) from public, anon, authenticated;

-- Re-publishes the profile pin when an employer becomes verified or their first job is released (jobs already posted keep what they published).
create function app_private.refresh_employer_exposure(u uuid) returns void language plpgsql security definer set search_path = public, extensions, pg_temp as $$
begin
  update public.employer_profiles ep set public_location = p.location, location_exposure = 'exact', public_radius_m = 0, updated_at = now()
    from app_private.employer_private p
   where ep.user_id = u and p.user_id = ep.user_id and ep.business_type <> 'household' and ep.location_exposure = 'approx' and app_private.may_expose_exact(u);
end $$;
revoke execute on function app_private.refresh_employer_exposure(uuid) from public, anon, authenticated;

create or replace function app_private.release_held_job(p_job uuid, p_actor uuid default null) returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare v_emp uuid;
begin
  update public.jobs set moderation_status = 'clear', moderation_reason = null where id = p_job and moderation_status = 'held' returning employer_id into v_emp;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  insert into app_private.employer_trust(user_id, first_job_cleared_at) values (v_emp, app_private.clock())
    on conflict (user_id) do update set first_job_cleared_at = coalesce(app_private.employer_trust.first_job_cleared_at, excluded.first_job_cleared_at);
  perform app_private.refresh_employer_exposure(v_emp);
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (p_actor, case when p_actor is null then 'system' else 'admin' end, 'approve_job', 'job', p_job::text, jsonb_build_object('employer', v_emp));
  perform app_private.enqueue_notification(v_emp, 'account_notice', jsonb_build_object('event', 'job_approved', 'job_id', p_job), 'approved:' || p_job);
end $$;

create or replace function app_private.set_employer_verified(p_employer uuid, p_assisted boolean default false, p_actor uuid default null) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  update public.employer_profiles set verification_level = 'verified', verified_at = app_private.clock() where user_id = p_employer;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  insert into app_private.employer_trust(user_id, assisted_onboarding, first_job_cleared_at) values (p_employer, p_assisted, app_private.clock())
    on conflict (user_id) do update set assisted_onboarding = excluded.assisted_onboarding,
      first_job_cleared_at = coalesce(app_private.employer_trust.first_job_cleared_at, excluded.first_job_cleared_at);
  perform app_private.refresh_employer_exposure(p_employer);
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (p_actor, case when p_actor is null then 'system' else 'admin' end, 'verify_employer', 'user', p_employer::text, jsonb_build_object('assisted', p_assisted));
end $$;

-- ---------- C5: seeker profile writer (skills = category slugs, languages = fixed list, no bio) ----------
create or replace function app_private.write_seeker_profile(p_uid uuid, p_skills text[], p_languages text[], p_bio text, p_area_id int, p_radius_km int) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_sk text[]; v_lg text[]; v_r int := coalesce(p_radius_km, 10);
begin
  if cardinality(coalesce(p_skills, '{}')) > 12 or exists (select 1 from unnest(coalesce(p_skills, '{}')) s where s is null) then raise exception 'INVALID_SKILLS' using errcode = 'PT422'; end if;
  select coalesce(array_agg(distinct s), '{}') into v_sk from unnest(coalesce(p_skills, '{}')) s;
  if exists (select 1 from unnest(v_sk) s where s not in (select slug from public.categories where is_active)) then raise exception 'INVALID_SKILLS' using errcode = 'PT422'; end if;
  if cardinality(coalesce(p_languages, '{}')) > 6 or exists (select 1 from unnest(coalesce(p_languages, '{}')) s where s is null) then raise exception 'INVALID_LANGUAGES' using errcode = 'PT422'; end if;
  select coalesce(array_agg(distinct l), '{}') into v_lg from unnest(coalesce(p_languages, '{}')) l;
  if exists (select 1 from unnest(v_lg) l where l not in (select jsonb_array_elements_text(app_private.cfg('languages')))) then raise exception 'INVALID_LANGUAGES' using errcode = 'PT422'; end if;
  if p_bio is not null and char_length(p_bio) > 280 then raise exception 'INVALID_BIO' using errcode = 'PT422'; end if;      -- accepted for old callers, never stored (C5)
  if v_r not between 1 and 50 then raise exception 'INVALID_RADIUS' using errcode = 'PT422'; end if;
  if p_area_id is not null and not exists (select 1 from public.areas where id = p_area_id and is_active) then raise exception 'INVALID_AREA' using errcode = 'PT422'; end if;
  insert into public.seeker_profiles(user_id, skills, languages, home_area_id, radius_km)
  values (p_uid, v_sk, v_lg, p_area_id, v_r)
  on conflict (user_id) do update set skills = excluded.skills, languages = excluded.languages,
    home_area_id = excluded.home_area_id, radius_km = excluded.radius_km, updated_at = now();
  return jsonb_build_object('ok', true);
end $$;

-- The nearest active area to a point (used when a seeker sends a point but no area; the point itself is never stored, C2).
create function app_private.nearest_area(p_lat double precision, p_lng double precision) returns int language sql stable security definer set search_path = public, extensions, pg_temp as $$
  select id from public.areas where is_active order by centroid <-> st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography limit 1 $$;
revoke execute on function app_private.nearest_area(double precision, double precision) from public, anon, authenticated;

-- ---------- C16 + C10: employer profile writer (sealed address, exposure rule) ----------
create or replace function app_private.write_employer_profile(p_uid uuid, p_business_name text, p_business_type text, p_address_text text,
                                                              p_lat double precision, p_lng double precision, p_area_id int) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_cfg jsonb := app_private.cfg('location'); v_exact geography; v_approx boolean; v_pub geography; v_addr text := nullif(trim(p_address_text), '');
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
  -- C10: approximate (the per-place published centre) for households AND for any employer who is neither verified nor has had a first job released
  v_approx := (p_business_type = 'household') or not app_private.may_expose_exact(p_uid);
  insert into app_private.employer_private(user_id, location, address_text_enc, key_id) values (p_uid, v_exact, app_private.seal(v_addr, 1), case when v_addr is null then null else 1 end)
    on conflict (user_id) do update set location = excluded.location, address_text_enc = excluded.address_text_enc, key_id = excluded.key_id;
  v_pub := case when v_approx then app_private.place_centre(v_exact, (v_cfg ->> 'approx_radius_m')::int, p_uid) else v_exact end;
  insert into public.employer_profiles(user_id, business_name, business_type, area_id, public_location, location_exposure, public_radius_m)
  values (p_uid, left(trim(p_business_name), 80), p_business_type, p_area_id, v_pub, case when v_approx then 'approx' else 'exact' end,
          case when v_approx then (v_cfg ->> 'approx_radius_m')::int else 0 end)
  on conflict (user_id) do update set business_name = excluded.business_name, business_type = excluded.business_type, area_id = excluded.area_id,
    public_location = excluded.public_location, location_exposure = excluded.location_exposure, public_radius_m = excluded.public_radius_m, updated_at = now();
  return jsonb_build_object('ok', true);
end $$;

-- ---------- C2: complete_onboarding keeps the signature; a seeker's point is validated and never stored ----------
create or replace function public.complete_onboarding(p_mode app_mode, p_display_name text, p_dob date, p_area_id int, p_lat double precision, p_lng double precision,
                                                      p_skills text[] default null, p_radius_km int default null,
                                                      p_business_name text default null, p_business_type text default null, p_address_text text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_phone text; v_h bytea; v_scr jsonb; v_ag jsonb := app_private.cfg('age_gate'); v_now timestamptz := app_private.clock();
        v_pp app_private.profile_private%rowtype; v_r jsonb; v_area int := p_area_id;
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
  if p_mode = 'seeker' then
    if v_area is null and p_lat is not null then v_area := app_private.nearest_area(p_lat, p_lng); end if;      -- C2: the point only picks an area, it is not kept
    v_r := app_private.write_seeker_profile(v_uid, p_skills, null, null, v_area, p_radius_km);
  else
    v_r := app_private.write_employer_profile(v_uid, p_business_name, p_business_type, p_address_text, p_lat, p_lng, p_area_id);
  end if;
  if (v_r ->> 'ok')::boolean is not true then return v_r; end if;
  update app_private.profile_private set date_of_birth = p_dob where user_id = v_uid;          -- C1 not approved (D22): the stored date of birth stays as it was
  update public.profiles set display_name = left(trim(p_display_name), 60), active_mode = p_mode, onboarded_at = now() where id = v_uid;
  return jsonb_build_object('ok', true, 'mode', p_mode, 'has_seeker_profile', p_mode = 'seeker', 'has_employer_profile', p_mode = 'employer');
end $$;

-- ---------- setup_space: seeker lat/lng validated, not stored; bio accepted and discarded ----------
create or replace function public.setup_space(p_mode app_mode, p_details jsonb) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_r jsonb; v_sk text[]; v_lg text[]; v_lat double precision; v_lng double precision; v_rad int; v_area int;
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
    if v_area is null and v_lat is not null then v_area := app_private.nearest_area(v_lat, v_lng); end if;          -- C2: the point only picks an area, it is not kept
    v_r := app_private.write_seeker_profile(v_uid, v_sk, v_lg, p_details ->> 'bio', v_area, v_rad);
    if (v_r ->> 'ok')::boolean is not true then return v_r; end if;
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

-- ---------- get_me: no bio; the employer summary also carries the label other people see ----------
create or replace function public.get_me() returns jsonb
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
  select jsonb_build_object('skills', to_jsonb(s.skills), 'languages', to_jsonb(s.languages), 'area_id', s.home_area_id, 'radius_km', s.radius_km)
    into v_sk from public.seeker_profiles s where s.user_id = v_uid;
  select jsonb_build_object('business_name', e.business_name, 'display_label', e.display_label, 'business_type', e.business_type, 'area_id', e.area_id,
                            'verification_level', e.verification_level, 'location_exposure', e.location_exposure)
    into v_em from public.employer_profiles e where e.user_id = v_uid;
  return jsonb_build_object('ok', true, 'user_id', v_uid, 'account_status', p.account_status, 'can_use_app', v_active, 'next_step', v_next,
    'onboarded', v_onb, 'display_name', p.display_name,
    'active_mode', case when v_onb then p.active_mode end,
    'spaces', jsonb_build_object('seeker', v_sk is not null, 'employer', v_em is not null),
    'seeker', v_sk, 'employer', v_em,
    'terms_to_accept', case when v_cur then null else jsonb_build_object('terms_version', v ->> 'terms_version', 'privacy_version', v ->> 'privacy_version') end,
    'terms_version', v ->> 'terms_version', 'privacy_version', v ->> 'privacy_version');
end $$;

-- ---------- get_public_config: the fixed language list the app picker uses ----------
create or replace function public.get_public_config() returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object('versions', app_private.cfg('versions'), 'features', app_private.cfg('features'),
    'limits', jsonb_build_object('lifecycle', app_private.cfg('lifecycle'), 'cancel_tiers', app_private.cfg('cancel_tiers'), 'jobs', app_private.cfg('jobs'),
                                 'compensation', app_private.cfg('compensation'), 'reminders', app_private.cfg('reminders')),
    'location', jsonb_build_object('approx_radius_m', app_private.cfg('location') -> 'approx_radius_m', 'band_km', app_private.cfg('location') -> 'band_km',
                                   'pilot_bbox', app_private.cfg('location') -> 'pilot_bbox'),
    'languages', app_private.cfg('languages')) $$;

-- ---------- post_job: sealed address hint; exact pin only for a verified employer or after the first job was released (C10) ----------
create or replace function public.post_job(p_job jsonb, p_client_request_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare
  v_uid uuid := app_private.uid(); v_tier text; v_loc jsonb := app_private.cfg('location'); v_jobs jsonb := app_private.cfg('jobs');
  v_title text; v_desc text; v_start timestamptz; v_end timestamptz; v_lat float; v_lng float; v_needed int; v_backup int; v_cap int;
  v_kind site_kind; v_exact geography; v_pub geography; v_expo text; v_rad int; v_scr jsonb; v_mod moderation_status := 'clear';
  v_cleared timestamptz; v_id uuid; v_old_mod moderation_status; v_emp public.employer_profiles%rowtype; v_lead int; v_hash text; v_now timestamptz := app_private.clock();
  v_hint text;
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
  v_lead := case when v_tier = 'new' then (v_jobs ->> 'min_lead_minutes_new')::int else (v_jobs ->> 'min_lead_minutes_trusted')::int end;
  if v_start < v_now + make_interval(mins => v_lead) or v_start > v_now + make_interval(days => (v_jobs ->> 'max_horizon_days')::int) then
    raise exception 'START_OUT_OF_RANGE' using errcode = 'PT422'; end if;                                            -- M-19, C-02
  if v_needed not between 1 and 100 then raise exception 'INVALID_COUNTS' using errcode = 'PT422', hint = 'needed_count'; end if;
  v_cap := case when v_tier = 'new' then (v_jobs ->> 'new_employer_max_slots')::int else (v_jobs ->> 'max_slots')::int end;
  if p_job ->> 'backup_count' is not null then v_backup := (p_job ->> 'backup_count')::int;
  else v_backup := least(case when v_needed >= (v_jobs ->> 'backup_default_min_needed')::int then (v_jobs ->> 'backup_default')::int else 0 end, greatest(0, v_cap - v_needed)); end if;
  if v_backup not between 0 and 20 then raise exception 'INVALID_COUNTS' using errcode = 'PT422', hint = 'backup_count'; end if;
  if v_needed + v_backup > v_cap then raise exception 'NEW_EMPLOYER_LIMIT' using errcode = 'PT422', hint = 'slots:' || v_cap; end if;
  if v_tier = 'new' and v_end - v_start > make_interval(hours => (v_jobs ->> 'new_employer_max_hours')::int) then
    raise exception 'NEW_EMPLOYER_LIMIT' using errcode = 'PT422', hint = 'hours'; end if;
  if not app_private.in_pilot_area(v_lat, v_lng) then raise exception 'OUTSIDE_PILOT_AREA' using errcode = 'PT422'; end if;
  v_hint := nullif(trim(left(p_job ->> 'address_hint', 200)), '');

  v_scr := app_private.screen_text(v_title || ' ' || v_desc || ' ' || coalesce(p_job ->> 'requirements', ''), 'job');
  if v_scr ->> 'decision' = 'block' then return jsonb_build_object('ok', false, 'moderation', 'blocked', 'code', 'POLICY'); end if;
  if v_scr ->> 'decision' = 'hold' then v_mod := 'held'; end if;
  insert into app_private.employer_trust(user_id) values (v_uid) on conflict do nothing;
  select first_job_cleared_at into v_cleared from app_private.employer_trust where user_id = v_uid;
  if v_tier = 'new' and v_cleared is null and coalesce((v_jobs ->> 'first_job_review')::boolean, true) then v_mod := 'held'; end if;

  -- D12 / N-01 / C10: exact pin only for premises of a non-household business whose owner is verified or has had a first job released
  v_exact := st_setsrid(st_makepoint(v_lng, v_lat), 4326)::geography;
  if v_kind = 'business_premises' and v_emp.business_type <> 'household' and app_private.may_expose_exact(v_uid) then v_expo := 'exact'; v_rad := 0; v_pub := v_exact;
  else v_expo := 'approx'; v_rad := (v_loc ->> 'approx_radius_m')::int; v_pub := app_private.place_centre(v_exact, v_rad, v_uid); end if;
  v_hash := md5(lower(regexp_replace(v_title || v_desc, '\s+', ' ', 'g')));

  insert into public.jobs(employer_id, client_request_id, category_slug, title, description, requirements, pay_type, pay_min_inr, pay_max_inr,
      start_at, end_at, public_location, public_radius_m, location_exposure, site_kind, area_id, needed_count, backup_count, photo_path,
      status, moderation_status, content_hash, published_at)
  values (v_uid, p_client_request_id, p_job ->> 'category_slug', v_title, v_desc, nullif(trim(p_job ->> 'requirements'), ''), (p_job ->> 'pay_type')::pay_type,
      (p_job ->> 'pay_min_inr')::int, (p_job ->> 'pay_max_inr')::int, v_start, v_end, v_pub, v_rad, v_expo, v_kind, (p_job ->> 'area_id')::int,
      v_needed, v_backup, p_job ->> 'photo_path', 'open', v_mod, v_hash, v_now)
  returning id into v_id;
  insert into app_private.job_private(job_id, location, address_hint_enc, key_id) values (v_id, v_exact, app_private.seal(v_hint, 1), case when v_hint is null then null else 1 end);
  insert into app_private.job_screening(job_id, score, decision, matches) values (v_id, (v_scr ->> 'score')::int, case when v_mod = 'held' then 'hold' else v_scr ->> 'decision' end, v_scr -> 'matches');
  if v_mod = 'held' then perform app_private.enqueue_notification(v_uid, 'job_held', jsonb_build_object('job_id', v_id), 'held:' || v_id); end if;
  return jsonb_build_object('ok', true, 'job_id', v_id, 'moderation', case when v_mod = 'clear' then 'clear' else 'held' end, 'backup_count', v_backup);
end $$;

-- ---------- C7: cancel_job with one 'emergency' code; the note is screened but not stored ----------
create or replace function public.cancel_job(p_job_id uuid, p_reason_code text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_job public.jobs%rowtype; v_hours numeric; v_tier int := 0; v_emerg boolean := false; v_amt int := 0;
        v_cfg jsonb := app_private.cfg('cancel_tiers'); w record; v_now timestamptz := app_private.clock(); v_rescue uuid[] := '{}'; v_w uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_reason_code not in ('no_longer_needed','weather','venue_unavailable','found_worker_elsewhere','emergency','other') then
    raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  if p_note is not null and app_private.screen_text(p_note, 'profile') ->> 'decision' <> 'clear' then
    return jsonb_build_object('ok', false, 'code', 'TEXT_REJECTED'); end if;                                    -- the note is not stored any more (C7), but a bad one is still refused
  select * into v_job from public.jobs where id = p_job_id for update;
  if not found or v_job.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_job.status not in ('draft','open','filled') or (v_job.status <> 'draft' and v_job.start_at <= v_now) then
    raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;                                             -- after start: complete_job or report
  perform 1 from public.applications where job_id = p_job_id order by id for update;
  v_hours := extract(epoch from (v_job.start_at - v_now)) / 3600.0;
  if v_job.confirmed_count > 0 then v_tier := app_private.cancel_tier(v_hours); end if;
  if v_tier > 0 then
    v_emerg := p_reason_code = 'emergency' and (select count(*) from app_private.employer_incidents where employer_id = v_uid and emergency_claimed
                  and created_at > now() - interval '90 days') < (v_cfg ->> 'emergency_claims_per_90d')::int;
    insert into app_private.employer_incidents(employer_id, job_id, kind, hours_before, tier, emergency_claimed, review_status)
    values (v_uid, p_job_id, 'job_cancel', round(v_hours, 2), v_tier, v_emerg, case when v_emerg then 'pending' else 'none' end);
    if v_tier >= 2 then
      v_amt := app_private.comp_amount(v_job, v_tier);
      insert into public.compensation_records(job_id, application_id, employer_id, worker_id, tier, amount_inr, status)
      select p_job_id, a.id, v_uid, a.seeker_id, v_tier, v_amt, (case when v_emerg then 'flagged_review' else 'owed' end)::comp_status
        from public.applications a where a.job_id = p_job_id and a.status = 'accepted';
    end if;
  end if;
  for w in select id, seeker_id, status from public.applications where job_id = p_job_id and status in ('accepted','backup','pending') order by id loop
    if w.status = 'pending' then update public.applications set status = 'rejected', decision_reason = 'job_closed', decided_at = app_private.clock() where id = w.id;
    else update public.applications set status = 'job_cancelled', accepted_period = null, decided_at = app_private.clock() where id = w.id; end if;
    perform app_private.enqueue_notification(w.seeker_id, 'job_cancelled', jsonb_build_object('job_id', p_job_id, 'tier', v_tier,
      'compensation_inr', case when w.status = 'accepted' and v_tier >= 2 and not v_emerg then v_amt else 0 end, 'under_review', v_emerg), 'jc:' || w.id);
    if w.status = 'accepted' and v_tier >= 1 then v_rescue := v_rescue || w.seeker_id; end if;
  end loop;
  update public.jobs set status = 'cancelled', cancelled_at = app_private.clock(), cancel_reason_code = p_reason_code, cancel_tier = v_tier,
         confirmed_count = 0, backup_filled = 0 where id = p_job_id;
  foreach v_w in array v_rescue loop perform app_private.start_rescue(v_w, p_job_id, v_job.start_at); end loop;
  perform app_private.mark_dirty(v_uid, 'employer');
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_uid, 'user', 'cancel_job', 'job', p_job_id::text, jsonb_build_object('tier', v_tier, 'reason', p_reason_code, 'emergency_claimed', v_emerg));
  return jsonb_build_object('status', 'cancelled', 'tier', v_tier, 'compensation_per_worker_inr', case when v_emerg then 0 else v_amt end, 'under_review', v_emerg);
end $$;

-- ---------- C2: rescue radius uses the area centre only ----------
create or replace function app_private.find_rescue_jobs(p_worker uuid, p_day date, p_exclude_job uuid default null) returns table (job_id uuid)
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
     and st_dwithin(j.public_location, (select ar.centroid from public.seeker_profiles sp join public.areas ar on ar.id = sp.home_area_id where sp.user_id = p_worker),
                    greatest((app_private.cfg('rescue') ->> 'radius_m')::int, coalesce((select sp.radius_km * 1000 from public.seeker_profiles sp where sp.user_id = p_worker), 0)))
   order by j.start_at limit (app_private.cfg('rescue') ->> 'max_jobs')::int $$;

-- ---------- C16 + C10: get_job_location unseals the hint; the real business name goes to an accepted worker only ----------
create or replace function public.get_job_location(p_application_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); a public.applications%rowtype; j public.jobs%rowtype; jp app_private.job_private%rowtype; v_name text;
begin
  perform app_private.assert_onboarded(v_uid);
  select * into a from public.applications where id = p_application_id and seeker_id = v_uid;
  select * into j from public.jobs where id = a.job_id;
  if a.id is null or a.status not in ('accepted','attended') or j.status = 'cancelled' or j.moderation_status <> 'clear'
     or app_private.is_blocked_either(v_uid, j.employer_id)
     or app_private.clock() > j.end_at + make_interval(hours => (app_private.cfg('location') ->> 'exact_after_end_hours')::int) then
    raise exception 'NOT_ACCEPTED' using errcode = 'PT403'; end if;
  select * into jp from app_private.job_private where job_id = j.id;
  if jp.job_id is null then raise exception 'NOT_ACCEPTED' using errcode = 'PT403'; end if;                 -- C4: the exact data is deleted 7 days after the job
  select business_name into v_name from public.employer_profiles where user_id = j.employer_id;
  return jsonb_build_object('lat', st_y(jp.location::geometry), 'lng', st_x(jp.location::geometry), 'address_hint', app_private.unseal(jp.address_hint_enc, coalesce(jp.key_id, 1)),
                            'employer_name', v_name);
end $$;

-- ---------- C10: feeds show the display label, never the household's name ----------
-- Same signature and column names as before: the column `employer_name` now carries employer_profiles.display_label.
create or replace function public.nearby_jobs(
  p_lat double precision, p_lng double precision, p_radius_m integer default 10000,
  p_date_from date default null, p_date_to date default null, p_category_slugs text[] default null,
  p_pay_min integer default null, p_pay_type pay_type default null, p_limit integer default 20,
  p_after_rank int default null, p_after_day date default null, p_after_dist integer default null, p_after_id uuid default null)
returns table (job_id uuid, title text, category_slug text, pay_type pay_type, pay_min_inr int, pay_max_inr int, start_at timestamptz, end_at timestamptz,
  listing_state text, spots_left int, backup_spots_left int, location_exposure text, public_radius_m int, lat double precision, lng double precision,
  distance_m int, band_lo_km int, band_hi_km int, area_id int, employer_id uuid, employer_name text, employer_rating numeric, employer_rating_count int,
  photo_path text, ist_day date, rescue_rank int, sort_dist_m int)
language sql stable security invoker set search_path = public, extensions, pg_temp as $$
  with me as (select st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography g,
                     app_private.active_rescue_day() rday, app_private.band_km() bk, app_private.clock() t0)
  select q.id, q.title, q.category_slug, q.pay_type, q.pay_min_inr, q.pay_max_inr, q.start_at, q.end_at, q.listing_state, q.spots_left, q.backup_spots_left,
         q.location_exposure, q.public_radius_m, q.lat, q.lng, q.distance_m, q.band_lo_km, q.band_hi_km, q.area_id, q.employer_id, q.employer_name,
         q.employer_rating, q.employer_rating_count, q.photo_path, q.ist_day, q.rescue_rank, q.dist from (
    select j.id, j.title, j.category_slug, j.pay_type, j.pay_min_inr, j.pay_max_inr, j.start_at, j.end_at,
           case when j.status = 'open' then 'open' else 'standby_open' end,
           (j.needed_count - j.confirmed_count)::int, (j.backup_count - j.backup_filled)::int, j.location_exposure, j.public_radius_m,
           st_y(j.public_location::geometry), st_x(j.public_location::geometry),
           case when j.location_exposure = 'exact' then (round(st_distance(j.public_location, me.g) / 100) * 100)::int end,
           (floor(st_distance(j.public_location, me.g) / 1000.0 / me.bk) * me.bk)::int, (floor(st_distance(j.public_location, me.g) / 1000.0 / me.bk) * me.bk + me.bk)::int,
           j.area_id, j.employer_id, ep.display_label, ep.rating_avg, ep.rating_count, j.photo_path, (j.start_at at time zone 'Asia/Kolkata')::date,
           case when me.rday is not null and (j.start_at at time zone 'Asia/Kolkata')::date = me.rday and j.status = 'open' and app_private.rescue_boost_ok(j.employer_id) then 0 else 1 end,
           (round(st_distance(j.public_location, me.g) / 100) * 100)::int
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
