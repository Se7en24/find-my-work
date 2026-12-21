-- =====================================================================
-- FMW | Slice 7 round 2 part 3: the under-18 flow, the suspended-employer hook, CI gate 10.
--   admin_flag_minor(user, note)   fresh code. Bans and hides the person now (same effects as ban reason under_18), removes the photos, writes the minor_attempt flag on the keyed phone and an
--                                  audit line, and sets minor_purge_at = now + 7 days. After that the nightly purge erases the rest. admin_user_action 'restore' within the 7 days cancels the erasure.
--   admin_user_action              suspend / unsuspend now tell the confirmed workers the employer is unavailable (account_notice event employer_unavailable / employer_available);
--   get_contact                    while the other side is suspended it answers 403 PARTY_UNAVAILABLE instead of NOT_ACCEPTED, so the app can say why.
--   ci_gate_violations             gate 10: every user-id column has a purge registry row.
-- =====================================================================
create function public.admin_flag_minor(p_user_id uuid, p_note text default null) returns jsonb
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
  if v_changed then
    insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
      values (v_admin, 'admin', 'flag_minor', 'user', p_user_id::text, jsonb_build_object('reason', 'under_18', 'note_given', p_note is not null));
  end if;
  return jsonb_build_object('ok', true, 'user_id', p_user_id, 'changed', v_changed, 'purge_at', v_at, 'cancelled_jobs', (v_ended ->> 'jobs')::int, 'released_applications', (v_ended ->> 'applications')::int);
end $$;
insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('admin_flag_minor', 'written', 'S7', true) on conflict (name) do update set status = 'written';

create or replace function public.admin_user_action(p_user_id uuid, p_action text, p_reason_code text default null, p_days integer default null) returns jsonb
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
      if p.account_status = 'deleted' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;      -- a person in the deletion grace can still be banned
      update public.profiles set account_status = 'banned', suspended_until = null where id = p_user_id;
      v_ended := app_private.end_banned_user_bookings(p_user_id);
    end if;
    if v_phone is not null then
      insert into app_private.identity_flags(phone_hmac, kind, carry, expires_at) values (app_private.phone_hmac('+' || ltrim(v_phone, '+')), 'ban', '{}', null) on conflict (phone_hmac, kind) do nothing;
    end if;
    update auth.users set banned_until = now() + interval '100 years' where id = p_user_id;
  elsif p_action = 'suspend' then
    if p.account_status <> 'active' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
    v_until := app_private.clock() + make_interval(days => p_days);
    update public.profiles set suspended_until = v_until where id = p_user_id;
    perform app_private.enqueue_notification(ap.seeker_id, 'account_notice', jsonb_build_object('event', 'employer_unavailable', 'job_id', ap.job_id), 'susp:' || ap.id || ':' || extract(epoch from v_until)::bigint)
      from public.applications ap join public.jobs jb on jb.id = ap.job_id where jb.employer_id = p_user_id and ap.status = 'accepted' and jb.status in ('open', 'filled');       -- the confirmed workers are told the employer is unavailable
    update auth.users set banned_until = v_until where id = p_user_id;
  elsif p_action = 'unsuspend' then
    v_changed := p.suspended_until is not null; update public.profiles set suspended_until = null where id = p_user_id;
    if v_changed then perform app_private.enqueue_notification(ap.seeker_id, 'account_notice', jsonb_build_object('event', 'employer_available', 'job_id', ap.job_id), 'unsusp:' || ap.id || ':' || extract(epoch from app_private.clock())::bigint)
      from public.applications ap join public.jobs jb on jb.id = ap.job_id where jb.employer_id = p_user_id and ap.status = 'accepted' and jb.status in ('open', 'filled'); end if;
    if p.account_status = 'active' then update auth.users set banned_until = null where id = p_user_id; end if;
  else  -- restore
    v_changed := p.account_status = 'banned' or p.suspended_until is not null;
    if p.account_status not in ('banned', 'active') then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
    update public.profiles set account_status = 'active', suspended_until = null, minor_purge_at = null where id = p_user_id;     -- a restore also cancels a pending under-18 erasure
    update auth.users set banned_until = null where id = p_user_id;
    if v_phone is not null and p.account_status = 'banned' then delete from app_private.identity_flags where phone_hmac = app_private.phone_hmac('+' || ltrim(v_phone, '+')) and kind in ('ban', 'minor_attempt'); end if;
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
  if not app_private.is_active_user(v_other) then raise exception 'NOT_ACCEPTED' using errcode = 'PT403'; end if;                     -- M-05, C-02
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

