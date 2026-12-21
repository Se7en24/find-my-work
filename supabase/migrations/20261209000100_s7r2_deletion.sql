-- =====================================================================
-- FMW | Slice 7 round 2 part 1: delete my account (D33 #5). Expand-only.
--   get_deletion_preview()          what deleting would do right now: the bookings it ends, what each costs (a worker's cancel is early or late, an employer's jobs follow the normal D15 tiers
--                                   with the compensation shown), and whether deleting is refused (an employer who still owes compensation).
--   request_account_deletion()      needs a FRESH PHONE CODE: the JWT's amr must hold an `otp` entry newer than 5 minutes (a password or refreshed session fails: 403 REAUTH_REQUIRED hint otp).
--                                   Refused only while the person is an employer who owes compensation (409 COMPENSATION_OWED). Otherwise, in one transaction: the bookings end (worker: the normal early or late
--                                   cancel and event; employer: jobs cancelled with the normal tier, incident, compensation and rescue; started jobs are left to the auto-complete), sessions and devices go,
--                                   status pending_deletion. Idempotent. No e-mail, no SMS.
--   cancel_account_deletion()       only from pending_deletion: active again; nothing that was cancelled comes back.
--   get_deletion_status()           {status, requested_at, purge_at} in any state (the grace screen).
--   During the grace only get_me, get_public_config, get_deletion_status and cancel_account_deletion answer; everything else is ACCOUNT_INACTIVE (assert_active), and a sign-in
--   with the same phone reaches the same account. Purge: part 2.
-- =====================================================================
alter table public.profiles add column minor_purge_at timestamptz;      -- under-18 confirmed: the rest is erased at this time unless an admin restores the person

create function app_private.assert_fresh_otp(p_max_age_seconds integer default 300) returns void
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if not exists (
    select 1 from jsonb_array_elements(case when jsonb_typeof(auth.jwt() -> 'amr') = 'array' then auth.jwt() -> 'amr' else '[]'::jsonb end) a
     where jsonb_typeof(a) = 'object' and a ->> 'method' in ('otp', 'sms') and jsonb_typeof(a -> 'timestamp') = 'number'
       and (a ->> 'timestamp')::numeric between extract(epoch from app_private.clock()) - p_max_age_seconds and extract(epoch from app_private.clock()) + 60) then
    raise exception 'REAUTH_REQUIRED' using errcode = 'PT403', hint = 'otp'; end if;
end $$;
revoke execute on function app_private.assert_fresh_otp(integer) from public, anon, authenticated;

create function app_private.owes_compensation(p_user uuid) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.compensation_records c where c.employer_id = p_user and c.status in ('owed', 'employer_marked_paid', 'flagged_review')) $$;
revoke execute on function app_private.owes_compensation(uuid) from public, anon, authenticated;

-- the work of ending an account's bookings (worker side and employer side)
create function app_private.end_account_bookings(p_user uuid) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare j public.jobs%rowtype; a public.applications%rowtype; r record; v_now timestamptz := app_private.clock(); v_jobs int := 0; v_apps int := 0; v_hours numeric; v_tier int; v_amt int;
        v_rel jsonb := app_private.cfg('reliability'); v_kind text; v_free boolean; v_freed boolean;
