'use strict';
// T6: lock-order / deadlock soak. Many workers, random mixed operations over a small hot set of jobs and seekers with overlapping windows.
const L = require('./lib');
const { SEEKERS } = require('./tests');

const OPS = [['apply', 32], ['accept', 26], ['reject', 3], ['withdraw', 14], ['unaccept', 8], ['cancel', 0.15]];
const TOTAL_W = OPS.reduce((s, o) => s + o[1], 0);
const pickOp = (r) => { let x = r() * TOTAL_W; for (const [n, w] of OPS) { if ((x -= w) < 0) return n; } return 'apply'; };
const LIKE = `${L.PREFIX}%`;

async function soak({ adm, pool, seed, secs, log }) {
  const rnd = L.rng(seed), deadline = Date.now() + secs * 1000;
  const stats = {}, lat = [], samples = [], midViolations = [];
  const bump = (op, r) => {
    const s = (stats[op] ||= { ok: 0, promotions: 0, app: 0, deadlock: 0, raw: 0, errs: {} });
    if (r.ok) { s.ok++; if (r.data && (r.data.backup_promoted || r.data.promoted_application_id)) s.promotions++; } else {
      if (r.kind === 'DEADLOCK') s.deadlock++; else if (r.kind === 'APP') s.app++; else s.raw++;
      const k = `${r.sqlstate}:${r.msg}`; s.errs[k] = (s.errs[k] || 0) + 1;
      if (r.kind !== 'APP' && samples.length < 15) samples.push({ op, sqlstate: r.sqlstate, msg: r.msg, where: r.where, args: r.args });
    }
    lat.push(r.ms);
  };
  const dl0 = await L.deadlocks(adm);

  const mkJob = async () => {
    const needed = L.ri(rnd, 1, 3), backup = L.ri(rnd, 0, 2), slot = 72 + 3 * L.ri(rnd, 0, 3);     // 3 h apart, 4 h long => neighbours overlap
    return L.createJob(adm, { employer: L.empId(L.ri(rnd, 1, 3)), needed, backup, startInHours: slot, durationH: 4 });
  };
  for (let i = 0; i < 10; i++) await mkJob();

  // supporting loops use the admin connection only (never the actors): keep jobs supplied, reset harness rate limits, check invariants mid-run
  let stop = false;
  const support = (async () => {
    let tick = 0;
    while (!stop) {
      await L.sleep(500); tick++;
      try {
        await adm.query(`delete from app_private.rate_events where user_id::text like '${LIKE}'`);
        const open = +(await adm.query(`select count(*) n from public.jobs where employer_id::text like '${LIKE}' and status = 'open'`)).rows[0].n;
        for (let i = open; i < 8; i++) await mkJob();
        if (tick % 10 === 0) { const inv = await L.invariants(adm, { reconcile: false }); if (inv.violations.length) midViolations.push({ t: tick / 2, v: inv.violations }); }
      } catch (e) { samples.push({ op: 'support', msg: e.message }); }
    }
  })();

  const worker = async (idx) => {
    const c = pool.at(idx), r = L.rng(seed * 1000 + idx);
    while (Date.now() < deadline) {
      const op = pickOp(r);
      try {
        if (op === 'apply') {
          const job = (await c.query(`select id from public.jobs where employer_id::text like '${LIKE}' and status in ('open','filled') order by random() limit 1`)).rows[0];
          if (job) bump(op, await L.call(c, L.skrId(L.ri(r, 1, SEEKERS)), 'apply_to_job', [job.id, null]));
        } else if (op === 'accept' || op === 'reject') {
          const a = (await c.query(`select a.id, j.employer_id from public.applications a join public.jobs j on j.id = a.job_id
                                     where a.status = 'pending' and j.status in ('open','filled') and j.employer_id::text like '${LIKE}' order by random() limit 1`)).rows[0];
          if (a) bump(op, await L.call(c, a.employer_id, 'decide_application', [a.id, op === 'accept' && r() < 0.95 ? 'accept' : 'reject']));
        } else if (op === 'withdraw') {
          const a = (await c.query(`select a.id, a.seeker_id from public.applications a join public.jobs j on j.id = a.job_id
                                     where a.status in ('pending','backup','accepted') and j.employer_id::text like '${LIKE}' order by random() limit 1`)).rows[0];
          if (a) bump(op, await L.call(c, a.seeker_id, 'withdraw_application', [a.id]));
        } else if (op === 'unaccept') {
          const a = (await c.query(`select a.id, j.employer_id from public.applications a join public.jobs j on j.id = a.job_id
                                     where a.status = 'accepted' and j.employer_id::text like '${LIKE}' order by random() limit 1`)).rows[0];
          if (a) bump(op, await L.call(c, a.employer_id, 'unaccept_worker', [a.id, L.pick(r, ['found_other_worker', 'schedule_change', 'other']), null]));
        } else if (op === 'cancel') {
          const j = (await c.query(`select id, employer_id from public.jobs where employer_id::text like '${LIKE}' and status in ('open','filled') order by random() limit 1`)).rows[0];
          if (j) bump(op, await L.call(c, j.employer_id, 'cancel_job', [j.id, 'no_longer_needed', null]));
        }
      } catch (e) { bump(op, { ok: false, kind: 'RAW', sqlstate: e.code, msg: 'harness/read error: ' + e.message, ms: 0 }); try { await c.query('rollback'); } catch (_) {} }
    }
  };
  const t0 = Date.now();
  await Promise.all(Array.from({ length: pool.n }, (_, i) => worker(i)));
  stop = true; await support;
  const elapsed = (Date.now() - t0) / 1000;
  const dl1 = await L.deadlocks(adm);
  const inv = await L.invariants(adm);
  const total = Object.values(stats).reduce((s, x) => s + x.ok + x.app + x.deadlock + x.raw, 0);
  const deadlocksClient = Object.values(stats).reduce((s, x) => s + x.deadlock, 0), raw = Object.values(stats).reduce((s, x) => s + x.raw, 0);
  const violations = [...inv.violations, ...midViolations.map((m) => `mid-run t=${m.t}s: ${m.v.join(',')}`)];
  if (deadlocksClient) violations.push(`${deadlocksClient} deadlock errors reached the client`);
  if (dl1 - dl0) violations.push(`pg_stat_database.deadlocks +${dl1 - dl0} during the run`);
  if (raw) violations.push(`${raw} raw (non-PT) errors reached the client`);
  return { elapsed, total, opsPerSec: total / elapsed, p50: L.pct(lat, 0.5), p95: L.pct(lat, 0.95), p99: L.pct(lat, 0.99), stats, dbDeadlocks: dl1 - dl0, clientDeadlocks: deadlocksClient,
           stateAtEnd: inv.stats, violations, samples };
}
module.exports = { soak };
