-- =====================================================================
-- FMW | D30 employer approval | part 2: the employer side (profile writes, send again, undo, posting gate, get_me, config) and was_booked.
-- New codes: PT403 EMPLOYER_NOT_APPROVED (hint = state), PT403 HIRING_PAUSED, PT403 REVIEW_NOT_ALLOWED.
-- =====================================================================

create or replace function app_private.write_employer_profile(p_uid uuid, p_business_name text, p_business_type text, p_address_text text,
                                                              p_lat double precision, p_lng double precision, p_area_id int) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_exact geography; v_addr text := nullif(trim(p_address_text), ''); v_ap app_private.employer_approval%rowtype; v_exists boolean; v_area int := p_area_id; v_changed text[] := '{}';
begin
  if p_business_name is null or char_length(trim(p_business_name)) not between 2 and 80 then raise exception 'INVALID_NAME' using errcode = 'PT422'; end if;
  if p_business_type is null or p_business_type not in ('caterer','restaurant','workshop','shop','farm','event_org','household','other') then
    raise exception 'INVALID_BUSINESS_TYPE' using errcode = 'PT422'; end if;
  if p_lat is null or p_lng is null then raise exception 'INVALID_LOCATION' using errcode = 'PT422'; end if;
  if not app_private.in_pilot_area(p_lat, p_lng) then raise exception 'OUTSIDE_PILOT_AREA' using errcode = 'PT422'; end if;
  if p_address_text is not null and char_length(p_address_text) > 200 then raise exception 'INVALID_ADDRESS' using errcode = 'PT422'; end if;
  if p_area_id is not null and not exists (select 1 from public.areas where id = p_area_id and is_active) then raise exception 'INVALID_AREA' using errcode = 'PT422'; end if;
  if app_private.screen_text(p_business_name || ' ' || coalesce(p_address_text, ''), 'profile') ->> 'decision' <> 'clear'
     or exists (select 1 from app_private.reserved_names where lower(p_business_name) ~ pattern) then
    return jsonb_build_object('ok', false, 'code', 'TEXT_REJECTED'); end if;
  v_exact := st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography;

  select * into v_ap from app_private.employer_approval where user_id = p_uid for update;             -- serialises with the admin decision
  v_exists := found;
  if v_exists and v_ap.state = 'approved' and app_private.approval_required() then
    select coalesce(p_area_id, area_id) into v_area from public.employer_profiles where user_id = p_uid;
    v_changed := app_private.checked_changes(p_uid, p_business_name, p_business_type, v_addr, v_area, v_exact);
    if cardinality(v_changed) > 0 then                                                                -- staged: workers keep seeing the approved details
      insert into app_private.employer_change_requests(employer_id, business_name, business_type, area_id, location, address_text_enc, key_id, status, reason_code, submitted_at)
      values (p_uid, left(trim(p_business_name), 80), p_business_type, v_area, v_exact, app_private.seal(v_addr, 1), case when v_addr is null then null else 1 end, 'pending', null, app_private.clock())
      on conflict (employer_id) do update set business_name = excluded.business_name, business_type = excluded.business_type, area_id = excluded.area_id, location = excluded.location,
        address_text_enc = excluded.address_text_enc, key_id = excluded.key_id, status = 'pending', reason_code = null,
        submitted_at = case when app_private.employer_change_requests.status = 'pending' then app_private.employer_change_requests.submitted_at else excluded.submitted_at end;   -- editing again does not reset the promise
      update app_private.employer_approval set details_version = details_version + 1 where user_id = p_uid;
      insert into app_private.employer_verification_records(employer_id, decision, actor_id, created_at) values (p_uid, 'change_submitted', p_uid, app_private.clock());
      return jsonb_build_object('ok', true, 'approval_state', 'recheck', 'staged', true, 'changed_fields', to_jsonb(v_changed));
    end if;
  end if;
  delete from app_private.employer_change_requests where employer_id = p_uid;                         -- the saved values equal the approved ones (or no gate)
  perform app_private.apply_employer_details(p_uid, p_business_name, p_business_type, v_area, v_exact, app_private.seal(v_addr, 1), case when v_addr is null then null else 1 end);
  if v_exists then
    update app_private.employer_approval set details_version = details_version + 1 where user_id = p_uid;
    if v_ap.state = 'rejected' and app_private.can_resubmit(p_uid) then
      update app_private.employer_approval set state = 'waiting', reason_code = null, submitted_at = app_private.clock() where user_id = p_uid;
      insert into app_private.employer_verification_records(employer_id, decision, actor_id, created_at) values (p_uid, 'resubmitted', p_uid, app_private.clock());
    end if;
  end if;
  return jsonb_build_object('ok', true, 'approval_state', app_private.employer_state(p_uid), 'staged', false, 'changed_fields', '[]'::jsonb);
