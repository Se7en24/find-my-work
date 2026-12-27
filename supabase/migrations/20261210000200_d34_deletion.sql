-- =====================================================================
-- FMW | D34 part 2: H-3, M-1, M-3, M-4. Expand-only.
--  H-3  the purge never runs while the person owes compensation (run_account_purge skips them; purge_user raises PURGE_HELD); the unused comp_owed flag is no longer written (the debt is never
--       purged away, so there is nothing to carry); a worker keeps get_contact (and contact_allowed) while the employer is pending_deletion and money is owed.
--  M-1  an employer in the deletion grace keeps the workers' contact through the normal window for a job that has started and is not marked (contact_party_ok).
--  M-3  no purge while a report is open on the person or on one of their jobs; for an actioned one the purge writes a 24 month ban flag on the keyed phone and keeps the text of reported jobs.
--       admin_flag_minor closes the open under-18 reports on the person (actioned, note confirmed) so they cannot hold the erasure.
--  M-4  admin_list_deletions now returns user_id, held_reason ('compensation' | 'reports' | null) and held_count. admin_flag_minor(p_user_id uuid, p_note text default null) is unchanged in signature.
-- =====================================================================
create function app_private.has_open_reports(p_user uuid) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.reports r where r.status in ('open', 'reviewing') and (r.target_user_id = p_user or r.target_job_id in (select j.id from public.jobs j where j.employer_id = p_user))) $$;
revoke execute on function app_private.has_open_reports(uuid) from public, anon, authenticated;


create or replace function app_private.purge_user(p_user uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare p public.profiles%rowtype; v_phone text; v_h bytea; v_ns int; v_lc int; v_el int;
begin
  select * into p from public.profiles where id = p_user for update;
  if not found or p.account_status = 'deleted' then return; end if;                                    -- idempotent
  if p.account_status not in ('pending_deletion', 'banned') then raise exception 'PURGE_NOT_DUE'; end if;
  if exists (select 1 from app_private.admin_roles r where r.user_id = p_user and r.revoked_at is null) then raise exception 'PURGE_ADMIN'; end if;
  if app_private.owes_compensation(p_user) or app_private.has_open_reports(p_user) then raise exception 'PURGE_HELD'; end if;       -- D34 #4 and #7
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

create or replace function app_private.run_account_purge() returns integer
language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0; v_now timestamptz := app_private.clock();
begin
  for r in select id from public.profiles
            where not app_private.owes_compensation(id) and not app_private.has_open_reports(id)                              -- D34 #4, #7: such an account stays as it is until the debt or the report is settled
              and ((account_status = 'pending_deletion' and deletion_requested_at <= v_now - interval '7 days')
                or (account_status = 'banned' and ((minor_purge_at is not null and minor_purge_at <= v_now) or (deletion_requested_at is not null and deletion_requested_at <= v_now - interval '7 days'))))
            order by id limit 20 loop
    begin
      perform app_private.purge_user(r.id); n := n + 1;
    exception when others then
      insert into app_private.audit_log(actor_kind, action, target_type, target_id, details) values ('system', 'purge_failed', 'user', r.id::text, jsonb_build_object('code', sqlstate));
    end;
  end loop;
  return n;
end $$;

create or replace function public.admin_list_deletions(p_limit integer default 50) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_items jsonb;
begin
  if p_limit is null or p_limit not between 1 and 100 then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('user_id', x.id, 'ref', app_private.report_ref(x.id), 'kind', case when x.minor_purge_at is not null then 'minor' else 'user' end, 'status', x.account_status,
           'requested_at', x.deletion_requested_at, 'purge_at', coalesce(x.minor_purge_at, x.deletion_requested_at + interval '7 days'),
           'held_reason', case when app_private.owes_compensation(x.id) then 'compensation' when app_private.has_open_reports(x.id) then 'reports' end,
           'failed', exists (select 1 from app_private.audit_log l where l.action = 'purge_failed' and l.target_id = x.id::text)) order by coalesce(x.minor_purge_at, x.deletion_requested_at + interval '7 days'), x.id), '[]') into v_items
    from (select * from public.profiles where account_status in ('pending_deletion') or (account_status = 'banned' and (minor_purge_at is not null or deletion_requested_at is not null)) order by id limit p_limit) x;
  return jsonb_build_object('ok', true, 'items', v_items, 'failed_count', (select count(distinct target_id) from app_private.audit_log where action = 'purge_failed'),
    'held_count', (select count(*) from public.profiles x where (x.account_status = 'pending_deletion' or (x.account_status = 'banned' and (x.minor_purge_at is not null or x.deletion_requested_at is not null)))
                    and (app_private.owes_compensation(x.id) or app_private.has_open_reports(x.id))));
