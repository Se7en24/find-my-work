'use strict';
// T1..T6 (+T14 reconciliation after every round). Every round: fresh committed data, real RPCs over real parallel connections, purge afterwards (run.js).
const L = require('./lib');

const SEEKERS = 64, EMPLOYERS = 3;
const sk = (n) => L.skrId(n);

// Round helpers --------------------------------------------------------------------------------------------------------------------
const rawOf = (results) => results.filter((r) => !r.ok && r.kind !== 'APP');
function noRaw(v, results, label) {
  for (const r of rawOf(results)) v.push(`${label}: raw/non-app error reached the client: [${r.sqlstate}] ${r.msg}`);
}
function pickSeekers(rnd, n) { return L.shuffle(rnd, Array.from({ length: SEEKERS }, (_, i) => sk(i + 1))).slice(0, n); }
async function acceptSerial(ctx, employer, appIds) {
  const out = [];
  for (let i = 0; i < appIds.length; i++) out.push(await L.call(ctx.pool.at(i), employer, 'decide_application', [appIds[i], 'accept']));
  return out;
}

// T1: N+B+K simultaneous accepts on one job --------------------------------------------------------------------------------------
async function t1(ctx, rnd) {
  const v = [];
  const N = L.ri(rnd, 1, 5), B = L.ri(rnd, 0, 3), K = L.ri(rnd, 1, 8), total = N + B + K, emp = L.empId(1);
  const job = await L.createJob(ctx.adm, { employer: emp, needed: N, backup: B });
  const seekers = pickSeekers(rnd, total);
  const apps = await L.seedPending(ctx.adm, job, seekers);
  const res = await L.fireAll(apps.map((a, i) => ({ client: ctx.pool.at(i), uid: emp, fn: 'decide_application', args: [a, 'accept'] })));
  noRaw(v, res, 'T1');
  const conf = res.filter((r) => r.ok && r.data.outcome === 'confirmed').length, bk = res.filter((r) => r.ok && r.data.outcome === 'backup').length;
  const full = res.filter((r) => !r.ok && r.msg === 'JOB_FULL').length;
  if (conf !== N) v.push(`T1: confirmed ${conf} != N ${N}`);
  if (bk !== B) v.push(`T1: backup ${bk} != B ${B}`);
  if (full !== K) v.push(`T1: JOB_FULL ${full} != K ${K} (other: ${JSON.stringify(L.tally(res.filter((r) => !r.ok && r.msg !== 'JOB_FULL')))})`);
  const js = await L.jobState(ctx.adm, job);
  if (js.cc !== N || js.bf !== B || js.status !== 'filled') v.push(`T1: job state ${JSON.stringify(js)} expected cc=${N} bf=${B} filled`);
  const p = (await ctx.adm.query("select count(*) filter (where status = 'pending') p, count(distinct backup_at) filter (where status = 'backup') d from public.applications where job_id = $1", [job])).rows[0];
  if (+p.p !== K) v.push(`T1: pending left ${p.p} != K ${K}`);
  // DEFECT-A (see README): backup_at is the transaction START time, so concurrent accepts can tie or invert the queue order. --tolerate-backup-at downgrades it to a counter.
  if (+p.d !== B) { if (ctx.tolerateBackupAt) ctx.warnings.backupAtTies = (ctx.warnings.backupAtTies || 0) + 1; else v.push(`T1/DEFECT-A: distinct backup_at ${p.d} != B ${B} (queue order not strict)`); }
  return { v, res, info: `N=${N} B=${B} K=${K}` };
}

