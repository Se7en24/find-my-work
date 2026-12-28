-- =====================================================================
-- FMW | D30 employer approval | part 4: a hiring pause hides the jobs and refuses new applications, accepts and promotions.
-- Contact, attendance, completion and money are NOT touched. Each function below is its previous body plus the pause predicate.
-- =====================================================================

create or replace function app_private.promote_next_backup(p_job_id uuid, p_preferred uuid default null, p_exclude uuid default null) returns uuid
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_job public.jobs%rowtype; b record; v_promoted uuid; v_seeker uuid;
begin
  select * into v_job from public.jobs where id = p_job_id;
  if v_job.status not in ('open','filled') or v_job.confirmed_count >= v_job.needed_count or v_job.start_at <= app_private.clock() or v_job.moderation_status <> 'clear'
     or app_private.hiring_paused(v_job.employer_id) then return null; end if;                                     -- D30 #9: no new workers while paused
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

create or replace function app_private.find_rescue_jobs(p_worker uuid, p_day date, p_exclude_job uuid default null) returns table (job_id uuid)
language sql stable security definer set search_path = public, extensions, pg_temp as $$
  select j.id from public.jobs j
   where j.status = 'open' and j.moderation_status = 'clear' and j.confirmed_count < j.needed_count
     and j.id is distinct from p_exclude_job
     and j.start_at > app_private.clock() + make_interval(mins => (app_private.cfg('rescue') ->> 'min_lead_minutes')::int)
     and (j.start_at at time zone 'Asia/Kolkata')::date = p_day
     and app_private.is_active_user(j.employer_id) and not app_private.is_blocked_either(j.employer_id, p_worker)
     and app_private.rescue_job_eligible(j.employer_id) and not app_private.hiring_paused(j.employer_id)
     and not exists (select 1 from public.applications a where a.seeker_id = p_worker and a.status in ('accepted','attended','no_show')
                      and a.accepted_period && tstzrange(j.start_at, j.end_at, '[)'))
     and st_dwithin(j.public_location, (select ar.centroid from public.seeker_profiles sp join public.areas ar on ar.id = sp.home_area_id where sp.user_id = p_worker),
                    greatest((app_private.cfg('rescue') ->> 'radius_m')::int, coalesce((select sp.radius_km * 1000 from public.seeker_profiles sp where sp.user_id = p_worker), 0)))
   order by j.start_at limit (app_private.cfg('rescue') ->> 'max_jobs')::int $$;

create or replace function public.nearby_jobs(
  p_lat double precision default null, p_lng double precision default null, p_radius_m integer default null,
  p_date_from date default null, p_date_to date default null, p_category_slugs text[] default null, p_pay_min integer default null, p_pay_type text default null,
  p_limit integer default 20, p_after_rank integer default null, p_after_day date default null, p_after_dist integer default null, p_after_id uuid default null,
  p_area_id integer default null, p_beyond_m integer default null)
returns table (job_id uuid, title text, category_slug text, pay_type pay_type, pay_min_inr integer, pay_max_inr integer, start_at timestamptz, end_at timestamptz,
               listing_state text, spots_left integer, backup_spots_left integer, location_exposure text, public_radius_m integer,
               distance_m integer, band_lo_km integer, band_hi_km integer, area_id integer, area_name text, employer_name text, employer_rating numeric, employer_rating_count integer,
               ist_day date, rescue_rank integer, sort_dist_m integer)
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

create or replace function app_private.job_visible_to_seeker(j public.jobs) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select app_private.caller_onboarded()
     and exists (select 1 from public.seeker_profiles s where s.user_id = app_private.uid())
     and j.employer_id <> app_private.uid()                                                                                     -- never my own post (both spaces, D19)
     and (exists (select 1 from public.applications a where a.job_id = j.id and a.seeker_id = app_private.uid())
          or ((j.status = 'open' or (j.status = 'filled' and j.backup_filled < j.backup_count))
              and j.moderation_status = 'clear'
              and j.start_at >= app_private.clock() + make_interval(mins => coalesce((app_private.cfg('feed') ->> 'min_minutes_before_start')::int, 30))
              and app_private.is_active_user(j.employer_id) and not app_private.hiring_paused(j.employer_id)
              and not app_private.is_blocked_either(app_private.uid(), j.employer_id))) $$;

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
    'employer_rating', case when ep.rating_count > 0 then ep.rating_avg end, 'employer_rating_count', ep.rating_count, 'employer_cancels_late', app_private.employer_cancels_late(j.employer_id),
    'job_status', j.status, 'under_review', j.moderation_status <> 'clear', 'applications_open', v_open,
    'my_application', case when a.id is null then null else jsonb_build_object('application_id', a.id, 'status', a.status, 'applied_at', a.applied_at,
                         'confirmed', a.confirmed_at is not null, 'standby_position', v_pos) end);
end $function$;