end $$;

create or replace function public.admin_flag_minor(p_user_id uuid, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh('admin'); p public.profiles%rowtype; v_phone text; v_ended jsonb := '{}'::jsonb; v_at timestamptz := app_private.clock() + interval '7 days'; v_changed boolean := true;
begin
  if p_user_id is null or (p_note is not null and char_length(p_note) > 300) then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  perform app_private.rate_limit(v_admin, 'admin_flag_minor', 30, interval '1 hour');
  if p_user_id = v_admin or exists (select 1 from app_private.admin_roles r where r.user_id = p_user_id and r.revoked_at is null) then raise exception 'INVALID_STATE' using errcode = 'PT409', hint = 'admin'; end if;
  select * into p from public.profiles where id = p_user_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if p.account_status = 'deleted' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  select phone into v_phone from auth.users where id = p_user_id;
  if p.minor_purge_at is not null then v_changed := false; v_at := p.minor_purge_at;
  else
    if p.account_status <> 'banned' then v_ended := app_private.end_banned_user_bookings(p_user_id); end if;
    update public.profiles set account_status = 'banned', suspended_until = null, minor_purge_at = v_at where id = p_user_id;
    perform app_private.remove_user_photos(p_user_id);
    update auth.users set banned_until = now() + interval '100 years' where id = p_user_id;
    delete from auth.refresh_tokens where user_id::text = p_user_id::text;
    delete from auth.sessions where user_id = p_user_id;
    delete from app_private.device_tokens where user_id = p_user_id;
  end if;
  if v_phone is not null then
    insert into app_private.identity_flags(phone_hmac, kind, carry, expires_at) values (app_private.phone_hmac('+' || ltrim(v_phone, '+')), 'ban', '{}', null) on conflict (phone_hmac, kind) do nothing;
    insert into app_private.identity_flags(phone_hmac, kind, carry, expires_at) values (app_private.phone_hmac('+' || ltrim(v_phone, '+')), 'minor_attempt', '{}', null) on conflict (phone_hmac, kind) do nothing;
  end if;
  update public.reports set status = 'actioned', resolved_at = now(), reviewed_by = v_admin, resolution_note = 'confirmed' where target_user_id = p_user_id and reason = 'underage' and status in ('open', 'reviewing');   -- the open under-18 reports are closed with the action (they would hold the purge)
  if v_changed then
    insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
      values (v_admin, 'admin', 'flag_minor', 'user', p_user_id::text, jsonb_build_object('reason', 'under_18', 'note_given', p_note is not null));
  end if;
  return jsonb_build_object('ok', true, 'user_id', p_user_id, 'changed', v_changed, 'purge_at', v_at, 'cancelled_jobs', (v_ended ->> 'jobs')::int, 'released_applications', (v_ended ->> 'applications')::int);
end $$;

create or replace function public.get_contact(p_application_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); a public.applications%rowtype; j public.jobs%rowtype; v_other uuid; v_phone text; v_c jsonb := app_private.cfg('contact');
        v_comp jsonb := app_private.cfg('compensation'); v_exp timestamptz; v_n int; v_now timestamptz := app_private.clock(); v_cr public.compensation_records%rowtype; v_via text := 'window';
begin
  perform app_private.assert_onboarded(v_uid);
  select * into a from public.applications where id = p_application_id;
  select * into j from public.jobs where id = a.job_id;
  if a.id is null or v_uid not in (a.seeker_id, j.employer_id) then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if a.status in ('accepted','attended') and j.status <> 'cancelled' and j.moderation_status = 'clear' and not app_private.is_blocked_either(a.seeker_id, j.employer_id) then
    v_exp := j.end_at + make_interval(hours => (v_c ->> 'window_hours_after_end')::int);
    if v_now > v_exp then raise exception 'CONTACT_EXPIRED' using errcode = 'PT403'; end if;
  else
    select * into v_cr from public.compensation_records where application_id = a.id and status in ('owed','employer_marked_paid');      -- exception (b)
    v_exp := v_cr.created_at + make_interval(days => (v_comp ->> 'contact_days')::int);
    if v_cr.id is null or v_now > v_exp or j.moderation_status <> 'clear' then raise exception 'NOT_ACCEPTED' using errcode = 'PT403'; end if;
    v_via := 'compensation';
  end if;
  v_other := case when v_uid = a.seeker_id then j.employer_id else a.seeker_id end;
  if exists (select 1 from public.profiles pp where pp.id = v_other and pp.account_status = 'active' and pp.suspended_until > app_private.clock()) then raise exception 'PARTY_UNAVAILABLE' using errcode = 'PT403'; end if;     -- S7-05e: a suspension is told, not hidden
  if not app_private.contact_party_ok(v_other, v_via = 'compensation' or j.start_at <= v_now) then raise exception 'NOT_ACCEPTED' using errcode = 'PT403'; end if;      -- D34 #4, #5: a person in the deletion grace is still reachable for money owed and for finished, unmarked work                     -- M-05, C-02
  if v_uid = j.employer_id then
    if coalesce((v_c ->> 'new_employer_gate')::boolean, true) and app_private.employer_tier(v_uid) = 'new' and a.confirmed_at is null then
      raise exception 'WORKER_NOT_CONFIRMED' using errcode = 'PT403'; end if;      -- exception (c)
    perform pg_advisory_xact_lock(hashtextextended('reveal:' || v_uid::text, 0));    -- N-04
    if not exists (select 1 from app_private.contact_reveals where viewer_id = v_uid and subject_id = v_other and created_at > now() - interval '1 day') then
      select count(distinct subject_id) into v_n from app_private.contact_reveals where viewer_id = v_uid and created_at > now() - interval '1 day';
      if v_n >= (case when app_private.employer_tier(v_uid) = 'new' then (v_c ->> 'daily_distinct_cap_new')::int else (v_c ->> 'daily_distinct_cap_established')::int end) then
        raise exception 'RATE_LIMITED' using errcode = 'PT429', hint = 'contact_reveal'; end if;        -- DISTINCT seekers, not calls
    end if;
  end if;
  select u.phone into v_phone from auth.users u where u.id = v_other;
  if v_phone is null then raise exception 'NOT_ACCEPTED' using errcode = 'PT403'; end if;
  insert into app_private.contact_reveals(viewer_id, subject_id, application_id, via) values (v_uid, v_other, p_application_id, v_via);
  return jsonb_build_object('phone_e164', '+' || ltrim(v_phone, '+'), 'whatsapp_url', 'https://wa.me/' || ltrim(v_phone, '+'), 'expires_at', v_exp, 'via', v_via);
end $$;

create or replace function app_private.comp_contact_state(p_app uuid, p_employer_view boolean) returns text
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare r public.compensation_records%rowtype; j public.jobs%rowtype; a public.applications%rowtype; v_other uuid;
begin
  select * into r from public.compensation_records where application_id = p_app and status in ('owed', 'employer_marked_paid') order by created_at desc limit 1;
  if not found then return 'none'; end if;
  select * into a from public.applications where id = p_app;
  select * into j from public.jobs where id = r.job_id;
  if j.moderation_status <> 'clear' then return 'none'; end if;
  if app_private.clock() > r.created_at + make_interval(days => (app_private.cfg('compensation') ->> 'contact_days')::int) then return 'expired'; end if;
  v_other := case when p_employer_view then r.worker_id else r.employer_id end;
  if not app_private.contact_party_ok(v_other, true) then return 'none'; end if;
  if p_employer_view and coalesce((app_private.cfg('contact') ->> 'new_employer_gate')::boolean, true) and app_private.employer_tier(r.employer_id) = 'new' and a.confirmed_at is null then
    return 'waiting_worker_confirm'; end if;
  return 'available';
end $$;

select app_private.grant_rpc_catalogue();
