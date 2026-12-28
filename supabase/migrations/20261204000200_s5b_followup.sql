-- =====================================================================
-- FMW | Slice 5b-1 follow-up (app builder gaps). New objects and CREATE OR REPLACE only; no committed migration is edited.
--  1. list_notifications rows carry job_title (screened text only: null unless the job is clear), start_at and amount_inr (money rows). Read-time, so no payload key is added
--     and a title edited by a moderator is never stale. Still no phone, address, name or reason.
--  2. flag_at ("No reply" time = the application's unconfirmed_flag_due_at, i.e. start minus flag_hours_before for a full-lead acceptance) in my_applications items and get_job.my_application,
--     only while the worker is accepted, has not said yes and has not been flagged.
--  3. remind_worker(p_application_id): the employer's "Remind". 404 NOT_FOUND (not the owner), 409 INVALID_STATE (not accepted, already said yes, prompt not sent yet, job over),
--     429 REMIND_TOO_SOON (hint = the epoch second it is allowed again; once per 2 hours per application), 429 RATE_LIMITED hint remind_worker (60 a day).
--     Writes confirm_attendance with kind 'remind' to the worker (a push: "<place> is waiting").
--  4. hide_rescue(p_hidden): hides (or un-hides) the caller's open rescue window; the feed boost stops while hidden; rescue_jobs returns hidden.
--  5. employer_waiting rows (row only, kind new | recheck, never the reason) when a new employer is sent for checking, a refused one sends again, or a checked change is staged / sent again.
-- =====================================================================

-- ---------- 1: richer list rows ----------
create or replace function public.list_notifications(p_limit integer default 30, p_before timestamptz default null, p_before_id uuid default null,
                                          p_unread_only boolean default false, p_space text default null) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_items jsonb; v_more boolean; v_lc timestamptz; v_lid uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_limit is null or p_limit not between 1 and 50 then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  if (p_before is null) <> (p_before_id is null) then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end if;
  if p_space is not null and p_space not in ('seeker', 'employer') then raise exception 'INVALID_SPACE' using errcode = 'PT422', hint = 'space'; end if;
  with q as (
    select n.id, n.type, n.space, n.payload, n.created_at, n.read_at from public.notifications n
     where n.user_id = v_uid and (p_before is null or (n.created_at, n.id) < (p_before, p_before_id))
       and (not coalesce(p_unread_only, false) or n.read_at is null) and (p_space is null or n.space = p_space)
     order by n.created_at desc, n.id desc limit p_limit + 1),
  r as (select q.*, row_number() over (order by q.created_at desc, q.id desc) rn from q)
  select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'type', r.type, 'space', r.space, 'payload', r.payload, 'created_at', r.created_at, 'read_at', r.read_at,
                              'job_title', j.title_ok, 'start_at', j.start_at,
                              'amount_inr', coalesce(nullif(case when r.payload ->> 'compensation_inr' ~ '^[0-9]{1,7}$' then (r.payload ->> 'compensation_inr')::int end, 0), m.amt))
                            order by r.rn) filter (where r.rn <= p_limit), '[]'),
         count(*) > p_limit,
         (array_agg(r.created_at order by r.rn) filter (where r.rn = p_limit))[1], (array_agg(r.id order by r.rn) filter (where r.rn = p_limit))[1]
    into v_items, v_more, v_lc, v_lid
    from r
    left join lateral (select case when jb.moderation_status = 'clear' then jb.title end as title_ok, jb.start_at from public.jobs jb
                        where r.payload ->> 'job_id' ~ '^[0-9a-f-]{36}$' and jb.id = (r.payload ->> 'job_id')::uuid) j on true
    left join lateral (select case when cr.status in ('flagged_review', 'waived', 'void') then null else cr.amount_inr end as amt from public.compensation_records cr
                        where r.payload ->> 'record_id' ~ '^[0-9a-f-]{36}$' and cr.id = (r.payload ->> 'record_id')::uuid and v_uid in (cr.worker_id, cr.employer_id)) m on true;
  return jsonb_build_object('items', v_items, 'has_more', v_more, 'next_before', case when v_more then v_lc end, 'next_before_id', case when v_more then v_lid end);
end $$;

