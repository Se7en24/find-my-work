'use strict';
// Admin backend 2 API CONTRACT test (fresh second factor, dashboard counts, metrics, category functions, keyset queues, audit filters). Real HTTP exactly as the Flutter app and the admin website make the calls, plus psql for the
// runbook snippets. Users are created with the local service key (phone + password) so no extra OTP numbers are needed; behaviour under test always uses
// the user's own access token. The admin signs in with a real TOTP second factor (aal2).
//   node tests/api/admin_backend2.test.js
// Needs the LOCAL stack running. Refuses to run against anything that is not 127.0.0.1 / localhost. Test rows are removed at the start and the end.
const { execSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const { createAdmin, localKeys, totp } = require('../../scripts/local/create_admin_user.js');

const ROOT = path.join(__dirname, '..', '..');
const DOCKER_BIN = process.env.LOCALAPPDATA ? path.join(process.env.LOCALAPPDATA, 'Programs', 'DockerDesktop', 'resources', 'bin') : '';
const K = localKeys();
const PASS = 'Api-test-pass-1!';
const PH = { A: '919999905201', B: '919999905202', C: '919999905203', W: '919999905204' };
const SENT_ADDR = 'ZZ-SENTINEL-12', SENT_NAME = 'Sentinel House';

function psql(sql, user = 'postgres') {
  return execSync(`docker exec -i supabase_db_app psql -U ${user} -d postgres -X -q -At -v ON_ERROR_STOP=1`, { input: sql, encoding: 'utf8',
    env: { ...process.env, PATH: DOCKER_BIN + path.delimiter + process.env.PATH }, stdio: ['pipe', 'pipe', 'pipe'] });
}
async function http(method, p, { token, body, svc } = {}) {
  const r = await fetch(K.url + p, { method, headers: { apikey: svc ? K.svc : K.anon, 'content-type': 'application/json', authorization: 'Bearer ' + (token || (svc ? K.svc : K.anon)), ...(token ? {} : svc ? {} : {}) },
    body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await r.text(); let json = null; try { json = text ? JSON.parse(text) : null; } catch { /* not json */ }
  return { status: r.status, body: json, text };
}
// no Authorization header at all = anonymous request
async function anon(method, p) {
  const r = await fetch(K.url + p, { method, headers: { apikey: K.anon } }); const text = await r.text(); let j = null; try { j = JSON.parse(text); } catch { /* */ } return { status: r.status, body: j, text };
}
const rpc = (name, token, args) => http('POST', '/rest/v1/rpc/' + name, { token, body: args || {} });
const get = (p, token) => http('GET', '/rest/v1/' + p, { token });

let passed = 0, failed = 0; const failures = [];
function check(cond, label, detail) {
  if (cond) { passed++; console.log('  ok   ' + label); } else { failed++; failures.push(label); console.log('  FAIL ' + label + (detail !== undefined ? '\n         got: ' + JSON.stringify(detail) : '')); }
}
function isErr(r, status, message, hint) { return r.status === status && r.body && r.body.message === message && (hint === undefined || r.body.hint === hint); }
const iso = (ms) => new Date(Date.now() + ms).toISOString();
const H = 3600e3, D = 24 * H;

function cleanup(ids) {
  if (!ids.length) return;
  const arr = "(select id from t_ids)";
  psql(`
begin;
set local session_replication_role = replica;
create temp table t_ids(id uuid) on commit drop;
insert into t_ids values ${ids.map((i) => `('${i}')`).join(',')};
create temp table t_jobs on commit drop as select id from public.jobs where employer_id in ${arr};
create temp table t_apps on commit drop as select id from public.applications where job_id in (select id from t_jobs) or seeker_id in ${arr};
do $$
declare r record; pred text;
begin
  for r in select c.table_schema s, c.table_name t, c.column_name col from information_schema.columns c
             join information_schema.tables tb on tb.table_schema = c.table_schema and tb.table_name = c.table_name and tb.table_type = 'BASE TABLE'
            where c.table_schema in ('public','app_private') and c.udt_name = 'uuid'
              and c.column_name in ('job_id','application_id','user_id','employer_id','seeker_id','worker_id','actor_id','ratee_id','rater_id','blocker_id','blocked_id','reporter_id','id')
              and c.table_name not in ('profiles','categories','areas') loop
    if r.col = 'id' and r.t not in ('jobs','applications') then continue; end if;
    pred := case r.col when 'job_id' then 'job_id in (select id from t_jobs)' when 'application_id' then 'application_id in (select id from t_apps)'
                       when 'id' then case r.t when 'jobs' then 'id in (select id from t_jobs)' else 'id in (select id from t_apps)' end
                       else format('%I in (select id from t_ids)', r.col) end;
    execute format('delete from %I.%I where %s', r.s, r.t, pred);
  end loop;
  delete from app_private.audit_log where target_id in (select id::text from t_jobs) or target_id in (select id::text from t_ids);
  delete from public.profiles where id in ${arr};
  delete from app_private.rate_events where user_id in ${arr};
end $$;
commit;`, 'supabase_admin');
}
function dropCats() { psql("delete from public.categories where slug like 'zz_b2%'", 'supabase_admin'); }
function idsOfPhones() {
  const out = psql(`select id from auth.users where phone = any(array[${Object.values(PH).map((p) => `'${p}'`).join(',')}])`).trim();
  return out ? out.split(/\r?\n/) : [];
}
async function deleteAuthUser(id) { await fetch(K.url + '/auth/v1/admin/users/' + id, { method: 'DELETE', headers: { apikey: K.svc, authorization: 'Bearer ' + K.svc } }); }
async function newUser(phone) {
  let r = await fetch(K.url + '/auth/v1/admin/users', { method: 'POST', headers: { apikey: K.svc, authorization: 'Bearer ' + K.svc, 'content-type': 'application/json' },
    body: JSON.stringify({ phone, phone_confirm: true, password: PASS }) });
  const u = await r.json(); if (r.status !== 200) throw new Error('create user ' + r.status + ' ' + JSON.stringify(u));
  r = await http('POST', '/auth/v1/token?grant_type=password', { body: { phone, password: PASS } });
  if (r.status !== 200) throw new Error('sign in ' + r.status + ' ' + r.text);
  return { id: u.id, token: r.body.access_token, phone };
}
async function onboard(u, kind, name, type, address, lat, lng) {
  const v = (await rpc('get_public_config', u.token)).body.versions;
  let r = await rpc('accept_terms', u.token, { p_terms_version: v.terms_version, p_privacy_version: v.privacy_version, p_age_confirmed: true, p_locale: 'en' });
  if (r.status !== 200) throw new Error('accept_terms ' + r.text);
  r = await rpc('complete_onboarding', u.token, { p_mode: 'seeker', p_display_name: 'Api ' + kind, p_dob: '1990-01-01', p_area_id: null, p_lat: 9.5916, p_lng: 76.5222, p_skills: ['catering_waiter'], p_radius_km: 15 });
  if (r.status !== 200 || !r.body.ok) throw new Error('complete_onboarding ' + r.text);
  if (type) {
    r = await rpc('setup_space', u.token, { p_mode: 'employer', p_details: { business_name: name, business_type: type, address_text: address, lat, lng } });
    if (r.status !== 200 || !r.body.ok) throw new Error('setup_space ' + r.text);
  }
}
function job(over) {
  return { title: 'Waiter for a wedding', description: 'Help serve guests.', category_slug: 'catering_waiter', pay_type: 'per_day', pay_min_inr: 800,
    start_at: iso(3 * D), end_at: iso(3 * D + 8 * H), site_kind: 'business_premises', needed_count: 2, use_profile_place: true, ...over };
}
const post = (u, over) => rpc('post_job', u.token, { p_job: job(over), p_client_request_id: crypto.randomUUID() });

// ---- token tools: the local stack accepts a token signed with its own JWT secret, so an "old second factor" can be tested without waiting 5 minutes ----
function jwtSecret() {
  const out = execSync('npx supabase status -o env', { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], cwd: ROOT, env: { ...process.env, PATH: DOCKER_BIN + path.delimiter + process.env.PATH } });
  return out.match(/^JWT_SECRET="(.*)"$/m)[1];
}
const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
const payloadOf = (t) => JSON.parse(Buffer.from(t.split('.')[1], 'base64url').toString());
function remint(token, secret, mutate) {            // same session claims, our own signature
  const p = payloadOf(token); mutate(p);
  const h = b64({ alg: 'HS256', typ: 'JWT' }), body = b64(p);
  return h + '.' + body + '.' + require('node:crypto').createHmac('sha256', secret).update(h + '.' + body).digest('base64url');
}
const totpAge = (t) => { const a = (payloadOf(t).amr || []).find((x) => x.method === 'totp'); return a ? Math.floor(Date.now() / 1000) - a.timestamp : null; };

require('./lib/gate.js').setGate(psql, false);      // D30: this file describes the rules without the approval gate
(async () => {
  console.log('API contract test (admin backend 2) against ' + K.url);
  const orphans = psql("select id from public.profiles p where display_name like 'Api %' and not exists (select 1 from auth.users u where u.id = p.id)").trim();
  const oldIds = [...idsOfPhones(), ...(orphans ? orphans.split('\n').map((x) => x.trim()).filter(Boolean) : [])];
  for (const id of oldIds) await deleteAuthUser(id);
  cleanup(oldIds); dropCats();
  const created = [];
  try {
    const A = await newUser(PH.A), B = await newUser(PH.B), C = await newUser(PH.C), W = await newUser(PH.W);
    created.push(A.id, B.id, C.id, W.id);
    await onboard(A, 'A', 'Shop Alpha', 'shop', 'Market Road', 9.595, 76.53);
    await onboard(B, 'B', 'Shop Bravo', 'shop', 'Station Road', 9.5965, 76.5305);
    await onboard(C, 'C', 'Shop Charlie', 'workshop', 'Canal Road', 9.5985, 76.5325);
    await onboard(W, 'W');
    let r = await post(A, { start_at: iso(5 * H), end_at: iso(9 * H), pay_min_inr: 399 }); const jobA = r.body.job_id;
    check(r.status === 200 && r.body.moderation === 'held', 'fixture: employer A has a held job (low pay)', r.body);
    r = await post(B, { start_at: iso(6 * H), end_at: iso(10 * H) }); const jobB = r.body.job_id;
    check(r.status === 200 && r.body.moderation === 'held', 'fixture: employer B has a held job', r.body);
    r = await post(C, { start_at: iso(7 * H), end_at: iso(11 * H) });
    check(r.status === 200 && r.body.moderation === 'held', 'fixture: employer C has a held job', r.body);

    const admin = await createAdmin({ email: 'api-admin@local.test' });
    const mod = await createAdmin({ email: 'api-mod@local.test', role: 'moderator' });
    const secret = jwtSecret();
    const T = admin.token, TM = mod.token;
    const nowS = () => Math.floor(Date.now() / 1000);
    const stale = remint(T, secret, (p) => { const n = nowS(); p.amr = [{ method: 'password', timestamp: n - 420 }, { method: 'totp', timestamp: n - 400 }]; });
    const nearly = remint(T, secret, (p) => { const n = nowS(); p.amr = [{ method: 'password', timestamp: n - 300 }, { method: 'totp', timestamp: n - 290 }]; });
    const noAmr = remint(T, secret, (p) => { delete p.amr; });
    const pwOnly = remint(T, secret, (p) => { p.aal = 'aal1'; p.amr = [{ method: 'password', timestamp: nowS() }]; });
    const aal1 = (await http('POST', '/auth/v1/token?grant_type=password', { body: { email: 'api-admin@local.test', password: 'Local-admin-pass-1!' } })).body.access_token;

    // ---------- what a real GoTrue token carries ----------
    console.log('\n[SA-08: the amr claim of real sessions]');
    check(payloadOf(T).aal === 'aal2' && totpAge(T) !== null && totpAge(T) >= 0 && totpAge(T) < 60, 'a real aal2 token carries amr totp with a timestamp seconds old', payloadOf(T).amr);
    check(payloadOf(aal1).aal === 'aal1' && totpAge(aal1) === null, 'a password-only session is aal1 and has no totp entry', payloadOf(aal1).amr);
    await new Promise((res) => setTimeout(res, 2200));
    r = await http('POST', '/auth/v1/token?grant_type=refresh_token', { body: { refresh_token: admin.refresh } });
    check(r.status === 200 && payloadOf(r.body.access_token).amr.find((x) => x.method === 'totp').timestamp === payloadOf(T).amr.find((x) => x.method === 'totp').timestamp && payloadOf(r.body.access_token).iat > payloadOf(T).iat,
      'a token refresh keeps the ORIGINAL totp timestamp (a renewed token is not a fresh code)', r.status);

    // ---------- aal1 and the roles ----------
    console.log('\n[SA-04, SA-06: who may call]');
    const calls = {
      dashboard: ['admin_dashboard_counts', {}], metrics: ['admin_metrics', {}], emp: ['admin_list_employers_to_verify', {}], held: ['admin_list_held_jobs', {}], audit: ['admin_list_audit', {}], cats: ['admin_list_categories', {}],
      create: ['admin_create_category', { p_slug: 'zz_b2_x', p_label_en: 'Zed x' }], rename: ['admin_rename_category', { p_slug: 'other', p_label_en: 'Other' }],
      active: ['admin_set_category_active', { p_slug: 'other', p_is_active: true }], reorder: ['admin_reorder_categories', { p_slugs: ['other'] }],
      verify: ['admin_verify_employer', { p_employer_id: A.id, p_verified: true }], approve: ['admin_approve_job', { p_job_id: jobA }],
      reasons: ['admin_list_cancel_reasons', {}], review: ['admin_mark_cancel_reason_reviewed', { p_id: 999999999 }], safety: ['admin_reveal_safety_phone', { p_cancel_reason_id: 999999999 }],
    };
    for (const [k, [fn, args]] of Object.entries(calls)) {
      r = await rpc(fn, aal1, args);
      check(isErr(r, 403, 'FORBIDDEN') && r.body.code === 'PT403', 'aal1 admin: ' + k + ' is HTTP 403 FORBIDDEN (not REAUTH_REQUIRED)', r);
      r = await rpc(fn, pwOnly, args);
      check(isErr(r, 403, 'FORBIDDEN'), 'a forged aal1 token with an amr entry: ' + k + ' FORBIDDEN', r);
    }
    for (const k of ['metrics', 'cats', 'audit', 'create', 'rename', 'active', 'reorder', 'reasons', 'review', 'safety']) {
      r = await rpc(calls[k][0], TM, calls[k][1]);
      check(isErr(r, 403, 'FORBIDDEN'), 'a moderator (fresh, aal2): ' + k + ' is FORBIDDEN (admin role only)', r);
    }
    for (const k of ['dashboard', 'emp', 'held']) {
      r = await rpc(calls[k][0], TM, calls[k][1]);
      check(r.status === 200 && r.body.ok === true, 'a moderator may read: ' + k, r);
    }
    r = await rpc('admin_dashboard_counts', W.token, {});
    check(isErr(r, 403, 'FORBIDDEN'), 'a normal user: dashboard is FORBIDDEN', r);
    r = await rpc('admin_metrics', A.token, {});
    check(isErr(r, 403, 'FORBIDDEN'), 'an employer: metrics is FORBIDDEN', r);
    r = await anon('POST', '/rest/v1/rpc/admin_metrics');
    check(r.status === 401 || r.status === 403, 'anon: metrics has no grant', r.status);

    // ---------- freshness over HTTP ----------
    console.log('\n[SA-08: REAUTH_REQUIRED]');
    const before = psql("select count(*) from app_private.audit_log where actor_kind = 'admin'").trim();
    const writes = { verify: calls.verify, reject: ['admin_reject_employer', { p_employer_id: B.id, p_reason_code: 'not_met' }], reveal: ['admin_reveal_phone', { p_employer_id: A.id, p_purpose: 'verify' }],
                     approve: calls.approve, remove: ['admin_remove_job', { p_job_id: jobB, p_reason_code: 'other' }], upsert: ['admin_upsert_category', { p_slug: 'zz_b2_x', p_label_en: 'Zed x' }],
                     review: calls.review, safety: calls.safety, create: calls.create, rename: ['admin_rename_category', { p_slug: 'other', p_label_en: 'Other' }], active: calls.active, reorder: calls.reorder };
    for (const [name, tok] of [['400 s old', stale], ['no amr', noAmr]]) {
      for (const [k, [fn, args]] of Object.entries(writes)) {
        r = await rpc(fn, tok, args);
        check(isErr(r, 403, 'REAUTH_REQUIRED') && r.body.code === 'PT403' && r.body.hint === 'reauth', 'token with the code ' + name + ': ' + k + ' is HTTP 403 REAUTH_REQUIRED', r);
      }
    }
    check(psql("select count(*) from app_private.audit_log where actor_kind = 'admin'").trim() === before, 'refused stale calls wrote no audit row', before);
    check(psql(`select verification_level || '/' || (select moderation_status from public.jobs where id = '${jobA}') from public.employer_profiles where user_id = '${A.id}'`).trim() === 'phone/held', 'refused stale calls changed nothing (A not verified, job still held)');
    check(psql("select count(*) from public.categories where slug like 'zz_b2%'").trim() === '0', 'refused stale category calls left nothing');
    for (const k of ['dashboard', 'metrics', 'emp', 'held', 'audit', 'cats', 'reasons']) {
      r = await rpc(calls[k][0], stale, calls[k][1]);
      check(r.status === 200 && r.body.ok === true, 'reads stay allowed with the old code: ' + k, r);
    }
    r = await rpc('admin_verify_employer', nearly, { p_employer_id: A.id, p_verified: true, p_note: 'api test' });
    check(r.status === 200 && r.body.changed === true, '290 s old still passes: verify employer A works', r);
    r = await rpc('admin_list_audit', T, { p_limit: 5, p_action: 'verify_employer' });
    check(r.status === 200 && r.body.items.length >= 1 && r.body.items.every((i) => i.action === 'verify_employer') && r.body.items[0].target_id === A.id, 'the verify was audited and the action filter finds it', r);
    r = await rpc('admin_verify_employer', stale, { p_employer_id: A.id, p_verified: true });
    check(isErr(r, 403, 'REAUTH_REQUIRED'), 'a repeat call with an old code is still REAUTH_REQUIRED (the no-op path does not skip the check)', r);
    // a real re-verification gives a fresh timestamp
    const f = ((await http('GET', '/auth/v1/user', { token: T })).body.factors || []).find((x) => x.factor_type === 'totp' && x.status === 'verified');
    const ch = await http('POST', '/auth/v1/factors/' + f.id + '/challenge', { token: T, body: {} });
    const saved = JSON.parse(fs.readFileSync(path.join(ROOT, 'backups', 'local-admin-totp.json'), 'utf8'));
    const vr = await http('POST', '/auth/v1/factors/' + f.id + '/verify', { token: T, body: { challenge_id: ch.body.id, code: totp(saved[admin.id]) } });
    if (vr.status === 200) {
      const T2 = vr.body.access_token;
      check(totpAge(T2) < 30, 'a real challenge and verify issues a token with a new totp timestamp', totpAge(T2));
      r = await rpc('admin_approve_job', T2, { p_job_id: jobA });
      check(r.status === 200 && r.body.changed === true, 'with the re-verified token approve works', r);
    } else {
      console.log('  note: the same TOTP code cannot be used twice in one 30 s window (' + vr.status + '); approving with the first token instead');
      r = await rpc('admin_approve_job', T, { p_job_id: jobA });
      check(r.status === 200 && r.body.changed === true, 'approve with a fresh token works', r);
    }
    r = await rpc('admin_remove_job', T, { p_job_id: jobB, p_reason_code: 'other' });
    check(r.status === 200 && r.body.changed === true, 'a fresh token: remove works', r);
    r = await rpc('admin_reject_employer', T, { p_employer_id: C.id, p_reason_code: 'not_met' });
    check(r.status === 200 && r.body.rejected === true, 'a fresh token: reject works', r);

    // ---------- dashboard ----------
    console.log('\n[SA-50: dashboard counts]');
    r = await rpc('admin_dashboard_counts', T, {});
    const d = r.body;
    check(r.status === 200 && d.ok && ['employers_waiting', 'held_jobs', 'held_starting_24h', 'pay_flagged', 'oldest_employer_wait_at', 'soonest_held_start', 'today'].every((k) => k in d), 'the dashboard answers the documented keys', Object.keys(d));
    check(Object.keys(d.today).sort().join() === 'admin_actions,applications,jobs_approved,jobs_posted,jobs_removed,new_employers,new_seekers,verified', 'the today block has the eight counts', Object.keys(d.today));
    check(Number.isInteger(d.cancel_reasons_to_review), 'the dashboard carries cancel_reasons_to_review for the admin', d.cancel_reasons_to_review);
    check((await rpc('admin_dashboard_counts', TM, {})).body.cancel_reasons_to_review === null, 'a moderator gets null for cancel_reasons_to_review');
    r = await rpc('admin_mark_cancel_reason_reviewed', T, { p_id: 999999999 });
    check(isErr(r, 404, 'NOT_FOUND'), 'marking an unknown cancel reason is 404', r);
    r = await rpc('admin_reveal_safety_phone', T, { p_cancel_reason_id: 999999999 });
    check(isErr(r, 404, 'NOT_FOUND'), 'a safety reveal for an unknown cancel reason is 404', r);
    const heldAll = (await rpc('admin_list_held_jobs', T, { p_limit: 100 })).body;
    check(heldAll.items.length > 99 || d.held_jobs === heldAll.items.length, 'held_jobs equals the length of the held queue', [d.held_jobs, heldAll.items.length]);
    check(d.today.jobs_approved >= 1 && d.today.jobs_removed >= 1 && d.today.verified >= 1 && d.today.jobs_posted >= 3 && d.today.admin_actions >= 3, 'today counts reflect this test run', d.today);
    check(!/\+91|9199999|@local\.test/.test(JSON.stringify(d)), 'the dashboard holds no phone or email');

    // ---------- metrics ----------
    console.log('\n[SA-95: metrics]');
    r = await rpc('admin_metrics', T, {});
    check(r.status === 200 && r.body.ok && r.body.period === 'all' && r.body.items.length === 12 && r.body.items.map((i) => i.id).join() === 'M1,M2,M3,M4,M5,M6,M7,M8,M9,M10,M11,M12', 'M1 to M12, period all by default', r.body.items && r.body.items.map((i) => i.id));
    check(r.body.items.every((i) => ['id', 'value', 'numerator', 'denominator', 'sample_size', 'min_sample', 'decision_grade'].every((k) => k in i)), 'every row has the seven documented fields', r.body.items[0]);
    check(r.body.items.every((i) => i.value === null || i.sample_size >= i.min_sample || i.id === 'M10'), 'a value is only shown at or above the minimum sample', r.body.items.filter((i) => i.value !== null).map((i) => i.id));
    check(r.body.items.every((i) => !i.decision_grade || (i.sample_size >= i.min_sample)), 'decision_grade implies the minimum sample');
    const m9 = r.body.items.find((i) => i.id === 'M9');
    check(m9.value === null && m9.sample_size === 0 && m9.decision_grade === false && m9.available === false, 'M9 (no event data yet): null, sample 0, not decision-grade', m9);
    check(!/\+91|9199999|"user_id"|"employer_id"/.test(JSON.stringify(r.body)), 'no ids or phones in the metrics');
    for (const p of ['7d', '28d']) { r = await rpc('admin_metrics', T, { p_period: p }); check(r.status === 200 && r.body.period === p && r.body.items.length === 12, 'period ' + p + ' works', r.status); }
    r = await rpc('admin_metrics', T, { p_period: 'ZZSENT-year' });
    check(isErr(r, 422, 'INVALID_PERIOD') && !r.text.includes('ZZSENT'), 'a bad period is 422 INVALID_PERIOD and not echoed', r);

    // ---------- categories ----------
    console.log('\n[categories]');
    r = await rpc('admin_create_category', T, { p_slug: 'zz_b2_one', p_label_en: 'Zed one' });
    check(r.status === 200 && r.body.created === true && r.body.is_active === true, 'create: a new category', r);
    r = await rpc('admin_create_category', T, { p_slug: 'zz_b2_one', p_label_en: 'Overwrite me' });
    check(isErr(r, 409, 'CATEGORY_EXISTS') && r.body.code === 'PT409', 'create: the same slug is 409 CATEGORY_EXISTS', r);
    check(psql("select label_en from public.categories where slug = 'zz_b2_one'").trim() === 'Zed one', 'create: nothing was overwritten');
    r = await rpc('admin_create_category', T, { p_slug: 'Bad Slug ZZSENT', p_label_en: 'Zed' });
    check(isErr(r, 422, 'INVALID_SLUG') && !r.text.includes('ZZSENT'), 'create: INVALID_SLUG, no echo', r);
    r = await rpc('admin_create_category', T, { p_slug: 'zz_b2_two', p_label_en: 'x' });
    check(isErr(r, 422, 'INVALID_LABEL'), 'create: INVALID_LABEL', r);
    r = await rpc('admin_rename_category', T, { p_slug: 'zz_b2_one', p_label_en: 'Zed uno' });
    check(r.status === 200 && r.body.changed === true, 'rename works', r);
    r = await rpc('admin_rename_category', T, { p_slug: 'zz_b2_none', p_label_en: 'Zed uno' });
    check(isErr(r, 404, 'NOT_FOUND'), 'rename: unknown slug 404 NOT_FOUND', r);
    r = await rpc('admin_set_category_active', T, { p_slug: 'zz_b2_one', p_is_active: false });
    check(r.status === 200 && r.body.is_active === false && r.body.changed === true, 'set_active: switch off', r);
    r = await get('categories?select=slug&slug=eq.zz_b2_one', A.token);
    check(r.status === 200 && r.body.length === 0, 'a switched-off category is hidden from clients', r);
    r = await rpc('admin_set_category_active', T, { p_slug: 'other', p_is_active: false });
    check(isErr(r, 409, 'CATEGORY_PROTECTED'), 'other cannot be hidden: 409 CATEGORY_PROTECTED', r);
    r = await rpc('admin_set_category_active', T, { p_slug: 'zz_b2_one', p_is_active: true });
    check(r.status === 200 && r.body.is_active === true, 'set_active: switch on', r);
    r = await rpc('admin_upsert_category', T, { p_slug: 'zz_b2_one', p_label_en: 'Zed upserted' });
    check(r.status === 200 && r.body.created === false, 'the old admin_upsert_category still works (same arguments, same answer)', r);
    const list0 = (await rpc('admin_list_categories', T, {})).body.items.map((i) => i.slug);
    check(list0.includes('zz_b2_one') && list0.includes('other'), 'the list shows the categories', list0);
    const rev = [...list0].reverse();
    r = await rpc('admin_reorder_categories', T, { p_slugs: list0.slice(1) });
    check(isErr(r, 422, 'INVALID_ORDER'), 'reorder: a list missing one slug is 422 INVALID_ORDER', r);
    r = await rpc('admin_reorder_categories', T, { p_slugs: [...list0, 'zz_b2_ghost'] });
    check(isErr(r, 422, 'INVALID_ORDER'), 'reorder: an unknown slug is 422 INVALID_ORDER', r);
    check(JSON.stringify((await rpc('admin_list_categories', T, {})).body.items.map((i) => i.slug)) === JSON.stringify(list0), 'reorder: refused calls changed nothing');
    r = await rpc('admin_reorder_categories', T, { p_slugs: rev });
    check(r.status === 200 && r.body.ok && r.body.count === list0.length, 'reorder: the full reversed list applies', r);
    check(JSON.stringify((await rpc('admin_list_categories', T, {})).body.items.map((i) => i.slug)) === JSON.stringify(rev), 'reorder: the stored order is the new order');
    r = await rpc('admin_reorder_categories', T, { p_slugs: list0 });
    check(r.status === 200 && r.body.ok, 'reorder: back to the original', r);

    // ---------- queues and audit ----------
    console.log('\n[paging and filters]');
    const walk = async (fn, key) => { const ids = []; let cur = null, pages = 0; do { r = await rpc(fn, T, { p_limit: 1, p_cursor: cur }); if (r.status !== 200) return { err: r }; pages++; ids.push(...r.body.items.map((i) => i[key])); cur = r.body.next_cursor; } while (cur && pages < 300); return { ids, pages }; };
    let w = await walk('admin_list_employers_to_verify', 'employer_id');
    const dash = (await rpc('admin_dashboard_counts', T, {})).body;
    check(!w.err && w.ids.length === dash.employers_waiting && new Set(w.ids).size === w.ids.length, 'employers: one-row pages visit every waiting employer once (same count as the dashboard)', w.err || [w.ids.length, dash.employers_waiting]);
    w = await walk('admin_list_held_jobs', 'job_id');
    check(!w.err && w.ids.length === dash.held_jobs && new Set(w.ids).size === w.ids.length, 'held jobs: one-row pages visit every held job once (same count as the dashboard)', w.err || [w.ids.length, dash.held_jobs]);
    r = await rpc('admin_list_employers_to_verify', T, { p_limit: 100 });
    check(r.status === 200 && r.body.items.every((i) => i.area_name === null || (typeof i.area_name === 'string' && i.area_name.length > 0)) && 'next_cursor' in r.body, 'the employer list has area_name and next_cursor', r.body.items[0]);
    r = await rpc('admin_list_employers_to_verify', T, { p_limit: 5, p_cursor: 'ZZSENT-bad' });
    check(isErr(r, 422, 'INVALID_CURSOR') && !r.text.includes('ZZSENT'), 'a bad queue cursor is 422 INVALID_CURSOR, not echoed', r);
    r = await rpc('admin_list_held_jobs', T, { p_limit: 101 });
    check(isErr(r, 422, 'INVALID_LIMIT'), 'limit 101 is INVALID_LIMIT', r);
    r = await rpc('admin_list_held_jobs', T, { p_limit: 3 });
    check(r.status === 200 && r.body.items.length <= 3, 'the old call with only p_limit still works', r);
    r = await rpc('admin_list_audit', T, { p_limit: 200 });
    check(r.status === 200 && r.body.items.length > 5, 'audit: unfiltered page', r.status);
    r = await rpc('admin_list_audit', T, { p_limit: 200, p_action: 'reveal_phone' });
    check(r.status === 200 && r.body.items.every((i) => i.action === 'reveal_phone'), 'audit: action filter', r.body.items && r.body.items.map((i) => i.action));
    r = await rpc('admin_list_audit', T, { p_limit: 200, p_from: new Date(Date.now() + H).toISOString() });
    check(r.status === 200 && r.body.items.length === 0 && r.body.next_cursor === null, 'audit: p_from in the future gives nothing', r);
    r = await rpc('admin_list_audit', T, { p_limit: 200, p_from: new Date(Date.now() - 600e3).toISOString(), p_to: new Date(Date.now() + 60e3).toISOString() });
    check(r.status === 200 && r.body.items.length >= 3 && r.body.items.every((i) => Date.now() - Date.parse(i.created_at) < 700e3), 'audit: a ten-minute window finds this run', r.body.items && r.body.items.length);
    r = await rpc('admin_list_audit', T, { p_limit: 10, p_from: new Date().toISOString(), p_to: new Date(Date.now() - H).toISOString() });
    check(isErr(r, 422, 'INVALID_RANGE'), 'audit: from after to is INVALID_RANGE', r);
    r = await rpc('admin_list_audit', T, { p_limit: 10, p_action: 'Bad ZZSENT!' });
    check(isErr(r, 422, 'INVALID_ACTION') && !r.text.includes('ZZSENT'), 'audit: a malformed action is INVALID_ACTION, not echoed', r);
    r = await rpc('admin_list_audit', T, { p_limit: 1, p_action: 'verify_employer' });
    const r2 = r.body.next_cursor ? await rpc('admin_list_audit', T, { p_limit: 1, p_action: 'verify_employer', p_cursor: r.body.next_cursor }) : null;
    check(r.status === 200 && (!r2 || (r2.status === 200 && r2.body.items[0].id < r.body.items[0].id && r2.body.items[0].action === 'verify_employer')), 'audit: cursor paging continues inside a filter', r2 && r2.body);
    r = await rpc('admin_list_audit', T, { p_limit: 10 });
    check(r.status === 200, 'audit: the old call without filters still works', r.status);
  } catch (e) {
    failed++; failures.push('exception: ' + e.message); console.log('  FAIL exception ' + (e.stack || e.message));
  } finally {
    try { const ids = [...created, ...idsOfPhones()]; for (const id of ids) await deleteAuthUser(id); cleanup([...new Set(ids)]); dropCats(); } catch (e) { console.log('  (cleanup problem: ' + e.message + ')'); }
  }
  console.log('\n' + passed + ' passed, ' + failed + ' failed');
  if (failed) { console.log('FAILED: ' + failures.join(' | ')); process.exit(1); }
})();