begin
  -- employer: every job that has not started
  for r in select id from public.jobs where employer_id = p_user and (status = 'draft' or (status in ('open', 'filled') and start_at > v_now)) order by id loop
    select * into j from public.jobs where id = r.id for update;
    v_tier := 0; v_amt := 0;
    if j.status <> 'draft' and j.confirmed_count > 0 then
      v_hours := extract(epoch from (j.start_at - v_now)) / 3600.0; v_tier := app_private.cancel_tier(v_hours);
      if v_tier > 0 then
        insert into app_private.employer_incidents(employer_id, job_id, kind, hours_before, tier, emergency_claimed, review_status, created_at)
          values (p_user, j.id, 'job_cancel', round(v_hours, 2), v_tier, false, 'none', v_now);
        if v_tier >= 2 then
          v_amt := app_private.comp_amount(j, v_tier);
          insert into public.compensation_records(job_id, application_id, employer_id, worker_id, tier, amount_inr, status, created_at)
            select j.id, ap.id, p_user, ap.seeker_id, v_tier, v_amt, 'owed', v_now from public.applications ap where ap.job_id = j.id and ap.status = 'accepted';
        end if;
      end if;
    end if;
    for a in select * from public.applications ap where ap.job_id = j.id and ap.status in ('pending', 'backup', 'accepted') order by ap.id for update loop
      update public.applications set status = (case when a.status = 'pending' then 'rejected' else 'job_cancelled' end)::application_status, accepted_period = null, decided_at = v_now,
             decision_reason = case when a.status = 'pending' then 'job_closed' else decision_reason end where id = a.id;
      perform app_private.enqueue_notification(a.seeker_id, 'job_cancelled', jsonb_build_object('job_id', j.id, 'tier', case when a.status = 'accepted' then v_tier else 0 end,
        'compensation_inr', case when a.status = 'accepted' then v_amt else 0 end, 'under_review', false), 'jc:' || a.id);            -- the words of any cancel: never "account deleted"
      if a.status = 'accepted' and v_tier >= 1 then perform app_private.start_rescue(a.seeker_id, j.id, j.start_at); end if;
      v_apps := v_apps + 1;
    end loop;
    update public.jobs set status = 'cancelled', cancelled_at = v_now, cancel_reason_code = 'account_closed', cancel_tier = v_tier, confirmed_count = 0, backup_filled = 0 where id = j.id;
    v_jobs := v_jobs + 1;
  end loop;
  if v_jobs > 0 then perform app_private.mark_dirty(p_user, 'employer'); end if;
  -- worker: the normal cancel of each booking that has not started
  for r in select distinct ap.job_id id from public.applications ap join public.jobs jj on jj.id = ap.job_id
            where ap.seeker_id = p_user and ap.status in ('pending', 'backup', 'accepted') and jj.start_at > v_now order by 1 loop
    select * into j from public.jobs where id = r.id for update; v_freed := false;
    for a in select * from public.applications ap where ap.job_id = j.id and ap.seeker_id = p_user and ap.status in ('pending', 'backup', 'accepted') order by ap.id for update loop
      if a.status = 'accepted' then
        v_kind := case when j.start_at - v_now < make_interval(hours => (v_rel ->> 'late_cancel_hours')::int) then 'late' else 'early' end;
        v_free := greatest(coalesce(a.promoted_at, '-infinity'), coalesce(a.decided_at, '-infinity')) > v_now - make_interval(hours => (v_rel ->> 'free_withdraw_hours')::int);
        update public.applications set status = 'withdrawn', accepted_period = null, cancel_kind = case when v_free then null else v_kind end where id = a.id;
        update public.jobs set confirmed_count = confirmed_count - 1 where id = j.id; v_freed := true;
        if not v_free then perform app_private.record_reliability_event(p_user, a.id, j.id, (v_kind || '_cancel')::reliability_event_kind); end if;
        perform app_private.enqueue_notification(j.employer_id, 'application_withdrawn', jsonb_build_object('job_id', j.id, 'application_id', a.id), 'wd:' || a.id);
      elsif a.status = 'backup' then
        update public.applications set status = 'withdrawn' where id = a.id; update public.jobs set backup_filled = backup_filled - 1 where id = j.id;
      else
        update public.applications set status = 'withdrawn' where id = a.id;
      end if;
      v_apps := v_apps + 1;
    end loop;
    if v_freed then perform app_private.promote_next_backup(j.id);
      update public.jobs set status = 'open', filled_at = null where id = j.id and status = 'filled' and confirmed_count < needed_count; end if;
  end loop;
  return jsonb_build_object('jobs', v_jobs, 'applications', v_apps);
