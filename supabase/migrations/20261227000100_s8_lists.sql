-- =====================================================================
-- FMW | Slice 8 (D35): the two founder lists that were still missing, and the deletion replay used after a backup restore.
--  admin_list_unpaid            money still owed or only marked paid, oldest first. No phone numbers.
--  admin_list_reveal_warnings   employers who opened many workers' numbers and had few of them attend (warning only).
--  app_private.restore_export() / restore_replay(jsonb)   the deletion list and the keyed phone flags are taken from the NEWEST database and applied after restoring an
--                                older backup, so erased accounts do not come back. Never callable by the app (docs/BACKUP_RESTORE.md).
-- =====================================================================
create function public.admin_list_unpaid(p_limit integer default 100) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_admin uuid := app_private.assert_admin('admin'); v_now timestamptz := app_private.clock(); v_items jsonb;
begin
  if p_limit is null or p_limit not between 1 and 200 then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'employer_ref', app_private.report_ref(x.employer_id),
           'employer_name', (select e.display_label from public.employer_profiles e where e.user_id = x.employer_id),
           'job_title', (select j.title from public.jobs j where j.id = x.job_id),
           'worker_name', app_private.applicant_display_name((select p.display_name from public.profiles p where p.id = x.worker_id)),
           'amount_inr', x.amount_inr, 'status', x.status, 'created_at', x.created_at,
           'days_waiting', greatest(0, floor(extract(epoch from v_now - x.created_at) / 86400))::int) order by x.created_at, x.id), '[]') into v_items
    from (select * from public.compensation_records where status in ('owed', 'employer_marked_paid') order by created_at, id limit p_limit) x;
  return jsonb_build_object('ok', true, 'as_of', v_now, 'items', v_items,
    'total_records', (select count(*) from public.compensation_records where status in ('owed', 'employer_marked_paid')),
    'total_inr', (select coalesce(sum(amount_inr), 0) from public.compensation_records where status in ('owed', 'employer_marked_paid')),
    'employers', (select count(distinct employer_id) from public.compensation_records where status in ('owed', 'employer_marked_paid')));
end $$;

-- one number counts once per employer, over jobs that closed in the last 30 days or are still coming. It is judged when one of them has ended or was cancelled.
-- Known limit: attendance is the employer's own mark.
create function public.admin_list_reveal_warnings() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_admin uuid := app_private.assert_admin('admin'); v_now timestamptz := app_private.clock(); v_items jsonb;
        c_days constant int := 30; c_min constant int := 15;
begin
  with o as (
    select c.viewer_id employer_id, c.subject_id, bool_or(j.status = 'cancelled' or j.end_at <= v_now) judged,
           bool_or(a.status = 'attended') attended, bool_or(j.auto_closed) unmarked
      from app_private.contact_reveals c join public.applications a on a.id = c.application_id join public.jobs j on j.id = a.job_id
     where c.viewer_id = j.employer_id
       and (case when j.status = 'cancelled' then j.cancelled_at else j.end_at end) > v_now - make_interval(days => c_days)     -- the window is when the job closed, so posting far ahead does not age a number out
     group by 1, 2),
  g as (
    select employer_id, count(*) opened, count(*) filter (where judged) judged, count(*) filter (where judged and attended) attended,
           count(*) filter (where judged and not attended and unmarked) unmarked
      from o group by 1)
  select coalesce(jsonb_agg(jsonb_build_object('employer_id', g.employer_id, 'employer_ref', app_private.report_ref(g.employer_id),
           'employer_name', (select e.display_label from public.employer_profiles e where e.user_id = g.employer_id),
           'opened', g.opened, 'judged', g.judged, 'attended', g.attended, 'unmarked', g.unmarked) order by g.judged - g.attended desc, g.employer_id), '[]') into v_items
    from g where g.judged >= c_min and g.attended * 3 < g.judged;
  return jsonb_build_object('ok', true, 'as_of', v_now, 'window_days', c_days, 'min_numbers', c_min, 'items', v_items);
