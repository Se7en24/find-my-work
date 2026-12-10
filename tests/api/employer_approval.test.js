'use strict';
// D30 API CONTRACT test over real HTTP: the approval gate (waiting, approved, re-check, rejected), the admin approval calls, the hiring pause and was_booked.
//   node tests/api/employer_approval.test.js   (part of npm run test:api)
// Needs the LOCAL stack running (refuses anything else). Test rows are removed at the start and the end; the gate setting is put back on exit.
const fs = require('node:fs');
const path = require('node:path');
const { psql, rpc, newUser, onboard, removeUsers, assertLocal } = require('../../scripts/local/lib/local_tools.js');
const { createAdmin } = require('../../scripts/local/create_admin_user.js');
const { setGate } = require('./lib/gate.js');

const PH = { E: '919999906501', R: '919999906502', W1: '919999906503', W2: '919999906504', S: '919999906505' };
const SENT_ADDR = 'ZZ-SENTINEL-ADDR-22';
const H = 3600e3, D = 24 * H;
const iso = (ms) => new Date(Date.now() + ms).toISOString();
let passed = 0, failed = 0; const failures = [];
function check(cond, label, detail) {
  if (cond) { passed++; console.log('  ok   ' + label); } else { failed++; failures.push(label); console.log('  FAIL ' + label + (detail !== undefined ? '\n         got: ' + JSON.stringify(detail) : '')); }
}
const isErr = (r, status, message, hint) => r.status === status && r.body && r.body.message === message && (hint === undefined || r.body.hint === hint);
const keysOf = (o) => Object.keys(o || {}).sort().join();
const job = (over) => ({ title: 'Shop helper', description: 'Help in the shop.', category_slug: 'shop_assistant', pay_type: 'per_day', pay_min_inr: 800,
  start_at: iso(3 * D), end_at: iso(3 * D + 8 * H), site_kind: 'business_premises', needed_count: 1, backup_count: 1, use_profile_place: true, ...over });
const post = (u, over) => rpc('post_job', u.token, { p_job: job(over), p_client_request_id: crypto.randomUUID() });
const oldIds = () => { const o = psql(`select id from auth.users where phone = any(array[${Object.values(PH).map((p) => `'${p}'`).join(',')}])`).trim(); return o ? o.split(/\r?\n/) : []; };

