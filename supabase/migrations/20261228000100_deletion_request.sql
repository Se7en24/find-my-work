-- =====================================================================
-- FMW | Account deletion asked for outside the app (security review L-6, Play requirement). The website tells people to write in; the founder confirms it
-- is really the owner of the number (calls or messages that number) and then starts the deletion here.
--  admin_request_deletion(p_phone, p_confirmed)   admin role, fresh second factor, 20 a day, audited without the number. Finds the account by its phone number only.
--     active or suspended -> the same as the app's own request (bookings ended the normal way, 7 day grace, the person can still log in and keep the account)
--     banned              -> stays banned; the erasure date is set (the nightly purge takes it after 7 days)
--     already waiting     -> changed false.  Owes compensation -> 409 COMPENSATION_OWED (settle first, as in the app).  Unknown number -> 404 NOT_FOUND.
--  Returns a masked reference and the date only: never the name or the number.
-- =====================================================================
create function public.admin_request_deletion(p_phone text, p_confirmed boolean) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh('admin'); v_digits text := regexp_replace(coalesce(p_phone, ''), '[\s()+-]', '', 'g'); v_uid uuid;
        p public.profiles%rowtype; v_now timestamptz := app_private.clock(); v_ended jsonb := '{}'::jsonb;
begin
  if p_confirmed is not true then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422', hint = 'confirmed'; end if;
  if v_digits ~ '^[6-9][0-9]{9}$' then v_digits := '91' || v_digits; end if;                              -- a 10 digit Indian mobile number
  if v_digits !~ '^91[6-9][0-9]{9}$' then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422', hint = 'phone'; end if;
  perform app_private.rate_limit(v_admin, 'admin_request_deletion', 20, interval '1 day');
  select u.id into v_uid from auth.users u where ltrim(u.phone, '+') = v_digits;
  if v_uid is null then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_uid = v_admin or exists (select 1 from app_private.admin_roles r where r.user_id = v_uid and r.revoked_at is null) then raise exception 'INVALID_STATE' using errcode = 'PT409', hint = 'admin'; end if;
  select * into p from public.profiles where id = v_uid for update;
  if not found or p.account_status = 'deleted' then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if p.account_status = 'pending_deletion' or (p.account_status = 'banned' and p.deletion_requested_at is not null) then
    return jsonb_build_object('ok', true, 'changed', false, 'ref', app_private.report_ref(v_uid), 'status', p.account_status,
                              'purge_at', coalesce(p.minor_purge_at, p.deletion_requested_at + interval '7 days'));
  end if;
  if app_private.owes_compensation(v_uid) then raise exception 'COMPENSATION_OWED' using errcode = 'PT409'; end if;
  if p.account_status = 'banned' then
    update public.profiles set deletion_requested_at = v_now where id = v_uid;
  else
    v_ended := app_private.end_account_bookings(v_uid);
    update public.profiles set account_status = 'pending_deletion', deletion_requested_at = v_now, suspended_until = null where id = v_uid;
    delete from app_private.device_tokens where user_id = v_uid;
    delete from auth.refresh_tokens where user_id::text = v_uid::text;
    delete from auth.sessions where user_id = v_uid;
  end if;
  insert into app_private.deletion_ledger(user_id, requested_at, purged_at) values (v_uid, v_now, 'infinity') on conflict (user_id) do update set requested_at = excluded.requested_at, purged_at = 'infinity';
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details) values (v_admin, 'admin', 'request_deletion_for_user', 'user', v_uid::text,
    jsonb_build_object('was', p.account_status, 'jobs', (v_ended ->> 'jobs')::int, 'applications', (v_ended ->> 'applications')::int));
  return jsonb_build_object('ok', true, 'changed', true, 'ref', app_private.report_ref(v_uid), 'status', case when p.account_status = 'banned' then 'banned' else 'pending_deletion' end,
                            'purge_at', coalesce(p.minor_purge_at, v_now + interval '7 days'), 'cancelled_jobs', coalesce((v_ended ->> 'jobs')::int, 0), 'ended_applications', coalesce((v_ended ->> 'applications')::int, 0));
end $$;
insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('admin_request_deletion', 'written', 'S8', true) on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
