-- =====================================================================
-- FMW | Slice 3 backend | the worker's job feed and job detail (D26, D27, BACKLOG slice 3, S3-01 to S3-73).
--  * nearby_jobs: replaced. Same leading parameters (so positional callers keep working), p_pay_type is text, new p_area_id (the server resolves the centre, the app sends no
--    coordinates) and p_beyond_m (the "Farther away" call: only jobs farther than the caller's own distance). Stable PT422 codes with a hint naming the field, never an echo.
--    Result: 24 keys (the 23 of the plan plus area_name, D27: an approximate card shows the area name). employer_id, photo_path, lat and lng are gone.
--    Step 0 finding: the live function (an invoker under RLS) listed the caller's OWN clear jobs, because jobs_select lets an owner read their own rows (S2-78 was not true for the
--    feed). Fixed here: V1 excludes the caller's own jobs in both spaces (D19).
--  * app_private.job_visible_to_seeker(job): V1, one rule for feed and detail (the feed keeps the same predicates inline so its indexes are used; a pgTAP test proves they agree).
--  * get_job(p_job_id, p_area_id): the worker's detail, 28 keys (the 27 of the plan plus area_name), identical PT404 JOB_NOT_FOUND for every job that fails V1.
--  * set_seeker_area(p_area_id): changes only the home area (upsert_seeker_profile replaces every field, so it cannot be used for "Change area").
--  * app_config.feed, returned in get_public_config().limits.feed. app_private.touch_activity (M10) is the only write the feed makes.
-- Errors: PT422 INVALID_LOCATION | INVALID_AREA | INVALID_RADIUS | INVALID_DATE_RANGE | INVALID_LIMIT | INVALID_CURSOR | INVALID_FILTER (hint = field), PT412 SEEKER_PROFILE_REQUIRED
-- (hint seeker) | AREA_REQUIRED (hint area) | NEEDS_SETUP (set_seeker_area), PT404 JOB_NOT_FOUND, PT429 RATE_LIMITED. An un-onboarded or inactive caller gets an empty feed (N-17).
-- =====================================================================

-- ---------- config ----------
insert into app_private.app_config(key, value) values ('feed', jsonb_build_object(
  'page_size', 20, 'page_max', 50, 'radius_max_m', 50000, 'min_minutes_before_start', 30, 'thin_supply_threshold', 4, 'farther_max', 5,
  'distance_options_km', jsonb_build_array(5, 10, 25, 50),
  'pay_min_options', jsonb_build_object('per_day', jsonb_build_array(500, 700, 1000), 'per_hour', jsonb_build_array(60, 100, 150), 'fixed', jsonb_build_array(1000, 3000, 5000))))
on conflict (key) do nothing;

create or replace function public.get_public_config() returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object('versions', app_private.cfg('versions'), 'features', app_private.cfg('features'),
    'limits', jsonb_build_object('lifecycle', app_private.cfg('lifecycle'), 'cancel_tiers', app_private.cfg('cancel_tiers'), 'jobs', app_private.cfg('jobs'),
                                 'compensation', app_private.cfg('compensation'), 'reminders', app_private.cfg('reminders'), 'pay', app_private.cfg('pay'), 'feed', app_private.cfg('feed')),
    'location', jsonb_build_object('approx_radius_m', app_private.cfg('location') -> 'approx_radius_m', 'band_km', app_private.cfg('location') -> 'band_km',
                                   'pilot_bbox', app_private.cfg('location') -> 'pilot_bbox'),
    'languages', app_private.cfg('languages')) $$;

-- ---------- M10: one row per user, IST day and role; the feed's only write ----------
create function app_private.touch_activity(p_role app_mode) returns void
language sql security definer set search_path = public, pg_temp as $$
  insert into app_private.activity_days(user_id, day, role) values (app_private.uid(), (app_private.clock() at time zone 'Asia/Kolkata')::date, p_role) on conflict do nothing $$;
grant execute on function app_private.touch_activity(app_mode) to authenticated;

