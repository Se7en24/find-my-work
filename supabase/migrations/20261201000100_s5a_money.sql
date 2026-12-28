-- =====================================================================
-- FMW | Slice 5a round 1 backend | part 1: money (D29, UX_FLOWS 2.20, docs/handoff/slice5a_backend_gap.md).
--  * compensation_records: no client SELECT any more (an employer could read worker ids); reads go through my_compensation. Record times come from app_private.clock().
--  * auto-settle: 7 days after the record is CREATED (owed or employer_marked_paid), no longer 7 days after "I paid"; settle calls are idempotent; flagged_review records never block posting
--    and are decided by the founder (part 3), so no state can block an employer for ever.
--  * my_compensation(): worker and employer views, closed-world, no phone, no uuid the caller does not own. get_me employer block: owed_total_inr, owed_count, posting_blocked, cancels_late.
--    COMPENSATION_OWED carries hint owed_inr:<rupees>.
--  * get_job_cancel_preview(p_job_id): the whole-job cancel cost before the sheet opens.
--  * employer band: app_private.employer_cancels_late (2 late cancels in 30 days, config employer_band; word only, never a count).
--  * compensation base for an hourly job = hourly rate x job hours up to 8 (BACKLOG), partial hours are not rounded up any more.
--  * unaccept_worker keeps its reason (app_private.removal_reasons, founder only) and handles emergency like cancel_job (review, no amount until upheld).
-- All SECURITY DEFINER with a pinned search_path; errors are stable codes, never an echo.
-- =====================================================================

insert into app_private.app_config(key, value) values ('employer_band', jsonb_build_object('late_cancels', 2, 'window_days', 30)) on conflict (key) do nothing;

create or replace function public.get_public_config() returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object('versions', app_private.cfg('versions'), 'features', app_private.cfg('features'),
    'limits', jsonb_build_object('lifecycle', app_private.cfg('lifecycle'), 'cancel_tiers', app_private.cfg('cancel_tiers'), 'jobs', app_private.cfg('jobs'),
                                 'compensation', app_private.cfg('compensation'), 'reminders', app_private.cfg('reminders'), 'pay', app_private.cfg('pay'), 'feed', app_private.cfg('feed'),
                                 'apply', app_private.cfg('apply'), 'employer_band', app_private.cfg('employer_band')),
    'location', jsonb_build_object('approx_radius_m', app_private.cfg('location') -> 'approx_radius_m', 'band_km', app_private.cfg('location') -> 'band_km',
                                   'pilot_bbox', app_private.cfg('location') -> 'pilot_bbox'),
    'languages', app_private.cfg('languages')) $$;

-- the reason an employer gave for removing a confirmed worker (may be an emergency): private, 180 days
create table app_private.removal_reasons (
  id bigint generated always as identity primary key,
  application_id uuid not null references public.applications(id) on delete cascade,
  job_id uuid not null references public.jobs(id) on delete cascade,
  employer_id uuid not null references public.profiles(id) on delete cascade,
  reason_code text not null,
  tier smallint not null,
  hours_before numeric(8,2) not null,
  created_at timestamptz not null
);
alter table app_private.removal_reasons enable row level security;
revoke all on app_private.removal_reasons from public, anon, authenticated;

-- ---------- compensation base and amount (BACKLOG: hourly rate x job hours up to 8, then 25 % or 50 %, capped) ----------
create or replace function app_private.comp_base(j public.jobs) returns numeric language sql stable as $$
  select case j.pay_type when 'per_hour' then j.pay_min_inr * least(coalesce((app_private.cfg('compensation') ->> 'hourly_max_hours')::numeric, 8), extract(epoch from (j.end_at - j.start_at)) / 3600.0)
                         else j.pay_min_inr end $$;
create or replace function app_private.comp_amount(j public.jobs, p_tier integer) returns integer language sql stable as $$
  select least((app_private.cfg('cancel_tiers') ->> 'cap_inr')::int,
    round(app_private.comp_base(j) * (case p_tier when 2 then (app_private.cfg('cancel_tiers') ->> 'pct2')::numeric else (app_private.cfg('cancel_tiers') ->> 'pct3')::numeric end) / 100))::int $$;

