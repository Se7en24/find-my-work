-- FMW | D34 bugfix: admin_remove_job failed with PT409 INVALID_APPLICATION_TRANSITION when a pending application existed (pending -> job_cancelled). Pending ends as rejected / job_closed (as cancel_job does); backup and accepted as job_cancelled. Other cancel paths (ban, suspend, block, deletion, under-18) were audited: they already branch correctly.
create or replace function public.admin_remove_job(p_job_id uuid, p_reason_code text) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); j public.jobs%rowtype; a record; v_n int := 0;
begin
  if p_job_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  if p_reason_code is null or p_reason_code not in ('scam_fee','off_platform_contact','adult','duplicate','wrong_category','other') then
    raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  select * into j from public.jobs where id = p_job_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if j.moderation_status = 'removed' then return jsonb_build_object('ok', true, 'job_id', p_job_id, 'changed', false); end if;
  if j.status not in ('open','filled') then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  perform 1 from public.applications where job_id = p_job_id order by id for update;
  for a in select id, seeker_id, status from public.applications where job_id = p_job_id and status in ('pending','accepted','backup') order by id loop
    update public.applications set status = (case when a.status = 'pending' then 'rejected' else 'job_cancelled' end)::application_status, accepted_period = null, decided_at = app_private.clock(),
           decision_reason = case when a.status = 'pending' then 'job_closed' else decision_reason end where id = a.id;       -- pending -> job_cancelled is not an allowed transition: a pending application ends as rejected, like cancel_job
    v_n := v_n + 1;
    perform app_private.enqueue_notification(a.seeker_id, 'job_cancelled', jsonb_build_object('job_id', p_job_id, 'tier', 0, 'compensation_inr', 0, 'under_review', false), 'jc:' || a.id);
  end loop;
  update public.jobs set moderation_status = 'removed', moderation_reason = p_reason_code, confirmed_count = 0, backup_filled = 0 where id = p_job_id;
  perform app_private.enqueue_notification(j.employer_id, 'job_removed', jsonb_build_object('job_id', p_job_id), 'removed:' || p_job_id);
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'remove_job', 'job', p_job_id::text, jsonb_build_object('reason', p_reason_code, 'employer', j.employer_id));
  return jsonb_build_object('ok', true, 'job_id', p_job_id, 'changed', true, 'released_applications', v_n);
end $$;

select app_private.grant_rpc_catalogue();
