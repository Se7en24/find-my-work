-- =====================================================================
-- FMW | Slice 5a fix: which compensation records belong to one emergency review.
-- A whole-job review matched EVERY flagged record of the job, including the record of a worker removed earlier for an emergency (whose own review was still pending):
-- deciding the job also decided the removal's money, left the removal review with no record, and inflated the amounts shown. Test: supabase/tests/src/230.
-- Both functions below are their 20261201000300 bodies with the one predicate replaced.
-- =====================================================================
create function app_private.in_cancel_review(p_record_application uuid, p_record_job uuid, p_incident_application uuid, p_incident_job uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select case when p_incident_application is not null then p_record_application = p_incident_application                       -- a removal: that worker's record
              else p_record_job = p_incident_job and not exists (select 1 from app_private.employer_incidents x                -- a job cancel: every record of the job
                     where x.application_id = p_record_application and x.emergency_claimed) end $$;                          -- except those under a removal's own review
revoke execute on function app_private.in_cancel_review(uuid, uuid, uuid, uuid) from public, anon, authenticated;

create or replace function public.admin_list_compensation_issues(p_limit integer default 50, p_cursor text default null, p_kind text default null) returns jsonb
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
           i.tier::int tier, i.hours_before, (select count(*) from public.compensation_records c where c.status = 'flagged_review' and app_private.in_cancel_review(c.application_id, c.job_id, i.application_id, i.job_id))::int workers,
           (select coalesce(max(c.amount_inr), 0) from public.compensation_records c where c.status = 'flagged_review' and app_private.in_cancel_review(c.application_id, c.job_id, i.application_id, i.job_id))::int per_worker_inr,
           (select coalesce(sum(c.amount_inr), 0) from public.compensation_records c where c.status = 'flagged_review' and app_private.in_cancel_review(c.application_id, c.job_id, i.application_id, i.job_id))::int total_inr,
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

create or replace function public.admin_resolve_cancel_review(p_incident_id uuid, p_outcome text) returns jsonb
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
            where c.status = 'flagged_review' and app_private.in_cancel_review(c.application_id, c.job_id, i.application_id, i.job_id) order by c.id for update loop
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

select app_private.grant_rpc_catalogue();
