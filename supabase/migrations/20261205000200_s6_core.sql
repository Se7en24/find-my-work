-- =====================================================================
-- FMW | Slice 6 round 1 part 2: the core (D32). Expand-only; replaced functions are CREATE OR REPLACE bodies of the latest committed versions with the changes marked.
--   * rating window: day 7 accepted, one second later refused (was refused at exactly day 7); the window of one slot can restart (applications.rating_basis_at) after a
--     No-show -> Came correction or an upheld dispute; a tag only with 4 or 5 stars (INVALID_TAG)
--   * "I was paid": paid_not_yet(app) stores the first "Not yet" (paid_not_yet_at); Not yet can become Yes (confirm_paid, unchanged); Yes is final.
--     Reminders: +24 h if silent (inside the call window when it can be, never before +2 h), one repeat 3 days after "Not yet", then nothing. Kept apart from compensation_records.
--   * Came -> No-show removes the employer's rating of that worker; No-show -> Came starts a fresh window and sends the two prompts
--   * dispute_attendance(app, reason): once per slot, 7 days from completion, fixed reasons, the employer gets an in-app row only while the 48 h correction window is open
--   * day-5 rating reminder (cron_rating_reminders), the time-revealed rating tells the rated person, employer rating average rounds to one decimal
-- =====================================================================
alter table public.applications
  add column paid_not_yet_at timestamptz,
  add column rating_basis_at timestamptz,                  -- when the 7-day rating window of THIS slot started, if not at completion
  add column dispute_reason text check (dispute_reason in ('there', 'sent_away', 'wrong_person', 'other')),
  add column dispute_outcome text check (dispute_outcome in ('upheld', 'rejected', 'corrected_by_employer')),
  add column dispute_resolved_by uuid,
  add constraint applications_notyet_only_attended check (paid_not_yet_at is null or status = 'attended');

update app_private.app_config set value = '{"paid_reminder_hours": 24, "paid_reminder_floor_hours": 2, "paid_repeat_days": 3, "paid_stop_days": 10, "rating_reminder_day": 5}'::jsonb || value, updated_at = now() where key = 'lifecycle';
insert into app_private.app_config(key, value) values ('marking_anomaly', '{"min_slots": 10, "min_share": 0.4, "window_days": 90}') on conflict (key) do nothing;

create function app_private.rating_closes_at(p_basis timestamptz, p_completed timestamptz) returns timestamptz
language sql stable set search_path = public, pg_temp as $$
  select coalesce(p_basis, p_completed) + make_interval(days => (app_private.cfg('lifecycle') ->> 'rating_window_days')::int) $$;
revoke execute on function app_private.rating_closes_at(timestamptz, timestamptz) from public, anon, authenticated;

