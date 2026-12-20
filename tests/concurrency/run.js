'use strict';
// Usage: node tests/concurrency/run.js [--tests t1,t2,t3,t4,t5,t6,t7,t8,t9] [--repeat N] [--seed S] [--soak-secs 45] [--workers 40] [--keep-users] [--quick] [--cleanup]
const fs = require('fs');
const path = require('path');
const L = require('./lib');
const T = require('./tests');
const { soak } = require('./soak');

const args = process.argv.slice(2);
const opt = (k, d) => { const i = args.indexOf('--' + k); return i < 0 ? d : (args[i + 1] && !args[i + 1].startsWith('--') ? args[i + 1] : true); };
const quick = !!opt('quick', false);
const DEFAULT_REPEAT = { t1: 200, t2: 60, t3: 100, t4: 100, t5: 60, t7: 60, t8: 40, t9: 40 };
const want = String(opt('tests', 't1,t2,t3,t4,t5,t7,t8,t9,t6')).split(',');
const seed = Number(opt('seed', Date.now() % 1e9));
const soakSecs = Number(opt('soak-secs', quick ? 10 : 45)), workers = Number(opt('workers', 40));
const NAMES = { t1: 'T1 N+B+K simultaneous accepts', t2: 'T2 double apply (same seeker)', t3: 'T3 backup promotion order under concurrent cancels',
  t4: 'T4 withdraw vs accept race', t5: 'T5 overlapping jobs, exclusion constraint', t6: 'T6 lock-order / deadlock soak', t7: 'T7 dispatcher claims and shared phone', t8: 'T8 simultaneous ratings (reveal not missed)', t9: 'T9 reports racing to a hold, block vs accept' };

(async () => {
  const adm = await L.admin();
  if (opt('cleanup', false)) { await L.purge(adm, true); console.log('harness data and users purged'); await adm.end(); return; }
  console.log(`seed=${seed} tests=${want.join(',')} quick=${quick}`);
  const before = await L.snapshot(adm);
  await L.purge(adm, false);                                      // leftovers of an interrupted earlier run
  await L.ensureUsers(adm, T.EMPLOYERS, T.SEEKERS);
  const pool = await new L.Pool(Math.max(24, workers)).open();
  const ctx = { adm, pool, tolerateBackupAt: !!opt('tolerate-backup-at', false), warnings: {} };
  const dlStart = await L.deadlocks(adm);
  const report = { seed, startedAt: new Date().toISOString(), tests: {} };
  let anyFail = false;

  for (const name of ['t1', 't2', 't3', 't4', 't5', 't7', 't8', 't9']) {
    if (!want.includes(name)) continue;
    const reps = Number(opt('repeat', quick ? Math.max(5, Math.round(DEFAULT_REPEAT[name] / 10)) : DEFAULT_REPEAT[name]));
    const rnd = L.rng(seed + name.charCodeAt(1) * 7919);
    const r = { rounds: reps, pass: 0, fail: 0, failures: [], errors: {}, lat: [], ms: 0, dl0: await L.deadlocks(adm) };
    const t0 = Date.now();
    for (let i = 0; i < reps; i++) {
      let out, viol = [];
      try {
        out = await T[name](ctx, rnd, i);
        viol = out.v;
        L.tally(out.res, r.errors); out.res.forEach((x) => r.lat.push(x.ms));
        const inv = await L.invariants(adm);                       // invariants + T14 reconciliation after EVERY round
        viol.push(...inv.violations.map((x) => `invariant ${x}`));
      } catch (e) { viol.push(`harness exception: ${e.message}`); }
      if (viol.length) { r.fail++; if (r.failures.length < 10) r.failures.push({ round: i, info: out && out.info, violations: viol }); } else r.pass++;
      await L.purge(adm, false);
    }
    r.ms = Date.now() - t0; r.deadlocksDb = (await L.deadlocks(adm)) - r.dl0;
    if (r.deadlocksDb) { r.fail++; r.failures.push({ round: 'all', violations: [`pg_stat_database.deadlocks +${r.deadlocksDb}`] }); }
    if (r.fail) anyFail = true;
    report.tests[name] = { title: NAMES[name], ...r, p95ms: L.pct(r.lat, 0.95), lat: undefined };
    console.log(`${NAMES[name].padEnd(55)} rounds=${reps} pass=${r.pass} fail=${r.fail} deadlocks(db)=${r.deadlocksDb} p95=${L.pct(r.lat, 0.95).toFixed(0)}ms total=${(r.ms / 1000).toFixed(1)}s`);
    for (const f of r.failures) console.log('   FAIL', JSON.stringify(f));
  }

  if (want.includes('t6')) {
    const s = await soak({ adm, pool, seed, secs: soakSecs });
    const fail = s.violations.length > 0; if (fail) anyFail = true;
    report.tests.t6 = { title: NAMES.t6, rounds: 1, pass: fail ? 0 : 1, fail: fail ? 1 : 0, ...s };
    console.log(`${NAMES.t6.padEnd(55)} ${s.elapsed.toFixed(0)}s ops=${s.total} (${s.opsPerSec.toFixed(0)}/s) p95=${s.p95.toFixed(0)}ms p99=${s.p99.toFixed(0)}ms deadlocks(db)=${s.dbDeadlocks} client=${s.clientDeadlocks} -> ${fail ? 'FAIL' : 'PASS'}`);
    for (const [op, x] of Object.entries(s.stats)) console.log(`   ${op.padEnd(9)} ok=${x.ok} promotions=${x.promotions} app-rejects=${x.app} deadlock=${x.deadlock} raw=${x.raw} top: ${Object.entries(x.errs).sort((a, b) => b[1] - a[1]).slice(0, 3).map(([k, n]) => k + ' x' + n).join(' | ')}`);
    console.log('   end state', JSON.stringify(s.stateAtEnd));
    for (const m of s.violations) console.log('   VIOLATION', m);
    for (const m of s.samples) console.log('   SAMPLE', JSON.stringify(m));
    await L.purge(adm, false);
  }

  // cleanup and seed-pollution check
  await pool.close();
  await L.purge(adm, !opt('keep-users', false));
  const after = await L.snapshot(adm), diff = L.diffSnap(before, after);
  report.warnings = ctx.warnings; if (Object.keys(ctx.warnings).length) console.log('warnings (tolerated):', JSON.stringify(ctx.warnings));
  report.deadlocksDuringRun =(await L.deadlocks(adm)) - dlStart; report.snapshotDiffAfterCleanup = diff; report.anyFail = anyFail;
  console.log('seed pollution check (row-count diff vs start):', Object.keys(diff).length ? JSON.stringify(diff) : 'none');
  console.log(`total deadlocks reported by pg_stat_database during run: ${report.deadlocksDuringRun}`);
  fs.mkdirSync(path.join(__dirname, 'results'), { recursive: true });
  fs.writeFileSync(path.join(__dirname, 'results', `run-${Date.now()}.json`), JSON.stringify(report, null, 2));
  await adm.end();
  console.log(anyFail ? 'RESULT: FAIL' : 'RESULT: PASS');
  process.exit(anyFail ? 1 : 0);
})().catch((e) => { console.error('HARNESS ERROR', e); process.exit(2); });