end $$;

-- purge_user as in 20261210000200, except that a restore replay skips the holds: they were already satisfied when the account was first erased,
-- and rewriting reports or money records to get past them would falsify history. Only restore_replay sets app.replay.
create or replace function app_private.purge_user(p_user uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare p public.profiles%rowtype; v_phone text; v_h bytea; v_ns int; v_lc int; v_el int;
begin
  select * into p from public.profiles where id = p_user for update;
  if not found or p.account_status = 'deleted' then return; end if;                                    -- idempotent
  if p.account_status not in ('pending_deletion', 'banned') then raise exception 'PURGE_NOT_DUE'; end if;
  if exists (select 1 from app_private.admin_roles r where r.user_id = p_user and r.revoked_at is null) then raise exception 'PURGE_ADMIN'; end if;
  if current_setting('app.replay', true) is distinct from 'on' and (app_private.owes_compensation(p_user) or app_private.has_open_reports(p_user)) then raise exception 'PURGE_HELD'; end if;       -- D34 #4 and #7
  perform set_config('app.purge', 'on', true);
  -- 1) what must survive, keyed by the phone hash: the history for 24 months, money still owed
  select phone into v_phone from auth.users where id = p_user;
  if v_phone is not null then
    v_h := app_private.phone_hmac('+' || ltrim(v_phone, '+'));
    if exists (select 1 from public.reports rp where rp.status = 'actioned' and (rp.target_user_id = p_user or rp.target_job_id in (select id from public.jobs where employer_id = p_user))) then
      insert into app_private.identity_flags(phone_hmac, kind, carry, expires_at) values (v_h, 'ban', '{}', now() + interval '24 months') on conflict (phone_hmac, kind) do nothing;   -- M-3: confirmed bad: the number cannot start clean for 24 months (an admin restore lifts it)
    end if;
    select count(*) filter (where kind = 'no_show' and not voided), count(*) filter (where kind = 'late_cancel' and not voided) into v_ns, v_lc from app_private.reliability_events where user_id = p_user;
    select count(*) into v_el from app_private.employer_incidents where employer_id = p_user and tier >= 1 and review_status in ('none', 'upheld');
    if v_ns + v_lc + v_el > 0 then
      insert into app_private.identity_flags(phone_hmac, kind, carry, expires_at) values (v_h, 'reliability_carry', jsonb_build_object('no_shows', v_ns, 'late_cancels', v_lc, 'employer_late_cancels', v_el), now() + interval '24 months')
        on conflict (phone_hmac, kind) do update set carry = excluded.carry, expires_at = excluded.expires_at;                     -- an upsert that replaces the count (N-10: never multiplied)
    end if;
  end if;
  -- 2) private data
  delete from public.notifications where user_id = p_user;
  delete from app_private.device_tokens where user_id = p_user;
  delete from public.blocks where blocker_id = p_user or blocked_id = p_user;
  delete from app_private.cancel_reasons where worker_id = p_user;
  delete from app_private.removal_reasons where employer_id = p_user;
  delete from app_private.employer_verification_records where employer_id = p_user;
  delete from app_private.employer_change_requests where employer_id = p_user;
  delete from app_private.employer_approval where user_id = p_user;
  delete from app_private.employer_trust where user_id = p_user;
  delete from app_private.employer_private where user_id = p_user;
  delete from app_private.place_centres where owner_id = p_user;
  delete from app_private.employer_incidents where employer_id = p_user;
  update public.jobs set title = 'Removed job', description = 'Removed', requirements = null, photo_path = null where employer_id = p_user and not exists (select 1 from public.reports rp where rp.target_job_id = jobs.id);       -- the text of a reported job stays as evidence
  delete from app_private.job_private where job_id in (select id from public.jobs where employer_id = p_user);
  delete from public.employer_profiles where user_id = p_user;
  delete from public.seeker_profiles where user_id = p_user;
  delete from app_private.profile_private where user_id = p_user;
  delete from public.reputation where user_id = p_user;
  delete from app_private.reputation_dirty where user_id = p_user;
  delete from app_private.activity_days where user_id = p_user;
  delete from app_private.rate_events where user_id = p_user;
  delete from app_private.rescue_windows where user_id = p_user;
  delete from app_private.reliability_events where user_id = p_user;
  update public.applications set message = null, dispute_reason = null where seeker_id = p_user;
  update public.reports set details = null where reporter_id = p_user;
  perform app_private.remove_user_photos(p_user);
  -- 3) the profile becomes a tombstone (ratings, applications and money records still point at it)
  update public.profiles set display_name = 'Former user', photo_path = null, account_status = 'deleted', suspended_until = null, minor_purge_at = null where id = p_user;
  -- 4) auth: everything, the user last
  delete from auth.refresh_tokens where user_id::text = p_user::text;
  delete from auth.sessions where user_id = p_user;
  delete from auth.identities where user_id = p_user;
  delete from auth.mfa_factors where user_id = p_user;
  delete from auth.one_time_tokens where user_id = p_user;
  delete from auth.audit_log_entries where payload::text like '%' || p_user::text || '%' or (v_phone is not null and payload::text like '%' || ltrim(v_phone, '+') || '%');
  delete from auth.users where id = p_user;
  insert into app_private.deletion_ledger(user_id, requested_at, purged_at) values (p_user, coalesce(p.deletion_requested_at, p.minor_purge_at, app_private.clock()), now())
    on conflict (user_id) do update set purged_at = now();
  insert into app_private.audit_log(actor_kind, action, target_type, target_id, details) values ('system', 'purge_user', 'user', p_user::text, jsonb_build_object('minor', p.minor_purge_at is not null));