// T2: same seeker double apply in parallel ----------------------------------------------------------------------------------------
async function t2(ctx, rnd, i) {
  const v = [], mode = i % 3, P = L.ri(rnd, 4, 10), emp = L.empId(2), seeker = sk(L.ri(rnd, 1, SEEKERS));
  let res;
  if (mode === 0 || mode === 1) {
    const job = await L.createJob(ctx.adm, { employer: emp, needed: 2, backup: 1 });
    if (mode === 1) await ctx.adm.query("insert into public.applications(job_id, seeker_id, status) values ($1, $2, 'withdrawn')", [job, seeker]);   // re-apply race
    res = await L.fireAll(Array.from({ length: P }, (_, k) => ({ client: ctx.pool.at(k), uid: seeker, fn: 'apply_to_job', args: [job, null] })));
    const okN = res.filter((r) => r.ok).length, dup = res.filter((r) => !r.ok && r.msg === 'ALREADY_APPLIED').length;
    if (okN !== 1) v.push(`T2: ${okN} successful applies, expected exactly 1`);
    if (dup !== P - 1) v.push(`T2: ALREADY_APPLIED ${dup} != ${P - 1} (${JSON.stringify(L.tally(res))})`);
    const row = (await ctx.adm.query('select count(*) n, max(apply_count) ac from public.applications where job_id = $1 and seeker_id = $2', [job, seeker])).rows[0];
    if (+row.n !== 1) v.push(`T2: ${row.n} application rows for one seeker/job`);
    if (mode === 1 && +row.ac !== 2) v.push(`T2: re-apply apply_count ${row.ac} != 2`);
  } else {
    // same seeker, two different jobs, parallel: both must succeed (no false conflicts), no deadlock between the per-user rate-limit locks
    const j1 = await L.createJob(ctx.adm, { employer: emp, needed: 1 }), j2 = await L.createJob(ctx.adm, { employer: L.empId(3), needed: 1 });
    res = await L.fireAll(Array.from({ length: P }, (_, k) => ({ client: ctx.pool.at(k), uid: seeker, fn: 'apply_to_job', args: [k % 2 ? j1 : j2, null] })));
    const okN = res.filter((r) => r.ok).length;
    if (okN !== 2) v.push(`T2c: ${okN} successful applies across two jobs, expected 2 (${JSON.stringify(L.tally(res))})`);
  }
  noRaw(v, res, 'T2');
  return { v, res, info: `mode=${mode} P=${P}` };
}

// T3: backup promotion order under concurrent cancels -------------------------------------------------------------------------------
async function t3(ctx, rnd) {
  const v = [], N = L.ri(rnd, 2, 4), B = L.ri(rnd, 2, 5), M = L.ri(rnd, 1, N), emp = L.empId(1);
  const job = await L.createJob(ctx.adm, { employer: emp, needed: N, backup: B });
  const seekers = pickSeekers(rnd, N + B), apps = await L.seedPending(ctx.adm, job, seekers);
  const seq = await acceptSerial(ctx, emp, apps);                       // serial accepts => confirmed first, backups in acceptance order
  noRaw(v, seq, 'T3 setup');
  if (seq.some((r) => !r.ok)) { v.push(`T3 setup failed: ${JSON.stringify(L.tally(seq))}`); return { v, res: seq, info: '' }; }
  // half of the leavers are outside the 2 h free-withdraw window => real early-cancel reliability events (advisory lock path)
  const leavers = L.shuffle(rnd, apps.slice(0, N)).slice(0, M);
  await ctx.adm.query("update public.applications set decided_at = now() - interval '5 hours' where id = any($1::uuid[]) and random() < 0.5", [leavers]);
  const res = await L.fireAll(leavers.map((a, k) => ({ client: ctx.pool.at(k), uid: seekers[apps.indexOf(a)], fn: 'withdraw_application', args: [a] })));
  noRaw(v, res, 'T3');
  for (const r of res) if (!r.ok) v.push(`T3: withdraw failed [${r.sqlstate}] ${r.msg}`);
  const want = Math.min(M, B), promotedFlags = res.filter((r) => r.ok && r.data.backup_promoted).length;
  if (promotedFlags !== want) v.push(`T3: withdraw results report ${promotedFlags} promotions, expected min(M,B)=${want}`);
  const bks = (await ctx.adm.query(`select id, status, promoted_at, backup_at from public.applications where id = any($1::uuid[]) order by backup_at nulls last, id`, [apps.slice(N)])).rows;
  const byOrder = apps.slice(N).map((id) => bks.find((x) => x.id === id));
  byOrder.forEach((b, idx) => {                                            // acceptance order == original index
    const shouldPromote = idx < want;
    if (shouldPromote && (b.status !== 'accepted' || !b.promoted_at)) v.push(`T3: backup #${idx + 1} (acceptance order) should be promoted, is ${b.status}`);
    if (!shouldPromote && b.status !== 'backup') v.push(`T3: backup #${idx + 1} should still be backup, is ${b.status}`);
  });
  const js = await L.jobState(ctx.adm, job), expCC = N - M + want;
  if (js.cc !== expCC || js.bf !== B - want) v.push(`T3: job counters ${JSON.stringify(js)} expected cc=${expCC} bf=${B - want}`);
  if (js.status !== (expCC >= N ? 'filled' : 'open')) v.push(`T3: job status ${js.status} with cc=${js.cc}/${N}`);
  return { v, res, info: `N=${N} B=${B} M=${M}` };
}