end $$;
revoke execute on function app_private.write_employer_profile(uuid, text, text, text, double precision, double precision, int) from public, anon, authenticated;

create or replace function public.upsert_employer_profile(p_business_name text, p_business_type text, p_address_text text, p_lat double precision, p_lng double precision, p_area_id int) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid();
begin
  perform app_private.assert_onboarded(v_uid);
  if not exists (select 1 from public.employer_profiles where user_id = v_uid) then raise exception 'NEEDS_SETUP' using errcode = 'PT412', hint = 'employer'; end if;
  perform app_private.rate_limit(v_uid, 'employer_details', 10, interval '1 day');
  return app_private.write_employer_profile(v_uid, p_business_name, p_business_type, p_address_text, p_lat, p_lng, p_area_id);
end $$;

-- "Send again" without editing
create function public.request_employer_review() returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_state text;
begin
  perform app_private.assert_onboarded(v_uid);
  perform 1 from app_private.employer_approval where user_id = v_uid for update;
  if not found then raise exception 'NEEDS_SETUP' using errcode = 'PT412', hint = 'employer'; end if;
  v_state := app_private.employer_state(v_uid);
  if v_state in ('waiting', 'recheck') then return jsonb_build_object('ok', true, 'approval_state', v_state, 'changed', false); end if;
  if v_state = 'approved' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  if not app_private.can_resubmit(v_uid) then raise exception 'REVIEW_NOT_ALLOWED' using errcode = 'PT403'; end if;
  perform app_private.rate_limit(v_uid, 'employer_review', 3, interval '1 day');
  if v_state = 'rejected' then
    update app_private.employer_approval set state = 'waiting', reason_code = null, submitted_at = app_private.clock(), details_version = details_version + 1 where user_id = v_uid;
  else
    update app_private.employer_change_requests set status = 'pending', reason_code = null, submitted_at = app_private.clock() where employer_id = v_uid;
    update app_private.employer_approval set details_version = details_version + 1 where user_id = v_uid;
  end if;
  insert into app_private.employer_verification_records(employer_id, decision, actor_id, created_at) values (v_uid, 'resubmitted', v_uid, app_private.clock());
  return jsonb_build_object('ok', true, 'approval_state', app_private.employer_state(v_uid), 'changed', true);
end $$;

-- "Use my old details": drops the pending or refused change; the approved details were live all along
create function public.withdraw_employer_change() returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_n int;
begin
  perform app_private.assert_onboarded(v_uid);
  perform 1 from app_private.employer_approval where user_id = v_uid for update;
  if not found then raise exception 'NEEDS_SETUP' using errcode = 'PT412', hint = 'employer'; end if;
  delete from app_private.employer_change_requests where employer_id = v_uid;
  get diagnostics v_n = row_count;
  if v_n > 0 then
    update app_private.employer_approval set details_version = details_version + 1 where user_id = v_uid;
    insert into app_private.employer_verification_records(employer_id, decision, actor_id, created_at) values (v_uid, 'withdrawn', v_uid, app_private.clock());
  end if;
  return jsonb_build_object('ok', true, 'approval_state', app_private.employer_state(v_uid), 'changed', v_n > 0);
end $$;

-- the owner's own details, to prefill the edit screen (get_me never carries an address or a coordinate)
create function public.get_my_hiring_details() returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); e public.employer_profiles%rowtype; p app_private.employer_private%rowtype; c app_private.employer_change_requests%rowtype; v_pending jsonb; v_changed text[] := '{}';
begin
  perform app_private.assert_onboarded(v_uid);
  select * into e from public.employer_profiles where user_id = v_uid;
  if not found then raise exception 'NEEDS_SETUP' using errcode = 'PT412', hint = 'employer'; end if;
  select * into p from app_private.employer_private where user_id = v_uid;
  select * into c from app_private.employer_change_requests where employer_id = v_uid;
  if found then
    v_changed := app_private.checked_changes(v_uid, c.business_name, c.business_type, app_private.unseal(c.address_text_enc, coalesce(c.key_id, 1)), c.area_id, c.location);
    v_pending := jsonb_build_object('business_name', c.business_name, 'business_type', c.business_type, 'area_id', c.area_id,
      'lat', st_y(c.location::geometry), 'lng', st_x(c.location::geometry), 'address_text', app_private.unseal(c.address_text_enc, coalesce(c.key_id, 1)));
  end if;
  return jsonb_build_object('ok', true, 'approval_state', app_private.employer_state(v_uid),
    'current', jsonb_build_object('business_name', e.business_name, 'business_type', e.business_type, 'area_id', e.area_id,
      'lat', st_y(p.location::geometry), 'lng', st_x(p.location::geometry), 'address_text', app_private.unseal(p.address_text_enc, coalesce(p.key_id, 1))),
    'pending', v_pending, 'changed_fields', to_jsonb(v_changed));