-- ---------- the employer band: 2 late cancels (tier 1 or more, not under review, not a swap) in 30 days ----------
create function app_private.employer_cancels_late(p_emp uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select count(*) >= coalesce((app_private.cfg('employer_band') ->> 'late_cancels')::int, 2)
    from app_private.employer_incidents i
   where i.employer_id = p_emp and i.tier >= 1 and i.review_status in ('none', 'upheld')
     and i.created_at > app_private.clock() - make_interval(days => coalesce((app_private.cfg('employer_band') ->> 'window_days')::int, 30))
     and not exists (select 1 from public.applications a where a.id = i.application_id and a.decision_reason = 'swapped_unconfirmed') $$;

-- ---------- the word the screens print for a record (null = not shown: waived or void) ----------
create function app_private.comp_state(p_status public.comp_status, p_auto boolean) returns text language sql immutable set search_path = pg_temp as $$
  select case p_status when 'owed' then 'owed' when 'employer_marked_paid' then 'employer_says_paid' when 'flagged_review' then 'under_review'
                       when 'received' then case when p_auto then 'closed_automatically' else 'received' end end $$;

-- ---------- exception B for the lists: the same gates as get_contact (no daily cap, no reveal row) ----------
-- none | waiting_worker_confirm (employer view: a new employer, the worker never said Yes) | available | expired
create function app_private.comp_contact_state(p_app uuid, p_employer_view boolean) returns text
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
  if not app_private.is_active_user(v_other) or app_private.is_blocked_either(r.worker_id, r.employer_id) then return 'none'; end if;
  if p_employer_view and coalesce((app_private.cfg('contact') ->> 'new_employer_gate')::boolean, true) and app_private.employer_tier(r.employer_id) = 'new' and a.confirmed_at is null then
    return 'waiting_worker_confirm'; end if;
  return 'available';
end $$;

-- ---------- cancel_job: record times come from the clock ----------
CREATE OR REPLACE FUNCTION public.cancel_job(p_job_id uuid, p_reason_code text, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); v_job public.jobs%rowtype; v_hours numeric; v_tier int := 0; v_emerg boolean := false; v_amt int := 0;
        v_cfg jsonb := app_private.cfg('cancel_tiers'); w record; v_now timestamptz := app_private.clock(); v_rescue uuid[] := '{}'; v_w uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_reason_code not in ('no_longer_needed','weather','venue_unavailable','found_worker_elsewhere','emergency','other') then
    raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  if p_note is not null and app_private.screen_text(p_note, 'profile') ->> 'decision' <> 'clear' then
    return jsonb_build_object('ok', false, 'code', 'TEXT_REJECTED'); end if;                                    -- the note is not stored any more (C7), but a bad one is still refused
  select * into v_job from public.jobs where id = p_job_id for update;
  if not found or v_job.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_job.status not in ('draft','open','filled') or (v_job.status <> 'draft' and v_job.start_at <= v_now) then
    raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;                                             -- after start: complete_job or report
  perform 1 from public.applications where job_id = p_job_id order by id for update;
  v_hours := extract(epoch from (v_job.start_at - v_now)) / 3600.0;
  if v_job.confirmed_count > 0 then v_tier := app_private.cancel_tier(v_hours); end if;
  if v_tier > 0 then
    v_emerg := p_reason_code = 'emergency' and (select count(*) from app_private.employer_incidents where employer_id = v_uid and emergency_claimed
                  and created_at > now() - interval '90 days') < (v_cfg ->> 'emergency_claims_per_90d')::int;
    insert into app_private.employer_incidents(employer_id, job_id, kind, hours_before, tier, emergency_claimed, review_status, created_at)
    values (v_uid, p_job_id, 'job_cancel', round(v_hours, 2), v_tier, v_emerg, case when v_emerg then 'pending' else 'none' end, v_now);
    if v_tier >= 2 then
      v_amt := app_private.comp_amount(v_job, v_tier);
      insert into public.compensation_records(job_id, application_id, employer_id, worker_id, tier, amount_inr, status, created_at)
      select p_job_id, a.id, v_uid, a.seeker_id, v_tier, v_amt, (case when v_emerg then 'flagged_review' else 'owed' end)::comp_status, v_now
        from public.applications a where a.job_id = p_job_id and a.status = 'accepted';
    end if;
  end if;
  for w in select id, seeker_id, status from public.applications where job_id = p_job_id and status in ('accepted','backup','pending') order by id loop
    if w.status = 'pending' then update public.applications set status = 'rejected', decision_reason = 'job_closed', decided_at = app_private.clock() where id = w.id;
    else update public.applications set status = 'job_cancelled', accepted_period = null, decided_at = app_private.clock() where id = w.id; end if;
    perform app_private.enqueue_notification(w.seeker_id, 'job_cancelled', jsonb_build_object('job_id', p_job_id, 'tier', v_tier,
      'compensation_inr', case when w.status = 'accepted' and v_tier >= 2 and not v_emerg then v_amt else 0 end, 'under_review', v_emerg), 'jc:' || w.id);
    if w.status = 'accepted' and v_tier >= 1 then v_rescue := v_rescue || w.seeker_id; end if;
  end loop;
  update public.jobs set status = 'cancelled', cancelled_at = app_private.clock(), cancel_reason_code = p_reason_code, cancel_tier = v_tier,
         confirmed_count = 0, backup_filled = 0 where id = p_job_id;
  foreach v_w in array v_rescue loop perform app_private.start_rescue(v_w, p_job_id, v_job.start_at); end loop;
  perform app_private.mark_dirty(v_uid, 'employer');
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_uid, 'user', 'cancel_job', 'job', p_job_id::text, jsonb_build_object('tier', v_tier, 'reason', p_reason_code, 'emergency_claimed', v_emerg));
  return jsonb_build_object('status', 'cancelled', 'tier', v_tier, 'compensation_per_worker_inr', case when v_emerg then 0 else v_amt end, 'under_review', v_emerg);
end $function$;

-- ---------- unaccept_worker: reason kept, emergency review like cancel_job, clock ----------
CREATE OR REPLACE FUNCTION public.unaccept_worker(p_application_id uuid, p_reason text, p_preferred_backup uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); v_job_id uuid; v_job public.jobs%rowtype; v_app public.applications%rowtype; v_hours numeric; v_tier int := 0; v_promoted uuid; v_amt int := 0;
        v_cfg jsonb := app_private.cfg('cancel_tiers'); v_emerg boolean := false; v_now timestamptz := app_private.clock();
