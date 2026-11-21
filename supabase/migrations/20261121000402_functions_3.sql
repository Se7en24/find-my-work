-- Compensation lifecycle (D15). Posting stays blocked until every owed / employer_marked_paid record is received or waived.
create function public.employer_mark_compensation_paid(p_record_id uuid) returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_w uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  update public.compensation_records set status = 'employer_marked_paid', employer_marked_paid_at = app_private.clock(), updated_at = now()
   where id = p_record_id and employer_id = v_uid and status = 'owed' returning worker_id into v_w;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  perform app_private.enqueue_notification(v_w, 'compensation_paid_prompt', jsonb_build_object('record_id', p_record_id), 'cpp:' || p_record_id);
  return jsonb_build_object('status', 'employer_marked_paid');
end $$;

create function public.confirm_compensation_received(p_record_id uuid) returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_e uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  update public.compensation_records set status = 'received', worker_confirmed_at = app_private.clock(), settled_at = app_private.clock(), updated_at = now()
   where id = p_record_id and worker_id = v_uid and status in ('owed','employer_marked_paid') returning employer_id into v_e;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  perform app_private.enqueue_notification(v_e, 'compensation_received', jsonb_build_object('record_id', p_record_id), 'cr:' || p_record_id);
  return jsonb_build_object('status', 'received');
end $$;
create function public.waive_compensation(p_record_id uuid) returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid();
begin
  perform app_private.assert_onboarded(v_uid);
  update public.compensation_records set status = 'waived', settled_at = app_private.clock(), updated_at = now()
   where id = p_record_id and worker_id = v_uid and status in ('owed','employer_marked_paid');
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  return jsonb_build_object('status', 'waived');
end $$;

-- D17 / N-08: an unanswered "I received it" auto-settles compensation.auto_settle_days (7) after the employer marked it paid. Cron: hourly.
-- Contact for the pair ends at settlement or compensation.contact_days (7) after the record was created, whichever is first (get_contact).
-- (Deferred to the admin queue, S8: owed records older than 30 days; per-employer cap of compensation per 30 days.)
create function app_private.auto_settle_compensation() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0; v_days int := (app_private.cfg('compensation') ->> 'auto_settle_days')::int;
begin
  for r in update public.compensation_records set status = 'received', auto_settled = true, settled_at = app_private.clock(), updated_at = now()
            where status = 'employer_marked_paid' and employer_marked_paid_at < app_private.clock() - make_interval(days => v_days)
            returning id, employer_id, worker_id loop
    perform app_private.enqueue_notification(r.employer_id, 'compensation_received', jsonb_build_object('record_id', r.id, 'auto', true), 'crauto:' || r.id || ':e');
    perform app_private.enqueue_notification(r.worker_id, 'compensation_received', jsonb_build_object('record_id', r.id, 'auto', true), 'crauto:' || r.id || ':w');
    n := n + 1;
  end loop;
  return n;
end $$;


-- ====================== attendance, completion, contact, location ======================
create function public.confirm_attendance(p_application_id uuid) returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_start timestamptz;
begin
  perform app_private.assert_onboarded(v_uid);
  select j.start_at into v_start from public.applications a join public.jobs j on j.id = a.job_id
   where a.id = p_application_id and a.seeker_id = v_uid and a.status = 'accepted' and j.status in ('open','filled') and j.moderation_status = 'clear';
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_start <= app_private.clock() then raise exception 'JOB_STARTED' using errcode = 'PT409'; end if;
  update public.applications set confirmed_at = coalesce(confirmed_at, app_private.clock()) where id = p_application_id;
  return jsonb_build_object('application_id', p_application_id, 'confirmed', true);
end $$;