end $$;

-- get_me.employer.approval
create function app_private.approval_summary(u uuid) returns jsonb language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare a app_private.employer_approval%rowtype; v_state text := app_private.employer_state(u); v_since timestamptz; v_n int := 0; v_last timestamptz; v_paused boolean := app_private.hiring_paused(u);
begin
  select * into a from app_private.employer_approval where user_id = u;
  if v_state in ('waiting', 'recheck') then
    v_since := case when v_state = 'waiting' then a.submitted_at else (select submitted_at from app_private.employer_change_requests where employer_id = u) end;
    select n, last_at into v_n, v_last from app_private.call_attempts(u, v_since);
  end if;
  return jsonb_build_object('required', app_private.approval_required(), 'state', v_state, 'reason_code', app_private.approval_reason(u),
    'can_resubmit', v_state in ('rejected', 'recheck_rejected') and app_private.can_resubmit(u),
    'can_post', not v_paused and (not app_private.approval_required() or v_state = 'approved'),
    'hiring_paused', v_paused, 'submitted_at', v_since, 'due_at', app_private.approval_due_at(v_since), 'call_attempts', v_n, 'last_call_attempt_at', v_last);
end $$;
revoke execute on function app_private.approval_summary(uuid) from public, anon, authenticated;

create or replace function public.post_job(p_job jsonb, p_client_request_id uuid)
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
  if app_private.hiring_paused(v_uid) then raise exception 'HIRING_PAUSED' using errcode = 'PT403'; end if;                          -- D30 #9
  if app_private.approval_required() and app_private.employer_state(v_uid) <> 'approved' then                                        -- D30
    raise exception 'EMPLOYER_NOT_APPROVED' using errcode = 'PT403', hint = app_private.employer_state(v_uid); end if;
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
create or replace function public.get_me()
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
      'cancels_late', app_private.employer_cancels_late(v_uid),
      'approval', app_private.approval_summary(v_uid));
  end if;
  return jsonb_build_object('ok', true, 'user_id', v_uid, 'account_status', p.account_status, 'can_use_app', v_active, 'next_step', v_next,
    'onboarded', v_onb, 'display_name', p.display_name,
    'active_mode', case when v_onb then p.active_mode end,
    'spaces', jsonb_build_object('seeker', v_sk is not null, 'employer', v_em is not null),
    'seeker', v_sk, 'employer', v_em,
    'terms_to_accept', case when v_cur then null else jsonb_build_object('terms_version', v ->> 'terms_version', 'privacy_version', v ->> 'privacy_version') end,
    'terms_version', v ->> 'terms_version', 'privacy_version', v ->> 'privacy_version');
end $function$;
create or replace function public.get_public_config() returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object('versions', app_private.cfg('versions'), 'features', app_private.cfg('features'),
    'limits', jsonb_build_object('lifecycle', app_private.cfg('lifecycle'), 'cancel_tiers', app_private.cfg('cancel_tiers'), 'jobs', app_private.cfg('jobs'),
                                 'compensation', app_private.cfg('compensation'), 'reminders', app_private.cfg('reminders'), 'pay', app_private.cfg('pay'), 'feed', app_private.cfg('feed'),
                                 'apply', app_private.cfg('apply'), 'employer_band', app_private.cfg('employer_band')),
    'location', jsonb_build_object('approx_radius_m', app_private.cfg('location') -> 'approx_radius_m', 'band_km', app_private.cfg('location') -> 'band_km',
                                   'pilot_bbox', app_private.cfg('location') -> 'pilot_bbox'),
    'languages', app_private.cfg('languages'),
    'approval', jsonb_build_object('required', app_private.cfg('approval') -> 'required', 'team_phone', app_private.cfg('approval') -> 'team_phone',
                                   'open', app_private.cfg('approval') -> 'open', 'close', app_private.cfg('approval') -> 'close', 'days', app_private.cfg('approval') -> 'days')) $$;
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

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values
  ('request_employer_review', 'written', 'S2', true), ('withdraw_employer_change', 'written', 'S2', true), ('get_my_hiring_details', 'written', 'S2', true)
  on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
