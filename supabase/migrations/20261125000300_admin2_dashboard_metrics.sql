-- =====================================================================
-- FMW | Admin backend 2 | part 3: admin_dashboard_counts() and admin_metrics(p_period) (SA-50, SA-95, PRODUCT_SPEC section 10).
-- Both are aggregates only: no ids, no phones, no free text. admin_dashboard_counts: any allow-listed admin or moderator at aal2. admin_metrics: admin role only.
-- Reads: no fresh second factor needed. Errors: 403 FORBIDDEN, 422 INVALID_PERIOD.
-- "Today" is the Asia/Kolkata day. A metric value is returned only when its sample reaches the PRODUCT_SPEC minimum (M10 is a plain count); the raw counts are always there.
-- =====================================================================
create index audit_log_target_ix on app_private.audit_log (target_type, target_id, action);
create index audit_log_action_ix on app_private.audit_log (action, created_at desc);

-- the employers waiting for verification (shared by the dashboard count and the queue): not verified, active, last decision not 'rejected'
create function app_private.waiting_employers() returns table (employer_id uuid, signed_up_at timestamptz)
language sql stable security definer set search_path = public, extensions, pg_temp as $$
  select e.user_id, p.created_at from public.employer_profiles e join public.profiles p on p.id = e.user_id
   where e.verification_level <> 'verified' and app_private.is_active_user(e.user_id)
     and coalesce((select r.decision from app_private.employer_verification_records r where r.employer_id = e.user_id order by r.id desc limit 1), '') <> 'rejected' $$;

-- the held queue (open, held, start not passed)
create function app_private.waiting_held_jobs() returns table (job_id uuid, start_at timestamptz, pay_flag text)
language sql stable security definer set search_path = public, extensions, pg_temp as $$
  select j.id, j.start_at, s.pay_flag from public.jobs j left join app_private.job_screening s on s.job_id = j.id
   where j.moderation_status = 'held' and j.status = 'open' and j.start_at > app_private.clock() $$;

create function public.admin_dashboard_counts() returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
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
    'oldest_employer_wait_at', w.oldest, 'soonest_held_start', h.first_start, 'today', t);
end $$;