create function public.complete_job(p_job_id uuid, p_attendance jsonb) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_job public.jobs%rowtype; r record; v_missing int;
begin
  perform app_private.assert_onboarded(v_uid);
  if jsonb_typeof(p_attendance) <> 'array' or jsonb_array_length(p_attendance) > 200 then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;   -- L-10
  select * into v_job from public.jobs where id = p_job_id for update;
  if not found or v_job.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_job.status not in ('open','filled') or v_job.confirmed_count < 1 or v_job.moderation_status <> 'clear' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  if app_private.clock() < v_job.end_at then raise exception 'NOT_ENDED' using errcode = 'PT409'; end if;                  -- C-02: not before the end
  perform 1 from public.applications where job_id = p_job_id order by id for update;
  select count(*) into v_missing from public.applications a where a.job_id = p_job_id and a.status = 'accepted'
     and not exists (select 1 from jsonb_to_recordset(p_attendance) x(application_id uuid, attended boolean) where x.application_id = a.id);
  if v_missing > 0 then raise exception 'ATTENDANCE_INCOMPLETE' using errcode = 'PT422'; end if;
  for r in select x.application_id, x.attended from jsonb_to_recordset(p_attendance) x(application_id uuid, attended boolean) order by x.application_id loop
    -- E-02: accepted_period is KEPT for attended AND no_show (see applications_period_when_booked), so this UPDATE cannot violate the CHECK
    update public.applications set status = case when r.attended then 'attended'::application_status else 'no_show' end, attendance_marked_at = app_private.clock()
     where id = r.application_id and job_id = p_job_id and status = 'accepted';
    if found then perform app_private.record_reliability_event(a.seeker_id, a.id, p_job_id, case when r.attended then 'attended' else 'no_show' end::reliability_event_kind)
                    from public.applications a where a.id = r.application_id; end if;
  end loop;
  update public.applications set status = 'rejected', decision_reason = 'job_closed', decided_at = app_private.clock() where job_id = p_job_id and status = 'pending';
  update public.applications set status = 'released', decision_reason = 'unused_backup', decided_at = app_private.clock() where job_id = p_job_id and status = 'backup';
  update public.jobs set status = 'completed', completed_at = app_private.clock(), backup_filled = 0 where id = p_job_id;
  perform app_private.enqueue_notification(a.seeker_id, 'rate_prompt', jsonb_build_object('job_id', p_job_id, 'application_id', a.id), 'rate:' || a.id) from public.applications a where a.job_id = p_job_id and a.status = 'attended';
  perform app_private.enqueue_notification(a.seeker_id, 'paid_prompt', jsonb_build_object('job_id', p_job_id, 'application_id', a.id), 'paid:' || a.id) from public.applications a where a.job_id = p_job_id and a.status = 'attended';
  perform app_private.enqueue_notification(v_uid, 'rate_prompt', jsonb_build_object('job_id', p_job_id), 'rate:emp:' || p_job_id);
  perform app_private.mark_dirty(v_uid, 'employer');
  return jsonb_build_object('job_id', p_job_id, 'status', 'completed');
end $$;

-- Correction within lifecycle.correction_hours (48) of the FIRST marking. Period is retained, so the flip needs no exclusion re-check (E-02).
-- N-09: attendance_marked_at is NOT reset on a flip (the window cannot be slid by flipping); no flip once a rating on the application is visible;
-- flipping to attended clears a dispute that is now moot.
create function public.mark_attendance(p_application_id uuid, p_attended boolean) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_a public.applications%rowtype; v_j public.jobs%rowtype; v_now timestamptz := app_private.clock();
begin
  perform app_private.assert_onboarded(v_uid);
  select * into v_j from public.jobs where id = (select job_id from public.applications where id = p_application_id) for update;
  if not found or v_j.employer_id <> v_uid or v_j.status <> 'completed' then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into v_a from public.applications where id = p_application_id for update;
  if v_a.status not in ('attended','no_show') or v_a.attendance_marked_at < v_now - make_interval(hours => (app_private.cfg('lifecycle') ->> 'correction_hours')::int)
     or exists (select 1 from public.ratings where application_id = v_a.id and visible_at <= v_now) then
    raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  if (v_a.status = 'attended') = p_attended then return jsonb_build_object('status', v_a.status); end if;
  update public.applications set status = case when p_attended then 'attended'::application_status else 'no_show' end,
         paid_confirmed_at = case when p_attended then paid_confirmed_at else null end,
         disputed_at = case when p_attended then null else disputed_at end where id = v_a.id;
  update app_private.reliability_events set voided = true where application_id = v_a.id and kind in ('attended','no_show') and not voided;
  perform app_private.record_reliability_event(v_a.seeker_id, v_a.id, v_j.id, case when p_attended then 'attended' else 'no_show' end::reliability_event_kind);
  perform app_private.mark_dirty(v_uid, 'employer');
  return jsonb_build_object('status', case when p_attended then 'attended' else 'no_show' end);
end $$;

