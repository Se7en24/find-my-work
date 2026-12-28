-- =====================================================================
-- FMW | D30 employer approval | part 1: state, helpers, trust rules.
-- Approval ("may post") is SEPARATE from verification_level ("met in person"), which keeps its meaning.
-- Nothing is enforced until config approval.required is true (20261202000900).
-- =====================================================================

insert into app_private.app_config(key, value) values
  ('approval', '{"required": false, "pin_move_m": 100, "reject_limit": 3, "open": "09:00", "close": "18:00", "days": [1,2,3,4,5,6], "team_phone": null}')
on conflict (key) do nothing;

create table app_private.employer_approval (
  user_id uuid primary key references public.employer_profiles(user_id) on delete cascade,
  state text not null default 'waiting' check (state in ('waiting', 'approved', 'rejected')),
  reason_code text,
  submitted_at timestamptz not null,
  decided_at timestamptz,
  details_version integer not null default 1,        -- the admin decides on the version they read (STALE_DETAILS)
  rejections smallint not null default 0,
  approved_location extensions.geography(point, 4326),  -- the pin the team accepted: moves are measured from HERE, so small steps cannot add up
  pause_reason text,
  paused_at timestamptz
);
alter table app_private.employer_approval enable row level security;
revoke all on app_private.employer_approval from public, anon, authenticated;

-- a checked change of an approved employer waits here; the live profile (what workers see) keeps the approved values. Deleted on approve or withdraw.
create table app_private.employer_change_requests (
  employer_id uuid primary key references public.employer_profiles(user_id) on delete cascade,
  business_name text not null,
  business_type text not null,
  area_id integer references public.areas(id),
  location extensions.geography(point, 4326) not null,
  address_text_enc bytea,
  key_id integer,
  status text not null default 'pending' check (status in ('pending', 'rejected')),
  reason_code text,
  submitted_at timestamptz not null
);
alter table app_private.employer_change_requests enable row level security;
revoke all on app_private.employer_change_requests from public, anon, authenticated;

alter table app_private.employer_verification_records drop constraint employer_verification_records_decision_check;
alter table app_private.employer_verification_records add constraint employer_verification_records_decision_check
  check (decision in ('verified', 'unverified', 'rejected', 'approved', 'no_answer', 'resubmitted', 'change_submitted', 'withdrawn'));
alter table app_private.employer_verification_records drop constraint employer_verification_records_reason_code_check;
alter table app_private.employer_verification_records add constraint employer_verification_records_reason_code_check
  check (reason_code in ('wrong_details', 'wrong_place', 'cannot_confirm_business', 'unsuitable_business', 'duplicate_account', 'other', 'not_met'));

alter table app_private.employer_trust add column first_job_done_at timestamptz;      -- first job completed by the employer with at least one worker who attended

-- ---------- existing accounts ----------
insert into app_private.employer_approval(user_id, state, reason_code, submitted_at, decided_at, rejections, approved_location)
select e.user_id,
       case when e.verification_level = 'verified' then 'approved' when l.decision = 'rejected' then 'rejected' else 'waiting' end,
       case when e.verification_level <> 'verified' and l.decision = 'rejected' then l.reason_code end,
       p.created_at, case when e.verification_level = 'verified' then e.verified_at end,
       (select least(count(*), 100)::smallint from app_private.employer_verification_records r where r.employer_id = e.user_id and r.decision = 'rejected'),
       ep.location
  from public.employer_profiles e
  join public.profiles p on p.id = e.user_id
  left join app_private.employer_private ep on ep.user_id = e.user_id
  left join lateral (select r.decision, r.reason_code from app_private.employer_verification_records r where r.employer_id = e.user_id order by r.id desc limit 1) l on true;
-- LOCAL stacks only: the two fixed seed employers of supabase/local/seed_local.sql count as approved
update app_private.employer_approval set state = 'approved', reason_code = null, decided_at = now()
 where user_id in ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000002')
   and exists (select 1 from app_private.app_config where key = 'runtime' and value ->> 'env' = 'local');
