-- =====================================================================
-- FMW | cancel reasons (founder decision 2026-12-08): the "Why are you cancelling?" choice of K13 is saved so the founder can follow up the flagged ones.
-- The reason can reveal a medical or safety matter. It lives ONLY in app_private.cancel_reasons (no client grant, no policy), it is never returned to the worker or the employer,
-- never put in a notification, the audit log or an error message, and it is read only by the admin role (not a moderator) at aal2.
--  * withdraw_application(p_application_id, p_reason text default null): codes emergency | unsafe | transport | other_job | other, else PT422 INVALID_REASON. Stored only when a CONFIRMED
--    booking is cancelled (leaving standby and withdrawing a pending application ask no reason, UX 2.19.6: a valid code sent there is ignored).
--  * admin_list_cancel_reasons(p_limit, p_cursor, p_include_reviewed): unsafe and emergency first, newest first, opaque keyset cursor. admin_mark_cancel_reason_reviewed(p_id): fresh second factor, audited.
--  * admin_dashboard_counts gains cancel_reasons_to_review (unreviewed unsafe and emergency; null for a moderator).
--  * Retention (apply_retention, nightly cron): deleted 180 days after the job ended; also when the account status is deleted. Rows also cascade with the application, job or profile.
-- =====================================================================
create table app_private.cancel_reasons (
  id bigint generated always as identity primary key,
  application_id uuid not null references public.applications(id) on delete cascade,
  job_id uuid not null references public.jobs(id) on delete cascade,
  worker_id uuid not null references public.profiles(id) on delete cascade,
  reason_code text not null check (reason_code in ('emergency', 'unsafe', 'transport', 'other_job', 'other')),
  hours_before numeric(8,2) not null,
  cancelled_at timestamptz not null,
  reviewed_at timestamptz,
  reviewed_by uuid
);
alter table app_private.cancel_reasons enable row level security;                 -- no policy: no client can read it
revoke all on app_private.cancel_reasons from public, anon, authenticated;
create index cancel_reasons_queue_ix on app_private.cancel_reasons ((reason_code in ('unsafe', 'emergency')) desc, cancelled_at desc, id desc);
comment on table app_private.cancel_reasons is 'Why a worker cancelled a confirmed booking (may be medical or safety). Admin role only, through admin_list_cancel_reasons. Deleted 180 days after the job; account deletion must delete it (it cascades with the profile).';

drop function public.withdraw_application(uuid);
CREATE FUNCTION public.withdraw_application(p_application_id uuid, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); v_job_id uuid; v_job public.jobs%rowtype; v_app public.applications%rowtype; v_kind text; v_promoted uuid; v_excused boolean := false;
        v_free boolean := false; v_rel jsonb := app_private.cfg('reliability'); v_now timestamptz := app_private.clock();
begin
  perform app_private.assert_onboarded(v_uid);
  if p_reason is not null and p_reason not in ('emergency', 'unsafe', 'transport', 'other_job', 'other') then raise exception 'INVALID_REASON' using errcode = 'PT422', hint = 'reason'; end if;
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
    if p_reason is not null then                                                           -- only a booked place: stored privately, never echoed, never in a notification or the audit log
      insert into app_private.cancel_reasons(application_id, job_id, worker_id, reason_code, hours_before, cancelled_at)
      values (v_app.id, v_job.id, v_uid, p_reason, round(extract(epoch from (v_job.start_at - v_now)) / 3600.0, 2), v_now);
    end if;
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

-- ---------- retention ----------
CREATE OR REPLACE FUNCTION app_private.apply_retention()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  delete from public.notifications where created_at < now() - interval '90 days';
  delete from app_private.rate_events where created_at < now() - interval '30 days';
  delete from app_private.sms_counters where window_start < now() - interval '30 days';
  delete from app_private.device_tokens where last_seen_at < now() - interval '60 days';
  delete from app_private.contact_reveals where created_at < now() - interval '12 months';
  delete from app_private.identity_flags where expires_at is not null and expires_at < now();
  delete from app_private.rescue_windows where expires_at < now();
  -- C4: exact worksite data (point and sealed address) 7 days after a job ended or was cancelled, unless a dispute or compensation is still open
  delete from app_private.job_private jp using public.jobs j
   where j.id = jp.job_id
     and ((j.status = 'completed' and j.end_at < now() - interval '7 days') or (j.status = 'cancelled' and coalesce(j.cancelled_at, j.end_at) < now() - interval '7 days'))
     and not exists (select 1 from public.applications a where a.job_id = j.id and a.disputed_at is not null and a.dispute_resolved_at is null)
     and not exists (select 1 from public.compensation_records c where c.job_id = j.id and c.status in ('owed','employer_marked_paid','flagged_review'));
  -- C13: report text 90 days after resolution (reason, status and ids stay)
  update public.reports set details = null, resolution_note = null
   where resolved_at is not null and resolved_at < now() - interval '90 days' and (details is not null or resolution_note is not null);
  -- C14: an application note 30 days after the application reached a terminal state and the job has ended
  update public.applications a set message = null from public.jobs j
   where j.id = a.job_id and a.message is not null and a.status in ('rejected','withdrawn','released','job_cancelled','attended','no_show')
     and a.updated_at < now() - interval '30 days' and j.end_at < now() - interval '30 days';
  -- cancel reasons (medical or safety): 180 days after the job ended, or as soon as the account is deleted
  delete from app_private.cancel_reasons c using public.jobs j where j.id = c.job_id and j.end_at < app_private.clock() - make_interval(days => 180);
  delete from app_private.cancel_reasons c using public.profiles p where p.id = c.worker_id and p.account_status = 'deleted';
  -- C6: audit_log is partitioned by month: keep the next months ready, drop whole partitions older than 24 months
  perform app_private.ensure_audit_partitions(3);
  perform app_private.drop_old_audit_partitions(24);
