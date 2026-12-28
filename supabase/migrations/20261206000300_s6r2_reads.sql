-- =====================================================================
-- FMW | Slice 6 round 2 part 3: per-job blocked_reason (D32 #4). null, or the code apply_to_job would answer with (APPLICATIONS_PAUSED, RESTRICTED_SHORT_NOTICE, RESTRICTED_ONE_BOOKING);
-- null on a job the caller already applied to. nearby_jobs gains the column `blocked_reason` (25 keys), get_job gains `blocked_reason` and `employer_late_reason` (35 keys).
-- nearby_jobs has a new row type, so it is dropped and created again (grants come back through the catalogue).
-- =====================================================================
drop function public.nearby_jobs(double precision, double precision, integer, date, date, text[], integer, text, integer, integer, date, integer, uuid, integer, integer);
create or replace function public.nearby_jobs(
  p_lat double precision default null, p_lng double precision default null, p_radius_m integer default null,
  p_date_from date default null, p_date_to date default null, p_category_slugs text[] default null, p_pay_min integer default null, p_pay_type text default null,
  p_limit integer default 20, p_after_rank integer default null, p_after_day date default null, p_after_dist integer default null, p_after_id uuid default null,
  p_area_id integer default null, p_beyond_m integer default null)
returns table (job_id uuid, title text, category_slug text, pay_type pay_type, pay_min_inr integer, pay_max_inr integer, start_at timestamptz, end_at timestamptz,
               listing_state text, spots_left integer, backup_spots_left integer, location_exposure text, public_radius_m integer,
               distance_m integer, band_lo_km integer, band_hi_km integer, area_id integer, area_name text, employer_name text, employer_rating numeric, employer_rating_count integer,
               ist_day date, rescue_rank integer, sort_dist_m integer, blocked_reason text)
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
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
         q.ist_day, q.rescue_rank, q.dist,
         case when exists (select 1 from public.applications ax where ax.job_id = q.id and ax.seeker_id = v_uid) then null else app_private.seeker_booking_block(v_uid, q.start_at, true) end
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
         and app_private.is_active_user(j.employer_id) and not app_private.hiring_paused(j.employer_id) and not app_private.is_blocked_either(v_uid, j.employer_id)      -- what RLS did for an invoker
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

create or replace function public.get_job(p_job_id uuid, p_area_id integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare
  v_uid uuid := app_private.uid(); v_home int; j public.jobs%rowtype; ep public.employer_profiles%rowtype; a public.applications%rowtype; v_g geography; v_d double precision;
  v_bk int := app_private.band_km(); v_pub geometry; v_open boolean; v_pos int; v_max int := coalesce((app_private.cfg('limits') ->> 'apply_max_reapply')::int, 3);
begin
  if not app_private.caller_onboarded() then raise exception 'JOB_NOT_FOUND' using errcode = 'PT404'; end if;
  select s.home_area_id into v_home from public.seeker_profiles s where s.user_id = v_uid;
  if not found then raise exception 'SEEKER_PROFILE_REQUIRED' using errcode = 'PT412', hint = 'seeker'; end if;
  if p_area_id is not null and not exists (select 1 from public.areas where id = p_area_id and is_active) then raise exception 'INVALID_AREA' using errcode = 'PT422', hint = 'area'; end if;
  select * into j from public.jobs where id = p_job_id;
  if not found or not app_private.job_visible_to_seeker(j) then raise exception 'JOB_NOT_FOUND' using errcode = 'PT404'; end if;
  select * into ep from public.employer_profiles where user_id = j.employer_id;
  if not found then raise exception 'JOB_NOT_FOUND' using errcode = 'PT404'; end if;
  select * into a from public.applications where job_id = j.id and seeker_id = v_uid;
  select c.centroid::geography into v_g from public.areas c where c.id = coalesce(p_area_id, v_home) and c.is_active;
  v_pub := j.public_location::geometry;
  if v_g is not null then v_d := st_distance(j.public_location, v_g); end if;
  v_open := j.moderation_status = 'clear' and (j.status = 'open' or (j.status = 'filled' and j.backup_filled < j.backup_count))
            and j.start_at >= app_private.clock() + make_interval(mins => coalesce((app_private.cfg('feed') ->> 'min_minutes_before_start')::int, 30))
            and app_private.is_active_user(j.employer_id) and not app_private.hiring_paused(j.employer_id) and not app_private.is_blocked_either(v_uid, j.employer_id)
            and (a.id is null or (a.status = 'withdrawn' and a.cancel_kind is null and a.apply_count < v_max));
  if a.status = 'backup' then
    select count(*) into v_pos from public.applications b where b.job_id = j.id and b.status = 'backup' and (b.backup_at, b.id) <= (a.backup_at, a.id);
  end if;
  return jsonb_build_object(
    'job_id', j.id, 'title', j.title, 'description', j.description, 'requirements', j.requirements, 'category_slug', j.category_slug,
    'pay_type', j.pay_type, 'pay_min_inr', j.pay_min_inr, 'pay_max_inr', j.pay_max_inr, 'start_at', j.start_at, 'end_at', j.end_at,
    'needed_count', j.needed_count, 'spots_left', (j.needed_count - j.confirmed_count), 'backup_count', j.backup_count, 'backup_spots_left', (j.backup_count - j.backup_filled),
    'listing_state', case when j.status = 'open' then 'open' else 'standby_open' end,
    'location_exposure', j.location_exposure, 'public_radius_m', j.public_radius_m, 'lat', st_y(v_pub), 'lng', st_x(v_pub),     -- the PUBLISHED point only
    'distance_m', case when j.location_exposure = 'exact' and v_d is not null then (round(v_d / 100) * 100)::int end,
    'band_lo_km', case when v_d is not null then (floor(v_d / 1000.0 / v_bk) * v_bk)::int end,
    'band_hi_km', case when v_d is not null then (floor(v_d / 1000.0 / v_bk) * v_bk + v_bk)::int end,
    'area_id', j.area_id, 'area_name', (select r.name from public.areas r where r.id = j.area_id),
    'employer_name', ep.display_label, 'employer_business_type', case when ep.business_type = 'household' then null else ep.business_type end,
    'employer_rating', case when ep.rating_count > 0 then ep.rating_avg end, 'employer_rating_count', ep.rating_count, 'employer_cancels_late', app_private.employer_late_band(j.employer_id) is not null, 'employer_late_reason', app_private.employer_late_band(j.employer_id),
    'job_status', j.status, 'under_review', j.moderation_status <> 'clear', 'applications_open', v_open,
    'blocked_reason', case when a.id is null then app_private.seeker_booking_block(v_uid, j.start_at, true) end,
    'my_application', case when a.id is null then null else jsonb_build_object('application_id', a.id, 'status', a.status, 'applied_at', a.applied_at,
                         'confirmed', a.confirmed_at is not null, 'standby_position', v_pos,
                         'flag_at', case when a.status = 'accepted' and a.confirmed_at is null and a.unconfirmed_flagged_at is null then a.unconfirmed_flag_due_at end) end);
end $function$;

select app_private.grant_rpc_catalogue();