// T4: withdraw vs accept race on the same slot -------------------------------------------------------------------------------------
async function t4(ctx, rnd) {
  const v = [], B = L.ri(rnd, 0, 1), emp = L.empId(2);
  const job = await L.createJob(ctx.adm, { employer: emp, needed: 1, backup: B });
  const [x, y, z, w] = pickSeekers(rnd, 4), apps = await L.seedPending(ctx.adm, job, [x, y, z, w]);
  const s1 = await L.call(ctx.pool.at(0), emp, 'decide_application', [apps[0], 'accept']);                // x confirmed
  if (B === 1) await L.call(ctx.pool.at(1), emp, 'decide_application', [apps[3], 'accept']);              // w backup
  if (!s1.ok) { v.push(`T4 setup: ${s1.msg}`); return { v, res: [s1], info: '' }; }
  const res = await L.fireAll([
    { client: ctx.pool.at(2), uid: x, fn: 'withdraw_application', args: [apps[0]] },
    { client: ctx.pool.at(3), uid: emp, fn: 'decide_application', args: [apps[1], 'accept'] },
    { client: ctx.pool.at(4), uid: emp, fn: 'decide_application', args: [apps[2], 'accept'] },
  ]);
  noRaw(v, res, 'T4');
  if (!res[0].ok) v.push(`T4: withdraw failed ${res[0].msg}`);
  for (const r of res.slice(1)) if (!r.ok && r.msg !== 'JOB_FULL') v.push(`T4: accept failed with ${r.msg}`);
  const js = await L.jobState(ctx.adm, job), rows = (await ctx.adm.query('select seeker_id, status from public.applications where job_id = $1', [job])).rows;
  const accepted = rows.filter((r) => r.status === 'accepted').length;
  if (accepted > 1 || js.cc !== accepted) v.push(`T4: accepted rows ${accepted}, job.cc=${js.cc} (one slot)`);
  if (rows.find((r) => r.seeker_id === x).status !== 'withdrawn') v.push('T4: withdrawing worker is not withdrawn');
  // either the freed slot was taken (accepted==1) or both accepts ran before the withdraw and legitimately hit JOB_FULL (accepted==0 => job reopened)
  if (accepted === 0 && js.status !== 'open') v.push(`T4: no holder but job status ${js.status}`);
  if (accepted === 0 && !(B === 0 ? res.slice(1).every((r) => !r.ok) : res.slice(1).every((r) => !r.ok || r.data.outcome === 'backup'))) v.push('T4: slot lost: nobody holds it although an accept succeeded after the withdraw');
  return { v, res, info: `B=${B} accepted=${accepted}` };
}