end $$;
revoke execute on function app_private.end_account_bookings(uuid) from public, anon, authenticated;

create function public.get_deletion_preview() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_now timestamptz := app_private.clock(); v_rel jsonb := app_private.cfg('reliability'); v_w jsonb; v_e jsonb; j public.jobs%rowtype; v_tier int; v_items jsonb := '[]';
begin
  perform app_private.assert_active(v_uid);
  select coalesce(jsonb_agg(jsonb_build_object('application_id', a.id, 'job_title', jb.title, 'start_at', jb.start_at,
           'cancel_effect', case when greatest(coalesce(a.promoted_at, '-infinity'), coalesce(a.decided_at, '-infinity')) > v_now - make_interval(hours => (v_rel ->> 'free_withdraw_hours')::int) then 'none'
                                 when jb.start_at - v_now < make_interval(hours => (v_rel ->> 'late_cancel_hours')::int) then 'late' else 'early' end) order by jb.start_at, a.id), '[]') into v_w
    from public.applications a join public.jobs jb on jb.id = a.job_id where a.seeker_id = v_uid and a.status = 'accepted' and jb.start_at > v_now;
  for j in select * from public.jobs where employer_id = v_uid and status in ('open', 'filled') and start_at > v_now and confirmed_count > 0 order by start_at, id loop
    v_tier := app_private.cancel_tier(extract(epoch from (j.start_at - v_now)) / 3600.0);
    v_items := v_items || jsonb_build_object('job_id', j.id, 'job_title', j.title, 'start_at', j.start_at, 'confirmed_workers', j.confirmed_count, 'tier', v_tier,
                                              'compensation_inr', case when v_tier >= 2 then app_private.comp_amount(j, v_tier) * j.confirmed_count else 0 end);
  end loop;
  v_e := v_items;
  return jsonb_build_object('ok', true, 'as_of', v_now, 'blocked_by_compensation', app_private.owes_compensation(v_uid), 'worker_bookings', v_w, 'employer_jobs', v_e,
                            'grace_days', 7, 'worker_owed', (select coalesce(sum(amount_inr), 0) from public.compensation_records where worker_id = v_uid and status in ('owed', 'employer_marked_paid')));
end $$;

create function public.request_account_deletion() returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); p public.profiles%rowtype; v_ended jsonb; v_now timestamptz := app_private.clock();
begin
  if v_uid is null then raise exception 'UNAUTHENTICATED' using errcode = 'PT401'; end if;
  select * into p from public.profiles where id = v_uid for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if p.account_status = 'pending_deletion' then
    return jsonb_build_object('ok', true, 'status', 'pending_deletion', 'requested_at', p.deletion_requested_at, 'purge_at', p.deletion_requested_at + interval '7 days', 'changed', false); end if;
  perform app_private.assert_active(v_uid);
  perform app_private.assert_fresh_otp(300);
  if exists (select 1 from app_private.admin_roles r where r.user_id = v_uid and r.revoked_at is null) then raise exception 'INVALID_STATE' using errcode = 'PT409', hint = 'admin'; end if;
  perform app_private.rate_limit(v_uid, 'delete_account', 5, interval '1 day');
  if app_private.owes_compensation(v_uid) then raise exception 'COMPENSATION_OWED' using errcode = 'PT409'; end if;
  v_ended := app_private.end_account_bookings(v_uid);
  update public.profiles set account_status = 'pending_deletion', deletion_requested_at = v_now, suspended_until = null where id = v_uid;
  delete from app_private.device_tokens where user_id = v_uid;
  delete from auth.refresh_tokens where user_id::text = v_uid::text;
  delete from auth.sessions where user_id = v_uid;                                  -- the access token in hand dies at once through the status gate; the Auth ban flag is NOT used (they must sign in to cancel)
  insert into app_private.deletion_ledger(user_id, requested_at, purged_at) values (v_uid, v_now, 'infinity') on conflict (user_id) do update set requested_at = excluded.requested_at, purged_at = 'infinity';
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details) values (v_uid, 'user', 'request_account_deletion', 'user', v_uid::text,
    jsonb_build_object('jobs', (v_ended ->> 'jobs')::int, 'applications', (v_ended ->> 'applications')::int));
  return jsonb_build_object('ok', true, 'status', 'pending_deletion', 'requested_at', v_now, 'purge_at', v_now + interval '7 days', 'changed', true,
                            'cancelled_jobs', (v_ended ->> 'jobs')::int, 'ended_applications', (v_ended ->> 'applications')::int);