create or replace function app_private.ci_gate_violations() returns table (gate int, detail text) language sql stable security invoker set search_path = public, app_private, pg_temp as $$
  -- 1: table in public/app_private without RLS
  select 1, schemaname || '.' || tablename from pg_tables where schemaname in ('public','app_private') and not rowsecurity
  union all
  -- 2: public function executable by anon/PUBLIC, or executable by authenticated but not in the catalogue
  select 2, p.proname::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute')
  union all
  select 2, p.proname::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and has_function_privilege('authenticated', p.oid, 'execute') and p.proname not in (select name from app_private.rpc_catalogue)
  union all
  -- 3: any non-SELECT privilege for anon/authenticated on public tables
  select 3, table_name || ':' || privilege_type from information_schema.role_table_grants
   where grantee in ('anon','authenticated') and table_schema = 'public' and privilege_type <> 'SELECT'
  union all
  -- 4a: internal columns that must never be SELECTable by authenticated (denylist) and tables with no grant at all
  select 4, c.relname || '.' || a.attname from pg_attribute a join pg_class c on c.oid = a.attrelid join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind in ('r','p') and a.attnum > 0 and not a.attisdropped
     and has_column_privilege('authenticated', c.oid, a.attnum, 'select')
     and (c.relname::text, a.attname::text) in (('jobs','moderation_reason'),('jobs','content_hash'),('jobs','client_request_id'),('jobs','repost_of'),('jobs','search_matched_at'),
         ('profiles','suspended_until'),('profiles','deletion_requested_at'),('profiles','created_at'),('applications','confirm_prompt_due_at'),('applications','unconfirmed_flag_due_at'),
         ('applications','reminder_due_at'),('applications','accepted_period'),('applications','edit_reconfirmed_at'),('notifications','dedupe_key'),('notifications','push'),
         ('notifications','push_attempts'),('notifications','push_error_code'),('reports','reviewed_by'),('reports','resolution_note'),('reports','counts_toward_hold'),
         ('employer_profiles','verified_at'),('employer_profiles','business_name'))
  union all
  select 4, t || ' (table select)' from unnest(array['reputation','ratings']) t where has_table_privilege('authenticated', 'public.' || t, 'select')
  union all
  -- 4b: authenticated must hold no privilege at all on app_private tables
  select 4, 'app_private.' || c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'app_private' and c.relkind in ('r','p','v','m')
     and has_table_privilege('authenticated', c.oid, 'select,insert,update,delete')
  union all
  -- 5: a table owner without BYPASSRLS/superuser (policies would recurse or deny)
  select 5, o.tableowner::text from (select distinct tableowner from pg_tables where schemaname in ('public','app_private')) o
   where not exists (select 1 from pg_roles r where r.rolname = o.tableowner and (r.rolbypassrls or r.rolsuper))
  union all
  -- 6: app_private function executable by authenticated outside the helper allow-list
  select 6, p.proname::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'app_private' and has_function_privilege('authenticated', p.oid, 'execute')
     and p.proname <> all (array['uid','jwt_aal','clock','is_admin','is_blocked_either','is_active_user','owns_job','is_applicant','is_uuid_text','can_read_avatar',
                                 'can_read_job_photo','storage_quota_ok','active_rescue_day','caller_onboarded','band_km','rescue_boost_ok','can_see_employer'])
  union all
  -- 7: SECURITY DEFINER function without a pinned search_path
  select 7, n.nspname || '.' || p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname in ('public','app_private') and p.prosecdef and not exists (select 1 from unnest(coalesce(p.proconfig, '{}'::text[])) c where c like 'search_path=%')
  union all
  -- 8 (database half): local-only artefacts in a database that is not marked local. (File half: scripts/ci/gate8.py)
  select 8, 'runtime.env=local present but database GUC app.env is not local' from app_private.app_config
   where key = 'runtime' and value ->> 'env' = 'local' and coalesce(current_setting('app.env', true), '') <> 'local'
  union all
  select 8, 'seed phone numbers present in a non-local database' from auth.users
   where phone like '9199999000%' and coalesce(current_setting('app.env', true), '') <> 'local' group by 1
  union all
  select 8, 'seed vault pepper marker present in a non-local database' from vault.secrets
   where description = 'FMW LOCAL SEED PEPPER - never use outside a local stack' and coalesce(current_setting('app.env', true), '') <> 'local' group by 1
  union all
  -- 9: catalogue vs reality: written without a function, or spec_only that already has one (status is stale)
  select 9, c.name || ' (written, no function)' from app_private.rpc_catalogue c
   where c.status = 'written' and not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.proname = c.name)
  union all
  select 9, c.name || ' (spec_only but a function exists)' from app_private.rpc_catalogue c
   where c.status = 'spec_only' and exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.proname = c.name)
  union all
  -- 10: a column that holds a user id has a purge registry row (slice 7 round 2)
  select 10, detail from app_private.purge_registry_gaps()
$$;

select app_private.grant_rpc_catalogue();
