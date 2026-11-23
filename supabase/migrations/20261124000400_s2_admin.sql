-- =====================================================================
-- FMW | Slice 2 backend | part 4: the founder's audited admin functions (D23), categories manager, admin reads.
-- Rules for every function here: SECURITY DEFINER, pinned search_path, app_private.assert_admin() first (is_admin() at aal2, never weakened),
-- one transaction (a failure writes nothing, a success writes its audit row in the same transaction), audit details are codes and ids only.
-- Errors: PT403 FORBIDDEN (not an admin, aal1, revoked, inactive), PT404 NOT_FOUND, PT409 INVALID_STATE, PT422 INVALID_REASON | INVALID_NOTE | INVALID_PAYLOAD |
-- INVALID_SLUG | INVALID_LABEL | INVALID_SORT | INVALID_PURPOSE | INVALID_LIMIT | INVALID_CURSOR, PT429 RATE_LIMITED. No message ever echoes an input.
-- =====================================================================

create function app_private.assert_admin(p_min admin_role default 'moderator') returns uuid
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v uuid := app_private.uid();
begin
  if v is null or not app_private.is_admin(p_min) or not app_private.is_active_user(v) then raise exception 'FORBIDDEN' using errcode = 'PT403'; end if;
  return v;
end $$;

-- a note is at most 64 characters, no control characters, no number-shaped runs, nothing the text screen would hold
create function app_private.assert_note(p_note text) returns void
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if p_note is null then return; end if;
  if char_length(p_note) > 64 or p_note ~ '[[:cntrl:]]' or regexp_replace(p_note, '[\s.()\-]', '', 'g') ~ '[0-9]{8,}'
     or app_private.screen_text(p_note, 'profile') ->> 'decision' <> 'clear' then
    raise exception 'INVALID_NOTE' using errcode = 'PT422'; end if;
end $$;

create function app_private.mask_phone(p text) returns text language sql immutable set search_path = pg_temp as $$
  select case when p is null then null
              when length(regexp_replace(p, '\D', '', 'g')) < 10 then 'xxxxxxxx'
              else '+' || left(regexp_replace(p, '\D', '', 'g'), length(regexp_replace(p, '\D', '', 'g')) - 10) || ' '
                   || substr(right(regexp_replace(p, '\D', '', 'g'), 10), 1, 2) || 'xxx xx' || right(regexp_replace(p, '\D', '', 'g'), 3) end $$;

-- ---------- get_my_admin_role: the caller's own role at aal2, otherwise no row ----------
create function public.get_my_admin_role() returns table (role admin_role)
language sql stable security definer set search_path = public, pg_temp as $$
  select r.role from app_private.admin_roles r where r.user_id = app_private.uid() and r.revoked_at is null and app_private.jwt_aal() = 'aal2' $$;

-- ---------- admin_verify_employer ----------
-- p_verified true: level verified, first_job_cleared_at set, profile pin re-published as exact for business types (household stays approx). Does NOT release held jobs.
-- p_verified false: back to unverified (a mistake correction); published pins already shown are not hidden again; held and clear jobs keep their state.
-- The note (<= 64 chars) lives in app_private.employer_verification_records; the audit row only says note_present. Repeat call = no-op ({changed:false}).
create function public.admin_verify_employer(p_employer_id uuid, p_verified boolean, p_note text default null, p_assisted boolean default false) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_level text;
begin
  if p_employer_id is null or p_verified is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  perform app_private.assert_note(p_note);
  select verification_level into v_level from public.employer_profiles where user_id = p_employer_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if p_verified then
    if v_level = 'verified' then return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'verified', true, 'changed', false); end if;
    perform app_private.set_employer_verified(p_employer_id, coalesce(p_assisted, false), v_admin, p_note is not null);
  else
    if v_level <> 'verified' then return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'verified', false, 'changed', false); end if;
    update public.employer_profiles set verification_level = 'phone', verified_at = null where user_id = p_employer_id;
    insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
      values (v_admin, 'admin', 'unverify_employer', 'user', p_employer_id::text, jsonb_build_object('note_present', p_note is not null));
  end if;
  insert into app_private.employer_verification_records(employer_id, decision, note, actor_id)
    values (p_employer_id, case when p_verified then 'verified' else 'unverified' end, nullif(trim(p_note), ''), v_admin);
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'verified', p_verified, 'changed', true);
end $$;

