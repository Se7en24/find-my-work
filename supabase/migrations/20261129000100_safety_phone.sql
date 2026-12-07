-- =====================================================================
-- FMW | audited phone reveal for a safety follow-up (founder decision 2026-12-08).
-- admin_reveal_safety_phone(p_cancel_reason_id): the WORKER's number behind one cancel reason, and nothing else.
--  * admin role only (no moderator), aal2, fresh second factor.
--  * only for a reason 'emergency' or 'unsafe' (else PT409 INVALID_STATE); a reviewed row may still be revealed while it exists.
--  * PT404 NOT_FOUND for an unknown row, a purged row, a row past its 180 days (even before the nightly job deleted it), a deleted account or an account with no number.
--  * 30 successful reveals per admin per day (PT429 RATE_LIMITED, hint admin_reveal_safety_phone), counted apart from the employer-verification reveals.
--  * one audit row per successful reveal: who, which cancel-reason row, purpose safety_follow_up. Never the number, never the reason, never the worker id.
-- get_contact and admin_reveal_phone are unchanged.
-- =====================================================================
create function public.admin_reveal_safety_phone(p_cancel_reason_id bigint) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh('admin'); c app_private.cancel_reasons%rowtype; v_phone text;
begin
  if p_cancel_reason_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  select * into c from app_private.cancel_reasons where id = p_cancel_reason_id;
  if not found
     or not exists (select 1 from public.jobs j where j.id = c.job_id and j.end_at >= app_private.clock() - make_interval(days => 180))
     or not exists (select 1 from public.profiles p where p.id = c.worker_id and p.account_status <> 'deleted') then
    raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if c.reason_code not in ('unsafe', 'emergency') then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  perform app_private.rate_limit(v_admin, 'admin_reveal_safety_phone', 30, interval '1 day');
  select '+' || ltrim(u.phone, '+') into v_phone from auth.users u where u.id = c.worker_id and coalesce(u.phone, '') <> '';
  if v_phone is null then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'reveal_safety_phone', 'cancel_reason', c.id::text, jsonb_build_object('purpose', 'safety_follow_up'));
  return jsonb_build_object('ok', true, 'id', c.id, 'phone', v_phone);
end $$;

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('admin_reveal_safety_phone', 'written', 'SA', true) on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