begin
  perform app_private.assert_onboarded(v_uid);
  if p_reason not in ('unconfirmed','found_other_worker','schedule_change','worker_concern','other','not_responding','worker_asked','emergency') then raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  select job_id into v_job_id from public.applications where id = p_application_id;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_job from public.jobs where id = v_job_id for update;
  if not found or v_job.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_app from public.applications where id = p_application_id for update;
  if v_app.status <> 'accepted' or v_job.start_at <= v_now then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  v_hours := extract(epoch from (v_job.start_at - v_now)) / 3600.0; v_tier := app_private.cancel_tier(v_hours);

  if p_reason <> 'unconfirmed' and v_tier >= 2 and not coalesce((v_cfg ->> 'remove_tiers_2_3_enabled')::boolean, false) then
    raise exception 'REMOVAL_UNAVAILABLE' using errcode = 'PT409', hint = 'contact_support';                     -- D28: money effects arrive in slice 5a; nothing is recorded
  end if;
  insert into app_private.removal_reasons(application_id, job_id, employer_id, reason_code, tier, hours_before, created_at)    -- D29: the reason is kept for the founder (private, 180 days)
    values (v_app.id, v_job.id, v_uid, p_reason, v_tier, round(v_hours, 2), v_now);
  if p_reason = 'unconfirmed' then
    if v_app.unconfirmed_flagged_at is null or v_app.confirmed_at is not null then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
    if exists (select 1 from public.notifications n where n.user_id = v_app.seeker_id and n.dedupe_key = 'confirm:' || v_app.id and n.push = 'failed' and n.read_at is null) then
      raise exception 'PROMPT_NOT_DELIVERED' using errcode = 'PT409'; end if;                                   -- N-14
    if v_job.backup_filled < 1 then raise exception 'NO_BACKUP_AVAILABLE' using errcode = 'PT409'; end if;
    -- 1) worker becomes a standby row now (counters untouched yet); 2) free the confirmed slot; 3) promote someone else; 4) re-count the standby slot
    update public.applications set status = 'backup', accepted_period = null, backup_at = app_private.next_backup_at(v_job.id), decided_at = v_now, decision_reason = 'swapped_unconfirmed',
           confirm_prompt_due_at = null, unconfirmed_flag_due_at = null, reminder_due_at = null, confirmation_requested_at = null, unconfirmed_flagged_at = null,
           reminder_sent_at = null, confirmed_at = null where id = v_app.id;
    update public.jobs set confirmed_count = confirmed_count - 1 where id = v_job.id;
    v_promoted := app_private.promote_next_backup(v_job.id, p_preferred_backup, v_app.id);
    if v_promoted is null then raise exception 'NO_BACKUP_AVAILABLE' using errcode = 'PT409'; end if;          -- rolls the whole swap back
    update public.jobs set backup_filled = backup_filled + 1 where id = v_job.id;
    if v_tier = 3 then
      insert into app_private.employer_incidents(employer_id, job_id, application_id, kind, hours_before, tier) values (v_uid, v_job.id, v_app.id, 'unaccept', round(v_hours, 2), 3);
      perform app_private.mark_dirty(v_uid, 'employer');
    end if;
    perform app_private.enqueue_notification(v_app.seeker_id, 'application_backup', jsonb_build_object('job_id', v_job.id, 'application_id', v_app.id, 'reason', 'unconfirmed_swap'), 'swap:' || v_app.id);
  else
    update public.applications set status = 'released', accepted_period = null, decided_at = v_now, decision_reason = 'employer_unaccepted' where id = v_app.id;
    update public.jobs set confirmed_count = confirmed_count - 1 where id = v_job.id;
    if v_tier > 0 then
      v_emerg := p_reason = 'emergency' and (select count(*) from app_private.employer_incidents where employer_id = v_uid and emergency_claimed
                    and created_at > now() - interval '90 days') < (v_cfg ->> 'emergency_claims_per_90d')::int;                                -- same rule as cancel_job
      insert into app_private.employer_incidents(employer_id, job_id, application_id, kind, hours_before, tier, emergency_claimed, review_status, created_at)
      values (v_uid, v_job.id, v_app.id, 'unaccept', round(v_hours, 2), v_tier, v_emerg, case when v_emerg then 'pending' else 'none' end, v_now);
      if v_tier >= 2 and coalesce((v_cfg ->> 'unaccept_compensation')::boolean, false) then
        v_amt := app_private.comp_amount(v_job, v_tier);
        insert into public.compensation_records(job_id, application_id, employer_id, worker_id, tier, amount_inr, status, created_at)
        values (v_job.id, v_app.id, v_uid, v_app.seeker_id, v_tier, v_amt, (case when v_emerg then 'flagged_review' else 'owed' end)::comp_status, v_now);
      end if;
    end if;
    v_promoted := app_private.promote_next_backup(v_job.id, p_preferred_backup);
    update public.jobs set status = 'open', filled_at = null where id = v_job.id and status = 'filled' and confirmed_count < needed_count;
    if v_tier > 0 then perform app_private.start_rescue(v_app.seeker_id, v_job.id, v_job.start_at); perform app_private.mark_dirty(v_uid, 'employer'); end if;   -- after the row updates (D-6)
    perform app_private.enqueue_notification(v_app.seeker_id, 'worker_unaccepted', jsonb_build_object('job_id', v_job.id, 'application_id', v_app.id, 'compensation_inr', case when v_emerg then 0 else v_amt end, 'under_review', v_emerg), 'unacc:' || v_app.id);
  end if;
  perform app_private.touch_activity('employer');
  return jsonb_build_object('released_application_id', v_app.id, 'worker_status', case when p_reason = 'unconfirmed' then 'backup' else 'released' end,
                            'promoted_application_id', v_promoted, 'tier', v_tier, 'compensation_inr', case when v_emerg then 0 else v_amt end, 'under_review', v_emerg);
end $function$;

