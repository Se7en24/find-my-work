-- =====================================================================
-- FMW | Slice 5a round 1 backend | part 2: the read side (D29, UX_FLOWS 2.20.7, 2.20.8, 2.20.11).
--  * exception B in the lists: list_applicants.contact_state and my_applications.contact_allowed follow get_contact for a cancelled or removed pair that is owed (same gates, no number).
--  * my_applications: bucket 'done' (attended, no_show, accepted on a completed job); an accepted booking whose job has ended but is not completed stays Confirmed (awaiting_completion);
--    new keys outcome, awaiting_completion, completed_at, closed_automatically, compensation_id, rescue_day, closed_reason; compensation_status is the server word (null for waived or void), no amount under review.
--  * list_applicants: marked workers (attended, no_show) are in the confirmed group; job header completed_at, auto_closed, can_complete, auto_complete_at; item attendance, attendance_marked_at,
--    can_correct_until, disputed.
--  * get_job gains employer_cancels_late (a yes or no) (33 keys).
--  * complete_job: every entry needs a uuid application_id and a boolean attended (null or missing is INVALID_PAYLOAD, a duplicate or an id that is not an accepted worker of the job too);
--    mark_attendance after the 48 hours answers CORRECTION_WINDOW_CLOSED. Unused backups are released at the START of the job (release_unused_backups, kept: the gap analysis recommendation).
-- =====================================================================

drop function app_private.employer_contact_state(public.application_status, uuid, timestamptz, public.jobs);
create function app_private.employer_contact_state(p_app uuid, p_status public.application_status, p_seeker uuid, p_confirmed_at timestamptz, j public.jobs) returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select case when p_status in ('accepted', 'attended') then
           case when j.status = 'cancelled' or j.moderation_status <> 'clear' then 'none'
                when app_private.clock() > j.end_at + make_interval(hours => (app_private.cfg('contact') ->> 'window_hours_after_end')::int) then 'expired'
                when not app_private.is_active_user(p_seeker) then 'none'
                when coalesce((app_private.cfg('contact') ->> 'new_employer_gate')::boolean, true) and app_private.employer_tier(j.employer_id) = 'new' and p_confirmed_at is null then 'waiting_worker_confirm'
                else 'available' end
         else app_private.comp_contact_state(p_app, true) end $$;

CREATE OR REPLACE FUNCTION public.list_applicants(p_job_id uuid, p_status text DEFAULT NULL::text, p_limit integer DEFAULT 30, p_after_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_after_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); j public.jobs%rowtype; v_max int := coalesce((app_private.cfg('apply') ->> 'page_max')::int, 50); v_items jsonb; v_more boolean; v_next jsonb; v_counts jsonb;
        v_statuses public.application_status[];
