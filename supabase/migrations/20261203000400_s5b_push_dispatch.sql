-- =====================================================================
-- FMW | Slice 5b-1 | part 4: the push dispatch layer and the push text (the Edge Function supabase/functions/push-dispatcher only sends what these return).
--   app_private.push_text(id, show_details, now)   the title and body of one notification (jsonb) or NULL when the type has no push
--   app_private.push_claim_batch(limit)            leases pending rows (FOR UPDATE SKIP LOCKED, 2 minute lease) and returns them with their tokens and both texts
--   app_private.push_complete(id, result, code)    sent | retry | failed | skipped; idempotent (a row that is no longer pending is left alone)
--   app_private.push_drop_token(token)             FCM said the token is dead
-- Backoff (real time, not the test clock, because it is infrastructure): after attempt 1..4 a retry waits 30 s, 2 min, 10 min, 1 h; the 5th failed attempt marks the row failed.
-- Nothing here is executable by a client role. The function reaches these through SUPABASE_DB_URL, not through PostgREST.
-- Text rules (D31 #6): never a phone, address, name or reason; job title (28 chars), place label and rupee amount only; any run of 6+ digits, "+91", "@" or the sealed
-- address text anywhere in the final text swaps it for the generic line of that type.
-- =====================================================================

create function app_private.push_shorten(p text, p_max integer) returns text language sql immutable set search_path = pg_catalog as $$
  select case when char_length(p) > p_max then left(p, p_max - 1) || '…' else p end $$;

create function app_private.push_time(p_ts timestamptz) returns text language sql stable set search_path = pg_catalog as $$
  select to_char(t, 'FMHH12') || case when extract(minute from t) <> 0 then to_char(t, ':MI') else '' end || ' ' || to_char(t, 'AM') from (select p_ts at time zone 'Asia/Kolkata' as t) x $$;

-- "Sat 9 AM", or "today 9 AM" when it is the same IST day as p_now. Never "in 3 hours": a push is read later.
create function app_private.push_when(p_ts timestamptz, p_now timestamptz) returns text language sql stable set search_path = pg_catalog, app_private as $$
  select case when (p_ts at time zone 'Asia/Kolkata')::date = (p_now at time zone 'Asia/Kolkata')::date then 'today '
              else to_char(p_ts at time zone 'Asia/Kolkata', 'Dy') || ' ' end || app_private.push_time(p_ts) $$;

create function app_private.push_day(p_day date, p_now timestamptz) returns text language sql stable set search_path = pg_catalog as $$
  select case when p_day = (p_now at time zone 'Asia/Kolkata')::date then 'today' when p_day = (p_now at time zone 'Asia/Kolkata')::date + 1 then 'tomorrow'
              else to_char(p_day, 'Dy DD Mon') end $$;

create function app_private.push_unsafe(p text, p_extra text[] default '{}') returns boolean language sql immutable set search_path = pg_catalog as $$
  select p ~ '(\d[ .\-]?){6,}' or position('+91' in p) > 0 or position('@' in p) > 0
      or exists (select 1 from unnest(p_extra) x where x is not null and char_length(x) >= 4 and position(lower(x) in lower(p)) > 0) $$;

create function app_private.push_text(p_id uuid, p_detail boolean, p_now timestamptz default now()) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare n public.notifications%rowtype; j public.jobs%rowtype; v_class text; v_chan text; v_t text; v_b text; v_gt constant text := 'Find My Work'; v_gb text;
        v_job text; v_place text; v_when text; v_time text; v_new boolean := false; v_conf boolean; v_amt int; v_cnt int; v_day date; v_rescue text; v_extra text[] := '{}'; v_hour int;
        v_has_job boolean; v_kind text; v_hint text; v_addr text;
begin
  select * into n from public.notifications where id = p_id;
  if not found or not app_private.push_wanted(n.type, n.payload) then return null; end if;
  v_class := case when n.type::text in ('employer_approved','employer_refused','employer_call_missed','hiring_paused') then 'account'
                  when n.type = 'confirm_attendance' and n.payload ->> 'kind' in ('prompt','nudge') then 'action' else 'plain' end;
  v_gb := case v_class when 'action' then 'Please answer a question about a job.' when 'account' then 'You have an update about your account.' else 'You have a new alert.' end;
  v_chan := case when n.type::text in ('application_accepted','application_rejected','application_backup','backup_promoted','worker_unaccepted','job_cancelled','compensation_paid_prompt') then 'bookings'
                 when n.type::text in ('confirm_attendance','job_reminder','mark_attendance_reminder') then 'reminders'
                 when n.type::text in ('application_received','application_withdrawn','worker_unconfirmed','job_auto_completed','compensation_received') then 'hiring' else 'account' end;
  v_hour := extract(hour from p_now at time zone 'Asia/Kolkata')::int;
  if v_chan = 'reminders' and (v_hour >= 22 or v_hour < 6) then v_chan := 'reminders_quiet'; end if;       -- night rule: sent at once, no sound, no heads-up

  v_t := v_gt; v_b := v_gb;
  if p_detail then
    begin
      v_kind := n.payload ->> 'kind';
      v_has_job := n.payload ? 'job_id' and n.payload ->> 'job_id' ~ '^[0-9a-f-]{36}$';
      if v_has_job then
        select * into j from public.jobs where id = (n.payload ->> 'job_id')::uuid;
        if found then
          v_job := app_private.push_shorten(j.title, 28); v_when := app_private.push_when(j.start_at, p_now); v_time := app_private.push_time(j.start_at);
          select app_private.push_shorten(ep.display_label, 24) into v_place from public.employer_profiles ep where ep.user_id = j.employer_id;
          v_new := app_private.employer_tier(j.employer_id) = 'new';
          select app_private.unseal(jp.address_hint_enc, coalesce(jp.key_id, 1)) into v_hint from app_private.job_private jp where jp.job_id = j.id;
          select app_private.unseal(ep2.address_text_enc, coalesce(ep2.key_id, 1)) into v_addr from app_private.employer_private ep2 where ep2.user_id = j.employer_id;
          v_extra := array[v_hint, v_addr];
        else v_has_job := false; end if;
      end if;
      v_conf := coalesce((select a.confirmed_at is not null from public.applications a where a.id = nullif(n.payload ->> 'application_id', '')::uuid), false);

      if n.type::text in ('application_received','application_accepted','application_rejected','application_withdrawn','application_backup','backup_promoted','confirm_attendance','worker_unconfirmed',
                          'worker_unaccepted','job_cancelled','job_reminder','job_held','job_removed','job_published','account_notice','mark_attendance_reminder','job_auto_completed',
                          'compensation_paid_prompt','compensation_received') and not v_has_job then
        v_t := v_gt; v_b := v_gb;
      else
        case n.type::text
          when 'application_received' then
            if coalesce((n.payload ->> 'n')::int, 1) > 1 then v_t := (n.payload ->> 'n') || ' new applicants'; v_b := v_job || ', ' || v_when || '. Tap to review.';
            else v_t := 'New applicant'; v_b := v_job || ', ' || v_when || '. Tap to review.'; end if;
          when 'application_accepted' then
            v_t := 'You are confirmed'; v_b := v_job || ', ' || v_when || '. ' || case when v_new and not v_conf then 'Tap to say you are coming.' else 'Tap to see the details.' end;
          when 'application_backup' then
            v_t := 'You are on standby';
            v_b := case when n.payload ->> 'reason' = 'unconfirmed_swap' then 'The employer is covering ' || v_job || ', ' || v_when || '. We will tell you if a spot opens.'
                        else v_job || ', ' || v_when || '. We will tell you if a spot opens.' end;
          when 'application_rejected' then v_t := 'Not selected'; v_b := v_job || ', ' || v_when || '.';
          when 'application_withdrawn' then v_t := 'A worker cancelled'; v_b := v_job || ', ' || v_when || '.';
          when 'backup_promoted' then
            v_t := 'A spot opened'; v_b := 'You are confirmed for ' || v_job || ', ' || v_when || '. ' || case when v_new and not v_conf then 'Tap to say you can come.' else 'Tap to answer.' end;
          when 'confirm_attendance' then
            if v_kind = 'prompt' then v_t := 'Still coming?'; v_b := v_job || ', ' || v_when || '. Tap to answer.';
            elsif v_kind = 'nudge' then v_t := 'Please answer: still coming?'; v_b := v_job || ', ' || v_when || '. Tap to answer.';
            elsif j.start_at - p_now < interval '3 hours' then v_t := 'Starting soon'; v_b := v_job || ' starts at ' || v_time || '. Tap to say you are coming.';
            else v_t := 'Job starts at ' || v_time; v_b := v_job || ' at ' || coalesce(v_place, 'the employer') || '. Tap to say you are coming.'; end if;
          when 'job_reminder' then
            v_t := 'Job starts at ' || v_time;
            v_b := v_job || ' at ' || coalesce(v_place, 'the employer') || '. ' || case when v_new and not v_conf then 'Tap to say you are coming.' else 'Tap for details.' end;
          when 'worker_unconfirmed' then
            v_t := 'A worker has not answered'; v_b := v_job || ', ' || v_when || '. ' || case when n.payload ->> 'has_backup' = 'true' then 'You can use a backup.' else 'You can call or remove them.' end;
          when 'job_cancelled', 'worker_unaccepted' then
            v_t := case when n.type = 'job_cancelled' then 'Job cancelled' else 'Removed from a job' end;
            v_amt := coalesce((n.payload ->> 'compensation_inr')::int, 0);
            select (r.payload ->> 'count')::int, (r.payload ->> 'day')::date into v_cnt, v_day from public.notifications r
             where r.user_id = n.user_id and r.dedupe_key = 'rescue:' || n.user_id || ':' || j.id;
            v_rescue := case when coalesce(v_cnt, 0) > 0 then case v_cnt when 1 then '1 job is' else v_cnt || ' jobs are' end || ' open ' || app_private.push_day(v_day, p_now) || ' near you.' end;
            v_b := coalesce(v_place, 'The employer') || case when n.type = 'job_cancelled' then ' cancelled ' else ' removed you from ' end || v_job || '.'
                   || case when coalesce((n.payload ->> 'under_review')::boolean, false) then ' We are checking this.'
                           when v_amt > 0 then ' Owed Rs ' || v_amt || ', paid directly by the employer.' else '' end
                   || case when v_rescue is not null then ' ' || v_rescue
                           when v_amt = 0 and not coalesce((n.payload ->> 'under_review')::boolean, false) then ' This does not affect your reliability.' else '' end;
          when 'job_held' then v_t := 'Your job is being checked'; v_b := v_job || '. We will review it soon.';
          when 'job_published', 'account_notice' then v_t := 'Your job is up'; v_b := 'Workers near you can see ' || v_job || ' now.';
          when 'job_removed' then v_t := 'Your job was removed'; v_b := v_job || ' did not meet our rules. Tap for details.';
          when 'mark_attendance_reminder' then
            if coalesce((n.payload ->> 'n')::int, 1) >= 2 then v_t := 'Mark attendance'; v_b := v_job || ' closes by itself tomorrow, with no ratings.';
            else v_t := 'Did everyone come?'; v_b := 'Mark attendance for ' || v_job || '. It closes by itself in 2 days.'; end if;
          when 'job_auto_completed' then v_t := 'Job closed'; v_b := v_job || ' was closed automatically. Attendance was not marked.';
          when 'compensation_paid_prompt' then
            select amount_inr into v_amt from public.compensation_records where id = nullif(n.payload ->> 'record_id', '')::uuid;
            v_t := 'Payment marked as paid'; v_b := v_job || case when v_amt is not null then ': Rs ' || v_amt else '' end || '. Tap to say you received it.';
          when 'compensation_received' then v_t := 'Payment marked received'; v_b := 'A worker marked your payment as received for ' || v_job || '.';
          when 'employer_approved' then
            if v_kind = 'recheck' then v_t := 'Your changes are approved'; v_b := 'You can post jobs again.'; else v_t := 'You are approved'; v_b := 'You can post jobs now.'; end if;
          when 'employer_refused' then
            if v_kind = 'recheck' then v_t := 'We could not approve your change'; v_b := 'Open the app to see your options. Your jobs stay as they are.';
            else v_t := 'We could not approve you'; v_b := 'Open the app to see what to fix.'; end if;
          when 'employer_call_missed' then v_t := 'We could not reach you'; v_b := 'We will try again. Open the app for details.';
          when 'hiring_paused' then v_t := 'Hiring is paused'; v_b := 'Your booked workers keep their contact. Open the app.';
          else v_t := v_gt; v_b := v_gb;
        end case;
      end if;
    exception when others then v_t := v_gt; v_b := v_gb;        -- a missing secret, a null piece: the generic line, never a half text
    end;
    v_t := left(v_t, 38); v_b := left(v_b, 120);
    if v_t is null or v_b is null or app_private.push_unsafe(v_t || ' ' || v_b, v_extra) then v_t := v_gt; v_b := v_gb; end if;
  end if;
  return jsonb_build_object('title', v_t, 'body', v_b, 'channel', v_chan, 'silent', v_chan = 'reminders_quiet',
                            'tag', coalesce(n.dedupe_key, n.id::text),
                            'data', jsonb_strip_nulls(jsonb_build_object('type', n.type, 'notification_id', n.id, 'job_id', case when n.payload ? 'job_id' then n.payload ->> 'job_id' end)));
end $$;

-- ---------- claim, complete, drop ----------
create function app_private.push_claim_batch(p_limit integer default 100) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; v_tokens jsonb; v_out jsonb := '[]'; v_full jsonb; v_hid jsonb; v_now timestamptz := now();
begin
  p_limit := least(greatest(coalesce(p_limit, 100), 1), 200);
  for r in
    with c as (select id from public.notifications where push = 'pending' and push_next_at <= now() order by push_next_at, created_at, id limit p_limit for update skip locked)
    update public.notifications n set push_next_at = now() + interval '2 minutes', push_attempts = least(n.push_attempts + 1, 100) from c where n.id = c.id
    returning n.id, n.user_id, n.type, n.push_attempts
  loop
    select coalesce(jsonb_agg(jsonb_build_object('token', t.token, 'show_details', t.show_details) order by t.last_seen_at desc, t.token), '[]') into v_tokens
      from (select * from app_private.device_tokens where user_id = r.user_id and last_seen_at > now() - interval '60 days' order by last_seen_at desc, token limit 5) t;
    if jsonb_array_length(v_tokens) = 0 then                                                        -- no phone registered: the row is the whole message
      update public.notifications set push = 'skipped', push_error_code = 'no_token' where id = r.id; continue; end if;
    v_full := app_private.push_text(r.id, true, v_now);
    if v_full is null then update public.notifications set push = 'skipped', push_error_code = 'no_template' where id = r.id; continue; end if;
    v_hid := app_private.push_text(r.id, false, v_now);
    v_out := v_out || jsonb_build_array(jsonb_build_object('id', r.id, 'type', r.type, 'attempt', r.push_attempts, 'tokens', v_tokens, 'full', v_full, 'hidden', v_hid));
  end loop;
  return v_out;
end $$;

create function app_private.push_complete(p_id uuid, p_result text, p_error text default null) returns boolean
language plpgsql security definer set search_path = public, pg_temp as $$
declare n public.notifications%rowtype; v_code text := nullif(left(regexp_replace(lower(coalesce(p_error, '')), '[^a-z0-9_]', '_', 'g'), 40), '');
begin
  if p_result is null or p_result not in ('sent', 'retry', 'failed', 'skipped') then raise exception 'INVALID_RESULT' using errcode = 'PT422'; end if;
  select * into n from public.notifications where id = p_id for update;
  if not found or n.push <> 'pending' then return false; end if;                                    -- already decided: a second run changes nothing
  if p_result = 'sent' then update public.notifications set push = 'sent', push_error_code = null where id = p_id;
  elsif p_result = 'skipped' then update public.notifications set push = 'skipped', push_error_code = v_code where id = p_id;
  elsif p_result = 'failed' or n.push_attempts >= 5 then update public.notifications set push = 'failed', push_error_code = v_code where id = p_id;
  else update public.notifications set push_error_code = v_code,
         push_next_at = now() + (array['30 seconds', '2 minutes', '10 minutes', '1 hour'])[least(greatest(n.push_attempts, 1), 4)]::interval where id = p_id;
  end if;
  return true;
end $$;

create function app_private.push_drop_token(p_token text) returns boolean
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  delete from app_private.device_tokens where token = p_token;
  return found;
end $$;

revoke execute on function app_private.push_shorten(text, integer), app_private.push_time(timestamptz), app_private.push_when(timestamptz, timestamptz), app_private.push_day(date, timestamptz),
  app_private.push_unsafe(text, text[]), app_private.push_text(uuid, boolean, timestamptz), app_private.push_claim_batch(integer), app_private.push_complete(uuid, text, text),
  app_private.push_drop_token(text) from public, anon, authenticated;

-- ---------- retention: push delivery details 30 days (D31 #8); the alert row itself stays 90 days (existing rule) ----------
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
  perform app_private.ensure_audit_partitions(3);
  perform app_private.drop_old_audit_partitions(24);
end $$;

select app_private.grant_rpc_catalogue();