-- ---------- post_job: COMPENSATION_OWED names the amount (hint owed_inr:<rupees>) ----------
CREATE OR REPLACE FUNCTION public.post_job(p_job jsonb, p_client_request_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare
  v_uid uuid := app_private.uid(); v_tier text; v_loc jsonb := app_private.cfg('location'); v_jobs jsonb := app_private.cfg('jobs'); v_pay jsonb := app_private.cfg('pay');
  v_title text; v_desc text; v_req text; v_cat text; v_ptype pay_type; v_amt int; v_start timestamptz; v_end timestamptz; v_lat float; v_lng float;
  v_needed int; v_backup int; v_cap int; v_kind site_kind; v_area int; v_exact geography; v_pub geography; v_expo text; v_rad int; v_scr jsonb;
  v_mod moderation_status := 'clear'; v_cleared timestamptz; v_id uuid; v_old record; v_emp public.employer_profiles%rowtype; v_lead int; v_hash text;
  v_now timestamptz := app_private.clock(); v_hint text; v_profile boolean := false; v_hours numeric; v_flag text; v_s text; v_n bigint;
  v_ep app_private.employer_private%rowtype; v_warn jsonb := '[]';
begin
  perform app_private.assert_onboarded(v_uid);
  perform app_private.assert_keys(p_job, array['title','description','requirements','category_slug','pay_type','pay_min_inr','pay_max_inr','start_at','end_at',
    'lat','lng','area_id','address_hint','site_kind','needed_count','backup_count','use_profile_place']);          -- unknown key (photo_path included) => PT422 UNKNOWN_FIELD
  select * into v_emp from public.employer_profiles where user_id = v_uid;
  if not found then raise exception 'EMPLOYER_PROFILE_REQUIRED' using errcode = 'PT412'; end if;
  if p_client_request_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422', hint = 'client_request_id'; end if;
  select j.id, j.moderation_status, j.backup_count, j.location_exposure, j.public_radius_m, s.pay_flag into v_old
    from public.jobs j left join app_private.job_screening s on s.job_id = j.id where j.employer_id = v_uid and j.client_request_id = p_client_request_id;   -- idempotent retry
  if found then
    return jsonb_build_object('ok', true, 'job_id', v_old.id, 'moderation', case when v_old.moderation_status = 'clear' then 'clear' else 'held' end, 'replayed', true,
      'backup_count', v_old.backup_count, 'location_exposure', v_old.location_exposure, 'radius_m', v_old.public_radius_m, 'pay_flag', v_old.pay_flag,
      'warnings', case when v_old.pay_flag is null then '[]'::jsonb else jsonb_build_array('pay_' || v_old.pay_flag) end);
  end if;
  if exists (select 1 from public.compensation_records where employer_id = v_uid and status in ('owed','employer_marked_paid')) then
    raise exception 'COMPENSATION_OWED' using errcode = 'PT403', hint = 'owed_inr:' || (select coalesce(sum(amount_inr), 0) from public.compensation_records where employer_id = v_uid and status in ('owed','employer_marked_paid')); end if;                                             -- D15 posting block
  v_tier := app_private.employer_tier(v_uid);
  perform app_private.rate_limit(v_uid, 'post_job', case when v_tier = 'new' then (v_jobs ->> 'new_employer_posts_per_day')::int else (v_jobs ->> 'posts_per_day')::int end, interval '1 day');
  if v_tier = 'new' and (select count(*) from public.jobs where employer_id = v_uid and status in ('open','filled') and moderation_status <> 'removed')
       >= (v_jobs ->> 'new_employer_active_jobs')::int then
    raise exception 'TOO_MANY_ACTIVE_JOBS' using errcode = 'PT429'; end if;

  -- ---- required keys (the key NAME is in the hint, never a value) ----
  foreach v_s in array array['title','description','category_slug','pay_type','pay_min_inr','start_at','end_at','needed_count','site_kind'] loop
    if not app_private.jpresent(p_job, v_s) then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422', hint = v_s; end if;
  end loop;
  -- ---- text ----
  if jsonb_typeof(p_job -> 'title') <> 'string' then raise exception 'INVALID_TEXT' using errcode = 'PT422', hint = 'title'; end if;
  v_title := trim(p_job ->> 'title');
  if char_length(v_title) not between 3 and 80 or v_title ~ '[[:cntrl:]]' then raise exception 'INVALID_TEXT' using errcode = 'PT422', hint = 'title'; end if;
  if jsonb_typeof(p_job -> 'description') <> 'string' then raise exception 'INVALID_TEXT' using errcode = 'PT422', hint = 'description'; end if;
  v_desc := trim(p_job ->> 'description');
  if char_length(v_desc) > 2000 or regexp_replace(v_desc, E'[\\n\\r\\t]', '', 'g') ~ '[[:cntrl:]]' then raise exception 'INVALID_TEXT' using errcode = 'PT422', hint = 'description'; end if;
  if app_private.jpresent(p_job, 'requirements') then
    if jsonb_typeof(p_job -> 'requirements') <> 'string' then raise exception 'INVALID_TEXT' using errcode = 'PT422', hint = 'requirements'; end if;
    v_req := nullif(trim(p_job ->> 'requirements'), '');
    if char_length(v_req) > 500 or regexp_replace(coalesce(v_req, ''), E'[\\n\\r\\t]', '', 'g') ~ '[[:cntrl:]]' then raise exception 'INVALID_TEXT' using errcode = 'PT422', hint = 'requirements'; end if;
  end if;
  -- ---- category ----
  if jsonb_typeof(p_job -> 'category_slug') <> 'string' or not exists (select 1 from public.categories where slug = p_job ->> 'category_slug' and is_active) then
    raise exception 'INVALID_CATEGORY' using errcode = 'PT422', hint = 'category_slug'; end if;
  v_cat := p_job ->> 'category_slug';
  -- ---- pay: one amount ----
  if jsonb_typeof(p_job -> 'pay_type') <> 'string' or (p_job ->> 'pay_type') not in ('per_day','per_hour','fixed') then raise exception 'INVALID_PAY' using errcode = 'PT422', hint = 'type'; end if;
  v_ptype := (p_job ->> 'pay_type')::pay_type;
  v_n := app_private.jint(p_job, 'pay_min_inr', 1, (v_pay ->> 'hard_max_inr')::numeric);
  if v_n is null then raise exception 'INVALID_PAY' using errcode = 'PT422', hint = 'amount'; end if;
  v_amt := v_n;
  if app_private.jpresent(p_job, 'pay_max_inr') then
    v_n := app_private.jint(p_job, 'pay_max_inr', 1, 1000000000000);
    if v_n is null then raise exception 'INVALID_PAY' using errcode = 'PT422', hint = 'amount'; end if;
    if v_n <> v_amt then raise exception 'INVALID_PAY' using errcode = 'PT422', hint = 'range'; end if;
  end if;
  -- ---- schedule ----
  if jsonb_typeof(p_job -> 'start_at') <> 'string' then raise exception 'INVALID_SCHEDULE' using errcode = 'PT422', hint = 'start'; end if;
  if jsonb_typeof(p_job -> 'end_at') <> 'string' then raise exception 'INVALID_SCHEDULE' using errcode = 'PT422', hint = 'end'; end if;
  v_start := app_private.try_ts(p_job ->> 'start_at'); v_end := app_private.try_ts(p_job ->> 'end_at');
  if v_start is null then raise exception 'INVALID_SCHEDULE' using errcode = 'PT422', hint = 'start'; end if;
  if v_end is null then raise exception 'INVALID_SCHEDULE' using errcode = 'PT422', hint = 'end'; end if;
  if v_end <= v_start then raise exception 'INVALID_SCHEDULE' using errcode = 'PT422', hint = 'order'; end if;
  if v_end - v_start > interval '14 days' then raise exception 'INVALID_SCHEDULE' using errcode = 'PT422', hint = 'length'; end if;
  v_lead := case when v_tier = 'new' then (v_jobs ->> 'min_lead_minutes_new')::int else (v_jobs ->> 'min_lead_minutes_trusted')::int end;
  if v_start < v_now + make_interval(mins => v_lead) then raise exception 'START_OUT_OF_RANGE' using errcode = 'PT422', hint = 'lead:' || v_lead; end if;                 -- M-19, C-02
  if v_start > v_now + make_interval(days => (v_jobs ->> 'max_horizon_days')::int) then
    raise exception 'START_OUT_OF_RANGE' using errcode = 'PT422', hint = 'horizon:' || (v_jobs ->> 'max_horizon_days'); end if;
  -- ---- site kind, counts ----
  if jsonb_typeof(p_job -> 'site_kind') <> 'string' or (p_job ->> 'site_kind') not in ('business_premises','private_or_home') then
    raise exception 'INVALID_SITE_KIND' using errcode = 'PT422', hint = 'site_kind'; end if;
  v_kind := (p_job ->> 'site_kind')::site_kind;
  v_n := app_private.jint(p_job, 'needed_count', 1, 100);
  if v_n is null then raise exception 'INVALID_COUNTS' using errcode = 'PT422', hint = 'needed_count'; end if;
  v_needed := v_n;
  v_cap := case when v_tier = 'new' then (v_jobs ->> 'new_employer_max_slots')::int else (v_jobs ->> 'max_slots')::int end;
  if app_private.jpresent(p_job, 'backup_count') then
    v_n := app_private.jint(p_job, 'backup_count', 0, 20);
    if v_n is null then raise exception 'INVALID_COUNTS' using errcode = 'PT422', hint = 'backup_count'; end if;
    v_backup := v_n;
  else v_backup := least(case when v_needed >= (v_jobs ->> 'backup_default_min_needed')::int then (v_jobs ->> 'backup_default')::int else 0 end, greatest(0, v_cap - v_needed)); end if;
  if v_needed + v_backup > v_cap then raise exception 'NEW_EMPLOYER_LIMIT' using errcode = 'PT422', hint = 'slots:' || v_cap; end if;
  if v_tier = 'new' and v_end - v_start > make_interval(hours => (v_jobs ->> 'new_employer_max_hours')::int) then
    raise exception 'NEW_EMPLOYER_LIMIT' using errcode = 'PT422', hint = 'hours'; end if;
  -- ---- place: the saved profile place (the server copies pin and sealed address) or a pin and a note from the app ----
  if app_private.jpresent(p_job, 'use_profile_place') then
    if jsonb_typeof(p_job -> 'use_profile_place') <> 'boolean' then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422', hint = 'use_profile_place'; end if;
    v_profile := (p_job ->> 'use_profile_place')::boolean;
  end if;
  if v_profile then
    if app_private.jpresent(p_job, 'lat') or app_private.jpresent(p_job, 'lng') or app_private.jpresent(p_job, 'address_hint') then
      raise exception 'INVALID_PLACE' using errcode = 'PT422', hint = 'conflict'; end if;
    select * into v_ep from app_private.employer_private where user_id = v_uid;
    if not found then raise exception 'INVALID_PLACE' using errcode = 'PT422', hint = 'profile'; end if;
    v_exact := v_ep.location; v_lat := st_y(v_exact::geometry); v_lng := st_x(v_exact::geometry);
    v_hint := nullif(trim(coalesce(app_private.unseal(v_ep.address_text_enc, coalesce(v_ep.key_id, 1)), '')), '');     -- re-sealed below with a new ciphertext; never returned
    v_area := v_emp.area_id;
  else
    if not app_private.jpresent(p_job, 'lat') or not app_private.jpresent(p_job, 'lng') then raise exception 'INVALID_PLACE' using errcode = 'PT422', hint = 'missing'; end if;
    v_lat := app_private.jfloat(p_job, 'lat', -90, 90); v_lng := app_private.jfloat(p_job, 'lng', -180, 180);
    if v_lat is null or v_lng is null then raise exception 'INVALID_PLACE' using errcode = 'PT422', hint = 'coords'; end if;
    v_exact := st_setsrid(st_makepoint(v_lng, v_lat), 4326)::geography;
    if app_private.jpresent(p_job, 'address_hint') then
      if jsonb_typeof(p_job -> 'address_hint') <> 'string' then raise exception 'INVALID_ADDRESS' using errcode = 'PT422', hint = 'type'; end if;
      v_hint := nullif(trim(p_job ->> 'address_hint'), '');
      if char_length(v_hint) > 200 or coalesce(v_hint, '') ~ '[[:cntrl:]]' then raise exception 'INVALID_ADDRESS' using errcode = 'PT422', hint = 'length'; end if;
    end if;
  end if;
  if not app_private.in_pilot_area(v_lat, v_lng) then raise exception 'OUTSIDE_PILOT_AREA' using errcode = 'PT422'; end if;
  if app_private.jpresent(p_job, 'area_id') then
    v_n := app_private.jint(p_job, 'area_id', 1, 2147483647);
    if v_n is null or not exists (select 1 from public.areas where id = v_n and is_active) then raise exception 'INVALID_PLACE' using errcode = 'PT422', hint = 'area'; end if;
    v_area := v_n;
  end if;
  if v_hint is null and (v_kind = 'private_or_home' or v_emp.business_type = 'household') then raise exception 'INVALID_ADDRESS' using errcode = 'PT422', hint = 'required'; end if;

  -- ---- pay flags: soft, returned and stored, never blocking ----
  v_hours := extract(epoch from (v_end - v_start)) / 3600.0;
  v_flag := case v_ptype
    when 'per_day'  then case when v_amt < (v_pay ->> 'per_day_low')::int then 'low' when v_amt > (v_pay ->> 'per_day_high')::int then 'high' end
    when 'per_hour' then case when v_amt < (v_pay ->> 'per_hour_low')::int then 'low' when v_amt > (v_pay ->> 'per_hour_high')::int then 'high' end
    else                 case when v_amt < (v_pay ->> 'per_hour_low')::numeric * v_hours then 'low' when v_amt > (v_pay ->> 'per_hour_high')::numeric * v_hours then 'high' end end;
  if v_flag is not null then v_warn := jsonb_build_array('pay_' || v_flag); end if;

  -- ---- screening (text first, then the landmark); a blocked post is not a post: it frees the day's slot and is counted on its own abuse limit instead ----
  v_scr := app_private.screen_text(v_title || ' ' || v_desc || ' ' || coalesce(v_req, ''), 'job');
  if v_scr ->> 'decision' = 'block' or (not v_profile and v_hint is not null and app_private.screen_text(v_hint, 'profile') ->> 'decision' <> 'clear') then
    delete from app_private.rate_events where id = (select max(id) from app_private.rate_events where user_id = v_uid and action = 'post_job');
    perform app_private.rate_limit(v_uid, 'post_job_blocked', 20, interval '1 day');
    if v_scr ->> 'decision' = 'block' then return jsonb_build_object('ok', false, 'moderation', 'blocked', 'code', 'POLICY'); end if;
    return jsonb_build_object('ok', false, 'code', 'TEXT_REJECTED');
  end if;
  if v_scr ->> 'decision' = 'hold' then v_mod := 'held'; end if;
  insert into app_private.employer_trust(user_id) values (v_uid) on conflict do nothing;
  select first_job_cleared_at into v_cleared from app_private.employer_trust where user_id = v_uid;
  if v_tier = 'new' and v_cleared is null and coalesce((v_jobs ->> 'first_job_review')::boolean, true) then v_mod := 'held'; end if;

  -- D12 / N-01 / C10: exact pin only for premises of a non-household business whose owner is verified or has had a first job released
  if v_kind = 'business_premises' and v_emp.business_type <> 'household' and app_private.may_expose_exact(v_uid) then v_expo := 'exact'; v_rad := 0; v_pub := v_exact;
  else v_expo := 'approx'; v_rad := (v_loc ->> 'approx_radius_m')::int; v_pub := app_private.place_centre(v_exact, v_rad, v_uid); end if;
  v_hash := md5(lower(regexp_replace(v_title || v_desc, '\s+', ' ', 'g')));

  begin
    insert into public.jobs(employer_id, client_request_id, category_slug, title, description, requirements, pay_type, pay_min_inr, pay_max_inr,
        start_at, end_at, public_location, public_radius_m, location_exposure, site_kind, area_id, needed_count, backup_count,
        status, moderation_status, content_hash, published_at)
    values (v_uid, p_client_request_id, v_cat, v_title, v_desc, v_req, v_ptype, v_amt, v_amt, v_start, v_end, v_pub, v_rad, v_expo, v_kind, v_area,
        v_needed, v_backup, 'open', v_mod, v_hash, v_now)
    returning id into v_id;
  exception when unique_violation then                                                                              -- a double tap that raced the replay check above
    delete from app_private.rate_events where id = (select max(id) from app_private.rate_events where user_id = v_uid and action = 'post_job');
    select id into v_id from public.jobs where employer_id = v_uid and client_request_id = p_client_request_id;
    return jsonb_build_object('ok', true, 'job_id', v_id, 'replayed', true);
  end;
  insert into app_private.job_private(job_id, location, address_hint_enc, key_id) values (v_id, v_exact, app_private.seal(v_hint, 1), case when v_hint is null then null else 1 end);
  insert into app_private.job_screening(job_id, score, decision, matches, pay_flag)
    values (v_id, (v_scr ->> 'score')::int, case when v_mod = 'held' then 'hold' else v_scr ->> 'decision' end, v_scr -> 'matches', v_flag);
  insert into app_private.activity_days(user_id, day, role) values (v_uid, (v_now at time zone 'Asia/Kolkata')::date, 'employer') on conflict do nothing;      -- M10
  if v_mod = 'held' then perform app_private.enqueue_notification(v_uid, 'job_held', jsonb_build_object('job_id', v_id), 'held:' || v_id); end if;
  return jsonb_build_object('ok', true, 'job_id', v_id, 'moderation', case when v_mod = 'clear' then 'clear' else 'held' end, 'backup_count', v_backup,
    'location_exposure', v_expo, 'radius_m', v_rad, 'pay_flag', v_flag, 'warnings', v_warn);
end $function$;

-- ---------- get_me: the employer block says what is owed ----------
CREATE OR REPLACE FUNCTION public.get_me()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); p public.profiles%rowtype; v_active boolean; v_cur boolean; v_onb boolean; v_age boolean; v_next text;
        v_sk jsonb; v_em jsonb; v_phone text; v jsonb := app_private.cfg('versions'); v_ag jsonb := app_private.cfg('age_gate'); v_pp app_private.profile_private%rowtype;
        v_tier text; v_jobs jsonb := app_private.cfg('jobs'); v_cap int; v_used int; v_cleared timestamptz;