create or replace function public.apply_to_job(p_job_id uuid, p_message text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); v_job public.jobs%rowtype; v_app public.applications%rowtype; v_block text; v_lim jsonb := app_private.cfg('limits');
begin
  perform app_private.assert_onboarded(v_uid);
  perform app_private.rate_limit(v_uid, 'apply', (v_lim ->> 'apply_per_day')::int, interval '1 day');
  if not exists (select 1 from public.seeker_profiles where user_id = v_uid) then raise exception 'SEEKER_PROFILE_REQUIRED' using errcode = 'PT412'; end if;
  select * into v_job from public.jobs where id = p_job_id for key share;                                         -- L-09: no multixact churn on hot jobs
  -- M-04: blocked, held, removed, inactive employer, own job all look like "not found"
  if not found or v_job.moderation_status <> 'clear' or not app_private.is_active_user(v_job.employer_id)
     or app_private.hiring_paused(v_job.employer_id) or app_private.is_blocked_either(v_uid, v_job.employer_id) then raise exception 'JOB_NOT_FOUND' using errcode = 'PT404'; end if;
  if v_job.employer_id = v_uid then raise exception 'OWN_JOB' using errcode = 'PT403'; end if;
  if v_job.start_at <= app_private.clock() then raise exception 'JOB_STARTED' using errcode = 'PT409'; end if;
  if v_job.start_at < app_private.clock() + make_interval(mins => coalesce((app_private.cfg('feed') ->> 'min_minutes_before_start')::int, 30)) then raise exception 'APPLICATIONS_CLOSED' using errcode = 'PT409'; end if;   -- G31, D28
  -- E-01: a FILLED job stays applicable while a standby slot is free, until start. This is what makes D9 work in a low-volume pilot.
  if v_job.status = 'filled' and v_job.backup_filled >= v_job.backup_count then raise exception 'JOB_FULL' using errcode = 'PT409'; end if;
  if v_job.status not in ('open','filled') then raise exception 'JOB_NOT_OPEN' using errcode = 'PT409'; end if;
  v_block := app_private.seeker_booking_block(v_uid, v_job.start_at);                                              -- D13
  if v_block is not null then raise exception '%', v_block using errcode = 'PT403'; end if;
  p_message := nullif(btrim(coalesce(p_message, '')), '');                                                           -- S4-Q4: three fixed codes, no free text
  if p_message is not null and p_message !~ '^(reach_on_time|have_experience|have_bike)(,(reach_on_time|have_experience|have_bike)){0,2}$' then return jsonb_build_object('ok', false, 'code', 'MESSAGE_REJECTED'); end if;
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
  perform app_private.touch_activity('seeker');
  perform app_private.enqueue_notification(v_job.employer_id, 'application_received', jsonb_build_object('job_id', p_job_id, 'application_id', v_app.id), 'apply:' || v_app.id || ':' || v_app.apply_count);
  return jsonb_build_object('ok', true, 'application_id', v_app.id, 'standby_only', v_job.status = 'filled');
end $function$;

create or replace function public.decide_application(p_application_id uuid, p_decision text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); v_job_id uuid; v_job public.jobs%rowtype; v_app public.applications%rowtype; v_out text; v_block text;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_decision not in ('accept','reject') then raise exception 'INVALID_DECISION' using errcode = 'PT422'; end if;
  select job_id into v_job_id from public.applications where id = p_application_id;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_job from public.jobs where id = v_job_id for update;                                          -- lock order: job first
  if not found or v_job.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_app from public.applications where id = p_application_id for update;
  if v_app.status <> 'pending' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  if app_private.is_blocked_either(v_uid, v_app.seeker_id) then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;     -- M-04

  if p_decision = 'reject' then
    update public.applications set status = 'rejected', decided_at = app_private.clock(), decision_reason = 'employer' where id = v_app.id;
    perform app_private.enqueue_notification(v_app.seeker_id, 'application_rejected', jsonb_build_object('job_id', v_job.id, 'application_id', v_app.id), 'rej:' || v_app.id);
    v_out := 'rejected';
  else
    -- C-02: no accepting (and therefore no contact reveal) on a held/removed job or for an inactive seeker
    if app_private.hiring_paused(v_uid) then raise exception 'HIRING_PAUSED' using errcode = 'PT403'; end if;      -- D30 #9 (reject still works)
    if v_job.moderation_status <> 'clear' then raise exception 'JOB_UNDER_REVIEW' using errcode = 'PT403'; end if;
    if v_job.status not in ('open','filled') then raise exception 'JOB_NOT_OPEN' using errcode = 'PT409'; end if;
    if v_job.start_at <= app_private.clock() then raise exception 'JOB_STARTED' using errcode = 'PT409'; end if;
    if v_job.start_at < app_private.clock() + make_interval(mins => coalesce((app_private.cfg('feed') ->> 'min_minutes_before_start')::int, 30)) then raise exception 'APPLICATIONS_CLOSED' using errcode = 'PT409'; end if;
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
      update public.applications set status = 'backup', backup_at = app_private.next_backup_at(v_job.id), decided_at = app_private.clock(), decision_reason = 'employer' where id = v_app.id;
      update public.jobs set backup_filled = backup_filled + 1 where id = v_job.id returning * into v_job;
      perform app_private.enqueue_notification(v_app.seeker_id, 'application_backup', jsonb_build_object('job_id', v_job.id, 'application_id', v_app.id), 'bk:' || v_app.id);
      v_out := 'backup';
    else raise exception 'JOB_FULL' using errcode = 'PT409'; end if;
  end if;
  perform app_private.touch_activity('employer');
  return jsonb_build_object('application_id', v_app.id, 'outcome', v_out, 'job_id', v_job.id, 'job_status', v_job.status,
    'confirmed_count', v_job.confirmed_count, 'spots_left', v_job.needed_count - v_job.confirmed_count, 'backup_spots_left', v_job.backup_count - v_job.backup_filled);
end $function$;

select app_private.grant_rpc_catalogue();