-- ---------- V1: may this caller see this job as a worker? (the S4 handoff adds "or the caller has an application") ----------
create function app_private.job_visible_to_seeker(j public.jobs) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select app_private.caller_onboarded()
     and exists (select 1 from public.seeker_profiles s where s.user_id = app_private.uid())
     and j.employer_id <> app_private.uid()                                                                                     -- never my own post (both spaces, D19)
     and (j.status = 'open' or (j.status = 'filled' and j.backup_filled < j.backup_count))
     and j.moderation_status = 'clear'
     and j.start_at >= app_private.clock() + make_interval(mins => coalesce((app_private.cfg('feed') ->> 'min_minutes_before_start')::int, 30))
     and app_private.is_active_user(j.employer_id)
     and not app_private.is_blocked_either(app_private.uid(), j.employer_id) $$;

-- ---------- nearby_jobs ----------
drop function public.nearby_jobs(double precision, double precision, integer, date, date, text[], integer, pay_type, integer, integer, date, integer, uuid);
create function public.nearby_jobs(
  p_lat double precision default null, p_lng double precision default null, p_radius_m integer default null,
  p_date_from date default null, p_date_to date default null, p_category_slugs text[] default null, p_pay_min integer default null, p_pay_type text default null,
  p_limit integer default 20, p_after_rank integer default null, p_after_day date default null, p_after_dist integer default null, p_after_id uuid default null,
  p_area_id integer default null, p_beyond_m integer default null)
returns table (job_id uuid, title text, category_slug text, pay_type pay_type, pay_min_inr integer, pay_max_inr integer, start_at timestamptz, end_at timestamptz,
               listing_state text, spots_left integer, backup_spots_left integer, location_exposure text, public_radius_m integer,
               distance_m integer, band_lo_km integer, band_hi_km integer, area_id integer, area_name text, employer_name text, employer_rating numeric, employer_rating_count integer,
               ist_day date, rescue_rank integer, sort_dist_m integer)
language plpgsql volatile security invoker set search_path = public, extensions, pg_temp as $$
#variable_conflict use_column
declare
  v_uid uuid := app_private.uid(); v_cfg jsonb := app_private.cfg('feed'); v_box jsonb := app_private.cfg('location') -> 'pilot_bbox';
  v_home int; v_prof_rad int; v_g geography; v_rad int; v_t0 timestamptz := app_private.clock(); v_min int := coalesce((v_cfg ->> 'min_minutes_before_start')::int, 30);
  v_rmax int := coalesce((v_cfg ->> 'radius_max_m')::int, 50000); v_pmax int := coalesce((v_cfg ->> 'page_max')::int, 50); v_cur int; v_ptype pay_type; v_cats text[]; v_rday date; v_bk int := app_private.band_km();
