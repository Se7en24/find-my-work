'use strict';
// Slice 6 round 2 API CONTRACT test over real HTTP: get_my_standing, the apply limits and their codes (with the pause end as the hint), blocked_reason on the feed row and the detail,
// "Cancels late" for unsettled money, and what an employer sees of a worker's step. The ledger is set with the service role (an event history cannot be made in real time).
//   node tests/api/slice6_round2.test.js   (part of npm run test:api)
// Needs the LOCAL stack running (refuses anything else). Test rows are removed at the start and the end.
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const { psql, rpc, newUser, onboard, removeUsers, assertLocal } = require('../../scripts/local/lib/local_tools.js');
const { setGate } = require('./lib/gate.js');
const { makeScanner } = require('./lib/leak_scan.js');

const PH = { E: '919999906801', G: '919999906802', R: '919999906803', P: '919999906804' };
const H = 3600e3, D = 24 * H;
const iso = (ms) => new Date(Date.now() + ms).toISOString();
let passed = 0, failed = 0; const failures = [];
function check(cond, label, detail) {
  if (cond) { passed++; console.log('  ok   ' + label); } else { failed++; failures.push(label); console.log('  FAIL ' + label + (detail !== undefined ? '\n         got: ' + JSON.stringify(detail) : '')); }
}
const isErr = (r, status, message, hint) => r.status === status && r.body && r.body.message === message && (hint === undefined || r.body.hint === hint);
const keysOf = (o) => Object.keys(o || {}).sort().join();
const oldIds = () => { const o = psql(`select id from auth.users where phone = any(array[${Object.values(PH).map((p) => `'${p}'`).join(',')}])`).trim(); return o ? o.split(/\r?\n/) : []; };
const scan = makeScanner();
const events = (id, att, ns, late) => psql(`insert into app_private.reliability_events(user_id, kind, event_at) select '${id}', k, now() - interval '1 day' from (
  select 'attended'::reliability_event_kind k from generate_series(1, ${att}) union all select 'no_show' from generate_series(1, ${ns}) union all select 'late_cancel' from generate_series(1, ${late})) x;
  select app_private.refresh_seeker('${id}')`, 'supabase_admin');