-- ---------- metrics ----------
-- jobs that count for metrics: clear (not held, not removed), published, not cancelled by the employer 24 h or more before the start. live_at = the moment workers could first see it
-- (the founder's approval for a job that was held, otherwise its publish time).
create function app_private.metric_jobs() returns table (id uuid, employer_id uuid, status text, start_at timestamptz, end_at timestamptz, live_at timestamptz,
                                                         filled_at timestamptz, auto_closed boolean, backup_count smallint)
language sql stable security definer set search_path = public, extensions, pg_temp as $$
  select j.id, j.employer_id, j.status::text, j.start_at, j.end_at,
         coalesce((select min(a.created_at) from app_private.audit_log a where a.target_type = 'job' and a.target_id = j.id::text and a.action = 'approve_job'), j.published_at),
         j.filled_at, j.auto_closed, j.backup_count
    from public.jobs j
   where j.moderation_status = 'clear' and j.published_at is not null
     and not (j.status = 'cancelled' and j.cancelled_at <= j.start_at - interval '24 hours') $$;

-- one metric row. The value is withheld (null) below the minimum sample or when the data does not exist yet; raw counts stay.
create function app_private.metric_row(p_id text, p_name text, p_unit text, p_num numeric, p_den numeric, p_sample integer, p_min integer, p_value numeric,
                                       p_available boolean default true, p_attendance boolean default false, p_info boolean default false, p_gate_ok boolean default true,
                                       p_always_value boolean default false, p_detail jsonb default '{}') returns jsonb
language sql immutable set search_path = pg_temp as $$
  select jsonb_build_object('id', p_id, 'name', p_name, 'unit', p_unit,
    'value', case when p_available and (p_sample >= p_min or p_always_value) then p_value end,
    'numerator', case when p_available then p_num end, 'denominator', case when p_available then p_den end,
    'sample_size', case when p_available then p_sample else 0 end, 'min_sample', p_min,
    'decision_grade', p_available and p_sample >= p_min and p_gate_ok,
    'available', p_available, 'attendance_dependent', p_attendance, 'informational', p_info,
    'gated_by', case when p_attendance and p_id <> 'M5' then 'M5' end, 'detail', p_detail) $$;

create function public.admin_metrics(p_period text default 'all') returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare
  v_admin uuid := app_private.assert_admin('admin'); v_now timestamptz := app_private.clock();
  v_since timestamptz; v_today date := (v_now at time zone 'Asia/Kolkata')::date;
  n1 int; d1 int; med numeric; n2 int; d2 int; n3 int; d3 int; h3 int; hn3 int; s3 int; sn3 int;
  n4 int; d4 int; n5 int; d5 int; n6 int; d6 int; n7 int; d7 int; n8 int; d8 int; n11 int; d11 int; n12 int; d12 int;
  w0 int; wks jsonb; consec int := 0; m5ok boolean; r jsonb[] := '{}';
begin
  v_since := case p_period when 'all' then null when '7d' then v_now - interval '7 days' when '28d' then v_now - interval '28 days'
                  else null end;
  if p_period is null or p_period not in ('all', '7d', '28d') then raise exception 'INVALID_PERIOD' using errcode = 'PT422'; end if;

  -- M1 fill rate: jobs whose start has passed; filled at the start time
  select count(*), count(*) filter (where filled_at is not null and filled_at <= start_at) into d1, n1
    from app_private.metric_jobs() j where j.start_at <= v_now and (v_since is null or j.start_at >= v_since);
  r := r || app_private.metric_row('M1', 'Fill rate', 'ratio', n1, d1, d1, 30, case when d1 > 0 then round(n1::numeric / d1, 4) end);

  -- M2 time to first applicant (median hours) and the share of jobs with no applicant
  with p as (select j.id, j.live_at, (select min(a.applied_at) from public.applications a where a.job_id = j.id) first_app
               from app_private.metric_jobs() j where (v_since is null or j.live_at >= v_since))
  select count(*) filter (where first_app is not null),
         count(*) filter (where first_app is not null or exists (select 1 from app_private.metric_jobs() j2 where j2.id = p.id and j2.start_at <= v_now)),
         percentile_cont(0.5) within group (order by greatest(0, extract(epoch from first_app - live_at) / 3600.0))
    into n2, d2, med from p;
  r := r || app_private.metric_row('M2', 'Time to first applicant', 'hours', n2, d2, n2, 30, round(med, 2),
         p_detail => jsonb_build_object('zero_application_share', case when d2 > 0 then round((d2 - n2)::numeric / d2, 4) end, 'jobs_without_applicant', d2 - n2));

  -- M3 second-post rate (first job started 14 or more days ago; a second job published no later than 14 days after the first job's start); split by hand-onboarded
  with ranked as (select j.employer_id, j.start_at, j.live_at, row_number() over (partition by j.employer_id order by j.live_at, j.id) rn from app_private.metric_jobs() j),
       f as (select r1.employer_id, r1.start_at,
                    exists (select 1 from ranked r2 where r2.employer_id = r1.employer_id and r2.rn = 2 and r2.live_at <= r1.start_at + interval '14 days') second_post,
                    coalesce(t.assisted_onboarding, false) hand
               from ranked r1 left join app_private.employer_trust t on t.user_id = r1.employer_id
              where r1.rn = 1 and r1.start_at <= v_now - interval '14 days' and (v_since is null or r1.start_at >= v_since))
  select count(*), count(*) filter (where second_post), count(*) filter (where hand), count(*) filter (where hand and second_post),
         count(*) filter (where not hand), count(*) filter (where not hand and second_post)
    into d3, n3, h3, hn3, s3, sn3 from f;
  r := r || app_private.metric_row('M3', 'Second-post rate', 'ratio', n3, d3, d3, 20, case when d3 > 0 then round(n3::numeric / d3, 4) end,
         p_detail => jsonb_build_object('hand_onboarded', jsonb_build_object('numerator', hn3, 'denominator', h3), 'self_signup', jsonb_build_object('numerator', sn3, 'denominator', s3)));

  -- M5 attendance-marked rate (defines whether M4, M7, M8 may be decision-grade: 70 % or more over at least 30 completed jobs)
  select count(*), count(*) filter (where not auto_closed) into d5, n5
    from app_private.metric_jobs() j where j.status = 'completed' and (v_since is null or j.start_at >= v_since);
  m5ok := d5 >= 30 and n5::numeric / nullif(d5, 0) >= 0.70;

  -- M4 no-show rate (slots on jobs where the employer marked attendance)
  select count(*), count(*) filter (where a.status = 'no_show') into d4, n4
    from public.applications a join app_private.metric_jobs() j on j.id = a.job_id
   where a.status in ('attended', 'no_show') and a.attendance_marked_at is not null and not j.auto_closed and (v_since is null or j.start_at >= v_since);
  r := r || app_private.metric_row('M4', 'No-show rate', 'ratio', n4, d4, d4, 100, case when d4 > 0 then round(n4::numeric / d4, 4) end, p_attendance => true, p_gate_ok => m5ok);
  r := r || app_private.metric_row('M5', 'Attendance-marked rate', 'ratio', n5, d5, d5, 30, case when d5 > 0 then round(n5::numeric / d5, 4) end, p_attendance => true);

  -- M6 late-cancel rate (worker cancels under 24 h before the start / slots that were confirmed)
  select count(*) filter (where a.status in ('accepted', 'attended', 'no_show') or (a.status = 'withdrawn' and a.cancel_kind is not null)),
         count(*) filter (where a.status = 'withdrawn' and a.cancel_kind = 'late') into d6, n6
    from public.applications a join app_private.metric_jobs() j on j.id = a.job_id where (v_since is null or j.start_at >= v_since);
  r := r || app_private.metric_row('M6', 'Late-cancel rate (worker)', 'ratio', n6, d6, d6, 100, case when d6 > 0 then round(n6::numeric / d6, 4) end);

  -- M7 paid-confirmed rate and M8 rating completion (attended slots)
  select count(*), count(*) filter (where a.paid_confirmed_at is not null),
         count(*) filter (where (select count(*) from public.ratings rt where rt.application_id = a.id and rt.created_at <= j.end_at + interval '7 days') = 2)
    into d7, n7, n8 from public.applications a join app_private.metric_jobs() j on j.id = a.job_id
   where a.status = 'attended' and (v_since is null or j.start_at >= v_since);
  d8 := d7;
  r := r || app_private.metric_row('M7', 'Paid-confirmed rate', 'ratio', n7, d7, d7, 50, case when d7 > 0 then round(n7::numeric / d7, 4) end, p_attendance => true, p_gate_ok => m5ok);
  r := r || app_private.metric_row('M8', 'Rating completion', 'ratio', n8, d8, d8, 50, case when d8 > 0 then round(n8::numeric / d8, 4) end, p_attendance => true, p_gate_ok => m5ok);

  -- M9 backup utility: the database does not record each vacancy as an event, so there is no honest denominator yet
  r := r || app_private.metric_row('M9', 'Backup utility', 'ratio', null, null, 0, 15, null, p_available => false, p_info => true);

  -- M10 weekly actives (distinct users in the 7 IST days ending today, by role) and the last four weeks; sample = consecutive weeks with any activity
  select jsonb_agg(jsonb_build_object('week_start', v_today - 6 - 7 * k, 'seeker', x.s, 'employer', x.e, 'total', x.t) order by k)
    into wks from generate_series(0, 3) k,
      lateral (select count(distinct user_id) filter (where role = 'seeker') s, count(distinct user_id) filter (where role = 'employer') e, count(distinct user_id) t
                 from app_private.activity_days where day between v_today - 6 - 7 * k and v_today - 7 * k) x;
  select (wks -> 0 ->> 'total')::int into w0;
  for i in 0..3 loop exit when (wks -> i ->> 'total')::int = 0; consec := consec + 1; end loop;
  r := r || app_private.metric_row('M10', 'Weekly actives', 'count', w0, null, consec, 4, w0, p_info => true, p_always_value => true, p_detail => jsonb_build_object('weeks', wks));

  -- M11 unaided first post (informational): employers with at least one post, not hand-onboarded / all of them
  with f as (select j.employer_id, min(j.created_at) first_post from public.jobs j where j.status <> 'draft' group by j.employer_id)
  select count(*), count(*) filter (where not coalesce(t.assisted_onboarding, false)) into d11, n11
    from f left join app_private.employer_trust t on t.user_id = f.employer_id where (v_since is null or f.first_post >= v_since);
  r := r || app_private.metric_row('M11', 'Unaided first post', 'ratio', n11, d11, d11, 15, case when d11 > 0 then round(n11::numeric / d11, 4) end, p_info => true);

  -- M12 applications per job in the first 7 days after publish (jobs with a full 7-day window)
  select count(*), coalesce(sum((select count(*) from public.applications a where a.job_id = j.id and a.applied_at <= j.live_at + interval '7 days')), 0) into d12, n12
    from app_private.metric_jobs() j where j.live_at <= v_now - interval '7 days' and (v_since is null or j.live_at >= v_since);
  r := r || app_private.metric_row('M12', 'Applications per job', 'per_job', n12, d12, d12, 30, case when d12 > 0 then round(n12::numeric / d12, 2) end);

  return jsonb_build_object('ok', true, 'period', p_period, 'as_of', v_now, 'items', to_jsonb(r));
end $$;

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values
  ('admin_dashboard_counts','written','SA',true), ('admin_metrics','written','SA',true)
on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
