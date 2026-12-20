-- =====================================================================
-- FMW | Slice 7 round 1 part 4: the admin side of reports, and ban / restore / suspend (D33 #2, #4).
--   admin_list_reports(p_limit, p_cursor, p_status 'open' | 'resolved', p_filter null | 'underage' | 'ping' | 'held')   moderator, aal2. Under 18 first, then oldest first. Reporters appear as a masked reference only
--       (never a name or phone). Top level: open_count, underage_open, ping_count (the founder list: an established employer with 3 counted reports, or one over the weekly cap).
--   admin_resolve_report(p_report_id, p_outcome 'actioned' | 'dismissed', p_note_code)   moderator, fresh second factor, audited. The reporter gets a row "we looked at your report" (never the outcome).
--       Dismissing the reports of a held job releases the hold when fewer than 3 counted open reports remain (only reports after the release can hold it again).
--   admin_user_action(p_user_id, p_action 'ban' | 'restore' | 'suspend' | 'unsuspend', p_reason_code, p_days)   admin role, fresh second factor, audited, never on an admin or on yourself.
--       ban: status banned, sessions and refresh tokens deleted, the Auth ban flag set, the phone remembered for ever (identity_flags kind ban, keyed hash), devices removed; an employer's open jobs are cancelled with
--            no penalty to workers, no compensation, the ordinary "job cancelled" with the rescue sentence; a worker's applications end with no reliability event. Compensation records that already exist stay.
--       suspend 1 to 30 days: suspended_until; the same enforcement as a ban while it lasts (nothing is cancelled); the end comes by itself.
--       restore: active again, flag and ban removed; cancelled jobs stay cancelled.
-- =====================================================================
create function public.admin_list_reports(p_limit integer default 50, p_cursor text default null, p_status text default 'open', p_filter text default null) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_items jsonb; v_next text; v_open boolean; v_pri int; v_at timestamptz; v_id uuid; v_now timestamptz := now();
begin
  if p_limit is null or p_limit not between 1 and 100 then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  if p_status is null or p_status not in ('open', 'resolved') then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'status'; end if;
  if p_filter is not null and p_filter not in ('underage', 'ping', 'held') then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'filter'; end if;
  v_open := p_status = 'open';
  if p_cursor is not null then
    if p_cursor !~ '^[01]\|[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{6}Z\|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end if;
    v_pri := split_part(p_cursor, '|', 1)::int; v_at := split_part(p_cursor, '|', 2)::timestamptz; v_id := split_part(p_cursor, '|', 3)::uuid;
  end if;
  with b as (
    select r.*, case when v_open and r.reason = 'underage' then 0 else 1 end pri, coalesce(r.resolved_at, r.created_at) sk, j.title jtitle, j.employer_id jemp, j.status jstatus, j.report_held_at, j.report_ping_at
      from public.reports r left join public.jobs j on j.id = r.target_job_id
     where ((v_open and r.status in ('open', 'reviewing')) or (not v_open and r.status in ('actioned', 'dismissed')))
       and (p_filter is null or (p_filter = 'underage' and r.reason = 'underage') or (p_filter = 'ping' and j.report_ping_at is not null) or (p_filter = 'held' and j.report_held_at is not null))),
  r as (select b.*, row_number() over (order by (case when v_open then b.pri end) asc nulls last, (case when v_open then b.sk end) asc nulls last, (case when v_open then b.id end) asc nulls last,
                                                (case when not v_open then b.sk end) desc nulls last, (case when not v_open then b.id end) desc nulls last) rn
          from b where p_cursor is null or (case when v_open then (b.pri, b.sk, b.id) > (v_pri, v_at, v_id) else (b.sk, b.id) < (v_at, v_id) end)),
  s as (select * from r where r.rn <= p_limit + 1)
  select coalesce(jsonb_agg(jsonb_build_object('report_id', s.id, 'target_type', s.target_type, 'target_id', coalesce(s.target_job_id, s.target_user_id),
           'target_label', case when s.target_type = 'job' then s.jtitle else coalesce((select e.display_label from public.employer_profiles e where e.user_id = s.target_user_id),
                                    app_private.applicant_display_name((select p.display_name from public.profiles p where p.id = s.target_user_id)), 'Former user') end,
           'employer_name', (select e.display_label from public.employer_profiles e where e.user_id = s.jemp), 'job_status', s.jstatus,
           'reason', s.reason, 'underage', s.reason = 'underage', 'counted', s.counts_toward_hold,
           'open_reports_on_target', (select count(*) from public.reports x where x.status in ('open', 'reviewing') and x.target_job_id is not distinct from s.target_job_id and x.target_user_id is not distinct from s.target_user_id),
           'counted_reporters', (select count(distinct x.reporter_id) from public.reports x where x.status in ('open', 'reviewing') and x.counts_toward_hold and x.target_job_id is not distinct from s.target_job_id and s.target_job_id is not null),
           'reporter_ref', 'r' || substr(md5(s.reporter_id::text || ':ref'), 1, 8), 'details', s.details, 'created_at', s.created_at, 'age_hours', round(extract(epoch from (v_now - s.created_at)) / 3600.0, 1),
           'status', s.status, 'outcome', case when s.status in ('actioned', 'dismissed') then s.status end, 'resolved_at', s.resolved_at, 'resolution_code', s.resolution_note,
           'job_held_by_reports', s.report_held_at is not null, 'founder_ping', s.report_ping_at is not null and s.report_held_at is null) order by s.rn) filter (where s.rn <= p_limit), '[]'),
         (select (case when v_open then l.pri else 0 end) || '|' || to_char(l.sk at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') || '|' || l.id from s l where l.rn = p_limit and exists (select 1 from s n where n.rn = p_limit + 1))
    into v_items, v_next from s;
  return jsonb_build_object('ok', true, 'items', v_items, 'next_cursor', v_next,
    'open_count', (select count(*) from public.reports where status in ('open', 'reviewing')),
    'underage_open', (select count(*) from public.reports where status in ('open', 'reviewing') and reason = 'underage'),
    'ping_count', (select count(*) from public.jobs where report_ping_at is not null and report_held_at is null and status in ('open', 'filled')));
end $$;

create function public.admin_resolve_report(p_report_id uuid, p_outcome text, p_note_code text default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); r public.reports%rowtype; j public.jobs%rowtype; v_c jsonb := app_private.cfg('safety') -> 'report'; v_n int; v_released boolean := false;
begin
  if p_report_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  if p_outcome is null or p_outcome not in ('actioned', 'dismissed') then raise exception 'INVALID_OUTCOME' using errcode = 'PT422'; end if;
  if p_note_code is not null and p_note_code not in ('confirmed', 'not_a_violation', 'not_enough_info', 'handled_elsewhere', 'other') then raise exception 'INVALID_NOTE' using errcode = 'PT422'; end if;
  select * into r from public.reports where id = p_report_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if r.status in ('actioned', 'dismissed') then
    if r.status::text = p_outcome then return jsonb_build_object('ok', true, 'report_id', r.id, 'outcome', p_outcome, 'changed', false); end if;
    raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  update public.reports set status = p_outcome::report_status, resolved_at = now(), reviewed_by = v_admin, resolution_note = p_note_code where id = r.id;
  if p_outcome = 'dismissed' and r.target_job_id is not null then
    select * into j from public.jobs where id = r.target_job_id for update;
    if found and (j.report_held_at is not null or j.report_ping_at is not null) then
      select count(distinct x.reporter_id) into v_n from public.reports x where x.target_job_id = j.id and x.counts_toward_hold and x.status in ('open', 'reviewing')
         and (j.report_hold_released_at is null or x.created_at > j.report_hold_released_at);
      if v_n < (v_c ->> 'hold_reporters')::int then
        update public.jobs set report_held_at = null, report_ping_at = null, report_hold_released_at = now() where id = j.id;
        v_released := j.report_held_at is not null;
        insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details) values (v_admin, 'admin', 'report_release', 'job', j.id::text, jsonb_build_object('employer', j.employer_id));
      end if;
    end if;
  end if;
  perform app_private.enqueue_notification(r.reporter_id, 'report_outcome', jsonb_build_object('record_id', r.id, 'kind', 'reviewed'), 'rep:' || r.id);
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'resolve_report', 'report', r.id::text, jsonb_build_object('outcome', p_outcome, 'reason', r.reason::text, 'note', coalesce(p_note_code, 'none')));
  return jsonb_build_object('ok', true, 'report_id', r.id, 'outcome', p_outcome, 'changed', true, 'hold_released', v_released);
end $$;

-- ---------- ban, restore, suspend ----------
create function app_private.end_banned_user_bookings(p_user uuid) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare j public.jobs%rowtype; a public.applications%rowtype; v_jobs int := 0; v_apps int := 0; v_now timestamptz := app_private.clock(); r record; v_freed boolean;
begin
  -- 1) the person's own jobs (as an employer): everything ends with no penalty and no compensation; booked workers get the ordinary cancel text and the rescue sentence
  for r in select id from public.jobs where employer_id = p_user and status in ('draft', 'open', 'filled') order by id loop
    select * into j from public.jobs where id = r.id for update;
    for a in select * from public.applications ap where ap.job_id = j.id and ap.status in ('pending', 'backup', 'accepted') order by ap.id for update loop
      update public.applications set status = (case when a.status = 'pending' then 'rejected' else 'job_cancelled' end)::application_status, accepted_period = null, decided_at = v_now,
             decision_reason = case when a.status = 'pending' then 'job_closed' else decision_reason end where id = a.id;
      perform app_private.enqueue_notification(a.seeker_id, 'job_cancelled', jsonb_build_object('job_id', j.id, 'tier', 0, 'compensation_inr', 0, 'under_review', false), 'jc:' || a.id);
      if a.status = 'accepted' and j.start_at > v_now then perform app_private.start_rescue(a.seeker_id, j.id, j.start_at); end if;
      v_apps := v_apps + 1;
    end loop;
    update public.jobs set status = 'cancelled', cancelled_at = v_now, cancel_reason_code = 'account_banned', confirmed_count = 0, backup_filled = 0 where id = j.id;
    v_jobs := v_jobs + 1;
  end loop;
  -- 2) the person's own applications (as a worker): ended with no reliability event; the employer sees an ordinary withdrawal
  for r in select distinct ap.job_id id from public.applications ap where ap.seeker_id = p_user and ap.status in ('pending', 'backup', 'accepted') order by 1 loop
    select * into j from public.jobs where id = r.id for update; v_freed := false;
    for a in select * from public.applications ap where ap.job_id = j.id and ap.seeker_id = p_user and ap.status in ('pending', 'backup', 'accepted') order by ap.id for update loop
      update public.applications set status = 'withdrawn', accepted_period = null where id = a.id;
      if a.status = 'accepted' then update public.jobs set confirmed_count = confirmed_count - 1 where id = j.id; v_freed := true;
        perform app_private.enqueue_notification(j.employer_id, 'application_withdrawn', jsonb_build_object('job_id', j.id, 'application_id', a.id), 'wd:' || a.id);
      elsif a.status = 'backup' then update public.jobs set backup_filled = backup_filled - 1 where id = j.id; end if;
      v_apps := v_apps + 1;
    end loop;
    if v_freed then perform app_private.promote_next_backup(j.id);
      update public.jobs set status = 'open', filled_at = null where id = j.id and status = 'filled' and confirmed_count < needed_count; end if;
  end loop;
  return jsonb_build_object('jobs', v_jobs, 'applications', v_apps);
