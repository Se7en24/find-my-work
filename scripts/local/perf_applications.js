'use strict';
// LOCAL ONLY. Times the two slice 4 list calls over real HTTP with 1,000 PERF jobs in the database (run seed_perf_jobs.js first; it is not cleaned here):
//   list_applicants  for one employer job with 300 applicants (200 pending, 70 rejected, 20 backups, 10 more rejected)
//   my_applications  for one worker with 300 applications spread over the PERF jobs (150 pending, 120 rejected, 30 standby)
// Everything this script creates is removed again at the end. node scripts/local/perf_applications.js [--calls 100]
const { psql, rpc, newUser, onboard, removeUsers, assertLocal } = require('./lib/local_tools.js');

const stats = (ms) => { ms.sort((x, y) => x - y); const p = (q) => ms[Math.min(ms.length - 1, Math.ceil(q * ms.length) - 1)].toFixed(1); return `p50 ${p(0.5)} ms   p95 ${p(0.95)} ms   max ${ms[ms.length - 1].toFixed(1)} ms`; };
(async () => {
  assertLocal();
  const a = process.argv.slice(2); const calls = a.includes('--calls') ? Number(a[a.indexOf('--calls') + 1]) : 100;
  const perf = Number(psql("select count(*) from public.jobs where title like 'PERF-%'").trim());
  if (perf < 500) throw new Error('run scripts/local/seed_perf_jobs.js first (found ' + perf + ' PERF jobs)');
  const applicantIds = Array.from({ length: 300 }, (_, i) => '00000000-0000-4000-8000-0000009' + String(50001 + i).padStart(5, '0'));
  const stale = psql("select id from auth.users where phone in ('919999909980', '919999909981')").trim().split(/\s+/).filter(Boolean);
  await removeUsers([...applicantIds, ...stale]);                                           // leftovers of an interrupted run
  const E = await newUser('919999909980'), W = await newUser('919999909981'); const made = [E.id, W.id];
  try {
    await onboard(E, 'PerfE', { type: 'shop', name: 'Perf Employer', address: 'Market Road', lat: 9.595, lng: 76.53, areaId: 1 });
    await onboard(W, 'PerfW', { areaId: 1, radiusKm: 10 });
    psql(`select app_private.set_employer_verified('${E.id}')`);
    const post = await rpc('post_job', E.token, { p_job: { title: 'PERF list job', description: 'd', category_slug: 'catering_waiter', pay_type: 'per_day', pay_min_inr: 800, start_at: new Date(Date.now() + 5 * 864e5).toISOString(),
      end_at: new Date(Date.now() + 5 * 864e5 + 8 * 36e5).toISOString(), site_kind: 'business_premises', needed_count: 80, backup_count: 20, use_profile_place: true }, p_client_request_id: crypto.randomUUID() });
    if (post.status !== 200) throw new Error('post ' + post.text);
    const job = post.body.job_id;
    psql(`
set session_replication_role = replica;
do $$
declare i int; v uuid; j uuid := '${job}';
begin
  for i in 1..300 loop
    v := ('00000000-0000-4000-8000-0000009' || lpad((50000 + i)::text, 5, '0'))::uuid;
    insert into auth.users(id, instance_id, aud, role, phone, phone_confirmed_at, created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change, phone_change, phone_change_token, email_change_token_current, reauthentication_token)
    values (v, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', '919999908' || lpad(i::text, 3, '0') || '9', now(), now(), now(), '{}', '{}', '', '', '', '', '', '', '', '');
    insert into public.profiles(id, display_name, onboarded_at, active_mode, account_status) values (v, 'Applicant' || i || ' Name' || i, now(), 'seeker', 'active') on conflict (id) do nothing;
    insert into public.applications(job_id, seeker_id, status, applied_at, decided_at, decision_reason, backup_at)
    values (j, v, (case when i <= 200 then 'pending' when i <= 270 then 'rejected' when i <= 290 then 'backup' else 'rejected' end)::application_status, now() - make_interval(mins => i), case when i > 200 then now() end, case when i > 200 then 'employer' end, case when i between 271 and 290 then now() + make_interval(secs => i) end);
  end loop;
  insert into public.applications(job_id, seeker_id, status, applied_at, decided_at, decision_reason, backup_at)
  select p.id, '${W.id}'::uuid, (case when n <= 150 then 'pending' when n <= 270 then 'rejected' else 'backup' end)::application_status, now() - make_interval(mins => n::int), case when n > 150 then now() end, case when n > 150 then 'employer' end,
         case when n > 270 then now() + make_interval(secs => n::int) end
    from (select id, row_number() over (order by id) n from public.jobs where title like 'PERF-%' limit 300) p;
  update public.jobs set backup_filled = 20 where id = j;
end $$;`, 'supabase_admin');
    made.push(...applicantIds);
    const t1 = [], t2 = []; let b1 = 0, b2 = 0;
    await rpc('list_applicants', E.token, { p_job_id: job, p_limit: 30 }); await rpc('my_applications', W.token, { p_limit: 30 });
    for (let i = 0; i < calls; i++) {
      let t = process.hrtime.bigint(); let r = await rpc('list_applicants', E.token, { p_job_id: job, p_limit: 30 }); t1.push(Number(process.hrtime.bigint() - t) / 1e6); if (r.status !== 200) throw new Error('list_applicants ' + r.text); b1 = Buffer.byteLength(r.text);
      t = process.hrtime.bigint(); r = await rpc('my_applications', W.token, { p_limit: 30 }); t2.push(Number(process.hrtime.bigint() - t) / 1e6); if (r.status !== 200) throw new Error('my_applications ' + r.text); b2 = Buffer.byteLength(r.text);
    }
    console.log(`with ${perf} PERF jobs in the database, ${calls} sequential HTTP calls each (first page of 30):`);
    console.log(`  list_applicants (300 applicants): ${stats(t1)}   payload ${b1} bytes`);
    console.log(`  my_applications (300 applications): ${stats(t2)}   payload ${b2} bytes`);
    const exp = psql(`set session_replication_role = replica; explain (analyze, buffers) select count(*) from public.applications where job_id = '${job}'`, 'supabase_admin'); void exp;
  } finally { await removeUsers([...new Set(made)]); }
})().catch((e) => { console.error('FAILED: ' + e.message); process.exit(1); });
