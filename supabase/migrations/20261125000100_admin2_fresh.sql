-- =====================================================================
-- FMW | Admin backend 2 | part 1: server-side freshness (SA-08). A consequential admin action needs a TOTP verification no older than 5 minutes.
-- GoTrue puts amr = [{"method":"password","timestamp":<epoch s>},{"method":"totp","timestamp":<epoch s>}] in the access token; the totp entry is stamped when the
-- code is verified and is KEPT by a token refresh, so a refreshed token does not look fresh. Verified against a real session (scripts/local/create_admin_user.js).
-- app_private.is_admin_fresh(max_age_seconds) -> boolean (no error). app_private.assert_admin_fresh(min_role, max_age) = assert_admin + REAUTH_REQUIRED (PT403, hint reauth).
-- Reads stay allowed. The check runs right after the role check and before any input is looked at, so an old token learns nothing about the data.
-- =====================================================================
create function app_private.is_admin_fresh(p_max_age_seconds integer default 300) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(p_max_age_seconds, 0) > 0 and app_private.is_admin() and exists (
    select 1 from jsonb_array_elements(case when jsonb_typeof(auth.jwt() -> 'amr') = 'array' then auth.jwt() -> 'amr' else '[]'::jsonb end) a
     where jsonb_typeof(a) = 'object' and a ->> 'method' in ('totp', 'mfa/totp') and jsonb_typeof(a -> 'timestamp') = 'number'
       and (a ->> 'timestamp')::numeric between extract(epoch from app_private.clock()) - p_max_age_seconds and extract(epoch from app_private.clock()) + 60) $$;

create function app_private.assert_admin_fresh(p_min admin_role default 'moderator', p_max_age_seconds integer default 300) returns uuid
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v uuid := app_private.assert_admin(p_min);
begin
  if not app_private.is_admin_fresh(p_max_age_seconds) then raise exception 'REAUTH_REQUIRED' using errcode = 'PT403', hint = 'reauth'; end if;
  return v;
end $$;

-- admin_verify_employer: now requires a fresh second factor
create or replace function public.admin_verify_employer(p_employer_id uuid, p_verified boolean, p_note text default null, p_assisted boolean default false) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); v_level text;
begin
  if p_employer_id is null or p_verified is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  perform app_private.assert_note(p_note);
  select verification_level into v_level from public.employer_profiles where user_id = p_employer_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if p_verified then
    if v_level = 'verified' then return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'verified', true, 'changed', false); end if;
    perform app_private.verify_employer_core(p_employer_id, coalesce(p_assisted, false), v_admin, p_note is not null);
  else
    if v_level <> 'verified' then return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'verified', false, 'changed', false); end if;
    update public.employer_profiles set verification_level = 'phone', verified_at = null where user_id = p_employer_id;
    insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
      values (v_admin, 'admin', 'unverify_employer', 'user', p_employer_id::text, jsonb_build_object('note_present', p_note is not null));
  end if;
  insert into app_private.employer_verification_records(employer_id, decision, note, actor_id)
    values (p_employer_id, case when p_verified then 'verified' else 'unverified' end, nullif(trim(p_note), ''), v_admin);
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'verified', p_verified, 'changed', true);
end $$;

-- admin_reject_employer: now requires a fresh second factor
create or replace function public.admin_reject_employer(p_employer_id uuid, p_reason_code text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); v_level text;
begin
  if p_employer_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  if p_reason_code is null or p_reason_code not in ('not_met','cannot_confirm_business','duplicate_account','unsuitable_business','other') then
    raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  perform app_private.assert_note(p_note);
  select verification_level into v_level from public.employer_profiles where user_id = p_employer_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_level = 'verified' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;     -- take verification back first (admin_verify_employer with false)
  insert into app_private.employer_verification_records(employer_id, decision, reason_code, note, actor_id)
    values (p_employer_id, 'rejected', p_reason_code, nullif(trim(p_note), ''), v_admin);
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'reject_employer', 'user', p_employer_id::text, jsonb_build_object('reason', p_reason_code, 'note_present', p_note is not null));
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'rejected', true);
end $$;

-- admin_reveal_phone: now requires a fresh second factor
create or replace function public.admin_reveal_phone(p_employer_id uuid, p_purpose text) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); v_phone text; v_level text;
begin
  if p_purpose is distinct from 'verify' then raise exception 'INVALID_PURPOSE' using errcode = 'PT422'; end if;
  if p_employer_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  select verification_level into v_level from public.employer_profiles where user_id = p_employer_id;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_level = 'verified' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;      -- no reason to read a verified employer's number for verification
  perform app_private.rate_limit(v_admin, 'admin_reveal_phone', 30, interval '1 hour');
  select '+' || ltrim(u.phone, '+') into v_phone from auth.users u where u.id = p_employer_id;
  if v_phone is null then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'reveal_phone', 'user', p_employer_id::text, jsonb_build_object('purpose', 'verify'));
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'phone', v_phone);
end $$;

-- admin_approve_job: now requires a fresh second factor
create or replace function public.admin_approve_job(p_job_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); j public.jobs%rowtype;
begin
  if p_job_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  select * into j from public.jobs where id = p_job_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if j.moderation_status = 'clear' then return jsonb_build_object('ok', true, 'job_id', p_job_id, 'changed', false); end if;      -- second call: idempotent
  if j.moderation_status <> 'held' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;                          -- removed
  if j.start_at <= app_private.clock() then return jsonb_build_object('ok', false, 'code', 'JOB_STARTED'); end if;
  if j.status <> 'open' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;                                      -- cancelled by the employer while held
  perform app_private.release_held_job(p_job_id, v_admin);
  return jsonb_build_object('ok', true, 'job_id', p_job_id, 'changed', true);
end $$;

-- admin_remove_job: now requires a fresh second factor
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
    update public.applications set status = 'job_cancelled', accepted_period = null, decided_at = app_private.clock() where id = a.id;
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