begin
  if not app_private.caller_onboarded() then return; end if;                                                              -- N-17: no rows, no reason
  select s.home_area_id, s.radius_km into v_home, v_prof_rad from public.seeker_profiles s where s.user_id = v_uid;
  if not found then raise exception 'SEEKER_PROFILE_REQUIRED' using errcode = 'PT412', hint = 'seeker'; end if;

  if p_limit is null or p_limit not between 1 and v_pmax then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  if (p_lat is null) <> (p_lng is null) then raise exception 'INVALID_LOCATION' using errcode = 'PT422', hint = 'point'; end if;
  if p_lat is not null then
    if p_area_id is not null then raise exception 'INVALID_LOCATION' using errcode = 'PT422', hint = 'conflict'; end if;
    if not (p_lat between (v_box ->> 0)::float and (v_box ->> 2)::float and p_lng between (v_box ->> 1)::float and (v_box ->> 3)::float) then
      raise exception 'INVALID_LOCATION' using errcode = 'PT422', hint = 'bbox'; end if;                                  -- for this call only, stored nowhere (S3-73)
    v_g := st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography;
  else
    select a.centroid::geography into v_g from public.areas a where a.id = coalesce(p_area_id, v_home) and a.is_active;
    if v_g is null then
      if p_area_id is not null then raise exception 'INVALID_AREA' using errcode = 'PT422', hint = 'area'; end if;
      raise exception 'AREA_REQUIRED' using errcode = 'PT412', hint = 'area';
    end if;
  end if;
  v_rad := coalesce(p_radius_m, v_prof_rad * 1000);
  if v_rad not between 500 and v_rmax then raise exception 'INVALID_RADIUS' using errcode = 'PT422', hint = 'radius'; end if;
  if p_beyond_m is not null and p_beyond_m not between 0 and v_rmax then raise exception 'INVALID_RADIUS' using errcode = 'PT422', hint = 'beyond'; end if;
  if p_date_from in ('infinity', '-infinity') or p_date_to in ('infinity', '-infinity') or (p_date_from is not null and p_date_to is not null and (p_date_to < p_date_from or p_date_to - p_date_from > 62)) then
    raise exception 'INVALID_DATE_RANGE' using errcode = 'PT422', hint = 'range'; end if;
  if p_pay_type is not null then
    if p_pay_type not in ('per_day', 'per_hour', 'fixed') then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'pay_type'; end if;
    v_ptype := p_pay_type::pay_type;
  end if;
  if p_pay_min is not null and (v_ptype is null or p_pay_min not between 0 and 100000) then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'pay_min'; end if;
  if p_category_slugs is not null then
    if cardinality(p_category_slugs) > 11 or array_position(p_category_slugs, null) is not null then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'categories'; end if;
    if cardinality(p_category_slugs) > 0 then v_cats := p_category_slugs; end if;
  end if;
  v_cur := (p_after_rank is not null)::int + (p_after_day is not null)::int + (p_after_dist is not null)::int + (p_after_id is not null)::int;
  if v_cur not in (0, 4) or (v_cur = 4 and (p_after_rank not in (0, 1) or p_after_day in ('infinity', '-infinity'))) then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end if;

  v_rday := app_private.active_rescue_day();
  if p_after_id is null then perform app_private.touch_activity('seeker'); end if;                                         -- M10: first page only, no content stored

  return query
  select q.id, q.title, q.category_slug, q.pay_type, q.pay_min_inr, q.pay_max_inr, q.start_at, q.end_at, q.listing_state, q.spots_left, q.backup_spots_left,
         q.location_exposure, q.public_radius_m, q.distance_m, q.band_lo_km, q.band_hi_km, q.area_id, q.area_name, q.employer_name, q.employer_rating, q.employer_rating_count,
         q.ist_day, q.rescue_rank, q.dist
    from (
      select j.id, j.title, j.category_slug, j.pay_type, j.pay_min_inr, j.pay_max_inr, j.start_at, j.end_at,
             case when j.status = 'open' then 'open' else 'standby_open' end as listing_state,
             (j.needed_count - j.confirmed_count)::int as spots_left, (j.backup_count - j.backup_filled)::int as backup_spots_left, j.location_exposure, j.public_radius_m,
             case when j.location_exposure = 'exact' then (round(st_distance(j.public_location, v_g) / 100) * 100)::int end as distance_m,
             (floor(st_distance(j.public_location, v_g) / 1000.0 / v_bk) * v_bk)::int as band_lo_km,
             (floor(st_distance(j.public_location, v_g) / 1000.0 / v_bk) * v_bk + v_bk)::int as band_hi_km,
             j.area_id, ar.name as area_name, ep.display_label as employer_name,
             case when ep.rating_count > 0 then ep.rating_avg end as employer_rating, ep.rating_count as employer_rating_count,
             (j.start_at at time zone 'Asia/Kolkata')::date as ist_day,
             case when v_rday is not null and (j.start_at at time zone 'Asia/Kolkata')::date = v_rday and j.status = 'open'
                       and app_private.rescue_boost_ok(j.employer_id) then 0 else 1 end as rescue_rank,
             (round(st_distance(j.public_location, v_g) / 100) * 100)::int as dist
        from public.jobs j join public.employer_profiles ep on ep.user_id = j.employer_id left join public.areas ar on ar.id = j.area_id
       where j.status in ('open', 'filled') and j.moderation_status = 'clear' and j.start_at >= v_t0 + make_interval(mins => v_min)
         and (j.status = 'open' or j.backup_filled < j.backup_count)
         and j.employer_id <> v_uid                                                                                        -- S2-78: never my own post
         and st_dwithin(j.public_location, v_g, v_rad)
         and (p_beyond_m is null or st_distance(j.public_location, v_g) > p_beyond_m)
         and (p_date_from is null or j.start_at >= (p_date_from::timestamp at time zone 'Asia/Kolkata'))
         and (p_date_to   is null or j.start_at <  ((p_date_to + 1)::timestamp at time zone 'Asia/Kolkata'))
         and (v_cats is null or j.category_slug = any (v_cats))
         and (v_ptype is null or j.pay_type = v_ptype) and (p_pay_min is null or j.pay_max_inr >= p_pay_min)
    ) q
   where (p_after_id is null or (q.rescue_rank, q.ist_day, q.dist, q.id) > (p_after_rank, p_after_day, p_after_dist, p_after_id))
   order by q.rescue_rank, q.ist_day, q.dist, q.id
   limit p_limit;