begin
  if v_uid is null then raise exception 'UNAUTHENTICATED' using errcode = 'PT401'; end if;
  select * into p from public.profiles where id = v_uid;
  if not found then
    return jsonb_build_object('ok', true, 'account_status', 'unknown', 'next_step', 'blocked', 'onboarded', false, 'active_mode', null,
      'spaces', jsonb_build_object('seeker', false, 'employer', false), 'terms_to_accept', null, 'terms_version', v ->> 'terms_version', 'privacy_version', v ->> 'privacy_version');
  end if;
  v_active := app_private.is_active_user(v_uid);
  v_cur := app_private.consents_current(v_uid);
  v_onb := p.onboarded_at is not null;
  select * into v_pp from app_private.profile_private where user_id = v_uid;
  v_age := found and (v_pp.age_gate_failures >= (v_ag ->> 'max_failures')::int
                      or (v_pp.age_gate_failed_at is not null and v_pp.age_gate_failed_at > app_private.clock() - make_interval(days => (v_ag ->> 'cooldown_days')::int)));
  if not v_onb and not v_age then   -- the failure also survives a deleted account: it is keyed by the phone HMAC (H-07), same test as complete_onboarding
    select '+' || ltrim(u.phone, '+') into v_phone from auth.users u where u.id = v_uid;
    v_age := v_phone is not null and exists (select 1 from app_private.identity_flags f where f.phone_hmac = app_private.phone_hmac(v_phone)
                                               and f.kind = 'age_gate_fail' and (f.expires_at is null or f.expires_at > now()));
  end if;
  v_next := case when not v_active then 'blocked'
                 when not v_onb and v_age then 'age_blocked'
                 when not v_cur then 'accept_terms'
                 when not v_onb then 'complete_onboarding'
                 else 'home' end;
  select jsonb_build_object('skills', to_jsonb(s.skills), 'languages', to_jsonb(s.languages), 'area_id', s.home_area_id, 'radius_km', s.radius_km)
    into v_sk from public.seeker_profiles s where s.user_id = v_uid;
  select jsonb_build_object('business_name', e.business_name, 'display_label', e.display_label, 'business_type', e.business_type, 'area_id', e.area_id,
                            'verification_level', e.verification_level, 'location_exposure', e.location_exposure)
    into v_em from public.employer_profiles e where e.user_id = v_uid;
  if v_em is not null then
    v_tier := app_private.employer_tier(v_uid);                      -- 'new' | 'established' | 'verified'
    v_cap := case when v_tier = 'new' then (v_jobs ->> 'new_employer_posts_per_day')::int else (v_jobs ->> 'posts_per_day')::int end;
    select count(*) into v_used from app_private.rate_events where user_id = v_uid and action = 'post_job' and created_at > now() - interval '1 day';
    select first_job_cleared_at into v_cleared from app_private.employer_trust where user_id = v_uid;
    v_em := v_em || jsonb_build_object('tier', v_tier, 'min_lead_minutes', case when v_tier = 'new' then (v_jobs ->> 'min_lead_minutes_new')::int else (v_jobs ->> 'min_lead_minutes_trusted')::int end,
      'max_horizon_days', (v_jobs ->> 'max_horizon_days')::int, 'posts_per_day', v_cap, 'posts_left_today', greatest(0, v_cap - v_used),
      'max_slots', case when v_tier = 'new' then (v_jobs ->> 'new_employer_max_slots')::int else (v_jobs ->> 'max_slots')::int end,
      'max_hours', case when v_tier = 'new' then (v_jobs ->> 'new_employer_max_hours')::int end,
      'next_post_reviewed', v_tier = 'new' and v_cleared is null and coalesce((v_jobs ->> 'first_job_review')::boolean, true),
      'owed_total_inr', (select coalesce(sum(amount_inr), 0) from public.compensation_records where employer_id = v_uid and status in ('owed','employer_marked_paid')),
      'owed_count', (select count(*) from public.compensation_records where employer_id = v_uid and status in ('owed','employer_marked_paid')),
      'posting_blocked', exists (select 1 from public.compensation_records where employer_id = v_uid and status in ('owed','employer_marked_paid')),
      'cancels_late', app_private.employer_cancels_late(v_uid));
  end if;
  return jsonb_build_object('ok', true, 'user_id', v_uid, 'account_status', p.account_status, 'can_use_app', v_active, 'next_step', v_next,
    'onboarded', v_onb, 'display_name', p.display_name,
    'active_mode', case when v_onb then p.active_mode end,
    'spaces', jsonb_build_object('seeker', v_sk is not null, 'employer', v_em is not null),
    'seeker', v_sk, 'employer', v_em,
    'terms_to_accept', case when v_cur then null else jsonb_build_object('terms_version', v ->> 'terms_version', 'privacy_version', v ->> 'privacy_version') end,
    'terms_version', v ->> 'terms_version', 'privacy_version', v ->> 'privacy_version');
