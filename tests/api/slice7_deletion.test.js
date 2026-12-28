'use strict';
// Slice 7 round 2 API CONTRACT test over real HTTP: delete my account with a REAL phone-code sign-in (local test OTP phone), the refused password session, the dead refresh token,
// Keep my account, the purge, the help line, and the person ids (employer_id, worker_id) on the three reads, with a leak check.
//   node tests/api/slice7_deletion.test.js   (part of npm run test:api). Needs the LOCAL stack running (refuses anything else).
const crypto = require('node:crypto');
const { psql, rpc, http, newUser, onboard, removeUsers, assertLocal, PASS } = require('../../scripts/local/lib/local_tools.js');
const { createAdmin } = require('../../scripts/local/create_admin_user.js');
const { setGate } = require('./lib/gate.js');

const PH = { E: '919999906911', W: '919999900034', S: '919999900035', X: '919999906914' };      // W and S are local test OTP numbers (supabase/local/config.local.toml)
const H = 3600e3, D = 24 * H; const iso = (ms) => new Date(Date.now() + ms).toISOString();
let passed = 0, failed = 0; const failures = [];
function check(cond, label, detail) {
  if (cond) { passed++; console.log('  ok   ' + label); } else { failed++; failures.push(label); console.log('  FAIL ' + label + (detail !== undefined ? '\n         got: ' + JSON.stringify(detail) : '')); }
}
const isErr = (r, status, message, hint) => r.status === status && r.body && r.body.message === message && (hint === undefined || r.body.hint === hint);
const oldIds = () => { const o = psql(`select id from auth.users where phone = any(array[${Object.values(PH).map((p) => `'${p}'`).join(',')}])`).trim(); return o ? o.split(/\r?\n/) : []; };
async function otpSignIn(phone) {
  let r;
  for (let i = 0; i < 8; i++) {                        // GoTrue rate-limits a second code request for the same phone for a few seconds
    r = await http('POST', '/auth/v1/otp', { body: { phone: '+' + phone } });
    if (r.status !== 429) break;
    await new Promise((res) => setTimeout(res, 5000));
  }
  if (r.status !== 200) throw new Error('otp request ' + r.status + ' ' + r.text);
  r = await http('POST', '/auth/v1/verify', { body: { type: 'sms', phone: '+' + phone, token: '123456' } });
  if (r.status !== 200) throw new Error('otp verify ' + r.status + ' ' + r.text);
  return { token: r.body.access_token, refresh: r.body.refresh_token };
}

