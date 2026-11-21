-- =====================================================================
-- FMW | ARCHITECTURE v0.3 | UNEXECUTED DESIGN DDL (never run)
-- Becomes supabase/migrations/20261121000500_cron_auth.sql
-- Cron secrets live in Vault (never in cron.job text). Locally: `supabase start` includes pg_cron, pg_net and vault; the push-kick job is a no-op
-- there until the push_fn_* secrets exist (the dispatcher is not needed for local work: read the notifications table in Studio).
-- v0.3: every cron body is a FUNCTION (testable with app.test_now, one failing job cannot roll back another); nightly split into separate entries;
--       the three missing nightly functions exist; handle_phone_confirmed fixed (enum cast, idempotent carry); auto-settle and rating-fold crons.
-- =====================================================================

-- ---------- auth-side triggers (M-17.4, M-18, M-20.5) ----------
-- Profile is created when the phone is CONFIRMED, not when GoTrue first inserts the unconfirmed user. Never reads raw_user_meta_data.
-- D1/N-10: 'banned'/'active' cast to the enum (a CASE of literals resolves to text); the reliability carry runs ONLY when the profile row was just created,
-- so repeated updates of phone_confirmed_at can never multiply it; it carries no-shows AND late cancels.
create function app_private.handle_phone_confirmed() returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_h bytea; v_ban boolean; v_new uuid; v_carry jsonb;
begin
  if new.phone_confirmed_at is null or new.phone is null then return new; end if;
  v_h := app_private.phone_hmac('+' || ltrim(new.phone, '+'));                                -- raises PEPPER_MISSING rather than hashing with NULL (D-4)
  v_ban := exists (select 1 from app_private.identity_flags where phone_hmac = v_h and kind in ('ban','minor_attempt') and (expires_at is null or expires_at > now()));
  insert into public.profiles(id, account_status) values (new.id, (case when v_ban then 'banned' else 'active' end)::account_status)
    on conflict (id) do nothing returning id into v_new;
  if v_new is not null then
    -- carry forward reliability history that survived a deleted account (aggregate counts only) so deletion + re-signup is not a reset (H-07)
    select carry into v_carry from app_private.identity_flags where phone_hmac = v_h and kind = 'reliability_carry' and (expires_at is null or expires_at > now());
    if v_carry is not null then
      insert into app_private.reliability_events(user_id, kind, event_at)
        select new.id, 'no_show'::reliability_event_kind, now() from generate_series(1, coalesce((v_carry ->> 'no_shows')::int, 0));
      insert into app_private.reliability_events(user_id, kind, event_at)
        select new.id, 'late_cancel'::reliability_event_kind, now() from generate_series(1, coalesce((v_carry ->> 'late_cancels')::int, 0));
      perform app_private.mark_dirty(new.id, 'seeker');
    end if;
  end if;
  return new;
end $$;
create trigger on_auth_user_confirmed after insert or update of phone_confirmed_at on auth.users
  for each row execute function app_private.handle_phone_confirmed();

-- Users must not change phone or email through the Auth API (a worker could swap the number an employer sees after the reveal).
-- Phone change = a future RPC with re-auth + identity-flag checks. N-23: NULL <-> '' email normalisation by GoTrue is not a change.
-- (VERIFY against the installed GoTrue: first-time phone confirmation sets phone from NULL, which is allowed here; any other GoTrue-initiated change
--  must be done inside a controlled hook that sets app.allow_identity_change = 'on'.)
create function app_private.block_identity_change() returns trigger language plpgsql as $$
begin
  if (new.phone is distinct from old.phone and old.phone is not null) or coalesce(new.email, '') <> coalesce(old.email, '') then
    if coalesce(current_setting('app.allow_identity_change', true), '') <> 'on' then raise exception 'IDENTITY_CHANGE_BLOCKED'; end if; end if;
  return new; end $$;
create trigger auth_block_identity_change before update of phone, email on auth.users for each row execute function app_private.block_identity_change();

-- ---------- cron target functions (SECURITY DEFINER, pinned search_path, not executable by clients) ----------
-- E-03: all three use absolute due times (`<= clock()`), so a delayed tick still fires exactly once. Backups never match (status = 'accepted' only).
create function app_private.cron_confirm_requests() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0;
begin
  for r in update public.applications a set confirmation_requested_at = app_private.clock() from public.jobs j
            where j.id = a.job_id and a.status = 'accepted' and a.confirm_prompt_due_at <= app_private.clock() and a.confirmation_requested_at is null and a.confirmed_at is null
              and j.status in ('open','filled') and j.moderation_status = 'clear' and j.start_at > app_private.clock()
            returning a.id, a.seeker_id, a.job_id loop
    perform app_private.enqueue_notification(r.seeker_id, 'confirm_attendance', jsonb_build_object('job_id', r.job_id, 'application_id', r.id), 'confirm:' || r.id);
    n := n + 1;
  end loop;
  return n;