// T5: overlapping jobs, one seeker, two employers accept at the same time (exclusion constraint) ------------------------------------------
async function t5(ctx, rnd, i) {
  const v = [], S = L.ri(rnd, 3, 6), e1 = L.empId(1), e2 = L.empId(2), serial = i % 2 === 1;
  const ja = await L.createJob(ctx.adm, { employer: e1, needed: S, startInHours: 96, durationH: 6 });
  const jb = await L.createJob(ctx.adm, { employer: e2, needed: S, startInHours: 98, durationH: 6 });             // 4 h overlap
  const seekers = pickSeekers(rnd, S), aa = await L.seedPending(ctx.adm, ja, seekers), ab = await L.seedPending(ctx.adm, jb, seekers);
  let res = [];
  if (!serial) {
    res = await L.fireAll([...aa.map((a, k) => ({ client: ctx.pool.at(k), uid: e1, fn: 'decide_application', args: [a, 'accept'] })),
                           ...ab.map((a, k) => ({ client: ctx.pool.at(S + k), uid: e2, fn: 'decide_application', args: [a, 'accept'] }))]);
  } else {                                                                                                          // opposite orders on two sessions: deadlock bait
    const run = async (client, uid, list) => { const out = []; for (const a of list) out.push(await L.call(client, uid, 'decide_application', [a, 'accept'])); return out; };
    const [r1, r2] = await Promise.all([run(ctx.pool.at(0), e1, aa), run(ctx.pool.at(1), e2, ab.slice().reverse())]);
    res = [...r1, ...r2];
  }
  noRaw(v, res, 'T5');
  for (const r of res) if (!r.ok && r.msg !== 'SEEKER_UNAVAILABLE') v.push(`T5: unexpected failure ${r.msg}`);
  const rows = (await ctx.adm.query("select seeker_id, count(*) filter (where status = 'accepted') n from public.applications where job_id in ($1, $2) group by seeker_id", [ja, jb])).rows;
  for (const r of rows) if (+r.n !== 1) v.push(`T5: seeker has ${r.n} accepted overlapping bookings (expected exactly 1)`);
  if (res.filter((r) => r.ok).length !== S) v.push(`T5: ${res.filter((r) => r.ok).length} accepts succeeded, expected ${S}`);
  return { v, res, info: `S=${S} ${serial ? 'serial-opposite' : 'parallel'}` };
}

// T7 (slice 5b): two dispatcher claims at once never share a row; one decided row is completed once; two users registering the same phone leave one owner ----
async function t7(ctx, rnd) {
  const v = [], K = L.ri(rnd, 5, 25), [u1, u2] = pickSeekers(rnd, 2), tok = 'tokenC7-' + L.ri(rnd, 100000, 999999) + '-' + L.ri(rnd, 100000, 999999);
  await ctx.adm.query("delete from app_private.device_tokens where user_id = any($1::uuid[])", [[u1, u2]]);
  await ctx.adm.query("insert into app_private.device_tokens(token, user_id, platform) values ($1, $2, 'android')", ['tokenC7-owner-' + u1.slice(-6), u1]);
  const ins = await ctx.adm.query(`insert into public.notifications(user_id, type, payload, dedupe_key, space)
      select $1, 'application_accepted', jsonb_build_object('job_id', gen_random_uuid()), 'c7:' || g || ':' || gen_random_uuid(), 'seeker' from generate_series(1, $2) g returning id`, [u1, K]);
  const mine = new Set(ins.rows.map((r) => r.id));
  const claim = (c) => c.query('select app_private.push_claim_batch(200) as b').then((r) => r.rows[0].b, (e) => ({ error: e }));
  const [a, b] = await Promise.all([claim(ctx.pool.at(0)), claim(ctx.pool.at(1))]);
  for (const x of [a, b]) if (x && x.error) v.push('T7: a claim failed [' + x.error.code + '] ' + x.error.message);
  const ia = (Array.isArray(a) ? a : []).map((x) => x.id), ib = (Array.isArray(b) ? b : []).map((x) => x.id);
  const both = ia.filter((i) => ib.includes(i));
  if (both.length) v.push('T7: ' + both.length + ' notifications were claimed by both dispatchers');
  const got = new Set([...ia, ...ib].filter((i) => mine.has(i)));
  if (got.size !== K) v.push('T7: ' + got.size + ' of ' + K + ' pending rows were claimed (each must be claimed exactly once)');
  if (ia.length + ib.length < K) v.push('T7: fewer claimed than pending');
  // the same row decided twice at once: one wins
  const target = [...mine][0];
  const [c1, c2] = await Promise.all([ctx.pool.at(2), ctx.pool.at(3)].map((c) => c.query("select app_private.push_complete($1::uuid, 'sent') as r", [target]).then((r) => r.rows[0].r, (e) => 'ERR ' + e.message)));
  if ([c1, c2].filter((x) => x === true).length !== 1) v.push('T7: completing one row twice at once returned ' + JSON.stringify([c1, c2]) + ', expected exactly one true');
  const st = (await ctx.adm.query('select push, push_attempts from public.notifications where id = $1', [target])).rows[0];
  if (st.push !== 'sent') v.push('T7: the row is ' + st.push + ' after two completions');
  // two users, one phone, at the same moment
  const res = await L.fireAll([{ client: ctx.pool.at(4), uid: u1, fn: 'register_device', args: [tok, 'android', '1.0.0', null] }, { client: ctx.pool.at(5), uid: u2, fn: 'register_device', args: [tok, 'android', '1.0.0', null] }]);
  noRaw(v, res, 'T7');
  for (const r of res) if (!r.ok) v.push('T7: register_device failed [' + r.sqlstate + '] ' + r.msg);
  const rows = (await ctx.adm.query('select user_id from app_private.device_tokens where token = $1', [tok])).rows;
  if (rows.length !== 1 || ![u1, u2].includes(rows[0].user_id)) v.push('T7: the phone has ' + rows.length + ' owners after two simultaneous registrations');
  await ctx.adm.query('delete from app_private.device_tokens where user_id = any($1::uuid[])', [[u1, u2]]);
  await ctx.adm.query('update public.notifications set push = $1 where user_id = $2', ['skipped', u1]);
  return { v, res, info: 'K=' + K };
}