end $function$;

-- ---------- settle calls: idempotent for the owning party, INVALID_STATE for a record that moved on, NOT_FOUND for someone else's record ----------
create or replace function public.employer_mark_compensation_paid(p_record_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); r public.compensation_records%rowtype;
begin
  perform app_private.assert_onboarded(v_uid);
  select * into r from public.compensation_records where id = p_record_id and employer_id = v_uid for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if r.status = 'employer_marked_paid' then return jsonb_build_object('status', 'employer_marked_paid', 'changed', false); end if;
  if r.status <> 'owed' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  update public.compensation_records set status = 'employer_marked_paid', employer_marked_paid_at = app_private.clock(), updated_at = now() where id = r.id;
  perform app_private.enqueue_notification(r.worker_id, 'compensation_paid_prompt', jsonb_build_object('record_id', r.id), 'cpp:' || r.id);
  return jsonb_build_object('status', 'employer_marked_paid', 'changed', true);
end $$;

create or replace function public.confirm_compensation_received(p_record_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); r public.compensation_records%rowtype;
begin
  perform app_private.assert_onboarded(v_uid);
  select * into r from public.compensation_records where id = p_record_id and worker_id = v_uid for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if r.status = 'received' then return jsonb_build_object('status', 'received', 'changed', false); end if;          -- a repeat tap (or the server closed it first) is not an error
  if r.status not in ('owed', 'employer_marked_paid') then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  update public.compensation_records set status = 'received', worker_confirmed_at = app_private.clock(), settled_at = app_private.clock(), updated_at = now() where id = r.id;
  perform app_private.enqueue_notification(r.employer_id, 'compensation_received', jsonb_build_object('record_id', r.id), 'cr:' || r.id);
  return jsonb_build_object('status', 'received', 'changed', true);