insert into app_private.employer_trust(user_id, first_job_done_at)
select j.employer_id, min(coalesce(j.completed_at, j.end_at)) from public.jobs j
 where j.status = 'completed' and not j.auto_closed and exists (select 1 from public.applications a where a.job_id = j.id and a.status = 'attended')
 group by j.employer_id
on conflict (user_id) do update set first_job_done_at = excluded.first_job_done_at;

-- ---------- helpers ----------
create function app_private.approval_required() returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((app_private.cfg('approval') ->> 'required')::boolean, false) $$;

-- 'waiting' | 'approved' | 'rejected' | 'recheck' | 'recheck_rejected'
create function app_private.employer_state(u uuid) returns text language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((select case when a.state <> 'approved' then a.state when c.employer_id is null then 'approved' when c.status = 'pending' then 'recheck' else 'recheck_rejected' end
                     from app_private.employer_approval a left join app_private.employer_change_requests c on c.employer_id = a.user_id where a.user_id = u), 'waiting') $$;

-- D30: suspend = no NEW hiring. employer_trust.frozen is the switch (it also keeps blocking the nightly "established")
create function app_private.hiring_paused(u uuid) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((select t.frozen from app_private.employer_trust t where t.user_id = u), false) $$;

create function app_private.approval_reason(u uuid) returns text language sql stable security definer set search_path = public, pg_temp as $$
  select case when a.state = 'rejected' then a.reason_code when c.status = 'rejected' then c.reason_code end
    from app_private.employer_approval a left join app_private.employer_change_requests c on c.employer_id = a.user_id where a.user_id = u $$;

-- "send again" is offered unless the reason is final or the account was refused too often
create function app_private.can_resubmit(u uuid) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((select a.rejections < coalesce((app_private.cfg('approval') ->> 'reject_limit')::int, 3)
                      and coalesce(app_private.approval_reason(u), '') not in ('duplicate_account', 'unsuitable_business')
                     from app_private.employer_approval a where a.user_id = u), true) $$;

-- D30 promise: a call within one working day (config days and hours, India time; public holidays are not modelled)
create function app_private.approval_due_at(p_from timestamptz) returns timestamptz language plpgsql stable security definer set search_path = public, pg_temp as $$
declare c jsonb := app_private.cfg('approval'); v timestamp := p_from at time zone 'Asia/Kolkata';
        v_open time := coalesce((c ->> 'open')::time, '09:00'); v_close time := coalesce((c ->> 'close')::time, '18:00');
        v_days int[] := coalesce((select array_agg(x::int) from jsonb_array_elements_text(c -> 'days') x), array[1,2,3,4,5,6]); i int := 0;
begin
  if p_from is null then return null; end if;
  if v::time >= v_close or not (extract(isodow from v)::int = any (v_days)) then v := (v::date + 1) + v_open;
  elsif v::time < v_open then v := v::date + v_open; end if;
  while not (extract(isodow from v)::int = any (v_days)) and i < 14 loop v := v + interval '1 day'; i := i + 1; end loop;
  loop v := v + interval '1 day'; i := i + 1; exit when extract(isodow from v)::int = any (v_days) or i > 28; end loop;
  return v at time zone 'Asia/Kolkata';
end $$;

create function app_private.call_attempts(u uuid, p_since timestamptz, out n integer, out last_at timestamptz) returns record
language sql stable security definer set search_path = public, pg_temp as $$
  select count(*)::int, max(r.created_at) from app_private.employer_verification_records r where r.employer_id = u and r.decision = 'no_answer' and r.created_at >= p_since $$;