-- M-09 / N-09: worker disputes a no_show within lifecycle.dispute_window_days (7). Freezes the penalty (event ignored while disputed) and routes to the
-- admin queue. At most lifecycle.max_open_disputes (2) open disputes per worker.
create function public.dispute_attendance(p_application_id uuid) returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_l jsonb := app_private.cfg('lifecycle'); v_now timestamptz := app_private.clock(); v_job uuid; v_emp uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  perform pg_advisory_xact_lock(hashtextextended('dispute:' || v_uid::text, 0));
  if (select count(*) from public.applications where seeker_id = v_uid and disputed_at is not null and dispute_resolved_at is null) >= (v_l ->> 'max_open_disputes')::int then
    raise exception 'TOO_MANY_DISPUTES' using errcode = 'PT429'; end if;
  update public.applications a set disputed_at = v_now from public.jobs j
   where a.id = p_application_id and a.seeker_id = v_uid and a.status = 'no_show' and a.disputed_at is null and j.id = a.job_id
     and a.attendance_marked_at > v_now - make_interval(days => (v_l ->> 'dispute_window_days')::int) returning a.job_id, j.employer_id into v_job, v_emp;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  update app_private.reliability_events set disputed = true where application_id = p_application_id and kind = 'no_show' and not voided;
  perform app_private.mark_dirty(v_uid, 'seeker');
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id) values (v_uid, 'user', 'dispute_attendance', 'application', p_application_id::text);
  return jsonb_build_object('disputed', true);
end $$;

create function public.confirm_paid(p_application_id uuid) returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_e uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  update public.applications a set paid_confirmed_at = coalesce(a.paid_confirmed_at, app_private.clock()) from public.jobs j
   where a.id = p_application_id and a.seeker_id = v_uid and a.status = 'attended' and j.id = a.job_id and j.status = 'completed' returning j.employer_id into v_e;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  perform app_private.mark_dirty(v_e, 'employer');
  return jsonb_build_object('paid_confirmed', true);          -- trust signal only; it never gates rating (D7 clarified)
end $$;

-- Contact reveal. The window rule (until job.end_at + 48h) has exactly THREE documented exceptions, listed in ARCHITECTURE 2.4:
--   (a) exact address: end_at + location.exact_after_end_hours (6 h), see get_job_location;
--   (b) D17 compensation contact: when an employer cancel or un-accept left an UNSETTLED compensation record for THIS pair (application), the two keep each others
--       number until the record is settled or compensation.contact_days (7) after it was created, whichever is first; block, deactivation and a non-clear job still revoke it;
--   (c) the new-employer gate: an unproven (new) employer receives a workers number only after that worker taps "Yes, I am coming" (confirmed_at), also in (b).
-- N-04: the distinct-worker daily cap is taken under a per-employer advisory lock, so parallel calls cannot overshoot it.
create function public.get_contact(p_application_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); a public.applications%rowtype; j public.jobs%rowtype; v_other uuid; v_phone text; v_c jsonb := app_private.cfg('contact');
        v_comp jsonb := app_private.cfg('compensation'); v_exp timestamptz; v_n int; v_now timestamptz := app_private.clock(); v_cr public.compensation_records%rowtype; v_via text := 'window';
begin
  perform app_private.assert_onboarded(v_uid);
  select * into a from public.applications where id = p_application_id;
  select * into j from public.jobs where id = a.job_id;
  if a.id is null or v_uid not in (a.seeker_id, j.employer_id) or app_private.is_blocked_either(a.seeker_id, j.employer_id) then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if a.status in ('accepted','attended') and j.status <> 'cancelled' and j.moderation_status = 'clear' then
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

-- D12: exact address unlocks on acceptance (confirmed slot only; backups get nothing until promoted).
create function public.get_job_location(p_application_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); a public.applications%rowtype; j public.jobs%rowtype; jp app_private.job_private%rowtype;
begin
  perform app_private.assert_onboarded(v_uid);
  select * into a from public.applications where id = p_application_id and seeker_id = v_uid;
  select * into j from public.jobs where id = a.job_id;
  if a.id is null or a.status not in ('accepted','attended') or j.status = 'cancelled' or j.moderation_status <> 'clear'
     or app_private.is_blocked_either(v_uid, j.employer_id)
     or app_private.clock() > j.end_at + make_interval(hours => (app_private.cfg('location') ->> 'exact_after_end_hours')::int) then
    raise exception 'NOT_ACCEPTED' using errcode = 'PT403'; end if;
  select * into jp from app_private.job_private where job_id = j.id;
  return jsonb_build_object('lat', st_y(jp.location::geometry), 'lng', st_x(jp.location::geometry), 'address_hint', jp.address_hint);
