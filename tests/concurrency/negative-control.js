'use strict';
// Proves the invariant checker can fail: corrupts a harness job on purpose (two accepted holders on a one-slot job) and expects violations. Then purges.
const L = require('./lib');
(async () => {
  const a = await L.admin();
  await L.ensureUsers(a, 3, 64);
  const j = await L.createJob(a, { employer: L.empId(1), needed: 1, backup: 0 });
  const ids = await L.seedPending(a, j, [L.skrId(1), L.skrId(2)]);
  await a.query("update public.applications set status = 'accepted', accepted_period = tstzrange(now() + interval '5 day', now() + interval '6 day') where id = any($1::uuid[])", [ids]);
  const bad = (await L.invariants(a, { reconcile: false })).violations;
  await L.purge(a, true);
  const clean = (await L.invariants(a, { reconcile: false })).violations;
  await a.end();
  console.log('corrupted state violations:', JSON.stringify(bad), '| after purge:', JSON.stringify(clean));
  process.exit(bad.length >= 2 && clean.length === 0 ? 0 : 1);
})();
