-- =====================================================================
-- FMW | Slice 5b-1 | part 3: the events (D31): still-coming timing and wording, the 25 h nudge, rescue merged into the cancel push, D30 approval results.
-- Nothing here changes a signature. Replaced functions keep their grants.
--   confirm_attendance payload kind: prompt (28 h before start) | nudge (25 h) | late (accepted less than 28 h before start; doubles as the "Yes, I'm coming" ask)
--   same_day_rescue is now a ROW ONLY (count may be 0 = "no jobs open"); the push is the cancel / removal push, which says how many jobs are open.
--   The 3 h "job changed, please answer" nudge is NOT built: the job-edit event (round 2) does not exist yet.
-- =====================================================================

-- ---------- config: nudge 25 h and "No reply" flag 18 h before start (existing keys win, a hosted edit is never overwritten) ----------
update app_private.app_config set value = '{"nudge_hours_before": 25, "flag_hours_before": 18}'::jsonb || value, updated_at = now() where key = 'reminders';

-- ---------- scheduling: prompt start-28h, flag start-18h (full lead); a late acceptance keeps the old rule (prompt now, flag after a quarter of the time left, at most 6 h) ----------
create or replace function app_private.schedule_application_reminders(p_app uuid) returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare j public.jobs%rowtype; a public.applications%rowtype; v_r jsonb := app_private.cfg('reminders'); v_prompt timestamptz; v_grace interval; v_flag timestamptz;
        v_now timestamptz := app_private.clock(); v_full interval := make_interval(hours => (v_r ->> 'confirm_prompt_hours_before')::int);
begin
  select * into a from public.applications where id = p_app;
  select * into j from public.jobs where id = a.job_id;
  v_prompt := greatest(v_now, j.start_at - v_full);
  if j.start_at - v_prompt >= v_full then
    v_flag := j.start_at - make_interval(hours => coalesce((v_r ->> 'flag_hours_before')::int, 18));
    if v_flag <= v_prompt then v_flag := v_prompt + (j.start_at - v_prompt) / 4; end if;
  else
    v_grace := least(make_interval(hours => (v_r ->> 'flag_grace_max_hours')::int), (j.start_at - v_prompt) / 4);
    v_flag := v_prompt + v_grace;
  end if;
  if v_flag > j.start_at - make_interval(mins => (v_r ->> 'flag_min_before_start_minutes')::int) then v_flag := null; end if;
  update public.applications set confirm_prompt_due_at = v_prompt, unconfirmed_flag_due_at = v_flag,
         reminder_due_at = case when v_prompt >= j.start_at - make_interval(hours => (v_r ->> 'reminder_hours_before')::int) then null
                                else j.start_at - make_interval(hours => (v_r ->> 'reminder_hours_before')::int) end,
         confirmation_requested_at = null, unconfirmed_flagged_at = null, reminder_sent_at = null, confirmed_at = null
   where id = p_app;
end $$;

-- ---------- the prompt now says which kind it is ----------
create or replace function app_private.cron_confirm_requests() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0; v_full interval := make_interval(hours => (app_private.cfg('reminders') ->> 'confirm_prompt_hours_before')::int);
begin
  for r in update public.applications a set confirmation_requested_at = app_private.clock() from public.jobs j
            where j.id = a.job_id and a.status = 'accepted' and a.confirm_prompt_due_at <= app_private.clock() and a.confirmation_requested_at is null and a.confirmed_at is null
              and j.status in ('open','filled') and j.moderation_status = 'clear' and j.start_at > app_private.clock()
            returning a.id, a.seeker_id, a.job_id, (a.confirm_prompt_due_at <= j.start_at - v_full) as is_full loop
    perform app_private.enqueue_notification(r.seeker_id, 'confirm_attendance',
      jsonb_build_object('job_id', r.job_id, 'application_id', r.id, 'kind', case when r.is_full then 'prompt' else 'late' end), 'confirm:' || r.id);
    n := n + 1;
  end loop;
  return n;
end $$;

-- ---------- the nudge: once, 25 h before start, only if the prompt went out, there is still no answer and no flag yet ----------
create function app_private.cron_confirm_nudges() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0; v_cfg jsonb := app_private.cfg('reminders'); v_full interval := make_interval(hours => (v_cfg ->> 'confirm_prompt_hours_before')::int);
        v_nudge interval := make_interval(hours => coalesce((v_cfg ->> 'nudge_hours_before')::int, 25));