-- ---------- 2: flag_at ----------
create or replace function public.my_applications(p_bucket text DEFAULT NULL::text, p_limit integer DEFAULT 30, p_after_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_after_id uuid DEFAULT NULL::uuid)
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
           'flag_at', case when s.status = 'accepted' and s.confirmed_at is null and s.unconfirmed_flagged_at is null and s.bucket = 'confirmed' then s.unconfirmed_flag_due_at end,
           'cancel_action', case when s.bucket = 'pending' then 'withdraw' when s.bucket = 'standby' then 'leave_standby' when s.bucket = 'confirmed' and s.start_at > v_now then 'cancel_booking' end,
           'contact_allowed', (s.status in ('accepted', 'attended') and s.jstatus <> 'cancelled' and s.jmod = 'clear' and v_now <= s.end_at + make_interval(hours => (v_c ->> 'window_hours_after_end')::int)
                              and app_private.is_active_user(s.employer_id)) or (s.status not in ('accepted', 'attended') and app_private.comp_contact_state(s.id, false) = 'available'),
           'contact_expires_at', case when s.status in ('accepted', 'attended') then s.end_at + make_interval(hours => (v_c ->> 'window_hours_after_end')::int)
                             else (select cr.created_at + make_interval(days => (app_private.cfg('compensation') ->> 'contact_days')::int) from public.compensation_records cr
                                    where cr.application_id = s.id and cr.status in ('owed', 'employer_marked_paid') order by cr.created_at desc limit 1) end,
           'notes', to_jsonb(app_private.note_codes(s.message)),
           'was_booked', s.booked_at is not null or exists (select 1 from public.compensation_records cr where cr.application_id = s.id),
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
                         'confirmed', a.confirmed_at is not null, 'standby_position', v_pos,
                         'flag_at', case when a.status = 'accepted' and a.confirmed_at is null and a.unconfirmed_flagged_at is null then a.unconfirmed_flag_due_at end) end);
end $function$;

-- ---------- 3: Remind ----------
create function public.remind_worker(p_application_id uuid) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); a public.applications%rowtype; j public.jobs%rowtype; v_last timestamptz; v_now timestamptz := app_private.clock(); v_next timestamptz;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_application_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  select * into a from public.applications where id = p_application_id;
  if found then select * into j from public.jobs where id = a.job_id; end if;
  if not found or j.employer_id is distinct from v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  perform 1 from public.applications where id = a.id for update;
  select * into a from public.applications where id = p_application_id;
  if a.status <> 'accepted' or a.confirmed_at is not null or a.confirmation_requested_at is null or j.status not in ('open', 'filled') or j.start_at <= v_now
     or app_private.is_blocked_either(v_uid, a.seeker_id) or not app_private.is_active_user(a.seeker_id) then
    raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  select max(created_at) into v_last from public.notifications where user_id = a.seeker_id and dedupe_key like 'empremind:' || a.id || ':%';
  if v_last is not null and v_last > now() - interval '2 hours' then
    raise exception 'REMIND_TOO_SOON' using errcode = 'PT429', hint = extract(epoch from v_last + interval '2 hours')::bigint::text; end if;
  perform app_private.rate_limit(v_uid, 'remind_worker', 60, interval '1 day');
  perform app_private.enqueue_notification(a.seeker_id, 'confirm_attendance', jsonb_build_object('job_id', a.job_id, 'application_id', a.id, 'kind', 'remind'),
                                           'empremind:' || a.id || ':' || (extract(epoch from now()) * 1000)::bigint);
  v_next := now() + interval '2 hours';
  return jsonb_build_object('ok', true, 'next_allowed_at', v_next);
end $$;

-- ---------- 4: hide the rescue strip ----------
alter table app_private.rescue_windows add column hidden_at timestamptz;
create or replace function app_private.active_rescue_day() returns date language sql stable security definer set search_path = public, pg_temp as $$
  select ist_day from app_private.rescue_windows where user_id = app_private.uid() and expires_at > app_private.clock() and hidden_at is null order by ist_day limit 1 $$;
create function public.hide_rescue(p_hidden boolean default true) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); n int;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_hidden is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  update app_private.rescue_windows set hidden_at = case when p_hidden then coalesce(hidden_at, now()) end where user_id = v_uid and expires_at > app_private.clock();
  get diagnostics n = row_count;
  if n = 0 then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;                       -- no open rescue window
  return jsonb_build_object('ok', true, 'hidden', p_hidden);
