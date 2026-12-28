-- =====================================================================
-- FMW | D30 employer approval | part 3: the admin side.
-- New: admin_approve_employer, admin_get_employer_review, admin_log_call_attempt, admin_set_hiring_pause.
-- Changed: admin_reject_employer (+p_details_version, new reason codes, refuses a staged change), admin_reveal_phone (+p_reason_code, purposes verify|recheck|follow_up),
-- admin_list_employers_to_verify (+p_filter), admin_dashboard_counts (+employers_late), admin_list_held_jobs (+employer_approval_state), admin_approve_job.
-- =====================================================================

-- who is waiting for a call: never-approved (waiting) and approved with a pending change. Column name kept; it now holds the submission time.
create or replace function app_private.waiting_employers() returns table (employer_id uuid, signed_up_at timestamptz)
language sql stable security definer set search_path = public, extensions, pg_temp as $$
  select a.user_id, case when a.state = 'waiting' then a.submitted_at else c.submitted_at end
    from app_private.employer_approval a left join app_private.employer_change_requests c on c.employer_id = a.user_id and c.status = 'pending'
   where (a.state = 'waiting' or (a.state = 'approved' and c.employer_id is not null)) and app_private.is_active_user(a.user_id) $$;

drop function public.admin_list_employers_to_verify(integer, text);
create function public.admin_list_employers_to_verify(p_limit integer default 50, p_cursor text default null, p_filter text default null) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_items jsonb; v_next text; c record; v_now timestamptz := app_private.clock();
begin
  if p_limit is null or p_limit not between 1 and 100 then raise exception 'INVALID_LIMIT' using errcode = 'PT422'; end if;
  if p_filter is not null and p_filter not in ('new', 'changed', 'no_answer', 'rejected') then raise exception 'INVALID_FILTER' using errcode = 'PT422'; end if;
  select * into c from app_private.parse_queue_cursor(p_cursor);
  with base as (
    select a.user_id, a.state, a.details_version, app_private.employer_state(a.user_id) st,
           case when cr.employer_id is not null then cr.submitted_at else a.submitted_at end since, cr.business_name new_name
      from app_private.employer_approval a left join app_private.employer_change_requests cr on cr.employer_id = a.user_id
     where app_private.is_active_user(a.user_id) and (a.state <> 'approved' or cr.employer_id is not null)),
  f as (
    select base.*, t.n attempts, t.last_at from base, lateral app_private.call_attempts(base.user_id, base.since) t
     where case coalesce(p_filter, '') when '' then base.st in ('waiting', 'recheck') when 'new' then base.st = 'waiting' when 'changed' then base.st = 'recheck'
                                       when 'no_answer' then base.st in ('waiting', 'recheck') and t.n > 0 else base.st in ('rejected', 'recheck_rejected') end),
  q as (
    select f.user_id, f.since, row_number() over (order by f.since, f.user_id) rn,
           jsonb_build_object('employer_id', f.user_id, 'business_name', e.business_name, 'new_business_name', f.new_name, 'display_label', e.display_label, 'business_type', e.business_type, 'area_id', e.area_id,
             'area_name', ar.name, 'contact_name', p.display_name, 'phone_masked', app_private.mask_phone(u.phone), 'signed_up_at', p.created_at,
             'assisted_onboarding', coalesce(tr.assisted_onboarding, false),
             'held_jobs', (select count(*) from public.jobs j where j.employer_id = f.user_id and j.moderation_status = 'held' and j.status = 'open'),
             'kind', case when f.st in ('recheck', 'recheck_rejected') then 'change' else 'new' end, 'approval_state', f.st, 'reason_code', app_private.approval_reason(f.user_id),
             'submitted_at', f.since, 'due_at', app_private.approval_due_at(f.since), 'late', f.st in ('waiting', 'recheck') and v_now > app_private.approval_due_at(f.since),
             'details_version', f.details_version, 'call_attempts', f.attempts, 'last_call_attempt_at', f.last_at, 'hiring_paused', app_private.hiring_paused(f.user_id)) x
      from f join public.employer_profiles e on e.user_id = f.user_id join public.profiles p on p.id = f.user_id
      left join auth.users u on u.id = f.user_id left join app_private.employer_trust tr on tr.user_id = f.user_id left join public.areas ar on ar.id = e.area_id
     where p_cursor is null or (f.since, f.user_id) > (c.ts, c.id)
     order by f.since, f.user_id limit p_limit + 1)
  select coalesce(jsonb_agg(x order by rn) filter (where rn <= p_limit), '[]'),
         (select app_private.make_queue_cursor(q2.since, q2.user_id) from q q2 where q2.rn = p_limit and exists (select 1 from q q3 where q3.rn = p_limit + 1))
    into v_items, v_next from q;
  return jsonb_build_object('ok', true, 'items', v_items, 'next_cursor', v_next);
