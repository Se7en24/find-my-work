-- ====================== reminder scheduling (E-03, D17) ======================
-- All due times are ABSOLUTE and the crons use `due <= clock()`, so a late or missed tick still fires once.
--   prompt  = max(now, start - reminders.confirm_prompt_hours_before)     D17: 28 h, so a worker who answers "I cannot come" is still in the EARLY (>= 24 h) window
--   flag    = prompt + min(flag_grace_max_hours (6 h), (start - prompt) / 4), only if it is still >= flag_min_before_start_minutes (30) before start, else none
--   reminder= start - reminder_hours_before (3 h), only if the prompt is earlier than that, else the prompt IS the reminder
-- Late acceptance (lead < 28 h): the prompt fires at acceptance, doubles as the "Yes, I am coming" button for the new-employer gate (confirm_attendance works at any time).
create function app_private.schedule_application_reminders(p_app uuid) returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare j public.jobs%rowtype; a public.applications%rowtype; v_r jsonb := app_private.cfg('reminders'); v_prompt timestamptz; v_grace interval; v_flag timestamptz;
        v_now timestamptz := app_private.clock();
begin
  select * into a from public.applications where id = p_app;
  select * into j from public.jobs where id = a.job_id;
  v_prompt := greatest(v_now, j.start_at - make_interval(hours => (v_r ->> 'confirm_prompt_hours_before')::int));
  v_grace  := least(make_interval(hours => (v_r ->> 'flag_grace_max_hours')::int), (j.start_at - v_prompt) / 4);
  v_flag   := v_prompt + v_grace;
  if v_flag > j.start_at - make_interval(mins => (v_r ->> 'flag_min_before_start_minutes')::int) then v_flag := null; end if;
  update public.applications set confirm_prompt_due_at = v_prompt, unconfirmed_flag_due_at = v_flag,
         reminder_due_at = case when v_prompt >= j.start_at - make_interval(hours => (v_r ->> 'reminder_hours_before')::int) then null
                                else j.start_at - make_interval(hours => (v_r ->> 'reminder_hours_before')::int) end,
         confirmation_requested_at = null, unconfirmed_flagged_at = null, reminder_sent_at = null, confirmed_at = null
   where id = p_app;
end $$;

-- ====================== reliability (D13, D17) ======================
-- v0.3: (1) the ledger key is (application_id, kind): a re-apply after a confirmed cancel is refused in apply_to_job (ALREADY_WITHDRAWN), so a second cancel
-- of the SAME application cannot happen; (2) if the insert is skipped as a duplicate, the STORED excused flag is returned (never a fabricated one).
create function app_private.record_reliability_event(p_user uuid, p_app uuid, p_job uuid, p_kind reliability_event_kind) returns boolean
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_ex boolean := false; v_cfg jsonb := app_private.cfg('reliability'); v_ret boolean;
begin
  if p_kind in ('early_cancel','late_cancel') then          -- excused once per rolling 30 days; advisory lock stops two parallel cancels both being excused
    perform pg_advisory_xact_lock(hashtextextended('rel:' || p_user::text, 0));
    v_ex := not exists (select 1 from app_private.reliability_events where user_id = p_user and excused and not voided
                         and event_at > app_private.clock() - make_interval(days => (v_cfg ->> 'excuse_window_days')::int));
  end if;
  insert into app_private.reliability_events(user_id, application_id, job_id, kind, excused, event_at)
  values (p_user, p_app, p_job, p_kind, v_ex, app_private.clock()) on conflict (application_id, kind) where not voided do nothing returning excused into v_ret;
  if not found then
    select excused into v_ret from app_private.reliability_events where application_id = p_app and kind = p_kind and not voided limit 1;
  end if;
  perform app_private.mark_dirty(p_user, 'seeker');
  return coalesce(v_ret, false);
end $$;

-- Idempotent recompute from the ledger. Decay: events older than 90 days count half. Score applies only after >=3 scored events. (D17: no swap weight.)
create function app_private.refresh_seeker(p_user uuid) returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare c jsonb := app_private.cfg('reliability'); s record; v_good numeric; v_pen numeric; v_score numeric; v_state reliability_state; v_paused timestamptz;
        v_prev public.reputation%rowtype; v_now timestamptz := app_private.clock();
begin
  select * into v_prev from public.reputation where user_id = p_user and role = 'seeker';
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