end $$;

create function public.submit_rating(p_application_id uuid, p_stars int, p_tag text default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_a public.applications%rowtype; v_j public.jobs%rowtype; v_dir rating_direction; v_ratee uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  select * into v_a from public.applications where id = p_application_id for update;                       -- M-02: serialises the two raters, reveal cannot be missed
  select * into v_j from public.jobs where id = v_a.job_id;
  if v_a.id is null or v_uid not in (v_a.seeker_id, v_j.employer_id) then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_j.status <> 'completed' or v_a.status <> 'attended' then raise exception 'NOT_RATEABLE' using errcode = 'PT409'; end if;   -- completed + attended; PAID is NOT required
  if app_private.clock() >= v_j.completed_at + make_interval(days => (app_private.cfg('lifecycle') ->> 'rating_window_days')::int) then raise exception 'RATING_WINDOW_CLOSED' using errcode = 'PT409'; end if;
  if p_stars not between 1 and 5 then raise exception 'INVALID_STARS' using errcode = 'PT422'; end if;
  if v_uid = v_j.employer_id then v_dir := 'employer_to_seeker'; v_ratee := v_a.seeker_id; else v_dir := 'seeker_to_employer'; v_ratee := v_j.employer_id; end if;
  if p_tag is not null and not exists (select 1 from public.rating_tags where slug = p_tag and direction = v_dir and is_active) then raise exception 'INVALID_TAG' using errcode = 'PT422'; end if;
  begin
    insert into public.ratings(application_id, job_id, rater_id, ratee_id, direction, stars, tag_slug, visible_at)
    values (p_application_id, v_j.id, v_uid, v_ratee, v_dir, p_stars, p_tag, v_j.completed_at + make_interval(days => (app_private.cfg('lifecycle') ->> 'rating_window_days')::int));
  exception when unique_violation then raise exception 'ALREADY_RATED' using errcode = 'PT409'; end;
  if exists (select 1 from public.ratings where application_id = p_application_id and rater_id <> v_uid) then
    update public.ratings set visible_at = app_private.clock() where application_id = p_application_id;
    perform app_private.mark_dirty(v_ratee, case when v_dir = 'employer_to_seeker' then 'seeker' else 'employer' end::app_mode);
    perform app_private.mark_dirty(v_uid, case when v_dir = 'employer_to_seeker' then 'employer' else 'seeker' end::app_mode);
    perform app_private.enqueue_notification(v_ratee, 'rating_revealed', jsonb_build_object('application_id', p_application_id), 'revealed:' || p_application_id || ':' || v_ratee);
    perform app_private.enqueue_notification(v_uid, 'rating_revealed', jsonb_build_object('application_id', p_application_id), 'revealed:' || p_application_id || ':' || v_uid);
  end if;
  return jsonb_build_object('submitted', true);
end $$;

-- D-9: ratings that became visible by TIME (7 days, one-sided) are never marked dirty by submit_rating, so reputation would never include them.
-- Cron every 10 minutes. Idempotent.
create function app_private.fold_visible_ratings() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0; v_now timestamptz := app_private.clock();
begin
  for r in select id, ratee_id, direction from public.ratings where visible_at <= v_now and reputation_applied_at is null order by id limit 500 for update skip locked loop
    perform app_private.mark_dirty(r.ratee_id, (case when r.direction = 'employer_to_seeker' then 'seeker' else 'employer' end)::app_mode);
    update public.ratings set reputation_applied_at = v_now where id = r.id;
    n := n + 1;
  end loop;
  return n;
end $$;

-- ====================== feed ======================
-- N-20: no argument (an argument would be an oracle on other users rescue windows).
create function app_private.active_rescue_day() returns date language sql stable security definer set search_path = public, pg_temp as $$
  select ist_day from app_private.rescue_windows where user_id = app_private.uid() and expires_at > app_private.clock() order by ist_day limit 1 $$;
grant execute on function app_private.active_rescue_day() to authenticated;

-- SECURITY INVOKER: RLS applies. Reads only column-granted fields (public_location, never the exact point). Needs NO access to reputation (employer stats are on employer_profiles).
-- Keyset paging: the next page is requested with (rescue_rank, ist_day, sort_dist_m, job_id) of the LAST row returned. sort_dist_m is the distance to the published point rounded to 100 m,
-- so the cursor is complete for exact AND approximate jobs (found by pgTAP: with the unrounded sort key and no returned cursor column, page 2 repeated row 1 and approximate jobs had no cursor at all).
-- D12: distance and band are computed from the PUBLISHED point, so band edges can only ever triangulate the published centre. Band width = location.band_km (2).
-- E-01: filled jobs with a free standby slot are listed (listing_state = standby_open). D15/N-15: rescue-day jobs rank first, but ONLY for employers that are
-- verified/established or already have a released job. N-17: an un-onboarded or inactive caller gets an empty feed.
create function public.nearby_jobs(
  p_lat double precision, p_lng double precision, p_radius_m integer default 10000,
  p_date_from date default null, p_date_to date default null, p_category_slugs text[] default null,
  p_pay_min integer default null, p_pay_type pay_type default null, p_limit integer default 20,
  p_after_rank int default null, p_after_day date default null, p_after_dist integer default null, p_after_id uuid default null)
returns table (job_id uuid, title text, category_slug text, pay_type pay_type, pay_min_inr int, pay_max_inr int, start_at timestamptz, end_at timestamptz,
  listing_state text, spots_left int, backup_spots_left int, location_exposure text, public_radius_m int, lat double precision, lng double precision,
  distance_m int, band_lo_km int, band_hi_km int, area_id int, employer_id uuid, employer_name text, employer_rating numeric, employer_rating_count int,
  photo_path text, ist_day date, rescue_rank int, sort_dist_m int)
language sql stable security invoker set search_path = public, extensions, pg_temp as $$
  with me as (select st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography g,
                     app_private.active_rescue_day() rday, app_private.band_km() bk, app_private.clock() t0)
  select q.id, q.title, q.category_slug, q.pay_type, q.pay_min_inr, q.pay_max_inr, q.start_at, q.end_at, q.listing_state, q.spots_left, q.backup_spots_left,
         q.location_exposure, q.public_radius_m, q.lat, q.lng, q.distance_m, q.band_lo_km, q.band_hi_km, q.area_id, q.employer_id, q.employer_name,
         q.employer_rating, q.employer_rating_count, q.photo_path, q.ist_day, q.rescue_rank, q.dist from (
    select j.id, j.title, j.category_slug, j.pay_type, j.pay_min_inr, j.pay_max_inr, j.start_at, j.end_at,
           case when j.status = 'open' then 'open' else 'standby_open' end,
           (j.needed_count - j.confirmed_count)::int, (j.backup_count - j.backup_filled)::int, j.location_exposure, j.public_radius_m,
           st_y(j.public_location::geometry), st_x(j.public_location::geometry),
           case when j.location_exposure = 'exact' then (round(st_distance(j.public_location, me.g) / 100) * 100)::int end,
           (floor(st_distance(j.public_location, me.g) / 1000.0 / me.bk) * me.bk)::int, (floor(st_distance(j.public_location, me.g) / 1000.0 / me.bk) * me.bk + me.bk)::int,
           j.area_id, j.employer_id, ep.business_name, ep.rating_avg, ep.rating_count, j.photo_path, (j.start_at at time zone 'Asia/Kolkata')::date,
           case when me.rday is not null and (j.start_at at time zone 'Asia/Kolkata')::date = me.rday and j.status = 'open' and app_private.rescue_boost_ok(j.employer_id) then 0 else 1 end,
           (round(st_distance(j.public_location, me.g) / 100) * 100)::int       -- sort key AND client cursor (returned as sort_dist_m): rounded to 100 m so the cursor needs no hidden value
      from me, public.jobs j join public.employer_profiles ep on ep.user_id = j.employer_id
     where app_private.caller_onboarded()
       and j.status in ('open','filled') and j.moderation_status = 'clear' and j.start_at > me.t0
       and (j.status = 'open' or j.backup_filled < j.backup_count)
       and st_dwithin(j.public_location, me.g, least(p_radius_m, 50000))
       and (p_date_from is null or j.start_at >= (p_date_from::timestamp at time zone 'Asia/Kolkata'))
       and (p_date_to   is null or j.start_at <  ((p_date_to + 1)::timestamp at time zone 'Asia/Kolkata'))
       and (p_category_slugs is null or j.category_slug = any (p_category_slugs))
       and (p_pay_min is null or j.pay_max_inr >= p_pay_min) and (p_pay_type is null or j.pay_type = p_pay_type)
  ) q(id, title, category_slug, pay_type, pay_min_inr, pay_max_inr, start_at, end_at, listing_state, spots_left, backup_spots_left, location_exposure, public_radius_m,
      lat, lng, distance_m, band_lo_km, band_hi_km, area_id, employer_id, employer_name, employer_rating, employer_rating_count, photo_path, ist_day, rescue_rank, dist)
  where (p_after_id is null or (q.rescue_rank, q.ist_day, q.dist, q.id) > (p_after_rank, p_after_day, p_after_dist, p_after_id))
  order by q.rescue_rank, q.ist_day, q.dist, q.id
  limit least(p_limit, 50)
$$;

-- ====================== lifecycle (cron targets) ======================
-- Releases unused backups at job start (credit, no penalty). Job lock first, status re-checked after the lock (L-03c).
create function app_private.release_unused_backups() returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare j record; r record; v_status job_status;
begin
  for j in select id from public.jobs where status in ('open','filled') and start_at <= app_private.clock() and backup_filled > 0 order by id loop
    select status into v_status from public.jobs where id = j.id for update;
    if v_status not in ('open','filled') then continue; end if;
    for r in update public.applications set status = 'released', decision_reason = 'unused_backup', decided_at = app_private.clock()
              where job_id = j.id and status = 'backup' returning id, seeker_id loop
      perform app_private.record_reliability_event(r.seeker_id, r.id, j.id, 'backup_credit');
      perform app_private.enqueue_notification(r.seeker_id, 'backup_released', jsonb_build_object('job_id', j.id, 'application_id', r.id), 'brel:' || r.id);
    end loop;
    update public.jobs set backup_filled = 0 where id = j.id;
  end loop;
end $$;

-- D11: reminders to the employer at end+24h and end+48h; at end+72h the job auto-completes: accepted workers stay accepted, NO reliability
-- event, NO ratings, NO paid prompt. Also: open job whose start passed with nobody confirmed -> cancelled (expired, no incident).
create function app_private.run_job_lifecycle() returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare j record; v_l jsonb := app_private.cfg('lifecycle'); v_now timestamptz := app_private.clock(); v_status job_status;
begin
  for j in select id, employer_id, end_at, confirmed_count, start_at from public.jobs where status in ('open','filled') order by id loop
    select status into v_status from public.jobs where id = j.id for update;
    if v_status not in ('open','filled') then continue; end if;
    if j.confirmed_count = 0 and j.start_at <= v_now then
      update public.applications set status = 'rejected', decision_reason = 'job_closed', decided_at = app_private.clock() where job_id = j.id and status = 'pending';
      update public.applications set status = 'job_cancelled', decided_at = app_private.clock() where job_id = j.id and status = 'backup';
      update public.jobs set status = 'cancelled', cancelled_at = app_private.clock(), cancel_reason_code = 'expired', auto_closed = true, backup_filled = 0 where id = j.id;
    elsif j.confirmed_count > 0 then
      if v_now >= j.end_at + make_interval(hours => (v_l -> 'attendance_reminder_hours' ->> 0)::int) then
        perform app_private.enqueue_notification(j.employer_id, 'mark_attendance_reminder', jsonb_build_object('job_id', j.id, 'n', 1), 'attn1:' || j.id); end if;
      if v_now >= j.end_at + make_interval(hours => (v_l -> 'attendance_reminder_hours' ->> 1)::int) then
        perform app_private.enqueue_notification(j.employer_id, 'mark_attendance_reminder', jsonb_build_object('job_id', j.id, 'n', 2), 'attn2:' || j.id); end if;
      if v_now >= j.end_at + make_interval(hours => (v_l ->> 'auto_complete_hours')::int) then
        update public.applications set status = 'rejected', decision_reason = 'job_closed', decided_at = app_private.clock() where job_id = j.id and status = 'pending';
        update public.applications set status = 'released', decision_reason = 'unused_backup', decided_at = app_private.clock() where job_id = j.id and status = 'backup';
        update public.jobs set status = 'completed', completed_at = app_private.clock(), auto_closed = true, backup_filled = 0 where id = j.id;
        perform app_private.enqueue_notification(j.employer_id, 'job_auto_completed', jsonb_build_object('job_id', j.id), 'autoc:' || j.id);
        perform app_private.mark_dirty(j.employer_id, 'employer');
      end if;
    end if;
  end loop;
end $$;

-- ====================== RPC catalogue (the ONLY public functions granted to `authenticated`) ======================
-- status written = body in this file; spec_only = signature and rules in ARCHITECTURE section 5 / Appendix B, body written in `slice` with pgTAP first.
-- CI gate 9 keeps this honest: a written row without a function, or a spec_only row that already has one, is a violation.
insert into app_private.rpc_catalogue(name, status, slice, in_scope) values
  -- written
  ('get_public_config','written','S0',true),('accept_terms','written','S1',true),('complete_onboarding','written','S1',true),
  ('upsert_seeker_profile','written','S1',true),('upsert_employer_profile','written','S1',true),('update_profile','written','S1',true),('set_active_mode','written','S1',true),
  ('post_job','written','S2',true),('nearby_jobs','written','S3',true),
  ('apply_to_job','written','S4',true),('decide_application','written','S4',true),('withdraw_application','written','S4',true),('unaccept_worker','written','S4',true),
  ('get_contact','written','S4',true),('get_job_location','written','S4',true),('confirm_attendance','written','S4',true),
  ('cancel_job','written','S5a',true),('complete_job','written','S5a',true),('mark_attendance','written','S5a',true),
  ('employer_mark_compensation_paid','written','S5a',true),('confirm_compensation_received','written','S5a',true),('waive_compensation','written','S5a',true),
  ('confirm_paid','written','S6',true),('submit_rating','written','S6',true),('dispute_attendance','written','S6',true),
  -- spec_only, in scope
  ('get_my_admin_role','spec_only','S2',true),('admin_verify_employer','spec_only','S2',true),('admin_approve_job','spec_only','S2',true),('admin_remove_job','spec_only','S2',true),
  ('get_job','spec_only','S3',true),
  ('my_applications','spec_only','S4',true),('list_applicants','spec_only','S4',true),('list_my_contact_reveals','spec_only','S4',true),
  ('edit_job','spec_only','S5a',true),('respond_job_edit','spec_only','S5a',true),('my_compensation','spec_only','S5a',true),
  ('register_device','spec_only','S5b',true),('unregister_device','spec_only','S5b',true),('rescue_jobs','spec_only','S5b',true),
  ('list_notifications','spec_only','S5b',true),('mark_notifications_read','spec_only','S5b',true),('delete_notifications','spec_only','S5b',true),('unread_count','spec_only','S5b',true),
  ('pending_ratings','spec_only','S6',true),('get_ratings','spec_only','S6',true),('get_public_profile','spec_only','S6',true),('admin_resolve_dispute','spec_only','S6',true),
  ('report_content','spec_only','S7',true),('block_user','spec_only','S7',true),('unblock_user','spec_only','S7',true),('list_blocks','spec_only','S7',true),
  ('export_my_data','spec_only','S7',true),('request_account_deletion','spec_only','S7',true),('cancel_account_deletion','spec_only','S7',true),('admin_resolve_report','spec_only','S7',true),
  ('admin_review_queue','spec_only','S8',true),('admin_user_action','spec_only','S8',true),('admin_get_contact','spec_only','S8',true),('admin_flag_minor','spec_only','S8',true),
  ('admin_resolve_cancel_review','spec_only','S8',true),('admin_upsert_reference','spec_only','S8',true),('admin_metrics','spec_only','S8',true),
  -- spec_only, deferred out of the pilot (SPEC section 12, D17)
  ('set_photo','spec_only','Deferred',false),('map_jobs','spec_only','Deferred',false),('repost_job','spec_only','Deferred',false),
  ('upsert_saved_search','spec_only','Deferred',false),('delete_saved_search','spec_only','Deferred',false);
select app_private.grant_rpc_catalogue();

-- Internal functions still without a body (not RPCs; listed in ARCHITECTURE Appendix B): purge_user (S7), match_saved_searches (Deferred),
-- the full apply_retention (24-month blanking, counsel figures; S7), the Edge-side account-purge/photo-reencode/push-dispatcher (S5b/S7).
-- Written in v0.3 because earlier slices need them: reconcile_counters, apply_retention (short-lived data only), kick_account_purge (guarded no-op locally),
-- fold_visible_ratings, auto_settle_compensation, release_held_job, set_employer_verified (05_cron_auth.sql and above).