end $$;
create or replace function public.rescue_jobs(p_limit integer default 20) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_day date; v_items jsonb; v_hidden timestamptz;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_limit is null or p_limit not between 1 and 50 then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  select ist_day, hidden_at into v_day, v_hidden from app_private.rescue_windows where user_id = v_uid and expires_at > app_private.clock() order by ist_day limit 1;
  if v_day is null then return jsonb_build_object('day', null, 'hidden', false, 'items', '[]'::jsonb); end if;
  select coalesce(jsonb_agg(x.o order by x.start_at, x.id), '[]') into v_items from (
    select j.id, j.start_at, jsonb_build_object('job_id', j.id, 'title', j.title, 'category_slug', j.category_slug, 'pay_type', j.pay_type, 'pay_min_inr', j.pay_min_inr,
             'pay_max_inr', j.pay_max_inr, 'start_at', j.start_at, 'end_at', j.end_at, 'spots_left', (j.needed_count - j.confirmed_count),
             'area_name', ar.name, 'employer_name', ep.display_label) as o
      from app_private.find_rescue_jobs(v_uid, v_day, null) f join public.jobs j on j.id = f.job_id join public.employer_profiles ep on ep.user_id = j.employer_id
           left join public.areas ar on ar.id = j.area_id
     where not app_private.hiring_paused(j.employer_id) order by j.start_at, j.id limit p_limit) x;
  return jsonb_build_object('day', v_day, 'hidden', v_hidden is not null, 'items', v_items);
end $$;

-- ---------- 5: waiting rows ----------
create or replace function app_private.notification_space(p_user uuid, p_type notification_type, p_payload jsonb) returns text
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_emp uuid; v_sp text;
begin
  if p_type::text = any (array['employer_waiting','employer_approved','employer_refused','employer_call_missed','hiring_paused','hiring_resumed','application_received','application_withdrawn',
                               'worker_unconfirmed','mark_attendance_reminder','job_auto_completed','job_held','job_removed','job_published','compensation_reminder']) then return 'employer'; end if;
  if p_type::text = any (array['application_accepted','application_rejected','application_backup','backup_promoted','backup_released','confirm_attendance','worker_unaccepted',
                               'job_cancelled','job_reminder','same_day_rescue','paid_prompt','paid_reminder','compensation_owed','compensation_paid_prompt','saved_search_match',
                               'applications_paused']) then return 'seeker'; end if;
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

create or replace function app_private.push_text(p_id uuid, p_detail boolean, p_now timestamptz default now()) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare n public.notifications%rowtype; j public.jobs%rowtype; v_class text; v_chan text; v_t text; v_b text; v_gt constant text := 'Find My Work'; v_gb text;
        v_job text; v_place text; v_when text; v_time text; v_new boolean := false; v_conf boolean; v_amt int; v_cnt int; v_day date; v_rescue text; v_extra text[] := '{}'; v_hour int;
        v_has_job boolean; v_kind text; v_hint text; v_addr text;