-- ---------- admin_reject_employer: declines to verify; the employer stays unverified and can still post (their posts stay held) ----------
create function public.admin_reject_employer(p_employer_id uuid, p_reason_code text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_level text;
begin
  if p_employer_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  if p_reason_code is null or p_reason_code not in ('not_met','cannot_confirm_business','duplicate_account','unsuitable_business','other') then
    raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  perform app_private.assert_note(p_note);
  select verification_level into v_level from public.employer_profiles where user_id = p_employer_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_level = 'verified' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;     -- take verification back first (admin_verify_employer with false)
  insert into app_private.employer_verification_records(employer_id, decision, reason_code, note, actor_id)
    values (p_employer_id, 'rejected', p_reason_code, nullif(trim(p_note), ''), v_admin);
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'reject_employer', 'user', p_employer_id::text, jsonb_build_object('reason', p_reason_code, 'note_present', p_note is not null));
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'rejected', true);
end $$;

-- ---------- admin_reveal_phone: the full number of ONE not-yet-verified employer, purpose 'verify' only, 30 per hour per admin, audited (no number in the audit row) ----------
create function public.admin_reveal_phone(p_employer_id uuid, p_purpose text) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_phone text; v_level text;
begin
  if p_purpose is distinct from 'verify' then raise exception 'INVALID_PURPOSE' using errcode = 'PT422'; end if;
  if p_employer_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  select verification_level into v_level from public.employer_profiles where user_id = p_employer_id;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_level = 'verified' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;      -- no reason to read a verified employer's number for verification
  perform app_private.rate_limit(v_admin, 'admin_reveal_phone', 30, interval '1 hour');
  select '+' || ltrim(u.phone, '+') into v_phone from auth.users u where u.id = p_employer_id;
  if v_phone is null then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'reveal_phone', 'user', p_employer_id::text, jsonb_build_object('purpose', 'verify'));
  return jsonb_build_object('ok', true, 'employer_id', p_employer_id, 'phone', v_phone);
end $$;

-- ---------- admin_approve_job: releases a held job; a start that has passed changes nothing ----------
create function public.admin_approve_job(p_job_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); j public.jobs%rowtype;
begin
  if p_job_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  select * into j from public.jobs where id = p_job_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if j.moderation_status = 'clear' then return jsonb_build_object('ok', true, 'job_id', p_job_id, 'changed', false); end if;      -- second call: idempotent
  if j.moderation_status <> 'held' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;                          -- removed
  if j.start_at <= app_private.clock() then return jsonb_build_object('ok', false, 'code', 'JOB_STARTED'); end if;
  if j.status <> 'open' then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;                                      -- cancelled by the employer while held
  perform app_private.release_held_job(p_job_id, v_admin);
  return jsonb_build_object('ok', true, 'job_id', p_job_id, 'changed', true);
end $$;

