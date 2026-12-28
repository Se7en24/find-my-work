-- =====================================================================
-- FMW | The remaining low findings of the final security review (docs/handoff/security_review_slice7_final.md), D36. Expand-only.
--  L-2  the reliability record kept after a deletion keeps each event's date and lasts 24 months from the newest event; a returning number gets the events back
--       with their dates, and an employer's late cancels come back too (employer_incidents.job_id may now be null for such a carried event)
--  L-3  a purged employer's jobs keep only the area centre, not the exact point; apply_retention enforces the purge registry's retain_<n>_months rules
--  L-4  photos cannot be uploaded while they are switched off; removing photos fails loudly
--  L-5  a phone-only account cannot add a password (a stolen session would otherwise get a way back in without the SMS)
--  L-8  S7-07a the "job is being checked" notice goes out 10 to 60 minutes after the hold, not at the moment of the third report
--       S7-06d three credible reporters across one employer's jobs in 7 days put the job on the founder list
--       S7-08a backups move up after a block has handled every application; S7-08h report counts can use an index
--       Accepted, not changed: S7-08b (a ban of a very large employer is slow but bounded) and the block_user rate limit that a refused call rolls back.
-- =====================================================================
alter table app_private.employer_incidents alter column job_id drop not null;
alter table public.jobs add column report_hold_notified_at timestamptz;
create index reports_target_job_ix on public.reports (target_job_id) where target_job_id is not null;
create index reports_target_user_ix on public.reports (target_user_id) where target_user_id is not null;


-- L-3: rows kept after an erasure go when their registry period ends, counted from the erasure (deletion_ledger.purged_at). contact_reveals already go by their own date.
create function app_private.apply_registry_retention() returns integer language plpgsql security definer set search_path = public, pg_temp as $$
declare g record; n int := 0; c int; v_dirty record;
begin
  for g in select r.table_name t, r.column_name col, substring(r.rule from 'retain_([0-9]+)_months')::int m from app_private.purge_registry r
            where r.schema_name = 'public' and r.rule ~ '^retain_[0-9]+_months$' and r.table_name in ('consents', 'ratings', 'compensation_records', 'reports') order by 1, 2 loop
    if g.t = 'ratings' then          -- the living person's score is worked out again without the removed rating
      for v_dirty in execute format($q$select distinct case when x.%1$I = x.rater_id then x.ratee_id else x.rater_id end u,
                                            case when (x.%1$I = x.rater_id) = (x.direction = 'seeker_to_employer') then 'employer' else 'seeker' end r
                                       from public.ratings x join app_private.deletion_ledger l on l.user_id = x.%1$I
                                      where l.purged_at < now() - make_interval(months => %2$s)
                                        and not exists (select 1 from public.profiles pp where pp.id = l.user_id and pp.account_status <> 'deleted')$q$, g.col, g.m) loop
        perform app_private.mark_dirty(v_dirty.u, v_dirty.r::app_mode);
      end loop;
    end if;
    execute format($q$delete from public.%1$I x using app_private.deletion_ledger l where l.user_id = x.%2$I and l.purged_at < now() - make_interval(months => %3$s)
                     and not exists (select 1 from public.profiles pp where pp.id = l.user_id and pp.account_status <> 'deleted')%4$s$q$,
                   g.t, g.col, g.m, case g.t when 'compensation_records' then $c$ and x.status not in ('owed', 'employer_marked_paid', 'flagged_review')$c$
                                         when 'reports' then $c$ and x.status in ('actioned', 'dismissed')$c$ else '' end);
    get diagnostics c = row_count; n := n + c;
  end loop;
  return n;
end $$;
revoke execute on function app_private.apply_registry_retention() from public, anon, authenticated;

