-- =====================================================================
-- FMW | D34 part 1 (docs/handoff/security_review_slice7_final.md): H-1, H-2, M-2, L-1. Expand-only.
--  H-1  a block never changes an application on a job that has started (the block itself is stored); a worker blocking before the start records the same early / late event as
--       withdraw_application (free inside the free-withdraw window); get_block_preview(p_user_id) shows that cost before the confirm; list_applicants keeps showing a blocked worker who is
--       still confirmed on a STARTED job so the employer can mark attendance.
--  H-2  admin_resolve_report('actioned') on a job report keeps the job hidden for good (jobs.report_actioned_at; the 24 h hold expiry and a later dismissal skip it);
--       admin_list_reports returns employer_id, hiring_paused, job_removed, job_removable, job_actioned. The admin page calls the EXISTING admin_remove_job, admin_set_hiring_pause, admin_user_action.
--  M-2  admin restore clears deletion_requested_at and the open deletion_ledger row.
--  L-1  reportable_party no longer depends on a block (no oracle); get_job and my_applications show a blocked worker's ended application exactly like an ordinary cancel.
-- =====================================================================
alter table public.jobs add column report_actioned_at timestamptz;
create function app_private.contact_party_ok(p_other uuid, p_started boolean) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select app_private.is_active_user(p_other) or (p_started and exists (select 1 from public.profiles p where p.id = p_other and p.account_status = 'pending_deletion')) $$;
revoke execute on function app_private.contact_party_ok(uuid, boolean) from public, anon, authenticated;



create or replace function app_private.cancel_pair_applications(p_blocker uuid, p_blocked uuid) returns integer
language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; a public.applications%rowtype; j public.jobs%rowtype; v_n int := 0; v_keys text[] := array['']::text[]; v_freed boolean; v_by_worker boolean; v_promoted uuid; v_now timestamptz := app_private.clock();
        v_hours numeric; v_tier int; v_amt int; v_cfg jsonb := app_private.cfg('cancel_tiers'); v_rel jsonb := app_private.cfg('reliability'); v_kind text; v_free boolean;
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

create or replace function app_private.reportable_party(p_viewer uuid, p_other uuid) returns uuid language sql stable security definer set search_path = public, pg_temp as $$
  select p_other where p_viewer is not null and p_other is not null and p_other <> p_viewer
     and exists (select 1 from public.applications a join public.jobs j on j.id = a.job_id where (a.seeker_id = p_viewer and j.employer_id = p_other) or (j.employer_id = p_viewer and a.seeker_id = p_other))
     and not exists (select 1 from app_private.admin_roles r where r.user_id = p_other and r.revoked_at is null)
     and exists (select 1 from public.profiles pp where pp.id = p_other and pp.account_status <> 'deleted') $$;

