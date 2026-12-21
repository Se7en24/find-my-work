-- =====================================================================
-- FMW | Slice 7 round 2 part 2: the purge (D33 #5, #6). Plain SQL on pg_cron, no Edge Function (photos are off in the pilot; the storage step is a delete by folder prefix).
--   app_private.purge_registry         every column of public and app_private that holds a user id, and what happens to it. CI gate 10 fails a build when a new such column has no row
--                                      (or a row points at a column that is gone). Rules: delete | anonymise | tombstone | retain_<n>_months | retain_audit
--   app_private.purge_user(user)       idempotent; the carry of the reliability history (24 months) and the keyed phone flags are written FIRST from the phone, then the private data goes,
--                                      the profile becomes a tombstone ("Former user"), every auth row and the auth user go last
--   app_private.run_account_purge()    nightly 22:15 UTC: pending_deletion past the 7-day grace, banned people past their minor_purge_at or past a deletion request; at most 20 a run, each in its own
--                                      sub-transaction; a failure writes audit `purge_failed` (SQLSTATE only) and the others still run
-- =====================================================================
create table app_private.purge_registry (
  schema_name text not null, table_name text not null, column_name text not null, rule text not null check (rule ~ '^(delete|anonymise|tombstone|retain_audit|retain_[0-9]+_months)$'), note text,
  primary key (schema_name, table_name, column_name));
alter table app_private.purge_registry enable row level security;
revoke all on app_private.purge_registry from public, anon, authenticated;
insert into app_private.purge_registry(schema_name, table_name, column_name, rule, note) values
  ('app_private', 'activity_days', 'user_id', 'delete', null), ('app_private', 'admin_roles', 'user_id', 'delete', 'an admin is never purged; the row goes with the auth user'),
  ('app_private', 'admin_roles', 'granted_by', 'retain_audit', null), ('app_private', 'audit_log', 'actor_id', 'retain_audit', 'codes and ids only'),
  ('app_private', 'cancel_reasons', 'worker_id', 'delete', 'medical or safety text'), ('app_private', 'cancel_reasons', 'reviewed_by', 'retain_audit', null),
  ('app_private', 'contact_reveals', 'viewer_id', 'retain_12_months', 'ids only; apply_retention removes it'), ('app_private', 'contact_reveals', 'subject_id', 'retain_12_months', 'ids only'),
  ('app_private', 'deletion_ledger', 'user_id', 'retain_audit', 'the replay list after a backup restore'), ('app_private', 'device_tokens', 'user_id', 'delete', null),
  ('app_private', 'employer_approval', 'user_id', 'delete', null), ('app_private', 'employer_change_requests', 'employer_id', 'delete', 'old and new name, address, pin'),
  ('app_private', 'employer_incidents', 'employer_id', 'delete', 'the late-cancel count is carried first'), ('app_private', 'employer_private', 'user_id', 'delete', 'address and pin'),
  ('app_private', 'employer_trust', 'user_id', 'delete', null), ('app_private', 'employer_verification_records', 'employer_id', 'delete', null),
  ('app_private', 'employer_verification_records', 'actor_id', 'retain_audit', null), ('app_private', 'place_centres', 'owner_id', 'delete', null),
  ('app_private', 'profile_private', 'user_id', 'delete', 'birth date, real name'), ('app_private', 'rate_events', 'user_id', 'delete', null),
  ('app_private', 'reliability_events', 'user_id', 'delete', 'aggregated into the carry first; delete needs app.purge = on'), ('app_private', 'removal_reasons', 'employer_id', 'delete', null),
  ('app_private', 'reputation_dirty', 'user_id', 'delete', null), ('app_private', 'rescue_windows', 'user_id', 'delete', null),
  ('public', 'applications', 'seeker_id', 'anonymise', 'the skeleton stays (counts, ratings); message and dispute text are cleared'), ('public', 'applications', 'dispute_resolved_by', 'retain_audit', null),
  ('public', 'blocks', 'blocker_id', 'delete', null), ('public', 'blocks', 'blocked_id', 'delete', null),
  ('public', 'compensation_records', 'employer_id', 'retain_24_months', 'a money record of two people, no names'), ('public', 'compensation_records', 'worker_id', 'retain_24_months', 'no names'),
  ('public', 'consents', 'user_id', 'retain_12_months', 'counsel to confirm'), ('public', 'employer_profiles', 'user_id', 'delete', null),
  ('public', 'jobs', 'employer_id', 'anonymise', 'title, text and photo blanked; category, pay and dates stay for the metrics'), ('public', 'notifications', 'user_id', 'delete', null),
  ('public', 'profiles', 'id', 'tombstone', 'Former user'),
  ('public', 'ratings', 'ratee_id', 'retain_24_months', 'stars and tag only, month precision'), ('public', 'ratings', 'rater_id', 'retain_24_months', null),
  ('public', 'reports', 'reporter_id', 'anonymise', 'details cleared, the row stays'), ('public', 'reports', 'target_user_id', 'retain_24_months', null), ('public', 'reports', 'reviewed_by', 'retain_audit', null),
  ('public', 'reputation', 'user_id', 'delete', null), ('public', 'seeker_profiles', 'user_id', 'delete', null),
  ('auth', 'users', 'id', 'delete', 'last step'), ('auth', 'sessions', 'user_id', 'delete', null), ('auth', 'refresh_tokens', 'user_id', 'delete', null), ('auth', 'identities', 'user_id', 'delete', null),
  ('auth', 'mfa_factors', 'user_id', 'delete', null), ('auth', 'one_time_tokens', 'user_id', 'delete', null), ('auth', 'audit_log_entries', 'payload', 'delete', 'the phone is in the payload (F-02)')
  on conflict do nothing;

-- CI gate 10: a column that holds a user id without a registry row, or a registry row without its column
create function app_private.purge_registry_gaps() returns table (detail text) language sql stable security definer set search_path = public, pg_temp as $$
  select n.nspname || '.' || c.relname || '.' || a.attname
    from pg_attribute a join pg_class c on c.oid = a.attrelid join pg_namespace n on n.oid = c.relnamespace
   where n.nspname in ('public', 'app_private') and c.relkind in ('r', 'p') and not c.relispartition and a.attnum > 0 and not a.attisdropped and a.atttypid = 'uuid'::regtype
     and (a.attname ~ '^(user_id|worker_id|employer_id|seeker_id|ratee_id|rater_id|reporter_id|target_user_id|blocker_id|blocked_id|actor_id|owner_id|viewer_id|subject_id|reviewed_by|granted_by|dispute_resolved_by|resolved_by)$'
          or exists (select 1 from pg_constraint k where k.conrelid = c.oid and k.contype = 'f' and a.attnum = any (k.conkey) and k.confrelid in ('public.profiles'::regclass, 'auth.users'::regclass)))
     and not exists (select 1 from app_private.purge_registry r where r.schema_name = n.nspname and r.table_name = c.relname and r.column_name = a.attname)
  union all
  select 'stale registry row ' || r.schema_name || '.' || r.table_name || '.' || r.column_name from app_private.purge_registry r
   where r.schema_name in ('public', 'app_private') and not exists (select 1 from information_schema.columns ic where ic.table_schema = r.schema_name and ic.table_name = r.table_name and ic.column_name = r.column_name) $$;
revoke execute on function app_private.purge_registry_gaps() from public, anon, authenticated;

-- ---------- storage: photos by folder prefix (empty in the pilot) ----------
create function app_private.remove_user_photos(p_user uuid) returns integer language plpgsql security definer set search_path = public, pg_temp as $$
declare n int := 0;
begin
  update public.profiles set photo_path = null where id = p_user and photo_path is not null;
  perform set_config('storage.allow_delete_query', 'true', true);
  begin
    delete from storage.objects where bucket_id in ('avatars', 'job-photos') and (storage.foldername(name))[1] = p_user::text;
    get diagnostics n = row_count;
  exception when others then n := -1; end;
  return n;
end $$;
revoke execute on function app_private.remove_user_photos(uuid) from public, anon, authenticated;

create function app_private.purge_user(p_user uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare p public.profiles%rowtype; v_phone text; v_h bytea; v_ns int; v_lc int; v_el int; v_owes boolean;
begin
  select * into p from public.profiles where id = p_user for update;
  if not found or p.account_status = 'deleted' then return; end if;                                    -- idempotent
  if p.account_status not in ('pending_deletion', 'banned') then raise exception 'PURGE_NOT_DUE'; end if;
  if exists (select 1 from app_private.admin_roles r where r.user_id = p_user and r.revoked_at is null) then raise exception 'PURGE_ADMIN'; end if;
  perform set_config('app.purge', 'on', true);
  -- 1) what must survive, keyed by the phone hash: the history for 24 months, money still owed
  select phone into v_phone from auth.users where id = p_user;
  if v_phone is not null then
    v_h := app_private.phone_hmac('+' || ltrim(v_phone, '+'));
    select count(*) filter (where kind = 'no_show' and not voided), count(*) filter (where kind = 'late_cancel' and not voided) into v_ns, v_lc from app_private.reliability_events where user_id = p_user;
    select count(*) into v_el from app_private.employer_incidents where employer_id = p_user and tier >= 1 and review_status in ('none', 'upheld');
    if v_ns + v_lc + v_el > 0 then
      insert into app_private.identity_flags(phone_hmac, kind, carry, expires_at) values (v_h, 'reliability_carry', jsonb_build_object('no_shows', v_ns, 'late_cancels', v_lc, 'employer_late_cancels', v_el), now() + interval '24 months')
        on conflict (phone_hmac, kind) do update set carry = excluded.carry, expires_at = excluded.expires_at;                     -- an upsert that replaces the count (N-10: never multiplied)
    end if;
    v_owes := app_private.owes_compensation(p_user);
    if v_owes then insert into app_private.identity_flags(phone_hmac, kind, carry, expires_at) values (v_h, 'comp_owed', '{}', now() + interval '24 months') on conflict (phone_hmac, kind) do nothing; end if;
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
  update public.jobs set title = 'Removed job', description = 'Removed', requirements = null, photo_path = null where employer_id = p_user;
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
revoke execute on function app_private.purge_user(uuid) from public, anon, authenticated;

create function app_private.run_account_purge() returns integer
language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0; v_now timestamptz := app_private.clock();
begin
  for r in select id from public.profiles
            where (account_status = 'pending_deletion' and deletion_requested_at <= v_now - interval '7 days')
               or (account_status = 'banned' and ((minor_purge_at is not null and minor_purge_at <= v_now) or (deletion_requested_at is not null and deletion_requested_at <= v_now - interval '7 days')))
            order by id limit 20 loop
    begin
      perform app_private.purge_user(r.id); n := n + 1;
    exception when others then
      insert into app_private.audit_log(actor_kind, action, target_type, target_id, details) values ('system', 'purge_failed', 'user', r.id::text, jsonb_build_object('code', sqlstate));
    end;
  end loop;
  return n;
end $$;
revoke execute on function app_private.run_account_purge() from public, anon, authenticated;
select cron.schedule('nightly-account-purge', '15 22 * * *', $$ select app_private.run_account_purge() $$);

-- ---------- the admin's read-only deletions panel: no phone, no name ----------
create function public.admin_list_deletions(p_limit integer default 50) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_items jsonb;
begin
  if p_limit is null or p_limit not between 1 and 100 then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('ref', app_private.report_ref(x.id), 'kind', case when x.minor_purge_at is not null then 'minor' else 'user' end, 'status', x.account_status,
           'requested_at', x.deletion_requested_at, 'purge_at', coalesce(x.minor_purge_at, x.deletion_requested_at + interval '7 days'),
           'failed', exists (select 1 from app_private.audit_log l where l.action = 'purge_failed' and l.target_id = x.id::text)) order by coalesce(x.minor_purge_at, x.deletion_requested_at + interval '7 days'), x.id), '[]') into v_items
    from (select * from public.profiles where account_status in ('pending_deletion') or (account_status = 'banned' and (minor_purge_at is not null or deletion_requested_at is not null)) order by id limit p_limit) x;
  return jsonb_build_object('ok', true, 'items', v_items, 'failed_count', (select count(distinct target_id) from app_private.audit_log where action = 'purge_failed'));
end $$;
insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('admin_list_deletions', 'written', 'S7', true) on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
select cron.unschedule('nightly-purge-kick');          -- replaced by the SQL purge above
