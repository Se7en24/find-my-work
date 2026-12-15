-- =====================================================================
-- FMW | Slice 5b-1 | part 2: device tokens, the in-app Alerts centre, the rescue list, and the single notification writer.
-- Contract (see docs/SLICE0_LOG.md, "Slice 5b-1"):
--   register_device(p_token, p_platform, p_app_version, p_show_details)   PT422 INVALID_TOKEN | INVALID_PLATFORM | INVALID_VERSION, PT429 RATE_LIMITED
--   unregister_device(p_token)                                           deletes only the caller's own row
--   list_notifications(p_limit, p_before, p_before_id, p_unread_only, p_space)   PT422 INVALID_LIMIT | INVALID_CURSOR | INVALID_SPACE
--   unread_count()                                                       {total, seeker, employer}
--   mark_notifications_read(p_ids, p_up_to, p_space)                     PT422 INVALID_PAYLOAD | INVALID_SPACE
--   delete_notifications(p_ids)                                          PT422 INVALID_PAYLOAD
--   rescue_jobs(p_limit)                                                 {day, items[]}
-- Token strings are never returned and never put in an error message or hint.
-- =====================================================================

-- ---------- storage ----------
alter table app_private.device_tokens add column show_details boolean not null default true;      -- "Show job details in alerts" (D31 #6), per phone
alter table public.notifications add column space text check (space in ('seeker', 'employer'));   -- which space the row belongs to; no client grant (the grant is a column list)
create index notifications_unread_ix on public.notifications (user_id) where read_at is null;

-- ---------- which space a notification belongs to (decided once, at write time) ----------
create function app_private.notification_space(p_user uuid, p_type notification_type, p_payload jsonb) returns text
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_emp uuid; v_sp text;
begin
  if p_type::text = any (array['employer_approved','employer_refused','employer_call_missed','hiring_paused','hiring_resumed','application_received','application_withdrawn',
                               'worker_unconfirmed','mark_attendance_reminder','job_auto_completed','job_held','job_removed','job_published','compensation_reminder']) then return 'employer'; end if;
  if p_type::text = any (array['application_accepted','application_rejected','application_backup','backup_promoted','backup_released','confirm_attendance','worker_unaccepted',
                               'job_cancelled','job_reminder','same_day_rescue','paid_prompt','paid_reminder','compensation_owed','compensation_paid_prompt','saved_search_match',
                               'applications_paused']) then return 'seeker'; end if;
  -- shared types: decided by who the user is on the job or the money record
  if p_payload ? 'job_id' and p_payload ->> 'job_id' ~ '^[0-9a-f-]{36}$' then
    select employer_id into v_emp from public.jobs where id = (p_payload ->> 'job_id')::uuid;
    if found then return case when v_emp = p_user then 'employer' else 'seeker' end; end if;
  end if;
  if p_payload ? 'record_id' and p_payload ->> 'record_id' ~ '^[0-9a-f-]{36}$' then
    select case when worker_id = p_user then 'seeker' else 'employer' end into v_sp from public.compensation_records where id = (p_payload ->> 'record_id')::uuid;
    if found then return v_sp; end if;
  end if;
  if p_payload ? 'application_id' and p_payload ->> 'application_id' ~ '^[0-9a-f-]{36}$' then
    select case when j.employer_id = p_user then 'employer' else 'seeker' end into v_sp
      from public.applications a join public.jobs j on j.id = a.job_id where a.id = (p_payload ->> 'application_id')::uuid;
    if found then return v_sp; end if;
  end if;
  return 'seeker';
end $$;
revoke execute on function app_private.notification_space(uuid, notification_type, jsonb) from public, anon, authenticated;

-- ---------- push or row only (D31 #6, #7, UX 4.4) ----------
-- Types with no approved push text, or that are a row on purpose, never reach the dispatcher: the row is written already 'skipped'.
create function app_private.push_wanted(p_type notification_type, p_payload jsonb) returns boolean
language sql immutable set search_path = pg_catalog as $$
  select case
    when p_type::text = any (array['application_received','application_accepted','application_rejected','application_withdrawn','application_backup','backup_promoted',
                                   'confirm_attendance','worker_unconfirmed','worker_unaccepted','job_cancelled','job_reminder','job_held','job_removed','job_published',
                                   'mark_attendance_reminder','job_auto_completed','compensation_paid_prompt','employer_approved','employer_refused','employer_call_missed',
                                   'hiring_paused']) then true
    when p_type = 'compensation_received' then coalesce(p_payload ->> 'auto', 'false') <> 'true'
    when p_type = 'account_notice' then coalesce(p_payload ->> 'event', '') = 'job_approved'
    else false end $$;
revoke execute on function app_private.push_wanted(notification_type, jsonb) from public, anon, authenticated;

-- ---------- the one writer (C9 allow-list kept; adds push-or-row-only, the space, and the applicant collapse of D31 #4) ----------
create function app_private.enqueue_core(p_user uuid, p_type notification_type, p_payload jsonb, p_dedupe text, p_row_only boolean) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare k text; v jsonb; v_id uuid;
begin
  p_payload := coalesce(p_payload, '{}'::jsonb);
  if jsonb_typeof(p_payload) <> 'object' then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  for k, v in select * from jsonb_each(p_payload) loop
    if k <> all (array['job_id','application_id','record_id','n','count','day','tier','auto','event','has_backup','until',
                       'kind','replaced_by_application_id','compensation_inr','under_review','reason']) then
      raise exception 'NOTIFICATION_KEY_NOT_ALLOWED' using errcode = 'PT422', hint = k; end if;
    if jsonb_typeof(v) in ('object','array') or (jsonb_typeof(v) = 'string' and char_length(v #>> '{}') > 64) then
      raise exception 'NOTIFICATION_VALUE_NOT_ALLOWED' using errcode = 'PT422', hint = k; end if;
  end loop;
  -- First applicant pushes at once; more within 30 minutes update the same row (count n, unread again, no second push).
  if p_type = 'application_received' and p_payload ? 'job_id' and not exists (select 1 from public.notifications where user_id = p_user and dedupe_key = p_dedupe) then
    perform pg_advisory_xact_lock(hashtextextended('recv:' || p_user || ':' || (p_payload ->> 'job_id'), 0));
    update public.notifications set payload = jsonb_set(payload, '{n}', to_jsonb(coalesce((payload ->> 'n')::int, 1) + 1)), created_at = now(), read_at = null
     where id = (select id from public.notifications where user_id = p_user and type = 'application_received' and payload ->> 'job_id' = p_payload ->> 'job_id'
                    and created_at > now() - interval '30 minutes' order by created_at desc, id desc limit 1)
    returning id into v_id;
    if found then return; end if;
  end if;
  insert into public.notifications(user_id, type, payload, dedupe_key, space, push)
  values (p_user, p_type, p_payload, p_dedupe, app_private.notification_space(p_user, p_type, p_payload),
          (case when p_row_only or not app_private.push_wanted(p_type, p_payload) then 'skipped' else 'pending' end)::push_state)
  on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing;
end $$;
revoke execute on function app_private.enqueue_core(uuid, notification_type, jsonb, text, boolean) from public, anon, authenticated;

create or replace function app_private.enqueue_notification(p_user uuid, p_type notification_type, p_payload jsonb, p_dedupe text default null) returns void
language sql security definer set search_path = public, pg_temp as $$ select app_private.enqueue_core(p_user, p_type, p_payload, p_dedupe, false) $$;
-- A row the person sees in Alerts and that never produces a push (for example "no jobs are open today").
create function app_private.enqueue_note_only(p_user uuid, p_type notification_type, p_payload jsonb, p_dedupe text default null) returns void
language sql security definer set search_path = public, pg_temp as $$ select app_private.enqueue_core(p_user, p_type, p_payload, p_dedupe, true) $$;
revoke execute on function app_private.enqueue_notification(uuid, notification_type, jsonb, text), app_private.enqueue_note_only(uuid, notification_type, jsonb, text) from public, anon, authenticated;

-- ---------- devices ----------
create function public.register_device(p_token text, p_platform text, p_app_version text default null, p_show_details boolean default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_show boolean;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_token is null or char_length(p_token) not between 8 and 4096 or p_token !~ '^[A-Za-z0-9_:.=\-]+$' then raise exception 'INVALID_TOKEN' using errcode = 'PT422'; end if;
  if p_platform is null or p_platform not in ('android', 'ios') then raise exception 'INVALID_PLATFORM' using errcode = 'PT422'; end if;
  if p_app_version is not null and p_app_version !~ '^[0-9A-Za-z.+\-]{1,32}$' then raise exception 'INVALID_VERSION' using errcode = 'PT422'; end if;
  perform app_private.rate_limit(v_uid, 'register_device', 30, interval '1 day');
  -- One token has one owner: a second user on the same phone takes it over, and the first user stops receiving at once. The new owner starts from their own switch (default on).
  insert into app_private.device_tokens(token, user_id, platform, app_version, last_seen_at, show_details)
  values (p_token, v_uid, p_platform, p_app_version, now(), coalesce(p_show_details, true))
  on conflict (token) do update set user_id = excluded.user_id, platform = excluded.platform, app_version = excluded.app_version, last_seen_at = now(),
         show_details = case when device_tokens.user_id = excluded.user_id then coalesce(p_show_details, device_tokens.show_details) else excluded.show_details end
  returning show_details into v_show;
  delete from app_private.device_tokens where user_id = v_uid and token in
    (select token from app_private.device_tokens where user_id = v_uid order by last_seen_at desc, token offset 5);          -- at most 5 phones per person
  return jsonb_build_object('ok', true, 'show_details', v_show);
end $$;

create function public.unregister_device(p_token text) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); n int;
begin
  perform app_private.assert_active(v_uid);
  if p_token is null or char_length(p_token) > 4096 then raise exception 'INVALID_TOKEN' using errcode = 'PT422'; end if;
  delete from app_private.device_tokens where token = p_token and user_id = v_uid;        -- a stale session cannot remove the new owner's token
  get diagnostics n = row_count;
  return jsonb_build_object('ok', true, 'removed', n > 0);
end $$;

-- ---------- the Alerts centre ----------
create function public.list_notifications(p_limit integer default 30, p_before timestamptz default null, p_before_id uuid default null,
                                          p_unread_only boolean default false, p_space text default null) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_items jsonb; v_more boolean; v_lc timestamptz; v_lid uuid;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_limit is null or p_limit not between 1 and 50 then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  if (p_before is null) <> (p_before_id is null) then raise exception 'INVALID_CURSOR' using errcode = 'PT422', hint = 'cursor'; end if;
  if p_space is not null and p_space not in ('seeker', 'employer') then raise exception 'INVALID_SPACE' using errcode = 'PT422', hint = 'space'; end if;
  with q as (
    select n.id, n.type, n.space, n.payload, n.created_at, n.read_at from public.notifications n
     where n.user_id = v_uid and (p_before is null or (n.created_at, n.id) < (p_before, p_before_id))
       and (not coalesce(p_unread_only, false) or n.read_at is null) and (p_space is null or n.space = p_space)
     order by n.created_at desc, n.id desc limit p_limit + 1),
  r as (select q.*, row_number() over (order by q.created_at desc, q.id desc) rn from q)
  select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'type', r.type, 'space', r.space, 'payload', r.payload, 'created_at', r.created_at, 'read_at', r.read_at)
                            order by r.rn) filter (where r.rn <= p_limit), '[]'),
         count(*) > p_limit,
         (array_agg(r.created_at order by r.rn) filter (where r.rn = p_limit))[1], (array_agg(r.id order by r.rn) filter (where r.rn = p_limit))[1]
    into v_items, v_more, v_lc, v_lid from r;
  return jsonb_build_object('items', v_items, 'has_more', v_more, 'next_before', case when v_more then v_lc end, 'next_before_id', case when v_more then v_lid end);
end $$;

create function public.unread_count() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_s int; v_e int;
begin
  perform app_private.assert_onboarded(v_uid);
  select count(*) filter (where space = 'seeker'), count(*) filter (where space = 'employer') into v_s, v_e from public.notifications where user_id = v_uid and read_at is null;
  return jsonb_build_object('total', v_s + v_e, 'seeker', v_s, 'employer', v_e);
end $$;

create function public.mark_notifications_read(p_ids uuid[] default null, p_up_to timestamptz default null, p_space text default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); n int;
begin
  perform app_private.assert_onboarded(v_uid);
  if (p_ids is null) = (p_up_to is null) then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422', hint = 'ids_or_up_to'; end if;
  if p_space is not null and p_space not in ('seeker', 'employer') then raise exception 'INVALID_SPACE' using errcode = 'PT422', hint = 'space'; end if;
  if p_ids is not null and (cardinality(p_ids) > 100 or exists (select 1 from unnest(p_ids) i where i is null)) then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422', hint = 'ids'; end if;
  update public.notifications set read_at = now()
   where user_id = v_uid and read_at is null and (p_ids is null or id = any (p_ids)) and (p_up_to is null or created_at <= p_up_to) and (p_space is null or space = p_space);
  get diagnostics n = row_count;
  return jsonb_build_object('ok', true, 'changed', n);
end $$;

create function public.delete_notifications(p_ids uuid[]) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := app_private.uid(); n int;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_ids is null or cardinality(p_ids) not between 1 and 100 or exists (select 1 from unnest(p_ids) i where i is null) then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422', hint = 'ids'; end if;
  delete from public.notifications where user_id = v_uid and id = any (p_ids);
  get diagnostics n = row_count;
  return jsonb_build_object('ok', true, 'deleted', n);
end $$;

-- ---------- same-day work (the tap target of the rescue message; the feed already ranks the same jobs first) ----------
-- Safe card fields only: no coordinates, no address, no phone. Empty when the caller has no open rescue window.
create function public.rescue_jobs(p_limit integer default 20) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := app_private.uid(); v_day date; v_items jsonb;
begin
  perform app_private.assert_onboarded(v_uid);
  if p_limit is null or p_limit not between 1 and 50 then raise exception 'INVALID_LIMIT' using errcode = 'PT422', hint = 'limit'; end if;
  select ist_day into v_day from app_private.rescue_windows where user_id = v_uid and expires_at > app_private.clock() order by ist_day limit 1;
  if v_day is null then return jsonb_build_object('day', null, 'items', '[]'::jsonb); end if;
  select coalesce(jsonb_agg(x.o order by x.start_at, x.id), '[]') into v_items from (
    select j.id, j.start_at, jsonb_build_object('job_id', j.id, 'title', j.title, 'category_slug', j.category_slug, 'pay_type', j.pay_type, 'pay_min_inr', j.pay_min_inr,
             'pay_max_inr', j.pay_max_inr, 'start_at', j.start_at, 'end_at', j.end_at, 'spots_left', (j.needed_count - j.confirmed_count),
             'area_name', ar.name, 'employer_name', ep.display_label) as o
      from app_private.find_rescue_jobs(v_uid, v_day, null) f join public.jobs j on j.id = f.job_id join public.employer_profiles ep on ep.user_id = j.employer_id
           left join public.areas ar on ar.id = j.area_id
     where not app_private.hiring_paused(j.employer_id) order by j.start_at, j.id limit p_limit) x;
  return jsonb_build_object('day', v_day, 'items', v_items);
end $$;

update app_private.rpc_catalogue set status = 'written' where name in ('register_device','unregister_device','rescue_jobs','list_notifications','mark_notifications_read','delete_notifications','unread_count');
select app_private.grant_rpc_catalogue();