end $$;

create or replace function public.waive_compensation(p_record_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); r public.compensation_records%rowtype;
begin
  perform app_private.assert_onboarded(v_uid);
  select * into r from public.compensation_records where id = p_record_id and worker_id = v_uid for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if r.status = 'waived' then return jsonb_build_object('status', 'waived', 'changed', false); end if;
  if r.status not in ('owed', 'employer_marked_paid') then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  update public.compensation_records set status = 'waived', settled_at = app_private.clock(), updated_at = now() where id = r.id;
  return jsonb_build_object('status', 'waived', 'changed', true);
end $$;

-- ---------- auto-settle: 7 days after the record is CREATED (D29), owed or employer_marked_paid; the pair keeps contact for the same 7 days ----------
create or replace function app_private.auto_settle_compensation() returns integer
language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0; v_days int := (app_private.cfg('compensation') ->> 'auto_settle_days')::int;
begin
  for r in update public.compensation_records set status = 'received', auto_settled = true, settled_at = app_private.clock(), updated_at = now()
            where status in ('owed', 'employer_marked_paid') and created_at <= app_private.clock() - make_interval(days => v_days)
            returning id, employer_id, worker_id loop
    perform app_private.enqueue_notification(r.employer_id, 'compensation_received', jsonb_build_object('record_id', r.id, 'auto', true), 'crauto:' || r.id || ':e');
    perform app_private.enqueue_notification(r.worker_id, 'compensation_received', jsonb_build_object('record_id', r.id, 'auto', true), 'crauto:' || r.id || ':w');
    n := n + 1;
  end loop;
  return n;
end $$;

create or replace function app_private.cron_payment_nudges() returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_days int := (app_private.cfg('lifecycle') ->> 'paid_reminder_days')::int; v_now timestamptz := app_private.clock();
begin
  perform app_private.enqueue_notification(a.seeker_id, 'paid_reminder', jsonb_build_object('job_id', a.job_id, 'application_id', a.id), 'paidrem:' || a.id)
    from public.applications a join public.jobs j on j.id = a.job_id
   where a.status = 'attended' and a.paid_confirmed_at is null and j.completed_at < v_now - make_interval(days => v_days) and j.completed_at > v_now - make_interval(days => v_days + 7);
  perform app_private.enqueue_notification(c.employer_id, 'compensation_reminder', jsonb_build_object('record_id', c.id),
         'comprem:' || c.id || ':' || (extract(epoch from v_now)::bigint / 259200))
    from public.compensation_records c where c.status = 'owed' and c.created_at < v_now - interval '3 days';
end $$;

-- ---------- clients no longer read the table (the employer could read worker_id) ----------
revoke select on public.compensation_records from authenticated;

