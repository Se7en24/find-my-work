-- =====================================================================
-- FMW | Slice 5a round 1 backend | part 3: the founder side of money (D29): emergency reviews and automatically settled records.
--  * admin_list_compensation_issues(p_limit, p_cursor, p_kind): reviews waiting first, then records the server closed by itself (last 60 days); admin role only, aal2, no phone, no id of a user.
--  * admin_resolve_cancel_review(p_incident_id, p_outcome): 'upheld' (the money is owed: the records become owed and the contact and 7-day clocks start now, the worker is told) or
--    'waived' (nothing is owed: the records become void, the incident does not count toward the employer band). Admin role, fresh second factor, audited (no reason, no amount in the audit row).
--  * admin_dashboard_counts: compensation_reviews_to_decide (a number for the admin role, null for a moderator).
--  * apply_retention also deletes removal reasons 180 days after the job.
-- Errors: 403 FORBIDDEN | REAUTH_REQUIRED, 404 NOT_FOUND, 409 INVALID_STATE, 422 INVALID_LIMIT | INVALID_CURSOR | INVALID_FILTER | INVALID_OUTCOME.
-- =====================================================================
create function public.admin_list_compensation_issues(p_limit integer default 50, p_cursor text default null, p_kind text default null) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin('admin'); v_items jsonb; v_next text; v_pri int; v_at timestamptz; v_id uuid;
begin
  if p_limit is null or p_limit not between 1 and 100 then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  if p_kind is not null and p_kind not in ('review', 'auto_settled') then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'kind'; end if;
  if p_cursor is not null then
    if p_cursor !~ '^[01]\|[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{6}Z\|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end if;
    begin v_pri := split_part(p_cursor, '|', 1)::int; v_at := split_part(p_cursor, '|', 2)::timestamptz; v_id := split_part(p_cursor, '|', 3)::uuid;
    exception when others then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end;
  end if;
  with u as (
    select 0 pri, i.id, 'review' kind, i.created_at ts, i.kind source, j.title job_title, (select e.display_label from public.employer_profiles e where e.user_id = i.employer_id) employer_name,
           (select app_private.applicant_display_name(p.display_name) from public.applications a join public.profiles p on p.id = a.seeker_id where a.id = i.application_id) worker_name,
           i.tier::int tier, i.hours_before, (select count(*) from public.compensation_records c where c.status = 'flagged_review' and (c.application_id = i.application_id or (i.application_id is null and c.job_id = i.job_id)))::int workers,
           (select coalesce(max(c.amount_inr), 0) from public.compensation_records c where c.status = 'flagged_review' and (c.application_id = i.application_id or (i.application_id is null and c.job_id = i.job_id)))::int per_worker_inr,
           (select coalesce(sum(c.amount_inr), 0) from public.compensation_records c where c.status = 'flagged_review' and (c.application_id = i.application_id or (i.application_id is null and c.job_id = i.job_id)))::int total_inr,
           'emergency' reason_code
      from app_private.employer_incidents i join public.jobs j on j.id = i.job_id where i.review_status = 'pending' and i.emergency_claimed and (p_kind is null or p_kind = 'review')
    union all
    select 1, c.id, 'auto_settled', c.settled_at, 'auto_settled', j.title, (select e.display_label from public.employer_profiles e where e.user_id = c.employer_id),
           app_private.applicant_display_name((select p.display_name from public.profiles p where p.id = c.worker_id)), c.tier::int, null::numeric, 1, c.amount_inr, c.amount_inr, null
      from public.compensation_records c join public.jobs j on j.id = c.job_id
     where c.auto_settled and c.settled_at > app_private.clock() - interval '60 days' and (p_kind is null or p_kind = 'auto_settled')),
  r as (select u.*, row_number() over (order by u.pri, u.ts desc, u.id desc) rn from u where p_cursor is null or u.pri > v_pri or (u.pri = v_pri and (u.ts, u.id) < (v_at, v_id))),
  s as (select * from r where r.rn <= p_limit + 1)
  select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'kind', s.kind, 'created_at', s.ts, 'source', s.source, 'job_title', s.job_title, 'employer_name', s.employer_name, 'worker_name', s.worker_name,
           'tier', s.tier, 'hours_before', s.hours_before, 'workers', s.workers, 'per_worker_inr', s.per_worker_inr, 'total_inr', s.total_inr, 'reason_code', s.reason_code) order by s.rn) filter (where s.rn <= p_limit), '[]'),
         (select l.pri || '|' || to_char(l.ts at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') || '|' || l.id from s l where l.rn = p_limit and exists (select 1 from s n where n.rn = p_limit + 1))
    into v_items, v_next from s;
  return jsonb_build_object('ok', true, 'items', v_items, 'next_cursor', v_next,
    'reviews_waiting', (select count(*) from app_private.employer_incidents where review_status = 'pending' and emergency_claimed));
end $$;

create function public.admin_resolve_cancel_review(p_incident_id uuid, p_outcome text) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh('admin'); i app_private.employer_incidents%rowtype; v_n int := 0; w record; v_want text;
begin
  if p_incident_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  if p_outcome is null or p_outcome not in ('upheld', 'waived') then raise exception 'INVALID_OUTCOME' using errcode = 'PT422'; end if;
  select * into i from app_private.employer_incidents where id = p_incident_id for update;
  if not found or not i.emergency_claimed then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if i.review_status <> 'pending' then
    if i.review_status = p_outcome then return jsonb_build_object('ok', true, 'id', i.id, 'outcome', p_outcome, 'changed', false, 'records', 0); end if;
    raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  for w in select c.id, c.worker_id, c.amount_inr from public.compensation_records c
            where c.status = 'flagged_review' and (c.application_id = i.application_id or (i.application_id is null and c.job_id = i.job_id)) order by c.id for update loop
    if p_outcome = 'upheld' then
      update public.compensation_records set status = 'owed', created_at = app_private.clock(), updated_at = now() where id = w.id;          -- the contact window and the 7 days start now
      perform app_private.enqueue_notification(w.worker_id, 'compensation_owed', jsonb_build_object('record_id', w.id, 'compensation_inr', w.amount_inr), 'owed:' || w.id);
    else
      update public.compensation_records set status = 'void', settled_at = app_private.clock(), updated_at = now() where id = w.id;
    end if;
    v_n := v_n + 1;
  end loop;
  update app_private.employer_incidents set review_status = p_outcome where id = i.id;
  perform app_private.mark_dirty(i.employer_id, 'employer');
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'resolve_cancel_review', 'incident', i.id::text, jsonb_build_object('outcome', p_outcome));
  return jsonb_build_object('ok', true, 'id', i.id, 'outcome', p_outcome, 'changed', true, 'records', v_n);
end $$;

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('admin_list_compensation_issues', 'written', 'SA', true), ('admin_resolve_cancel_review', 'written', 'SA', true)
  on conflict (name) do update set status = 'written';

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
    'compensation_reviews_to_decide', case when app_private.is_admin('admin') then (select count(*) from app_private.employer_incidents where review_status = 'pending' and emergency_claimed) end,
    'oldest_employer_wait_at', w.oldest, 'soonest_held_start', h.first_start, 'today', t);
end $function$;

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
  -- removal reasons (may be an emergency): 180 days after the job ended
  delete from app_private.removal_reasons c using public.jobs j where j.id = c.job_id and j.end_at < app_private.clock() - make_interval(days => 180);
  -- C6: audit_log is partitioned by month: keep the next months ready, drop whole partitions older than 24 months
  perform app_private.ensure_audit_partitions(3);
  perform app_private.drop_old_audit_partitions(24);
end $function$;

select app_private.grant_rpc_catalogue();