begin
  select * into n from public.notifications where id = p_id;
  if not found or not app_private.push_wanted(n.type, n.payload) then return null; end if;
  v_class := case when n.type::text in ('employer_approved','employer_refused','employer_call_missed','hiring_paused') then 'account'
                  when n.type = 'confirm_attendance' and n.payload ->> 'kind' in ('prompt','nudge','remind') then 'action' else 'plain' end;
  v_gb := case v_class when 'action' then 'Please answer a question about a job.' when 'account' then 'You have an update about your account.' else 'You have a new alert.' end;
  v_chan := case when n.type::text in ('application_accepted','application_rejected','application_backup','backup_promoted','worker_unaccepted','job_cancelled','compensation_paid_prompt') then 'bookings'
                 when n.type::text in ('confirm_attendance','job_reminder','mark_attendance_reminder') then 'reminders'
                 when n.type::text in ('application_received','application_withdrawn','worker_unconfirmed','job_auto_completed','compensation_received') then 'hiring' else 'account' end;
  v_hour := extract(hour from p_now at time zone 'Asia/Kolkata')::int;
  if v_chan = 'reminders' and (v_hour >= 22 or v_hour < 6) then v_chan := 'reminders_quiet'; end if;       -- night rule: sent at once, no sound, no heads-up

  v_t := v_gt; v_b := v_gb;
  if p_detail then
    begin
      v_kind := n.payload ->> 'kind';
      v_has_job := n.payload ? 'job_id' and n.payload ->> 'job_id' ~ '^[0-9a-f-]{36}$';
      if v_has_job then
        select * into j from public.jobs where id = (n.payload ->> 'job_id')::uuid;
        if found then
          v_job := app_private.push_shorten(j.title, 28); v_when := app_private.push_when(j.start_at, p_now); v_time := app_private.push_time(j.start_at);
          select app_private.push_shorten(ep.display_label, 24) into v_place from public.employer_profiles ep where ep.user_id = j.employer_id;
          v_new := app_private.employer_tier(j.employer_id) = 'new';
          select app_private.unseal(jp.address_hint_enc, coalesce(jp.key_id, 1)) into v_hint from app_private.job_private jp where jp.job_id = j.id;
          select app_private.unseal(ep2.address_text_enc, coalesce(ep2.key_id, 1)) into v_addr from app_private.employer_private ep2 where ep2.user_id = j.employer_id;
          v_extra := array[v_hint, v_addr];
        else v_has_job := false; end if;
      end if;
      v_conf := coalesce((select a.confirmed_at is not null from public.applications a where a.id = nullif(n.payload ->> 'application_id', '')::uuid), false);

      if n.type::text in ('application_received','application_accepted','application_rejected','application_withdrawn','application_backup','backup_promoted','confirm_attendance','worker_unconfirmed',
                          'worker_unaccepted','job_cancelled','job_reminder','job_held','job_removed','job_published','account_notice','mark_attendance_reminder','job_auto_completed',
                          'compensation_paid_prompt','compensation_received') and not v_has_job then
        v_t := v_gt; v_b := v_gb;
      else
        case n.type::text
          when 'application_received' then
            if coalesce((n.payload ->> 'n')::int, 1) > 1 then v_t := (n.payload ->> 'n') || ' new applicants'; v_b := v_job || ', ' || v_when || '. Tap to review.';
            else v_t := 'New applicant'; v_b := v_job || ', ' || v_when || '. Tap to review.'; end if;
          when 'application_accepted' then
            v_t := 'You are confirmed'; v_b := v_job || ', ' || v_when || '. ' || case when v_new and not v_conf then 'Tap to say you are coming.' else 'Tap to see the details.' end;
          when 'application_backup' then
            v_t := 'You are on standby';
            v_b := case when n.payload ->> 'reason' = 'unconfirmed_swap' then 'The employer is covering ' || v_job || ', ' || v_when || '. We will tell you if a spot opens.'
                        else v_job || ', ' || v_when || '. We will tell you if a spot opens.' end;
          when 'application_rejected' then v_t := 'Not selected'; v_b := v_job || ', ' || v_when || '.';
          when 'application_withdrawn' then v_t := 'A worker cancelled'; v_b := v_job || ', ' || v_when || '.';
          when 'backup_promoted' then
            v_t := 'A spot opened'; v_b := 'You are confirmed for ' || v_job || ', ' || v_when || '. ' || case when v_new and not v_conf then 'Tap to say you can come.' else 'Tap to answer.' end;
          when 'confirm_attendance' then
            if v_kind = 'prompt' then v_t := 'Still coming?'; v_b := v_job || ', ' || v_when || '. Tap to answer.';
            elsif v_kind = 'remind' then v_t := coalesce(v_place, 'The employer') || ' is waiting'; v_b := 'Tap to say you are coming to ' || v_job || '.';
            elsif v_kind = 'nudge' then v_t := 'Please answer: still coming?'; v_b := v_job || ', ' || v_when || '. Tap to answer.';
            elsif j.start_at - p_now < interval '3 hours' then v_t := 'Starting soon'; v_b := v_job || ' starts at ' || v_time || '. Tap to say you are coming.';
            else v_t := 'Job starts at ' || v_time; v_b := v_job || ' at ' || coalesce(v_place, 'the employer') || '. Tap to say you are coming.'; end if;
          when 'job_reminder' then
            v_t := 'Job starts at ' || v_time;
            v_b := v_job || ' at ' || coalesce(v_place, 'the employer') || '. ' || case when v_new and not v_conf then 'Tap to say you are coming.' else 'Tap for details.' end;
          when 'worker_unconfirmed' then
            v_t := 'A worker has not answered'; v_b := v_job || ', ' || v_when || '. ' || case when n.payload ->> 'has_backup' = 'true' then 'You can use a backup.' else 'You can call or remove them.' end;
          when 'job_cancelled', 'worker_unaccepted' then
            v_t := case when n.type = 'job_cancelled' then 'Job cancelled' else 'Removed from a job' end;
            v_amt := coalesce((n.payload ->> 'compensation_inr')::int, 0);
            select (r.payload ->> 'count')::int, (r.payload ->> 'day')::date into v_cnt, v_day from public.notifications r
             where r.user_id = n.user_id and r.dedupe_key = 'rescue:' || n.user_id || ':' || j.id;
            v_rescue := case when coalesce(v_cnt, 0) > 0 then case v_cnt when 1 then '1 job is' else v_cnt || ' jobs are' end || ' open ' || app_private.push_day(v_day, p_now) || ' near you.' end;
            v_b := coalesce(v_place, 'The employer') || case when n.type = 'job_cancelled' then ' cancelled ' else ' removed you from ' end || v_job || '.'
                   || case when coalesce((n.payload ->> 'under_review')::boolean, false) then ' We are checking this.'
                           when v_amt > 0 then ' Owed Rs ' || v_amt || ', paid directly by the employer.' else '' end
                   || case when v_rescue is not null then ' ' || v_rescue
                           when v_amt = 0 and not coalesce((n.payload ->> 'under_review')::boolean, false) then ' This does not affect your reliability.' else '' end;
          when 'job_held' then v_t := 'Your job is being checked'; v_b := v_job || '. We will review it soon.';
          when 'job_published', 'account_notice' then v_t := 'Your job is up'; v_b := 'Workers near you can see ' || v_job || ' now.';
          when 'job_removed' then v_t := 'Your job was removed'; v_b := v_job || ' did not meet our rules. Tap for details.';
          when 'mark_attendance_reminder' then
            if coalesce((n.payload ->> 'n')::int, 1) >= 2 then v_t := 'Mark attendance'; v_b := v_job || ' closes by itself tomorrow, with no ratings.';
            else v_t := 'Did everyone come?'; v_b := 'Mark attendance for ' || v_job || '. It closes by itself in 2 days.'; end if;
          when 'job_auto_completed' then v_t := 'Job closed'; v_b := v_job || ' was closed automatically. Attendance was not marked.';
          when 'compensation_paid_prompt' then
            select amount_inr into v_amt from public.compensation_records where id = nullif(n.payload ->> 'record_id', '')::uuid;
            v_t := 'Payment marked as paid'; v_b := v_job || case when v_amt is not null then ': Rs ' || v_amt else '' end || '. Tap to say you received it.';
          when 'compensation_received' then v_t := 'Payment marked received'; v_b := 'A worker marked your payment as received for ' || v_job || '.';
          when 'employer_approved' then
            if v_kind = 'recheck' then v_t := 'Your changes are approved'; v_b := 'You can post jobs again.'; else v_t := 'You are approved'; v_b := 'You can post jobs now.'; end if;
          when 'employer_refused' then
            if v_kind = 'recheck' then v_t := 'We could not approve your change'; v_b := 'Open the app to see your options. Your jobs stay as they are.';
            else v_t := 'We could not approve you'; v_b := 'Open the app to see what to fix.'; end if;
          when 'employer_call_missed' then v_t := 'We could not reach you'; v_b := 'We will try again. Open the app for details.';
          when 'hiring_paused' then v_t := 'Hiring is paused'; v_b := 'Your booked workers keep their contact. Open the app.';
          else v_t := v_gt; v_b := v_gb;
        end case;
      end if;
    exception when others then v_t := v_gt; v_b := v_gb;        -- a missing secret, a null piece: the generic line, never a half text
    end;
    v_t := left(v_t, 38); v_b := left(v_b, 120);
    if v_t is null or v_b is null or app_private.push_unsafe(v_t || ' ' || v_b, v_extra) then v_t := v_gt; v_b := v_gb; end if;
  end if;
  return jsonb_build_object('title', v_t, 'body', v_b, 'channel', v_chan, 'silent', v_chan = 'reminders_quiet',
                            'tag', coalesce(n.dedupe_key, n.id::text),
                            'data', jsonb_strip_nulls(jsonb_build_object('type', n.type, 'notification_id', n.id, 'job_id', case when n.payload ? 'job_id' then n.payload ->> 'job_id' end)));