end $$;

-- everything the caller needs on the phone. The address and the exact pin are shown ONLY here (D30 #8); every view is audited.
create function public.admin_get_employer_review(p_employer_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); a app_private.employer_approval%rowtype; e public.employer_profiles%rowtype; p app_private.employer_private%rowtype;
        c app_private.employer_change_requests%rowtype; v_pending jsonb; v_changed text[] := '{}'; v_moved int; v_state text; v_since timestamptz; v_n int; v_last timestamptz; v_has boolean;
begin
  if p_employer_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  select * into a from app_private.employer_approval where user_id = p_employer_id;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  perform app_private.rate_limit(v_admin, 'admin_employer_review', 120, interval '1 hour');
  select * into e from public.employer_profiles where user_id = p_employer_id;
  select * into p from app_private.employer_private where user_id = p_employer_id;
  select * into c from app_private.employer_change_requests where employer_id = p_employer_id;
  v_has := found;
  v_state := app_private.employer_state(p_employer_id);
  v_since := case when v_has then c.submitted_at else a.submitted_at end;
  select n, last_at into v_n, v_last from app_private.call_attempts(p_employer_id, v_since);
  if v_has then
    v_changed := app_private.checked_changes(p_employer_id, c.business_name, c.business_type, app_private.unseal(c.address_text_enc, coalesce(c.key_id, 1)), c.area_id, c.location);
    v_moved := round(st_distance(coalesce(a.approved_location, p.location), c.location))::int;
    v_pending := jsonb_build_object('business_name', c.business_name, 'business_type', c.business_type, 'area_id', c.area_id, 'area_name', (select name from public.areas where id = c.area_id),
      'lat', st_y(c.location::geometry), 'lng', st_x(c.location::geometry), 'address_text', app_private.unseal(c.address_text_enc, coalesce(c.key_id, 1)));
  end if;
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'view_employer_review', 'user', p_employer_id::text, jsonb_build_object('state', v_state));
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'approval_state', v_state, 'details_version', a.details_version, 'reason_code', app_private.approval_reason(p_employer_id),
    'submitted_at', v_since, 'due_at', case when v_state in ('waiting', 'recheck') then app_private.approval_due_at(v_since) end,
    'verification_level', e.verification_level, 'hiring_paused', app_private.hiring_paused(p_employer_id), 'pause_reason', a.pause_reason,
    'contact_name', (select display_name from public.profiles where id = p_employer_id), 'signed_up_at', (select created_at from public.profiles where id = p_employer_id),
    'phone_masked', (select app_private.mask_phone(u.phone) from auth.users u where u.id = p_employer_id),
    'current', jsonb_build_object('business_name', e.business_name, 'business_type', e.business_type, 'area_id', e.area_id, 'area_name', (select name from public.areas where id = e.area_id),
      'lat', st_y(p.location::geometry), 'lng', st_x(p.location::geometry), 'address_text', app_private.unseal(p.address_text_enc, coalesce(p.key_id, 1))),
    'pending', v_pending, 'changed_fields', to_jsonb(v_changed), 'pin_moved_m', v_moved,
    'live_jobs', (select count(*) from public.jobs j where j.employer_id = p_employer_id and j.status in ('open', 'filled') and j.moderation_status <> 'removed'),
    'confirmed_workers', (select count(*) from public.applications ap join public.jobs j on j.id = ap.job_id where j.employer_id = p_employer_id and j.status in ('open', 'filled') and ap.status = 'accepted'),
    'call_attempts', v_n, 'last_call_attempt_at', v_last,
    'history', (select coalesce(jsonb_agg(jsonb_build_object('decision', h.decision, 'reason_code', h.reason_code, 'at', h.created_at) order by h.id desc), '[]')
                  from (select * from app_private.employer_verification_records r where r.employer_id = p_employer_id order by r.id desc limit 20) h));
end $$;