end $$;
revoke execute on function app_private.end_banned_user_bookings(uuid) from public, anon, authenticated;

create function public.admin_user_action(p_user_id uuid, p_action text, p_reason_code text default null, p_days integer default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh('admin'); p public.profiles%rowtype; v_phone text; v_until timestamptz; v_ended jsonb := '{}'::jsonb; v_changed boolean := true;
begin
  if p_user_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  if p_action is null or p_action not in ('ban', 'restore', 'suspend', 'unsuspend') then raise exception 'INVALID_ACTION' using errcode = 'PT422'; end if;
  if p_action in ('ban', 'suspend') and (p_reason_code is null or p_reason_code not in ('scam', 'fee_asked', 'unsafe', 'under_18', 'abuse', 'other')) then raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  if p_action = 'suspend' and (p_days is null or p_days not between 1 and 30) then raise exception 'INVALID_DAYS' using errcode = 'PT422'; end if;
  perform app_private.rate_limit(v_admin, 'admin_user_action', 60, interval '1 hour');
  if p_user_id = v_admin or exists (select 1 from app_private.admin_roles r where r.user_id = p_user_id and r.revoked_at is null) then raise exception 'INVALID_STATE' using errcode = 'PT409', hint = 'admin'; end if;
  select * into p from public.profiles where id = p_user_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select phone into v_phone from auth.users where id = p_user_id;
  if p_action = 'ban' then
    if p.account_status = 'banned' then v_changed := false;
    else
      if p.account_status in ('pending_deletion', 'deleted') then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
      update public.profiles set account_status = 'banned', suspended_until = null where id = p_user_id;
      v_ended := app_private.end_banned_user_bookings(p_user_id);
    end if;
    if v_phone is not null then
      insert into app_private.identity_flags(phone_hmac, kind, carry, expires_at) values (app_private.phone_hmac('+' || ltrim(v_phone, '+')), 'ban', '{}', null) on conflict (phone_hmac, kind) do nothing;
    end if;
    update auth.users set banned_until = 'infinity' where id = p_user_id;
  elsif p_action = 'suspend' then
    if p.account_status <> 'active' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
    v_until := app_private.clock() + make_interval(days => p_days);
    update public.profiles set suspended_until = v_until where id = p_user_id;
    update auth.users set banned_until = v_until where id = p_user_id;
  elsif p_action = 'unsuspend' then
    v_changed := p.suspended_until is not null; update public.profiles set suspended_until = null where id = p_user_id;
    if p.account_status = 'active' then update auth.users set banned_until = null where id = p_user_id; end if;
  else  -- restore
    v_changed := p.account_status = 'banned' or p.suspended_until is not null;
    if p.account_status not in ('banned', 'active') then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
    update public.profiles set account_status = 'active', suspended_until = null where id = p_user_id;
    update auth.users set banned_until = null where id = p_user_id;
    if v_phone is not null then delete from app_private.identity_flags where phone_hmac = app_private.phone_hmac('+' || ltrim(v_phone, '+')) and kind = 'ban'; end if;
  end if;
  if p_action in ('ban', 'suspend') then                                                   -- sessions go now; the status gate already stops what a token can still do
    delete from auth.refresh_tokens where user_id::text = p_user_id::text;
    delete from auth.sessions where user_id = p_user_id;
    delete from app_private.device_tokens where user_id = p_user_id;
  end if;
  if v_changed then
    insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
      values (v_admin, 'admin', 'user_' || p_action, 'user', p_user_id::text, jsonb_strip_nulls(jsonb_build_object('reason', p_reason_code, 'days', p_days)));
  end if;
  return jsonb_build_object('ok', true, 'user_id', p_user_id, 'action', p_action, 'changed', v_changed, 'suspended_until', case when p_action = 'suspend' then v_until end,
                            'cancelled_jobs', (v_ended ->> 'jobs')::int, 'released_applications', (v_ended ->> 'applications')::int);
end $$;

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('admin_list_reports', 'written', 'S7', true), ('admin_resolve_report', 'written', 'S7', true), ('admin_user_action', 'written', 'S7', true)
  on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