-- ---------- my_compensation ----------
-- worker block: records where I am owed (owed, employer says paid, under review: no amount) and the ones I settled in the last 30 days.
-- employer block (null for a user with no employer space): what I owe, posting_blocked, flagged_review_count, cancels_late, one row per record with the worker as first name and initial.
-- state: owed | employer_says_paid | received | closed_automatically | under_review. Waived and voided records are not shown.
create function public.my_compensation(p_limit integer default 50) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_now timestamptz := app_private.clock(); v_cd int := (app_private.cfg('compensation') ->> 'contact_days')::int; v_sd int := (app_private.cfg('compensation') ->> 'auto_settle_days')::int;
        v_w jsonb; v_e jsonb; v_wt int; v_wn int; v_et int; v_en int; v_ef int; v_has_emp boolean;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_limit is null or p_limit not between 1 and 100 then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  select coalesce(sum(amount_inr), 0), count(*) into v_wt, v_wn from public.compensation_records where worker_id = v_uid and status in ('owed', 'employer_marked_paid');
  select coalesce(jsonb_agg(jsonb_build_object(
           'record_id', x.id, 'application_id', x.application_id, 'job_title', x.title, 'job_start_at', x.start_at,
           'employer_name', (select ep.display_label from public.employer_profiles ep where ep.user_id = x.employer_id),
           'amount_inr', case when x.status = 'flagged_review' then null else x.amount_inr end, 'state', app_private.comp_state(x.status, x.auto_settled), 'created_at', x.created_at,
           'contact_until', case when x.status in ('owed', 'employer_marked_paid') then x.created_at + make_interval(days => v_cd) end,
           'auto_settles_at', case when x.status in ('owed', 'employer_marked_paid') then x.created_at + make_interval(days => v_sd) end,
           'contact_allowed', x.status in ('owed', 'employer_marked_paid') and app_private.comp_contact_state(x.application_id, false) = 'available',
           'can_settle', x.status in ('owed', 'employer_marked_paid'), 'settled_at', x.settled_at) order by x.created_at desc, x.id), '[]')
    into v_w from (select r.*, j.title, j.start_at from public.compensation_records r join public.jobs j on j.id = r.job_id
                    where r.worker_id = v_uid and (r.status in ('owed', 'employer_marked_paid', 'flagged_review') or (r.status = 'received' and r.settled_at > v_now - interval '30 days'))
                    order by r.created_at desc, r.id limit p_limit) x;
  v_has_emp := exists (select 1 from public.employer_profiles where user_id = v_uid);
  if v_has_emp then
    select coalesce(sum(amount_inr), 0), count(*) into v_et, v_en from public.compensation_records where employer_id = v_uid and status in ('owed', 'employer_marked_paid');
    select count(distinct job_id) into v_ef from public.compensation_records where employer_id = v_uid and status = 'flagged_review';
    select coalesce(jsonb_agg(jsonb_build_object(
             'record_id', x.id, 'application_id', x.application_id, 'job_id', x.job_id, 'job_title', x.title, 'job_start_at', x.start_at,
             'worker_name', app_private.applicant_display_name((select p.display_name from public.profiles p where p.id = x.worker_id)),
             'amount_inr', case when x.status = 'flagged_review' then null else x.amount_inr end, 'state', app_private.comp_state(x.status, x.auto_settled), 'created_at', x.created_at,
             'contact_until', case when x.status in ('owed', 'employer_marked_paid') then x.created_at + make_interval(days => v_cd) end,
             'auto_settles_at', case when x.status in ('owed', 'employer_marked_paid') then x.created_at + make_interval(days => v_sd) end,
             'contact_state', case when x.status in ('owed', 'employer_marked_paid') then app_private.comp_contact_state(x.application_id, true) else 'none' end,
             'can_mark_paid', x.status = 'owed', 'settled_at', x.settled_at) order by x.created_at desc, x.id), '[]')
      into v_e from (select r.*, j.title, j.start_at from public.compensation_records r join public.jobs j on j.id = r.job_id
                      where r.employer_id = v_uid and (r.status in ('owed', 'employer_marked_paid', 'flagged_review') or (r.status = 'received' and r.settled_at > v_now - interval '30 days'))
                      order by r.created_at desc, r.id limit p_limit) x;
  end if;
  return jsonb_build_object('ok', true, 'as_of', v_now,
    'worker', jsonb_build_object('owed_total_inr', v_wt, 'owed_count', v_wn, 'items', v_w),
    'employer', case when v_has_emp then jsonb_build_object('owed_total_inr', v_et, 'owed_count', v_en, 'posting_blocked', v_en > 0, 'flagged_review_count', v_ef,
                                                            'cancels_late', app_private.employer_cancels_late(v_uid), 'items', v_e) end);
end $$;

-- ---------- get_job_cancel_preview: what cancelling THIS job costs, right now ----------
-- Nobody confirmed means tier 0 (S5a-Q10). workers: first name and initial with the amount each would be owed. next_tier_at: the moment the tier gets heavier (null at tier 3).
-- emergency_available: the employer still has an emergency review left (config emergency_claims_per_90d).
create function public.get_job_cancel_preview(p_job_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); j public.jobs%rowtype; v_cfg jsonb := app_private.cfg('cancel_tiers'); v_now timestamptz := app_private.clock(); v_hours numeric; v_tier int := 0; v_amt int := 0;
        v_next timestamptz; v_workers jsonb; v_pending int;
begin
  perform app_private.assert_onboarded(v_uid);
  select * into j from public.jobs where id = p_job_id;
  if not found or j.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if j.status not in ('draft', 'open', 'filled') or (j.status <> 'draft' and j.start_at <= v_now) then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  v_hours := extract(epoch from (j.start_at - v_now)) / 3600.0;
  if j.confirmed_count > 0 then v_tier := app_private.cancel_tier(v_hours); end if;
  if v_tier >= 2 then v_amt := app_private.comp_amount(j, v_tier); end if;
  v_next := case v_tier when 0 then j.start_at - make_interval(hours => (v_cfg ->> 'tier1_hours')::int) when 1 then j.start_at - make_interval(hours => (v_cfg ->> 'tier2_hours')::int)
                        when 2 then j.start_at - make_interval(hours => (v_cfg ->> 'tier3_hours')::int) end;
  if j.confirmed_count = 0 then v_next := null; end if;
  select coalesce(jsonb_agg(jsonb_build_object('display_name', app_private.applicant_display_name(p.display_name), 'amount_inr', v_amt) order by a.decided_at, a.id), '[]')
    into v_workers from public.applications a join public.profiles p on p.id = a.seeker_id where a.job_id = j.id and a.status = 'accepted';
  select count(*) into v_pending from public.applications where job_id = j.id and status = 'pending';
  return jsonb_build_object('ok', true, 'tier', v_tier, 'hours_to_start', round(v_hours, 1), 'confirmed_count', j.confirmed_count, 'backup_count', j.backup_filled, 'pending_count', v_pending,
    'percent', case v_tier when 2 then (v_cfg ->> 'pct2')::int when 3 then (v_cfg ->> 'pct3')::int else 0 end,
    'base_inr', case when v_tier >= 2 then round(app_private.comp_base(j))::int else 0 end, 'is_hourly', j.pay_type = 'per_hour',
    'per_worker_inr', v_amt, 'total_inr', v_amt * j.confirmed_count, 'cap_inr', (v_cfg ->> 'cap_inr')::int,
    'emergency_available', (select count(*) from app_private.employer_incidents where employer_id = v_uid and emergency_claimed and created_at > now() - interval '90 days') < (v_cfg ->> 'emergency_claims_per_90d')::int,
    'will_block_posting', v_tier >= 2, 'logged_on_record', v_tier >= 1, 'next_tier_at', v_next, 'workers', v_workers);
end $$;

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('my_compensation', 'written', 'S5a', true), ('get_job_cancel_preview', 'written', 'S5a', true)
  on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