create or replace function app_private.purge_user(p_user uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare p public.profiles%rowtype; v_phone text; v_h bytea; v_ns int; v_lc int; v_el int; v_ev jsonb; v_emp jsonb; v_last timestamptz; v_rad int := (app_private.cfg('location') ->> 'approx_radius_m')::int;
begin
  select * into p from public.profiles where id = p_user for update;
  if not found or p.account_status = 'deleted' then return; end if;                                    -- idempotent
  if p.account_status not in ('pending_deletion', 'banned') then raise exception 'PURGE_NOT_DUE'; end if;
  if exists (select 1 from app_private.admin_roles r where r.user_id = p_user and r.revoked_at is null) then raise exception 'PURGE_ADMIN'; end if;
  if current_setting('app.replay', true) is distinct from 'on' and (app_private.owes_compensation(p_user) or app_private.has_open_reports(p_user)) then raise exception 'PURGE_HELD'; end if;       -- D34 #4 and #7
  perform set_config('app.purge', 'on', true);
  -- 1) what must survive, keyed by the phone hash: the history for 24 months, money still owed
  select phone into v_phone from auth.users where id = p_user;
  if v_phone is not null then
    v_h := app_private.phone_hmac('+' || ltrim(v_phone, '+'));
    if exists (select 1 from public.reports rp where rp.status = 'actioned' and (rp.target_user_id = p_user or rp.target_job_id in (select id from public.jobs where employer_id = p_user))) then
      insert into app_private.identity_flags(phone_hmac, kind, carry, expires_at) values (v_h, 'ban', '{}', now() + interval '24 months') on conflict (phone_hmac, kind) do nothing;   -- M-3: confirmed bad: the number cannot start clean for 24 months (an admin restore lifts it)
    end if;
    select count(*) filter (where kind = 'no_show' and not voided), count(*) filter (where kind = 'late_cancel' and not voided),
           coalesce(jsonb_agg(jsonb_build_object('kind', kind, 'at', event_at) order by event_at) filter (where kind in ('no_show', 'late_cancel') and not voided), '[]'),
           max(event_at) filter (where kind in ('no_show', 'late_cancel') and not voided)
      into v_ns, v_lc, v_ev, v_last from app_private.reliability_events where user_id = p_user;
    select count(*), coalesce(jsonb_agg(jsonb_build_object('kind', kind, 'tier', tier, 'hours_before', hours_before, 'at', created_at) order by created_at), '[]'),
           greatest(v_last, max(created_at))
      into v_el, v_emp, v_last from app_private.employer_incidents where employer_id = p_user and tier >= 1 and review_status in ('none', 'upheld');
    if v_ns + v_lc + v_el > 0 then
      -- L-2: each event keeps its date, and the record lasts 24 months from the newest event, so deleting again never makes old events fresh or the record longer
      insert into app_private.identity_flags(phone_hmac, kind, carry, expires_at) values (v_h, 'reliability_carry',
          jsonb_build_object('no_shows', v_ns, 'late_cancels', v_lc, 'employer_late_cancels', v_el, 'events', v_ev, 'employer_events', v_emp), v_last + interval '24 months')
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
  update public.jobs j set location_exposure = 'approx', public_radius_m = v_rad,
         public_location = coalesce((select a.centroid from public.areas a where a.id = j.area_id),
                                    (select a.centroid from public.areas a order by extensions.st_distance(a.centroid, j.public_location), a.id limit 1))
   where j.employer_id = p_user and j.location_exposure = 'exact';                           -- L-3: an exact shop point would still name the shop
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