create function public.admin_approve_employer(p_employer_id uuid, p_details_version integer, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); a app_private.employer_approval%rowtype; c app_private.employer_change_requests%rowtype; v_kind text;
begin
  if p_employer_id is null or p_details_version is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  perform app_private.assert_note(p_note);
  select * into a from app_private.employer_approval where user_id = p_employer_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  select * into c from app_private.employer_change_requests where employer_id = p_employer_id;
  if a.state = 'approved' and c.employer_id is null then return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'approval_state', 'approved', 'changed', false); end if;
  if a.details_version <> p_details_version then raise exception 'STALE_DETAILS' using errcode = 'PT409'; end if;
  v_kind := case when a.state = 'approved' then 'change' else 'new' end;
  update app_private.employer_approval set state = 'approved', reason_code = null, rejections = 0, decided_at = app_private.clock(),
         approved_location = coalesce(c.location, (select location from app_private.employer_private where user_id = p_employer_id)) where user_id = p_employer_id;
  if c.employer_id is not null then
    perform app_private.apply_employer_details(p_employer_id, c.business_name, c.business_type, c.area_id, c.location, c.address_text_enc, c.key_id);
    delete from app_private.employer_change_requests where employer_id = p_employer_id;
  end if;
  perform app_private.refresh_employer_exposure(p_employer_id);
  insert into app_private.employer_verification_records(employer_id, decision, note, actor_id, created_at) values (p_employer_id, 'approved', nullif(trim(p_note), ''), v_admin, app_private.clock());
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'approve_employer', 'user', p_employer_id::text, jsonb_build_object('kind', v_kind, 'note_present', p_note is not null));
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'approval_state', 'approved', 'changed', true);
end $$;

drop function public.admin_reject_employer(uuid, text, text);
create function public.admin_reject_employer(p_employer_id uuid, p_reason_code text, p_note text default null, p_details_version integer default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); a app_private.employer_approval%rowtype; v_change boolean;
begin
  if p_employer_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  if p_reason_code is null or p_reason_code not in ('wrong_details', 'wrong_place', 'cannot_confirm_business', 'unsuitable_business', 'duplicate_account', 'other', 'not_met') then
    raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  perform app_private.assert_note(p_note);
  select * into a from app_private.employer_approval where user_id = p_employer_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  v_change := exists (select 1 from app_private.employer_change_requests where employer_id = p_employer_id);
  if a.state = 'approved' and not v_change then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;    -- an approved employer is stopped with admin_set_hiring_pause
  if p_details_version is not null and a.details_version <> p_details_version then raise exception 'STALE_DETAILS' using errcode = 'PT409'; end if;
  if a.state = 'approved' then
    update app_private.employer_change_requests set status = 'rejected', reason_code = p_reason_code where employer_id = p_employer_id;
    update app_private.employer_approval set rejections = least(rejections + 1, 100), decided_at = app_private.clock() where user_id = p_employer_id;
  else
    update app_private.employer_approval set state = 'rejected', reason_code = p_reason_code, rejections = least(rejections + 1, 100), decided_at = app_private.clock() where user_id = p_employer_id;
  end if;
  insert into app_private.employer_verification_records(employer_id, decision, reason_code, note, actor_id, created_at)
    values (p_employer_id, 'rejected', p_reason_code, nullif(trim(p_note), ''), v_admin, app_private.clock());
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'reject_employer', 'user', p_employer_id::text, jsonb_build_object('reason', p_reason_code, 'note_present', p_note is not null));
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'rejected', true, 'approval_state', app_private.employer_state(p_employer_id));
end $$;

create function public.admin_log_call_attempt(p_employer_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_state text; v_since timestamptz; v_n int;
begin
  if p_employer_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  perform 1 from app_private.employer_approval where user_id = p_employer_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  v_state := app_private.employer_state(p_employer_id);
  if v_state not in ('waiting', 'recheck') then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  perform app_private.rate_limit(v_admin, 'admin_log_call', 120, interval '1 hour');
  insert into app_private.employer_verification_records(employer_id, decision, actor_id, created_at) values (p_employer_id, 'no_answer', v_admin, app_private.clock());
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'call_attempt', 'user', p_employer_id::text, jsonb_build_object('state', v_state));
  select case when v_state = 'waiting' then submitted_at else (select submitted_at from app_private.employer_change_requests where employer_id = p_employer_id) end
    into v_since from app_private.employer_approval where user_id = p_employer_id;
  select n into v_n from app_private.call_attempts(p_employer_id, v_since);
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'call_attempts', v_n);
end $$;