-- ---------- admin_remove_job: a job leaves for everyone but its owner; people on it are released with no penalty and no compensation record ----------
create function public.admin_remove_job(p_job_id uuid, p_reason_code text) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); j public.jobs%rowtype; a record; v_n int := 0;
begin
  if p_job_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  if p_reason_code is null or p_reason_code not in ('scam_fee','off_platform_contact','adult','duplicate','wrong_category','other') then
    raise exception 'INVALID_REASON' using errcode = 'PT422'; end if;
  select * into j from public.jobs where id = p_job_id for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if j.moderation_status = 'removed' then return jsonb_build_object('ok', true, 'job_id', p_job_id, 'changed', false); end if;
  if j.status not in ('open','filled') then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;
  perform 1 from public.applications where job_id = p_job_id order by id for update;
  for a in select id, seeker_id, status from public.applications where job_id = p_job_id and status in ('pending','accepted','backup') order by id loop
    update public.applications set status = 'job_cancelled', accepted_period = null, decided_at = app_private.clock() where id = a.id;
    v_n := v_n + 1;
    perform app_private.enqueue_notification(a.seeker_id, 'job_cancelled', jsonb_build_object('job_id', p_job_id, 'tier', 0, 'compensation_inr', 0, 'under_review', false), 'jc:' || a.id);
  end loop;
  update public.jobs set moderation_status = 'removed', moderation_reason = p_reason_code, confirmed_count = 0, backup_filled = 0 where id = p_job_id;
  perform app_private.enqueue_notification(j.employer_id, 'job_removed', jsonb_build_object('job_id', p_job_id), 'removed:' || p_job_id);
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'remove_job', 'job', p_job_id::text, jsonb_build_object('reason', p_reason_code, 'employer', j.employer_id));
  return jsonb_build_object('ok', true, 'job_id', p_job_id, 'changed', true, 'released_applications', v_n);
end $$;

-- ---------- admin_upsert_category: new categories need no app release; the slug is the key and never changes ----------
create function public.admin_upsert_category(p_slug text, p_label_en text, p_sort_order integer default null, p_is_active boolean default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin('admin'); v_label text := trim(p_label_en); v_created boolean; v_active boolean;
begin
  if p_slug is null or p_slug !~ '^[a-z0-9_]{2,40}$' or p_slug ~ '[0-9]{8,}' then raise exception 'INVALID_SLUG' using errcode = 'PT422'; end if;
  if v_label is null or char_length(v_label) not between 2 and 40 or v_label ~ '[[:cntrl:]]' then raise exception 'INVALID_LABEL' using errcode = 'PT422'; end if;
  if p_sort_order is not null and p_sort_order not between 0 and 30000 then raise exception 'INVALID_SORT' using errcode = 'PT422'; end if;
  if p_slug = 'other' and p_is_active is false then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;      -- the catch-all stays
  insert into public.categories(slug, admin_label, label_en, sort_order, is_active)
    values (p_slug, v_label, v_label, coalesce(p_sort_order, 100), coalesce(p_is_active, true))
  on conflict (slug) do update set label_en = excluded.label_en, sort_order = coalesce(p_sort_order, public.categories.sort_order),
                                   is_active = coalesce(p_is_active, public.categories.is_active)
  returning (xmax = 0), is_active into v_created, v_active;
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'upsert_category', 'category', p_slug, jsonb_build_object('created', v_created, 'active', v_active));
  return jsonb_build_object('ok', true, 'slug', p_slug, 'created', v_created, 'is_active', v_active);
end $$;

-- ---------- admin reads (PII-minimised: phones masked, no address, no exact point) ----------
create function public.admin_list_employers_to_verify(p_limit integer default 50) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_items jsonb;
begin
  if p_limit is null or p_limit not between 1 and 100 then raise exception 'INVALID_LIMIT' using errcode = 'PT422'; end if;
  select coalesce(jsonb_agg(x order by x ->> 'signed_up_at', x ->> 'employer_id'), '[]') into v_items from (
    select jsonb_build_object('employer_id', e.user_id, 'business_name', e.business_name, 'display_label', e.display_label, 'business_type', e.business_type, 'area_id', e.area_id,
             'phone_masked', app_private.mask_phone(u.phone), 'signed_up_at', p.created_at, 'assisted_onboarding', coalesce(t.assisted_onboarding, false),
             'held_jobs', (select count(*) from public.jobs j where j.employer_id = e.user_id and j.moderation_status = 'held' and j.status = 'open')) x
      from public.employer_profiles e join public.profiles p on p.id = e.user_id left join auth.users u on u.id = e.user_id
      left join app_private.employer_trust t on t.user_id = e.user_id
     where e.verification_level <> 'verified' and app_private.is_active_user(e.user_id)
       and coalesce((select r.decision from app_private.employer_verification_records r where r.employer_id = e.user_id order by r.id desc limit 1), '') <> 'rejected'
     order by p.created_at, e.user_id limit p_limit) q;
  return jsonb_build_object('ok', true, 'items', v_items);