(async () => {
  assertLocal();
  console.log('API contract test (D30 employer approval)');
  setGate(psql, true);
  await removeUsers(oldIds());
  const created = [];
  try {
    const E = await newUser(PH.E), R = await newUser(PH.R), W1 = await newUser(PH.W1), W2 = await newUser(PH.W2);
    created.push(E.id, R.id, W1.id, W2.id);
    await onboard(E, 'E', { type: 'shop', name: 'Approval Shop', address: SENT_ADDR, lat: 9.595, lng: 76.53 });
    await onboard(R, 'R', { type: 'household', name: 'Approval Home', address: 'Behind the temple', lat: 9.57, lng: 76.55 });
    await onboard(W1, 'W1', { areaId: 1 }); await onboard(W2, 'W2', { areaId: 1 });
    const admin = await createAdmin({ email: 'approval-admin@local.test' });
    created.push(admin.id);
    const A = admin.token;

    console.log('\n[waiting]');
    let r = await rpc('get_public_config', E.token);
    check(r.status === 200 && keysOf(r.body.approval) === 'close,days,open,required,team_phone' && r.body.approval.required === true, 'get_public_config.approval', r.body && r.body.approval);
    r = await rpc('get_me', E.token);
    const a0 = r.body.employer.approval;
    check(keysOf(a0) === 'call_attempts,can_post,can_resubmit,due_at,hiring_paused,last_call_attempt_at,reason_code,required,state,submitted_at' && a0.state === 'waiting' && a0.can_post === false && a0.due_at, 'get_me.employer.approval: waiting', a0);
    check(!r.text.includes(SENT_ADDR), 'get_me carries no address', r.text);
    r = await post(E);
    check(isErr(r, 403, 'EMPLOYER_NOT_APPROVED', 'waiting') && r.body.code === 'PT403', 'post_job: HTTP 403 EMPLOYER_NOT_APPROVED, hint waiting', r);

    console.log('\n[admin approval]');
    r = await rpc('admin_list_employers_to_verify', A, { p_limit: 100 });
    const item = r.body.items.find((i) => i.employer_id === E.id);
    check(item && item.kind === 'new' && item.approval_state === 'waiting' && Number.isInteger(item.details_version) && !r.text.includes(SENT_ADDR), 'queue item: new, versioned, no address', item);
    r = await rpc('admin_log_call_attempt', A, { p_employer_id: E.id });
    check(r.status === 200 && r.body.call_attempts === 1, 'log a missed call', r);
    r = await rpc('admin_get_employer_review', W1.token, { p_employer_id: E.id });
    check(isErr(r, 403, 'FORBIDDEN') && !r.text.includes(SENT_ADDR), 'a user cannot open the review page', r);
    r = await rpc('admin_get_employer_review', A, { p_employer_id: E.id });
    check(r.status === 200 && r.body.current.address_text === SENT_ADDR && typeof r.body.current.lat === 'number' && r.body.pending === null, 'the review page shows address and pin', r.body);
    r = await rpc('admin_approve_employer', A, { p_employer_id: E.id, p_details_version: item.details_version + 7 });
    check(isErr(r, 409, 'STALE_DETAILS'), 'a stale version is refused', r);
    r = await rpc('admin_approve_employer', A, { p_employer_id: E.id, p_details_version: item.details_version });
    check(r.status === 200 && r.body.approval_state === 'approved' && r.body.changed === true, 'approve', r);
    r = await rpc('get_me', E.token);
    check(r.body.employer.approval.can_post === true && r.body.employer.tier === 'new' && r.body.employer.verification_level === 'phone' && r.body.employer.next_post_reviewed === false, 'approved, still a new employer, no first-job check', r.body.employer);
    r = await post(E);
    const jobId = r.body && r.body.job_id;
    check(r.status === 200 && r.body.moderation === 'clear' && r.body.location_exposure === 'approx', 'the first post is live, approximate pin', r);

    console.log('\n[re-check]');
    r = await rpc('upsert_employer_profile', E.token, { p_business_name: 'Renamed Shop', p_business_type: 'shop', p_address_text: SENT_ADDR, p_lat: 9.595, p_lng: 76.53, p_area_id: null });
    check(r.status === 200 && keysOf(r.body) === 'approval_state,changed_fields,ok,staged' && r.body.staged === true && r.body.approval_state === 'recheck' && JSON.stringify(r.body.changed_fields) === '["name"]', 'a name change is staged', r.body);
    r = await rpc('get_my_hiring_details', E.token);
    check(r.body.current.business_name === 'Approval Shop' && r.body.pending.business_name === 'Renamed Shop' && r.body.current.address_text === SENT_ADDR, 'the owner sees current and pending', r.body);
    r = await rpc('get_job', W1.token, { p_job_id: jobId });
    check(r.status === 200 && r.body.employer_name === 'Approval Shop' && !r.text.includes('Renamed') && !r.text.includes(SENT_ADDR), 'workers see the old name', r.body);
    r = await post(E);
    check(isErr(r, 403, 'EMPLOYER_NOT_APPROVED', 'recheck'), 'no new post during the re-check', r);
    r = await rpc('apply_to_job', W1.token, { p_job_id: jobId });
    const app1 = r.body.application_id;
    r = await rpc('decide_application', E.token, { p_application_id: app1, p_decision: 'accept' });
    check(r.status === 200 && r.body.outcome === 'confirmed', 'accepting still works', r);
    r = await rpc('admin_reject_employer', A, { p_employer_id: E.id, p_reason_code: 'wrong_details' });
    check(r.status === 200 && r.body.approval_state === 'recheck_rejected', 'the change is refused', r);
    r = await rpc('withdraw_employer_change', E.token);
    check(r.status === 200 && r.body.approval_state === 'approved' && r.body.changed === true, 'use my old details', r);

    console.log('\n[rejected]');
    r = await rpc('admin_reject_employer', A, { p_employer_id: R.id, p_reason_code: 'duplicate_account' });
    check(r.status === 200 && r.body.approval_state === 'rejected', 'reject', r);
    r = await rpc('get_me', R.token);
    check(r.body.employer.approval.reason_code === 'duplicate_account' && r.body.employer.approval.can_resubmit === false, 'final reason: no send again', r.body.employer.approval);
    r = await rpc('request_employer_review', R.token);
    check(isErr(r, 403, 'REVIEW_NOT_ALLOWED'), 'HTTP 403 REVIEW_NOT_ALLOWED', r);

    console.log('\n[hiring pause]');
    r = await rpc('admin_reveal_phone', A, { p_employer_id: E.id, p_purpose: 'follow_up', p_reason_code: 'complaint' });
    check(r.status === 200 && r.body.phone === '+' + PH.E, 'follow-up reveal of an approved employer', r.status);
    r = await rpc('admin_set_hiring_pause', A, { p_employer_id: E.id, p_paused: true, p_reason_code: 'complaint' });
    check(r.status === 200 && r.body.hiring_paused === true && r.body.confirmed_workers === 1 && r.body.live_jobs === 1, 'pause', r.body);
    r = await post(E);
    check(isErr(r, 403, 'HIRING_PAUSED'), 'HTTP 403 HIRING_PAUSED', r);
    r = await rpc('apply_to_job', W2.token, { p_job_id: jobId });
    check(isErr(r, 404, 'JOB_NOT_FOUND'), 'no new application', r);
    psql(`update public.applications set confirmed_at = now() where id = '${app1}'`);
    r = await rpc('get_contact', W1.token, { p_application_id: app1 });
    check(r.status === 200, 'the confirmed worker keeps contact', r.status);
    r = await rpc('admin_set_hiring_pause', A, { p_employer_id: E.id, p_paused: false });
    check(r.status === 200 && r.body.hiring_paused === false, 'unpause', r.body);

    console.log('\n[was_booked]');
    r = await rpc('apply_to_job', W2.token, { p_job_id: jobId });
    r = await rpc('decide_application', E.token, { p_application_id: r.body.application_id, p_decision: 'accept' });
    check(r.body.outcome === 'backup', 'the second worker is standby', r.body);
    r = await rpc('cancel_job', E.token, { p_job_id: jobId, p_reason_code: 'no_longer_needed' });
    check(r.status === 200 && r.body.tier === 0, 'cancel 3 days ahead: nothing owed', r);
    const card = async (u) => (await rpc('my_applications', u.token, { p_bucket: 'closed' })).body.items[0];
    check((await card(W1)).was_booked === true && (await card(W2)).was_booked === false, 'was_booked: true for the booked worker, false for the standby');

    console.log('\n[ADMIN_RUNBOOK section 10 snippets through psql]');
    const md = fs.readFileSync(path.join(__dirname, '..', '..', 'docs', 'ADMIN_RUNBOOK.md'), 'utf8');
    const snip = (name) => { const m = md.match(new RegExp('```sql\\r?\\n-- @snippet ' + name + '\\r?\\n([\\s\\S]*?)```')); if (!m) throw new Error('snippet ' + name + ' not found'); return m[1]; };
    const S = await newUser(PH.S); created.push(S.id);
    await onboard(S, 'S', { type: 'shop', name: 'Runbook Shop', address: 'Canal Road', lat: 9.598, lng: 76.532 });
    const run = (name, version) => psql(snip(name).split('<ADMIN_ID>').join(admin.id).split('<EMPLOYER_ID>').join(S.id).split('<VERSION>').join(String(version)));
    let out = run('RV'); const version = (out.match(/"details_version": ([0-9]+)/) || [])[1];
    check(version !== undefined && out.includes('Canal Road'), 'RV runs: the review with a version', out.slice(0, 200));
    out = run('CA'); check(/"call_attempts": 1/.test(out), 'CA runs', out);
    out = run('AP', version); check(/"approval_state": "approved"/.test(out), 'AP runs', out);
    out = run('FU'); check(out.includes('"phone": "+' + PH.S + '"'), 'FU runs');
    out = run('HP'); check(/"hiring_paused": true/.test(out), 'HP runs', out);
    out = run('HU'); check(/"hiring_paused": false/.test(out), 'HU runs', out);
  } catch (e) {
    failed++; failures.push('crashed: ' + e.message); console.log('  FAIL crashed: ' + e.stack);
  } finally {
    await removeUsers(created);
  }
  console.log(`\n${passed} passed, ${failed} failed`);
  if (failed) { console.log('FAILED: ' + failures.join(' | ')); process.exit(1); }
})();