-- D30 #9: stops new hiring only. Confirmed workers keep contact, attendance and payment; no job is touched.
create function public.admin_set_hiring_pause(p_employer_id uuid, p_paused boolean, p_reason_code text default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); v_was boolean;
begin
  if p_employer_id is null or p_paused is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  if p_paused and (p_reason_code is null or p_reason_code not in ('complaint', 'safety', 'non_payment', 'suspected_fraud', 'other')) then raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  perform app_private.assert_note(p_note);
  perform 1 from app_private.employer_approval where user_id = p_employer_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  v_was := app_private.hiring_paused(p_employer_id);
  if v_was <> p_paused then
    insert into app_private.employer_trust(user_id, frozen) values (p_employer_id, p_paused) on conflict (user_id) do update set frozen = excluded.frozen;
    update app_private.employer_approval set pause_reason = case when p_paused then p_reason_code end, paused_at = case when p_paused then app_private.clock() end where user_id = p_employer_id;
    insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
      values (v_admin, 'admin', case when p_paused then 'pause_hiring' else 'unpause_hiring' end, 'user', p_employer_id::text,
              jsonb_build_object('reason', case when p_paused then p_reason_code end, 'note_present', p_note is not null));
  end if;
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'hiring_paused', p_paused, 'changed', v_was <> p_paused,
    'live_jobs', (select count(*) from public.jobs j where j.employer_id = p_employer_id and j.status in ('open', 'filled') and j.moderation_status <> 'removed'),
    'confirmed_workers', (select count(*) from public.applications ap join public.jobs j on j.id = ap.job_id where j.employer_id = p_employer_id and j.status in ('open', 'filled') and ap.status = 'accepted'));
end $$;

drop function public.admin_reveal_phone(uuid, text);
create function public.admin_reveal_phone(p_employer_id uuid, p_purpose text, p_reason_code text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); v_phone text; v_level text; v_state text;
begin
  if p_purpose is null or p_purpose not in ('verify', 'recheck', 'follow_up') then raise exception 'INVALID_PURPOSE' using errcode = 'PT422'; end if;
  if p_purpose = 'follow_up' and (p_reason_code is null or p_reason_code not in ('complaint', 'payment', 'safety', 'other')) then raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  if p_employer_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  select verification_level into v_level from public.employer_profiles where user_id = p_employer_id;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  v_state := app_private.employer_state(p_employer_id);
  if (p_purpose = 'verify' and (v_level = 'verified' or v_state not in ('waiting', 'rejected')))
     or (p_purpose = 'recheck' and v_state not in ('recheck', 'recheck_rejected')) then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  perform app_private.rate_limit(v_admin, 'admin_reveal_phone', 30, interval '1 hour');
  select '+' || ltrim(u.phone, '+') into v_phone from auth.users u where u.id = p_employer_id;
  if v_phone is null then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'reveal_phone', 'user', p_employer_id::text,
            jsonb_strip_nulls(jsonb_build_object('purpose', p_purpose, 'reason', case when p_purpose = 'follow_up' then p_reason_code end)));
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'phone', v_phone);
end $$;