begin
  for r in select a.id, a.seeker_id, a.job_id from public.applications a join public.jobs j on j.id = a.job_id
            where a.status = 'accepted' and a.confirmation_requested_at is not null and a.confirmed_at is null and a.unconfirmed_flagged_at is null
              and a.confirm_prompt_due_at <= j.start_at - v_full and j.start_at - v_nudge <= app_private.clock() and j.start_at > app_private.clock()
              and j.status in ('open','filled') and j.moderation_status = 'clear'
              and not exists (select 1 from public.notifications x where x.user_id = a.seeker_id and x.dedupe_key = 'nudge:' || a.id) loop
    perform app_private.enqueue_notification(r.seeker_id, 'confirm_attendance', jsonb_build_object('job_id', r.job_id, 'application_id', r.id, 'kind', 'nudge'), 'nudge:' || r.id);
    n := n + 1;
  end loop;
  return n;
end $$;
revoke execute on function app_private.cron_confirm_nudges() from public, anon, authenticated;
select cron.schedule('confirm-nudge', '* * * * *', $$ select app_private.cron_confirm_nudges() $$);

-- ---------- rescue: always a row (count may be 0), never its own push (merged into the cancel push, D31 #5) ----------
create or replace function app_private.start_rescue(p_worker uuid, p_source_job uuid, p_start timestamptz) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_day date := (p_start at time zone 'Asia/Kolkata')::date; v_n int;
begin
  select count(*) into v_n from app_private.find_rescue_jobs(p_worker, v_day, p_source_job);
  insert into app_private.rescue_windows(user_id, ist_day, source_job_id, expires_at)
  values (p_worker, v_day, p_source_job, ((v_day + 1)::timestamp at time zone 'Asia/Kolkata')) on conflict (user_id, ist_day) do nothing;   -- boosts the feed to the end of that IST day
  perform app_private.enqueue_note_only(p_worker, 'same_day_rescue', jsonb_build_object('count', v_n, 'day', v_day), 'rescue:' || p_worker || ':' || p_source_job);
end $$;

-- ---------- D30 approval events (D31 #7): the reason code never goes into a notification ----------
create or replace function public.admin_approve_employer(p_employer_id uuid, p_details_version integer, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); a app_private.employer_approval%rowtype; c app_private.employer_change_requests%rowtype; v_kind text;
begin
  if p_employer_id is null or p_details_version is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  perform app_private.assert_note(p_note);
  select * into a from app_private.employer_approval where user_id = p_employer_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into c from app_private.employer_change_requests where employer_id = p_employer_id;
  if a.state = 'approved' and c.employer_id is null then return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'approval_state', 'approved', 'changed', false); end if;
  if a.details_version <> p_details_version then raise exception 'STALE_DETAILS' using errcode = 'PT409'; end if;
  v_kind := case when a.state = 'approved' then 'change' else 'new' end;
  update app_private.employer_approval set state = 'approved', reason_code = null, rejections = 0, decided_at = app_private.clock(),
         approved_location = coalesce(c.location, (select location from app_private.employer_private where user_id = p_employer_id)) where user_id = p_employer_id;
  if c.employer_id is not null then
    perform app_private.apply_employer_details(p_employer_id, c.business_name, c.business_type, c.area_id, c.location, c.address_text_enc, c.key_id);
    delete from app_private.employer_change_requests where employer_id = p_employer_id;
  end if;
  perform app_private.refresh_employer_exposure(p_employer_id);
  insert into app_private.employer_verification_records(employer_id, decision, note, actor_id, created_at) values (p_employer_id, 'approved', nullif(trim(p_note), ''), v_admin, app_private.clock());
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'approve_employer', 'user', p_employer_id::text, jsonb_build_object('kind', v_kind, 'note_present', p_note is not null));
  perform app_private.enqueue_notification(p_employer_id, 'employer_approved', jsonb_build_object('kind', case when v_kind = 'new' then 'new' else 'recheck' end),
    'empappr:' || p_employer_id || ':' || p_details_version);
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'approval_state', 'approved', 'changed', true);
end $$;

