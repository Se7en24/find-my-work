-- =====================================================================
-- FMW | Slice 6 round 1 part 5: the admin side of disputes and the marking anomaly list (D32 #3, #4).
--   admin_list_disputes(p_limit, p_cursor, p_status 'open' | 'resolved')   moderator; open first = oldest first; resolved = newest first
--   admin_resolve_dispute(p_application_id, p_outcome 'upheld' | 'rejected', p_note)   admin, fresh second factor, audited, idempotent for the same outcome
--       upheld: the slot becomes Came, the no-show event is voided and an attended event written, a fresh 7-day rating window starts, the worker gets the paid and rate prompts
--       rejected: the no-show stands and counts from now (the frozen event is replaced by a new one, so the pause rule sees it as new)
--   admin_list_marking_anomalies()   moderator; employers with >= min_slots marked slots in window_days and >= min_share no-shows (config marking_anomaly). List only, no action.
-- =====================================================================
create function public.admin_list_disputes(p_limit integer default 50, p_cursor text default null, p_status text default 'open') returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_items jsonb; v_next text; v_at timestamptz; v_id uuid; v_open boolean; v_now timestamptz := app_private.clock();
begin
  if p_limit is null or p_limit not between 1 and 100 then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  if p_status is null or p_status not in ('open', 'resolved') then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'status'; end if;
  v_open := p_status = 'open';
  if p_cursor is not null then
    if p_cursor !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{6}Z\|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end if;
    v_at := split_part(p_cursor, '|', 1)::timestamptz; v_id := split_part(p_cursor, '|', 2)::uuid;
  end if;
  with b as (
    select a.id, a.disputed_at, a.dispute_resolved_at, a.dispute_outcome, a.dispute_reason, a.attendance_marked_at, j.id job_id, j.title, j.completed_at, j.employer_id, a.seeker_id,
           coalesce(a.dispute_resolved_at, a.disputed_at) sk
      from public.applications a join public.jobs j on j.id = a.job_id
     where a.disputed_at is not null and ((v_open and a.dispute_resolved_at is null and a.status = 'no_show') or (not v_open and a.dispute_resolved_at is not null))),
  r as (select b.*, row_number() over (order by (case when v_open then b.sk end) asc nulls last, (case when v_open then b.id end) asc nulls last,
                                                (case when not v_open then b.sk end) desc nulls last, (case when not v_open then b.id end) desc nulls last) rn
          from b where p_cursor is null or (case when v_open then (b.sk, b.id) > (v_at, v_id) else (b.sk, b.id) < (v_at, v_id) end)),
  s as (select * from r where r.rn <= p_limit + 1)
  select coalesce(jsonb_agg(jsonb_build_object('application_id', s.id, 'job_id', s.job_id, 'job_title', s.title, 'employer_id', s.employer_id,
           'employer_name', (select e.display_label from public.employer_profiles e where e.user_id = s.employer_id),
           'worker_name', app_private.applicant_display_name((select p.display_name from public.profiles p where p.id = s.seeker_id)),
           'marked_at', s.attendance_marked_at, 'disputed_at', s.disputed_at, 'dispute_age_hours', round(extract(epoch from (coalesce(s.dispute_resolved_at, v_now) - s.disputed_at)) / 3600.0, 1),
           'reason_code', s.dispute_reason, 'status', case when s.dispute_resolved_at is null then 'open' else 'resolved' end, 'outcome', s.dispute_outcome, 'resolved_at', s.dispute_resolved_at,
           'employer_marked_90d', (select count(*) from public.applications x join public.jobs xj on xj.id = x.job_id where xj.employer_id = s.employer_id and x.status in ('attended', 'no_show') and x.attendance_marked_at > v_now - interval '90 days'),
           'employer_no_shows_90d', (select count(*) from public.applications x join public.jobs xj on xj.id = x.job_id where xj.employer_id = s.employer_id and x.status = 'no_show' and x.attendance_marked_at > v_now - interval '90 days'))
           order by s.rn) filter (where s.rn <= p_limit), '[]'),
         (select to_char(l.sk at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') || '|' || l.id from s l where l.rn = p_limit and exists (select 1 from s n where n.rn = p_limit + 1))
    into v_items, v_next from s;
  return jsonb_build_object('ok', true, 'items', v_items, 'next_cursor', v_next,
    'open_count', (select count(*) from public.applications where disputed_at is not null and dispute_resolved_at is null and status = 'no_show'));
end $$;

create function public.admin_resolve_dispute(p_application_id uuid, p_outcome text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh('admin'); a public.applications%rowtype; j public.jobs%rowtype; v_now timestamptz := app_private.clock();
begin
  if p_application_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  if p_outcome is null or p_outcome not in ('upheld', 'rejected') then raise exception 'INVALID_OUTCOME' using errcode = 'PT422'; end if;
  perform app_private.assert_note(p_note);
  select * into a from public.applications where id = p_application_id for update;
  if not found or a.disputed_at is null then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into j from public.jobs where id = a.job_id;
  if a.dispute_resolved_at is not null then
    if a.dispute_outcome = p_outcome then return jsonb_build_object('ok', true, 'application_id', a.id, 'outcome', p_outcome, 'changed', false); end if;
    raise exception 'INVALID_STATE' using errcode = 'PT409';                                                    -- decided, or the employer corrected the mark first
  end if;
  if a.status <> 'no_show' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  update app_private.reliability_events set voided = true where application_id = a.id and kind in ('attended', 'no_show') and not voided;
  if p_outcome = 'upheld' then
    update public.applications set status = 'attended', dispute_resolved_at = v_now, dispute_outcome = 'upheld', dispute_resolved_by = v_admin, rating_basis_at = v_now where id = a.id;
    perform app_private.record_reliability_event(a.seeker_id, a.id, a.job_id, 'attended');
    perform app_private.enqueue_notification(a.seeker_id, 'rate_prompt', jsonb_build_object('job_id', a.job_id, 'application_id', a.id, 'rate_until', app_private.rating_closes_at(v_now, null)), 'rate:' || a.id);
    perform app_private.enqueue_notification(a.seeker_id, 'paid_prompt', jsonb_build_object('job_id', a.job_id, 'application_id', a.id), 'paid:' || a.id);
    perform app_private.mark_dirty(j.employer_id, 'employer');
  else
    update public.applications set dispute_resolved_at = v_now, dispute_outcome = 'rejected', dispute_resolved_by = v_admin where id = a.id;
    perform app_private.record_reliability_event(a.seeker_id, a.id, a.job_id, 'no_show');                       -- a fresh event: the penalty counts from now
  end if;
  perform app_private.mark_dirty(a.seeker_id, 'seeker');
  perform app_private.enqueue_note_only(a.seeker_id, 'dispute_resolved', jsonb_build_object('job_id', a.job_id, 'application_id', a.id, 'kind', p_outcome), 'disputeres:' || a.id);
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'resolve_dispute', 'application', a.id::text, jsonb_build_object('outcome', p_outcome, 'note_present', p_note is not null));
  return jsonb_build_object('ok', true, 'application_id', a.id, 'outcome', p_outcome, 'changed', true);
end $$;

create function public.admin_list_marking_anomalies() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_c jsonb := app_private.cfg('marking_anomaly'); v_now timestamptz := app_private.clock(); v_items jsonb;
begin
  select coalesce(jsonb_agg(jsonb_build_object('employer_id', x.employer_id, 'employer_name', (select e.display_label from public.employer_profiles e where e.user_id = x.employer_id),
           'marked', x.marked, 'no_shows', x.ns, 'no_show_share', round(x.ns::numeric / x.marked, 2),
           'unmarked_jobs', coalesce((select rp.unmarked_jobs from public.reputation rp where rp.user_id = x.employer_id and rp.role = 'employer'), 0),
           'window_days', (v_c ->> 'window_days')::int) order by x.ns::numeric / x.marked desc, x.marked desc, x.employer_id), '[]') into v_items
    from (select j.employer_id, count(*) marked, count(*) filter (where a.status = 'no_show') ns
            from public.applications a join public.jobs j on j.id = a.job_id
           where a.status in ('attended', 'no_show') and a.attendance_marked_at > v_now - make_interval(days => (v_c ->> 'window_days')::int)
           group by j.employer_id) x
   where x.marked >= (v_c ->> 'min_slots')::int and x.ns::numeric / x.marked >= (v_c ->> 'min_share')::numeric;
  return jsonb_build_object('ok', true, 'items', v_items);
end $$;

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('admin_list_disputes', 'written', 'S6', true), ('admin_resolve_dispute', 'written', 'S6', true), ('admin_list_marking_anomalies', 'written', 'S6', true)
  on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