create or replace function public.admin_approve_job(p_job_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh(); j public.jobs%rowtype;
begin
  if p_job_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  select * into j from public.jobs where id = p_job_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if app_private.approval_required() and j.moderation_status = 'held' and app_private.employer_state(j.employer_id) in ('waiting', 'rejected') then   -- D30: approve the employer first
    raise exception 'INVALID_STATE' using errcode = 'PT409', hint = 'employer_not_approved'; end if;
  if j.moderation_status = 'clear' then return jsonb_build_object('ok', true, 'job_id', p_job_id, 'changed', false); end if;      -- second call: idempotent
  if j.moderation_status <> 'held' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;                          -- removed
  if j.start_at <= app_private.clock() then return jsonb_build_object('ok', false, 'code', 'JOB_STARTED'); end if;
  if j.status <> 'open' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;                                      -- cancelled by the employer while held
  perform app_private.release_held_job(p_job_id, v_admin);
  return jsonb_build_object('ok', true, 'job_id', p_job_id, 'changed', true);
end $$;
create or replace function public.admin_list_held_jobs(p_limit integer default 50, p_cursor text default null) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_items jsonb; v_next text; c record;
begin
  if p_limit is null or p_limit not between 1 and 100 then raise exception 'INVALID_LIMIT' using errcode = 'PT422'; end if;
  select * into c from app_private.parse_queue_cursor(p_cursor);
  with q as (
    select j.id, j.start_at, row_number() over (order by j.start_at, j.id) rn,
           jsonb_build_object('job_id', j.id, 'title', j.title, 'description', j.description, 'requirements', j.requirements, 'category_slug', j.category_slug,
             'category_label', cat.label_en, 'pay_type', j.pay_type, 'amount_inr', j.pay_min_inr, 'pay_flag', s.pay_flag, 'start_at', j.start_at, 'end_at', j.end_at,
             'needed_count', j.needed_count, 'backup_count', j.backup_count, 'location_exposure', j.location_exposure, 'created_at', j.created_at,
             'screening_score', s.score, 'screening_matches', s.matches,
             'employer_id', e.user_id, 'employer_label', e.display_label, 'business_name', e.business_name, 'business_type', e.business_type,
             'phone_masked', app_private.mask_phone(u.phone), 'verification_level', e.verification_level,
             'first_job_cleared', coalesce(t.first_job_cleared_at is not null, false), 'employer_approval_state', app_private.employer_state(e.user_id)) x
      from app_private.waiting_held_jobs() w join public.jobs j on j.id = w.job_id join public.employer_profiles e on e.user_id = j.employer_id
      join public.categories cat on cat.slug = j.category_slug
      left join app_private.job_screening s on s.job_id = j.id left join auth.users u on u.id = j.employer_id left join app_private.employer_trust t on t.user_id = j.employer_id
     where p_cursor is null or (j.start_at, j.id) > (c.ts, c.id)
     order by j.start_at, j.id limit p_limit + 1)
  select coalesce(jsonb_agg(x order by rn) filter (where rn <= p_limit), '[]'),
         (select app_private.make_queue_cursor(q2.start_at, q2.id) from q q2 where q2.rn = p_limit and exists (select 1 from q q3 where q3.rn = p_limit + 1))
    into v_items, v_next from q;
  return jsonb_build_object('ok', true, 'items', v_items, 'next_cursor', v_next);
end $$;
create or replace function public.admin_dashboard_counts()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare v_admin uuid := app_private.assert_admin(); v_now timestamptz := app_private.clock();
        d0 timestamptz := ((v_now at time zone 'Asia/Kolkata')::date)::timestamp at time zone 'Asia/Kolkata'; d1 timestamptz;
        w record; h record; t jsonb;
begin
  d1 := d0 + interval '1 day';
  select count(*) n, min(signed_up_at) oldest into w from app_private.waiting_employers();
  select count(*) n, count(*) filter (where start_at <= v_now + interval '24 hours') soon, count(*) filter (where pay_flag is not null) flagged, min(start_at) first_start
    into h from app_private.waiting_held_jobs();
  t := jsonb_build_object(
    'new_employers', (select count(*) from public.employer_profiles e join public.profiles p on p.id = e.user_id where p.created_at >= d0 and p.created_at < d1),
    'jobs_posted',   (select count(*) from public.jobs where created_at >= d0 and created_at < d1),
    'jobs_approved', (select count(*) from app_private.audit_log where action = 'approve_job' and created_at >= d0 and created_at < d1),
    'jobs_removed',  (select count(*) from app_private.audit_log where action = 'remove_job' and created_at >= d0 and created_at < d1),
    'new_seekers',   (select count(*) from public.seeker_profiles s join public.profiles p on p.id = s.user_id where p.created_at >= d0 and p.created_at < d1),
    'applications',  (select count(*) from public.applications where applied_at >= d0 and applied_at < d1),
    'verified',      (select count(*) from app_private.audit_log where action = 'verify_employer' and created_at >= d0 and created_at < d1),
    'admin_actions', (select count(*) from app_private.audit_log where actor_kind = 'admin' and created_at >= d0 and created_at < d1));
  return jsonb_build_object('ok', true, 'as_of', v_now, 'employers_waiting', w.n, 'held_jobs', h.n, 'held_starting_24h', h.soon, 'pay_flagged', h.flagged,
    'cancel_reasons_to_review', case when app_private.is_admin('admin') then (select count(*) from app_private.cancel_reasons where reviewed_at is null and reason_code in ('unsafe', 'emergency')) end,
    'compensation_reviews_to_decide', case when app_private.is_admin('admin') then (select count(*) from app_private.employer_incidents where review_status = 'pending' and emergency_claimed) end,
    'employers_late', (select count(*) from app_private.waiting_employers() x where v_now > app_private.approval_due_at(x.signed_up_at)),
    'oldest_employer_wait_at', w.oldest, 'soonest_held_start', h.first_start, 'today', t);
end $function$;

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values
  ('admin_approve_employer', 'written', 'SA', true), ('admin_get_employer_review', 'written', 'SA', true),
  ('admin_log_call_attempt', 'written', 'SA', true), ('admin_set_hiring_pause', 'written', 'SA', true)
  on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
