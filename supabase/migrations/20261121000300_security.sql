-- =====================================================================
-- FMW | ARCHITECTURE v0.3 | UNEXECUTED DESIGN DDL (never run)
-- Becomes supabase/migrations/20261121000300_security.sql
-- Model: `authenticated` has COLUMN-LEVEL SELECT only. There is NO insert/update/delete grant on any table (C-01, L-04).
-- All writes are SECURITY DEFINER RPCs. `anon` has nothing.
-- =====================================================================

-- ---------- grants: column lists are the allow-list (L-02). CI asserts has_column_privilege matches this file. ----------
grant select on public.categories, public.areas, public.rating_tags to authenticated;
grant select (id, display_name, photo_path, locale, active_mode, account_status, onboarded_at) on public.profiles to authenticated;
grant select on public.seeker_profiles, public.consents, public.blocks, public.saved_searches, public.compensation_records to authenticated;
grant select (user_id, business_name, business_type, area_id, public_location, location_exposure, public_radius_m, photo_path,
              verification_level, rating_avg, rating_count, jobs_completed) on public.employer_profiles to authenticated;
grant select (id, employer_id, category_slug, title, description, requirements, pay_type, pay_min_inr, pay_max_inr, start_at, end_at,
              public_location, public_radius_m, location_exposure, site_kind, area_id, needed_count, backup_count, confirmed_count,
              backup_filled, photo_path, status, moderation_status, cancel_reason_code, cancel_reason, cancel_tier, auto_closed,
              version, published_at, filled_at, completed_at, cancelled_at, created_at, updated_at) on public.jobs to authenticated;
grant select (id, job_id, seeker_id, status, message, apply_count, decision_reason, backup_at, promoted_at, cancel_kind,
              confirmation_requested_at, confirmed_at, unconfirmed_flagged_at, edit_reconfirm_due_at, disputed_at, paid_confirmed_at,
              applied_at, decided_at, attendance_marked_at, updated_at) on public.applications to authenticated;
grant select (id, reporter_id, target_type, target_job_id, target_user_id, reason, details, status, created_at, resolved_at) on public.reports to authenticated;
grant select (id, user_id, type, payload, created_at, read_at) on public.notifications to authenticated;
-- NOT granted at all: public.reputation, public.ratings (served by RPC: get_public_profile, get_ratings), app_private.*

-- ---------- policy helpers: SECURITY DEFINER, explicit search_path, owner has BYPASSRLS (CI-checked), never FORCE RLS ----------
create function app_private.is_admin(min_role admin_role default 'moderator') returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from app_private.admin_roles r where r.user_id = app_private.uid() and r.revoked_at is null
                   and app_private.jwt_aal() = 'aal2' and (min_role = 'moderator' or r.role = 'admin')) $$;
create function app_private.is_blocked_either(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.blocks where (blocker_id = a and blocked_id = b) or (blocker_id = b and blocked_id = a)) $$;
create function app_private.is_active_user(u uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.profiles p where p.id = u and p.account_status = 'active'
                   and (p.suspended_until is null or p.suspended_until < app_private.clock())) $$;   -- N-22
create function app_private.owns_job(j uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.jobs where id = j and employer_id = app_private.uid()) $$;
create function app_private.is_applicant(j uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.applications where job_id = j and seeker_id = app_private.uid()) $$;
create function app_private.is_uuid_text(t text) returns boolean language sql immutable as
$$ select t ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' $$;
-- N-06: avatar read is decided per OBJECT, not per folder. Owner (any object in own folder), admin, an active employers CURRENT business photo only
-- (profile.photo_path = object name), or (flag on) an accepted/attended seekers CURRENT avatar for the employer of that application.
-- `{uid}/incoming/*` raw uploads, superseded avatars and a dual-role users seeker avatar are never readable by anyone but the owner.
create function app_private.can_read_avatar(obj_name text) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select case when not app_private.is_uuid_text(split_part(obj_name, '/', 1)) then false else (
    split_part(obj_name, '/', 1) = app_private.uid()::text or app_private.is_admin()
    or exists (select 1 from public.employer_profiles ep where ep.photo_path = obj_name and app_private.is_active_user(ep.user_id))
    or (coalesce((app_private.cfg('features') ->> 'seeker_photos')::boolean, false) and split_part(obj_name, '/', 2) <> 'incoming'
        and exists (select 1 from public.profiles pr where pr.id = split_part(obj_name, '/', 1)::uuid and pr.photo_path = obj_name)
        and exists (select 1 from public.applications a join public.jobs j on j.id = a.job_id
                     where a.seeker_id = split_part(obj_name, '/', 1)::uuid and j.employer_id = app_private.uid() and a.status in ('accepted','attended')
                       and not app_private.is_blocked_either(app_private.uid(), split_part(obj_name, '/', 1)::uuid)))) end $$;
create function app_private.can_read_job_photo(obj_name text) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.jobs j where j.photo_path = obj_name and (
      j.employer_id = app_private.uid() or app_private.is_admin() or app_private.is_applicant(j.id)
      or (j.status in ('open','filled') and j.moderation_status = 'clear' and app_private.is_active_user(j.employer_id)
          and not app_private.is_blocked_either(app_private.uid(), j.employer_id)))) $$;
create function app_private.storage_quota_ok(p_bucket text, p_folder text) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select (select count(*) from storage.objects o where o.bucket_id = p_bucket and (storage.foldername(o.name))[1] = p_folder)
         < case p_bucket when 'avatars' then 5 else 30 end $$;