end $$;

create function app_private.note_employer_waiting() returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_emp uuid; v_kind text; v_at timestamptz;
begin
  if not app_private.approval_required() then return null; end if;
  if tg_table_name = 'employer_approval' then
    if new.state is distinct from 'waiting' or (tg_op = 'UPDATE' and old.state = 'waiting') then return null; end if;
    v_emp := new.user_id; v_kind := 'new'; v_at := new.submitted_at;
  else
    if tg_op = 'UPDATE' and not (new.status = 'pending' and old.status is distinct from 'pending') then return null; end if;
    v_emp := new.employer_id; v_kind := 'recheck'; v_at := new.submitted_at;
  end if;
  perform app_private.enqueue_note_only(v_emp, 'employer_waiting', jsonb_build_object('kind', v_kind),
                                        'empwait:' || v_emp || ':' || v_kind || ':' || extract(epoch from coalesce(v_at, app_private.clock()))::bigint);
  return null;
end $$;
revoke execute on function app_private.note_employer_waiting() from public, anon, authenticated;
create trigger employer_waiting_a after insert or update of state on app_private.employer_approval for each row execute function app_private.note_employer_waiting();
create trigger employer_waiting_c after insert or update of status on app_private.employer_change_requests for each row execute function app_private.note_employer_waiting();

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('remind_worker', 'written', 'S5b', true), ('hide_rescue', 'written', 'S5b', true)
  on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
