-- =====================================================================
-- FMW | Slice 2 backend | part 5: keep the three-argument set_employer_verified (suites 060 and the seed call it by that signature);
-- the audit-with-note variant becomes verify_employer_core, which admin_verify_employer calls.
-- =====================================================================
drop function app_private.set_employer_verified(uuid, boolean, uuid, boolean);
create function app_private.verify_employer_core(p_employer uuid, p_assisted boolean, p_actor uuid, p_note_present boolean) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  update public.employer_profiles set verification_level = 'verified', verified_at = app_private.clock() where user_id = p_employer;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  insert into app_private.employer_trust(user_id, assisted_onboarding, first_job_cleared_at) values (p_employer, p_assisted, app_private.clock())
    on conflict (user_id) do update set assisted_onboarding = excluded.assisted_onboarding,
      first_job_cleared_at = coalesce(app_private.employer_trust.first_job_cleared_at, excluded.first_job_cleared_at);
  perform app_private.refresh_employer_exposure(p_employer);
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (p_actor, case when p_actor is null then 'system' else 'admin' end, 'verify_employer', 'user', p_employer::text,
            jsonb_build_object('assisted', p_assisted, 'note_present', p_note_present));
end $$;
create function app_private.set_employer_verified(p_employer uuid, p_assisted boolean default false, p_actor uuid default null) returns void
language sql security definer set search_path = public, pg_temp as $$ select app_private.verify_employer_core(p_employer, p_assisted, p_actor, false) $$;

create or replace function public.admin_verify_employer(p_employer_id uuid, p_verified boolean, p_note text default null, p_assisted boolean default false) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_level text;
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
select app_private.grant_rpc_catalogue();
