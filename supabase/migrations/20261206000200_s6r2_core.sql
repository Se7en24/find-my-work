-- =====================================================================
-- FMW | Slice 6 round 2 part 2: the worker's reliability surface (D32 #4). Expand-only; replaced functions are CREATE OR REPLACE bodies of the latest versions.
--   step_of / seeker_step        the five named steps: new | good | low | limited | paused (an expired pause falls back to the step the score gives; no numbers leave the server)
--   get_my_standing()            own step, pause end, limits in words, rating, plain-explanation codes, up to 3 disputable No-shows
--   seeker_booking_block(uuid, timestamptz, boolean)   p_applying = true also counts ONE waiting (pending) application as the active booking; the 2-argument form keeps the
--                                accept / promote meaning (Confirmed future bookings only). Standby never counts (D9). Codes unchanged: APPLICATIONS_PAUSED (hint = end, epoch s),
--                                RESTRICTED_SHORT_NOTICE (no job starting within 24 h), RESTRICTED_ONE_BOOKING
--   employer_late_band           "Cancels late" also for unsettled compensation older than 7 days (job detail only; get_job.employer_late_reason says which)
--   reliability_step rows        low / limited / good again / back (the pause is over), in the Alerts list only
--   complete_job                 unused backups released at completion get the backup credit (idempotent; the cron already credits them at the job start)
-- =====================================================================
update app_private.app_config set value = '{"unsettled_days": 7}'::jsonb || value, updated_at = now() where key = 'employer_band';

create function app_private.step_of(p_state reliability_state, p_paused timestamptz, p_score numeric, p_scored bigint) returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select case when coalesce(p_scored, 0) < (app_private.cfg('reliability') ->> 'min_scored')::int then 'new'
              when p_state = 'paused' and p_paused > app_private.clock() then 'paused'
              when p_score < (app_private.cfg('reliability') ->> 'restrict')::numeric then 'limited'
              when p_score < (app_private.cfg('reliability') ->> 'warn')::numeric then 'low' else 'good' end $$;
create function app_private.seeker_step(p_user uuid) returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select app_private.step_of(r.reliability_state, r.paused_until, r.reliability, r.scored_events)
    from (select 1) x left join public.reputation r on r.user_id = p_user and r.role = 'seeker' $$;
revoke execute on function app_private.step_of(reliability_state, timestamptz, numeric, bigint), app_private.seeker_step(uuid) from public, anon, authenticated;

create or replace function app_private.refresh_seeker(p_user uuid) returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare c jsonb := app_private.cfg('reliability'); s record; v_good numeric; v_pen numeric; v_score numeric; v_state reliability_state; v_paused timestamptz;
        v_prev public.reputation%rowtype; v_now timestamptz := app_private.clock(); v_had boolean; v_old text; v_new text; v_kind text;
begin
  select * into v_prev from public.reputation where user_id = p_user and role = 'seeker'; v_had := found;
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
  -- D32 #5: a change of step is a row in the Alerts list (never a push): low, limited, good again, or "you can apply again" when a pause is over (the pause itself is applications_paused)
  v_old := case when not v_had then 'new' when v_prev.reliability_state = 'paused' then 'paused' else app_private.step_of(v_prev.reliability_state, v_prev.paused_until, v_prev.reliability, v_prev.scored_events) end;
  v_new := app_private.step_of(v_state, v_paused, v_score, s.scored);
  v_kind := case when v_old = 'paused' and v_new <> 'paused' then 'back' when v_new = 'low' and v_old in ('new', 'good') then 'low' when v_new = 'limited' and v_old in ('new', 'good', 'low') then 'limited'
                 when v_new = 'good' and v_old in ('low', 'limited') then 'good' end;
  if v_kind is not null then perform app_private.enqueue_notification(p_user, 'reliability_step', jsonb_build_object('kind', v_kind), 'step:' || p_user || ':' || v_kind || ':' || extract(epoch from v_now)::bigint); end if;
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

-- an unrelated pause end has no event to refresh the row: this marks the rows whose pause is over so refresh_dirty writes the "you can apply again" row
create function app_private.cron_pause_ends() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare n int;
begin
  insert into app_private.reputation_dirty(user_id, role)
    select user_id, 'seeker'::app_mode from public.reputation where role = 'seeker' and reliability_state = 'paused' and paused_until <= app_private.clock() on conflict do nothing;
  get diagnostics n = row_count; return n;
end $$;
revoke execute on function app_private.cron_pause_ends() from public, anon, authenticated;
select cron.schedule('pause-ends', '*/10 * * * *', $$ select app_private.cron_pause_ends() $$);

create or replace function app_private.reliability_label(p_user uuid) returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select case app_private.seeker_step(p_user) when 'new' then 'new' when 'low' then 'low' when 'limited' then 'low' when 'paused' then 'low' end $$;   -- D17: the employer sees two words and nothing else

