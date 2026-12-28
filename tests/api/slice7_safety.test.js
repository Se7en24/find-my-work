'use strict';
// Slice 7 round 1 API CONTRACT test over real HTTP: report, block, the admin queue and decision, ban / restore / suspend with a real sign-in and a real refresh token,
// the quiet answers, and a sentinel scan of every body.
//   node tests/api/slice7_safety.test.js   (part of npm run test:api)
// Needs the LOCAL stack running (refuses anything else). Test rows are removed at the start and the end.
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const { psql, rpc, http, newUser, onboard, removeUsers, assertLocal, PASS } = require('../../scripts/local/lib/local_tools.js');
const { createAdmin } = require('../../scripts/local/create_admin_user.js');
const { setGate } = require('./lib/gate.js');
const { makeScanner } = require('./lib/leak_scan.js');

const PH = { E: '919999906901', W1: '919999906902', W2: '919999906903', S: '919999906904' };
const SENT_ADDR = 'ZZ-SENTINEL-ADDR-7A';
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
const signIn = (phone) => http('POST', '/auth/v1/token?grant_type=password', { body: { phone, password: PASS } });

(async () => {
  assertLocal();
  console.log('API contract test (slice 7 round 1: report, block, ban)');
  setGate(psql, false);
  await removeUsers(oldIds());
  const created = [];
  try {
    const E = await newUser(PH.E), W1 = await newUser(PH.W1), W2 = await newUser(PH.W2), S = await newUser(PH.S);
    created.push(E.id, W1.id, W2.id, S.id);
    await onboard(E, 'E', { type: 'shop', name: 'Safety Shop', address: SENT_ADDR, lat: 9.595, lng: 76.53 });
    psql(`select app_private.set_employer_verified('${E.id}', false, null)`);
    for (const [w, l] of [[W1, 'W1'], [W2, 'W2'], [S, 'S']]) await onboard(w, l, { areaId: 1 });
    const admin = await createAdmin({ email: 'slice7-admin@local.test' }), mod = await createAdmin({ email: 'slice7-mod@local.test', role: 'moderator' });
    created.push(admin.id, mod.id);
    for (const [l, p] of Object.entries(PH)) scan.addSentinel('phone ' + l, p);
    scan.addSentinel('address', SENT_ADDR);
    const X = async (label, r) => { scan.scan(label, r.text); return r; };
    const mkJob = (title, day) => rpc('post_job', E.token, { p_job: { title, description: 'Help in the shop.', category_slug: 'shop_assistant', pay_type: 'per_day', pay_min_inr: 800,
      start_at: iso(day * D), end_at: iso(day * D + 8 * H), site_kind: 'business_premises', needed_count: 2, backup_count: 2, use_profile_place: true }, p_client_request_id: crypto.randomUUID() });

    console.log('\n[config flags]');
    let r = await rpc('get_public_config', W1.token, {});
    check(r.status === 200 && r.body.features.reports === true && r.body.features.blocks === true, 'get_public_config.features: reports and blocks are on', r.body.features);

    console.log('\n[report]');
    const j1 = (await mkJob('Safety one', 3)).body.job_id, j2 = (await mkJob('Safety two', 4)).body.job_id;
    r = await rpc('apply_to_job', W1.token, { p_job_id: j1 }); const a1 = r.body.application_id;
    await rpc('decide_application', E.token, { p_application_id: a1, p_decision: 'accept' });
    r = await rpc('apply_to_job', W2.token, { p_job_id: j1 }); const a2 = r.body.application_id;
    check(a1 && a2, 'fixture: W1 confirmed, W2 waiting');
    r = await X('report', await rpc('report_content', W1.token, { p_target_type: 'job', p_target_id: j1, p_reason: 'scam', p_details: 'Call +91 98765 43210 or 9876543210 now' }));
    check(r.status === 200 && JSON.stringify(r.body) === '{"ok":true}', 'report_content: {ok:true}', r.body);
    check(psql(`select details from public.reports where target_job_id = '${j1}'`).trim() === 'Call or now', 'the phone numbers in the note are removed on the server');
    const same = JSON.stringify((await rpc('report_content', S.token, { p_target_type: 'job', p_target_id: crypto.randomUUID(), p_reason: 'scam' })).body);
    check(same === '{"ok":true}' && JSON.stringify((await rpc('report_content', W1.token, { p_target_type: 'job', p_target_id: j1, p_reason: 'scam' })).body) === same, 'a missing id, a repeat and a real report all answer the same');
    r = await rpc('report_content', W1.token, { p_target_type: 'job', p_target_id: j1, p_reason: 'fake_job' });
    check(isErr(r, 422, 'INVALID_REASON'), 'a reason outside the six: 422 INVALID_REASON', r);
    r = await rpc('report_content', W1.token, { p_target_type: 'user', p_target_id: E.id, p_reason: 'underage' });
    check(r.status === 200, 'a person can be reported by someone who booked with them');
    r = await rpc('report_content', null, { p_target_type: 'user', p_target_id: E.id, p_reason: 'other' });
    check(r.status === 401 || r.status === 403, 'no sign-in: refused', r.status);

    console.log('\n[admin queue]');
    r = await rpc('admin_list_reports', W1.token, {});
    check(isErr(r, 403, 'FORBIDDEN'), 'a user cannot read it: 403', r);
    r = await X('queue', await rpc('admin_list_reports', mod.token, {}));
    check(r.status === 200 && r.body.items[0].reason === 'underage' && r.body.items[0].underage === true && r.body.underage_open >= 1, 'Under 18 comes first', r.body.items.map((i) => i.reason));
    check(r.body.items.every((i) => /^r[0-9a-f]{8}$/.test(i.reporter_ref)) && !r.text.includes(W1.id), 'reporters are masked');
    const rep = r.body.items.find((i) => i.reason === 'scam_or_fee');
    r = await rpc('admin_resolve_report', mod.token, { p_report_id: rep.report_id, p_outcome: 'dismissed', p_note_code: 'not_enough_info' });
    check(r.status === 200 && r.body.changed === true, 'a moderator decides a report', r.body);
    r = await rpc('list_notifications', W1.token, { p_limit: 20 });
    check(r.body.items.some((i) => i.type === 'report_outcome' && i.payload.kind === 'reviewed'), 'the reporter has a row "we looked at it" (and never the outcome)');
    check(!r.text.includes('dismissed') && !r.text.includes('actioned'), 'no outcome word in it');

    console.log('\n[block]');
    r = await rpc('block_user', S.token, { p_user_id: E.id });
    check(isErr(r, 404, 'NOT_FOUND'), 'blocking someone you share nothing with: 404 NOT_FOUND', r);
    r = await X('block', await rpc('block_user', W1.token, { p_user_id: E.id }));
    check(r.status === 200 && r.body.changed === true && r.body.cancelled === 1, 'W1 blocks the employer: the booking ends', r.body);
    r = await rpc('get_job', W1.token, { p_job_id: j2 });
    const miss = await rpc('get_job', W1.token, { p_job_id: crypto.randomUUID() });
    check(r.status === 404 && JSON.stringify(r.body) === JSON.stringify(miss.body), 'a blocked employer job answers exactly like a job that does not exist', r.body);
    r = await rpc('get_contact', W1.token, { p_application_id: a1 });
    const miss2 = await rpc('get_contact', W1.token, { p_application_id: crypto.randomUUID() });
    check(isErr(r, 403, 'NOT_ACCEPTED') && miss2.status === 404, 'contact: the answer of an ended application (NOT_ACCEPTED), not NOT_FOUND', r.body);
    r = await X('list_blocks', await rpc('list_blocks', W1.token, {}));
    check(keysOf(r.body) === 'items,ok' && r.body.items.length === 1 && keysOf(r.body.items[0]) === 'blocked_at,name,role,user_id' && r.body.items[0].role === 'employer', 'list_blocks', r.body);
    r = await rpc('list_notifications', E.token, { p_limit: 50 });
    check(!r.text.toLowerCase().includes('block'), 'the employer sees no word "block" anywhere');
    r = await rpc('unblock_user', W1.token, { p_user_id: E.id });
    check(r.status === 200 && r.body.changed === true, 'unblock');
    r = await rpc('get_job', W1.token, { p_job_id: j2 });
    check(r.status === 200, 'the job is visible again');

    console.log('\n[an employer blocking a confirmed worker pays the normal tier]');
    const j3 = (await rpc('post_job', E.token, { p_job: { title: 'Safety soon', description: 'Help in the shop.', category_slug: 'shop_assistant', pay_type: 'per_day', pay_min_inr: 800,
      start_at: iso(5 * H), end_at: iso(9 * H), site_kind: 'business_premises', needed_count: 1, backup_count: 0, use_profile_place: true }, p_client_request_id: crypto.randomUUID() })).body.job_id;
    r = await rpc('apply_to_job', S.token, { p_job_id: j3 }); const a3 = r.body.application_id;
    r = await rpc('decide_application', E.token, { p_application_id: a3, p_decision: 'accept' });
    check(r.status === 200 && r.body.outcome === 'confirmed', 'fixture: S confirmed on a job that starts in 5 hours', r.body);
    r = await X('block S', await rpc('block_user', E.token, { p_user_id: S.id }));
    check(r.status === 200 && r.body.changed === true && r.body.cancelled === 1, 'the employer blocks S: instant', r.body);
    r = await X('comp S', await rpc('my_compensation', S.token, {}));
    check(r.status === 200 && r.body.worker.items.some((i) => i.application_id === a3 && i.amount_inr > 0 && i.state === 'owed'), 'S is owed the normal compensation', r.body.worker && r.body.worker.items);
    r = await rpc('get_contact', S.token, { p_application_id: a3 });
    check(r.status === 200 && r.body.via === 'compensation', 'S keeps the employer number while the money is unsettled', r.body);
    r = await rpc('list_notifications', S.token, { p_limit: 50 });
    check(r.body.items.some((i) => i.type === 'job_cancelled' && i.amount_inr > 0) && !r.text.toLowerCase().includes('block'), 'S sees the ordinary cancel with the amount, never the word block');
    r = await http('GET', '/rest/v1/reports?select=status', { token: W1.token });
    check(r.status === 401 || r.status === 403 || (r.body && r.body.code === '42501'), 'a reporter cannot read the status of a report', r.status);

    console.log('\n[ban, sign-in, restore, suspend]');
    const before = await signIn(PH.W2);
    check(before.status === 200 && before.body.refresh_token, 'fixture: W2 signs in and has a refresh token');
    r = await rpc('admin_user_action', mod.token, { p_user_id: W2.id, p_action: 'ban', p_reason_code: 'abuse' });
    check(isErr(r, 403, 'FORBIDDEN'), 'a moderator cannot ban: 403', r);
    r = await rpc('admin_user_action', admin.token, { p_user_id: W2.id, p_action: 'ban' });
    check(isErr(r, 422, 'INVALID_REASON'), 'a ban needs a reason code: 422', r);
    r = await X('ban', await rpc('admin_user_action', admin.token, { p_user_id: W2.id, p_action: 'ban', p_reason_code: 'abuse' }));
    check(r.status === 200 && r.body.changed === true && r.body.action === 'ban', 'the admin bans W2', r.body);
    r = await rpc('list_notifications', before.body.access_token, { p_limit: 5 });
    check(isErr(r, 403, 'ACCOUNT_INACTIVE'), 'the old access token is useless at once: 403 ACCOUNT_INACTIVE', r);
    r = await http('POST', '/auth/v1/token?grant_type=refresh_token', { body: { refresh_token: before.body.refresh_token } });
    check(r.status >= 400, 'the refresh token no longer works', r.status);
    r = await signIn(PH.W2);
    check(r.status >= 400, 'a new sign-in is refused', r.status);
    check(psql(`select count(*) from app_private.identity_flags where kind = 'ban' and phone_hmac = app_private.phone_hmac('+${PH.W2}')`).trim() === '1', 'the number is remembered (keyed hash, for ever)');
    r = await X('restore', await rpc('admin_user_action', admin.token, { p_user_id: W2.id, p_action: 'restore' }));
    check(r.status === 200 && r.body.changed === true, 'restore', r.body);
    r = await signIn(PH.W2);
    check(r.status === 200, 'W2 can sign in again', r.status);
    r = await rpc('admin_user_action', admin.token, { p_user_id: W2.id, p_action: 'suspend', p_reason_code: 'abuse', p_days: 31 });
    check(isErr(r, 422, 'INVALID_DAYS'), '31 days: 422 INVALID_DAYS', r);
    r = await rpc('admin_user_action', admin.token, { p_user_id: W2.id, p_action: 'suspend', p_reason_code: 'abuse', p_days: 2 });
    check(r.status === 200 && typeof r.body.suspended_until === 'string', 'suspend 2 days', r.body);
    r = await signIn(PH.W2);
    check(r.status >= 400, 'a suspended user cannot sign in', r.status);
    r = await rpc('admin_user_action', admin.token, { p_user_id: mod.id, p_action: 'ban', p_reason_code: 'abuse' });
    check(isErr(r, 409, 'INVALID_STATE', 'admin'), 'never on an admin: 409', r);
    r = await rpc('admin_user_action', admin.token, { p_user_id: E.id, p_action: 'ban', p_reason_code: 'scam' });
    check(r.status === 200 && r.body.cancelled_jobs === 3, 'banning the employer ends their three future jobs', r.body);
    r = await rpc('nearby_jobs', S.token, { p_radius_m: 50000, p_limit: 50 });
    check(r.status === 200 && !r.body.some((x) => x.title.startsWith('Safety')), 'their jobs are out of the feed');

    console.log('\n[scan and registries]');
    check(scan.selfTest().length === 0, 'the scanner passes its self-test', scan.selfTest());
    check(scan.report().length === 0, 'no phone and no address in any answer (' + scan.count() + ' bodies scanned)', scan.report());
    const ereg = JSON.parse(fs.readFileSync(path.join(__dirname, 'employer_surface.json'), 'utf8')), sreg = JSON.parse(fs.readFileSync(path.join(__dirname, 'seeker_surface.json'), 'utf8'));
    check(['report_content', 'block_user', 'unblock_user', 'list_blocks', 'admin_list_reports', 'admin_resolve_report', 'admin_user_action'].every((n) => ereg.rpcs[n] && sreg.rpcs[n]), 'the seven calls are in both surface registries');
  } catch (e) {
    failed++; failures.push('exception: ' + e.message); console.log('  FAIL exception ' + (e.stack || e.message));
  } finally {
    try { await removeUsers([...new Set([...created, ...oldIds()])]); } catch (e) { console.log('  (cleanup problem: ' + e.message + ')'); }
    try { psql(`delete from app_private.identity_flags where kind = 'ban' and phone_hmac = app_private.phone_hmac('+${PH.W2}')`, 'supabase_admin'); } catch (e) { /* ignore */ }
    try { psql(`delete from app_private.identity_flags where kind = 'ban' and phone_hmac = app_private.phone_hmac('+${PH.E}')`, 'supabase_admin'); } catch (e) { /* ignore */ }
  }
  console.log('\n' + passed + ' passed, ' + failed + ' failed');
  if (failed) { console.log('FAILED: ' + failures.join(' | ')); process.exit(1); }
})();