create or replace function app_private.handle_phone_confirmed() returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_h bytea; v_ban boolean; v_new uuid; v_carry jsonb;
begin
  if new.phone_confirmed_at is null or new.phone is null then return new; end if;
  v_h := app_private.phone_hmac('+' || ltrim(new.phone, '+'));                                -- raises PEPPER_MISSING rather than hashing with NULL (D-4)
  v_ban := exists (select 1 from app_private.identity_flags where phone_hmac = v_h and kind in ('ban','minor_attempt') and (expires_at is null or expires_at > now()));
  insert into public.profiles(id, account_status) values (new.id, (case when v_ban then 'banned' else 'active' end)::account_status)
    on conflict (id) do nothing returning id into v_new;
  if v_new is not null and v_ban then update auth.users set banned_until = now() + interval '100 years' where id = new.id; end if;     -- a returning banned phone cannot hold a session
  if v_new is not null then
    -- carry forward reliability history that survived a deleted account (aggregate counts only) so deletion + re-signup is not a reset (H-07)
    select carry into v_carry from app_private.identity_flags where phone_hmac = v_h and kind = 'reliability_carry' and (expires_at is null or expires_at > now());
    if v_carry is not null then
      if jsonb_typeof(v_carry -> 'events') = 'array' then                                                                       -- L-2: the original dates
        insert into app_private.reliability_events(user_id, kind, event_at)
          select new.id, (e ->> 'kind')::reliability_event_kind, (e ->> 'at')::timestamptz from jsonb_array_elements(v_carry -> 'events') e where e ->> 'kind' in ('no_show', 'late_cancel');
      else                                                                                                                       -- a record written before dates were kept
        insert into app_private.reliability_events(user_id, kind, event_at)
          select new.id, 'no_show'::reliability_event_kind, now() from generate_series(1, coalesce((v_carry ->> 'no_shows')::int, 0));
        insert into app_private.reliability_events(user_id, kind, event_at)
          select new.id, 'late_cancel'::reliability_event_kind, now() from generate_series(1, coalesce((v_carry ->> 'late_cancels')::int, 0));
      end if;
      if jsonb_typeof(v_carry -> 'employer_events') = 'array' and jsonb_array_length(v_carry -> 'employer_events') > 0 then        -- L-2: an employer's late cancels come back too
        insert into app_private.employer_incidents(employer_id, job_id, kind, hours_before, tier, emergency_claimed, review_status, created_at)
          select new.id, null, e ->> 'kind', coalesce((e ->> 'hours_before')::numeric, 0), (e ->> 'tier')::smallint, false, 'none', (e ->> 'at')::timestamptz
            from jsonb_array_elements(v_carry -> 'employer_events') e where e ->> 'kind' in ('job_cancel', 'unaccept');
        perform app_private.mark_dirty(new.id, 'employer');
      end if;
      perform app_private.mark_dirty(new.id, 'seeker');
    end if;
  end if;
  return new;
end $$;


create or replace function app_private.apply_retention() returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  delete from public.notifications where created_at < now() - interval '90 days';
  update public.notifications set push_error_code = null, push_attempts = 0 where created_at < now() - interval '30 days' and (push_error_code is not null or push_attempts <> 0);
  delete from app_private.rate_events where created_at < now() - interval '30 days';
  delete from app_private.sms_counters where window_start < now() - interval '30 days';
  delete from app_private.device_tokens where last_seen_at < now() - interval '60 days';
  delete from app_private.contact_reveals where created_at < now() - interval '12 months';
  delete from app_private.identity_flags where expires_at is not null and expires_at < now();
  delete from app_private.rescue_windows where expires_at < now();
  delete from app_private.job_private jp using public.jobs j
   where j.id = jp.job_id
     and ((j.status = 'completed' and j.end_at < now() - interval '7 days') or (j.status = 'cancelled' and coalesce(j.cancelled_at, j.end_at) < now() - interval '7 days'))
     and not exists (select 1 from public.applications a where a.job_id = j.id and a.disputed_at is not null and a.dispute_resolved_at is null)
     and not exists (select 1 from public.compensation_records c where c.job_id = j.id and c.status in ('owed','employer_marked_paid','flagged_review'));
  update public.reports set details = null, resolution_note = null
   where resolved_at is not null and resolved_at < now() - interval '90 days' and (details is not null or resolution_note is not null);
  update public.applications a set message = null from public.jobs j
   where j.id = a.job_id and a.message is not null and a.status in ('rejected','withdrawn','released','job_cancelled','attended','no_show')
     and a.updated_at < now() - interval '30 days' and j.end_at < now() - interval '30 days';
  delete from app_private.cancel_reasons c using public.jobs j where j.id = c.job_id and j.end_at < app_private.clock() - make_interval(days => 180);
  delete from app_private.cancel_reasons c using public.profiles p where p.id = c.worker_id and p.account_status = 'deleted';
  delete from app_private.removal_reasons c using public.jobs j where j.id = c.job_id and j.end_at < app_private.clock() - make_interval(days => 180);
  perform app_private.apply_registry_retention();                                                       -- L-3
  perform app_private.ensure_audit_partitions(3);
  perform app_private.drop_old_audit_partitions(24);
end $$;


create or replace function app_private.remove_user_photos(p_user uuid) returns integer language plpgsql security definer set search_path = public, pg_temp as $$
declare n int := 0;
begin
  update public.profiles set photo_path = null where id = p_user and photo_path is not null;
  perform set_config('storage.allow_delete_query', 'true', true);
  -- L-4: a failure stops the caller (the purge records purge_failed and tries again) instead of reporting success. Removing the rows does not remove the stored
  -- files: before photos are switched on, this must call the Storage API (docs/handoff/security_review_slice7_final.md L-4).
  delete from storage.objects where bucket_id in ('avatars', 'job-photos') and (storage.foldername(name))[1] = p_user::text;
  get diagnostics n = row_count;
  return n;