end $$;

-- accounts = every account that is not plainly active in the newest database. An account the backup shows as waiting for erasure but that is not in this list
-- cancelled (or was restored) after the backup and must not be erased.
create function app_private.restore_export() returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object('exported_at', now(),
    'ledger', (select coalesce(jsonb_agg(jsonb_build_object('user_id', l.user_id, 'requested_at', l.requested_at, 'purged', l.purged_at < 'infinity') order by l.user_id), '[]') from app_private.deletion_ledger l),
    'accounts', (select coalesce(jsonb_agg(jsonb_build_object('user_id', p.id, 'status', p.account_status, 'requested_at', p.deletion_requested_at, 'minor_purge_at', p.minor_purge_at,
                   'suspended_until', p.suspended_until) order by p.id), '[]') from public.profiles p
                  where p.account_status <> 'active' or p.suspended_until > now()),
    'flags', (select coalesce(jsonb_agg(to_jsonb(f)), '[]') from app_private.identity_flags f)) $$;
revoke execute on function app_private.restore_export() from public, anon, authenticated;

create function app_private.restore_replay(p_list jsonb) returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; v_status public.profiles.account_status%type; v_failed uuid[] := '{}'; v_missing int := 0;
        n_purged int := 0; n_pending int := 0; n_banned int := 0; n_kept int; n_flags int;