begin
  perform app_private.assert_onboarded(v_uid);
  if p_limit is null or p_limit not between 1 and v_max then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  if p_status is not null and p_status not in ('pending', 'confirmed', 'backup', 'closed') then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'status'; end if;
  if (p_after_at is null) <> (p_after_id is null) then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end if;
  select * into j from public.jobs where id = p_job_id;
  if not found or j.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  v_statuses := case p_status when 'pending' then array['pending'] when 'confirmed' then array['accepted', 'attended', 'no_show'] when 'backup' then array['backup']
                              when 'closed' then array['rejected', 'released', 'job_cancelled', 'withdrawn'] else null end::public.application_status[];

  with v as (                                                                                          -- what the owner may see: not blocked, and not a pending application that was withdrawn
    select a.* from public.applications a
     where a.job_id = j.id and not app_private.is_blocked_either(v_uid, a.seeker_id) and (a.status <> 'withdrawn' or a.decision_reason is not null)),
  c as (select jsonb_build_object('pending', count(*) filter (where status = 'pending'), 'confirmed', count(*) filter (where status in ('accepted', 'attended', 'no_show')),
                                  'backup', count(*) filter (where status = 'backup'), 'closed', count(*) filter (where status in ('rejected', 'released', 'job_cancelled', 'withdrawn'))) x from v),
  q as (
    select v.*, case when p_status = 'backup' then v.backup_at else v.applied_at end sk,
           (select count(*) from public.applications b where b.job_id = v.job_id and b.status = 'backup' and (b.backup_at, b.id) <= (v.backup_at, v.id)) bpos
      from v where (v_statuses is null or v.status = any (v_statuses))
       and (p_after_id is null or ((case when p_status = 'backup' then v.backup_at else v.applied_at end), v.id) > (p_after_at, p_after_id))
     order by (case when p_status = 'backup' then v.backup_at else v.applied_at end), v.id limit p_limit + 1),
  r as (select q.*, row_number() over (order by q.sk, q.id) rn from q)
  select (select x from c),
         coalesce(jsonb_agg(jsonb_build_object(
           'application_id', r.id, 'status', r.status, 'applied_at', r.applied_at, 'decided_at', r.decided_at,
           'display_name', app_private.applicant_display_name((select p.display_name from public.profiles p where p.id = r.seeker_id)),
           'reliability_label', app_private.reliability_label(r.seeker_id),
           'rating_avg', (select case when rp.rating_count > 0 then round(rp.rating_sum::numeric / rp.rating_count, 1) end from public.reputation rp where rp.user_id = r.seeker_id and rp.role = 'seeker'),
           'rating_count', coalesce((select rp.rating_count from public.reputation rp where rp.user_id = r.seeker_id and rp.role = 'seeker'), 0),
           'jobs_done', coalesce((select rp.jobs_attended from public.reputation rp where rp.user_id = r.seeker_id and rp.role = 'seeker'), 0),
           'notes', to_jsonb(app_private.note_codes(r.message)),
           'backup_position', case when r.status = 'backup' then r.bpos end,
           'said_yes', r.confirmed_at is not null and r.status in ('accepted', 'attended'),
           'confirmed_coming_at', case when r.status in ('accepted', 'attended') then r.confirmed_at end,
           'contact_state', app_private.employer_contact_state(r.id, r.status, r.seeker_id, r.confirmed_at, j),
           'can_unaccept', r.status = 'accepted' and j.start_at > app_private.clock(),
           'attendance', case r.status when 'attended' then 'attended' when 'no_show' then 'no_show' end, 'attendance_marked_at', r.attendance_marked_at,
           'can_correct_until', case when j.status = 'completed' and not j.auto_closed and r.status in ('attended', 'no_show')
                                     and r.attendance_marked_at >= app_private.clock() - make_interval(hours => (app_private.cfg('lifecycle') ->> 'correction_hours')::int)
                                then r.attendance_marked_at + make_interval(hours => (app_private.cfg('lifecycle') ->> 'correction_hours')::int) end,
           'disputed', r.disputed_at is not null and r.dispute_resolved_at is null,
           'can_swap', r.status = 'accepted' and r.unconfirmed_flagged_at is not null and r.confirmed_at is null and j.backup_filled > 0 and j.start_at > app_private.clock())
           order by r.rn) filter (where r.rn <= p_limit), '[]'),
         bool_or(r.rn > p_limit),
         (select jsonb_build_object('at', l.sk, 'id', l.id) from r l where l.rn = p_limit and exists (select 1 from r m where m.rn = p_limit + 1))
    into v_counts, v_items, v_more, v_next from r;
  perform app_private.touch_activity('employer');
  return jsonb_build_object('ok', true, 'job', jsonb_build_object('job_id', j.id, 'title', j.title, 'status', j.status, 'start_at', j.start_at, 'end_at', j.end_at, 'needed_count', j.needed_count,
           'confirmed_count', j.confirmed_count, 'backup_count', j.backup_count, 'backup_filled', j.backup_filled, 'under_review', j.moderation_status <> 'clear', 'completed_at', j.completed_at, 'auto_closed', j.auto_closed,
           'can_complete', j.status in ('open', 'filled') and j.confirmed_count > 0 and j.moderation_status = 'clear' and app_private.clock() >= j.end_at,
           'auto_complete_at', case when j.status in ('open', 'filled') and j.confirmed_count > 0 then j.end_at + make_interval(hours => (app_private.cfg('lifecycle') ->> 'auto_complete_hours')::int) end),
         'counts', v_counts, 'items', v_items, 'next_cursor', coalesce(v_next, 'null'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.my_applications(p_bucket text DEFAULT NULL::text, p_limit integer DEFAULT 30, p_after_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_after_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); v_max int := coalesce((app_private.cfg('apply') ->> 'page_max')::int, 50); v_now timestamptz := app_private.clock(); v_items jsonb; v_next jsonb; v_counts jsonb;
        v_desc boolean := coalesce(p_bucket, 'all') in ('pending', 'done', 'closed', 'all'); v_rel jsonb := app_private.cfg('reliability'); v_c jsonb := app_private.cfg('contact');
begin
  perform app_private.assert_onboarded(v_uid);
  if p_limit is null or p_limit not between 1 and v_max then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  if p_bucket is not null and p_bucket not in ('confirmed', 'pending', 'standby', 'done', 'closed') then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'bucket'; end if;
  if (p_after_at is null) <> (p_after_id is null) then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end if;

  with m as (
    select a.*, j.title, j.category_slug, j.pay_type, j.pay_min_inr, j.pay_max_inr, j.start_at, j.end_at, j.status jstatus, j.moderation_status jmod, j.location_exposure, j.area_id, j.employer_id,
           j.backup_filled, j.confirmed_count, j.needed_count, j.completed_at jcompleted, j.auto_closed jauto,
           case when a.status = 'accepted' and j.status in ('open', 'filled') then 'confirmed'
                when a.status in ('attended', 'no_show') or (a.status = 'accepted' and j.status = 'completed') then 'done'
                when a.status = 'pending' and j.status in ('open', 'filled') and j.start_at > v_now then 'pending'
                when a.status = 'backup' and j.status in ('open', 'filled') and j.start_at > v_now then 'standby'
                else 'closed' end bucket
      from public.applications a join public.jobs j on j.id = a.job_id where a.seeker_id = v_uid),
  c as (select jsonb_build_object('confirmed', count(*) filter (where bucket = 'confirmed'), 'pending', count(*) filter (where bucket = 'pending'),
                                  'standby', count(*) filter (where bucket = 'standby'), 'done', count(*) filter (where bucket = 'done'), 'closed', count(*) filter (where bucket = 'closed')) x from m),
  q as (
    select m.*, case when m.bucket in ('confirmed', 'standby') and p_bucket is not null then m.start_at when m.bucket = 'pending' and p_bucket = 'pending' then m.applied_at when m.bucket = 'done' and p_bucket = 'done' then m.end_at else m.updated_at end sk
      from m where (p_bucket is null or m.bucket = p_bucket)),
  r as (select q.*, row_number() over (order by (case when v_desc then q.sk end) desc nulls last, (case when v_desc then q.id end) desc nulls last, (case when not v_desc then q.sk end) asc nulls last, (case when not v_desc then q.id end) asc) rn from q
         where p_after_id is null or (case when v_desc then (q.sk, q.id) < (p_after_at, p_after_id) else (q.sk, q.id) > (p_after_at, p_after_id) end)),
  s as (select r.* from r where r.rn <= p_limit + 1)
  select (select x from c),
         coalesce(jsonb_agg(jsonb_build_object(
           'application_id', s.id, 'job_id', s.job_id, 'bucket', s.bucket, 'status', s.status, 'applied_at', s.applied_at, 'decided_at', s.decided_at,
           'job', jsonb_build_object('title', s.title, 'category_slug', s.category_slug, 'pay_type', s.pay_type, 'pay_min_inr', s.pay_min_inr, 'pay_max_inr', s.pay_max_inr,
                                     'start_at', s.start_at, 'end_at', s.end_at, 'job_status', s.jstatus, 'under_review', s.jmod <> 'clear', 'location_exposure', s.location_exposure,
                                     'area_name', (select ar.name from public.areas ar where ar.id = s.area_id)),
           'employer_name', (select ep.display_label from public.employer_profiles ep where ep.user_id = s.employer_id),
           'standby_position', case when s.status = 'backup' then (select count(*) from public.applications b where b.job_id = s.job_id and b.status = 'backup' and (b.backup_at, b.id) <= (s.backup_at, s.id)) end,
           'moved_up', s.promoted_at is not null and s.status = 'accepted',
           'can_confirm', s.status = 'accepted' and s.confirmed_at is null and s.start_at > v_now and s.jmod = 'clear' and s.jstatus in ('open', 'filled'),
           'confirmed_at', s.confirmed_at,
           'cancel_action', case when s.bucket = 'pending' then 'withdraw' when s.bucket = 'standby' then 'leave_standby' when s.bucket = 'confirmed' and s.start_at > v_now then 'cancel_booking' end,
           'contact_allowed', (s.status in ('accepted', 'attended') and s.jstatus <> 'cancelled' and s.jmod = 'clear' and v_now <= s.end_at + make_interval(hours => (v_c ->> 'window_hours_after_end')::int)
                              and app_private.is_active_user(s.employer_id)) or (s.status not in ('accepted', 'attended') and app_private.comp_contact_state(s.id, false) = 'available'),
           'contact_expires_at', case when s.status in ('accepted', 'attended') then s.end_at + make_interval(hours => (v_c ->> 'window_hours_after_end')::int)
                             else (select cr.created_at + make_interval(days => (app_private.cfg('compensation') ->> 'contact_days')::int) from public.compensation_records cr
                                    where cr.application_id = s.id and cr.status in ('owed', 'employer_marked_paid') order by cr.created_at desc limit 1) end,
           'notes', to_jsonb(app_private.note_codes(s.message)),
           'compensation_id', (select cr.id from public.compensation_records cr where cr.application_id = s.id and cr.status in ('owed', 'employer_marked_paid', 'flagged_review', 'received') order by cr.created_at desc limit 1),
           'compensation_status', (select app_private.comp_state(cr.status, cr.auto_settled) from public.compensation_records cr where cr.application_id = s.id order by cr.created_at desc limit 1),
           'compensation_inr', (select case when cr.status in ('flagged_review', 'waived', 'void') then null else cr.amount_inr end from public.compensation_records cr where cr.application_id = s.id order by cr.created_at desc limit 1),
           'outcome', case when s.status = 'attended' then 'attended' when s.status = 'no_show' then 'no_show' when s.bucket = 'done' then 'not_marked' end,
           'awaiting_completion', s.status = 'accepted' and s.jstatus in ('open', 'filled') and s.end_at <= v_now,
           'completed_at', s.jcompleted, 'closed_automatically', s.jauto and s.jstatus = 'completed',
           'rescue_day', (select rw.ist_day from app_private.rescue_windows rw where rw.user_id = v_uid and rw.source_job_id = s.job_id and rw.expires_at > v_now limit 1),
           'closed_reason', case when s.bucket <> 'closed' then null when s.status = 'rejected' then 'not_selected' when s.status = 'job_cancelled' then 'job_cancelled'
                                  when s.status = 'released' then (case s.decision_reason when 'unused_backup' then 'not_needed' when 'employer_unaccepted' then 'removed' else 'released' end)
                                  when s.status = 'withdrawn' then 'withdrew' when s.status in ('pending', 'backup') then 'job_ended' end)
           order by s.rn) filter (where s.rn <= p_limit), '[]'),
         (select jsonb_build_object('at', l.sk, 'id', l.id) from s l where l.rn = p_limit and exists (select 1 from s n where n.rn = p_limit + 1))
    into v_counts, v_items, v_next from s;
  perform app_private.touch_activity('seeker');
  return jsonb_build_object('ok', true, 'as_of', v_now, 'counts', v_counts, 'items', v_items, 'next_cursor', coalesce(v_next, 'null'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.get_job(p_job_id uuid, p_area_id integer DEFAULT NULL::integer)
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
            and app_private.is_active_user(j.employer_id) and not app_private.is_blocked_either(v_uid, j.employer_id)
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

CREATE OR REPLACE FUNCTION public.mark_attendance(p_application_id uuid, p_attended boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); v_a public.applications%rowtype; v_j public.jobs%rowtype; v_now timestamptz := app_private.clock();
begin
  perform app_private.assert_onboarded(v_uid);
  select * into v_j from public.jobs where id = (select job_id from public.applications where id = p_application_id) for update;
  if not found or v_j.employer_id <> v_uid or v_j.status <> 'completed' then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_a from public.applications where id = p_application_id for update;
  if v_a.status not in ('attended','no_show') or exists (select 1 from public.ratings where application_id = v_a.id and visible_at <= v_now) then
    raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  if v_a.attendance_marked_at < v_now - make_interval(hours => (app_private.cfg('lifecycle') ->> 'correction_hours')::int) then
    raise exception 'CORRECTION_WINDOW_CLOSED' using errcode = 'PT409'; end if;                                  -- UX 2.20.11: the rows go read only
  if (v_a.status = 'attended') = p_attended then return jsonb_build_object('status', v_a.status); end if;
  update public.applications set status = case when p_attended then 'attended'::application_status else 'no_show' end,
         paid_confirmed_at = case when p_attended then paid_confirmed_at else null end,
         disputed_at = case when p_attended then null else disputed_at end where id = v_a.id;
  update app_private.reliability_events set voided = true where application_id = v_a.id and kind in ('attended','no_show') and not voided;
  perform app_private.record_reliability_event(v_a.seeker_id, v_a.id, v_j.id, case when p_attended then 'attended' else 'no_show' end::reliability_event_kind);
  perform app_private.mark_dirty(v_uid, 'employer');
  return jsonb_build_object('status', case when p_attended then 'attended' else 'no_show' end);
end $function$;

CREATE OR REPLACE FUNCTION public.complete_job(p_job_id uuid, p_attendance jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); v_job public.jobs%rowtype; r record; v_missing int;
begin
  perform app_private.assert_onboarded(v_uid);
  if jsonb_typeof(p_attendance) <> 'array' or jsonb_array_length(p_attendance) > 200 then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;   -- L-10
  if exists (select 1 from jsonb_array_elements(p_attendance) e where jsonb_typeof(e) <> 'object' or jsonb_typeof(e -> 'application_id') is distinct from 'string'
               or (e ->> 'application_id') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' or jsonb_typeof(e -> 'attended') is distinct from 'boolean')
     or (select count(*) <> count(distinct e ->> 'application_id') from jsonb_array_elements(p_attendance) e) then
    raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;                                       -- D29: explicit marks only, no null, no duplicate
  select * into v_job from public.jobs where id = p_job_id for update;
  if not found or v_job.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_job.status not in ('open','filled') or v_job.confirmed_count < 1 or v_job.moderation_status <> 'clear' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  if app_private.clock() < v_job.end_at then raise exception 'NOT_ENDED' using errcode = 'PT409'; end if;                  -- C-02: not before the end
  perform 1 from public.applications where job_id = p_job_id order by id for update;
  if exists (select 1 from jsonb_array_elements(p_attendance) e where not exists (select 1 from public.applications a where a.id = (e ->> 'application_id')::uuid and a.job_id = p_job_id and a.status = 'accepted')) then
    raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;                                       -- a backup, a stranger or an unknown id is not a confirmed worker of this job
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
end $function$;

select app_private.grant_rpc_catalogue();