create function app_private.seeker_booking_block(p_seeker uuid, p_job_start timestamptz, p_applying boolean) returns text
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_step text := app_private.seeker_step(p_seeker); v_now timestamptz := app_private.clock();
begin
  if v_step = 'paused' then return 'APPLICATIONS_PAUSED'; end if;
  if v_step = 'limited' then
    if p_job_start < v_now + interval '24 hours' then return 'RESTRICTED_SHORT_NOTICE'; end if;
    if exists (select 1 from public.applications a join public.jobs j on j.id = a.job_id
                where a.seeker_id = p_seeker and j.start_at > v_now and ((a.status = 'accepted') or (p_applying and a.status = 'pending' and j.status in ('open', 'filled')))) then
      return 'RESTRICTED_ONE_BOOKING'; end if;
  end if;
  return null;
end $$;
-- the 2-argument form (accept, promote): Confirmed future bookings only
create or replace function app_private.seeker_booking_block(p_seeker uuid, p_job_start timestamptz) returns text
language sql stable security definer set search_path = public, pg_temp as $$ select app_private.seeker_booking_block(p_seeker, p_job_start, false) $$;
revoke execute on function app_private.seeker_booking_block(uuid, timestamptz), app_private.seeker_booking_block(uuid, timestamptz, boolean) from public, anon, authenticated;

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

create or replace function public.complete_job(p_job_id uuid, p_attendance jsonb)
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
  for r in update public.applications set status = 'released', decision_reason = 'unused_backup', decided_at = app_private.clock() where job_id = p_job_id and status = 'backup' returning id, seeker_id loop
    perform app_private.record_reliability_event(r.seeker_id, r.id, p_job_id, 'backup_credit');                 -- D32 #4: the small credit; idempotent (one per application)
  end loop;
  update public.jobs set status = 'completed', completed_at = app_private.clock(), backup_filled = 0 where id = p_job_id;
  perform app_private.enqueue_notification(a.seeker_id, 'rate_prompt', jsonb_build_object('job_id', p_job_id, 'application_id', a.id, 'rate_until', app_private.rating_closes_at(null, app_private.clock())), 'rate:' || a.id) from public.applications a where a.job_id = p_job_id and a.status = 'attended';
  perform app_private.enqueue_notification(a.seeker_id, 'paid_prompt', jsonb_build_object('job_id', p_job_id, 'application_id', a.id), 'paid:' || a.id) from public.applications a where a.job_id = p_job_id and a.status = 'attended';
  perform app_private.enqueue_notification(v_uid, 'rate_prompt', jsonb_build_object('job_id', p_job_id, 'rate_until', app_private.rating_closes_at(null, app_private.clock())), 'rate:emp:' || p_job_id);
  perform app_private.mark_dirty(v_uid, 'employer');
  return jsonb_build_object('job_id', p_job_id, 'status', 'completed');
end $function$;

-- ---------- "Cancels late": late cancels, or compensation still unsettled after 7 days ----------
create function app_private.employer_late_band(p_emp uuid) returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select case when l and u then 'both' when l then 'late_cancels' when u then 'unsettled_pay' end
    from (select app_private.employer_cancels_late(p_emp) l,
                 exists (select 1 from public.compensation_records c where c.employer_id = p_emp and c.status in ('owed', 'employer_marked_paid')
                            and c.created_at < app_private.clock() - make_interval(days => coalesce((app_private.cfg('employer_band') ->> 'unsettled_days')::int, 7))) u) x $$;
revoke execute on function app_private.employer_late_band(uuid) from public, anon, authenticated;

-- ---------- the worker's own standing ----------
create function public.get_my_standing() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_now timestamptz := app_private.clock(); v_step text; r public.reputation%rowtype; v_dis jsonb;
begin
  perform app_private.assert_onboarded(v_uid);
  select * into r from public.reputation where user_id = v_uid and role = 'seeker';
  v_step := app_private.seeker_step(v_uid);
  select coalesce(jsonb_agg(jsonb_build_object('application_id', x.id, 'job_title', x.title) order by x.attendance_marked_at desc, x.id), '[]') into v_dis
    from (select a.id, j.title, a.attendance_marked_at from public.applications a join public.jobs j on j.id = a.job_id
           where a.seeker_id = v_uid and a.status = 'no_show' and a.disputed_at is null and j.status = 'completed'
             and v_now <= j.completed_at + make_interval(days => (app_private.cfg('lifecycle') ->> 'dispute_window_days')::int)
           order by a.attendance_marked_at desc, a.id limit 3) x;
  return jsonb_build_object('ok', true, 'as_of', v_now, 'step', v_step,
    'paused_until', case when v_step = 'paused' then r.paused_until end,
    'limits', jsonb_build_object('one_active_booking', v_step = 'limited', 'min_notice_hours', case when v_step = 'limited' then 24 end, 'applications_paused', v_step = 'paused'),
    'rating', jsonb_build_object('avg', case when coalesce(r.rating_count, 0) > 0 then round(r.rating_sum::numeric / r.rating_count, 1) end, 'count', coalesce(r.rating_count, 0)),
    'explain', jsonb_build_object('step_code', v_step,
       'helps', jsonb_build_array('attend', 'cancel_early', 'answer_still_coming'),
       'hurts', jsonb_build_array('no_show', 'cancel_late', 'cancel_early'),
       'no_effect', jsonb_build_array('first_cancel_in_30_days', 'employer_cancelled', 'moved_to_standby', 'unused_standby', 'declined_changed_job', 'disputed_no_show'),
       'older_events_count_less', true),
    'disputable', v_dis);
end $$;

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('get_my_standing', 'written', 'S6', true) on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
