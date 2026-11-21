'use strict';
// Deterministic repro: backup_at is the TRANSACTION START time (app_private.clock() = now()), not the order in which the job row lock was won.
// Two accepts whose transactions start in order P, Q but whose job lock is won in order Q, P get backup_at in the opposite order of acceptance,
// so promote_next_backup (order by backup_at) promotes the later-accepted worker first.
const L = require('./lib');
(async () => {
  const a = await L.admin(), pool = await new L.Pool(4).open(), emp = L.empId(1);
  await L.ensureUsers(a, 3, 64);
  const job = await L.createJob(a, { employer: emp, needed: 1, backup: 2 });
  const [a1, a2, a3] = await L.seedPending(a, job, [L.skrId(1), L.skrId(2), L.skrId(3)]);
  await L.call(pool.at(0), emp, 'decide_application', [a1, 'accept']);            // fills the confirmed slot
  const p = await L.prepare(pool.at(1), emp, 'decide_application', [a2, 'accept']);   // txn P starts first (earlier now())
  await L.sleep(50);
  const q = await L.prepare(pool.at(2), emp, 'decide_application', [a3, 'accept']);   // txn Q starts second (later now())
  const rq = await q();                                                           // Q wins the job lock and commits FIRST: a3 is accepted before a2
  const rp = await p();                                                           // P commits second
  const rows = (await a.query('select id, backup_at, decided_at from public.applications where id = any($1::uuid[]) order by backup_at', [[a2, a3]])).rows;
  console.log('accepted first: a3 (commit 1), then a2 (commit 2); results', rq.ok, rp.ok);
  console.log('queue order by backup_at ->', rows.map((r) => (r.id === a2 ? 'a2 (accepted SECOND)' : 'a3 (accepted FIRST)')).join(', then '));
  // promote: free the confirmed slot and see who gets it
  const w = await L.call(pool.at(3), L.skrId(1), 'withdraw_application', [a1]);
  const st = (await a.query('select id, status from public.applications where id = any($1::uuid[])', [[a2, a3]])).rows;
  console.log('after the confirmed worker withdraws, promoted:', st.filter((r) => r.status === 'accepted').map((r) => (r.id === a2 ? 'a2 (accepted SECOND)' : 'a3 (accepted FIRST)')), 'withdraw ok:', w.ok);
  await L.purge(a, true); await pool.close(); await a.end();
})();