end $function$;

-- ---------- dashboard ----------
CREATE OR REPLACE FUNCTION public.admin_dashboard_counts()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare v_admin uuid := app_private.assert_admin(); v_now timestamptz := app_private.clock();
        d0 timestamptz := ((v_now at time zone 'Asia/Kolkata')::date)::timestamp at time zone 'Asia/Kolkata'; d1 timestamptz;
        w record; h record; t jsonb;
begin
  d1 := d0 + interval '1 day';
  select count(*) n, min(signed_up_at) oldest into w from app_private.waiting_employers();
  select count(*) n, count(*) filter (where start_at <= v_now + interval '24 hours') soon, count(*) filter (where pay_flag is not null) flagged, min(start_at) first_start
    into h from app_private.waiting_held_jobs();
  t := jsonb_build_object(
    'new_employers', (select count(*) from public.employer_profiles e join public.profiles p on p.id = e.user_id where p.created_at >= d0 and p.created_at < d1),
    'jobs_posted',   (select count(*) from public.jobs where created_at >= d0 and created_at < d1),
    'jobs_approved', (select count(*) from app_private.audit_log where action = 'approve_job' and created_at >= d0 and created_at < d1),
    'jobs_removed',  (select count(*) from app_private.audit_log where action = 'remove_job' and created_at >= d0 and created_at < d1),
    'new_seekers',   (select count(*) from public.seeker_profiles s join public.profiles p on p.id = s.user_id where p.created_at >= d0 and p.created_at < d1),
    'applications',  (select count(*) from public.applications where applied_at >= d0 and applied_at < d1),
    'verified',      (select count(*) from app_private.audit_log where action = 'verify_employer' and created_at >= d0 and created_at < d1),
    'admin_actions', (select count(*) from app_private.audit_log where actor_kind = 'admin' and created_at >= d0 and created_at < d1));
  return jsonb_build_object('ok', true, 'as_of', v_now, 'employers_waiting', w.n, 'held_jobs', h.n, 'held_starting_24h', h.soon, 'pay_flagged', h.flagged,
    'cancel_reasons_to_review', case when app_private.is_admin('admin') then (select count(*) from app_private.cancel_reasons where reviewed_at is null and reason_code in ('unsafe', 'emergency')) end,
    'oldest_employer_wait_at', w.oldest, 'soonest_held_start', h.first_start, 'today', t);
end $function$;

-- ---------- admin: the queue ----------
create function public.admin_list_cancel_reasons(p_limit integer default 50, p_cursor text default null, p_include_reviewed boolean default false) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin('admin'); v_items jsonb; v_next text; v_pri int; v_at timestamptz; v_id bigint;
begin
  if p_limit is null or p_limit not between 1 and 100 then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  if p_cursor is not null then
    if p_cursor !~ '^[01]\|[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{6}Z\|[0-9]{1,18}$' then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end if;
    begin v_pri := split_part(p_cursor, '|', 1)::int; v_at := split_part(p_cursor, '|', 2)::timestamptz; v_id := split_part(p_cursor, '|', 3)::bigint;
    exception when others then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end;
  end if;
  with q as (
    select c.*, case when c.reason_code in ('unsafe', 'emergency') then 0 else 1 end pri from app_private.cancel_reasons c
     where (coalesce(p_include_reviewed, false) or c.reviewed_at is null)),
  r as (
    select q.*, row_number() over (order by q.pri, q.cancelled_at desc, q.id desc) rn from q
     where p_cursor is null or q.pri > v_pri or (q.pri = v_pri and (q.cancelled_at, q.id) < (v_at, v_id))),
  s as (select * from r where r.rn <= p_limit + 1)
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', s.id, 'cancelled_at', s.cancelled_at, 'reason_code', s.reason_code, 'flagged', s.pri = 0, 'hours_before_start', s.hours_before,
           'job_title', (select j.title from public.jobs j where j.id = s.job_id),
           'employer_name', (select e.display_label from public.jobs j join public.employer_profiles e on e.user_id = j.employer_id where j.id = s.job_id),
           'worker_name', app_private.applicant_display_name((select p.display_name from public.profiles p where p.id = s.worker_id)),
           'reviewed_at', s.reviewed_at) order by s.rn) filter (where s.rn <= p_limit), '[]'),
         (select l.pri || '|' || to_char(l.cancelled_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') || '|' || l.id from s l where l.rn = p_limit and exists (select 1 from s n where n.rn = p_limit + 1))
    into v_items, v_next from s;
  return jsonb_build_object('ok', true, 'items', v_items, 'next_cursor', v_next,
    'unreviewed_flagged', (select count(*) from app_private.cancel_reasons where reviewed_at is null and reason_code in ('unsafe', 'emergency')));
end $$;

-- ---------- admin: mark one reviewed (fresh second factor, audited with no reason code) ----------
create function public.admin_mark_cancel_reason_reviewed(p_id bigint) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh('admin'); v_done timestamptz;
begin
  if p_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  select reviewed_at into v_done from app_private.cancel_reasons where id = p_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_done is not null then return jsonb_build_object('ok', true, 'id', p_id, 'changed', false); end if;
  update app_private.cancel_reasons set reviewed_at = app_private.clock(), reviewed_by = v_admin where id = p_id;
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'review_cancel_reason', 'cancel_reason', p_id::text, '{}');
  return jsonb_build_object('ok', true, 'id', p_id, 'changed', true);
end $$;

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('admin_list_cancel_reasons', 'written', 'SA', true), ('admin_mark_cancel_reason_reviewed', 'written', 'SA', true)
  on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