(async () => {
  assertLocal();
  console.log('API contract test (slice 7 round 2: delete account, purge, person ids)');
  setGate(psql, false);
  await removeUsers(oldIds());
  const created = [];
  try {
    const E = await newUser(PH.E), W = await newUser(PH.W), S = await newUser(PH.S), X = await newUser(PH.X);
    created.push(E.id, W.id, S.id, X.id);
    await onboard(E, 'E', { type: 'shop', name: 'Deletion Shop', address: 'ZZ-ADDR-DEL', lat: 9.595, lng: 76.53 });
    psql(`select app_private.set_employer_verified('${E.id}', false, null)`);
    for (const [w, l] of [[W, 'W'], [S, 'S'], [X, 'X']]) await onboard(w, l, { areaId: 1 });
    const admin = await createAdmin({ email: 'slice7r2-admin@local.test' }); created.push(admin.id);

    console.log('\n[help line]');
    let r = await rpc('get_public_config', W.token, {});
    check(r.status === 200 && r.body.safety_help.lines.map((l) => l.number).sort().join() === '1098,112,181,1930', 'get_public_config.safety_help.lines: 112, 181, 1098, 1930', r.body.safety_help);

    console.log('\n[person ids]');
    r = await rpc('post_job', E.token, { p_job: { title: 'Ids job', description: 'Help in the shop.', category_slug: 'shop_assistant', pay_type: 'per_day', pay_min_inr: 800,
      start_at: iso(3 * D), end_at: iso(3 * D + 8 * H), site_kind: 'business_premises', needed_count: 2, backup_count: 1, use_profile_place: true }, p_client_request_id: crypto.randomUUID() });
    const job = r.body.job_id; check(!!job, 'fixture: a job is posted', r.body);
    r = await rpc('get_job', S.token, { p_job_id: job });
    check(r.status === 200 && r.body.employer_id === null, 'get_job: employer_id is null for a worker with no application', r.body && r.body.employer_id);
    const feed = await rpc('nearby_jobs', S.token, { p_lat: 9.595, p_lng: 76.53 });
    check(feed.status === 200 && !feed.text.includes('employer_id') && !feed.text.includes(E.id), 'the feed never carries a person id');
    r = await rpc('apply_to_job', W.token, { p_job_id: job }); const app = r.body.application_id;
    r = await rpc('get_job', W.token, { p_job_id: job });
    check(r.body.employer_id === E.id, 'get_job: employer_id after applying is the real profile id', r.body.employer_id);
    r = await rpc('my_applications', W.token, {});
    check(r.body.items[0].employer_id === E.id, 'my_applications: items[].employer_id', r.body.items[0]);
    r = await rpc('list_applicants', E.token, { p_job_id: job });
    check(r.body.items[0].worker_id === W.id && !r.text.includes(PH.W), 'list_applicants: items[].worker_id, still no phone', r.body.items[0]);
    const sBodies = JSON.stringify([(await rpc('get_job', S.token, { p_job_id: job })).body, (await rpc('my_applications', S.token, {})).body, feed.body, (await rpc('get_me', S.token, {})).body]);
    check(!sBodies.includes(E.id) && !sBodies.includes(W.id), 'leak test: a user with no application never sees either id in any of their reads');
    r = await rpc('list_applicants', X.token, { p_job_id: job });
    check(r.status === 404, 'list_applicants for a job that is not yours: 404 and no id', r.status);
    r = await rpc('report_content', W.token, { p_target_type: 'user', p_target_id: E.id, p_reason: 'other' });
    check(r.status === 200 && r.body.ok === true, 'the id works with report_content');
    r = await rpc('get_block_preview', E.token, { p_user_id: W.id });
    check(r.status === 200 && r.body.items.length === 1 && r.body.items[0].as === 'employer' && typeof r.body.items[0].tier === 'number' && r.body.already_blocked === false, 'get_block_preview (employer): the booking, tier and compensation before the confirm', r.body);
    r = await rpc('get_block_preview', W.token, { p_user_id: E.id });
    check(r.status === 200 && r.body.items[0].as === 'worker' && ['none', 'early', 'late'].includes(r.body.items[0].effect), 'get_block_preview (worker): effect none, early or late', r.body);
    r = await rpc('get_block_preview', S.token, { p_user_id: E.id });
    check(isErr(r, 404, 'NOT_FOUND'), 'get_block_preview for a stranger: 404 NOT_FOUND', r);
    r = await rpc('block_user', E.token, { p_user_id: W.id });
    check(r.status === 200 && r.body.changed === true, 'the id works with block_user');
    r = await rpc('get_job', W.token, { p_job_id: job });
    check(r.status === 200 && r.body.employer_id === E.id && r.body.job_status === 'cancelled' || r.status === 404, 'after a block the blocked worker is answered like any ended application (L-1)', r.body);
    r = await rpc('list_applicants', E.token, { p_job_id: job });
    check(!r.text.includes(W.id), 'and the blocker no longer lists them');
    await rpc('unblock_user', E.token, { p_user_id: W.id });

    console.log('\n[delete my account: the fresh code]');
    const J2 = (await rpc('post_job', E.token, { p_job: { title: 'Ids job two', description: 'Help.', category_slug: 'shop_assistant', pay_type: 'per_day', pay_min_inr: 800,
      start_at: iso(5 * D), end_at: iso(5 * D + 8 * H), site_kind: 'business_premises', needed_count: 1, backup_count: 0, use_profile_place: true }, p_client_request_id: crypto.randomUUID() })).body.job_id;
    const a2 = (await rpc('apply_to_job', S.token, { p_job_id: J2 })).body.application_id;
    await rpc('decide_application', E.token, { p_application_id: a2, p_decision: 'accept' });
    r = await rpc('get_deletion_preview', S.token, {});
    check(r.status === 200 && r.body.worker_bookings.length === 1 && r.body.worker_bookings[0].cancel_effect === 'none' && r.body.blocked_by_compensation === false, 'preview lists the booking and what cancelling costs', r.body);
    r = await rpc('request_account_deletion', S.token, {});
    check(isErr(r, 403, 'REAUTH_REQUIRED', 'otp'), 'a password session cannot delete: 403 REAUTH_REQUIRED hint otp', r);
    check(psql(`select account_status from public.profiles where id = '${S.id}'`).trim() === 'active', 'nothing changed');
    const fresh = await otpSignIn(PH.S);
    r = await rpc('request_account_deletion', fresh.token, {});
    check(r.status === 200 && r.body.status === 'pending_deletion' && r.body.changed === true, 'with a real phone code the request is accepted', r.body);
    check(psql(`select status from public.applications where id = '${a2}'`).trim() === 'withdrawn', 'the booking is withdrawn');
    check(Date.parse(r.body.purge_at) - Date.now() > 6.9 * D && Date.parse(r.body.purge_at) - Date.now() < 7.1 * D, 'the answer carries the purge date, 7 days out');
    r = await rpc('request_account_deletion', fresh.token, {});
    check(r.status === 200 && r.body.changed === false, 'asking again is idempotent');
    let t = await http('POST', '/auth/v1/token?grant_type=refresh_token', { body: { refresh_token: fresh.refresh } });
    check(t.status >= 400 && t.status < 500, 'the refresh token no longer works (sessions are gone)', t.status);
    r = await rpc('get_deletion_preview', fresh.token, {});
    check(isErr(r, 403, 'ACCOUNT_INACTIVE'), 'the access token still in hand is stopped by the status gate', r);
    r = await rpc('get_me', fresh.token, {});
    check(r.status === 200, 'get_me still answers');
    r = await rpc('get_deletion_status', fresh.token, {});
    check(r.status === 200 && r.body.status === 'pending_deletion', 'get_deletion_status answers the grace screen');

    console.log('\n[keep my account]');
    const back = await http('POST', '/auth/v1/token?grant_type=password', { body: { phone: PH.S, password: PASS } });
    check(back.status === 200, 'during the grace they can still sign in', back.status);
    r = await rpc('cancel_account_deletion', back.body.access_token, {});
    check(r.status === 200 && r.body.status === 'active', 'Keep my account: active again', r.body);
    check(psql(`select status from public.applications where id = '${a2}'`).trim() === 'withdrawn', 'the cancelled booking stays cancelled');

    console.log('\n[the purge]');
    const again = await otpSignIn(PH.S);
    r = await rpc('request_account_deletion', again.token, {});
    check(r.status === 200, 'deleted again with a fresh code');
    psql(`update public.profiles set deletion_requested_at = now() - interval '8 days' where id = '${S.id}'`);
    psql(`select app_private.run_account_purge()`);
    check(psql(`select account_status || '/' || display_name from public.profiles where id = '${S.id}'`).trim() === 'deleted/Former user', 'the profile is a tombstone named Former user');
    check(psql(`select count(*) from auth.users where id = '${S.id}'`).trim() === '0', 'the auth user is gone');
    const dead = await http('POST', '/auth/v1/token?grant_type=password', { body: { phone: PH.S, password: PASS } });
    check(dead.status >= 400, 'the account cannot sign in any more', dead.status);
    check(psql(`select count(*) from app_private.audit_log where target_id = '${S.id}' and details::text ~ '9199999'`).trim() === '0', 'no phone in the audit trail');

    console.log('\n[a user_metadata role changes nothing]');
    await http('PUT', '/auth/v1/admin/users/' + X.id, { svc: true, body: { user_metadata: { role: 'admin' }, app_metadata_ignored: true } });
    const xs = await http('POST', '/auth/v1/token?grant_type=password', { body: { phone: PH.X, password: PASS } });
    r = await rpc('admin_list_deletions', xs.body.access_token, {});
    check(isErr(r, 403, 'FORBIDDEN'), 'admin_list_deletions: 403 FORBIDDEN for a user who calls itself admin', r);
    r = await rpc('request_account_deletion', xs.body.access_token, {});
    check(isErr(r, 403, 'REAUTH_REQUIRED', 'otp'), 'and the fresh code is still required', r);
  } finally {
    await removeUsers(created);
    await removeUsers(oldIds());
  }
  console.log(`\n${passed} passed, ${failed} failed`);
  if (failed) { console.log('FAILED:\n  ' + failures.join('\n  ')); process.exit(1); }
})().catch((e) => { console.error(e); process.exit(1); });
