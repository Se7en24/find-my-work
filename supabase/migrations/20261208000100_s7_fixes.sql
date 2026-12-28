-- =====================================================================
-- FMW | Slice 7 round 1 fixes (D33 #9 and the security review docs/handoff/security_review_slice7_r1.md). New objects and CREATE OR REPLACE only.
--  S7-01  An employer blocking a worker who is confirmed pays the normal D15 tier (incident + compensation, same-day rescue for the worker); the block stays instant and silent.
--         A worker blocking an employer leaves with no penalty and the booking ends for good (decision_reason worker_blocked: no re-apply after an unblock).
--         The sweep no longer deletes money, dispute, rating or report alerts, and a block no longer closes the compensation contact (get_contact exception b, comp_contact_state).
--  S7-02  A blocked party gets the answers of an ordinarily ended application: get_contact NOT_ACCEPTED (not NOT_FOUND), apply_to_job JOB_NOT_OPEN, get_job shows the job as cancelled.
--  S7-03  Dismissing one report no longer releases a hold while counted reports are still open.
--  S7-04  Ban and suspend only end bookings that have not started.
--  S7-05  Ban works from the deletion grace; the Auth ban is "100 years" (not infinity) and also set for a returning banned phone; restore only removes a flag of a banned person;
--         the jobs, applications and notifications table reads need an active account (tokens live up to 30 minutes).
--  S7-06  The weekly hold cap counts only holds an admin dismissed; a per-employer lock; a hold expires after 24 h (config safety.report.hold_hours) and goes on the Founder list; the founder list sorts second.
--  Lows   report status is no longer readable by the reporter; reporter_ref is keyed; the note scrub covers other digit scripts and e-mail or UPI handles and cuts to 1000 characters first;
--         the job row is locked only once the target is reachable; report_outcome carries its space; credible_reporter has no division order hazard; get_job.applications_open respects the hold;
--         unread alerts without a dedupe key are treated like the others; underage priority needs a person target or two reporters.
-- =====================================================================
update app_private.app_config set value = jsonb_set(value, '{report,hold_hours}', '24') where key = 'safety' and not (value -> 'report' ? 'hold_hours');
revoke select (status) on public.reports from authenticated;

create function app_private.report_ref(p_reporter uuid) returns text language sql stable security definer set search_path = public, extensions, pg_temp as $$
  select 'r' || substr(encode(hmac(p_reporter::text, coalesce((select decrypted_secret from vault.decrypted_secrets where name = 'location_pepper'), 'unset'), 'sha256'), 'hex'), 1, 8) $$;
revoke execute on function app_private.report_ref(uuid) from public, anon, authenticated;

create or replace function app_private.scrub_report_text(p text) returns text language sql immutable set search_path = pg_catalog as $$
  select nullif(btrim(left(regexp_replace(regexp_replace(regexp_replace(regexp_replace(
           translate(left(coalesce(p, ''), 1000), '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹०१२३४५६७८९൦൧൨൩൪൫൬൭൮൯', '0123456789012345678901234567890123456789'),
           '(\+?\s*91[\s.\-]?)?[6-9]([\s.\-]?[0-9]){9}', ' ', 'g'), '([0-9][\s.\-]?){8,}', ' ', 'g'), '\S*@\S*', ' ', 'g'), '\s+', ' ', 'g'), 300)), '') $$;

create or replace function app_private.credible_reporter(p_reporter uuid, p_job uuid) returns boolean language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_c jsonb := app_private.cfg('safety') -> 'report'; v_d int; v_t int;
begin
  if not exists (select 1 from public.profiles p where p.id = p_reporter and p.created_at <= now() - make_interval(days => (v_c ->> 'min_account_days')::int)) then return false; end if;
  if not exists (select 1 from public.applications a where a.job_id = p_job and a.seeker_id = p_reporter and a.status in ('accepted', 'attended', 'no_show')) then return false; end if;
  if app_private.is_blocked_either(p_reporter, (select employer_id from public.jobs where id = p_job)) then return false; end if;
  select count(*) filter (where status = 'dismissed'), count(*) into v_d, v_t from public.reports where reporter_id = p_reporter;
  if v_d >= (v_c ->> 'false_min_dismissed')::int and (case when v_t > 0 then v_d::numeric / v_t else 0 end) > (v_c ->> 'false_share')::numeric then return false; end if;
  return true;
end $$;

create or replace function app_private.cancel_pair_applications(p_blocker uuid, p_blocked uuid) returns integer
language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; a public.applications%rowtype; j public.jobs%rowtype; v_n int := 0; v_keys text[] := array['']::text[]; v_freed boolean; v_by_worker boolean; v_promoted uuid; v_now timestamptz := app_private.clock();
        v_hours numeric; v_tier int; v_amt int; v_cfg jsonb := app_private.cfg('cancel_tiers');
begin
  -- every job of the pair is locked first, in id order, before any application is touched
  perform 1 from public.jobs x where x.id in (select x2.id from public.applications ap join public.jobs x2 on x2.id = ap.job_id
            where ((ap.seeker_id = p_blocker and x2.employer_id = p_blocked) or (ap.seeker_id = p_blocked and x2.employer_id = p_blocker)) and ap.status in ('pending', 'backup', 'accepted')) order by x.id for update;
  for r in select distinct x.id job_id from public.applications ap join public.jobs x on x.id = ap.job_id
            where ((ap.seeker_id = p_blocker and x.employer_id = p_blocked) or (ap.seeker_id = p_blocked and x.employer_id = p_blocker)) and ap.status in ('pending', 'backup', 'accepted') order by 1 loop
    select * into j from public.jobs where id = r.job_id for update;
    v_freed := false;
    for a in select * from public.applications ap where ap.job_id = j.id and ap.seeker_id in (p_blocker, p_blocked) and ap.seeker_id <> j.employer_id and ap.status in ('pending', 'backup', 'accepted') order by ap.id for update loop
      v_by_worker := a.seeker_id = p_blocker; v_tier := 0; v_amt := 0;
      if a.status = 'accepted' then
        if v_by_worker then                                         -- a worker leaving: no penalty, and the booking ends for good (decision_reason worker_blocked: no re-apply after an unblock)
          update public.applications set status = 'withdrawn', accepted_period = null, decided_at = v_now, decision_reason = 'worker_blocked' where id = a.id;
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
    if v_freed then
      v_promoted := app_private.promote_next_backup(j.id);
      update public.jobs set status = 'open', filled_at = null where id = j.id and status = 'filled' and confirmed_count < needed_count;
    end if;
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

create or replace function app_private.comp_contact_state(p_app uuid, p_employer_view boolean) returns text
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
  if not app_private.is_active_user(v_other) then return 'none'; end if;
  if p_employer_view and coalesce((app_private.cfg('contact') ->> 'new_employer_gate')::boolean, true) and app_private.employer_tier(r.employer_id) = 'new' and a.confirmed_at is null then
    return 'waiting_worker_confirm'; end if;
  return 'available';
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

create or replace function app_private.job_visible_to_seeker(j public.jobs) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select app_private.caller_onboarded()
     and exists (select 1 from public.seeker_profiles s where s.user_id = app_private.uid())
     and j.employer_id <> app_private.uid()                                                                                     -- never my own post (both spaces, D19)
     and (exists (select 1 from public.applications a where a.job_id = j.id and a.seeker_id = app_private.uid())
          or ((j.status = 'open' or (j.status = 'filled' and j.backup_filled < j.backup_count))
              and j.moderation_status = 'clear' and j.report_held_at is null
              and j.start_at >= app_private.clock() + make_interval(mins => coalesce((app_private.cfg('feed') ->> 'min_minutes_before_start')::int, 30))
              and app_private.is_active_user(j.employer_id) and not app_private.hiring_paused(j.employer_id)
              and not app_private.is_blocked_either(app_private.uid(), j.employer_id))) $$;

create or replace function public.get_job(p_job_id uuid, p_area_id integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare
  v_uid uuid := app_private.uid(); v_home int; j public.jobs%rowtype; ep public.employer_profiles%rowtype; a public.applications%rowtype; v_g geography; v_d double precision;
  v_bk int := app_private.band_km(); v_pub geometry; v_open boolean; v_pos int; v_max int := coalesce((app_private.cfg('limits') ->> 'apply_max_reapply')::int, 3);
begin
  if not app_private.caller_onboarded() then raise exception 'JOB_NOT_FOUND' using errcode = 'PT404'; end if;
  select s.home_area_id into v_home from public.seeker_profiles s where s.user_id = v_uid;
  if not found then raise exception 'SEEKER_PROFILE_REQUIRED' using errcode = 'PT412', hint = 'seeker'; end if;
  if p_area_id is not null and not exists (select 1 from public.areas where id = p_area_id and is_active) then raise exception 'INVALID_AREA' using errcode = 'PT422', hint = 'area'; end if;
  select * into j from public.jobs where id = p_job_id;
  if not found or not app_private.job_visible_to_seeker(j) then raise exception 'JOB_NOT_FOUND' using errcode = 'PT404'; end if;
  select * into ep from public.employer_profiles where user_id = j.employer_id;
  if not found then raise exception 'JOB_NOT_FOUND' using errcode = 'PT404'; end if;
  select * into a from public.applications where job_id = j.id and seeker_id = v_uid;
  if a.id is not null and app_private.is_blocked_either(v_uid, j.employer_id) then j.status := 'cancelled'; end if;     -- a blocked applicant sees what any applicant of a cancelled job sees
  select c.centroid::geography into v_g from public.areas c where c.id = coalesce(p_area_id, v_home) and c.is_active;
  v_pub := j.public_location::geometry;
  if v_g is not null then v_d := st_distance(j.public_location, v_g); end if;
  v_open := j.moderation_status = 'clear' and j.report_held_at is null and (j.status = 'open' or (j.status = 'filled' and j.backup_filled < j.backup_count))
            and j.start_at >= app_private.clock() + make_interval(mins => coalesce((app_private.cfg('feed') ->> 'min_minutes_before_start')::int, 30))
            and app_private.is_active_user(j.employer_id) and not app_private.hiring_paused(j.employer_id) and not app_private.is_blocked_either(v_uid, j.employer_id)
            and (a.id is null or (a.status = 'withdrawn' and a.cancel_kind is null and a.apply_count < v_max));
  if a.status = 'backup' then
    select count(*) into v_pos from public.applications b where b.job_id = j.id and b.status = 'backup' and (b.backup_at, b.id) <= (a.backup_at, a.id);
  end if;
  return jsonb_build_object(
    'job_id', j.id, 'title', j.title, 'description', j.description, 'requirements', j.requirements, 'category_slug', j.category_slug,
    'pay_type', j.pay_type, 'pay_min_inr', j.pay_min_inr, 'pay_max_inr', j.pay_max_inr, 'start_at', j.start_at, 'end_at', j.end_at,
    'needed_count', j.needed_count, 'spots_left', (j.needed_count - j.confirmed_count), 'backup_count', j.backup_count, 'backup_spots_left', (j.backup_count - j.backup_filled),
    'listing_state', case when j.status = 'open' then 'open' else 'standby_open' end,
    'location_exposure', j.location_exposure, 'public_radius_m', j.public_radius_m, 'lat', st_y(v_pub), 'lng', st_x(v_pub),     -- the PUBLISHED point only
    'distance_m', case when j.location_exposure = 'exact' and v_d is not null then (round(v_d / 100) * 100)::int end,
    'band_lo_km', case when v_d is not null then (floor(v_d / 1000.0 / v_bk) * v_bk)::int end,
    'band_hi_km', case when v_d is not null then (floor(v_d / 1000.0 / v_bk) * v_bk + v_bk)::int end,
    'area_id', j.area_id, 'area_name', (select r.name from public.areas r where r.id = j.area_id),
    'employer_name', ep.display_label, 'employer_business_type', case when ep.business_type = 'household' then null else ep.business_type end,
    'employer_rating', case when ep.rating_count > 0 then ep.rating_avg end, 'employer_rating_count', ep.rating_count, 'employer_cancels_late', app_private.employer_late_band(j.employer_id) is not null, 'employer_late_reason', app_private.employer_late_band(j.employer_id),
    'job_status', j.status, 'under_review', j.moderation_status <> 'clear', 'applications_open', v_open,
    'blocked_reason', case when a.id is null then app_private.seeker_booking_block(v_uid, j.start_at, true) end,
    'my_application', case when a.id is null then null else jsonb_build_object('application_id', a.id, 'status', a.status, 'applied_at', a.applied_at,
                         'confirmed', a.confirmed_at is not null, 'standby_position', v_pos,
                         'flag_at', case when a.status = 'accepted' and a.confirmed_at is null and a.unconfirmed_flagged_at is null then a.unconfirmed_flag_due_at end) end);
end $function$;

create or replace function public.apply_to_job(p_job_id uuid, p_message text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); v_job public.jobs%rowtype; v_app public.applications%rowtype; v_block text; v_lim jsonb := app_private.cfg('limits');
begin
  perform app_private.assert_onboarded(v_uid);
  perform app_private.rate_limit(v_uid, 'apply', (v_lim ->> 'apply_per_day')::int, interval '1 day');
  if not exists (select 1 from public.seeker_profiles where user_id = v_uid) then raise exception 'SEEKER_PROFILE_REQUIRED' using errcode = 'PT412'; end if;
  select * into v_job from public.jobs where id = p_job_id for key share;                                         -- L-09: no multixact churn on hot jobs
  -- M-04: blocked, held, removed, inactive employer, own job all look like "not found"
  if not found or v_job.moderation_status <> 'clear' or v_job.report_held_at is not null or not app_private.is_active_user(v_job.employer_id)
     or app_private.hiring_paused(v_job.employer_id) then raise exception 'JOB_NOT_FOUND' using errcode = 'PT404'; end if;
  if app_private.is_blocked_either(v_uid, v_job.employer_id) then       -- the same answers as a cancelled job (S7-02)
    if exists (select 1 from public.applications x where x.job_id = v_job.id and x.seeker_id = v_uid) then raise exception 'JOB_NOT_OPEN' using errcode = 'PT409'; end if;
    raise exception 'JOB_NOT_FOUND' using errcode = 'PT404'; end if;
  if v_job.employer_id = v_uid then raise exception 'OWN_JOB' using errcode = 'PT403'; end if;
  if v_job.start_at <= app_private.clock() then raise exception 'JOB_STARTED' using errcode = 'PT409'; end if;
  if v_job.start_at < app_private.clock() + make_interval(mins => coalesce((app_private.cfg('feed') ->> 'min_minutes_before_start')::int, 30)) then raise exception 'APPLICATIONS_CLOSED' using errcode = 'PT409'; end if;   -- G31, D28
  -- E-01: a FILLED job stays applicable while a standby slot is free, until start. This is what makes D9 work in a low-volume pilot.
  if v_job.status = 'filled' and v_job.backup_filled >= v_job.backup_count then raise exception 'JOB_FULL' using errcode = 'PT409'; end if;
  if v_job.status not in ('open','filled') then raise exception 'JOB_NOT_OPEN' using errcode = 'PT409'; end if;
  v_block := app_private.seeker_booking_block(v_uid, v_job.start_at, true);                                              -- D13
  if v_block = 'APPLICATIONS_PAUSED' then raise exception '%', v_block using errcode = 'PT403', hint = (select extract(epoch from r.paused_until)::bigint::text from public.reputation r where r.user_id = v_uid and r.role = 'seeker'); end if;   -- the end of the pause, epoch seconds
  if v_block is not null then raise exception '%', v_block using errcode = 'PT403'; end if;
  p_message := nullif(btrim(coalesce(p_message, '')), '');                                                           -- S4-Q4: three fixed codes, no free text
  if p_message is not null and p_message !~ '^(reach_on_time|have_experience|have_bike)(,(reach_on_time|have_experience|have_bike)){0,2}$' then return jsonb_build_object('ok', false, 'code', 'MESSAGE_REJECTED'); end if;
  if (select count(*) from public.applications a join public.jobs j on j.id = a.job_id where a.seeker_id = v_uid and a.status = 'pending' and j.status in ('open','filled'))
       >= (v_lim ->> 'apply_pending_max')::int then
    raise exception 'TOO_MANY_PENDING' using errcode = 'PT429'; end if;
  select * into v_app from public.applications where job_id = p_job_id and seeker_id = v_uid for update;
  if found then
    if v_app.status <> 'withdrawn' then raise exception 'ALREADY_APPLIED' using errcode = 'PT409'; end if;
    if v_app.cancel_kind is not null or v_app.decision_reason = 'worker_blocked' then raise exception 'ALREADY_WITHDRAWN' using errcode = 'PT409'; end if;     -- D-2: a confirmed cancel is final for this job
    if v_app.apply_count >= (v_lim ->> 'apply_max_reapply')::int then raise exception 'APPLY_LIMIT' using errcode = 'PT409'; end if;
    update public.applications set status = 'pending', message = left(p_message, 280), applied_at = app_private.clock(), apply_count = apply_count + 1, decision_reason = null
     where id = v_app.id returning * into v_app;
  else
    begin
      insert into public.applications(job_id, seeker_id, message) values (p_job_id, v_uid, left(p_message, 280)) returning * into v_app;
    exception when unique_violation then raise exception 'ALREADY_APPLIED' using errcode = 'PT409'; end;
  end if;
  perform app_private.touch_activity('seeker');
  perform app_private.enqueue_notification(v_job.employer_id, 'application_received', jsonb_build_object('job_id', p_job_id, 'application_id', v_app.id), 'apply:' || v_app.id || ':' || v_app.apply_count);
  return jsonb_build_object('ok', true, 'application_id', v_app.id, 'standby_only', v_job.status = 'filled');
end $function$;

create or replace function public.report_content(p_target_type text, p_target_id uuid, p_reason text, p_details text default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_enum report_reason; v_job public.jobs%rowtype; v_reach boolean := false; v_counted boolean := false; v_id uuid; v_n int; v_c jsonb := app_private.cfg('safety') -> 'report';
        v_det text; v_est boolean; v_week int; v_worker boolean := false;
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
        perform app_private.enqueue_notification(v_job.employer_id, 'job_held', jsonb_build_object('job_id', v_job.id), 'rhold:' || v_job.id || ':' || extract(epoch from now())::bigint);
      end if;
    end if;
  end if;
  return jsonb_build_object('ok', true);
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
                                      when v_open and j.report_ping_at is not null and j.report_held_at is null then 1 else 2 end pri, coalesce(r.resolved_at, r.created_at) sk, j.title jtitle, j.employer_id jemp, j.status jstatus, j.report_held_at, j.report_ping_at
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
           'employer_name', (select e.display_label from public.employer_profiles e where e.user_id = s.jemp), 'job_status', s.jstatus,
           'reason', s.reason, 'underage', s.reason = 'underage', 'counted', s.counts_toward_hold,
           'open_reports_on_target', (select count(*) from public.reports x where x.status in ('open', 'reviewing') and x.target_job_id is not distinct from s.target_job_id and x.target_user_id is not distinct from s.target_user_id),
           'counted_reporters', (select count(distinct x.reporter_id) from public.reports x where x.status in ('open', 'reviewing') and x.counts_toward_hold and x.target_job_id is not distinct from s.target_job_id and s.target_job_id is not null),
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

create or replace function public.admin_resolve_report(p_report_id uuid, p_outcome text, p_note_code text default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); r public.reports%rowtype; j public.jobs%rowtype; v_c jsonb := app_private.cfg('safety') -> 'report'; v_n int; v_released boolean := false;
begin
  if p_report_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  if p_outcome is null or p_outcome not in ('actioned', 'dismissed') then raise exception 'INVALID_OUTCOME' using errcode = 'PT422'; end if;
  if p_note_code is not null and p_note_code not in ('confirmed', 'not_a_violation', 'not_enough_info', 'handled_elsewhere', 'other') then raise exception 'INVALID_NOTE' using errcode = 'PT422'; end if;
  select * into r from public.reports where id = p_report_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if r.status in ('actioned', 'dismissed') then
    if r.status::text = p_outcome then return jsonb_build_object('ok', true, 'report_id', r.id, 'outcome', p_outcome, 'changed', false); end if;
    raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  update public.reports set status = p_outcome::report_status, resolved_at = now(), reviewed_by = v_admin, resolution_note = p_note_code where id = r.id;
  if p_outcome = 'dismissed' and r.target_job_id is not null then
    select * into j from public.jobs where id = r.target_job_id for update;
    if found and (j.report_held_at is not null or j.report_ping_at is not null) then
      select count(distinct x.reporter_id) into v_n from public.reports x where x.target_job_id = j.id and x.counts_toward_hold and x.status in ('open', 'reviewing')
         and (j.report_hold_released_at is null or x.created_at > j.report_hold_released_at);
      if v_n = 0 then                                                                   -- released only when no counted report is left open (S7-03)
        update public.jobs set report_held_at = null, report_ping_at = null, report_hold_released_at = now() where id = j.id;
        v_released := j.report_held_at is not null;
        insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details) values (v_admin, 'admin', 'report_release', 'job', j.id::text, jsonb_build_object('employer', j.employer_id));
      end if;
    end if;
  end if;
  perform app_private.enqueue_notification(r.reporter_id, 'report_outcome', jsonb_build_object('record_id', r.id, 'kind', 'reviewed', 'event', case when r.target_job_id is not null then 'seeker' when exists (select 1 from public.applications a2 join public.jobs j2 on j2.id = a2.job_id where j2.employer_id = r.reporter_id and a2.seeker_id = r.target_user_id) then 'employer' else 'seeker' end), 'rep:' || r.id);
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'resolve_report', 'report', r.id::text, jsonb_build_object('outcome', p_outcome, 'reason', r.reason::text, 'note', coalesce(p_note_code, 'none')));
  return jsonb_build_object('ok', true, 'report_id', r.id, 'outcome', p_outcome, 'changed', true, 'hold_released', v_released);
end $$;

create or replace function app_private.notification_space(p_user uuid, p_type notification_type, p_payload jsonb) returns text
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_emp uuid; v_sp text;
begin
  if p_type::text = any (array['employer_waiting','employer_approved','employer_refused','employer_call_missed','hiring_paused','hiring_resumed','application_received','application_withdrawn',
                               'worker_unconfirmed','mark_attendance_reminder','job_auto_completed','job_held','job_removed','job_published','compensation_reminder']) then return 'employer'; end if;
  if p_type::text = any (array['application_accepted','application_rejected','application_backup','backup_promoted','backup_released','confirm_attendance','worker_unaccepted',
                               'job_cancelled','job_reminder','same_day_rescue','paid_prompt','paid_reminder','compensation_owed','compensation_paid_prompt','saved_search_match','dispute_resolved',
                               'applications_paused']) then return 'seeker'; end if;
  if p_type::text = 'report_outcome' then return case when p_payload ->> 'event' in ('seeker', 'employer') then p_payload ->> 'event' when exists (select 1 from public.applications where seeker_id = p_user) then 'seeker' else 'employer' end; end if;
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
    update auth.users set banned_until = v_until where id = p_user_id;
  elsif p_action = 'unsuspend' then
    v_changed := p.suspended_until is not null; update public.profiles set suspended_until = null where id = p_user_id;
    if p.account_status = 'active' then update auth.users set banned_until = null where id = p_user_id; end if;
  else  -- restore
    v_changed := p.account_status = 'banned' or p.suspended_until is not null;
    if p.account_status not in ('banned', 'active') then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
    update public.profiles set account_status = 'active', suspended_until = null where id = p_user_id;
    update auth.users set banned_until = null where id = p_user_id;
    if v_phone is not null and p.account_status = 'banned' then delete from app_private.identity_flags where phone_hmac = app_private.phone_hmac('+' || ltrim(v_phone, '+')) and kind = 'ban'; end if;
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

create or replace function app_private.end_banned_user_bookings(p_user uuid) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare j public.jobs%rowtype; a public.applications%rowtype; v_jobs int := 0; v_apps int := 0; v_now timestamptz := app_private.clock(); r record; v_freed boolean;
begin
  -- 1) the person's own jobs (as an employer): everything ends with no penalty and no compensation; booked workers get the ordinary cancel text and the rescue sentence
  for r in select id from public.jobs where employer_id = p_user and status in ('draft', 'open', 'filled') and start_at > v_now order by id loop
    select * into j from public.jobs where id = r.id for update;
    for a in select * from public.applications ap where ap.job_id = j.id and ap.status in ('pending', 'backup', 'accepted') order by ap.id for update loop
      update public.applications set status = (case when a.status = 'pending' then 'rejected' else 'job_cancelled' end)::application_status, accepted_period = null, decided_at = v_now,
             decision_reason = case when a.status = 'pending' then 'job_closed' else decision_reason end where id = a.id;
      perform app_private.enqueue_notification(a.seeker_id, 'job_cancelled', jsonb_build_object('job_id', j.id, 'tier', 0, 'compensation_inr', 0, 'under_review', false), 'jc:' || a.id);
      if a.status = 'accepted' and j.start_at > v_now then perform app_private.start_rescue(a.seeker_id, j.id, j.start_at); end if;
      v_apps := v_apps + 1;
    end loop;
    update public.jobs set status = 'cancelled', cancelled_at = v_now, cancel_reason_code = 'account_banned', confirmed_count = 0, backup_filled = 0 where id = j.id;
    v_jobs := v_jobs + 1;
  end loop;
  -- 2) the person's own applications (as a worker): ended with no reliability event; the employer sees an ordinary withdrawal
  for r in select distinct ap.job_id id from public.applications ap join public.jobs jj on jj.id = ap.job_id where ap.seeker_id = p_user and ap.status in ('pending', 'backup', 'accepted') and jj.start_at > v_now order by 1 loop
    select * into j from public.jobs where id = r.id for update; v_freed := false;
    for a in select * from public.applications ap where ap.job_id = j.id and ap.seeker_id = p_user and ap.status in ('pending', 'backup', 'accepted') order by ap.id for update loop
      update public.applications set status = 'withdrawn', accepted_period = null where id = a.id;
      if a.status = 'accepted' then update public.jobs set confirmed_count = confirmed_count - 1 where id = j.id; v_freed := true;
        perform app_private.enqueue_notification(j.employer_id, 'application_withdrawn', jsonb_build_object('job_id', j.id, 'application_id', a.id), 'wd:' || a.id);
      elsif a.status = 'backup' then update public.jobs set backup_filled = backup_filled - 1 where id = j.id; end if;
      v_apps := v_apps + 1;
    end loop;
    if v_freed then perform app_private.promote_next_backup(j.id);
      update public.jobs set status = 'open', filled_at = null where id = j.id and status = 'filled' and confirmed_count < needed_count; end if;
  end loop;
  return jsonb_build_object('jobs', v_jobs, 'applications', v_apps);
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
      insert into app_private.reliability_events(user_id, kind, event_at)
        select new.id, 'no_show'::reliability_event_kind, now() from generate_series(1, coalesce((v_carry ->> 'no_shows')::int, 0));
      insert into app_private.reliability_events(user_id, kind, event_at)
        select new.id, 'late_cancel'::reliability_event_kind, now() from generate_series(1, coalesce((v_carry ->> 'late_cancels')::int, 0));
      perform app_private.mark_dirty(new.id, 'seeker');
    end if;
  end if;
  return new;