end $$;


-- L-4: uploads only when photos are switched on (features.seeker_photos for avatars, features.job_photos for job photos; both off in the pilot).
-- The check sits in storage_quota_ok, which the upload policy already calls (a new helper callable by users would break CI gate 6).
create or replace function app_private.storage_quota_ok(p_bucket text, p_folder text) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((app_private.cfg('features') ->> case p_bucket when 'avatars' then 'seeker_photos' else 'job_photos' end)::boolean, false)
     and (select count(*) from storage.objects o where o.bucket_id = p_bucket and (storage.foldername(o.name))[1] = p_folder)
         < case p_bucket when 'avatars' then 5 else 30 end $$;

-- L-5: a phone-only account has no password; adding one would give a stolen session a way back in without the SMS. Email accounts (the admins) are not touched.
create function app_private.block_password_on_phone_account() returns trigger language plpgsql as $$
begin
  if coalesce(old.email, '') = '' and new.encrypted_password is distinct from old.encrypted_password and coalesce(new.encrypted_password, '') <> ''
     and coalesce(current_setting('app.allow_identity_change', true), '') <> 'on' then
    raise exception 'IDENTITY_CHANGE_BLOCKED';
  end if;
  return new;
end $$;
create trigger auth_block_phone_password before update of encrypted_password on auth.users for each row execute function app_private.block_password_on_phone_account();