begin
  if jsonb_typeof(p_list -> 'ledger') is distinct from 'array' or jsonb_typeof(p_list -> 'flags') is distinct from 'array' or jsonb_typeof(p_list -> 'accounts') is distinct from 'array' then
    raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;

  -- 1) erasure waiting in the backup, but cancelled since: stop it first. A ban stays; only its erasure date goes.
  with gone as (
    update public.profiles p set account_status = case when p.account_status = 'pending_deletion' then 'active' else p.account_status end, deletion_requested_at = null, minor_purge_at = null
     where p.account_status <> 'deleted' and (p.account_status = 'pending_deletion' or p.deletion_requested_at is not null or p.minor_purge_at is not null)
       and not exists (select 1 from jsonb_array_elements(p_list -> 'accounts') x where (x ->> 'user_id')::uuid = p.id)
       and not exists (select 1 from jsonb_array_elements(p_list -> 'ledger') l where (l ->> 'user_id')::uuid = p.id)
    returning p.id),
  d as (delete from app_private.deletion_ledger where user_id in (select id from gone) and purged_at = 'infinity')
  select count(*) into n_kept from gone;

  -- 2) the state of every account that is not plainly active (bans, under 18, suspensions, grace)
  for r in select * from jsonb_to_recordset(p_list -> 'accounts') as x(user_id uuid, status text, requested_at timestamptz, minor_purge_at timestamptz, suspended_until timestamptz) loop
    if r.status = 'deleted' or exists (select 1 from app_private.admin_roles a where a.user_id = r.user_id and a.revoked_at is null) then continue; end if;
    update public.profiles set account_status = r.status::public.account_status, deletion_requested_at = r.requested_at, minor_purge_at = r.minor_purge_at, suspended_until = r.suspended_until
     where id = r.user_id and account_status <> 'deleted';
    if found and r.status = 'banned' then
      update auth.users set banned_until = now() + interval '100 years' where id = r.user_id;
      delete from auth.refresh_tokens where user_id::text = r.user_id::text;
      delete from auth.sessions where user_id = r.user_id;
      delete from app_private.device_tokens where user_id = r.user_id;
      n_banned := n_banned + 1;
    end if;
  end loop;

  -- 3) the deletion list
  perform set_config('app.replay', 'on', true);
  for r in select * from jsonb_to_recordset(p_list -> 'ledger') as x(user_id uuid, requested_at timestamptz, purged boolean) loop
    select account_status into v_status from public.profiles where id = r.user_id;
    if not found then v_missing := v_missing + 1; end if;
    if v_status is null or v_status = 'deleted' or exists (select 1 from app_private.admin_roles a where a.user_id = r.user_id and a.revoked_at is null) then
      insert into app_private.deletion_ledger(user_id, requested_at, purged_at) values (r.user_id, r.requested_at, case when r.purged then now() else 'infinity' end) on conflict (user_id) do nothing;
    elsif r.purged then
      -- locked outside the block: if the erasure fails, the account still cannot be used and the nightly purge tries again
      update public.profiles set account_status = case when account_status = 'banned' then account_status else 'pending_deletion' end, deletion_requested_at = r.requested_at where id = r.user_id;
      begin
        perform app_private.purge_user(r.user_id);
        n_purged := n_purged + 1;
      exception when others then
        v_failed := v_failed || r.user_id;
        insert into app_private.audit_log(actor_kind, action, target_type, target_id, details) values ('system', 'purge_failed', 'user', r.user_id::text, jsonb_build_object('code', sqlstate, 'replay', true));
      end;
    else
      insert into app_private.deletion_ledger(user_id, requested_at, purged_at) values (r.user_id, r.requested_at, 'infinity') on conflict (user_id) do update set requested_at = excluded.requested_at, purged_at = 'infinity';
      n_pending := n_pending + 1;
    end if;
    v_status := null;
  end loop;
  perform set_config('app.replay', '', true);

  -- 4) phone flags last, so the newer counts win over what the erasures above wrote from the older history
  insert into app_private.identity_flags select * from jsonb_populate_recordset(null::app_private.identity_flags, p_list -> 'flags')
    on conflict (phone_hmac, kind) do update set carry = excluded.carry, expires_at = excluded.expires_at;
  get diagnostics n_flags = row_count;

  return jsonb_build_object('purged', n_purged, 'pending', n_pending, 'kept', n_kept, 'banned', n_banned, 'flags', n_flags, 'not_found', v_missing,
    'failed', cardinality(v_failed), 'failed_ids', to_jsonb(v_failed), 'exported_at', p_list -> 'exported_at');
end $$;
revoke execute on function app_private.restore_replay(jsonb) from public, anon, authenticated;

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('admin_list_unpaid', 'written', 'S8', true), ('admin_list_reveal_warnings', 'written', 'S8', true)
on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
