-- =====================================================================
-- FMW | Slice 4 backend | part 2: the write path gets its S4 rules (D28), get_job becomes application-aware, applications leaves the clients' direct reach.
--  * apply_to_job: the note is only the three fixed codes (reach_on_time, have_experience, have_bike; comma separated, else {ok:false, code:MESSAGE_REJECTED}); applications close
--    feed.min_minutes_before_start (30) before the start: APPLICATIONS_CLOSED PT409 (JOB_STARTED stays for a start that has passed); JOB_FULL, ALREADY_APPLIED, ALREADY_WITHDRAWN as before.
--  * decide_application: accepting inside the cut-off is APPLICATIONS_CLOSED; rejecting is always allowed.
--  * withdraw_application: the employer notification no longer carries the early/late kind (S4-Q20).
--  * unaccept_worker: tiers 2 and 3 answer REMOVAL_UNAVAILABLE (PT409, hint contact_support) until cancel_tiers.remove_tiers_2_3_enabled is true (slice 5a); the UI reasons
--    not_responding, worker_asked and emergency are accepted. The swap path (reason unconfirmed) is unchanged.
--  * touch_activity (M10): seeker role on apply, withdraw, confirm; employer role on decide, unaccept, list_applicants; seeker on my_applications.
--  * get_job: the caller's own application, job_status, under_review, applications_open; an applicant can open the job in every state (the helper admits "has an application").
--  * applications: SELECT is revoked from clients (employers could read cancel_kind, apply_count and seeker_id). Reads go through list_applicants and my_applications.
-- =====================================================================

CREATE OR REPLACE FUNCTION public.apply_to_job(p_job_id uuid, p_message text DEFAULT NULL::text)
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
     or app_private.is_blocked_either(v_uid, v_job.employer_id) then raise exception 'JOB_NOT_FOUND' using errcode = 'PT404'; end if;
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

CREATE OR REPLACE FUNCTION public.withdraw_application(p_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); v_job_id uuid; v_job public.jobs%rowtype; v_app public.applications%rowtype; v_kind text; v_promoted uuid; v_excused boolean := false;
        v_free boolean := false; v_rel jsonb := app_private.cfg('reliability'); v_now timestamptz := app_private.clock();
begin
  perform app_private.assert_onboarded(v_uid);
  select job_id into v_job_id from public.applications where id = p_application_id and seeker_id = v_uid;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_job from public.jobs where id = v_job_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_app from public.applications where id = p_application_id for update;
  if v_app.status = 'pending' then update public.applications set status = 'withdrawn' where id = v_app.id;
  elsif v_app.status = 'backup' then
    update public.applications set status = 'withdrawn' where id = v_app.id;
    update public.jobs set backup_filled = backup_filled - 1 where id = v_job.id;                                  -- never penalised
  elsif v_app.status = 'accepted' and v_job.status in ('open','filled') and v_job.start_at > v_now then
    v_kind := case when v_job.start_at - v_now < make_interval(hours => (v_rel ->> 'late_cancel_hours')::int) then 'late' else 'early' end;
    v_free := greatest(coalesce(v_app.promoted_at, '-infinity'), coalesce(v_app.decided_at, '-infinity')) > v_now - make_interval(hours => (v_rel ->> 'free_withdraw_hours')::int);
    update public.applications set status = 'withdrawn', accepted_period = null, cancel_kind = case when v_free then null else v_kind end where id = v_app.id;   -- contact revoked (status)
    update public.jobs set confirmed_count = confirmed_count - 1 where id = v_job.id;
    if not v_free then v_excused := app_private.record_reliability_event(v_uid, v_app.id, v_job.id, (v_kind || '_cancel')::reliability_event_kind); end if;
    v_promoted := app_private.promote_next_backup(v_job.id);
    update public.jobs set status = 'open', filled_at = null where id = v_job.id and status = 'filled' and confirmed_count < needed_count;
    perform app_private.enqueue_notification(v_job.employer_id, 'application_withdrawn', jsonb_build_object('job_id', v_job.id, 'application_id', v_app.id,
      'replaced_by_application_id', v_promoted), 'wd:' || v_app.id);
  else raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  perform app_private.touch_activity('seeker');
  return jsonb_build_object('application_id', v_app.id, 'status', 'withdrawn', 'cancel_kind', case when v_free then null else v_kind end, 'free', v_free,
                            'excused', v_excused, 'backup_promoted', v_promoted is not null);