-- block preview: what blocking this person would do to the caller's own bookings with them, before the confirm
create function public.get_block_preview(p_user_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_now timestamptz := app_private.clock(); v_rel jsonb := app_private.cfg('reliability'); v_cfg jsonb := app_private.cfg('cancel_tiers');
        v_items jsonb := '[]'; r record; v_tier int; v_hours numeric; v_started int; v_blocked boolean;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_user_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  v_blocked := exists (select 1 from public.blocks where blocker_id = v_uid and blocked_id = p_user_id);
  if p_user_id = v_uid or exists (select 1 from app_private.admin_roles x where x.user_id = p_user_id and x.revoked_at is null)
     or not (v_blocked or exists (select 1 from public.applications a join public.jobs j on j.id = a.job_id where (a.seeker_id = v_uid and j.employer_id = p_user_id) or (j.employer_id = v_uid and a.seeker_id = p_user_id))) then
    raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if not v_blocked then
    for r in select a.*, j.title, j.start_at jstart, j.employer_id jemp from public.applications a join public.jobs j on j.id = a.job_id
              where ((a.seeker_id = v_uid and j.employer_id = p_user_id) or (j.employer_id = v_uid and a.seeker_id = p_user_id)) and a.status in ('pending', 'backup', 'accepted') and j.start_at > v_now
              order by j.start_at, a.id loop
      if r.seeker_id = v_uid then            -- the caller is the worker
        v_items := v_items || jsonb_build_object('application_id', r.id, 'job_id', r.job_id, 'job_title', r.title, 'start_at', r.jstart, 'status', r.status, 'as', 'worker',
          'effect', case when r.status <> 'accepted' then 'none'
                         when greatest(coalesce(r.promoted_at, '-infinity'), coalesce(r.decided_at, '-infinity')) > v_now - make_interval(hours => (v_rel ->> 'free_withdraw_hours')::int) then 'none'
                         when r.jstart - v_now < make_interval(hours => (v_rel ->> 'late_cancel_hours')::int) then 'late' else 'early' end,
          'tier', 0, 'compensation_inr', 0);
      else                                    -- the caller is the employer
        v_hours := extract(epoch from (r.jstart - v_now)) / 3600.0; v_tier := case when r.status = 'accepted' then app_private.cancel_tier(v_hours) else 0 end;
        v_items := v_items || jsonb_build_object('application_id', r.id, 'job_id', r.job_id, 'job_title', r.title, 'start_at', r.jstart, 'status', r.status, 'as', 'employer', 'effect', null,
          'tier', v_tier, 'compensation_inr', case when v_tier >= 2 and coalesce((v_cfg ->> 'unaccept_compensation')::boolean, false) then app_private.comp_amount((select jj from public.jobs jj where jj.id = r.job_id), v_tier) else 0 end);
      end if;
    end loop;
  end if;
  select count(*) into v_started from public.applications a join public.jobs j on j.id = a.job_id
   where ((a.seeker_id = v_uid and j.employer_id = p_user_id) or (j.employer_id = v_uid and a.seeker_id = p_user_id)) and a.status in ('pending', 'backup', 'accepted') and j.start_at <= v_now;
  return jsonb_build_object('ok', true, 'user_id', p_user_id, 'already_blocked', v_blocked, 'items', v_items, 'started_left_alone', v_started);
end $$;
insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('get_block_preview', 'written', 'S7', true) on conflict (name) do update set status = 'written';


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
  if a.id is not null and a.status not in ('accepted', 'attended', 'no_show') and app_private.is_blocked_either(v_uid, j.employer_id) then j.status := 'cancelled'; end if;     -- a blocked applicant sees what any applicant of a cancelled job sees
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
    'employer_id', app_private.reportable_party(v_uid, j.employer_id), 'employer_name', ep.display_label, 'employer_business_type', case when ep.business_type = 'household' then null else ep.business_type end,
    'employer_rating', case when ep.rating_count > 0 then ep.rating_avg end, 'employer_rating_count', ep.rating_count, 'employer_cancels_late', app_private.employer_late_band(j.employer_id) is not null, 'employer_late_reason', app_private.employer_late_band(j.employer_id),
    'job_status', j.status, 'under_review', j.moderation_status <> 'clear', 'applications_open', v_open,
    'blocked_reason', case when a.id is null then app_private.seeker_booking_block(v_uid, j.start_at, true) end,
    'my_application', case when a.id is null then null else jsonb_build_object('application_id', a.id, 'status', a.status, 'applied_at', a.applied_at,
                         'confirmed', a.confirmed_at is not null, 'standby_position', v_pos,
                         'flag_at', case when a.status = 'accepted' and a.confirmed_at is null and a.unconfirmed_flagged_at is null then a.unconfirmed_flag_due_at end) end);
end $function$;

create or replace function public.my_applications(p_bucket text DEFAULT NULL::text, p_limit integer DEFAULT 30, p_after_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_after_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); v_max int := coalesce((app_private.cfg('apply') ->> 'page_max')::int, 50); v_now timestamptz := app_private.clock(); v_items jsonb; v_next jsonb; v_counts jsonb;
        v_desc boolean := coalesce(p_bucket, 'all') in ('pending', 'done', 'closed', 'all'); v_rel jsonb := app_private.cfg('reliability'); v_c jsonb := app_private.cfg('contact');