create function app_private.refresh_employer(p_user uuid) returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare e record; v_now timestamptz := app_private.clock(); rs int; rc int;
begin
  select count(*) filter (where status <> 'draft') posted, count(*) filter (where status in ('filled','completed') and filled_at is not null) filled,
         count(*) filter (where status = 'completed') done, count(*) filter (where status = 'completed' and auto_closed) unmarked into e from public.jobs where employer_id = p_user;
  select coalesce(sum(stars), 0), count(*) into rs, rc from public.ratings where ratee_id = p_user and direction = 'seeker_to_employer' and visible_at <= v_now;
  insert into public.reputation(user_id, role, jobs_posted, jobs_filled, jobs_completed, unmarked_jobs, rating_sum, rating_count, refreshed_at,
      cancels_tier1_180d, cancels_tier2_180d, cancels_tier3_180d, unaccepts_180d, paid_eligible, paid_confirmed)
  select p_user, 'employer'::app_mode, e.posted, e.filled, e.done, e.unmarked, rs, rc, v_now,
    count(*) filter (where i.tier = 1 and i.kind = 'job_cancel'), count(*) filter (where i.tier = 2 and i.kind = 'job_cancel'), count(*) filter (where i.tier = 3 and i.kind = 'job_cancel'),
    count(*) filter (where i.kind = 'unaccept'),
    (select count(*) from public.applications a join public.jobs j on j.id = a.job_id where j.employer_id = p_user and a.status = 'attended'),
    (select count(*) from public.applications a join public.jobs j on j.id = a.job_id where j.employer_id = p_user and a.status = 'attended' and a.paid_confirmed_at is not null)
  from (select 1) _ left join app_private.employer_incidents i on i.employer_id = p_user and i.review_status in ('none','upheld') and i.created_at > v_now - interval '180 days'
  on conflict (user_id, role) do update set jobs_posted = excluded.jobs_posted, jobs_filled = excluded.jobs_filled, jobs_completed = excluded.jobs_completed,
    unmarked_jobs = excluded.unmarked_jobs, rating_sum = excluded.rating_sum, rating_count = excluded.rating_count, refreshed_at = excluded.refreshed_at,
    cancels_tier1_180d = excluded.cancels_tier1_180d, cancels_tier2_180d = excluded.cancels_tier2_180d, cancels_tier3_180d = excluded.cancels_tier3_180d,
    unaccepts_180d = excluded.unaccepts_180d, paid_eligible = excluded.paid_eligible, paid_confirmed = excluded.paid_confirmed, updated_at = now();
  update public.employer_profiles set rating_avg = case when rc > 0 then round(rs::numeric / rc, 2) end, rating_count = rc, jobs_completed = e.done where user_id = p_user;
end $$;

-- cron: drain the dirty queue in user_id order, SKIP LOCKED (M-02). Runs every minute; never inside a user-facing txn.
create function app_private.refresh_dirty() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0;
begin
  for r in select user_id, role from app_private.reputation_dirty order by user_id, role limit 500 for update skip locked loop
    if r.role = 'seeker' then perform app_private.refresh_seeker(r.user_id); else perform app_private.refresh_employer(r.user_id); end if;
    delete from app_private.reputation_dirty where user_id = r.user_id and role = r.role; n := n + 1;
  end loop;
  return n;
end $$;

-- D13 enforcement. restricted: 1 active booking, nothing starting within 24h. paused: no applying/accepting. Returns a reason or null.
create function app_private.seeker_booking_block(p_seeker uuid, p_job_start timestamptz) returns text language plpgsql stable security definer set search_path = public, pg_temp as $$
declare r public.reputation%rowtype;
begin
  select * into r from public.reputation where user_id = p_seeker and role = 'seeker';
  if not found then return null; end if;
  if r.reliability_state = 'paused' and r.paused_until > app_private.clock() then return 'APPLICATIONS_PAUSED'; end if;
  if r.reliability_state = 'restricted' then
    if p_job_start < app_private.clock() + interval '24 hours' then return 'RESTRICTED_SHORT_NOTICE'; end if;
    if exists (select 1 from public.applications a join public.jobs j on j.id = a.job_id
                where a.seeker_id = p_seeker and a.status = 'accepted' and j.start_at > app_private.clock()) then return 'RESTRICTED_ONE_BOOKING'; end if;
  end if;
  return null;
end $$;