// T8 (slice 6): both sides rate the same finished slot at the same moment: both ratings are stored, both become visible (neither is missed by the reveal), one row each --------
async function t8(ctx, rnd) {
  const v = [], emp = L.empId(1), [s1] = pickSeekers(rnd, 1);
  const job = await L.createJob(ctx.adm, { employer: emp, needed: 1, backup: 0 });
  const [app] = await L.seedPending(ctx.adm, job, [s1]);
  const acc = await L.call(ctx.pool.at(0), emp, 'decide_application', [app, 'accept']);
  if (!acc.ok) { v.push('T8 setup: ' + acc.msg); return { v, res: [acc], info: '' }; }
  await ctx.adm.query('begin'); await ctx.adm.query('set local session_replication_role = replica');
  await ctx.adm.query("update public.jobs set start_at = now() - interval '4 hours', end_at = now() - interval '3 hours' where id = $1", [job]); await ctx.adm.query('commit');
  const done = await L.call(ctx.pool.at(1), emp, 'complete_job', [job, JSON.stringify([{ application_id: app, attended: true }])]);
  if (!done.ok) { v.push('T8 setup: complete_job ' + done.msg); return { v, res: [done], info: '' }; }
  const res = await L.fireAll([{ client: ctx.pool.at(2), uid: emp, fn: 'submit_rating', args: [app, 4, null] }, { client: ctx.pool.at(3), uid: s1, fn: 'submit_rating', args: [app, 5, null] }]);
  noRaw(v, res, 'T8');
  for (const r of res) if (!r.ok) v.push('T8: submit_rating failed [' + r.sqlstate + '] ' + r.msg);
  const rows = (await ctx.adm.query('select rater_id, visible_at <= now() as visible from public.ratings where application_id = $1', [app])).rows;
  if (rows.length !== 2) v.push('T8: ' + rows.length + ' ratings stored, expected 2');
  if (rows.some((r) => !r.visible)) v.push('T8: a rating is still hidden although both sides rated (a missed reveal)');
  return { v, res, info: '' };
}

