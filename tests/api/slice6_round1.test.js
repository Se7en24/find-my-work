'use strict';
// Slice 6 round 1 API CONTRACT test over real HTTP: the paid answer, ratings (pending_ratings, get_ratings, the tag rule), disputes with the admin list and decision, the marking
// anomaly list, and a sentinel scan of every body. The clock is the real one: the job is moved into the past with the service role before it is completed (like slice 5a).
//   node tests/api/slice6_round1.test.js   (part of npm run test:api)
// Needs the LOCAL stack running (refuses anything else). Test rows are removed at the start and the end.
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const { psql, rpc, newUser, onboard, removeUsers, assertLocal } = require('../../scripts/local/lib/local_tools.js');
const { createAdmin } = require('../../scripts/local/create_admin_user.js');
const { setGate } = require('./lib/gate.js');
const { makeScanner } = require('./lib/leak_scan.js');

const PH = { E: '919999906701', W1: '919999906702', W2: '919999906703', W3: '919999906704' };
const SENT_ADDR = 'ZZ-SENTINEL-ADDR-6A';
const H = 3600e3, D = 24 * H;
const iso = (ms) => new Date(Date.now() + ms).toISOString();
let passed = 0, failed = 0; const failures = [];
function check(cond, label, detail) {
  if (cond) { passed++; console.log('  ok   ' + label); } else { failed++; failures.push(label); console.log('  FAIL ' + label + (detail !== undefined ? '\n         got: ' + JSON.stringify(detail) : '')); }
}
const isErr = (r, status, message, hint) => r.status === status && r.body && r.body.message === message && (hint === undefined || r.body.hint === hint);
const keysOf = (o) => Object.keys(o || {}).sort().join();
const oldIds = () => { const o = psql(`select id from auth.users where phone = any(array[${Object.values(PH).map((p) => `'${p}'`).join(',')}])`).trim(); return o ? o.split(/\r?\n/) : []; };
const shift = (jobId, startSql, endSql) => psql(`set session_replication_role = replica; update public.jobs set start_at = ${startSql}, end_at = ${endSql} where id = '${jobId}'`, 'supabase_admin');
const scan = makeScanner();