end $function$;

CREATE OR REPLACE FUNCTION public.decide_application(p_application_id uuid, p_decision text)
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

CREATE OR REPLACE FUNCTION public.unaccept_worker(p_application_id uuid, p_reason text, p_preferred_backup uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); v_job_id uuid; v_job public.jobs%rowtype; v_app public.applications%rowtype; v_hours numeric; v_tier int := 0; v_promoted uuid; v_amt int := 0;
        v_cfg jsonb := app_private.cfg('cancel_tiers'); v_now timestamptz := app_private.clock();
begin
  perform app_private.assert_onboarded(v_uid);
  if p_reason not in ('unconfirmed','found_other_worker','schedule_change','worker_concern','other','not_responding','worker_asked','emergency') then raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  select job_id into v_job_id from public.applications where id = p_application_id;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_job from public.jobs where id = v_job_id for update;
  if not found or v_job.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_app from public.applications where id = p_application_id for update;
  if v_app.status <> 'accepted' or v_job.start_at <= v_now then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  v_hours := extract(epoch from (v_job.start_at - v_now)) / 3600.0; v_tier := app_private.cancel_tier(v_hours);

  if p_reason <> 'unconfirmed' and v_tier >= 2 and not coalesce((v_cfg ->> 'remove_tiers_2_3_enabled')::boolean, false) then
    raise exception 'REMOVAL_UNAVAILABLE' using errcode = 'PT409', hint = 'contact_support';                     -- D28: money effects arrive in slice 5a; nothing is recorded
  end if;
  if p_reason = 'unconfirmed' then
    if v_app.unconfirmed_flagged_at is null or v_app.confirmed_at is not null then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
    if exists (select 1 from public.notifications n where n.user_id = v_app.seeker_id and n.dedupe_key = 'confirm:' || v_app.id and n.push = 'failed' and n.read_at is null) then
      raise exception 'PROMPT_NOT_DELIVERED' using errcode = 'PT409'; end if;                                   -- N-14
    if v_job.backup_filled < 1 then raise exception 'NO_BACKUP_AVAILABLE' using errcode = 'PT409'; end if;
    -- 1) worker becomes a standby row now (counters untouched yet); 2) free the confirmed slot; 3) promote someone else; 4) re-count the standby slot
    update public.applications set status = 'backup', accepted_period = null, backup_at = app_private.next_backup_at(v_job.id), decided_at = v_now, decision_reason = 'swapped_unconfirmed',
           confirm_prompt_due_at = null, unconfirmed_flag_due_at = null, reminder_due_at = null, confirmation_requested_at = null, unconfirmed_flagged_at = null,
           reminder_sent_at = null, confirmed_at = null where id = v_app.id;
    update public.jobs set confirmed_count = confirmed_count - 1 where id = v_job.id;
    v_promoted := app_private.promote_next_backup(v_job.id, p_preferred_backup, v_app.id);
    if v_promoted is null then raise exception 'NO_BACKUP_AVAILABLE' using errcode = 'PT409'; end if;          -- rolls the whole swap back
    update public.jobs set backup_filled = backup_filled + 1 where id = v_job.id;
    if v_tier = 3 then
      insert into app_private.employer_incidents(employer_id, job_id, application_id, kind, hours_before, tier) values (v_uid, v_job.id, v_app.id, 'unaccept', round(v_hours, 2), 3);
      perform app_private.mark_dirty(v_uid, 'employer');
    end if;
    perform app_private.enqueue_notification(v_app.seeker_id, 'application_backup', jsonb_build_object('job_id', v_job.id, 'application_id', v_app.id, 'reason', 'unconfirmed_swap'), 'swap:' || v_app.id);
  else
    update public.applications set status = 'released', accepted_period = null, decided_at = v_now, decision_reason = 'employer_unaccepted' where id = v_app.id;
    update public.jobs set confirmed_count = confirmed_count - 1 where id = v_job.id;
    if v_tier > 0 then
      insert into app_private.employer_incidents(employer_id, job_id, application_id, kind, hours_before, tier) values (v_uid, v_job.id, v_app.id, 'unaccept', round(v_hours, 2), v_tier);
      if v_tier >= 2 and coalesce((v_cfg ->> 'unaccept_compensation')::boolean, false) then
        v_amt := app_private.comp_amount(v_job, v_tier);
        insert into public.compensation_records(job_id, application_id, employer_id, worker_id, tier, amount_inr) values (v_job.id, v_app.id, v_uid, v_app.seeker_id, v_tier, v_amt);
      end if;
    end if;
    v_promoted := app_private.promote_next_backup(v_job.id, p_preferred_backup);
    update public.jobs set status = 'open', filled_at = null where id = v_job.id and status = 'filled' and confirmed_count < needed_count;
    if v_tier > 0 then perform app_private.start_rescue(v_app.seeker_id, v_job.id, v_job.start_at); perform app_private.mark_dirty(v_uid, 'employer'); end if;   -- after the row updates (D-6)
    perform app_private.enqueue_notification(v_app.seeker_id, 'worker_unaccepted', jsonb_build_object('job_id', v_job.id, 'application_id', v_app.id, 'compensation_inr', v_amt), 'unacc:' || v_app.id);
  end if;
  perform app_private.touch_activity('employer');
  return jsonb_build_object('released_application_id', v_app.id, 'worker_status', case when p_reason = 'unconfirmed' then 'backup' else 'released' end,
                            'promoted_application_id', v_promoted, 'tier', v_tier, 'compensation_inr', v_amt);
