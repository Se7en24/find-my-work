-- =====================================================================
-- FMW | Slice 7 round 1 part 3: block, unblock, list (D33 #1, #3). Silent: the blocked person is told nothing and sees only what a closed job looks like.
--   block_user(p_user_id)   the target must share an application with the caller (else NOT_FOUND, like a missing user); not self, not an admin; 50 a day (RATE_LIMITED); at most 200 (422 BLOCK_LIMIT);
--                           idempotent. In the same transaction every pending, standby and confirmed application between the two is ended with NO reliability event and NO new compensation:
--                           the blocked worker sees the ordinary "job cancelled", the blocked employer sees the ordinary "a worker cancelled". Compensation records that already exist stay owed.
--                           Unread alerts that name the other person's jobs or applications are removed for both.
--   unblock_user(p_user_id) visibility only; nothing that was cancelled comes back.
--   list_blocks()           {ok, items:[{user_id, role 'employer' | 'worker', name, blocked_at}]}, newest first, at most 200.
-- =====================================================================
create function app_private.cancel_pair_applications(p_blocker uuid, p_blocked uuid) returns integer
language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; a public.applications%rowtype; j public.jobs%rowtype; v_n int := 0; v_keys text[] := array['']::text[]; v_freed boolean; v_by_worker boolean; v_promoted uuid; v_now timestamptz := app_private.clock();
begin
  -- every job of the pair is locked first, in id order, before any application is touched (a decide on one job checks the worker's other bookings: touching job A's rows before job B's lock is a deadlock)
  perform 1 from public.jobs x where x.id in (select x2.id from public.applications ap join public.jobs x2 on x2.id = ap.job_id
            where ((ap.seeker_id = p_blocker and x2.employer_id = p_blocked) or (ap.seeker_id = p_blocked and x2.employer_id = p_blocker)) and ap.status in ('pending', 'backup', 'accepted')) order by x.id for update;
  for r in select distinct x.id job_id from public.applications ap join public.jobs x on x.id = ap.job_id
            where ((ap.seeker_id = p_blocker and x.employer_id = p_blocked) or (ap.seeker_id = p_blocked and x.employer_id = p_blocker)) and ap.status in ('pending', 'backup', 'accepted') order by 1 loop
    select * into j from public.jobs where id = r.job_id for update;                           -- job rows by id, then application rows by id
    v_freed := false;
    for a in select * from public.applications ap where ap.job_id = j.id and ap.seeker_id in (p_blocker, p_blocked) and ap.seeker_id <> j.employer_id and ap.status in ('pending', 'backup', 'accepted') order by ap.id for update loop
      v_by_worker := a.seeker_id = p_blocker;
      if a.status = 'accepted' then
        update public.applications set status = (case when v_by_worker then 'withdrawn' else 'job_cancelled' end)::application_status, accepted_period = null, decided_at = v_now where id = a.id;   -- cancel_kind stays null: no event
        update public.jobs set confirmed_count = confirmed_count - 1 where id = j.id; v_freed := true;
      elsif a.status = 'backup' then
        update public.applications set status = (case when v_by_worker then 'withdrawn' else 'job_cancelled' end)::application_status, decided_at = v_now where id = a.id;
        update public.jobs set backup_filled = backup_filled - 1 where id = j.id;
      else
        update public.applications set status = (case when v_by_worker then 'withdrawn' else 'rejected' end)::application_status,
               decision_reason = case when v_by_worker then decision_reason else 'job_closed' end, decided_at = case when v_by_worker then decided_at else v_now end where id = a.id;
      end if;
      v_n := v_n + 1;
      v_keys := v_keys || ('jc:' || a.id) || ('wd:' || a.id);
      if v_by_worker then
        if a.status = 'accepted' then
          perform app_private.enqueue_notification(j.employer_id, 'application_withdrawn', jsonb_build_object('job_id', j.id, 'application_id', a.id), 'wd:' || a.id);
        end if;
      else   -- the ordinary words of an employer cancel, no tier, no money
        perform app_private.enqueue_notification(a.seeker_id, 'job_cancelled', jsonb_build_object('job_id', j.id, 'tier', 0, 'compensation_inr', 0, 'under_review', false), 'jc:' || a.id);
      end if;
    end loop;
    if v_freed then
      v_promoted := app_private.promote_next_backup(j.id);
      update public.jobs set status = 'open', filled_at = null where id = j.id and status = 'filled' and confirmed_count < needed_count;
    end if;
  end loop;
  -- alerts last (job and application locks are taken first, in one order): unread ones that name the other person's jobs or applications, except the notices written just now
  delete from public.notifications n where n.read_at is null and coalesce(n.dedupe_key, '') <> all (v_keys) and (
    (n.user_id in (p_blocker, p_blocked) and n.payload ->> 'job_id' in (select x.id::text from public.jobs x where x.employer_id = (case when n.user_id = p_blocker then p_blocked else p_blocker end)))
    or (n.user_id in (p_blocker, p_blocked) and n.payload ->> 'application_id' in (select ap.id::text from public.applications ap join public.jobs x on x.id = ap.job_id
          where (ap.seeker_id = p_blocker and x.employer_id = p_blocked) or (ap.seeker_id = p_blocked and x.employer_id = p_blocker))));
  return v_n;
end $$;
revoke execute on function app_private.cancel_pair_applications(uuid, uuid) from public, anon, authenticated;

create function public.block_user(p_user_id uuid) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_n int; v_ins int; v_max int := coalesce((app_private.cfg('safety') -> 'block' ->> 'max_blocks')::int, 200);
begin
  perform app_private.assert_onboarded(v_uid);
  if p_user_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  perform app_private.rate_limit(v_uid, 'block', coalesce((app_private.cfg('limits') ->> 'block_per_day')::int, 50), interval '1 day');
  if p_user_id = v_uid or exists (select 1 from app_private.admin_roles r where r.user_id = p_user_id and r.revoked_at is null)
     or not (exists (select 1 from public.blocks where blocker_id = v_uid and blocked_id = p_user_id)
             or exists (select 1 from public.applications a join public.jobs j on j.id = a.job_id where (a.seeker_id = v_uid and j.employer_id = p_user_id) or (j.employer_id = v_uid and a.seeker_id = p_user_id))) then
    raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if (select count(*) from public.blocks where blocker_id = v_uid) >= v_max and not exists (select 1 from public.blocks where blocker_id = v_uid and blocked_id = p_user_id) then
    raise exception 'BLOCK_LIMIT' using errcode = 'PT422'; end if;
  insert into public.blocks(blocker_id, blocked_id) values (v_uid, p_user_id) on conflict do nothing;
  get diagnostics v_ins = row_count;
  if v_ins = 0 then return jsonb_build_object('ok', true, 'changed', false, 'cancelled', 0); end if;
  v_n := app_private.cancel_pair_applications(v_uid, p_user_id);
  return jsonb_build_object('ok', true, 'changed', true, 'cancelled', v_n);
end $$;

create function public.unblock_user(p_user_id uuid) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); n int;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_user_id is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  delete from public.blocks where blocker_id = v_uid and blocked_id = p_user_id;
  get diagnostics n = row_count;
  return jsonb_build_object('ok', true, 'changed', n > 0);
end $$;

create function public.list_blocks() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_items jsonb;
begin
  perform app_private.assert_onboarded(v_uid);
  select coalesce(jsonb_agg(jsonb_build_object('user_id', x.blocked_id, 'role', case when x.label is not null then 'employer' else 'worker' end,
                                              'name', coalesce(x.label, app_private.applicant_display_name(x.dn), 'Former user'), 'blocked_at', x.created_at) order by x.created_at desc, x.blocked_id), '[]') into v_items
    from (select b.blocked_id, b.created_at, (select ep.display_label from public.employer_profiles ep where ep.user_id = b.blocked_id) label,
                 (select p.display_name from public.profiles p where p.id = b.blocked_id) dn
            from public.blocks b where b.blocker_id = v_uid order by b.created_at desc, b.blocked_id limit 200) x;
  return jsonb_build_object('ok', true, 'items', v_items);
end $$;

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values ('block_user', 'written', 'S7', true), ('unblock_user', 'written', 'S7', true), ('list_blocks', 'written', 'S7', true)
  on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
