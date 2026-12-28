-- =====================================================================
-- FMW | Slice 4 backend | part 1: the read side of apply and decide (D28, UX_FLOWS 2.19, docs/handoff/slice4_backend_gap.md).
--  * helpers: applicant_display_name (first name + initial only), reliability_label (the two pills), contact_state
--  * list_applicants(p_job_id, ...)   the owning employer's applicant list: closed-world keys, oldest first, keyset paging, no phone/photo/seeker id/area/raw counts/cancel kind
--  * my_applications(p_bucket, ...)   the worker's My Jobs list: closed-world keys, buckets Confirmed/Pending/Standby/Closed, never a phone number
--  * get_cancel_preview / get_remove_preview: what a cancel or a removal means for this booking, computed on the server
--  * config: app_config.apply (note codes, page sizes, cache hours), cancel_tiers.remove_tiers_2_3_enabled (OFF until slice 5a)
-- All SECURITY DEFINER, pinned search_path, assert_onboarded first, errors are stable codes with a hint naming the field and never echo input.
-- Errors: PT404 NOT_FOUND (not the caller's job or application), PT422 INVALID_LIMIT | INVALID_FILTER (hint status|bucket) | INVALID_CURSOR, PT409 INVALID_STATE, PT412 ONBOARDING_REQUIRED.
-- =====================================================================

-- ---------- config ----------
insert into app_private.app_config(key, value) values ('apply', jsonb_build_object(
  'note_codes', jsonb_build_array('reach_on_time', 'have_experience', 'have_bike'), 'page_size', 30, 'page_max', 50, 'my_jobs_cache_hours', 24, 'poll_seconds', 60))
on conflict (key) do nothing;
update app_private.app_config set value = value || jsonb_build_object('remove_tiers_2_3_enabled', false), updated_at = now() where key = 'cancel_tiers' and not (value ? 'remove_tiers_2_3_enabled');

create or replace function public.get_public_config() returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object('versions', app_private.cfg('versions'), 'features', app_private.cfg('features'),
    'limits', jsonb_build_object('lifecycle', app_private.cfg('lifecycle'), 'cancel_tiers', app_private.cfg('cancel_tiers'), 'jobs', app_private.cfg('jobs'),
                                 'compensation', app_private.cfg('compensation'), 'reminders', app_private.cfg('reminders'), 'pay', app_private.cfg('pay'), 'feed', app_private.cfg('feed'),
                                 'apply', app_private.cfg('apply')),
    'location', jsonb_build_object('approx_radius_m', app_private.cfg('location') -> 'approx_radius_m', 'band_km', app_private.cfg('location') -> 'band_km',
                                   'pilot_bbox', app_private.cfg('location') -> 'pilot_bbox'),
    'languages', app_private.cfg('languages')) $$;

-- ---------- applicant_display_name: "Arun K." ----------
-- First name (at most 20 characters) and the initial of the LAST name part. A single word is returned alone ("Arun"), never padded. Whitespace of any kind (including no-break and
-- ideographic spaces) separates parts; digits, punctuation, @ and emoji are removed from every part and a part with no letter is dropped (a phone number typed as a name gives "Worker").
-- The initial keeps the combining marks that follow its letter (Latin accents, Malayalam vowel signs). No full name is ever returned.
create function app_private.applicant_display_name(p_name text) returns text
language plpgsql immutable set search_path = pg_temp as $$
declare t text; parts text[] := '{}'; v_first text; v_ini text;
begin
  for t in select regexp_split_to_table(coalesce(p_name, ''), '[[:space:]   -​  　]+') loop
    t := regexp_replace(t, '[^[:alpha:]̀-ͯഀ-ൿ''-]', '', 'g');
    t := btrim(t, '''-');
    if t ~ '[[:alpha:]അ-ഹ]' then parts := parts || t; end if;
  end loop;
  if cardinality(parts) = 0 then return 'Worker'; end if;
  v_first := left(parts[1], 20);
  if cardinality(parts) = 1 then return v_first; end if;
  v_ini := substring(parts[cardinality(parts)] from '^(.[̀-ͯഀ-ഃ഻഼ാ-൏ൗൢൣ]*)');
  return v_first || ' ' || upper(v_ini) || '.';
end $$;

-- ---------- reliability_label: the only two words an employer may see ----------
-- 'low' when the worker's reliability state is warning, restricted or paused; 'new' while fewer than reliability.min_scored events are scored; otherwise null (good standing: no pill, D17).
create function app_private.reliability_label(p_user uuid) returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select case when r.reliability_state in ('warning', 'restricted', 'paused') then 'low'
              when coalesce(r.scored_events, 0) < coalesce((app_private.cfg('reliability') ->> 'min_scored')::int, 3) then 'new' end
    from (select 1) x left join public.reputation r on r.user_id = p_user and r.role = 'seeker' $$;

-- ---------- contact_state: the server answer the employer card needs (same gates as get_contact, without the daily cap and without writing a reveal) ----------
-- none | waiting_worker_confirm | available | expired
create function app_private.employer_contact_state(p_status public.application_status, p_seeker uuid, p_confirmed_at timestamptz, j public.jobs) returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select case when p_status not in ('accepted', 'attended') or j.status = 'cancelled' or j.moderation_status <> 'clear' then 'none'
              when app_private.clock() > j.end_at + make_interval(hours => (app_private.cfg('contact') ->> 'window_hours_after_end')::int) then 'expired'
              when not app_private.is_active_user(p_seeker) then 'none'
              when coalesce((app_private.cfg('contact') ->> 'new_employer_gate')::boolean, true) and app_private.employer_tier(j.employer_id) = 'new' and p_confirmed_at is null then 'waiting_worker_confirm'
              else 'available' end $$;

-- the codes the worker ticked (only the three fixed phrases survive; anything else in the column, such as an old free text, is never returned)
create function app_private.note_codes(p_message text) returns text[]
language sql immutable set search_path = pg_temp as $$
  select coalesce(array_agg(c order by o), '{}') from (select c, min(o) o from unnest(string_to_array(coalesce(p_message, ''), ',')) with ordinality t(c, o)
    where c in ('reach_on_time', 'have_experience', 'have_bike') group by c) x $$;

-- ---------- list_applicants ----------
-- p_status: null (all) | pending | confirmed (accepted, attended) | backup | closed (rejected, released, job_cancelled, no_show, and withdrawn after a decision; a withdrawn PENDING application is gone from the list, A2)
-- Order: oldest application first (backup chip: order of the backup line); cursor = the sort time and id of the last row (next_cursor {at, id} or null).
create function public.list_applicants(p_job_id uuid, p_status text default null, p_limit integer default 30, p_after_at timestamptz default null, p_after_id uuid default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); j public.jobs%rowtype; v_max int := coalesce((app_private.cfg('apply') ->> 'page_max')::int, 50); v_items jsonb; v_more boolean; v_next jsonb; v_counts jsonb;
        v_statuses public.application_status[];
begin
  perform app_private.assert_onboarded(v_uid);
  if p_limit is null or p_limit not between 1 and v_max then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  if p_status is not null and p_status not in ('pending', 'confirmed', 'backup', 'closed') then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'status'; end if;
  if (p_after_at is null) <> (p_after_id is null) then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end if;
  select * into j from public.jobs where id = p_job_id;
  if not found or j.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  v_statuses := case p_status when 'pending' then array['pending'] when 'confirmed' then array['accepted', 'attended'] when 'backup' then array['backup']
                              when 'closed' then array['rejected', 'released', 'job_cancelled', 'no_show', 'withdrawn'] else null end::public.application_status[];

  with v as (                                                                                          -- what the owner may see: not blocked, and not a pending application that was withdrawn
    select a.* from public.applications a
     where a.job_id = j.id and not app_private.is_blocked_either(v_uid, a.seeker_id) and (a.status <> 'withdrawn' or a.decision_reason is not null)),
  c as (select jsonb_build_object('pending', count(*) filter (where status = 'pending'), 'confirmed', count(*) filter (where status in ('accepted', 'attended')),
                                  'backup', count(*) filter (where status = 'backup'), 'closed', count(*) filter (where status in ('rejected', 'released', 'job_cancelled', 'no_show', 'withdrawn'))) x from v),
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
           'contact_state', app_private.employer_contact_state(r.status, r.seeker_id, r.confirmed_at, j),
           'can_unaccept', r.status = 'accepted' and j.start_at > app_private.clock(),
           'can_swap', r.status = 'accepted' and r.unconfirmed_flagged_at is not null and r.confirmed_at is null and j.backup_filled > 0 and j.start_at > app_private.clock())
           order by r.rn) filter (where r.rn <= p_limit), '[]'),
         bool_or(r.rn > p_limit),
         (select jsonb_build_object('at', l.sk, 'id', l.id) from r l where l.rn = p_limit and exists (select 1 from r m where m.rn = p_limit + 1))
    into v_counts, v_items, v_more, v_next from r;
  perform app_private.touch_activity('employer');
  return jsonb_build_object('ok', true, 'job', jsonb_build_object('job_id', j.id, 'title', j.title, 'status', j.status, 'start_at', j.start_at, 'end_at', j.end_at, 'needed_count', j.needed_count,
           'confirmed_count', j.confirmed_count, 'backup_count', j.backup_count, 'backup_filled', j.backup_filled, 'under_review', j.moderation_status <> 'clear'),
         'counts', v_counts, 'items', v_items, 'next_cursor', coalesce(v_next, 'null'::jsonb));
end $$;

-- ---------- my_applications ----------
-- Buckets: confirmed (accepted, job still ahead), pending (job still ahead), standby (backup, job still ahead), closed (everything else: rejected, withdrawn, released, job_cancelled, attended, no_show,
-- and a pending, standby or accepted application whose job has started, ended or been cancelled). Order: confirmed and standby soonest start first, pending newest application first,
-- closed (and the all-buckets list) most recent change first. A job that was held or removed after the application is NOT hidden (the worker keeps their history).
create function public.my_applications(p_bucket text default null, p_limit integer default 30, p_after_at timestamptz default null, p_after_id uuid default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_max int := coalesce((app_private.cfg('apply') ->> 'page_max')::int, 50); v_now timestamptz := app_private.clock(); v_items jsonb; v_next jsonb; v_counts jsonb;
        v_desc boolean := coalesce(p_bucket, 'all') in ('pending', 'closed', 'all'); v_rel jsonb := app_private.cfg('reliability'); v_c jsonb := app_private.cfg('contact');
begin
  perform app_private.assert_onboarded(v_uid);
  if p_limit is null or p_limit not between 1 and v_max then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  if p_bucket is not null and p_bucket not in ('confirmed', 'pending', 'standby', 'closed') then raise exception 'INVALID_FILTER' using errcode = 'PT422', hint = 'bucket'; end if;
  if (p_after_at is null) <> (p_after_id is null) then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end if;

  with m as (
    select a.*, j.title, j.category_slug, j.pay_type, j.pay_min_inr, j.pay_max_inr, j.start_at, j.end_at, j.status jstatus, j.moderation_status jmod, j.location_exposure, j.area_id, j.employer_id,
           j.backup_filled, j.confirmed_count, j.needed_count,
           case when a.status = 'accepted' and j.status in ('open', 'filled') and j.end_at > v_now then 'confirmed'
                when a.status = 'pending' and j.status in ('open', 'filled') and j.start_at > v_now then 'pending'
                when a.status = 'backup' and j.status in ('open', 'filled') and j.start_at > v_now then 'standby'
                else 'closed' end bucket
      from public.applications a join public.jobs j on j.id = a.job_id where a.seeker_id = v_uid),
  c as (select jsonb_build_object('confirmed', count(*) filter (where bucket = 'confirmed'), 'pending', count(*) filter (where bucket = 'pending'),
                                  'standby', count(*) filter (where bucket = 'standby'), 'closed', count(*) filter (where bucket = 'closed')) x from m),
  q as (
    select m.*, case when m.bucket in ('confirmed', 'standby') and p_bucket is not null then m.start_at when m.bucket = 'pending' and p_bucket = 'pending' then m.applied_at else m.updated_at end sk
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
           'cancel_action', case when s.bucket = 'pending' then 'withdraw' when s.bucket = 'standby' then 'leave_standby' when s.bucket = 'confirmed' and s.start_at > v_now then 'cancel_booking' end,
           'contact_allowed', s.status in ('accepted', 'attended') and s.jstatus <> 'cancelled' and s.jmod = 'clear' and v_now <= s.end_at + make_interval(hours => (v_c ->> 'window_hours_after_end')::int)
                              and app_private.is_active_user(s.employer_id),
           'contact_expires_at', case when s.status in ('accepted', 'attended') then s.end_at + make_interval(hours => (v_c ->> 'window_hours_after_end')::int) end,
           'notes', to_jsonb(app_private.note_codes(s.message)),
           'compensation_status', (select cr.status from public.compensation_records cr where cr.application_id = s.id order by cr.created_at desc limit 1),
           'compensation_inr', (select cr.amount_inr from public.compensation_records cr where cr.application_id = s.id order by cr.created_at desc limit 1))
           order by s.rn) filter (where s.rn <= p_limit), '[]'),
         (select jsonb_build_object('at', l.sk, 'id', l.id) from s l where l.rn = p_limit and exists (select 1 from s n where n.rn = p_limit + 1))
    into v_counts, v_items, v_next from s;
  perform app_private.touch_activity('seeker');
  return jsonb_build_object('ok', true, 'as_of', v_now, 'counts', v_counts, 'items', v_items, 'next_cursor', coalesce(v_next, 'null'::jsonb));
end $$;

-- ---------- get_cancel_preview (worker): what "Cancel my booking" means for THIS application, right now ----------
-- action: withdraw (pending) | leave_standby (backup) | cancel_booking (accepted). kind: none | free | early | late.  free_until: end of the free-withdrawal window after acceptance (null when over);
-- late_from: the moment an early cancel becomes a late one; would_be_excused: the first cancel in a rolling window is excused (the effect itself is slice 6).
create function public.get_cancel_preview(p_application_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); a public.applications%rowtype; j public.jobs%rowtype; v_rel jsonb := app_private.cfg('reliability'); v_now timestamptz := app_private.clock(); v_free_until timestamptz; v_late_from timestamptz;
begin
  perform app_private.assert_onboarded(v_uid);
  select * into a from public.applications where id = p_application_id and seeker_id = v_uid;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into j from public.jobs where id = a.job_id;
  if a.status = 'pending' then return jsonb_build_object('ok', true, 'action', 'withdraw', 'kind', 'none', 'free_until', null, 'late_from', null, 'would_be_excused', false, 'affects_reliability', false); end if;
  if a.status = 'backup' then return jsonb_build_object('ok', true, 'action', 'leave_standby', 'kind', 'none', 'free_until', null, 'late_from', null, 'would_be_excused', false, 'affects_reliability', false); end if;
  if a.status <> 'accepted' or j.status not in ('open', 'filled') or j.start_at <= v_now then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  v_free_until := greatest(coalesce(a.promoted_at, '-infinity'), coalesce(a.decided_at, '-infinity')) + make_interval(hours => (v_rel ->> 'free_withdraw_hours')::int);
  v_late_from := j.start_at - make_interval(hours => (v_rel ->> 'late_cancel_hours')::int);
  return jsonb_build_object('ok', true, 'action', 'cancel_booking',
    'kind', case when v_free_until > v_now then 'free' when v_now >= v_late_from then 'late' else 'early' end,
    'free_until', case when v_free_until > v_now then v_free_until end, 'late_from', case when v_now < v_late_from then v_late_from end,
    'would_be_excused', not exists (select 1 from app_private.reliability_events e where e.user_id = v_uid and e.excused and not e.voided and e.event_at > v_now - make_interval(days => (v_rel ->> 'excuse_window_days')::int)),
    'affects_reliability', v_free_until <= v_now);
end $$;

-- ---------- get_remove_preview (employer): the tier and the amount line for removing a confirmed worker ----------
-- available is false for tiers 2 and 3 while cancel_tiers.remove_tiers_2_3_enabled is off (slice 5a flips it): the app then shows "Contact support" and unaccept_worker answers REMOVAL_UNAVAILABLE.
create function public.get_remove_preview(p_application_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); a public.applications%rowtype; j public.jobs%rowtype; v_cfg jsonb := app_private.cfg('cancel_tiers'); v_now timestamptz := app_private.clock(); v_hours numeric; v_tier int;
        v_bk public.applications%rowtype;
begin
  perform app_private.assert_onboarded(v_uid);
  select * into a from public.applications where id = p_application_id;
  select * into j from public.jobs where id = a.job_id;
  if a.id is null or j.employer_id <> v_uid then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if a.status <> 'accepted' or j.start_at <= v_now then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  v_hours := extract(epoch from (j.start_at - v_now)) / 3600.0; v_tier := app_private.cancel_tier(v_hours);
  select * into v_bk from public.applications b where b.job_id = j.id and b.status = 'backup' order by b.backup_at, b.id limit 1;
  return jsonb_build_object('ok', true, 'tier', v_tier, 'hours_to_start', round(v_hours, 1),
    'available', v_tier < 2 or coalesce((v_cfg ->> 'remove_tiers_2_3_enabled')::boolean, false),
    'amount_inr', case when v_tier >= 2 then app_private.comp_amount(j, v_tier) else 0 end, 'cap_inr', (v_cfg ->> 'cap_inr')::int,
    'percent', case v_tier when 2 then (v_cfg ->> 'pct2')::int when 3 then (v_cfg ->> 'pct3')::int else 0 end,
    'worker_name', app_private.applicant_display_name((select p.display_name from public.profiles p where p.id = a.seeker_id)),
    'backup_moves_up', v_bk.id is not null,
    'backup_name', case when v_bk.id is not null then app_private.applicant_display_name((select p.display_name from public.profiles p where p.id = v_bk.seeker_id)) end,
    'reasons', jsonb_build_array('not_responding', 'found_other_worker', 'worker_asked', 'schedule_change', 'emergency', 'other'));
end $$;

-- ---------- catalogue ----------
update app_private.rpc_catalogue set status = 'written' where name in ('list_applicants', 'my_applications');
insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('get_cancel_preview', 'written', 'S4', true), ('get_remove_preview', 'written', 'S4', true)
  on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