(async () => {
  assertLocal();
  console.log('API contract test (slice 6 round 1: paid, ratings, disputes)');
  setGate(psql, false);
  await removeUsers(oldIds());
  const created = [];
  try {
    const E = await newUser(PH.E), W1 = await newUser(PH.W1), W2 = await newUser(PH.W2), W3 = await newUser(PH.W3);
    created.push(E.id, W1.id, W2.id, W3.id);
    await onboard(E, 'E', { type: 'shop', name: 'Rating Shop', address: SENT_ADDR, lat: 9.595, lng: 76.53 });
    psql(`select app_private.set_employer_verified('${E.id}', false, null)`);
    for (const [w, l] of [[W1, 'W1'], [W2, 'W2'], [W3, 'W3']]) await onboard(w, l, { areaId: 1 });
    const admin = await createAdmin({ email: 'slice6-admin@local.test' }), mod = await createAdmin({ email: 'slice6-mod@local.test', role: 'moderator' });
    created.push(admin.id, mod.id);
    for (const [l, p] of Object.entries(PH)) scan.addSentinel('phone ' + l, p);
    scan.addSentinel('address', SENT_ADDR);
    const S = async (label, r) => { scan.scan(label, r.text); return r; };

    console.log('\n[a finished job]');
    let r = await rpc('post_job', E.token, { p_job: { title: 'Rating helpers', description: 'Help with the shop.', category_slug: 'shop_assistant', pay_type: 'per_day', pay_min_inr: 800,
      start_at: iso(3 * H), end_at: iso(4 * H), site_kind: 'business_premises', needed_count: 3, backup_count: 0, use_profile_place: true }, p_client_request_id: crypto.randomUUID() });
    const jobId = r.body.job_id; check(r.status === 200 && jobId, 'fixture: a job', r);
    const ap = {};
    for (const [n, w] of [['W1', W1], ['W2', W2], ['W3', W3]]) {
      r = await rpc('apply_to_job', w.token, { p_job_id: jobId }); ap[n] = r.body.application_id;
      await rpc('decide_application', E.token, { p_application_id: ap[n], p_decision: 'accept' });
    }
    shift(jobId, "now() - interval '3 hours'", "now() - interval '2 hours'");
    r = await rpc('complete_job', E.token, { p_job_id: jobId, p_attendance: [{ application_id: ap.W1, attended: true }, { application_id: ap.W2, attended: true }, { application_id: ap.W3, attended: false }] });
    check(r.status === 200 && r.body.status === 'completed', 'fixture: completed (W1 and W2 came, W3 did not)', r);

    console.log('\n[I was paid]');
    r = await S('paid_not_yet', await rpc('paid_not_yet', W1.token, { p_application_id: ap.W1 }));
    check(r.status === 200 && JSON.stringify(r.body) === '{"paid_state":"not_yet"}', 'paid_not_yet: not_yet', r.body);
    r = await rpc('confirm_paid', W1.token, { p_application_id: ap.W1 });
    check(r.status === 200 && r.body.paid_confirmed === true, 'Not yet becomes Yes', r.body);
    r = await rpc('paid_not_yet', W1.token, { p_application_id: ap.W1 });
    check(r.status === 200 && r.body.paid_state === 'yes', 'Yes is final', r.body);
    r = await rpc('paid_not_yet', W3.token, { p_application_id: ap.W3 });
    check(isErr(r, 404, 'NOT_FOUND'), 'a worker marked No-show cannot answer: 404', r);
    r = await rpc('paid_not_yet', E.token, { p_application_id: ap.W1 });
    check(isErr(r, 404, 'NOT_FOUND'), 'the employer cannot answer for a worker: 404', r);
    r = await S('my_applications', await rpc('my_applications', W1.token, { p_bucket: 'done' }));
    const mine = r.body.items.find((i) => i.application_id === ap.W1);
    check(mine && mine.paid_state === 'yes' && mine.can_rate === true && mine.rated === false && typeof mine.rate_until === 'string' && mine.dispute_state === null && mine.can_dispute === false, 'worker row: paid_state, rating and dispute fields', mine);
    r = await S('list_applicants', await rpc('list_applicants', E.token, { p_job_id: jobId, p_limit: 50 }));
    check(r.body.job.paid_confirmed.confirmed === 1 && r.body.job.paid_confirmed.total === 2, 'the employer sees only "paid confirmed 1 of 2"', r.body.job.paid_confirmed);
    check(!r.text.includes('not_yet') && !r.text.includes('paid_state') && !r.text.includes('paid_not_yet'), 'and no worker-level paid answer');

    console.log('\n[ratings]');
    r = await S('pending W1', await rpc('pending_ratings', W1.token, {}));
    check(r.status === 200 && keysOf(r.body) === 'as_of,items,ok' && r.body.items.length === 1 && keysOf(r.body.items[0]) === 'application_id,job_id,job_title,partner_label,rate_until,role,start_at' && r.body.items[0].role === 'worker', 'pending_ratings (worker): one slot, closed key set', r.body);
    r = await S('pending E', await rpc('pending_ratings', E.token, {}));
    check(r.body.items.length === 2 && r.body.items.every((i) => i.role === 'employer') && r.body.items.every((i) => !i.partner_label.includes(PH.W1)), 'pending_ratings (employer): the two Came workers, as first name and initial', r.body.items.map((i) => i.partner_label));
    r = await rpc('submit_rating', W1.token, { p_application_id: ap.W1, p_stars: 3, p_tag: 'paid_on_time' });
    check(isErr(r, 422, 'INVALID_TAG'), 'a tag with 3 stars: 422 INVALID_TAG', r);
    r = await rpc('submit_rating', W3.token, { p_application_id: ap.W3, p_stars: 4 });
    check(isErr(r, 409, 'NOT_RATEABLE'), 'a No-show cannot be rated: 409 NOT_RATEABLE', r);
    r = await rpc('submit_rating', W1.token, { p_application_id: ap.W1, p_stars: 5, p_tag: 'paid_on_time' });
    check(r.status === 200 && r.body.submitted === true, 'W1 rates the employer 5 stars with a tag', r);
    r = await S('get_ratings E before', await rpc('get_ratings', E.token, { p_role: 'employer' }));
    check(r.body.count === 0 && r.body.items.length === 0, 'nothing is visible to the employer before they rate back', r.body);
    r = await rpc('submit_rating', E.token, { p_application_id: ap.W1, p_stars: 4, p_tag: 'punctual' });
    check(r.status === 200, 'the employer rates W1 back: both revealed', r);
    psql('select app_private.refresh_dirty()', 'supabase_admin');
    r = await S('get_ratings E', await rpc('get_ratings', E.token, { p_role: 'employer' }));
    check(keysOf(r.body) === 'avg,count,items,ok,role' && r.body.count === 1 && r.body.avg === 5 && keysOf(r.body.items[0]) === 'month,stars,tag' && r.body.items[0].tag === 'paid_on_time' && /^\d{4}-\d{2}$/.test(r.body.items[0].month), 'the employer sees stars, tag and month only', r.body);
    r = await S('get_ratings W1', await rpc('get_ratings', W1.token, {}));
    check(r.body.count === 1 && r.body.avg === 4 && r.body.items[0].stars === 4, 'W1 sees the 4 stars given to them', r.body);
    r = await rpc('get_ratings', W1.token, { p_role: 'boss' });
    check(isErr(r, 422, 'INVALID_FILTER'), 'a bad role: 422', r);
    r = await rpc('get_job', W2.token, { p_job_id: jobId });
    check(r.status === 200 && r.body.employer_rating === 5 && r.body.employer_rating_count === 1, 'the revealed rating counts on the job detail (average 5, count 1)', { a: r.body.employer_rating, c: r.body.employer_rating_count });

    console.log('\n[a dispute]');
    r = await rpc('dispute_attendance', W3.token, { p_application_id: ap.W3, p_reason: 'because' });
    check(isErr(r, 422, 'INVALID_REASON'), 'a free-text reason: 422 INVALID_REASON', r);
    r = await rpc('dispute_attendance', W1.token, { p_application_id: ap.W3 });
    check(isErr(r, 404, 'NOT_FOUND'), 'another worker cannot dispute: 404', r);
    r = await S('dispute', await rpc('dispute_attendance', W3.token, { p_application_id: ap.W3, p_reason: 'there' }));
    check(r.status === 200 && r.body.disputed === true, 'W3 disputes with a fixed reason', r);
    r = await rpc('dispute_attendance', W3.token, { p_application_id: ap.W3 });
    check(isErr(r, 404, 'NOT_FOUND'), 'once per slot', r);
    r = await rpc('list_notifications', E.token, { p_limit: 50, p_space: 'employer' });
    check(r.body.items.some((i) => i.type === 'dispute_opened' && i.payload.application_id === ap.W3), 'the employer has an in-app row (the correction window is open)', r.body.items.map((i) => i.type));
    check(!r.text.includes(PH.W3) && !r.text.includes('Demo W3'), 'and it names no worker');
    r = await rpc('admin_list_disputes', W3.token, {});
    check(isErr(r, 403, 'FORBIDDEN'), 'a user cannot read the admin list: 403', r);
    r = await S('disputes', await rpc('admin_list_disputes', mod.token, {}));
    check(r.status === 200 && r.body.open_count >= 1 && r.body.items.some((i) => i.application_id === ap.W3 && i.reason_code === 'there' && i.status === 'open'), 'a moderator reads the queue', r.body.open_count);
    r = await rpc('admin_resolve_dispute', mod.token, { p_application_id: ap.W3, p_outcome: 'upheld' });
    check(isErr(r, 403, 'FORBIDDEN'), 'a moderator cannot decide: 403', r);
    r = await rpc('admin_resolve_dispute', admin.token, { p_application_id: ap.W3, p_outcome: 'maybe' });
    check(isErr(r, 422, 'INVALID_OUTCOME'), 'a bad outcome: 422', r);
    r = await S('resolve', await rpc('admin_resolve_dispute', admin.token, { p_application_id: ap.W3, p_outcome: 'upheld', p_note: 'checked' }));
    check(r.status === 200 && r.body.changed === true && r.body.outcome === 'upheld', 'the admin upholds it', r.body);
    r = await rpc('admin_resolve_dispute', admin.token, { p_application_id: ap.W3, p_outcome: 'upheld' });
    check(r.status === 200 && r.body.changed === false, 'the same decision again: unchanged', r.body);
    r = await rpc('admin_resolve_dispute', admin.token, { p_application_id: ap.W3, p_outcome: 'rejected' });
    check(isErr(r, 409, 'INVALID_STATE'), 'the other decision: 409', r);
    r = await S('my W3', await rpc('my_applications', W3.token, { p_bucket: 'done' }));
    const w3 = r.body.items.find((i) => i.application_id === ap.W3);
    check(w3 && w3.outcome === 'attended' && w3.dispute_state === 'upheld' && w3.can_rate === true && w3.paid_state === 'none', 'W3 is now marked present, can rate, and the paid question is open', w3);
    r = await rpc('list_notifications', W3.token, { p_limit: 50 });
    check(r.body.items.some((i) => i.type === 'dispute_resolved' && i.payload.kind === 'upheld') && r.body.items.some((i) => i.type === 'paid_prompt') && r.body.items.some((i) => i.type === 'rate_prompt'), 'W3 has the decision, the paid question and the rate prompt as rows');
    r = await S('anomalies', await rpc('admin_list_marking_anomalies', admin.token, {}));
    check(r.status === 200 && keysOf(r.body) === 'items,ok' && Array.isArray(r.body.items), 'the anomaly list answers', r.body);
    r = await rpc('admin_list_marking_anomalies', E.token, {});
    check(isErr(r, 403, 'FORBIDDEN'), 'a user cannot read it', r);

    console.log('\n[scan and registries]');
    check(scan.selfTest().length === 0, 'the scanner passes its self-test', scan.selfTest());
    check(scan.report().length === 0, 'no phone number and no address in any slice 6 response (' + scan.count() + ' bodies scanned)', scan.report());
    const ereg = JSON.parse(fs.readFileSync(path.join(__dirname, 'employer_surface.json'), 'utf8')), sreg = JSON.parse(fs.readFileSync(path.join(__dirname, 'seeker_surface.json'), 'utf8'));
    check(['paid_not_yet', 'pending_ratings', 'get_ratings', 'admin_list_disputes', 'admin_resolve_dispute', 'admin_list_marking_anomalies'].every((n) => ereg.rpcs[n] && sreg.rpcs[n]), 'the six new calls are in both surface registries');
  } catch (e) {
    failed++; failures.push('exception: ' + e.message); console.log('  FAIL exception ' + (e.stack || e.message));
  } finally {
    try { await removeUsers([...new Set([...created, ...oldIds()])]); } catch (e) { console.log('  (cleanup problem: ' + e.message + ')'); }
  }
  console.log('\n' + passed + ' passed, ' + failed + ' failed');
  if (failed) { console.log('FAILED: ' + failures.join(' | ')); process.exit(1); }
})();