-- the checked fields that differ from the approved ones. Name: case and extra spaces ignored. Address (and area): case and spaces ignored. Pin: more than approval.pin_move_m from the APPROVED pin.
create function app_private.checked_changes(u uuid, p_name text, p_type text, p_address text, p_area integer, p_exact extensions.geography) returns text[]
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare e public.employer_profiles%rowtype; p app_private.employer_private%rowtype; v_ref geography; v text[] := '{}'; v_old_addr text;
begin
  select * into e from public.employer_profiles where user_id = u;
  select * into p from app_private.employer_private where user_id = u;
  select approved_location into v_ref from app_private.employer_approval where user_id = u;
  v_old_addr := app_private.unseal(p.address_text_enc, coalesce(p.key_id, 1));
  if lower(regexp_replace(btrim(coalesce(p_name, '')), '\s+', ' ', 'g')) <> lower(regexp_replace(btrim(coalesce(e.business_name, '')), '\s+', ' ', 'g')) then v := v || 'name'::text; end if;
  if p_type is distinct from e.business_type then v := v || 'business_type'::text; end if;
  if lower(regexp_replace(coalesce(p_address, ''), '\s+', '', 'g')) <> lower(regexp_replace(coalesce(v_old_addr, ''), '\s+', '', 'g'))
     or p_area is distinct from e.area_id then v := v || 'address'::text; end if;
  if st_distance(coalesce(v_ref, p.location), p_exact) > coalesce((app_private.cfg('approval') ->> 'pin_move_m')::numeric, 100) then v := v || 'place'::text; end if;
  return v;
end $$;

-- writes the live (published) details. C10: exact only for a non-household whose owner may expose it.
create function app_private.apply_employer_details(u uuid, p_name text, p_type text, p_area integer, p_exact extensions.geography, p_addr_enc bytea, p_key integer) returns void
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_cfg jsonb := app_private.cfg('location'); v_approx boolean; v_pub geography; v_rad int := (app_private.cfg('location') ->> 'approx_radius_m')::int;
begin
  v_approx := (p_type = 'household') or not app_private.may_expose_exact(u);
  insert into app_private.employer_private(user_id, location, address_text_enc, key_id) values (u, p_exact, p_addr_enc, p_key)
    on conflict (user_id) do update set location = excluded.location, address_text_enc = excluded.address_text_enc, key_id = excluded.key_id;
  v_pub := case when v_approx then app_private.place_centre(p_exact, v_rad, u) else p_exact end;
  insert into public.employer_profiles(user_id, business_name, business_type, area_id, public_location, location_exposure, public_radius_m)
  values (u, left(trim(p_name), 80), p_type, p_area, v_pub, case when v_approx then 'approx' else 'exact' end, case when v_approx then v_rad else 0 end)
  on conflict (user_id) do update set business_name = excluded.business_name, business_type = excluded.business_type, area_id = excluded.area_id,
    public_location = excluded.public_location, location_exposure = excluded.location_exposure, public_radius_m = excluded.public_radius_m, updated_at = now();
end $$;

-- ---------- rows follow the profile ----------
create function app_private.employer_approval_on_profile() returns trigger language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_loc geography;
begin
  select location into v_loc from app_private.employer_private where user_id = new.user_id;
  if tg_op = 'INSERT' then
    insert into app_private.employer_approval(user_id, state, submitted_at, decided_at, approved_location)
    values (new.user_id, case when new.verification_level = 'verified' then 'approved' else 'waiting' end, app_private.clock(),
            case when new.verification_level = 'verified' then app_private.clock() end, v_loc)
    on conflict (user_id) do nothing;
  elsif new.verification_level = 'verified' and old.verification_level is distinct from 'verified' then      -- met in person implies approved
    update app_private.employer_approval set state = 'approved', reason_code = null, rejections = 0, decided_at = app_private.clock(),
           approved_location = coalesce(case when state = 'approved' then approved_location end, v_loc) where user_id = new.user_id;
  elsif old.verification_level = 'verified' and new.verification_level is distinct from 'verified' and not app_private.approval_required() then
    update app_private.employer_approval set state = 'waiting' where user_id = new.user_id;      -- gate off: un-verify puts them back in the queue, as before
  end if;
  return null;
end $$;
create trigger employer_approval_insert after insert on public.employer_profiles for each row execute function app_private.employer_approval_on_profile();
create trigger employer_approval_verified after update of verification_level on public.employer_profiles for each row execute function app_private.employer_approval_on_profile();