begin
  perform app_private.assert_onboarded(v_uid);
  if p_limit is null or p_limit not between 1 and v_max then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  if p_bucket is not null and p_bucket not in ('confirmed', 'pending', 'standby', 'done', 'closed') then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'bucket'; end if;
  if (p_after_at is null) <> (p_after_id is null) then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end if;

  with m as (
    select a.*, j.title, j.category_slug, j.pay_type, j.pay_min_inr, j.pay_max_inr, j.start_at, j.end_at, j.status jstatus, j.moderation_status jmod, j.location_exposure, j.area_id, j.employer_id,
           j.backup_filled, j.confirmed_count, j.needed_count, j.completed_at jcompleted, j.auto_closed jauto,
           case when a.status = 'accepted' and j.status in ('open', 'filled') then 'confirmed'
                when a.status in ('attended', 'no_show') or (a.status = 'accepted' and j.status = 'completed') then 'done'
                when a.status = 'pending' and j.status in ('open', 'filled') and j.start_at > v_now then 'pending'
                when a.status = 'backup' and j.status in ('open', 'filled') and j.start_at > v_now then 'standby'
                else 'closed' end bucket
      from public.applications a join public.jobs j on j.id = a.job_id where a.seeker_id = v_uid),
  c as (select jsonb_build_object('confirmed', count(*) filter (where bucket = 'confirmed'), 'pending', count(*) filter (where bucket = 'pending'),
                                  'standby', count(*) filter (where bucket = 'standby'), 'done', count(*) filter (where bucket = 'done'), 'closed', count(*) filter (where bucket = 'closed')) x from m),
  q as (
    select m.*, case when m.bucket in ('confirmed', 'standby') and p_bucket is not null then m.start_at when m.bucket = 'pending' and p_bucket = 'pending' then m.applied_at when m.bucket = 'done' and p_bucket = 'done' then m.end_at else m.updated_at end sk
      from m where (p_bucket is null or m.bucket = p_bucket)),
  r as (select q.*, row_number() over (order by (case when v_desc then q.sk end) desc nulls last, (case when v_desc then q.id end) desc nulls last, (case when not v_desc then q.sk end) asc nulls last, (case when not v_desc then q.id end) asc) rn from q
         where p_after_id is null or (case when v_desc then (q.sk, q.id) < (p_after_at, p_after_id) else (q.sk, q.id) > (p_after_at, p_after_id) end)),
  s as (select r.* from r where r.rn <= p_limit + 1)
  select (select x from c),
         coalesce(jsonb_agg(jsonb_build_object(
           'application_id', s.id, 'job_id', s.job_id, 'bucket', s.bucket, 'status', s.status, 'applied_at', s.applied_at, 'decided_at', s.decided_at,
           'job', jsonb_build_object('title', s.title, 'category_slug', s.category_slug, 'pay_type', s.pay_type, 'pay_min_inr', s.pay_min_inr, 'pay_max_inr', s.pay_max_inr,
                                     'start_at', s.start_at, 'end_at', s.end_at, 'job_status', case when s.status in ('withdrawn', 'job_cancelled', 'rejected', 'released') and app_private.is_blocked_either(v_uid, s.employer_id) then 'cancelled' else s.jstatus end, 'under_review', s.jmod <> 'clear', 'location_exposure', s.location_exposure,
                                     'area_name', (select ar.name from public.areas ar where ar.id = s.area_id)),
           'employer_id', app_private.reportable_party(v_uid, s.employer_id), 'employer_name', (select ep.display_label from public.employer_profiles ep where ep.user_id = s.employer_id),
           'standby_position', case when s.status = 'backup' then (select count(*) from public.applications b where b.job_id = s.job_id and b.status = 'backup' and (b.backup_at, b.id) <= (s.backup_at, s.id)) end,
           'moved_up', s.promoted_at is not null and s.status = 'accepted',
           'can_confirm', s.status = 'accepted' and s.confirmed_at is null and s.start_at > v_now and s.jmod = 'clear' and s.jstatus in ('open', 'filled'),
           'confirmed_at', s.confirmed_at,
           'paid_state', case when s.status = 'attended' then case when s.paid_confirmed_at is not null then 'yes' when s.paid_not_yet_at is not null then 'not_yet' else 'none' end end,
           'rated', s.status = 'attended' and exists (select 1 from public.ratings rt where rt.application_id = s.id and rt.direction = 'seeker_to_employer'),
           'can_rate', s.status = 'attended' and s.jstatus = 'completed' and v_now <= app_private.rating_closes_at(s.rating_basis_at, s.jcompleted)
                       and not exists (select 1 from public.ratings rt where rt.application_id = s.id and rt.direction = 'seeker_to_employer'),
           'rate_until', case when s.status = 'attended' and s.jstatus = 'completed' and v_now <= app_private.rating_closes_at(s.rating_basis_at, s.jcompleted)
                                   and not exists (select 1 from public.ratings rt where rt.application_id = s.id and rt.direction = 'seeker_to_employer') then app_private.rating_closes_at(s.rating_basis_at, s.jcompleted) end,
           'dispute_state', case when s.disputed_at is null then null when s.dispute_resolved_at is null then 'open' when s.dispute_outcome = 'corrected_by_employer' then 'corrected' else s.dispute_outcome end,
           'can_dispute', s.status = 'no_show' and s.disputed_at is null and s.jstatus = 'completed' and v_now <= s.jcompleted + make_interval(days => (app_private.cfg('lifecycle') ->> 'dispute_window_days')::int),
           'flag_at', case when s.status = 'accepted' and s.confirmed_at is null and s.unconfirmed_flagged_at is null and s.bucket = 'confirmed' then s.unconfirmed_flag_due_at end,
           'cancel_action', case when s.bucket = 'pending' then 'withdraw' when s.bucket = 'standby' then 'leave_standby' when s.bucket = 'confirmed' and s.start_at > v_now then 'cancel_booking' end,
           'contact_allowed', (s.status in ('accepted', 'attended') and s.jstatus <> 'cancelled' and s.jmod = 'clear' and v_now <= s.end_at + make_interval(hours => (v_c ->> 'window_hours_after_end')::int)
                              and app_private.contact_party_ok(s.employer_id, s.start_at <= v_now)) or (s.status not in ('accepted', 'attended') and app_private.comp_contact_state(s.id, false) = 'available'),
           'contact_expires_at', case when s.status in ('accepted', 'attended') then s.end_at + make_interval(hours => (v_c ->> 'window_hours_after_end')::int)
                             else (select cr.created_at + make_interval(days => (app_private.cfg('compensation') ->> 'contact_days')::int) from public.compensation_records cr
                                    where cr.application_id = s.id and cr.status in ('owed', 'employer_marked_paid') order by cr.created_at desc limit 1) end,
           'notes', to_jsonb(app_private.note_codes(s.message)),
           'was_booked', s.booked_at is not null or exists (select 1 from public.compensation_records cr where cr.application_id = s.id),
           'compensation_id', (select cr.id from public.compensation_records cr where cr.application_id = s.id and cr.status in ('owed', 'employer_marked_paid', 'flagged_review', 'received') order by cr.created_at desc limit 1),
           'compensation_status', (select app_private.comp_state(cr.status, cr.auto_settled) from public.compensation_records cr where cr.application_id = s.id order by cr.created_at desc limit 1),
           'compensation_inr', (select case when cr.status in ('flagged_review', 'waived', 'void') then null else cr.amount_inr end from public.compensation_records cr where cr.application_id = s.id order by cr.created_at desc limit 1),
           'outcome', case when s.status = 'attended' then 'attended' when s.status = 'no_show' then 'no_show' when s.bucket = 'done' then 'not_marked' end,
           'awaiting_completion', s.status = 'accepted' and s.jstatus in ('open', 'filled') and s.end_at <= v_now,
           'completed_at', s.jcompleted, 'closed_automatically', s.jauto and s.jstatus = 'completed',
           'rescue_day', (select rw.ist_day from app_private.rescue_windows rw where rw.user_id = v_uid and rw.source_job_id = s.job_id and rw.expires_at > v_now limit 1),
           'closed_reason', case when s.bucket <> 'closed' then null when s.status = 'rejected' then 'not_selected' when s.status = 'job_cancelled' then 'job_cancelled'
                                  when s.status = 'released' then (case s.decision_reason when 'unused_backup' then 'not_needed' when 'employer_unaccepted' then 'removed' else 'released' end)
                                  when s.status = 'withdrawn' then 'withdrew' when s.status in ('pending', 'backup') then 'job_ended' end)
           order by s.rn) filter (where s.rn <= p_limit), '[]'),
         (select jsonb_build_object('at', l.sk, 'id', l.id) from s l where l.rn = p_limit and exists (select 1 from s n where n.rn = p_limit + 1))
    into v_counts, v_items, v_next from s;
  perform app_private.touch_activity('seeker');
  return jsonb_build_object('ok', true, 'as_of', v_now, 'counts', v_counts, 'items', v_items, 'next_cursor', coalesce(v_next, 'null'::jsonb));