end $$;

create function app_private.cron_unconfirmed_flags() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0; v_min int := (app_private.cfg('reminders') ->> 'flag_min_before_start_minutes')::int;
begin
  for r in update public.applications a set unconfirmed_flagged_at = app_private.clock() from public.jobs j
            where j.id = a.job_id and a.status = 'accepted' and a.unconfirmed_flag_due_at <= app_private.clock() and a.confirmation_requested_at is not null
              and a.confirmed_at is null and a.unconfirmed_flagged_at is null and j.status in ('open','filled') and j.start_at > app_private.clock() + make_interval(mins => v_min)
            returning a.id, a.job_id, j.employer_id,
                      exists (select 1 from public.applications b where b.job_id = a.job_id and b.status = 'backup') as has_backup loop
    perform app_private.enqueue_notification(r.employer_id, 'worker_unconfirmed', jsonb_build_object('job_id', r.job_id, 'application_id', r.id, 'has_backup', r.has_backup), 'unconf:' || r.id);
    n := n + 1;
  end loop;
  return n;
end $$;

create function app_private.cron_reminders() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0;
begin
  for r in update public.applications a set reminder_sent_at = app_private.clock() from public.jobs j
            where j.id = a.job_id and a.status = 'accepted' and a.reminder_due_at <= app_private.clock() and a.reminder_sent_at is null
              and j.status in ('open','filled') and j.start_at > app_private.clock()
            returning a.id, a.seeker_id, a.job_id loop
    perform app_private.enqueue_notification(r.seeker_id, 'job_reminder', jsonb_build_object('job_id', r.job_id, 'application_id', r.id), 'remind:' || r.id);
    n := n + 1;
  end loop;
  return n;
end $$;

-- D3 / D15 nudges: paid-tap reminder at completion + lifecycle.paid_reminder_days (3) for 7 more days; compensation reminder to the employer every 3 days while owed.
create function app_private.cron_payment_nudges() returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare v_days int := (app_private.cfg('lifecycle') ->> 'paid_reminder_days')::int; v_now timestamptz := app_private.clock();
begin
  perform app_private.enqueue_notification(a.seeker_id, 'paid_reminder', jsonb_build_object('job_id', a.job_id, 'application_id', a.id), 'paidrem:' || a.id)
    from public.applications a join public.jobs j on j.id = a.job_id
   where a.status = 'attended' and a.paid_confirmed_at is null and j.completed_at < v_now - make_interval(days => v_days) and j.completed_at > v_now - make_interval(days => v_days + 7);
  perform app_private.enqueue_notification(c.employer_id, 'compensation_reminder', jsonb_build_object('record_id', c.id),
         'comprem:' || c.id || ':' || (extract(epoch from v_now)::bigint / 259200))
    from public.compensation_records c where c.status = 'owed' and c.created_at < now() - interval '3 days';
end $$;

-- M-17.4: unconfirmed sign-ups older than 24 h (VERIFY: the migration role must be allowed to delete from auth.users on the installed stack).
create function app_private.purge_unconfirmed_users() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare n int;
begin
  delete from auth.users where phone_confirmed_at is null and created_at < now() - interval '24 hours';
  get diagnostics n = row_count; return n;
end $$;

-- Events crossing the 90-day decay line need a recompute even if nothing else touched the user (nightly; window is 2 days wide so a missed night is covered).
create function app_private.queue_decay_refresh() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare n int;
begin
  insert into app_private.reputation_dirty(user_id, role)
    select distinct user_id, 'seeker'::app_mode from app_private.reliability_events
     where not voided and event_at between app_private.clock() - interval '91 days' and app_private.clock() - interval '89 days' on conflict do nothing;
  get diagnostics n = row_count; return n;
end $$;