(async () => {
  assertLocal();
  console.log('API contract test (slice 6 round 2: standing, limits)');
  setGate(psql, false);
  await removeUsers(oldIds());
  const created = [];
  try {
    const E = await newUser(PH.E), G = await newUser(PH.G), R = await newUser(PH.R), P = await newUser(PH.P);
    created.push(E.id, G.id, R.id, P.id);
    await onboard(E, 'E', { type: 'shop', name: 'Limit Shop', address: 'ZZ-SENTINEL-ADDR-6B', lat: 9.595, lng: 76.53 });
    psql(`select app_private.set_employer_verified('${E.id}', false, null)`);
    for (const [w, l] of [[G, 'G'], [R, 'R'], [P, 'P']]) await onboard(w, l, { areaId: 1 });
    for (const [l, p] of Object.entries(PH)) scan.addSentinel('phone ' + l, p);
    scan.addSentinel('address', 'ZZ-SENTINEL-ADDR-6B');
    events(G.id, 5, 0, 0); events(R.id, 1, 2, 0); events(P.id, 0, 3, 0);
    const S = async (label, r) => { scan.scan(label, r.text); return r; };
    const job = (over) => rpc('post_job', E.token, { p_job: { title: 'Limit helper', description: 'Help in the shop.', category_slug: 'shop_assistant', pay_type: 'per_day', pay_min_inr: 800,
      start_at: iso(3 * D), end_at: iso(3 * D + 8 * H), site_kind: 'business_premises', needed_count: 2, backup_count: 1, use_profile_place: true, ...over }, p_client_request_id: crypto.randomUUID() });

    console.log('\n[standing]');
    let r = await S('standing G', await rpc('get_my_standing', G.token, {}));
    check(r.status === 200 && keysOf(r.body) === 'as_of,disputable,explain,limits,ok,paused_until,rating,step' && r.body.step === 'good' && r.body.paused_until === null, 'good standing: closed key set', r.body);
    r = await S('standing R', await rpc('get_my_standing', R.token, {}));
    check(r.body.step === 'limited' && r.body.limits.one_active_booking === true && r.body.limits.min_notice_hours === 24, 'limited: one active booking, 24 hours', r.body.limits);
    r = await S('standing P', await rpc('get_my_standing', P.token, {}));
    check(r.body.step === 'paused' && typeof r.body.paused_until === 'string' && r.body.limits.applications_paused === true, 'paused: with an end date', r.body);
    check(!/reliab|score|scored|no_shows|late_cancels/i.test(JSON.stringify({ ...r.body, as_of: null })), 'no score and no event counts in the answer');
    r = await rpc('get_my_standing', null, {});
    check(r.status === 401 || r.status === 403, 'no sign-in: refused', r.status);

    console.log('\n[limits]');
    const j1 = (await job({ title: 'Limit one' })).body.job_id, j2 = (await job({ title: 'Limit two', start_at: iso(4 * D), end_at: iso(4 * D + 8 * H) })).body.job_id;
    const soon = (await job({ title: 'Limit soon', start_at: iso(10 * H), end_at: iso(14 * H) })).body.job_id;
    check(j1 && j2 && soon, 'fixture: three jobs');
    r = await rpc('apply_to_job', R.token, { p_job_id: soon });
    check(isErr(r, 403, 'RESTRICTED_SHORT_NOTICE'), 'limited: a job within 24 hours: 403 RESTRICTED_SHORT_NOTICE', r);
    r = await rpc('apply_to_job', R.token, { p_job_id: j1 });
    check(r.status === 200, 'limited: the first application works', r);
    r = await rpc('apply_to_job', R.token, { p_job_id: j2 });
    check(isErr(r, 403, 'RESTRICTED_ONE_BOOKING'), 'limited: a second while the first waits: 403 RESTRICTED_ONE_BOOKING', r);
    r = await rpc('apply_to_job', P.token, { p_job_id: j2 });
    const endEpoch = psql(`select extract(epoch from paused_until)::bigint from public.reputation where user_id = '${P.id}' and role = 'seeker'`).trim();
    check(isErr(r, 403, 'APPLICATIONS_PAUSED', endEpoch), 'paused: 403 APPLICATIONS_PAUSED, hint = the end of the pause in epoch seconds', r.body);
    r = await rpc('apply_to_job', G.token, { p_job_id: j2 });
    check(r.status === 200, 'good standing applies freely', r);

    console.log('\n[blocked_reason]');
    r = await S('feed R', await rpc('nearby_jobs', R.token, { p_radius_m: 50000, p_limit: 50 }));
    const row = (rows, t) => rows.find((x) => x.title === t);
    check(r.status === 200 && row(r.body, 'Limit two').blocked_reason === 'RESTRICTED_ONE_BOOKING' && row(r.body, 'Limit soon').blocked_reason === 'RESTRICTED_SHORT_NOTICE' && row(r.body, 'Limit one').blocked_reason === null, 'feed (limited): the reason per job, none on the job already applied to', r.body.map((x) => [x.title, x.blocked_reason]));
    r = await S('feed G', await rpc('nearby_jobs', G.token, { p_radius_m: 50000, p_limit: 50 }));
    check(r.body.every((x) => x.blocked_reason === null), 'feed (good standing): none');
    r = await S('feed P', await rpc('nearby_jobs', P.token, { p_radius_m: 50000, p_limit: 50 }));
    check(row(r.body, 'Limit two').blocked_reason === 'APPLICATIONS_PAUSED', 'feed (paused): APPLICATIONS_PAUSED');
    r = await S('detail R', await rpc('get_job', R.token, { p_job_id: j2 }));
    check(r.status === 200 && r.body.blocked_reason === 'RESTRICTED_ONE_BOOKING' && 'employer_late_reason' in r.body, 'detail: blocked_reason and employer_late_reason are there', r.body.blocked_reason);

    console.log('\n[Cancels late and the employer view]');
    r = await rpc('get_job', G.token, { p_job_id: j1 });
    check(r.body.employer_cancels_late === false && r.body.employer_late_reason === null, 'detail: no band yet');
    const app1 = psql(`select id from public.applications where job_id = '${j1}' and seeker_id = '${R.id}'`).trim();
    psql(`insert into public.compensation_records(job_id, application_id, employer_id, worker_id, tier, amount_inr, status, created_at) values ('${j1}', '${app1}', '${E.id}', '${R.id}', 2, 200, 'owed', now() - interval '8 days')`, 'supabase_admin');
    r = await S('detail G', await rpc('get_job', G.token, { p_job_id: j1 }));
    check(r.body.employer_cancels_late === true && r.body.employer_late_reason === 'unsettled_pay', 'unsettled money older than 7 days: Cancels late, reason unsettled_pay', r.body);
    r = await rpc('nearby_jobs', G.token, { p_radius_m: 50000, p_limit: 50 });
    check(!JSON.stringify(r.body).includes('cancels_late') && !JSON.stringify(r.body).includes('late_reason'), 'the feed never carries it (job detail only)');
    r = await S('applicants', await rpc('list_applicants', E.token, { p_job_id: j2, p_limit: 50 }));
    const lab = Object.fromEntries(r.body.items.map((i) => [i.application_id, i.reliability_label]));
    const gApp = psql(`select id from public.applications where job_id = '${j2}' and seeker_id = '${G.id}'`).trim();
    check(lab[gApp] === null && !/limited|paused|restrict|standing|scored/i.test(r.text), 'employer: no pill for a good worker, and no step words anywhere', lab);
    r = await S('applicants j1', await rpc('list_applicants', E.token, { p_job_id: j1, p_limit: 50 }));
    check(r.body.items.find((i) => i.application_id === app1).reliability_label === 'low', 'employer: a limited worker shows exactly "low" (Low reliability)');

    console.log('\n[scan and registries]');
    check(scan.selfTest().length === 0, 'the scanner passes its self-test', scan.selfTest());
    check(scan.report().length === 0, 'no phone and no address in any answer (' + scan.count() + ' bodies scanned)', scan.report());
    const ereg = JSON.parse(fs.readFileSync(path.join(__dirname, 'employer_surface.json'), 'utf8')), sreg = JSON.parse(fs.readFileSync(path.join(__dirname, 'seeker_surface.json'), 'utf8'));
    check(ereg.rpcs.get_my_standing && sreg.rpcs.get_my_standing, 'get_my_standing is in both surface registries');
  } catch (e) {
    failed++; failures.push('exception: ' + e.message); console.log('  FAIL exception ' + (e.stack || e.message));
  } finally {
    try { await removeUsers([...new Set([...created, ...oldIds()])]); } catch (e) { console.log('  (cleanup problem: ' + e.message + ')'); }
  }
  console.log('\n' + passed + ' passed, ' + failed + ' failed');
  if (failed) { console.log('FAILED: ' + failures.join(' | ')); process.exit(1); }
})();
