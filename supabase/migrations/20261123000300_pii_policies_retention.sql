-- =====================================================================
-- FMW | PII change list (D22) | part 3 of 3: grants, policies, CI gates, retention
--   C10 business_name is no longer readable by clients (display_label is); C11 narrow employer_public and jobs_select;
--   C4 / C6 / C13 / C14 retention rules in apply_retention.
-- =====================================================================

-- ---------- C10: the real business name is never selectable; the label is ----------
revoke select (business_name) on public.employer_profiles from authenticated;
grant select (display_label) on public.employer_profiles to authenticated;

-- ---------- C11: employer lists are not browsable ----------
-- An employer row is visible to its owner, or to an ONBOARDED caller who can reach it through an open (or filled with standby) clear job, or through an
-- application of their own to one of its jobs. A job is publicly listed only to onboarded callers.
create function app_private.can_see_employer(u uuid) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select u = app_private.uid()
      or (app_private.caller_onboarded()
          and (exists (select 1 from public.jobs j where j.employer_id = u and j.status in ('open','filled') and j.moderation_status = 'clear')
               or exists (select 1 from public.applications a join public.jobs j on j.id = a.job_id where a.seeker_id = app_private.uid() and j.employer_id = u))) $$;
grant execute on function app_private.can_see_employer(uuid) to authenticated;

drop policy employer_public on public.employer_profiles;
create policy employer_public on public.employer_profiles for select to authenticated using (
  user_id = (select app_private.uid())
  or (app_private.can_see_employer(user_id) and app_private.is_active_user(user_id) and not app_private.is_blocked_either((select app_private.uid()), user_id)));

drop policy jobs_select on public.jobs;
create policy jobs_select on public.jobs for select to authenticated using (
  employer_id = (select app_private.uid()) or app_private.is_applicant(id)
  or ((select app_private.caller_onboarded()) and status in ('open','filled') and moderation_status = 'clear' and app_private.is_active_user(employer_id)
      and not app_private.is_blocked_either((select app_private.uid()), employer_id)));

-- ---------- CI gates: allow-list and denylist follow the changes ----------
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
$$;

-- ---------- retention: short-lived data plus C4, C6, C13, C14 (24-month blanking and the account purge stay with S7) ----------
create or replace function app_private.apply_retention() returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  delete from public.notifications where created_at < now() - interval '90 days';
  delete from app_private.rate_events where created_at < now() - interval '30 days';
  delete from app_private.sms_counters where window_start < now() - interval '30 days';
  delete from app_private.device_tokens where last_seen_at < now() - interval '60 days';
  delete from app_private.contact_reveals where created_at < now() - interval '12 months';
  delete from app_private.identity_flags where expires_at is not null and expires_at < now();
  delete from app_private.rescue_windows where expires_at < now();
  -- C4: exact worksite data (point and sealed address) 7 days after a job ended or was cancelled, unless a dispute or compensation is still open
  delete from app_private.job_private jp using public.jobs j
   where j.id = jp.job_id
     and ((j.status = 'completed' and j.end_at < now() - interval '7 days') or (j.status = 'cancelled' and coalesce(j.cancelled_at, j.end_at) < now() - interval '7 days'))
     and not exists (select 1 from public.applications a where a.job_id = j.id and a.disputed_at is not null and a.dispute_resolved_at is null)
     and not exists (select 1 from public.compensation_records c where c.job_id = j.id and c.status in ('owed','employer_marked_paid','flagged_review'));
  -- C13: report text 90 days after resolution (reason, status and ids stay)
  update public.reports set details = null, resolution_note = null
   where resolved_at is not null and resolved_at < now() - interval '90 days' and (details is not null or resolution_note is not null);
  -- C14: an application note 30 days after the application reached a terminal state and the job has ended
  update public.applications a set message = null from public.jobs j
   where j.id = a.job_id and a.message is not null and a.status in ('rejected','withdrawn','released','job_cancelled','attended','no_show')
     and a.updated_at < now() - interval '30 days' and j.end_at < now() - interval '30 days';
  -- C6: audit_log is partitioned by month: keep the next months ready, drop whole partitions older than 24 months
  perform app_private.ensure_audit_partitions(3);
  perform app_private.drop_old_audit_partitions(24);
end $$;

select app_private.grant_rpc_catalogue();