end $$;

create function public.cancel_account_deletion() returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); p public.profiles%rowtype;
begin
  if v_uid is null then raise exception 'UNAUTHENTICATED' using errcode = 'PT401'; end if;
  select * into p from public.profiles where id = v_uid for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if p.account_status <> 'pending_deletion' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  update public.profiles set account_status = 'active', deletion_requested_at = null where id = v_uid;
  delete from app_private.deletion_ledger where user_id = v_uid and purged_at = 'infinity';
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id) values (v_uid, 'user', 'cancel_account_deletion', 'user', v_uid::text);
  return jsonb_build_object('ok', true, 'status', 'active', 'changed', true);
end $$;

create function public.get_deletion_status() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); p public.profiles%rowtype;
begin
  if v_uid is null then raise exception 'UNAUTHENTICATED' using errcode = 'PT401'; end if;
  select * into p from public.profiles where id = v_uid;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  return jsonb_build_object('ok', true, 'status', p.account_status, 'requested_at', p.deletion_requested_at,
                            'purge_at', case when p.account_status = 'pending_deletion' then p.deletion_requested_at + interval '7 days' end);
end $$;

-- ---------- the safety help line (D33 #7): the numbers come from config; the founder verifies them before the pilot ----------
insert into app_private.app_config(key, value) values ('safety_help', '{"verified": false, "lines": [
  {"code": "emergency", "number": "112"}, {"code": "women", "number": "181"}, {"code": "child", "number": "1098"}, {"code": "cyber", "number": "1930"}]}') on conflict (key) do nothing;
create or replace function public.get_public_config() returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object('versions', app_private.cfg('versions'), 'features', app_private.cfg('features'),
    'limits', jsonb_build_object('lifecycle', app_private.cfg('lifecycle'), 'cancel_tiers', app_private.cfg('cancel_tiers'), 'jobs', app_private.cfg('jobs'),
                                 'compensation', app_private.cfg('compensation'), 'reminders', app_private.cfg('reminders'), 'pay', app_private.cfg('pay'), 'feed', app_private.cfg('feed'),
                                 'apply', app_private.cfg('apply'), 'employer_band', app_private.cfg('employer_band')),
    'location', jsonb_build_object('approx_radius_m', app_private.cfg('location') -> 'approx_radius_m', 'band_km', app_private.cfg('location') -> 'band_km',
                                   'pilot_bbox', app_private.cfg('location') -> 'pilot_bbox'),
    'languages', app_private.cfg('languages'),
    'approval', jsonb_build_object('required', app_private.cfg('approval') -> 'required', 'team_phone', app_private.cfg('approval') -> 'team_phone',
                                   'open', app_private.cfg('approval') -> 'open', 'close', app_private.cfg('approval') -> 'close', 'days', app_private.cfg('approval') -> 'days'),
    'safety_help', app_private.cfg('safety_help')) $$;

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('request_account_deletion', 'written', 'S7', true), ('cancel_account_deletion', 'written', 'S7', true),
  ('get_deletion_preview', 'written', 'S7', true), ('get_deletion_status', 'written', 'S7', true) on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