create or replace function app_private.enqueue_core(p_user uuid, p_type notification_type, p_payload jsonb, p_dedupe text, p_row_only boolean) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare k text; v jsonb; v_id uuid;
begin
  p_payload := coalesce(p_payload, '{}'::jsonb);
  if jsonb_typeof(p_payload) <> 'object' then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  for k, v in select * from jsonb_each(p_payload) loop
    if k <> all (array['job_id','application_id','record_id','n','count','day','tier','auto','event','has_backup','until',
                       'kind','rate_until','replaced_by_application_id','compensation_inr','under_review','reason']) then
      raise exception 'NOTIFICATION_KEY_NOT_ALLOWED' using errcode = 'PT422', hint = k; end if;
    if jsonb_typeof(v) in ('object','array') or (jsonb_typeof(v) = 'string' and char_length(v #>> '{}') > 64) then
      raise exception 'NOTIFICATION_VALUE_NOT_ALLOWED' using errcode = 'PT422', hint = k; end if;
  end loop;
  -- First applicant pushes at once; more within 30 minutes update the same row (count n, unread again, no second push).
  if p_type = 'application_received' and p_payload ? 'job_id' and not exists (select 1 from public.notifications where user_id = p_user and dedupe_key = p_dedupe) then
    perform pg_advisory_xact_lock(hashtextextended('recv:' || p_user || ':' || (p_payload ->> 'job_id'), 0));
    update public.notifications set payload = jsonb_set(payload, '{n}', to_jsonb(coalesce((payload ->> 'n')::int, 1) + 1)), created_at = now(), read_at = null
     where id = (select id from public.notifications where user_id = p_user and type = 'application_received' and payload ->> 'job_id' = p_payload ->> 'job_id'
                    and created_at > now() - interval '30 minutes' order by created_at desc, id desc limit 1)
    returning id into v_id;
    if found then return; end if;
  end if;
  insert into public.notifications(user_id, type, payload, dedupe_key, space, push)
  values (p_user, p_type, p_payload, p_dedupe, app_private.notification_space(p_user, p_type, p_payload),
          (case when p_row_only or not app_private.push_wanted(p_type, p_payload) then 'skipped' else 'pending' end)::push_state)
  on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing;
end $$;

create or replace function public.submit_rating(p_application_id uuid, p_stars int, p_tag text default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_a public.applications%rowtype; v_j public.jobs%rowtype; v_dir rating_direction; v_ratee uuid; v_close timestamptz;
begin
  perform app_private.assert_onboarded(v_uid);
  select * into v_a from public.applications where id = p_application_id for update;                       -- M-02: serialises the two raters, reveal cannot be missed
  select * into v_j from public.jobs where id = v_a.job_id;
  if v_a.id is null or v_uid not in (v_a.seeker_id, v_j.employer_id) then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_j.status <> 'completed' or v_a.status <> 'attended' then raise exception 'NOT_RATEABLE' using errcode = 'PT409'; end if;   -- completed + attended; PAID is NOT required
  v_close := app_private.rating_closes_at(v_a.rating_basis_at, v_j.completed_at);
  if app_private.clock() > v_close then raise exception 'RATING_WINDOW_CLOSED' using errcode = 'PT409'; end if;      -- D32 #2: day 7 is accepted, one second later is not
  if p_stars is null or p_stars not between 1 and 5 then raise exception 'INVALID_STARS' using errcode = 'PT422'; end if;
  if v_uid = v_j.employer_id then v_dir := 'employer_to_seeker'; v_ratee := v_a.seeker_id; else v_dir := 'seeker_to_employer'; v_ratee := v_j.employer_id; end if;
  if p_tag is not null and (p_stars < 4 or not exists (select 1 from public.rating_tags where slug = p_tag and direction = v_dir and is_active)) then
    raise exception 'INVALID_TAG' using errcode = 'PT422'; end if;                                         -- tags are positive: only at 4 and 5 stars
  begin
    insert into public.ratings(application_id, job_id, rater_id, ratee_id, direction, stars, tag_slug, visible_at)
    values (p_application_id, v_j.id, v_uid, v_ratee, v_dir, p_stars, p_tag, v_close);
  exception when unique_violation then raise exception 'ALREADY_RATED' using errcode = 'PT409'; end;
  if exists (select 1 from public.ratings where application_id = p_application_id and rater_id <> v_uid) then
    update public.ratings set visible_at = app_private.clock() where application_id = p_application_id;
    perform app_private.mark_dirty(v_ratee, case when v_dir = 'employer_to_seeker' then 'seeker' else 'employer' end::app_mode);
    perform app_private.mark_dirty(v_uid, case when v_dir = 'employer_to_seeker' then 'employer' else 'seeker' end::app_mode);
    perform app_private.enqueue_notification(v_ratee, 'rating_revealed', jsonb_build_object('job_id', v_j.id, 'application_id', p_application_id), 'revealed:' || p_application_id || ':' || v_ratee);
    perform app_private.enqueue_notification(v_uid, 'rating_revealed', jsonb_build_object('job_id', v_j.id, 'application_id', p_application_id), 'revealed:' || p_application_id || ':' || v_uid);
  end if;
  return jsonb_build_object('submitted', true);
end $$;

-- "Not yet": stored, repeatable, never downgrades a Yes. Worker only, an attended slot of a completed job.
create function public.paid_not_yet(p_application_id uuid) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); a public.applications%rowtype;
begin
  perform app_private.assert_onboarded(v_uid);
  select a2.* into a from public.applications a2 join public.jobs j on j.id = a2.job_id
   where a2.id = p_application_id and a2.seeker_id = v_uid and a2.status = 'attended' and j.status = 'completed' for update of a2;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if a.paid_confirmed_at is not null then return jsonb_build_object('paid_state', 'yes'); end if;       -- Yes is final
  update public.applications set paid_not_yet_at = coalesce(paid_not_yet_at, app_private.clock()) where id = a.id;
  return jsonb_build_object('paid_state', 'not_yet');
end $$;

create or replace function public.mark_attendance(p_application_id uuid, p_attended boolean)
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
         paid_not_yet_at = case when p_attended then paid_not_yet_at else null end,
         rating_basis_at = case when p_attended then app_private.clock() else rating_basis_at end,
         dispute_resolved_at = case when p_attended and disputed_at is not null and dispute_resolved_at is null then app_private.clock() else dispute_resolved_at end,
         dispute_outcome = case when p_attended and disputed_at is not null and dispute_resolved_at is null then 'corrected_by_employer' else dispute_outcome end where id = v_a.id;
  if not p_attended then delete from public.ratings where application_id = v_a.id and direction = 'employer_to_seeker'; end if;      -- Came -> No-show: the employer's rating of that worker goes (none is visible yet, checked above)
  update app_private.reliability_events set voided = true where application_id = v_a.id and kind in ('attended','no_show') and not voided;
  perform app_private.record_reliability_event(v_a.seeker_id, v_a.id, v_j.id, case when p_attended then 'attended' else 'no_show' end::reliability_event_kind);
  perform app_private.mark_dirty(v_uid, 'employer');
  if p_attended then       -- No-show -> Came: a fresh 7-day rating window (rating_basis_at) and the worker's two prompts (keys keep a repeat from sending twice)
    perform app_private.enqueue_notification(v_a.seeker_id, 'rate_prompt', jsonb_build_object('job_id', v_j.id, 'application_id', v_a.id, 'rate_until', app_private.rating_closes_at(null, app_private.clock())), 'rate:' || v_a.id);
    perform app_private.enqueue_notification(v_a.seeker_id, 'paid_prompt', jsonb_build_object('job_id', v_j.id, 'application_id', v_a.id), 'paid:' || v_a.id);
  end if;
  return jsonb_build_object('status', case when p_attended then 'attended' else 'no_show' end);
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
  update public.applications set status = 'released', decision_reason = 'unused_backup', decided_at = app_private.clock() where job_id = p_job_id and status = 'backup';
  update public.jobs set status = 'completed', completed_at = app_private.clock(), backup_filled = 0 where id = p_job_id;
  perform app_private.enqueue_notification(a.seeker_id, 'rate_prompt', jsonb_build_object('job_id', p_job_id, 'application_id', a.id, 'rate_until', app_private.rating_closes_at(null, app_private.clock())), 'rate:' || a.id) from public.applications a where a.job_id = p_job_id and a.status = 'attended';
  perform app_private.enqueue_notification(a.seeker_id, 'paid_prompt', jsonb_build_object('job_id', p_job_id, 'application_id', a.id), 'paid:' || a.id) from public.applications a where a.job_id = p_job_id and a.status = 'attended';
  perform app_private.enqueue_notification(v_uid, 'rate_prompt', jsonb_build_object('job_id', p_job_id, 'rate_until', app_private.rating_closes_at(null, app_private.clock())), 'rate:emp:' || p_job_id);
  perform app_private.mark_dirty(v_uid, 'employer');
  return jsonb_build_object('job_id', p_job_id, 'status', 'completed');
end $function$;

create or replace function app_private.cron_payment_nudges() returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_now timestamptz := app_private.clock(); v_l jsonb := app_private.cfg('lifecycle');
        v_floor interval := make_interval(hours => coalesce((v_l ->> 'paid_reminder_floor_hours')::int, 2)); v_first interval := make_interval(hours => coalesce((v_l ->> 'paid_reminder_hours')::int, 24));
        v_stop interval := make_interval(days => coalesce((v_l ->> 'paid_stop_days')::int, 10)); v_rep interval := make_interval(days => coalesce((v_l ->> 'paid_repeat_days')::int, 3));
begin
  -- D32 #1: one reminder when still silent (completion + 24 h, but inside the call window when it can be, never before +2 h)
  perform app_private.enqueue_notification(a.seeker_id, 'paid_reminder', jsonb_build_object('job_id', a.job_id, 'application_id', a.id, 'kind', 'reminder'), 'paidrem:' || a.id || ':1')
    from public.applications a join public.jobs j on j.id = a.job_id
   where a.status = 'attended' and a.paid_confirmed_at is null and a.paid_not_yet_at is null and j.status = 'completed'
     and v_now >= greatest(j.completed_at + v_floor, least(j.completed_at + v_first, j.end_at + interval '46 hours')) and v_now < j.completed_at + v_stop;
  -- one repeat 3 days after "Not yet", still no Yes; then nothing more, ever
  perform app_private.enqueue_notification(a.seeker_id, 'paid_reminder', jsonb_build_object('job_id', a.job_id, 'application_id', a.id, 'kind', 'repeat'), 'paidrem:' || a.id || ':2')
    from public.applications a join public.jobs j on j.id = a.job_id
   where a.status = 'attended' and a.paid_confirmed_at is null and a.paid_not_yet_at is not null and j.status = 'completed' and v_now >= a.paid_not_yet_at + v_rep;
  perform app_private.enqueue_notification(c.employer_id, 'compensation_reminder', jsonb_build_object('record_id', c.id),
         'comprem:' || c.id || ':' || (extract(epoch from v_now)::bigint / 259200))
    from public.compensation_records c where c.status = 'owed' and c.created_at < v_now - interval '3 days';
end $$;

create or replace function app_private.fold_visible_ratings() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0; v_now timestamptz := app_private.clock();
begin
  for r in select id, ratee_id, direction, job_id, application_id from public.ratings where visible_at <= v_now and reputation_applied_at is null order by id limit 500 for update skip locked loop
    perform app_private.mark_dirty(r.ratee_id, (case when r.direction = 'employer_to_seeker' then 'seeker' else 'employer' end)::app_mode);
    perform app_private.enqueue_notification(r.ratee_id, 'rating_revealed', jsonb_build_object('job_id', r.job_id, 'application_id', r.application_id), 'revealed:' || r.application_id || ':' || r.ratee_id);
    update public.ratings set reputation_applied_at = v_now where id = r.id;
    n := n + 1;
  end loop;
  return n;
end $$;

create or replace function app_private.refresh_employer(p_user uuid) returns void language plpgsql security definer set search_path = public, pg_temp as $$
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
  update public.employer_profiles set rating_avg = case when rc > 0 then round(rs::numeric / rc, 1) end, rating_count = rc, jobs_completed = e.done where user_id = p_user;
end $$;

-- ---------- dispute: once per slot, fixed reasons ----------
drop function public.dispute_attendance(uuid);
create function public.dispute_attendance(p_application_id uuid, p_reason text default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_l jsonb := app_private.cfg('lifecycle'); v_now timestamptz := app_private.clock(); v_job uuid; v_emp uuid; v_marked timestamptz;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_reason is not null and p_reason not in ('there', 'sent_away', 'wrong_person', 'other') then raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  perform pg_advisory_xact_lock(hashtextextended('dispute:' || v_uid::text, 0));
  if (select count(*) from public.applications where seeker_id = v_uid and disputed_at is not null and dispute_resolved_at is null) >= (v_l ->> 'max_open_disputes')::int then
    raise exception 'TOO_MANY_DISPUTES' using errcode = 'PT429'; end if;
  update public.applications a set disputed_at = v_now, dispute_reason = p_reason from public.jobs j
   where a.id = p_application_id and a.seeker_id = v_uid and a.status = 'no_show' and a.disputed_at is null and j.id = a.job_id and j.status = 'completed'
     and v_now <= j.completed_at + make_interval(days => (v_l ->> 'dispute_window_days')::int)           -- D32 #3: 7 days from completion
   returning a.job_id, j.employer_id, a.attendance_marked_at into v_job, v_emp, v_marked;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  update app_private.reliability_events set disputed = true where application_id = p_application_id and kind = 'no_show' and not voided;     -- the penalty is frozen
  perform app_private.mark_dirty(v_uid, 'seeker');
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id) values (v_uid, 'user', 'dispute_attendance', 'application', p_application_id::text);
  if v_now <= v_marked + make_interval(hours => (v_l ->> 'correction_hours')::int) then                 -- the employer is told only while they can still fix the mark themselves
    perform app_private.enqueue_note_only(v_emp, 'dispute_opened', jsonb_build_object('job_id', v_job, 'application_id', p_application_id), 'disp:' || p_application_id);
  end if;
  return jsonb_build_object('disputed', true);
end $$;

-- ---------- day-5 rating reminder: once, only to who has not rated, only while the window is open ----------
create function app_private.cron_rating_reminders() returns int
language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0; v_now timestamptz := app_private.clock(); v_day interval := make_interval(days => coalesce((app_private.cfg('lifecycle') ->> 'rating_reminder_day')::int, 5));
begin
  for r in select a.id, a.seeker_id, a.job_id, app_private.rating_closes_at(a.rating_basis_at, j.completed_at) closes
             from public.applications a join public.jobs j on j.id = a.job_id
            where a.status = 'attended' and j.status = 'completed' and v_now >= coalesce(a.rating_basis_at, j.completed_at) + v_day
              and v_now <= app_private.rating_closes_at(a.rating_basis_at, j.completed_at)
              and not exists (select 1 from public.ratings x where x.application_id = a.id and x.direction = 'seeker_to_employer') loop
    perform app_private.enqueue_notification(r.seeker_id, 'rate_prompt', jsonb_build_object('job_id', r.job_id, 'application_id', r.id, 'kind', 'nudge', 'rate_until', r.closes), 'raterem:' || r.id || ':' || r.seeker_id);
    n := n + 1;
  end loop;
  for r in select j.id job_id, j.employer_id, min(app_private.rating_closes_at(a.rating_basis_at, j.completed_at)) closes
             from public.applications a join public.jobs j on j.id = a.job_id
            where a.status = 'attended' and j.status = 'completed' and v_now >= coalesce(a.rating_basis_at, j.completed_at) + v_day
              and v_now <= app_private.rating_closes_at(a.rating_basis_at, j.completed_at)
              and not exists (select 1 from public.ratings x where x.application_id = a.id and x.direction = 'employer_to_seeker')
            group by j.id, j.employer_id loop                                                                  -- employers: one per job, not per worker
    perform app_private.enqueue_notification(r.employer_id, 'rate_prompt', jsonb_build_object('job_id', r.job_id, 'kind', 'nudge', 'rate_until', r.closes), 'raterem:emp:' || r.job_id);
    n := n + 1;
  end loop;
  return n;
end $$;
revoke execute on function app_private.cron_rating_reminders() from public, anon, authenticated;
select cron.schedule('rating-reminders', '*/10 * * * *', $$ select app_private.cron_rating_reminders() $$);

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('paid_not_yet', 'written', 'S6', true) on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