end $$;

-- ---------- get_job: the worker's detail ----------
create function public.get_job(p_job_id uuid, p_area_id integer default null) returns jsonb
language plpgsql stable security invoker set search_path = public, extensions, pg_temp as $$
declare
  v_uid uuid := app_private.uid(); v_home int; j public.jobs%rowtype; ep public.employer_profiles%rowtype; v_g geography; v_d double precision; v_bk int := app_private.band_km();
  v_pub geometry;
begin
  if not app_private.caller_onboarded() then raise exception 'JOB_NOT_FOUND' using errcode = 'PT404'; end if;
  select s.home_area_id into v_home from public.seeker_profiles s where s.user_id = v_uid;
  if not found then raise exception 'SEEKER_PROFILE_REQUIRED' using errcode = 'PT412', hint = 'seeker'; end if;
  if p_area_id is not null and not exists (select 1 from public.areas where id = p_area_id and is_active) then raise exception 'INVALID_AREA' using errcode = 'PT422', hint = 'area'; end if;
  select * into j from public.jobs where id = p_job_id;                                                                    -- RLS applies
  if not found or not app_private.job_visible_to_seeker(j) then raise exception 'JOB_NOT_FOUND' using errcode = 'PT404'; end if;
  select * into ep from public.employer_profiles where user_id = j.employer_id;
  if not found then raise exception 'JOB_NOT_FOUND' using errcode = 'PT404'; end if;
  select a.centroid::geography into v_g from public.areas a where a.id = coalesce(p_area_id, v_home) and a.is_active;
  v_pub := j.public_location::geometry;
  if v_g is not null then v_d := st_distance(j.public_location, v_g); end if;
  return jsonb_build_object(
    'job_id', j.id, 'title', j.title, 'description', j.description, 'requirements', j.requirements, 'category_slug', j.category_slug,
    'pay_type', j.pay_type, 'pay_min_inr', j.pay_min_inr, 'pay_max_inr', j.pay_max_inr, 'start_at', j.start_at, 'end_at', j.end_at,
    'needed_count', j.needed_count, 'spots_left', (j.needed_count - j.confirmed_count), 'backup_count', j.backup_count, 'backup_spots_left', (j.backup_count - j.backup_filled),
    'listing_state', case when j.status = 'open' then 'open' else 'standby_open' end,
    'location_exposure', j.location_exposure, 'public_radius_m', j.public_radius_m, 'lat', st_y(v_pub), 'lng', st_x(v_pub),     -- the PUBLISHED point only
    'distance_m', case when j.location_exposure = 'exact' and v_d is not null then (round(v_d / 100) * 100)::int end,
    'band_lo_km', case when v_d is not null then (floor(v_d / 1000.0 / v_bk) * v_bk)::int end,
    'band_hi_km', case when v_d is not null then (floor(v_d / 1000.0 / v_bk) * v_bk + v_bk)::int end,
    'area_id', j.area_id, 'area_name', (select a.name from public.areas a where a.id = j.area_id),
    'employer_name', ep.display_label, 'employer_business_type', case when ep.business_type = 'household' then null else ep.business_type end,
    'employer_rating', case when ep.rating_count > 0 then ep.rating_avg end, 'employer_rating_count', ep.rating_count);
end $$;

-- ---------- set_seeker_area: "Change area" without touching skills, languages or radius ----------
create function public.set_seeker_area(p_area_id integer) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid();
begin
  perform app_private.assert_onboarded(v_uid);
  if not exists (select 1 from public.seeker_profiles where user_id = v_uid) then raise exception 'NEEDS_SETUP' using errcode = 'PT412', hint = 'seeker'; end if;
  if p_area_id is null or not exists (select 1 from public.areas where id = p_area_id and is_active) then raise exception 'INVALID_AREA' using errcode = 'PT422', hint = 'area'; end if;
  perform app_private.rate_limit(v_uid, 'set_seeker_area', 30, interval '1 day');
  update public.seeker_profiles set home_area_id = p_area_id, updated_at = now() where user_id = v_uid;
  return jsonb_build_object('ok', true, 'area_id', p_area_id);
end $$;

-- ---------- catalogue ----------
update app_private.rpc_catalogue set status = 'written' where name in ('nearby_jobs', 'get_job');
insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('set_seeker_area', 'written', 'S3', true) on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