-- T14: recompute confirmed_count/backup_filled from applications for open/filled jobs and LOG every mismatch to audit_log (never auto-fix: a mismatch is a bug to find).
-- (cancelled/completed jobs: cancel_job zeroes the counters; completed jobs keep their confirmed_count by design.) Returns the number of mismatching jobs.
create function app_private.reconcile_counters() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0;
begin
  for r in select j.id, j.confirmed_count as cc, j.backup_filled as bf,
                  count(a.id) filter (where a.status = 'accepted') as cc2, count(a.id) filter (where a.status = 'backup') as bf2
             from public.jobs j left join public.applications a on a.job_id = j.id
            where j.status in ('open','filled') group by j.id
           having j.confirmed_count <> count(a.id) filter (where a.status = 'accepted') or j.backup_filled <> count(a.id) filter (where a.status = 'backup') loop
    insert into app_private.audit_log(actor_kind, action, target_type, target_id, details)
      values ('system', 'counter_mismatch', 'job', r.id::text, jsonb_build_object('stored_confirmed', r.cc, 'actual_confirmed', r.cc2, 'stored_backup', r.bf, 'actual_backup', r.bf2));
    n := n + 1;
  end loop;
  return n;
end $$;

-- Retention for SHORT-LIVED operational data only (ARCHITECTURE 6.4). The 24-month rules (blanking job text, ledger/incident/compensation aging, reports, consents,
-- audit_log) need counsel figures and the purge design: they are built in S7 (apply_retention is extended then, not replaced).
create function app_private.apply_retention() returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  delete from public.notifications where created_at < now() - interval '90 days';
  delete from app_private.rate_events where created_at < now() - interval '30 days';
  delete from app_private.sms_counters where window_start < now() - interval '30 days';
  delete from app_private.device_tokens where last_seen_at < now() - interval '60 days';
  delete from app_private.contact_reveals where created_at < now() - interval '12 months';
  delete from app_private.identity_flags where expires_at is not null and expires_at < now();
end $$;

-- Pings the account-purge Edge Function. Locally (no purge_fn_* secrets) it does nothing. The function derives its user list from the database, not from this call.
create function app_private.kick_account_purge() returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if not exists (select 1 from vault.decrypted_secrets where name = 'purge_fn_url') or not exists (select 1 from vault.decrypted_secrets where name = 'purge_fn_key') then return; end if;
  perform net.http_post(url := (select decrypted_secret from vault.decrypted_secrets where name = 'purge_fn_url'),
         headers := jsonb_build_object('Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'purge_fn_key')));
end $$;

-- ---------- scheduled jobs ----------
select cron.schedule('push-kick', '* * * * *', $$
  select net.http_post(url := (select decrypted_secret from vault.decrypted_secrets where name = 'push_fn_url'),
         headers := jsonb_build_object('Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'push_fn_key')))
  where exists (select 1 from public.notifications where push = 'pending' and push_next_at <= now())
    and exists (select 1 from vault.decrypted_secrets where name = 'push_fn_url') $$);

select cron.schedule('reputation-refresh', '* * * * *', $$ select app_private.refresh_dirty() $$);
select cron.schedule('confirm-request',    '* * * * *', $$ select app_private.cron_confirm_requests() $$);
select cron.schedule('unconfirmed-flag',   '* * * * *', $$ select app_private.cron_unconfirmed_flags() $$);
select cron.schedule('reminders',          '* * * * *', $$ select app_private.cron_reminders() $$);
select cron.schedule('backup-release',     '*/5 * * * *', $$ select app_private.release_unused_backups() $$);
select cron.schedule('job-lifecycle',      '*/10 * * * *', $$ select app_private.run_job_lifecycle() $$);          -- D11: +24h/+48h reminders, +72h auto-complete
select cron.schedule('fold-ratings',       '*/10 * * * *', $$ select app_private.fold_visible_ratings() $$);       -- D-9
select cron.schedule('payment-nudges',     '17 * * * *', $$ select app_private.cron_payment_nudges() $$);
select cron.schedule('comp-autosettle',    '27 * * * *', $$ select app_private.auto_settle_compensation() $$);    -- D17: 7-day auto-settle

-- Nightly from 03:00 IST (21:30 UTC), one entry per task so a failure in one cannot roll back the others (D-3).
select cron.schedule('nightly-trust',             '30 21 * * *', $$ select app_private.evaluate_employer_trust() $$);
select cron.schedule('nightly-reconcile',         '35 21 * * *', $$ select app_private.reconcile_counters() $$);
select cron.schedule('nightly-retention',         '40 21 * * *', $$ select app_private.apply_retention() $$);
select cron.schedule('nightly-purge-kick',        '45 21 * * *', $$ select app_private.kick_account_purge() $$);
select cron.schedule('nightly-unconfirmed-users', '50 21 * * *', $$ select app_private.purge_unconfirmed_users() $$);
select cron.schedule('nightly-decay-refresh',     '55 21 * * *', $$ select app_private.queue_decay_refresh() $$);

select app_private.grant_rpc_catalogue();