-- Execute grants for helpers: an explicit allow-list, nothing else in app_private is executable (M-20.3).
do $$
declare f text;
begin
  foreach f in array array['uid()','jwt_aal()','is_admin(admin_role)','is_blocked_either(uuid,uuid)','is_active_user(uuid)','owns_job(uuid)',
                           'is_applicant(uuid)','is_uuid_text(text)','can_read_avatar(text)','can_read_job_photo(text)','storage_quota_ok(text,text)'] loop
    execute format('grant execute on function app_private.%s to authenticated', f);
  end loop;
end $$;

-- ---------- policies (read-only world; `(select uid())` so it is an initPlan) ----------
create policy ref_read_cat  on public.categories   for select to authenticated using (is_active);
create policy ref_read_area on public.areas        for select to authenticated using (is_active);
create policy ref_read_tag  on public.rating_tags  for select to authenticated using (is_active);
-- Reference data is WRITTEN by admin_upsert_reference() (audited, M-21.3). No write policy exists.

-- Own row only. Employers never read seeker profiles directly: list_applicants returns masked fields (M-07).
create policy profiles_own on public.profiles        for select to authenticated using (id = (select app_private.uid()));
create policy seeker_own   on public.seeker_profiles for select to authenticated using (user_id = (select app_private.uid()));
create policy employer_public on public.employer_profiles for select to authenticated using (
  user_id = (select app_private.uid())
  or (app_private.is_active_user(user_id) and not app_private.is_blocked_either((select app_private.uid()), user_id)));

create policy jobs_select on public.jobs for select to authenticated using (
  employer_id = (select app_private.uid()) or app_private.is_applicant(id)
  or (status in ('open','filled') and moderation_status = 'clear' and app_private.is_active_user(employer_id)
      and not app_private.is_blocked_either((select app_private.uid()), employer_id)));

create policy applications_select on public.applications for select to authenticated using (
  seeker_id = (select app_private.uid())
  or (app_private.owns_job(job_id) and not app_private.is_blocked_either((select app_private.uid()), seeker_id)));

create policy comp_select on public.compensation_records for select to authenticated using (
  worker_id = (select app_private.uid()) or employer_id = (select app_private.uid()));
create policy reports_own   on public.reports       for select to authenticated using (reporter_id = (select app_private.uid()));
create policy blocks_own    on public.blocks        for select to authenticated using (blocker_id = (select app_private.uid()));
create policy notif_own     on public.notifications for select to authenticated using (user_id = (select app_private.uid()));
create policy consents_own  on public.consents      for select to authenticated using (user_id = (select app_private.uid()));
create policy ss_own        on public.saved_searches for select to authenticated using (user_id = (select app_private.uid()));
-- Admin reads go through admin_* RPCs (SECURITY DEFINER, aal2, audited) rather than broad admin SELECT policies.
-- app_private.*: RLS on, deliberately NO policies = deny all.

-- ---------- Storage (H-01, M-16). No bucket allows an unfiltered list: SELECT itself is narrowed. ----------
-- Buckets avatars and job-photos: private, 512 KB, image/webp only. Path: {owner_uid}/{uuid}.webp.
-- Clients upload RAW to {uid}/incoming/*; the Edge Function `photo-reencode` (service role) decodes, strips metadata,
-- writes the final {uid}/{uuid}.webp with metadata.reencoded=true and deletes the original. set_photo() (RPC) only
-- accepts objects with that flag, and the *_path CHECK constraints only accept the final pattern.
create policy avatars_read  on storage.objects for select to authenticated
  using (bucket_id = 'avatars' and app_private.can_read_avatar(name));          -- N-06: per object
create policy jobphoto_read on storage.objects for select to authenticated
  using (bucket_id = 'job-photos' and app_private.can_read_job_photo(name));
create policy photos_insert_own on storage.objects for insert to authenticated with check (
  bucket_id in ('avatars','job-photos') and (storage.foldername(name))[1] = (select auth.uid())::text
  and (storage.foldername(name))[2] = 'incoming' and app_private.is_active_user((select auth.uid()))
  and app_private.storage_quota_ok(bucket_id, (select auth.uid())::text));
create policy photos_delete_own on storage.objects for delete to authenticated
  using (bucket_id in ('avatars','job-photos') and (storage.foldername(name))[1] = (select auth.uid())::text);
-- No UPDATE policy: re-upload instead. Account purge deletes by FOLDER PREFIX, never by a column value (M-16.1).

-- ---------- RPC execute grants: driven by app_private.rpc_catalogue (filled at the end of 04_functions.sql) ----------
create function app_private.grant_rpc_catalogue() returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare r record;
begin
  revoke execute on all functions in schema public from public, anon, authenticated;
  for r in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in (select name from app_private.rpc_catalogue) loop
    execute format('grant execute on function %s to authenticated', r.sig);
  end loop;
end $$;
-- Called as the last statement of the functions migration and again in 05_cron.sql.

-- ---------- CI gates: REAL queries (v0.3). Each row returned is a violation; zero rows = pass. Run as the migration owner: select * from app_private.ci_gate_violations(); ----------
-- Gate 8 has a second, file-side half (config.toml parsing and seed-path checks) in scripts/ci/gate8.py: see ARCHITECTURE section 8.6.
create function app_private.ci_gate_violations() returns table (gate int, detail text) language sql stable security invoker set search_path = public, app_private, pg_temp as $$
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
         ('notifications','push_attempts'),('notifications','push_error'),('reports','reviewed_by'),('reports','resolution_note'),('reports','counts_toward_hold'),
         ('employer_profiles','verified_at'))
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
                                 'can_read_job_photo','storage_quota_ok','active_rescue_day','caller_onboarded','band_km','rescue_boost_ok'])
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
$$;
-- Gate 8 caveat: the GUC check only protects when it is run against the TARGET database. The hosted rollout checklist (section 8.6) runs it as step 1.