-- ====================== apply / decide / promote / withdraw ======================
-- v0.3 (D-2): re-applying after a CONFIRMED cancel (cancel_kind set) raises ALREADY_WITHDRAWN: the cancel is final for that job. This keeps the
-- penalty un-launderable and can never violate applications_cancel_kind_only_withdrawn. Re-apply after withdrawing a pending/backup/free-withdrawn
-- application (cancel_kind null) stays allowed up to apply_max_reapply total applications.
create function public.apply_to_job(p_job_id uuid, p_message text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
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
  -- E-01: a FILLED job stays applicable while a standby slot is free, until start. This is what makes D9 work in a low-volume pilot.
  if v_job.status = 'filled' and v_job.backup_filled >= v_job.backup_count then raise exception 'JOB_FULL' using errcode = 'PT409'; end if;
  if v_job.status not in ('open','filled') then raise exception 'JOB_NOT_OPEN' using errcode = 'PT409'; end if;
  v_block := app_private.seeker_booking_block(v_uid, v_job.start_at);                                              -- D13
  if v_block is not null then raise exception '%', v_block using errcode = 'PT403'; end if;
  if app_private.screen_text(p_message, 'profile') ->> 'decision' <> 'clear' then return jsonb_build_object('ok', false, 'code', 'MESSAGE_REJECTED'); end if;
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
  perform app_private.enqueue_notification(v_job.employer_id, 'application_received', jsonb_build_object('job_id', p_job_id, 'application_id', v_app.id), 'apply:' || v_app.id || ':' || v_app.apply_count);
  return jsonb_build_object('ok', true, 'application_id', v_app.id, 'standby_only', v_job.status = 'filled');
end $$;


create function public.decide_application(p_application_id uuid, p_decision text) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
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
  return jsonb_build_object('application_id', v_app.id, 'outcome', v_out, 'job_id', v_job.id, 'job_status', v_job.status,
    'confirmed_count', v_job.confirmed_count, 'spots_left', v_job.needed_count - v_job.confirmed_count, 'backup_spots_left', v_job.backup_count - v_job.backup_filled);
end $$;

-- DEFECT-A fix: backup queue order must follow the order the JOB ROW LOCK was won, not the transaction start time.
-- Caller holds FOR UPDATE on the job row, so max(backup_at) is stable here; each new standby row gets a strictly later timestamp.
create function app_private.next_backup_at(p_job_id uuid) returns timestamptz
language sql stable security definer set search_path = public, pg_temp as $$
  select greatest(app_private.clock(), coalesce(max(backup_at), '-infinity'::timestamptz) + interval '1 microsecond') from public.applications where job_id = p_job_id
$$;

-- Internal. Caller holds FOR UPDATE on the job row. Skips backups that are blocked, inactive, restricted/paused, or double-booked (try-lock, M-02).
-- v0.3: p_exclude lets unaccept_worker(unconfirmed) move the swapped-out worker to Standby without that worker being promoted straight back.
create function app_private.promote_next_backup(p_job_id uuid, p_preferred uuid default null, p_exclude uuid default null) returns uuid
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_job public.jobs%rowtype; b record; v_promoted uuid; v_seeker uuid;
begin
  select * into v_job from public.jobs where id = p_job_id;
  if v_job.status not in ('open','filled') or v_job.confirmed_count >= v_job.needed_count or v_job.start_at <= app_private.clock() or v_job.moderation_status <> 'clear' then return null; end if;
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

-- Worker cancel (D6, D13, D17). Early >= reliability.late_cancel_hours (24) before start, late below it. Excused once per 30 days (early or late).
-- D17 / N-11 / UX K17: withdrawing within reliability.free_withdraw_hours (2) of being accepted or promoted is penalty-free and leaves no cancel_kind.
create function public.withdraw_application(p_application_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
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
      'kind', v_kind, 'replaced_by_application_id', v_promoted), 'wd:' || v_app.id);
  else raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  return jsonb_build_object('application_id', v_app.id, 'status', 'withdrawn', 'cancel_kind', case when v_free then null else v_kind end, 'free', v_free,
                            'excused', v_excused, 'backup_promoted', v_promoted is not null);
end $$;


-- ====================== employer-side cancellation tiers, un-accept, rescue (D15) ======================
create function app_private.comp_amount(j public.jobs, p_tier int) returns int language sql stable as $$
  select least((app_private.cfg('cancel_tiers') ->> 'cap_inr')::int,
    round((case j.pay_type when 'per_hour' then j.pay_min_inr * least(8, ceil(extract(epoch from (j.end_at - j.start_at)) / 3600)) else j.pay_min_inr end)
          * (case p_tier when 2 then (app_private.cfg('cancel_tiers') ->> 'pct2')::numeric else (app_private.cfg('cancel_tiers') ->> 'pct3')::numeric end) / 100))::int $$;

create function app_private.cancel_tier(p_hours numeric) returns int language sql stable as $$
  select case when p_hours >= (app_private.cfg('cancel_tiers') ->> 'tier1_hours')::numeric then 0
              when p_hours >= (app_private.cfg('cancel_tiers') ->> 'tier2_hours')::numeric then 1
              when p_hours >= (app_private.cfg('cancel_tiers') ->> 'tier3_hours')::numeric then 2 else 3 end $$;