end $function$;

create or replace function public.list_applicants(p_job_id uuid, p_status text DEFAULT NULL::text, p_limit integer DEFAULT 30, p_after_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_after_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare v_uid uuid := app_private.uid(); j public.jobs%rowtype; v_max int := coalesce((app_private.cfg('apply') ->> 'page_max')::int, 50); v_items jsonb; v_more boolean; v_next jsonb; v_counts jsonb;
        v_statuses public.application_status[];
begin
  perform app_private.assert_onboarded(v_uid);
  if p_limit is null or p_limit not between 1 and v_max then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  if p_status is not null and p_status not in ('pending', 'confirmed', 'backup', 'closed') then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'status'; end if;
  if (p_after_at is null) <> (p_after_id is null) then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end if;
  select * into j from public.jobs where id = p_job_id;
  if not found or j.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  v_statuses := case p_status when 'pending' then array['pending'] when 'confirmed' then array['accepted', 'attended', 'no_show'] when 'backup' then array['backup']
                              when 'closed' then array['rejected', 'released', 'job_cancelled', 'withdrawn'] else null end::public.application_status[];

  with v as (                                                                                          -- what the owner may see: not blocked, and not a pending application that was withdrawn
    select a.* from public.applications a
     where a.job_id = j.id and (not app_private.is_blocked_either(v_uid, a.seeker_id) or (j.start_at <= app_private.clock() and a.status in ('accepted', 'attended', 'no_show'))) and (a.status <> 'withdrawn' or a.decision_reason is not null)),
  c as (select jsonb_build_object('pending', count(*) filter (where status = 'pending'), 'confirmed', count(*) filter (where status in ('accepted', 'attended', 'no_show')),
                                  'backup', count(*) filter (where status = 'backup'), 'closed', count(*) filter (where status in ('rejected', 'released', 'job_cancelled', 'withdrawn'))) x from v),
  q as (
    select v.*, case when p_status = 'backup' then v.backup_at else v.applied_at end sk,
           (select count(*) from public.applications b where b.job_id = v.job_id and b.status = 'backup' and (b.backup_at, b.id) <= (v.backup_at, v.id)) bpos
      from v where (v_statuses is null or v.status = any (v_statuses))
       and (p_after_id is null or ((case when p_status = 'backup' then v.backup_at else v.applied_at end), v.id) > (p_after_at, p_after_id))
     order by (case when p_status = 'backup' then v.backup_at else v.applied_at end), v.id limit p_limit + 1),
  r as (select q.*, row_number() over (order by q.sk, q.id) rn from q)
  select (select x from c),
         coalesce(jsonb_agg(jsonb_build_object(
           'application_id', r.id, 'status', r.status, 'applied_at', r.applied_at, 'decided_at', r.decided_at,
           'worker_id', app_private.reportable_party(v_uid, r.seeker_id), 'display_name', app_private.applicant_display_name((select p.display_name from public.profiles p where p.id = r.seeker_id)),
           'reliability_label', app_private.reliability_label(r.seeker_id),
           'rating_avg', (select case when rp.rating_count > 0 then round(rp.rating_sum::numeric / rp.rating_count, 1) end from public.reputation rp where rp.user_id = r.seeker_id and rp.role = 'seeker'),
           'rating_count', coalesce((select rp.rating_count from public.reputation rp where rp.user_id = r.seeker_id and rp.role = 'seeker'), 0),
           'jobs_done', coalesce((select rp.jobs_attended from public.reputation rp where rp.user_id = r.seeker_id and rp.role = 'seeker'), 0),
           'notes', to_jsonb(app_private.note_codes(r.message)),
           'backup_position', case when r.status = 'backup' then r.bpos end,
           'said_yes', r.confirmed_at is not null and r.status in ('accepted', 'attended'),
           'confirmed_coming_at', case when r.status in ('accepted', 'attended') then r.confirmed_at end,
           'contact_state', app_private.employer_contact_state(r.id, r.status, r.seeker_id, r.confirmed_at, j),
           'can_unaccept', r.status = 'accepted' and j.start_at > app_private.clock(),
           'attendance', case r.status when 'attended' then 'attended' when 'no_show' then 'no_show' end, 'attendance_marked_at', r.attendance_marked_at,
           'can_correct_until', case when j.status = 'completed' and not j.auto_closed and r.status in ('attended', 'no_show')
                                     and r.attendance_marked_at >= app_private.clock() - make_interval(hours => (app_private.cfg('lifecycle') ->> 'correction_hours')::int)
                                then r.attendance_marked_at + make_interval(hours => (app_private.cfg('lifecycle') ->> 'correction_hours')::int) end,
           'disputed', r.disputed_at is not null and r.dispute_resolved_at is null and r.attendance_marked_at >= app_private.clock() - make_interval(hours => (app_private.cfg('lifecycle') ->> 'correction_hours')::int),   -- D32 #3: told only while the correction window is open
           'rated', r.status = 'attended' and exists (select 1 from public.ratings rt where rt.application_id = r.id and rt.direction = 'employer_to_seeker'),
           'can_rate', r.status = 'attended' and j.status = 'completed' and app_private.clock() <= app_private.rating_closes_at(r.rating_basis_at, j.completed_at)
                       and not exists (select 1 from public.ratings rt where rt.application_id = r.id and rt.direction = 'employer_to_seeker'),
           'rate_until', case when r.status = 'attended' and j.status = 'completed' and app_private.clock() <= app_private.rating_closes_at(r.rating_basis_at, j.completed_at)
                                   and not exists (select 1 from public.ratings rt where rt.application_id = r.id and rt.direction = 'employer_to_seeker') then app_private.rating_closes_at(r.rating_basis_at, j.completed_at) end,
           'can_swap', r.status = 'accepted' and r.unconfirmed_flagged_at is not null and r.confirmed_at is null and j.backup_filled > 0 and j.start_at > app_private.clock())
           order by r.rn) filter (where r.rn <= p_limit), '[]'),
         bool_or(r.rn > p_limit),
         (select jsonb_build_object('at', l.sk, 'id', l.id) from r l where l.rn = p_limit and exists (select 1 from r m where m.rn = p_limit + 1))
    into v_counts, v_items, v_more, v_next from r;
  perform app_private.touch_activity('employer');
  return jsonb_build_object('ok', true, 'job', jsonb_build_object('job_id', j.id, 'title', j.title, 'status', j.status, 'start_at', j.start_at, 'end_at', j.end_at, 'needed_count', j.needed_count,
           'confirmed_count', j.confirmed_count, 'backup_count', j.backup_count, 'backup_filled', j.backup_filled, 'under_review', j.moderation_status <> 'clear', 'completed_at', j.completed_at, 'auto_closed', j.auto_closed,
           'paid_confirmed', case when j.status = 'completed' and not j.auto_closed then (select jsonb_build_object('confirmed', count(*) filter (where x.paid_confirmed_at is not null), 'total', count(*))
                               from public.applications x where x.job_id = j.id and x.status = 'attended') end,
           'can_complete', j.status in ('open', 'filled') and j.confirmed_count > 0 and j.moderation_status = 'clear' and app_private.clock() >= j.end_at,
           'auto_complete_at', case when j.status in ('open', 'filled') and j.confirmed_count > 0 then j.end_at + make_interval(hours => (app_private.cfg('lifecycle') ->> 'auto_complete_hours')::int) end),
         'counts', v_counts, 'items', v_items, 'next_cursor', coalesce(v_next, 'null'::jsonb));
end $function$;

create or replace function public.admin_resolve_report(p_report_id uuid, p_outcome text, p_note_code text default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); r public.reports%rowtype; j public.jobs%rowtype; v_c jsonb := app_private.cfg('safety') -> 'report'; v_n int; v_released boolean := false; v_kept boolean := false;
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
  if p_outcome = 'actioned' and r.target_job_id is not null then                            -- D34 #3: a job confirmed bad never comes back to the feed
    select * into j from public.jobs where id = r.target_job_id for update;
    if found and j.report_actioned_at is null and j.moderation_status = 'clear' then
      update public.jobs set report_held_at = coalesce(report_held_at, now()), report_ping_at = null, report_actioned_at = now() where id = j.id;
      v_kept := true;
      insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details) values (v_admin, 'admin', 'report_job_kept_hidden', 'job', j.id::text, jsonb_build_object('employer', j.employer_id));
    end if;
  end if;
  if p_outcome = 'dismissed' and r.target_job_id is not null then
    select * into j from public.jobs where id = r.target_job_id for update;
    if found and j.report_actioned_at is null and (j.report_held_at is not null or j.report_ping_at is not null) then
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
  return jsonb_build_object('ok', true, 'report_id', r.id, 'outcome', p_outcome, 'changed', true, 'hold_released', v_released, 'job_kept_hidden', v_kept);