// T9 (slice 7): two reports race to the third and fourth counted report of one job: exactly one hold and one alert, every report stored; an employer blocks a worker while another accept runs -------
async function t9(ctx, rnd) {
  const v = [], emp = L.empId(1), seekers = pickSeekers(rnd, 4);
  await ctx.adm.query('delete from public.blocks where blocker_id = $1', [emp]);
  const job = await L.createJob(ctx.adm, { employer: emp, needed: 4, backup: 0 });
  const apps = await L.seedPending(ctx.adm, job, seekers);
  for (let i = 0; i < 4; i++) { const r = await L.call(ctx.pool.at(i), emp, 'decide_application', [apps[i], 'accept']); if (!r.ok) { v.push('T9 setup: ' + r.msg); return { v, res: [r], info: '' }; } }
  for (let i = 0; i < 2; i++) { const r = await L.call(ctx.pool.at(i), seekers[i], 'report_content', ['job', job, 'scam', null]); if (!r.ok) v.push('T9 setup report: ' + r.msg); }
  const res = await L.fireAll([2, 3].map((i) => ({ client: ctx.pool.at(4 + i), uid: seekers[i], fn: 'report_content', args: ['job', job, 'scam', null] })));
  noRaw(v, res, 'T9');
  for (const r of res) if (!r.ok) v.push('T9: report failed [' + r.sqlstate + '] ' + r.msg);
  const j = (await ctx.adm.query('select report_held_at is not null as held, report_ping_at is not null as ping from public.jobs where id = $1', [job])).rows[0];
  const n = (await ctx.adm.query('select count(*)::int n from public.reports where target_job_id = $1', [job])).rows[0].n;
  const holds = (await ctx.adm.query("select count(*)::int n from app_private.audit_log where action = 'report_auto_hold' and target_id = $1", [job])).rows[0].n;
  const notes = (await ctx.adm.query("select count(*)::int n from public.notifications where user_id = $1 and type = 'job_held' and payload ->> 'job_id' = $2", [emp, job])).rows[0].n;
  if (n !== 4) v.push('T9: ' + n + ' reports stored, expected 4');
  if (!j.held) v.push('T9: the job was not held');
  if (holds !== 1 || notes !== 0) v.push('T9: ' + holds + ' hold audit lines and ' + notes + ' alerts at once, expected one hold and no alert yet (S7-07a: it follows 10 to 60 minutes later)');
  // the delayed notice: two ticks racing after the delay still send exactly one
  await ctx.adm.query("update public.jobs set report_held_at = report_held_at - interval '2 hours' where id = $1", [job]);
  await Promise.all([ctx.pool.at(0), ctx.pool.at(1)].map((c) => c.query('select app_private.cron_report_hold_notices()').catch((e) => v.push('T9 notice tick: ' + e.message))));
  const later = (await ctx.adm.query("select count(*)::int n from public.notifications where user_id = $1 and type = 'job_held' and payload ->> 'job_id' = $2", [emp, job])).rows[0].n;
  if (later !== 1) v.push('T9: ' + later + ' delayed alerts, expected exactly one');
  // block against accept on the same pair
  const job2 = await L.createJob(ctx.adm, { employer: emp, needed: 2, backup: 1 });
  const apps2 = await L.seedPending(ctx.adm, job2, seekers.slice(0, 3));
  const res2 = await L.fireAll([{ client: ctx.pool.at(8), uid: emp, fn: 'block_user', args: [seekers[0]] }, { client: ctx.pool.at(9), uid: emp, fn: 'decide_application', args: [apps2[0], 'accept'] },
                                { client: ctx.pool.at(10), uid: emp, fn: 'decide_application', args: [apps2[1], 'accept'] }]);
  noRaw(v, res2, 'T9 block');
  const left = (await ctx.adm.query("select count(*)::int n from public.applications where job_id = $1 and seeker_id = $2 and status in ('accepted','backup','pending')", [job2, seekers[0]])).rows[0].n;
  if (left !== 0) v.push('T9: the blocked worker still has a live application (' + left + ')');
  await ctx.adm.query('delete from public.blocks where blocker_id = $1', [emp]);
  return { v, res: [...res, ...res2], info: '' };
}

module.exports = { t1, t2, t3, t4, t5, t7, t8, t9, SEEKERS, EMPLOYERS };
