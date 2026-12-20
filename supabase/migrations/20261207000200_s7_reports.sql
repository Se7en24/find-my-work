-- =====================================================================
-- FMW | Slice 7 round 1 part 2: reports and the report auto-hold (D33 #1, #2). Expand-only.
--   report_content(p_target_type 'job' | 'user', p_target_id, p_reason, p_details)   reasons: scam, fee_asked, inappropriate, underage, unpaid, other
--       stored as the enum: scam and fee_asked -> scam_or_fee; inappropriate -> harassment; underage; unpaid -> no_show_or_nonpayment (only from a worker confirmed with that employer, else other); other.
--       The answer is {ok:true} in EVERY accepted-looking case: a target that does not exist, is not reachable, is the reporter's own, or was already reported by them stores nothing and answers the same.
--       Details: optional, phone numbers and digit runs of 8+ removed, cut to 300, never refused. 10 reports a day (429 RATE_LIMITED).
--   Auto-hold: 3 distinct counted reporters (account 7+ days old, an accepted application ON THAT JOB, not blocked by the employer, not a frequent false reporter) with open reports newer than the last release
--       set jobs.report_held_at: the job leaves the feed and takes no new application; confirmed workers keep contact, reminders and everything else (moderation_status is NOT touched).
--       At most 2 auto-holds per employer per week; an established employer (5+ completed jobs) is never auto-held: jobs.report_ping_at marks it for the founder list instead.
-- =====================================================================
update app_private.app_config set value = '{"reports": true, "blocks": true}'::jsonb || value, updated_at = now() where key = 'features';
insert into app_private.app_config(key, value) values ('safety', '{"report": {"min_account_days": 7, "hold_reporters": 3, "weekly_hold_cap": 2, "established_jobs": 5, "false_min_dismissed": 3, "false_share": 0.5},
                                                                  "block": {"max_blocks": 200}}') on conflict (key) do nothing;
alter table public.jobs add column report_held_at timestamptz, add column report_hold_released_at timestamptz, add column report_ping_at timestamptz;

create function app_private.scrub_report_text(p text) returns text language sql immutable set search_path = pg_catalog as $$
  select nullif(btrim(left(regexp_replace(regexp_replace(regexp_replace(coalesce(p, ''), '(\+?\s*91[\s.\-]?)?[6-9]([\s.\-]?[0-9]){9}', ' ', 'g'), '([0-9][\s.\-]?){8,}', ' ', 'g'), '\s+', ' ', 'g'), 300)), '') $$;
revoke execute on function app_private.scrub_report_text(text) from public, anon, authenticated;

-- a reporter whose reports can count: old account, an accepted application on that job, not blocked by its employer, not a frequent false reporter
create function app_private.credible_reporter(p_reporter uuid, p_job uuid) returns boolean language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_c jsonb := app_private.cfg('safety') -> 'report'; v_d int; v_t int;
begin
  if not exists (select 1 from public.profiles p where p.id = p_reporter and p.created_at <= now() - make_interval(days => (v_c ->> 'min_account_days')::int)) then return false; end if;
  if not exists (select 1 from public.applications a where a.job_id = p_job and a.seeker_id = p_reporter and a.status in ('accepted', 'attended', 'no_show')) then return false; end if;
  if app_private.is_blocked_either(p_reporter, (select employer_id from public.jobs where id = p_job)) then return false; end if;
  select count(*) filter (where status = 'dismissed'), count(*) into v_d, v_t from public.reports where reporter_id = p_reporter;
  if v_d >= (v_c ->> 'false_min_dismissed')::int and v_d::numeric / v_t > (v_c ->> 'false_share')::numeric then return false; end if;
  return true;
end $$;
revoke execute on function app_private.credible_reporter(uuid, uuid) from public, anon, authenticated;

create function public.report_content(p_target_type text, p_target_id uuid, p_reason text, p_details text default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_enum report_reason; v_job public.jobs%rowtype; v_reach boolean := false; v_counted boolean := false; v_id uuid; v_n int; v_c jsonb := app_private.cfg('safety') -> 'report';
        v_det text; v_est boolean; v_week int; v_worker boolean := false;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_target_type is null or p_target_type not in ('job', 'user') or p_target_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  if p_reason is null or p_reason not in ('scam', 'fee_asked', 'inappropriate', 'underage', 'unpaid', 'other') then raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  perform app_private.rate_limit(v_uid, 'report', coalesce((app_private.cfg('limits') ->> 'report_per_day')::int, 10), interval '1 day');
  v_det := app_private.scrub_report_text(p_details);
  if p_target_type = 'job' then
    select * into v_job from public.jobs where id = p_target_id for update;                      -- the job row first (lock order); a missing job answers like any other
    v_reach := found and v_job.employer_id <> v_uid and (exists (select 1 from public.applications a where a.job_id = v_job.id and a.seeker_id = v_uid) or app_private.job_visible_to_seeker(v_job));
    v_worker := v_reach and exists (select 1 from public.applications a where a.job_id = v_job.id and a.seeker_id = v_uid and a.status in ('accepted', 'attended', 'no_show'));
  else
    v_reach := p_target_id <> v_uid and exists (select 1 from public.applications a join public.jobs j on j.id = a.job_id
                  where (a.seeker_id = v_uid and j.employer_id = p_target_id) or (j.employer_id = v_uid and a.seeker_id = p_target_id));
    v_worker := v_reach and exists (select 1 from public.applications a join public.jobs j on j.id = a.job_id
                  where a.seeker_id = v_uid and j.employer_id = p_target_id and a.status in ('accepted', 'attended', 'no_show'));
  end if;
  if not v_reach then return jsonb_build_object('ok', true); end if;
  v_enum := case p_reason when 'scam' then 'scam_or_fee' when 'fee_asked' then 'scam_or_fee' when 'inappropriate' then 'harassment' when 'underage' then 'underage'
                          when 'unpaid' then case when v_worker then 'no_show_or_nonpayment' else 'other' end else 'other' end;
  v_counted := p_target_type = 'job' and app_private.credible_reporter(v_uid, v_job.id);
  if p_target_type = 'job' then
    insert into public.reports(reporter_id, target_type, target_job_id, reason, details, counts_toward_hold) values (v_uid, 'job', v_job.id, v_enum, v_det, v_counted)
      on conflict (reporter_id, target_job_id) where target_job_id is not null do nothing returning id into v_id;
  else
    insert into public.reports(reporter_id, target_type, target_user_id, reason, details, counts_toward_hold) values (v_uid, 'user', p_target_id, v_enum, v_det, false)
      on conflict (reporter_id, target_user_id) where target_user_id is not null do nothing returning id into v_id;
  end if;
  if v_id is null then return jsonb_build_object('ok', true); end if;                           -- a repeat: same answer, nothing stored
  if v_counted and v_job.report_held_at is null and v_job.status in ('open', 'filled') and v_job.start_at > app_private.clock() then
    select count(distinct r.reporter_id) into v_n from public.reports r where r.target_job_id = v_job.id and r.counts_toward_hold and r.status in ('open', 'reviewing')
       and (v_job.report_hold_released_at is null or r.created_at > v_job.report_hold_released_at);
    if v_n >= (v_c ->> 'hold_reporters')::int then
      v_est := coalesce((select ep.jobs_completed >= (v_c ->> 'established_jobs')::int from public.employer_profiles ep where ep.user_id = v_job.employer_id), false);
      select count(*) into v_week from app_private.audit_log where action = 'report_auto_hold' and details ->> 'employer' = v_job.employer_id::text and created_at > now() - interval '7 days';
      if v_est or v_week >= (v_c ->> 'weekly_hold_cap')::int then
        if v_job.report_ping_at is null then                                                       -- the founder list, no hold
          update public.jobs set report_ping_at = now() where id = v_job.id;
          insert into app_private.audit_log(actor_kind, action, target_type, target_id, details) values ('system', 'report_founder_ping', 'job', v_job.id::text,
            jsonb_build_object('employer', v_job.employer_id, 'why', case when v_est then 'established' else 'weekly_cap' end));
        end if;
      else
        update public.jobs set report_held_at = now() where id = v_job.id;
        insert into app_private.audit_log(actor_kind, action, target_type, target_id, details) values ('system', 'report_auto_hold', 'job', v_job.id::text, jsonb_build_object('employer', v_job.employer_id));
        perform app_private.enqueue_notification(v_job.employer_id, 'job_held', jsonb_build_object('job_id', v_job.id), 'rhold:' || v_job.id || ':' || extract(epoch from now())::bigint);
      end if;
    end if;
  end if;
  return jsonb_build_object('ok', true);
end $$;

-- ---------- the hold is a separate marker: feed, detail for strangers and NEW applications only ----------
create or replace function app_private.job_visible_to_seeker(j public.jobs) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select app_private.caller_onboarded()
     and exists (select 1 from public.seeker_profiles s where s.user_id = app_private.uid())
     and j.employer_id <> app_private.uid()                                                                                     -- never my own post (both spaces, D19)
     and ((exists (select 1 from public.applications a where a.job_id = j.id and a.seeker_id = app_private.uid()) and not app_private.is_blocked_either(app_private.uid(), j.employer_id))
          or ((j.status = 'open' or (j.status = 'filled' and j.backup_filled < j.backup_count))
              and j.moderation_status = 'clear' and j.report_held_at is null
              and j.start_at >= app_private.clock() + make_interval(mins => coalesce((app_private.cfg('feed') ->> 'min_minutes_before_start')::int, 30))
              and app_private.is_active_user(j.employer_id) and not app_private.hiring_paused(j.employer_id)
              and not app_private.is_blocked_either(app_private.uid(), j.employer_id))) $$;


create or replace function app_private.find_rescue_jobs(p_worker uuid, p_day date, p_exclude_job uuid default null) returns table (job_id uuid)
language sql stable security definer set search_path = public, extensions, pg_temp as $$
  select j.id from public.jobs j
   where j.status = 'open' and j.moderation_status = 'clear' and j.report_held_at is null and j.confirmed_count < j.needed_count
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
       where j.status in ('open', 'filled') and j.moderation_status = 'clear' and j.report_held_at is null and j.start_at >= v_t0 + make_interval(mins => v_min)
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
  if not found or v_job.moderation_status <> 'clear' or v_job.report_held_at is not null or not app_private.is_active_user(v_job.employer_id)
     or app_private.hiring_paused(v_job.employer_id) or app_private.is_blocked_either(v_uid, v_job.employer_id) then raise exception 'JOB_NOT_FOUND' using errcode = 'PT404'; end if;
  if v_job.employer_id = v_uid then raise exception 'OWN_JOB' using errcode = 'PT403'; end if;
  if v_job.start_at <= app_private.clock() then raise exception 'JOB_STARTED' using errcode = 'PT409'; end if;
  if v_job.start_at < app_private.clock() + make_interval(mins => coalesce((app_private.cfg('feed') ->> 'min_minutes_before_start')::int, 30)) then raise exception 'APPLICATIONS_CLOSED' using errcode = 'PT409'; end if;   -- G31, D28
  -- E-01: a FILLED job stays applicable while a standby slot is free, until start. This is what makes D9 work in a low-volume pilot.
  if v_job.status = 'filled' and v_job.backup_filled >= v_job.backup_count then raise exception 'JOB_FULL' using errcode = 'PT409'; end if;
  if v_job.status not in ('open','filled') then raise exception 'JOB_NOT_OPEN' using errcode = 'PT409'; end if;
  v_block := app_private.seeker_booking_block(v_uid, v_job.start_at, true);                                              -- D13
  if v_block = 'APPLICATIONS_PAUSED' then raise exception '%', v_block using errcode = 'PT403', hint = (select extract(epoch from r.paused_until)::bigint::text from public.reputation r where r.user_id = v_uid and r.role = 'seeker'); end if;   -- the end of the pause, epoch seconds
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

drop policy jobs_select on public.jobs;
create policy jobs_select on public.jobs for select to authenticated using (
  employer_id = (select app_private.uid()) or (app_private.is_applicant(id) and not app_private.is_blocked_either((select app_private.uid()), employer_id))
  or ((select app_private.caller_onboarded()) and status in ('open','filled') and moderation_status = 'clear' and report_held_at is null and app_private.is_active_user(employer_id)
      and not app_private.is_blocked_either((select app_private.uid()), employer_id)));

create or replace function app_private.notification_space(p_user uuid, p_type notification_type, p_payload jsonb) returns text
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_emp uuid; v_sp text;
begin
  if p_type::text = any (array['employer_waiting','employer_approved','employer_refused','employer_call_missed','hiring_paused','hiring_resumed','application_received','application_withdrawn',
                               'worker_unconfirmed','mark_attendance_reminder','job_auto_completed','job_held','job_removed','job_published','compensation_reminder']) then return 'employer'; end if;
  if p_type::text = any (array['application_accepted','application_rejected','application_backup','backup_promoted','backup_released','confirm_attendance','worker_unaccepted',
                               'job_cancelled','job_reminder','same_day_rescue','paid_prompt','paid_reminder','compensation_owed','compensation_paid_prompt','saved_search_match','dispute_resolved',
                               'applications_paused']) then return 'seeker'; end if;
  if p_type::text = 'report_outcome' then return case when exists (select 1 from public.applications where seeker_id = p_user) then 'seeker' else 'employer' end; end if;
  -- shared types: decided by who the user is on the job or the money record
  if p_payload ? 'job_id' and p_payload ->> 'job_id' ~ '^[0-9a-f-]{36}$' then
    select employer_id into v_emp from public.jobs where id = (p_payload ->> 'job_id')::uuid;
    if found then return case when v_emp = p_user then 'employer' else 'seeker' end; end if;
  end if;
  if p_payload ? 'record_id' and p_payload ->> 'record_id' ~ '^[0-9a-f-]{36}$' then
    select case when worker_id = p_user then 'seeker' else 'employer' end into v_sp from public.compensation_records where id = (p_payload ->> 'record_id')::uuid;
    if found then return v_sp; end if;
  end if;
  if p_payload ? 'application_id' and p_payload ->> 'application_id' ~ '^[0-9a-f-]{36}$' then
    select case when j.employer_id = p_user then 'employer' else 'seeker' end into v_sp
      from public.applications a join public.jobs j on j.id = a.job_id where a.id = (p_payload ->> 'application_id')::uuid;
    if found then return v_sp; end if;
  end if;
  return 'seeker';
end $$;

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('report_content', 'written', 'S7', true) on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