-- Same-day rescue (D15, D17: trigger = ANY employer cancel or un-accept under 24 h before start, i.e. tier >= 1).
-- Jobs the worker could still take on the SAME IST day as the cancelled job. Used for the push and the feed boost.
-- v0.3: (D-6) the source job is excluded; (N-15) only jobs of verified/established employers, or of an employer who already has a released (cleared) job, qualify.
create function app_private.rescue_job_eligible(p_employer uuid) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select app_private.employer_tier(p_employer) <> 'new'
      or exists (select 1 from app_private.employer_trust t where t.user_id = p_employer and t.first_job_cleared_at is not null) $$;
-- Invoker-feed variant (N-15, N-20): same rule, safe to expose, reveals only a boolean about a public storefront.
create function app_private.rescue_boost_ok(p_employer uuid) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select app_private.rescue_job_eligible(p_employer) $$;
grant execute on function app_private.rescue_boost_ok(uuid) to authenticated;

create function app_private.find_rescue_jobs(p_worker uuid, p_day date, p_exclude_job uuid default null) returns table (job_id uuid)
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
     and st_dwithin(j.public_location, coalesce((select pp.approx_location from app_private.profile_private pp where pp.user_id = p_worker),
                                                (select ar.centroid from public.seeker_profiles sp join public.areas ar on ar.id = sp.home_area_id where sp.user_id = p_worker)),
                    greatest((app_private.cfg('rescue') ->> 'radius_m')::int, coalesce((select sp.radius_km * 1000 from public.seeker_profiles sp where sp.user_id = p_worker), 0)))
   order by j.start_at limit (app_private.cfg('rescue') ->> 'max_jobs')::int $$;

-- Call AFTER the source job/application rows have been updated (D-6). Pushes only when the count is not zero (ARCH 4.5).
create function app_private.start_rescue(p_worker uuid, p_source_job uuid, p_start timestamptz) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_day date := (p_start at time zone 'Asia/Kolkata')::date; v_n int;
begin
  select count(*) into v_n from app_private.find_rescue_jobs(p_worker, v_day, p_source_job);
  insert into app_private.rescue_windows(user_id, ist_day, source_job_id, expires_at)
  values (p_worker, v_day, p_source_job, ((v_day + 1)::timestamp at time zone 'Asia/Kolkata')) on conflict (user_id, ist_day) do nothing;   -- boosts the feed for that day
  if v_n > 0 then perform app_private.enqueue_notification(p_worker, 'same_day_rescue', jsonb_build_object('count', v_n, 'day', v_day), 'rescue:' || p_worker || ':' || p_source_job); end if;
end $$;