end $$;

create or replace function app_private.cron_report_hold_expiry() returns integer language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0; v_h int := coalesce((app_private.cfg('safety') -> 'report' ->> 'hold_hours')::int, 24);
begin
  for r in select id, employer_id from public.jobs where report_held_at is not null and report_actioned_at is null and (report_held_at < now() - make_interval(hours => v_h) or start_at <= app_private.clock()) order by id for update loop
    update public.jobs set report_held_at = null, report_ping_at = now(), report_hold_released_at = now() where id = r.id;
    insert into app_private.audit_log(actor_kind, action, target_type, target_id, details) values ('system', 'report_hold_expired', 'job', r.id::text, jsonb_build_object('employer', r.employer_id));
    n := n + 1;
  end loop;
  return n;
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
    perform app_private.enqueue_notification(ap.seeker_id, 'account_notice', jsonb_build_object('event', 'employer_unavailable', 'job_id', ap.job_id), 'susp:' || ap.id || ':' || extract(epoch from v_until)::bigint)
      from public.applications ap join public.jobs jb on jb.id = ap.job_id where jb.employer_id = p_user_id and ap.status = 'accepted' and jb.status in ('open', 'filled');       -- the confirmed workers are told the employer is unavailable
    update auth.users set banned_until = v_until where id = p_user_id;
  elsif p_action = 'unsuspend' then
    v_changed := p.suspended_until is not null; update public.profiles set suspended_until = null where id = p_user_id;
    if v_changed then perform app_private.enqueue_notification(ap.seeker_id, 'account_notice', jsonb_build_object('event', 'employer_available', 'job_id', ap.job_id), 'unsusp:' || ap.id || ':' || extract(epoch from app_private.clock())::bigint)
      from public.applications ap join public.jobs jb on jb.id = ap.job_id where jb.employer_id = p_user_id and ap.status = 'accepted' and jb.status in ('open', 'filled'); end if;
    if p.account_status = 'active' then update auth.users set banned_until = null where id = p_user_id; end if;
  else  -- restore
    v_changed := p.account_status = 'banned' or p.suspended_until is not null;
    if p.account_status not in ('banned', 'active') then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
    update public.profiles set account_status = 'active', suspended_until = null, minor_purge_at = null, deletion_requested_at = null where id = p_user_id;
    delete from app_private.deletion_ledger where user_id = p_user_id and purged_at = 'infinity';       -- D34 #6: an old deletion request never survives a restore     -- a restore also cancels a pending under-18 erasure
    update auth.users set banned_until = null where id = p_user_id;
    if v_phone is not null and p.account_status = 'banned' then delete from app_private.identity_flags where phone_hmac = app_private.phone_hmac('+' || ltrim(v_phone, '+')) and kind in ('ban', 'minor_attempt'); end if;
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

select app_private.grant_rpc_catalogue();
