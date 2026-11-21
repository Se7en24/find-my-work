-- =====================================================================
-- FMW (Find My Work) | ARCHITECTURE v0.3 | UNEXECUTED DESIGN DDL (never run; slice 0 must prove it)
-- Becomes supabase/migrations/20261121000100_baseline.sql
-- Nothing in docs/sql has been run. It must pass `supabase db reset` + pgTAP (slice 0 exit) before use.
-- v0.3: privilege statements made tolerant of a non-superuser migration role (D-8) and global PUBLIC-execute revoke (N-07);
--       'unconfirmed_swap' removed (D17: a swapped-out unconfirmed worker goes to Standby, no penalty);
--       clock() is SECURITY DEFINER (the invoker feed calls it) and needs BOTH runtime.env = 'local' AND the database GUC app.env = 'local'.
-- =====================================================================

create schema if not exists app_private;
create schema if not exists extensions;
create extension if not exists postgis    with schema extensions;
create extension if not exists btree_gist with schema extensions;
create extension if not exists pgcrypto   with schema extensions;
create extension if not exists pg_cron;                         -- hosted: enable in dashboard
create extension if not exists pg_net     with schema extensions;
-- vault: local Supabase ships supabase_vault; 04 calls vault.decrypted_secrets inside LANGUAGE sql/plpgsql bodies (VERIFY the extension name/schema on the installed CLI).
create extension if not exists supabase_vault;

-- ---- privilege baseline (M-20, N-07, D-8): BOTH owner roles, public AND app_private, no implicit grants ----
-- Each role is attempted separately; a role the migration user may not alter is reported, not fatal. CI gates 2, 3 and 6 are the real proof.
do $$
declare r text;
begin
  foreach r in array array['postgres','supabase_admin'] loop
    begin
      execute format('alter default privileges for role %I in schema public revoke all on tables from anon, authenticated', r);
      execute format('alter default privileges for role %I in schema public revoke all on sequences from anon, authenticated', r);
      execute format('alter default privileges for role %I in schema public revoke execute on functions from public, anon, authenticated', r);
      execute format('alter default privileges for role %I in schema app_private revoke execute on functions from public, anon, authenticated', r);
      -- N-07: the built-in global default (PUBLIC may EXECUTE any new function) is only removed by the form WITHOUT "in schema"
      execute format('alter default privileges for role %I revoke execute on functions from public', r);
    exception when insufficient_privilege or undefined_object then
      raise notice 'FMW baseline: cannot alter default privileges for role % (%). VERIFY on the real local role; gates 2/3/6 catch any exposure.', r, sqlerrm;
    end;
  end loop;
end $$;
revoke create on schema public from public, anon, authenticated;        -- L-01
revoke all on all tables    in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;
revoke execute on all functions in schema public from public, anon, authenticated;
grant usage on schema app_private to authenticated;                      -- needed so RLS can call the helper allow-list (03_security.sql)
-- L-01: pg_graphql is not used. Hosted: dashboard > Database > Extensions > disable. Local: [api] / extensions in config.toml.
do $$ begin drop extension if exists pg_graphql;
exception when others then raise notice 'FMW baseline: could not drop pg_graphql (%): disable it in config/dashboard (VERIFY).', sqlerrm; end $$;

-- ---- enums ----
create type account_status      as enum ('active','suspended','banned','pending_deletion','deleted');
create type app_mode            as enum ('seeker','employer');
create type pay_type            as enum ('per_day','per_hour','fixed');
create type site_kind           as enum ('business_premises','private_or_home');
create type job_status          as enum ('draft','open','filled','completed','cancelled');
create type moderation_status   as enum ('clear','held','removed');
create type application_status  as enum ('pending','accepted','backup','rejected','withdrawn','released',
                                         'job_cancelled','no_show','attended');
-- D17: no 'unconfirmed_swap' kind. A swapped-out unconfirmed worker is moved to Standby with NO ledger event.
create type reliability_event_kind as enum ('attended','no_show','late_cancel','early_cancel','backup_credit');
create type reliability_state   as enum ('normal','warning','restricted','paused');
create type comp_status         as enum ('flagged_review','owed','employer_marked_paid','received','waived','void');
create type rating_direction    as enum ('employer_to_seeker','seeker_to_employer');
create type report_target       as enum ('job','user');
create type report_reason       as enum ('scam_or_fee','fake_job','harassment','adult_content','underage',
                                         'wrong_info','no_show_or_nonpayment','other');
create type report_status       as enum ('open','reviewing','actioned','dismissed');
create type admin_role          as enum ('moderator','admin');
create type push_state          as enum ('pending','sent','failed','skipped');
create type notification_type   as enum (
  'application_received','application_accepted','application_rejected','application_withdrawn',
  'application_backup','backup_promoted','backup_released',
  'confirm_attendance','worker_unconfirmed','worker_unaccepted',
  'job_cancelled','job_edited','job_edit_reconfirm','job_reminder','job_held','job_removed',
  'mark_attendance_reminder','job_auto_completed',
  'paid_prompt','paid_reminder','rate_prompt','rating_revealed',
  'compensation_owed','compensation_paid_prompt','compensation_received','compensation_reminder',
  'same_day_rescue','dispute_opened','applications_paused','saved_search_match','account_notice');

-- ---- helpers: identity wrappers (Supabase specifics live ONLY here) ----
create function app_private.uid() returns uuid language sql stable as $$ select auth.uid() $$;
create function app_private.jwt_aal() returns text language sql stable as $$ select coalesce(auth.jwt() ->> 'aal','aal1') $$;
create function app_private.touch_updated_at() returns trigger language plpgsql as
$$ begin new.updated_at := now(); return new; end $$;

-- ---- tunables (read through cfg(); no deploy needed to change). Canonical list: ARCHITECTURE.md "Canonical parameters". ----
create table app_private.app_config (
  key text primary key, value jsonb not null, updated_at timestamptz not null default now());
create function app_private.cfg(p_key text) returns jsonb language sql stable as
$$ select value from app_private.app_config where key = p_key $$;

-- Test clock (D14). Honoured ONLY when BOTH hold: app_config 'runtime'.env = 'local' (written by the local seed, never by a migration)
-- AND the database GUC app.env = 'local' (set by the local-only script after `supabase db reset`, never in a hosted project).
-- Rule-bearing functions call app_private.clock() instead of now(); pgTAP uses: set local app.test_now = '2026-12-01 10:00+05:30';
-- Convention: columns that default to now() (created_at) are compared with now(); explicit business timestamps use clock().
-- SECURITY DEFINER so the INVOKER feed (nearby_jobs) can call it without any grant on app_config.
create function app_private.clock() returns timestamptz language sql stable security definer set search_path = app_private, pg_temp as $$
  select case when coalesce((select value ->> 'env' from app_private.app_config where key = 'runtime'), 'production') = 'local'
               and current_setting('app.env', true) = 'local'
               and nullif(current_setting('app.test_now', true), '') is not null
              then current_setting('app.test_now')::timestamptz
              else now() end $$;
grant execute on function app_private.clock() to authenticated;
