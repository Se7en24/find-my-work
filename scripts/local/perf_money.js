'use strict';
// LOCAL ONLY. Slice 5a timing over real HTTP with 1,000 PERF jobs in the database (run seed_perf_jobs.js first; it is not cleaned here): my_compensation for an employer with 150 records and for a worker with 120,
// list_applicants (300 applicants, the slice 5a fields), my_applications (300 applications, the slice 5a fields) and get_job_cancel_preview. Everything this script creates is removed again at the end.
//   node scripts/local/perf_money.js [--calls 100]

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
  insert into public.compensation_records(job_id, application_id, employer_id, worker_id, tier, amount_inr, status, created_at)
  select a.job_id, a.id, jj.employer_id, a.seeker_id, 2, 200, (case when a.n <= 100 then 'owed' when a.n <= 130 then 'employer_marked_paid' else 'received' end)::comp_status, now() - make_interval(hours => a.n::int)
    from (select x.*, row_number() over (order by x.id) n from public.applications x where x.job_id = j and x.status = 'rejected' limit 150) a join public.jobs jj on jj.id = a.job_id;
  insert into public.compensation_records(job_id, application_id, employer_id, worker_id, tier, amount_inr, status, created_at)
  select a.job_id, a.id, jj.employer_id, a.seeker_id, 2, 200, (case when a.n <= 80 then 'owed' when a.n <= 100 then 'employer_marked_paid' else 'received' end)::comp_status, now() - make_interval(hours => a.n::int)
    from (select x.*, row_number() over (order by x.id) n from public.applications x where x.seeker_id = '${W.id}'::uuid and x.status = 'rejected' limit 120) a join public.jobs jj on jj.id = a.job_id;
  update public.jobs set backup_filled = 20 where id = j;
end $$;`, 'supabase_admin');
    made.push(...applicantIds);
    const t1 = [], t2 = [], t3 = [], t4 = [], t5 = []; let b1 = 0, b2 = 0, b3 = 0, b4 = 0;
    await rpc('list_applicants', E.token, { p_job_id: job, p_limit: 30 }); await rpc('my_applications', W.token, { p_limit: 30 });
    for (let i = 0; i < calls; i++) {
      let t = process.hrtime.bigint(); let r = await rpc('list_applicants', E.token, { p_job_id: job, p_limit: 30 }); t1.push(Number(process.hrtime.bigint() - t) / 1e6); if (r.status !== 200) throw new Error('list_applicants ' + r.text); b1 = Buffer.byteLength(r.text);
      t = process.hrtime.bigint(); r = await rpc('my_applications', W.token, { p_limit: 30 }); t2.push(Number(process.hrtime.bigint() - t) / 1e6); if (r.status !== 200) throw new Error('my_applications ' + r.text); b2 = Buffer.byteLength(r.text);
      t = process.hrtime.bigint(); r = await rpc('my_compensation', E.token, { p_limit: 100 }); t3.push(Number(process.hrtime.bigint() - t) / 1e6); if (r.status !== 200) throw new Error('my_compensation E ' + r.text); b3 = Buffer.byteLength(r.text);
      t = process.hrtime.bigint(); r = await rpc('my_compensation', W.token, { p_limit: 100 }); t4.push(Number(process.hrtime.bigint() - t) / 1e6); if (r.status !== 200) throw new Error('my_compensation W ' + r.text); b4 = Buffer.byteLength(r.text);
      t = process.hrtime.bigint(); r = await rpc('get_job_cancel_preview', E.token, { p_job_id: job }); t5.push(Number(process.hrtime.bigint() - t) / 1e6); if (r.status !== 200) throw new Error('preview ' + r.text);
    }
    console.log(`with ${perf} PERF jobs in the database, ${calls} sequential HTTP calls each (first page of 30):`);
    console.log(`  list_applicants (300 applicants): ${stats(t1)}   payload ${b1} bytes`);
    console.log(`  my_applications (300 applications): ${stats(t2)}   payload ${b2} bytes`);
    console.log('  my_compensation, employer (150 records, limit 100): ' + stats(t3) + '   payload ' + b3 + ' bytes');
    console.log('  my_compensation, worker (120 records): ' + stats(t4) + '   payload ' + b4 + ' bytes');
    console.log('  get_job_cancel_preview: ' + stats(t5));
  } finally { await removeUsers([...new Set(made)]); }
})().catch((e) => { console.error('FAILED: ' + e.message); process.exit(1); });