end $$;

create function public.admin_list_held_jobs(p_limit integer default 50) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_items jsonb;
begin
  if p_limit is null or p_limit not between 1 and 100 then raise exception 'INVALID_LIMIT' using errcode = 'PT422'; end if;
  select coalesce(jsonb_agg(x order by x ->> 'start_at', x ->> 'job_id'), '[]') into v_items from (
    select jsonb_build_object('job_id', j.id, 'title', j.title, 'description', j.description, 'requirements', j.requirements, 'category_slug', j.category_slug,
             'category_label', c.label_en, 'pay_type', j.pay_type, 'amount_inr', j.pay_min_inr, 'pay_flag', s.pay_flag, 'start_at', j.start_at, 'end_at', j.end_at,
             'needed_count', j.needed_count, 'backup_count', j.backup_count, 'location_exposure', j.location_exposure, 'created_at', j.created_at,
             'screening_score', s.score, 'screening_matches', s.matches,
             'employer_id', e.user_id, 'employer_label', e.display_label, 'business_name', e.business_name, 'business_type', e.business_type,
             'phone_masked', app_private.mask_phone(u.phone), 'verification_level', e.verification_level,
             'first_job_cleared', coalesce(t.first_job_cleared_at is not null, false)) x
      from public.jobs j join public.employer_profiles e on e.user_id = j.employer_id join public.categories c on c.slug = j.category_slug
      left join app_private.job_screening s on s.job_id = j.id left join auth.users u on u.id = j.employer_id left join app_private.employer_trust t on t.user_id = j.employer_id
     where j.moderation_status = 'held' and j.status = 'open' and j.start_at > app_private.clock()
     order by j.start_at, j.id limit p_limit) q;
  return jsonb_build_object('ok', true, 'items', v_items);
end $$;

create function public.admin_list_audit(p_limit integer default 50, p_cursor bigint default null) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin('admin'); v_items jsonb; v_next bigint;
begin
  if p_limit is null or p_limit not between 1 and 200 then raise exception 'INVALID_LIMIT' using errcode = 'PT422'; end if;
  if p_cursor is not null and p_cursor < 1 then raise exception 'INVALID_CURSOR' using errcode = 'PT422'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'created_at', q.created_at, 'actor_id', q.actor_id, 'actor_kind', q.actor_kind, 'action', q.action,
           'target_type', q.target_type, 'target_id', q.target_id, 'details', q.details) order by q.id desc), '[]'), min(q.id)
    into v_items, v_next
    from (select * from app_private.audit_log where (p_cursor is null or id < p_cursor) order by id desc limit p_limit) q;
  return jsonb_build_object('ok', true, 'items', v_items,
    'next_cursor', case when v_next is not null and exists (select 1 from app_private.audit_log where id < v_next) then v_next end);
end $$;

create function public.admin_list_categories() returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin('admin');
begin
  return jsonb_build_object('ok', true, 'items', coalesce((select jsonb_agg(jsonb_build_object('slug', c.slug, 'label_en', c.label_en, 'sort_order', c.sort_order, 'is_active', c.is_active,
      'jobs_count', (select count(*) from public.jobs j where j.category_slug = c.slug),
      'seekers_count', (select count(*) from public.seeker_profiles sp where c.slug = any (sp.skills))) order by c.sort_order, c.slug) from public.categories c), '[]'));
end $$;

-- ---------- catalogue: the only way these functions get an execute grant ----------
update app_private.rpc_catalogue set status = 'written' where name in ('get_my_admin_role','admin_verify_employer','admin_approve_job','admin_remove_job');
insert into app_private.rpc_catalogue(name, status, slice, in_scope) values
  ('admin_reject_employer','written','S2',true), ('admin_reveal_phone','written','S2',true), ('admin_upsert_category','written','S2',true),
  ('admin_list_employers_to_verify','written','S2',true), ('admin_list_held_jobs','written','S2',true), ('admin_list_audit','written','S2',true),
  ('admin_list_categories','written','S2',true)
on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