create or replace function public.admin_reject_employer(p_employer_id uuid, p_reason_code text, p_note text default null, p_details_version integer default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); a app_private.employer_approval%rowtype; v_change boolean;
begin
  if p_employer_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  if p_reason_code is null or p_reason_code not in ('wrong_details', 'wrong_place', 'cannot_confirm_business', 'unsuitable_business', 'duplicate_account', 'other', 'not_met') then
    raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  perform app_private.assert_note(p_note);
  select * into a from app_private.employer_approval where user_id = p_employer_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  v_change := exists (select 1 from app_private.employer_change_requests where employer_id = p_employer_id);
  if a.state = 'approved' and not v_change then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;    -- an approved employer is stopped with admin_set_hiring_pause
  if p_details_version is not null and a.details_version <> p_details_version then raise exception 'STALE_DETAILS' using errcode = 'PT409'; end if;
  if a.state = 'approved' then
    update app_private.employer_change_requests set status = 'rejected', reason_code = p_reason_code where employer_id = p_employer_id;
    update app_private.employer_approval set rejections = least(rejections + 1, 100), decided_at = app_private.clock() where user_id = p_employer_id;
  else
    update app_private.employer_approval set state = 'rejected', reason_code = p_reason_code, rejections = least(rejections + 1, 100), decided_at = app_private.clock() where user_id = p_employer_id;
  end if;
  insert into app_private.employer_verification_records(employer_id, decision, reason_code, note, actor_id, created_at)
    values (p_employer_id, 'rejected', p_reason_code, nullif(trim(p_note), ''), v_admin, app_private.clock());
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'reject_employer', 'user', p_employer_id::text, jsonb_build_object('reason', p_reason_code, 'note_present', p_note is not null));
  perform app_private.enqueue_notification(p_employer_id, 'employer_refused', jsonb_build_object('kind', case when a.state = 'approved' then 'recheck' else 'new' end),
    'empref:' || p_employer_id || ':' || a.details_version);
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'rejected', true, 'approval_state', app_private.employer_state(p_employer_id));
end $$;

create or replace function public.admin_log_call_attempt(p_employer_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_state text; v_since timestamptz; v_n int;
begin
  if p_employer_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  perform 1 from app_private.employer_approval where user_id = p_employer_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  v_state := app_private.employer_state(p_employer_id);
  if v_state not in ('waiting', 'recheck') then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  perform app_private.rate_limit(v_admin, 'admin_log_call', 120, interval '1 hour');
  insert into app_private.employer_verification_records(employer_id, decision, actor_id, created_at) values (p_employer_id, 'no_answer', v_admin, app_private.clock());
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'call_attempt', 'user', p_employer_id::text, jsonb_build_object('state', v_state));
  select case when v_state = 'waiting' then submitted_at else (select submitted_at from app_private.employer_change_requests where employer_id = p_employer_id) end
    into v_since from app_private.employer_approval where user_id = p_employer_id;
  select n into v_n from app_private.call_attempts(p_employer_id, v_since);
  perform app_private.enqueue_notification(p_employer_id, 'employer_call_missed', jsonb_build_object('n', v_n, 'kind', case when v_state = 'recheck' then 'recheck' else 'new' end),
    'callmiss:' || p_employer_id || ':' || extract(epoch from v_since)::bigint || ':' || v_n);
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'call_attempts', v_n);
end $$;

create or replace function public.admin_set_hiring_pause(p_employer_id uuid, p_paused boolean, p_reason_code text default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); v_was boolean;
begin
  if p_employer_id is null or p_paused is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  if p_paused and (p_reason_code is null or p_reason_code not in ('complaint', 'safety', 'non_payment', 'suspected_fraud', 'other')) then raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  perform app_private.assert_note(p_note);
  perform 1 from app_private.employer_approval where user_id = p_employer_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  v_was := app_private.hiring_paused(p_employer_id);
  if v_was <> p_paused then
    insert into app_private.employer_trust(user_id, frozen) values (p_employer_id, p_paused) on conflict (user_id) do update set frozen = excluded.frozen;
    update app_private.employer_approval set pause_reason = case when p_paused then p_reason_code end, paused_at = case when p_paused then app_private.clock() end where user_id = p_employer_id;
    insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
      values (v_admin, 'admin', case when p_paused then 'pause_hiring' else 'unpause_hiring' end, 'user', p_employer_id::text,
              jsonb_build_object('reason', case when p_paused then p_reason_code end, 'note_present', p_note is not null));
    perform app_private.enqueue_notification(p_employer_id, case when p_paused then 'hiring_paused' else 'hiring_resumed' end::notification_type, '{}'::jsonb,
      (case when p_paused then 'hpause:' else 'hresume:' end) || p_employer_id || ':' || (extract(epoch from app_private.clock()) * 1000)::bigint);
  end if;
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'hiring_paused', p_paused, 'changed', v_was <> p_paused,
    'live_jobs', (select count(*) from public.jobs j where j.employer_id = p_employer_id and j.status in ('open', 'filled') and j.moderation_status <> 'removed'),
    'confirmed_workers', (select count(*) from public.applications ap join public.jobs j on j.id = ap.job_id where j.employer_id = p_employer_id and j.status in ('open', 'filled') and ap.status = 'accepted'));
end $$;

select app_private.grant_rpc_catalogue();