end $function$;

CREATE OR REPLACE FUNCTION public.confirm_attendance(p_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); v_start timestamptz;
begin
  perform app_private.assert_onboarded(v_uid);
  select j.start_at into v_start from public.applications a join public.jobs j on j.id = a.job_id
   where a.id = p_application_id and a.seeker_id = v_uid and a.status = 'accepted' and j.status in ('open','filled') and j.moderation_status = 'clear';
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_start <= app_private.clock() then raise exception 'JOB_STARTED' using errcode = 'PT409'; end if;
  update public.applications set confirmed_at = coalesce(confirmed_at, app_private.clock()) where id = p_application_id;
  perform app_private.touch_activity('seeker');
  return jsonb_build_object('application_id', p_application_id, 'confirmed', true);
end $function$;

-- ---------- V1 gains "or the caller has an application on the job" (any status: the worker keeps their own history and can open a filled or started booking) ----------
create or replace function app_private.job_visible_to_seeker(j public.jobs) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select app_private.caller_onboarded()
     and exists (select 1 from public.seeker_profiles s where s.user_id = app_private.uid())
     and j.employer_id <> app_private.uid()                                                                                     -- never my own post (both spaces, D19)
     and (exists (select 1 from public.applications a where a.job_id = j.id and a.seeker_id = app_private.uid())
          or ((j.status = 'open' or (j.status = 'filled' and j.backup_filled < j.backup_count))
              and j.moderation_status = 'clear'
              and j.start_at >= app_private.clock() + make_interval(mins => coalesce((app_private.cfg('feed') ->> 'min_minutes_before_start')::int, 30))
              and app_private.is_active_user(j.employer_id)
              and not app_private.is_blocked_either(app_private.uid(), j.employer_id))) $$;

-- ---------- get_job: 32 keys (the 28 of slice 3 plus job_status, under_review, applications_open, my_application) ----------
-- my_application: null, or {application_id, status, applied_at, confirmed, standby_position}. applications_open: whether Apply would be offered (no live application of mine, room, before the cut-off).
-- Everyone who is not an applicant and cannot see the job gets the same PT404 JOB_NOT_FOUND as before.
create or replace function public.get_job(p_job_id uuid, p_area_id integer default null) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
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
    'employer_rating', case when ep.rating_count > 0 then ep.rating_avg end, 'employer_rating_count', ep.rating_count,
    'job_status', j.status, 'under_review', j.moderation_status <> 'clear', 'applications_open', v_open,
    'my_application', case when a.id is null then null else jsonb_build_object('application_id', a.id, 'status', a.status, 'applied_at', a.applied_at,
                         'confirmed', a.confirmed_at is not null, 'standby_position', v_pos) end);
end $$;

-- ---------- applications: no direct reads for clients (gap analysis risk 2) ----------
revoke select on public.applications from authenticated;

select app_private.grant_rpc_catalogue();