-- D30 #2: the limits, the number rule and the approximate pin end with the first completed job (somebody attended; auto-closed jobs do not count)
create function app_private.employer_first_job_done() returns trigger language plpgsql security definer set search_path = public, extensions, pg_temp as $$
begin
  if new.status = 'completed' and old.status is distinct from 'completed' and not new.auto_closed
     and exists (select 1 from public.applications a where a.job_id = new.id and a.status = 'attended') then
    insert into app_private.employer_trust(user_id, first_job_done_at) values (new.employer_id, app_private.clock())
      on conflict (user_id) do update set first_job_done_at = coalesce(app_private.employer_trust.first_job_done_at, excluded.first_job_done_at);
    if app_private.approval_required() then
      update app_private.employer_trust set first_job_cleared_at = coalesce(first_job_cleared_at, app_private.clock()) where user_id = new.employer_id;
      perform app_private.refresh_employer_exposure(new.employer_id);
    end if;
  end if;
  return null;
end $$;
create trigger jobs_first_done after update of status on public.jobs for each row execute function app_private.employer_first_job_done();

create or replace function app_private.employer_tier(u uuid) returns text language sql stable security definer set search_path = public, pg_temp as $$
  select case when exists (select 1 from public.employer_profiles where user_id = u and verification_level = 'verified') then 'verified'
              when exists (select 1 from app_private.employer_trust where user_id = u and (established or (first_job_done_at is not null and app_private.approval_required()))) then 'established'
              else 'new' end $$;

create or replace function app_private.may_expose_exact(u uuid) returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select (not app_private.approval_required() or exists (select 1 from app_private.employer_approval where user_id = u and state = 'approved'))
     and (exists (select 1 from public.employer_profiles where user_id = u and verification_level = 'verified')
          or exists (select 1 from app_private.employer_trust where user_id = u and first_job_cleared_at is not null)) $$;

create or replace function app_private.release_held_job(p_job uuid, p_actor uuid default null) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_emp uuid;
begin
  update public.jobs set moderation_status = 'clear', moderation_reason = null where id = p_job and moderation_status = 'held' returning employer_id into v_emp;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  insert into app_private.employer_trust(user_id, first_job_cleared_at) values (v_emp, case when not app_private.approval_required() then app_private.clock() end)   -- D30: releasing a text-screen hold no longer publishes an exact pin
    on conflict (user_id) do update set first_job_cleared_at = coalesce(app_private.employer_trust.first_job_cleared_at, excluded.first_job_cleared_at);
  perform app_private.refresh_employer_exposure(v_emp);
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (p_actor, case when p_actor is null then 'system' else 'admin' end, 'approve_job', 'job', p_job::text, jsonb_build_object('employer', v_emp));
  perform app_private.enqueue_notification(v_emp, 'job_published', jsonb_build_object('job_id', p_job), 'published:' || p_job);
end $$;

-- ---------- was_booked: was this application Confirmed when it ended? (a backup or a pending applicant: no) ----------
alter table public.applications add column booked_at timestamptz;
alter table public.applications disable trigger applications_touch;       -- a backfill must not move updated_at (list order, retention)
update public.applications set booked_at = coalesce(decided_at, applied_at)
 where status in ('accepted', 'attended', 'no_show')
    or (status in ('job_cancelled', 'released', 'withdrawn') and (backup_at is null or promoted_at is not null)
        and (confirmed_at is not null or confirm_prompt_due_at is not null or reminder_due_at is not null or promoted_at is not null));
alter table public.applications enable trigger applications_touch;
create function app_private.set_booked_at() returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.status in ('pending', 'backup') then new.booked_at := null;
  elsif new.status in ('accepted', 'attended', 'no_show') and (new.booked_at is null or (tg_op = 'UPDATE' and old.status in ('pending', 'backup'))) then new.booked_at := app_private.clock();
  end if;
  return new;
end $$;
create trigger applications_booked_at before insert or update of status on public.applications for each row execute function app_private.set_booked_at();

revoke execute on function app_private.approval_required(), app_private.employer_state(uuid), app_private.hiring_paused(uuid), app_private.approval_reason(uuid),
  app_private.can_resubmit(uuid), app_private.approval_due_at(timestamptz), app_private.call_attempts(uuid, timestamptz),
  app_private.checked_changes(uuid, text, text, text, integer, extensions.geography),
  app_private.apply_employer_details(uuid, text, text, integer, extensions.geography, bytea, integer),
  app_private.employer_approval_on_profile(), app_private.employer_first_job_done(), app_private.set_booked_at() from public, anon, authenticated;