-- D15 / D17. v0.3: (D-1) comp status cast; (D-6) rescue is started after the job row is cancelled; (N-16) the free-text note is screened.
create function public.cancel_job(p_job_id uuid, p_reason_code text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_job public.jobs%rowtype; v_hours numeric; v_tier int := 0; v_emerg boolean := false; v_amt int := 0;
        v_cfg jsonb := app_private.cfg('cancel_tiers'); w record; v_now timestamptz := app_private.clock(); v_rescue uuid[] := '{}'; v_w uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_reason_code not in ('no_longer_needed','weather','venue_unavailable','found_worker_elsewhere','emergency_family','emergency_medical','other') then
    raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  if p_note is not null and app_private.screen_text(p_note, 'profile') ->> 'decision' <> 'clear' then
    return jsonb_build_object('ok', false, 'code', 'TEXT_REJECTED'); end if;                                    -- N-16: applicants can read cancel_reason
  select * into v_job from public.jobs where id = p_job_id for update;
  if not found or v_job.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_job.status not in ('draft','open','filled') or (v_job.status <> 'draft' and v_job.start_at <= v_now) then
    raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;                                             -- after start: complete_job or report
  perform 1 from public.applications where job_id = p_job_id order by id for update;
  v_hours := extract(epoch from (v_job.start_at - v_now)) / 3600.0;
  if v_job.confirmed_count > 0 then v_tier := app_private.cancel_tier(v_hours); end if;
  if v_tier > 0 then
    v_emerg := p_reason_code like 'emergency_%' and (select count(*) from app_private.employer_incidents where employer_id = v_uid and emergency_claimed
                  and created_at > now() - interval '90 days') < (v_cfg ->> 'emergency_claims_per_90d')::int;
    insert into app_private.employer_incidents(employer_id, job_id, kind, hours_before, tier, emergency_claimed, review_status)
    values (v_uid, p_job_id, 'job_cancel', round(v_hours, 2), v_tier, v_emerg, case when v_emerg then 'pending' else 'none' end);
    if v_tier >= 2 then
      v_amt := app_private.comp_amount(v_job, v_tier);
      insert into public.compensation_records(job_id, application_id, employer_id, worker_id, tier, amount_inr, status)
      select p_job_id, a.id, v_uid, a.seeker_id, v_tier, v_amt, (case when v_emerg then 'flagged_review' else 'owed' end)::comp_status      -- D-1: explicit enum cast
        from public.applications a where a.job_id = p_job_id and a.status = 'accepted';
    end if;
  end if;
  -- H-03: release EVERY holder of the booked window so a cancelled job can never block a worker (no penalty to workers or backups)
  for w in select id, seeker_id, status from public.applications where job_id = p_job_id and status in ('accepted','backup','pending') order by id loop
    if w.status = 'pending' then update public.applications set status = 'rejected', decision_reason = 'job_closed', decided_at = app_private.clock() where id = w.id;
    else update public.applications set status = 'job_cancelled', accepted_period = null, decided_at = app_private.clock() where id = w.id; end if;
    perform app_private.enqueue_notification(w.seeker_id, 'job_cancelled', jsonb_build_object('job_id', p_job_id, 'tier', v_tier,
      'compensation_inr', case when w.status = 'accepted' and v_tier >= 2 and not v_emerg then v_amt else 0 end, 'under_review', v_emerg), 'jc:' || w.id);
    if w.status = 'accepted' and v_tier >= 1 then v_rescue := v_rescue || w.seeker_id; end if;
  end loop;
  update public.jobs set status = 'cancelled', cancelled_at = app_private.clock(), cancel_reason_code = p_reason_code, cancel_reason = left(p_note, 300), cancel_tier = v_tier,
         confirmed_count = 0, backup_filled = 0 where id = p_job_id;
  foreach v_w in array v_rescue loop perform app_private.start_rescue(v_w, p_job_id, v_job.start_at); end loop;     -- D15 same-day rescue, AFTER the cancel (D-6)
  perform app_private.mark_dirty(v_uid, 'employer');
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_uid, 'user', 'cancel_job', 'job', p_job_id::text, jsonb_build_object('tier', v_tier, 'reason', p_reason_code, 'emergency_claimed', v_emerg));
  return jsonb_build_object('status', 'cancelled', 'tier', v_tier, 'compensation_per_worker_inr', case when v_emerg then 0 else v_amt end, 'under_review', v_emerg);
end $$;

-- Employer un-accepts a CONFIRMED worker (D15, D17). Allowed any time before start.
--  * Ordinary reasons: the worker is released with NO reliability penalty; the first eligible backup is promoted; the employer record counts an unaccept
--    incident at the tier by time-to-start (24/8/2 h) and compensation applies at tiers 2 and 3 (cancel_tiers.unaccept_compensation); the worker gets the rescue push.
--  * reason unconfirmed (worker flagged unconfirmed and still unconfirmed): the worker goes to STANDBY (status backup, last in the queue) with NO penalty,
--    NO compensation and NO rescue flag; a backup must be promotable or the call fails (NO_BACKUP_AVAILABLE). N-14: the "Still coming?" prompt must not have
--    failed to deliver, and an employer incident (no compensation) is logged when this happens under 2 h before start.
create function public.unaccept_worker(p_application_id uuid, p_reason text, p_preferred_backup uuid default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_job_id uuid; v_job public.jobs%rowtype; v_app public.applications%rowtype; v_hours numeric; v_tier int := 0; v_promoted uuid; v_amt int := 0;
        v_cfg jsonb := app_private.cfg('cancel_tiers'); v_now timestamptz := app_private.clock();
begin
  perform app_private.assert_onboarded(v_uid);
  if p_reason not in ('unconfirmed','found_other_worker','schedule_change','worker_concern','other') then raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  select job_id into v_job_id from public.applications where id = p_application_id;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_job from public.jobs where id = v_job_id for update;
  if not found or v_job.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_app from public.applications where id = p_application_id for update;
  if v_app.status <> 'accepted' or v_job.start_at <= v_now then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  v_hours := extract(epoch from (v_job.start_at - v_now)) / 3600.0; v_tier := app_private.cancel_tier(v_hours);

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
  return jsonb_build_object('released_application_id', v_app.id, 'worker_status', case when p_reason = 'unconfirmed' then 'backup' else 'released' end,
                            'promoted_application_id', v_promoted, 'tier', v_tier, 'compensation_inr', v_amt);
end $$;


