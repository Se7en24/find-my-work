-- =====================================================================
-- FMW | Admin backend 2 | part 4: keyset paging for the two queues, server-side filters for the audit log. Old calls keep working (every new parameter has a default).
-- The cursor of the two queues is OPAQUE text ("<timestamp>|<uuid>"): pass back next_cursor unchanged. Lists are reads: no fresh second factor needed.
-- Errors: 403 FORBIDDEN, 422 INVALID_LIMIT | INVALID_CURSOR | INVALID_ACTION | INVALID_RANGE. Nothing is echoed.
-- =====================================================================
drop function public.admin_list_employers_to_verify(integer);
drop function public.admin_list_held_jobs(integer);
drop function public.admin_list_audit(integer, bigint);

-- cursor text -> (timestamptz, uuid); a bad one is INVALID_CURSOR
create function app_private.parse_queue_cursor(p_cursor text, out ts timestamptz, out id uuid) returns record
language plpgsql immutable set search_path = pg_temp as $$
begin
  if p_cursor is null then return; end if;
  if p_cursor !~ '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{6}Z\|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then raise exception 'INVALID_CURSOR' using errcode = 'PT422'; end if;
  begin ts := split_part(p_cursor, '|', 1)::timestamptz; id := split_part(p_cursor, '|', 2)::uuid;
  exception when others then raise exception 'INVALID_CURSOR' using errcode = 'PT422'; end;
end $$;
create function app_private.make_queue_cursor(p_ts timestamptz, p_id uuid) returns text language sql immutable set search_path = pg_temp as $$
  select to_char(p_ts at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') || '|' || p_id::text $$;

-- employers to verify: oldest first (signed up, then id). Adds area_name. Returns {ok, items, next_cursor}.
create function public.admin_list_employers_to_verify(p_limit integer default 50, p_cursor text default null) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin(); v_items jsonb; v_next text; c record;
begin
  if p_limit is null or p_limit not between 1 and 100 then raise exception 'INVALID_LIMIT' using errcode = 'PT422'; end if;
  select * into c from app_private.parse_queue_cursor(p_cursor);
  with q as (
    select e.user_id, p.created_at, row_number() over (order by p.created_at, e.user_id) rn,
           jsonb_build_object('employer_id', e.user_id, 'business_name', e.business_name, 'display_label', e.display_label, 'business_type', e.business_type, 'area_id', e.area_id,
             'area_name', a.name, 'phone_masked', app_private.mask_phone(u.phone), 'signed_up_at', p.created_at, 'assisted_onboarding', coalesce(t.assisted_onboarding, false),
             'held_jobs', (select count(*) from public.jobs j where j.employer_id = e.user_id and j.moderation_status = 'held' and j.status = 'open')) x
      from app_private.waiting_employers() w join public.employer_profiles e on e.user_id = w.employer_id join public.profiles p on p.id = e.user_id
      left join auth.users u on u.id = e.user_id left join app_private.employer_trust t on t.user_id = e.user_id left join public.areas a on a.id = e.area_id
     where p_cursor is null or (p.created_at, e.user_id) > (c.ts, c.id)
     order by p.created_at, e.user_id limit p_limit + 1)
  select coalesce(jsonb_agg(x order by rn) filter (where rn <= p_limit), '[]'),
         (select app_private.make_queue_cursor(q2.created_at, q2.user_id) from q q2 where q2.rn = p_limit and exists (select 1 from q q3 where q3.rn = p_limit + 1))
    into v_items, v_next from q;
  return jsonb_build_object('ok', true, 'items', v_items, 'next_cursor', v_next);
end $$;

-- held jobs: soonest start first (start, then id). Returns {ok, items, next_cursor}.
create function public.admin_list_held_jobs(p_limit integer default 50, p_cursor text default null) returns jsonb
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
             'first_job_cleared', coalesce(t.first_job_cleared_at is not null, false)) x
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

-- audit log: newest first, cursor = id of the last row seen (unchanged). Filters: p_action exact (lowercase letters and underscores), p_from inclusive, p_to EXCLUSIVE.
create function public.admin_list_audit(p_limit integer default 50, p_cursor bigint default null, p_action text default null, p_from timestamptz default null, p_to timestamptz default null) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin('admin'); v_items jsonb; v_next bigint;
begin
  if p_limit is null or p_limit not between 1 and 200 then raise exception 'INVALID_LIMIT' using errcode = 'PT422'; end if;
  if p_cursor is not null and p_cursor < 1 then raise exception 'INVALID_CURSOR' using errcode = 'PT422'; end if;
  if p_action is not null and p_action !~ '^[a-z_]{2,60}$' then raise exception 'INVALID_ACTION' using errcode = 'PT422'; end if;
  if p_from is not null and p_to is not null and p_from >= p_to then raise exception 'INVALID_RANGE' using errcode = 'PT422'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'created_at', q.created_at, 'actor_id', q.actor_id, 'actor_kind', q.actor_kind, 'action', q.action,
           'target_type', q.target_type, 'target_id', q.target_id, 'details', q.details) order by q.id desc), '[]'), min(q.id)
    into v_items, v_next
    from (select * from app_private.audit_log l
           where (p_cursor is null or l.id < p_cursor) and (p_action is null or l.action = p_action)
             and (p_from is null or l.created_at >= p_from) and (p_to is null or l.created_at < p_to)
           order by l.id desc limit p_limit) q;
  return jsonb_build_object('ok', true, 'items', v_items,
    'next_cursor', case when v_next is not null and exists (select 1 from app_private.audit_log l where l.id < v_next and (p_action is null or l.action = p_action)
                                                              and (p_from is null or l.created_at >= p_from) and (p_to is null or l.created_at < p_to)) then v_next end);
end $$;

select app_private.grant_rpc_catalogue();
