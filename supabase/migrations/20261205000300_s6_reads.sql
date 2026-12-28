-- =====================================================================
-- FMW | Slice 6 round 1 part 3: reads. No per-job blocked_reason, no get_my_standing (round 2).
--   pending_ratings()   the slots the caller can still rate, both roles: {application_id, job_id, role, partner_label, job_title, start_at, rate_until}
--   get_ratings(p_role, p_limit, p_offset)   the ratings the caller RECEIVED and that are visible: stars, tag, month. No rater, no job, no application id.
--   my_applications items (+ paid_state, rated, can_rate, rate_until, dispute_state, can_dispute), list_applicants (items + rated, can_rate, rate_until; job.paid_confirmed {confirmed,total};
--   `disputed` only while the correction window is open)
-- =====================================================================
create function public.pending_ratings() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_now timestamptz := app_private.clock(); v_items jsonb;
begin
  perform app_private.assert_onboarded(v_uid);
  select coalesce(jsonb_agg(jsonb_build_object('application_id', x.id, 'job_id', x.job_id, 'role', x.role, 'partner_label', x.label, 'job_title', x.title, 'start_at', x.start_at, 'rate_until', x.closes)
                           order by x.closes, x.id), '[]') into v_items
    from (select a.id, a.job_id, j.title, j.start_at, app_private.rating_closes_at(a.rating_basis_at, j.completed_at) closes,
                 case when a.seeker_id = v_uid then 'worker' else 'employer' end as role,
                 case when a.seeker_id = v_uid then (select ep.display_label from public.employer_profiles ep where ep.user_id = j.employer_id)
                      else app_private.applicant_display_name((select p.display_name from public.profiles p where p.id = a.seeker_id)) end as label
            from public.applications a join public.jobs j on j.id = a.job_id
           where a.status = 'attended' and j.status = 'completed' and (a.seeker_id = v_uid or j.employer_id = v_uid)
             and v_now <= app_private.rating_closes_at(a.rating_basis_at, j.completed_at)
             and not exists (select 1 from public.ratings r where r.application_id = a.id and r.rater_id = v_uid)
           order by 5, 1 limit 100) x;
  return jsonb_build_object('ok', true, 'as_of', v_now, 'items', v_items);
end $$;

create function public.get_ratings(p_role text default 'worker', p_limit integer default 30, p_offset integer default 0) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_now timestamptz := app_private.clock(); v_dir rating_direction; v_items jsonb; v_sum int; v_n int;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_role is null or p_role not in ('worker', 'employer') then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'role'; end if;
  if p_limit is null or p_limit not between 1 and 50 then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  if p_offset is null or p_offset < 0 or p_offset > 10000 then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'offset'; end if;
  v_dir := case when p_role = 'worker' then 'employer_to_seeker' else 'seeker_to_employer' end;
  select coalesce(sum(stars), 0), count(*) into v_sum, v_n from public.ratings where ratee_id = v_uid and direction = v_dir and visible_at <= v_now;
  select coalesce(jsonb_agg(jsonb_build_object('stars', x.stars, 'tag', x.tag_slug, 'month', to_char(x.visible_at at time zone 'Asia/Kolkata', 'YYYY-MM')) order by x.visible_at desc, x.rn), '[]') into v_items
    from (select r.stars, r.tag_slug, r.visible_at, row_number() over (order by r.visible_at desc, r.id) rn from public.ratings r
           where r.ratee_id = v_uid and r.direction = v_dir and r.visible_at <= v_now order by r.visible_at desc, r.id limit p_limit offset p_offset) x;
  return jsonb_build_object('ok', true, 'role', p_role, 'count', v_n, 'avg', case when v_n > 0 then round(v_sum::numeric / v_n, 1) end, 'items', v_items);
end $$;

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
                                     'start_at', s.start_at, 'end_at', s.end_at, 'job_status', s.jstatus, 'under_review', s.jmod <> 'clear', 'location_exposure', s.location_exposure,
                                     'area_name', (select ar.name from public.areas ar where ar.id = s.area_id)),
           'employer_name', (select ep.display_label from public.employer_profiles ep where ep.user_id = s.employer_id),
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
                              and app_private.is_active_user(s.employer_id)) or (s.status not in ('accepted', 'attended') and app_private.comp_contact_state(s.id, false) = 'available'),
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
     where a.job_id = j.id and not app_private.is_blocked_either(v_uid, a.seeker_id) and (a.status <> 'withdrawn' or a.decision_reason is not null)),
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
           'display_name', app_private.applicant_display_name((select p.display_name from public.profiles p where p.id = r.seeker_id)),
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

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('pending_ratings', 'written', 'S6', true), ('get_ratings', 'written', 'S6', true)
  on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