end $$;

-- ---------- table reads need an active account ----------
drop policy jobs_select on public.jobs;
create policy jobs_select on public.jobs for select to authenticated using (
  (select app_private.is_active_user((select app_private.uid()))) and (
  employer_id = (select app_private.uid()) or (app_private.is_applicant(id) and not app_private.is_blocked_either((select app_private.uid()), employer_id))
  or ((select app_private.caller_onboarded()) and status in ('open','filled') and moderation_status = 'clear' and report_held_at is null and app_private.is_active_user(employer_id)
      and not app_private.is_blocked_either((select app_private.uid()), employer_id))));
drop policy applications_select on public.applications;
create policy applications_select on public.applications for select to authenticated using (
  (select app_private.is_active_user((select app_private.uid()))) and (
  seeker_id = (select app_private.uid())
  or (app_private.owns_job(job_id) and not app_private.is_blocked_either((select app_private.uid()), seeker_id))));
drop policy notif_own on public.notifications;
create policy notif_own on public.notifications for select to authenticated using (user_id = (select app_private.uid()) and (select app_private.is_active_user((select app_private.uid()))));

-- ---------- a hold that nobody looked at expires ----------
create function app_private.cron_report_hold_expiry() returns integer language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0; v_h int := coalesce((app_private.cfg('safety') -> 'report' ->> 'hold_hours')::int, 24);
begin
  for r in select id, employer_id from public.jobs where report_held_at is not null and (report_held_at < now() - make_interval(hours => v_h) or start_at <= app_private.clock()) order by id for update loop
    update public.jobs set report_held_at = null, report_ping_at = now(), report_hold_released_at = now() where id = r.id;
    insert into app_private.audit_log(actor_kind, action, target_type, target_id, details) values ('system', 'report_hold_expired', 'job', r.id::text, jsonb_build_object('employer', r.employer_id));
    n := n + 1;
  end loop;
  return n;
end $$;
revoke execute on function app_private.cron_report_hold_expiry() from public, anon, authenticated;
select cron.schedule('report-hold-expiry', '*/10 * * * *', $$ select app_private.cron_report_hold_expiry() $$);

select app_private.grant_rpc_catalogue();
