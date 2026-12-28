-- =====================================================================
-- FMW | Slice 6 round 1 part 4: push and rows (D32 #5). Pushed: the paid question, the paid reminder (and its one repeat), the day-5 rate nudge (plain text, no names or amounts).
-- Row only: the rate prompt at completion, rating revealed, applications paused, dispute opened, dispute resolved. rate_until is a new payload key (allow-list in part 2).
-- =====================================================================
create or replace function app_private.push_wanted(p_type notification_type, p_payload jsonb) returns boolean
language sql immutable set search_path = pg_catalog as $$
  select case
    when p_type::text = any (array['application_received','application_accepted','application_rejected','application_withdrawn','application_backup','backup_promoted',
                                   'confirm_attendance','worker_unconfirmed','worker_unaccepted','job_cancelled','job_reminder','job_held','job_removed','job_published',
                                   'mark_attendance_reminder','job_auto_completed','compensation_paid_prompt','employer_approved','employer_refused','employer_call_missed',
                                   'hiring_paused','paid_prompt','paid_reminder']) then true
    when p_type = 'rate_prompt' then coalesce(p_payload ->> 'kind', '') = 'nudge'
    when p_type = 'compensation_received' then coalesce(p_payload ->> 'auto', 'false') <> 'true'
    when p_type = 'account_notice' then coalesce(p_payload ->> 'event', '') = 'job_approved'
    else false end $$;

create or replace function app_private.notification_space(p_user uuid, p_type notification_type, p_payload jsonb) returns text
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_emp uuid; v_sp text;
begin
  if p_type::text = any (array['employer_waiting','employer_approved','employer_refused','employer_call_missed','hiring_paused','hiring_resumed','application_received','application_withdrawn',
                               'worker_unconfirmed','mark_attendance_reminder','job_auto_completed','job_held','job_removed','job_published','compensation_reminder']) then return 'employer'; end if;
  if p_type::text = any (array['application_accepted','application_rejected','application_backup','backup_promoted','backup_released','confirm_attendance','worker_unaccepted',
                               'job_cancelled','job_reminder','same_day_rescue','paid_prompt','paid_reminder','compensation_owed','compensation_paid_prompt','saved_search_match','dispute_resolved',
                               'applications_paused']) then return 'seeker'; end if;
  -- shared types: decided by who the user is on the job or the money record
  if p_payload ? 'job_id' and p_payload ->> 'job_id' ~ '^[0-9a-f-]{36}$' then
    select employer_id into v_emp from public.jobs where id = (p_payload ->> 'job_id')::uuid;
    if found then return case when v_emp = p_user then 'employer' else 'seeker' end; end if;
  end if;
  if p_payload ? 'record_id' and p_payload ->> 'record_id' ~ '^[0-9a-f-]{36}$' then
    select case when worker_id = p_user then 'seeker' else 'employer' end into v_sp from public.compensation_records where id = (p_payload ->> 'record_id')::uuid;
    if found then return v_sp; end if;
  end if;
  if p_payload ? 'application_id' and p_payload ->> 'application_id' ~ '^[0-9a-f-]{36}$' then
    select case when j.employer_id = p_user then 'employer' else 'seeker' end into v_sp
      from public.applications a join public.jobs j on j.id = a.job_id where a.id = (p_payload ->> 'application_id')::uuid;
    if found then return v_sp; end if;
  end if;
  return 'seeker';
end $$;

create or replace function app_private.push_text(p_id uuid, p_detail boolean, p_now timestamptz default now()) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare n public.notifications%rowtype; j public.jobs%rowtype; v_class text; v_chan text; v_t text; v_b text; v_gt constant text := 'Find My Work'; v_gb text;
        v_job text; v_place text; v_when text; v_time text; v_new boolean := false; v_conf boolean; v_amt int; v_cnt int; v_day date; v_rescue text; v_extra text[] := '{}'; v_hour int;
        v_has_job boolean; v_kind text; v_hint text; v_addr text;
begin
  select * into n from public.notifications where id = p_id;
  if not found or not app_private.push_wanted(n.type, n.payload) then return null; end if;
  v_class := case when n.type::text in ('employer_approved','employer_refused','employer_call_missed','hiring_paused') then 'account'
                  when n.type = 'confirm_attendance' and n.payload ->> 'kind' in ('prompt','nudge','remind') then 'action' else 'plain' end;
  v_gb := case v_class when 'action' then 'Please answer a question about a job.' when 'account' then 'You have an update about your account.' else 'You have a new alert.' end;
  v_chan := case when n.type::text in ('application_accepted','application_rejected','application_backup','backup_promoted','worker_unaccepted','job_cancelled','compensation_paid_prompt') then 'bookings'
                 when n.type::text in ('confirm_attendance','job_reminder','mark_attendance_reminder','paid_prompt','paid_reminder','rate_prompt') then 'reminders'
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
                          'compensation_paid_prompt','compensation_received','paid_prompt','paid_reminder','rate_prompt') and not v_has_job then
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
            elsif v_kind = 'remind' then v_t := coalesce(v_place, 'The employer') || ' is waiting'; v_b := 'Tap to say you are coming to ' || v_job || '.';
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
          when 'paid_prompt' then
            v_t := 'Did ' || coalesce(app_private.push_shorten(v_place, 17), 'they') || ' pay you?'; v_b := v_job || '. Tap to answer.';
          when 'paid_reminder' then
            if v_kind = 'repeat' then v_t := 'Have you been paid yet?'; v_b := v_job || '. Tap to update your answer.'; else v_t := 'Were you paid?'; v_b := v_job || '. Tap to answer.'; end if;
          when 'rate_prompt' then
            v_t := case when n.space = 'employer' then 'Rate your workers' else 'Rate ' || coalesce(v_place, 'the job') end;
            v_b := v_job || '. Rating closes ' || to_char((n.payload ->> 'rate_until')::timestamptz at time zone 'Asia/Kolkata', 'Dy DD Mon') || '.';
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

select app_private.grant_rpc_catalogue();