create or replace function public.report_content(p_target_type text, p_target_id uuid, p_reason text, p_details text default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_enum report_reason; v_job public.jobs%rowtype; v_reach boolean := false; v_counted boolean := false; v_id uuid; v_n int; v_c jsonb := app_private.cfg('safety') -> 'report';
        v_det text; v_est boolean; v_week int; v_worker boolean := false; v_spread int;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_target_type is null or p_target_type not in ('job', 'user') or p_target_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  if p_reason is null or p_reason not in ('scam', 'fee_asked', 'inappropriate', 'underage', 'unpaid', 'other') then raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  perform app_private.rate_limit(v_uid, 'report', coalesce((app_private.cfg('limits') ->> 'report_per_day')::int, 10), interval '1 day');
  v_det := app_private.scrub_report_text(p_details);
  if p_target_type = 'job' then
    select * into v_job from public.jobs where id = p_target_id;                      -- the job row first (lock order); a missing job answers like any other
    v_reach := found and v_job.employer_id <> v_uid and (exists (select 1 from public.applications a where a.job_id = v_job.id and a.seeker_id = v_uid) or app_private.job_visible_to_seeker(v_job));
    v_worker := v_reach and exists (select 1 from public.applications a where a.job_id = v_job.id and a.seeker_id = v_uid and a.status in ('accepted', 'attended', 'no_show'));
  else
    v_reach := p_target_id <> v_uid and exists (select 1 from public.applications a join public.jobs j on j.id = a.job_id
                  where (a.seeker_id = v_uid and j.employer_id = p_target_id) or (j.employer_id = v_uid and a.seeker_id = p_target_id));
    v_worker := v_reach and exists (select 1 from public.applications a join public.jobs j on j.id = a.job_id
                  where a.seeker_id = v_uid and j.employer_id = p_target_id and a.status in ('accepted', 'attended', 'no_show'));
  end if;
  if not v_reach then return jsonb_build_object('ok', true); end if;
  if p_target_type = 'job' then select * into v_job from public.jobs where id = v_job.id for update; end if;           -- the lock only once the job is reachable (no timing tell for other ids)
  v_enum := case p_reason when 'scam' then 'scam_or_fee' when 'fee_asked' then 'scam_or_fee' when 'inappropriate' then 'harassment' when 'underage' then 'underage'
                          when 'unpaid' then case when v_worker then 'no_show_or_nonpayment' else 'other' end else 'other' end;
  v_counted := p_target_type = 'job' and app_private.credible_reporter(v_uid, v_job.id);
  if p_target_type = 'job' then
    insert into public.reports(reporter_id, target_type, target_job_id, reason, details, counts_toward_hold) values (v_uid, 'job', v_job.id, v_enum, v_det, v_counted)
      on conflict (reporter_id, target_job_id) where target_job_id is not null do nothing returning id into v_id;
  else
    insert into public.reports(reporter_id, target_type, target_user_id, reason, details, counts_toward_hold) values (v_uid, 'user', p_target_id, v_enum, v_det, false)
      on conflict (reporter_id, target_user_id) where target_user_id is not null do nothing returning id into v_id;
  end if;
  if v_id is null then return jsonb_build_object('ok', true); end if;                           -- a repeat: same answer, nothing stored
  if v_counted and v_job.report_held_at is null and v_job.status in ('open', 'filled') and v_job.start_at > app_private.clock() then
    select count(distinct r.reporter_id) into v_n from public.reports r where r.target_job_id = v_job.id and r.counts_toward_hold and r.status in ('open', 'reviewing')
       and (v_job.report_hold_released_at is null or r.created_at > v_job.report_hold_released_at);
    if v_n >= (v_c ->> 'hold_reporters')::int then
      v_est := coalesce((select ep.jobs_completed >= (v_c ->> 'established_jobs')::int from public.employer_profiles ep where ep.user_id = v_job.employer_id), false);
      perform pg_advisory_xact_lock(hashtextextended('rhold:' || v_job.employer_id::text, 0));                            -- two jobs of one employer cannot both slip under the cap
      -- the cap counts only holds an admin later dismissed (false alarms); a hold that stands is no reason to stop holding a repeat offender
      select count(*) into v_week from app_private.audit_log h where h.action = 'report_auto_hold' and h.details ->> 'employer' = v_job.employer_id::text and h.created_at > now() - interval '7 days'
         and exists (select 1 from app_private.audit_log l where l.action = 'report_release' and l.target_id = h.target_id and l.created_at >= h.created_at);
      if v_est or v_week >= (v_c ->> 'weekly_hold_cap')::int then
        if v_job.report_ping_at is null then                                                       -- the founder list, no hold
          update public.jobs set report_ping_at = now() where id = v_job.id;
          insert into app_private.audit_log(actor_kind, action, target_type, target_id, details) values ('system', 'report_founder_ping', 'job', v_job.id::text,
            jsonb_build_object('employer', v_job.employer_id, 'why', case when v_est then 'established' else 'weekly_cap' end));
        end if;
      else
        update public.jobs set report_held_at = now() where id = v_job.id;
        insert into app_private.audit_log(actor_kind, action, target_type, target_id, details) values ('system', 'report_auto_hold', 'job', v_job.id::text, jsonb_build_object('employer', v_job.employer_id));
      end if;
    end if;
    -- S7-06d: reports spread over several jobs of one employer. Three different credible reporters in 7 days put the job on the founder list (no hold).
    select * into v_job from public.jobs where id = v_job.id;
    if v_job.report_held_at is null and v_job.report_ping_at is null then
      select count(distinct r.reporter_id) into v_spread from public.reports r join public.jobs x on x.id = r.target_job_id      -- jobs already in front of the founder do not count again
       where x.employer_id = v_job.employer_id and r.counts_toward_hold and r.status in ('open', 'reviewing') and r.created_at > now() - interval '7 days'
         and x.report_held_at is null and x.report_ping_at is null and x.report_actioned_at is null;
      if v_spread >= (v_c ->> 'hold_reporters')::int then
        update public.jobs set report_ping_at = now() where id = v_job.id;
        insert into app_private.audit_log(actor_kind, action, target_type, target_id, details) values ('system', 'report_founder_ping', 'job', v_job.id::text,
          jsonb_build_object('employer', v_job.employer_id, 'why', 'employer_spread'));
      end if;
    end if;
  end if;
  return jsonb_build_object('ok', true);
end $$;


-- S7-07a: the notice to the employer, 10 to 60 minutes after the hold (fixed per job, so it cannot be timed by reporting again)
create function app_private.cron_report_hold_notices() returns integer language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0;
begin
  for r in select id, employer_id, report_held_at from public.jobs
            where report_held_at is not null and (report_hold_notified_at is null or report_hold_notified_at < report_held_at)
              and now() >= report_held_at + make_interval(mins => 10 + (abs(hashtext(id::text)) % 51))
            order by id for update skip locked loop
    perform app_private.enqueue_notification(r.employer_id, 'job_held', jsonb_build_object('job_id', r.id), 'rhold:' || r.id || ':' || extract(epoch from r.report_held_at)::bigint);
    update public.jobs set report_hold_notified_at = now() where id = r.id;
    n := n + 1;
  end loop;
  return n;
end $$;
revoke execute on function app_private.cron_report_hold_notices() from public, anon, authenticated;
select cron.schedule('report-hold-notices', '*/5 * * * *', $$ select app_private.cron_report_hold_notices() $$);

create or replace function app_private.cancel_pair_applications(p_blocker uuid, p_blocked uuid) returns integer
language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; a public.applications%rowtype; j public.jobs%rowtype; v_n int := 0; v_keys text[] := array['']::text[]; v_freed boolean; v_by_worker boolean; v_promoted uuid; v_now timestamptz := app_private.clock();
        v_hours numeric; v_tier int; v_amt int; v_cfg jsonb := app_private.cfg('cancel_tiers'); v_rel jsonb := app_private.cfg('reliability'); v_kind text; v_free boolean; v_freed_jobs uuid[] := '{}'; v_fj uuid;
begin
  -- every job of the pair is locked first, in id order, before any application is touched
  perform 1 from public.jobs x where x.id in (select x2.id from public.applications ap join public.jobs x2 on x2.id = ap.job_id
            where ((ap.seeker_id = p_blocker and x2.employer_id = p_blocked) or (ap.seeker_id = p_blocked and x2.employer_id = p_blocker)) and ap.status in ('pending', 'backup', 'accepted')) order by x.id for update;
  for r in select distinct x.id job_id from public.applications ap join public.jobs x on x.id = ap.job_id
            where ((ap.seeker_id = p_blocker and x.employer_id = p_blocked) or (ap.seeker_id = p_blocked and x.employer_id = p_blocker)) and ap.status in ('pending', 'backup', 'accepted') and x.start_at > v_now order by 1 loop     -- D34 #1: a job that has started is never touched by a block
    select * into j from public.jobs where id = r.job_id for update;
    v_freed := false;
    for a in select * from public.applications ap where ap.job_id = j.id and ap.seeker_id in (p_blocker, p_blocked) and ap.seeker_id <> j.employer_id and ap.status in ('pending', 'backup', 'accepted') order by ap.id for update loop
      v_by_worker := a.seeker_id = p_blocker; v_tier := 0; v_amt := 0;
      if a.status = 'accepted' then
        if v_by_worker then                                         -- a worker leaving: the booking ends for good (decision_reason worker_blocked: no re-apply after an unblock)
          v_kind := case when j.start_at - v_now < make_interval(hours => (v_rel ->> 'late_cancel_hours')::int) then 'late' else 'early' end;       -- D34 #2: the same early / late event as withdraw_application
          v_free := greatest(coalesce(a.promoted_at, '-infinity'), coalesce(a.decided_at, '-infinity')) > v_now - make_interval(hours => (v_rel ->> 'free_withdraw_hours')::int);
          update public.applications set status = 'withdrawn', accepted_period = null, decided_at = v_now, decision_reason = 'worker_blocked', cancel_kind = case when v_free then null else v_kind end where id = a.id;
          if not v_free then perform app_private.record_reliability_event(a.seeker_id, a.id, j.id, (v_kind || '_cancel')::reliability_event_kind); end if;
        else                                                        -- an employer removing a confirmed worker: the normal D15 tier, incident and compensation (D33 #9); the block itself stays instant and silent
          v_hours := extract(epoch from (j.start_at - v_now)) / 3600.0; v_tier := app_private.cancel_tier(v_hours);
          update public.applications set status = 'job_cancelled', accepted_period = null, decided_at = v_now where id = a.id;
          if v_tier > 0 then
            insert into app_private.employer_incidents(employer_id, job_id, application_id, kind, hours_before, tier, emergency_claimed, review_status, created_at)
              values (p_blocker, j.id, a.id, 'unaccept', round(v_hours, 2), v_tier, false, 'none', v_now);
            if v_tier >= 2 and coalesce((v_cfg ->> 'unaccept_compensation')::boolean, false) then
              v_amt := app_private.comp_amount(j, v_tier);
              insert into public.compensation_records(job_id, application_id, employer_id, worker_id, tier, amount_inr, status, created_at) values (j.id, a.id, p_blocker, a.seeker_id, v_tier, v_amt, 'owed', v_now);
            end if;
            if j.start_at > v_now then perform app_private.start_rescue(a.seeker_id, j.id, j.start_at); end if;
            perform app_private.mark_dirty(p_blocker, 'employer');
          end if;
        end if;
        update public.jobs set confirmed_count = confirmed_count - 1 where id = j.id; v_freed := true;
      elsif a.status = 'backup' then
        update public.applications set status = (case when v_by_worker then 'withdrawn' else 'job_cancelled' end)::application_status, decided_at = v_now,
               decision_reason = case when v_by_worker then 'worker_blocked' else decision_reason end where id = a.id;
        update public.jobs set backup_filled = backup_filled - 1 where id = j.id;
      else
        update public.applications set status = (case when v_by_worker then 'withdrawn' else 'rejected' end)::application_status,
               decision_reason = case when v_by_worker then 'worker_blocked' else 'job_closed' end, decided_at = v_now where id = a.id;
      end if;
      v_n := v_n + 1;
      v_keys := v_keys || ('jc:' || a.id) || ('wd:' || a.id);
      if v_by_worker then
        if a.status = 'accepted' then perform app_private.enqueue_notification(j.employer_id, 'application_withdrawn', jsonb_build_object('job_id', j.id, 'application_id', a.id), 'wd:' || a.id); end if;
      else   -- the ordinary words of an employer cancel; with the amount when money is owed
        perform app_private.enqueue_notification(a.seeker_id, 'job_cancelled', jsonb_build_object('job_id', j.id, 'tier', v_tier, 'compensation_inr', v_amt, 'under_review', false), 'jc:' || a.id);
      end if;
    end loop;
    if v_freed then v_freed_jobs := v_freed_jobs || j.id; end if;
  end loop;
  -- S7-08a: backups move up only after every application of the pair is done, so no other worker's rows are locked in the middle of the pair's
  foreach v_fj in array v_freed_jobs loop
    v_promoted := app_private.promote_next_backup(v_fj);
    update public.jobs set status = 'open', filled_at = null where id = v_fj and status = 'filled' and confirmed_count < needed_count;
  end loop;
  -- alerts last: only chatter about the other person's jobs or applications goes; money, dispute, rating and report rows stay, and so do the notices written just now
  delete from public.notifications n where n.read_at is null and (n.dedupe_key is null or n.dedupe_key <> all (v_keys))
    and n.type::text in ('application_received', 'application_accepted', 'application_rejected', 'application_backup', 'application_withdrawn', 'backup_promoted', 'backup_released', 'confirm_attendance',
                         'job_reminder', 'worker_unconfirmed', 'job_published', 'job_held', 'mark_attendance_reminder') and (
    (n.user_id in (p_blocker, p_blocked) and n.payload ->> 'job_id' in (select x.id::text from public.jobs x where x.employer_id = (case when n.user_id = p_blocker then p_blocked else p_blocker end)))
    or (n.user_id in (p_blocker, p_blocked) and n.payload ->> 'application_id' in (select ap.id::text from public.applications ap join public.jobs x on x.id = ap.job_id
          where (ap.seeker_id = p_blocker and x.employer_id = p_blocked) or (ap.seeker_id = p_blocked and x.employer_id = p_blocker))));
  return v_n;
end $$;


create or replace function public.admin_list_reports(p_limit integer default 50, p_cursor text default null, p_status text default 'open', p_filter text default null) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_items jsonb; v_next text; v_open boolean; v_pri int; v_at timestamptz; v_id uuid; v_now timestamptz := now();
begin
  if p_limit is null or p_limit not between 1 and 100 then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  if p_status is null or p_status not in ('open', 'resolved') then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'status'; end if;
  if p_filter is not null and p_filter not in ('underage', 'ping', 'held') then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'filter'; end if;
  v_open := p_status = 'open';
  if p_cursor is not null then
    if p_cursor !~ '^[012]\|[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{6}Z\|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end if;
    v_pri := split_part(p_cursor, '|', 1)::int; v_at := split_part(p_cursor, '|', 2)::timestamptz; v_id := split_part(p_cursor, '|', 3)::uuid;
  end if;
  with b as (
    select r.*, case when v_open and r.reason = 'underage' and (r.target_type = 'user' or (select count(distinct y.reporter_id) from public.reports y where y.target_job_id = r.target_job_id and y.reason = 'underage' and y.status in ('open', 'reviewing')) >= 2) then 0
                                      when v_open and j.report_ping_at is not null and j.report_held_at is null then 1 else 2 end pri, coalesce(r.resolved_at, r.created_at) sk, j.title jtitle, j.employer_id jemp, j.status jstatus, j.moderation_status jmod, (j.report_actioned_at is not null) jactioned, j.report_held_at, j.report_ping_at
      from public.reports r left join public.jobs j on j.id = r.target_job_id
     where ((v_open and r.status in ('open', 'reviewing')) or (not v_open and r.status in ('actioned', 'dismissed')))
       and (p_filter is null or (p_filter = 'underage' and r.reason = 'underage') or (p_filter = 'ping' and j.report_ping_at is not null) or (p_filter = 'held' and j.report_held_at is not null))),
  r as (select b.*, row_number() over (order by (case when v_open then b.pri end) asc nulls last, (case when v_open then b.sk end) asc nulls last, (case when v_open then b.id end) asc nulls last,
                                                (case when not v_open then b.sk end) desc nulls last, (case when not v_open then b.id end) desc nulls last) rn
          from b where p_cursor is null or (case when v_open then (b.pri, b.sk, b.id) > (v_pri, v_at, v_id) else (b.sk, b.id) < (v_at, v_id) end)),
  s as (select * from r where r.rn <= p_limit + 1)
  select coalesce(jsonb_agg(jsonb_build_object('report_id', s.id, 'target_type', s.target_type, 'target_id', coalesce(s.target_job_id, s.target_user_id),
           'target_label', case when s.target_type = 'job' then s.jtitle else coalesce((select e.display_label from public.employer_profiles e where e.user_id = s.target_user_id),
                                    app_private.applicant_display_name((select p.display_name from public.profiles p where p.id = s.target_user_id)), 'Former user') end,
           'employer_name', (select e.display_label from public.employer_profiles e where e.user_id = s.jemp), 'job_status', s.jstatus, 'employer_id', s.jemp, 'hiring_paused', case when s.jemp is not null then app_private.hiring_paused(s.jemp) end,
           'job_removed', coalesce(s.jmod::text = 'removed', false), 'job_removable', coalesce(s.jmod::text = 'clear' and s.jstatus in ('open', 'filled'), false), 'job_actioned', coalesce(s.jactioned, false),
           'reason', s.reason, 'underage', s.reason = 'underage', 'counted', s.counts_toward_hold,
           'open_reports_on_target', (select count(*) from public.reports x where x.status in ('open', 'reviewing') and (case when s.target_job_id is not null then x.target_job_id = s.target_job_id else x.target_user_id = s.target_user_id and x.target_job_id is null end)),
           'counted_reporters', (select count(distinct x.reporter_id) from public.reports x where x.status in ('open', 'reviewing') and x.counts_toward_hold and x.target_job_id = s.target_job_id and s.target_job_id is not null),
           'reporter_ref', app_private.report_ref(s.reporter_id), 'details', s.details, 'created_at', s.created_at, 'age_hours', round(extract(epoch from (v_now - s.created_at)) / 3600.0, 1),
           'status', s.status, 'outcome', case when s.status in ('actioned', 'dismissed') then s.status end, 'resolved_at', s.resolved_at, 'resolution_code', s.resolution_note,
           'job_held_by_reports', s.report_held_at is not null, 'founder_ping', s.report_ping_at is not null and s.report_held_at is null) order by s.rn) filter (where s.rn <= p_limit), '[]'),
         (select (case when v_open then l.pri else 0 end) || '|' || to_char(l.sk at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') || '|' || l.id from s l where l.rn = p_limit and exists (select 1 from s n where n.rn = p_limit + 1))
    into v_items, v_next from s;
  return jsonb_build_object('ok', true, 'items', v_items, 'next_cursor', v_next,
    'open_count', (select count(*) from public.reports where status in ('open', 'reviewing')),
    'underage_open', (select count(*) from public.reports where status in ('open', 'reviewing') and reason = 'underage'),
    'ping_count', (select count(*) from public.jobs where report_ping_at is not null and report_held_at is null and status in ('open', 'filled')));
end $$;


select app_private.grant_rpc_catalogue();
