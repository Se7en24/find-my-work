'use strict';
// Slice 2 backend (employer posts a job) API CONTRACT test. Real HTTP exactly as the Flutter app and the admin website make the calls, plus psql for the
// runbook snippets. Users are created with the local service key (phone + password) so no extra OTP numbers are needed; behaviour under test always uses
// the user's own access token. The admin signs in with a real TOTP second factor (aal2).
//   npm run test:api            (runs identity.test.js and this file)
// Needs the LOCAL stack running. Refuses to run against anything that is not 127.0.0.1 / localhost. Test rows are removed at the start and the end.
const { execSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const { createAdmin, localKeys, totp } = require('../../scripts/local/create_admin_user.js');

const ROOT = path.join(__dirname, '..', '..');
const DOCKER_BIN = process.env.LOCALAPPDATA ? path.join(process.env.LOCALAPPDATA, 'Programs', 'DockerDesktop', 'resources', 'bin') : '';
const K = localKeys();
const PASS = 'Api-test-pass-1!';
const PH = { A: '919999905101', H: '919999905102', W: '919999905103', O: '919999905104', E: '919999905105', F: '919999905106' };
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
function dropCats() { psql("delete from public.categories where slug in ('painting','zz_api_cat')", 'supabase_admin'); }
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
const post = (u, over, id) => rpc('post_job', u.token, { p_job: job(over), p_client_request_id: id || crypto.randomUUID() });
const MASK = /^\+91 [0-9]{2}xxx xx[0-9]{3}$/;

require('./lib/gate.js').setGate(psql, false);      // D30: this file describes the rules without the approval gate
(async () => {
  console.log('API contract test (slice 2 backend) against ' + K.url);
  const orphans = psql("select id from public.profiles p where display_name like 'Api %' and not exists (select 1 from auth.users u where u.id = p.id)").trim();
  const oldIds = [...idsOfPhones(), ...(orphans ? orphans.split('\n').map((x) => x.trim()).filter(Boolean) : [])];
  for (const id of oldIds) await deleteAuthUser(id);
  cleanup(oldIds); dropCats();
  const created = [];
  let adminCreated = null;
  try {
    // ---------- users ----------
    const A = await newUser(PH.A), Hh = await newUser(PH.H), W = await newUser(PH.W), O = await newUser(PH.O), E = await newUser(PH.E), F = await newUser(PH.F);
    created.push(A.id, Hh.id, W.id, O.id, E.id, F.id);
    await onboard(A, 'A', 'Shop Alpha', 'shop', 'Market Road', 9.595, 76.53);
    await onboard(Hh, 'H', SENT_NAME, 'household', SENT_ADDR, 9.5712, 76.5513);
    await onboard(W, 'W');
    await onboard(O, 'O', 'Shop Omega', 'shop', 'Station Road', 9.5965, 76.5305);
    await onboard(E, 'E', 'Shop Echo', 'shop', 'Temple Road', 9.5975, 76.5315);
    await onboard(F, 'F', 'Shop Foxtrot', 'workshop', 'Canal Road', 9.5985, 76.5325);

    // ---------- config, categories, get_me ----------
    console.log('\n[config, categories, get_me]');
    let r = await rpc('get_public_config', A.token);
    check(r.status === 200 && r.body.limits.pay && r.body.limits.pay.per_day_low === 400 && r.body.limits.pay.per_day_high === 2000 && r.body.limits.pay.per_hour_low === 60 &&
          r.body.limits.pay.per_hour_high === 400 && r.body.limits.pay.hard_max_inr === 50000, 'S2-53: get_public_config carries the pay thresholds (400/2000 a day, 60/400 an hour, hard stop 50000)', r.body && r.body.limits);
    check(r.body.limits.jobs.min_lead_minutes_new === 120 && r.body.limits.jobs.min_lead_minutes_trusted === 60 && r.body.limits.jobs.max_horizon_days === 60, 'get_public_config: lead times and horizon', r.body.limits.jobs);
    r = await get('categories?select=slug,label_en,sort_order&order=sort_order', W.token);
    check(r.status === 200 && r.body.length >= 11 && r.body.every((c) => typeof c.label_en === 'string' && c.label_en.length >= 2), 'D23: every category row has a label_en readable by a client', r.body);
    check(r.body.find((c) => c.slug === 'other').label_en === 'Other' && r.body.find((c) => c.slug === 'catering_waiter').label_en === 'Catering and waiting', 'D23: display names (Other stays Other)', r.body);
    r = await rpc('get_me', A.token);
    const emp0 = r.body.employer;
    check(emp0.tier === 'new' && emp0.min_lead_minutes === 120 && emp0.max_horizon_days === 60 && emp0.posts_per_day === 2 && emp0.posts_left_today === 2 && emp0.max_slots === 5 &&
          emp0.max_hours === 24 && emp0.next_post_reviewed === true, 'Q35/Q45: get_me.employer has tier, lead, horizon, posts left, caps and next_post_reviewed', emp0);

    // ---------- post: held for a new employer, leak-free ----------
    console.log('\n[post_job: new employer]');
    const cid1 = crypto.randomUUID();
    r = await post(A, {}, cid1);
    const job1 = r.body && r.body.job_id;
    check(r.status === 200 && r.body.ok === true && r.body.moderation === 'held' && r.body.location_exposure === 'approx' && r.body.radius_m === 750 && r.body.pay_flag === null &&
          Array.isArray(r.body.warnings) && r.body.warnings.length === 0 && r.body.backup_count === 0, 'S2-02: a new employer post (use_profile_place) is held, approx, no warnings', r);
    check(!/Market Road|9\.595|76\.53/.test(r.text), 'S2-44/46: the response holds neither the saved address nor the pin', r.text);
    r = await post(A, {}, cid1);
    check(r.status === 200 && r.body.replayed === true && r.body.job_id === job1 && r.body.moderation === 'held', 'S2-06: the same client_request_id replays the first answer', r);
    r = await rpc('get_me', A.token);
    check(r.body.employer.posts_left_today === 1, 'Q35: posts_left_today drops to 1', r.body.employer);
    r = await get('jobs?select=id,status,moderation_status,pay_type,pay_min_inr,pay_max_inr,title,location_exposure&id=eq.' + job1, A.token);
    check(r.status === 200 && r.body.length === 1 && r.body[0].moderation_status === 'held' && r.body[0].status === 'open' && r.body[0].pay_min_inr === 800 && r.body[0].pay_max_inr === 800, 'S2-74: the owner reads the held job (single pay amount)', r.body);
    for (const [who, tok] of [['a seeker', W.token], ['another employer', O.token]]) {
      r = await get('jobs?select=id&id=eq.' + job1, tok);
      check(r.status === 200 && r.body.length === 0, 'S2-74: ' + who + ' reads nothing of a held job', r);
    }
    r = await anon('GET', '/rest/v1/jobs?select=id');
    check(r.status === 401, 'S2-74: anon cannot read jobs', r);
    r = await get('employer_profiles?select=user_id,display_label&user_id=eq.' + A.id, W.token);
    check(r.status === 200 && r.body.length === 0, 'S2-66: a seeker reads no row of an employer whose only job is held', r);
    r = await rpc('apply_to_job', W.token, { p_job_id: job1 });
    check(isErr(r, 404, 'JOB_NOT_FOUND'), 'S2-34: apply_to_job on a held job is JOB_NOT_FOUND (HTTP 404)', r);
    r = await get('notifications?select=type,payload&order=created_at', A.token);
    check(r.status === 200 && r.body.some((n) => n.type === 'job_held' && JSON.stringify(Object.keys(n.payload)) === '["job_id"]'), 'S2-75: job_held notification, payload is the job id only', r.body);

    // ---------- errors over HTTP ----------
    console.log('\n[post_job: errors]');
    const SENT = 'ZZSENT-api';
    const cases = [
      ['INVALID_PAY', 'amount', { pay_min_inr: SENT + '800' }],
      ['INVALID_PAY', 'range', { pay_min_inr: 800, pay_max_inr: 900 }],
      ['INVALID_PAY', 'amount', { pay_min_inr: 50001 }],
      ['INVALID_SCHEDULE', 'start', { start_at: SENT }],
      ['INVALID_SCHEDULE', 'order', { end_at: iso(2 * D) }],
      ['INVALID_TEXT', 'title', { title: 'ab' }],
      ['INVALID_TEXT', 'description', { description: SENT + 'x'.repeat(2000) }],
      ['INVALID_CATEGORY', 'category_slug', { category_slug: SENT }],
      ['INVALID_COUNTS', 'needed_count', { needed_count: 0 }],
      ['INVALID_PLACE', 'conflict', { lat: 9.595, lng: 76.53 }],
      ['INVALID_ADDRESS', 'required', { use_profile_place: false, lat: 9.595, lng: 76.53, site_kind: 'private_or_home' }],
      ['UNKNOWN_FIELD', 'photo_path', { photo_path: SENT + '/x.webp' }],
      ['UNKNOWN_FIELD', 'status', { status: 'filled' }],
      ['START_OUT_OF_RANGE', 'lead:120', { start_at: iso(30 * 60e3), end_at: iso(30 * 60e3 + 4 * H) }],
      ['START_OUT_OF_RANGE', 'horizon:60', { start_at: iso(61 * D), end_at: iso(61 * D + 4 * H) }],
      ['NEW_EMPLOYER_LIMIT', 'hours', { end_at: iso(3 * D + 25 * H) }],
      ['NEW_EMPLOYER_LIMIT', 'slots:5', { needed_count: 5, backup_count: 1 }],
      ['OUTSIDE_PILOT_AREA', undefined, { use_profile_place: false, lat: 28.6, lng: 77.2, site_kind: 'business_premises' }],
    ];
    for (const [msg, hint, over] of cases) {
      r = await post(A, over);
      check(isErr(r, 422, msg, hint) && r.body.code === 'PT422' && !r.text.includes('ZZSENT') && !r.text.includes('800'), 'HTTP 422 ' + msg + (hint ? ' hint ' + hint : '') + ' (stable code, no echo, never a raw 22/23 error)', r);
    }
    r = await rpc('post_job', A.token, { p_job: job(), p_client_request_id: null });
    check(isErr(r, 422, 'INVALID_PAYLOAD', 'client_request_id'), 'a missing request id: HTTP 422 INVALID_PAYLOAD, not a raw not-null error', r);
    r = await get('jobs?select=id&employer_id=eq.' + A.id, A.token);
    check(r.body.length === 1, 'S2-07: no refused call left a row (still exactly one job)', r.body);

    // ---------- blocked text, landmark, day limit ----------
    console.log('\n[post_job: screening, limits, pay flags]');
    r = await post(A, { description: 'Pay a registration fee to start' });
    check(r.status === 200 && r.body.ok === false && r.body.code === 'POLICY' && r.body.moderation === 'blocked', 'S2-30: a blocked text is HTTP 200 {ok:false, code:POLICY, moderation:blocked}', r);
    r = await post(A, { requirements: 'registration fee; neat clothes' });
    check(r.status === 200 && r.body.code === 'POLICY', 'Q36: the requirements text is screened', r);
    r = await post(A, { use_profile_place: false, lat: 9.595, lng: 76.53, address_hint: 'Gate 2, call 98765 43210' });
    check(r.status === 200 && r.body.ok === false && r.body.code === 'TEXT_REJECTED' && !r.text.includes('98765'), 'S2-32/Q49: a landmark with a phone number is TEXT_REJECTED and not echoed', r);
    r = await post(A, { use_profile_place: false, lat: 9.595, lng: 76.53, address_hint: 'see http://example.com/x' });
    check(r.status === 200 && r.body.code === 'TEXT_REJECTED', 'Q49: a landmark with a link is TEXT_REJECTED', r);
    r = await rpc('get_me', A.token);
    check(r.body.employer.posts_left_today === 1, 'Q44: four blocked attempts did not use a post of the day', r.body.employer);
    r = await post(A, { title: 'Cheap helper wanted', pay_min_inr: 399, start_at: iso(4 * D), end_at: iso(4 * D + 8 * H) });
    const job2 = r.body.job_id;
    check(r.status === 200 && r.body.ok === true && r.body.pay_flag === 'low' && r.body.warnings.includes('pay_low'), 'S2-51: Rs 399 a day is allowed and flagged low (returned)', r);
    r = await post(A, { title: 'Third try today' });
    check(isErr(r, 429, 'RATE_LIMITED', 'post_job'), 'S2-20: the third post in a day is HTTP 429 RATE_LIMITED for a new employer', r);

    // ---------- cancel (G17) ----------
    console.log('\n[cancel_job with nobody confirmed (G17)]');
    r = await rpc('cancel_job', W.token, { p_job_id: job2, p_reason_code: 'other' });
    check(isErr(r, 404, 'NOT_FOUND'), 'S2-76: another user cannot cancel it (HTTP 404)', r);
    r = await rpc('cancel_job', A.token, { p_job_id: job2, p_reason_code: 'ZZSENT' });
    check(isErr(r, 422, 'INVALID_REASON') && !r.text.includes('ZZSENT'), 'S2-76: an unknown reason is HTTP 422 INVALID_REASON, not echoed', r);
    r = await rpc('cancel_job', A.token, { p_job_id: job2, p_reason_code: 'no_longer_needed' });
    check(r.status === 200 && r.body.status === 'cancelled' && r.body.tier === 0 && r.body.compensation_per_worker_inr === 0, 'S2-76: the owner cancels a held post with nobody confirmed: tier 0, no compensation', r);
    r = await get('jobs?select=status,cancel_reason_code&id=eq.' + job2, A.token);
    check(r.body[0].status === 'cancelled', 'S2-76: the post is cancelled for the owner', r.body);
    r = await rpc('cancel_job', A.token, { p_job_id: job2, p_reason_code: 'other' });
    check(isErr(r, 409, 'INVALID_STATE'), 'S2-76: a second cancel is HTTP 409 INVALID_STATE', r);
    r = await rpc('my_compensation', A.token, {});
    check(r.status === 200 && r.body.employer.items.length === 0 && r.body.employer.owed_total_inr === 0, 'S2-76: no compensation record exists (read through my_compensation, the table is closed since slice 5a)', r.body);

    // ---------- household: sentinel run ----------
    console.log('\n[household sentinel run (S2-46)]');
    r = await post(Hh, { site_kind: 'private_or_home', title: 'Help at home' });
    const jobH = r.body.job_id;
    check(r.status === 200 && r.body.ok === true && r.body.moderation === 'held' && r.body.location_exposure === 'approx', 'S2-41: a household job from the saved place is approx and held', r);
    const leakScan = (label, text) => check(!text.includes(SENT_ADDR) && !text.includes(SENT_NAME) && !/9\.5712|76\.5513/.test(text), 'S2-46: ' + label + ' contains no address note, household name or typed pin', text.slice(0, 200));
    leakScan('the post response', r.text);
    r = await rpc('get_me', Hh.token);
    check(r.body.employer.display_label !== SENT_NAME && /^(Home in .+|Private home)$/.test(r.body.employer.display_label), 'S2-46: the employer-facing label is "Home in <area>" ("Private home" without an area), never the name', r.body.employer);
    r = await get('jobs?select=id,title,description,public_location,public_radius_m,location_exposure,site_kind,area_id,status,moderation_status&employer_id=eq.' + Hh.id, Hh.token);
    leakScan('the owner jobs read', r.text);
    r = await get('notifications?select=type,payload', Hh.token);
    leakScan('the held notification', r.text);
    r = await post(Hh, { use_profile_place: true, lat: 9.5712 });
    check(r.status === 422 && !r.text.includes(SENT_ADDR) && !/9\.5712/.test(r.text.replace('"INVALID_PLACE"', '')), 'S2-46: an error body holds no sentinel either', r.text);

    // ---------- admin: aal1 versus aal2 ----------
    console.log('\n[admin site: sign-in and who may call]');
    const admin = await createAdmin({ email: 'api-admin@local.test' });
    adminCreated = admin.id; created.push(admin.id);
    r = await rpc('get_my_admin_role', admin.token);
    check(r.status === 200 && JSON.stringify(r.body) === '[{"role":"admin"}]', 'S2-60: an aal2 admin session gets its own role (only)', r);
    let s1 = await http('POST', '/auth/v1/token?grant_type=password', { body: { email: 'api-admin@local.test', password: admin.password } });
    r = await rpc('get_my_admin_role', s1.body.access_token);
    check(r.status === 200 && JSON.stringify(r.body) === '[]', 'S2-60: the same admin at aal1 gets an empty result', r);
    r = await rpc('admin_list_held_jobs', s1.body.access_token, {});
    check(isErr(r, 403, 'FORBIDDEN') && r.body.code === 'PT403', 'S2-65: the same admin at aal1 is refused with HTTP 403 FORBIDDEN', r);
    r = await rpc('admin_verify_employer', W.token, { p_employer_id: A.id, p_verified: true });
    check(isErr(r, 403, 'FORBIDDEN'), 'S2-65: a normal user is refused (HTTP 403 FORBIDDEN)', r);
    r = await rpc('admin_approve_job', admin.token, { p_job_id: crypto.randomUUID() });
    check(isErr(r, 404, 'NOT_FOUND'), 'approve: an unknown job is HTTP 404 NOT_FOUND', r);
    r = await rpc('admin_list_held_jobs', undefined, {});
    check(r.status === 401, 'S2-65: no token at all is HTTP 401', r);

    // ---------- admin reads and reveal ----------
    console.log('\n[admin reads]');
    r = await rpc('admin_list_held_jobs', admin.token, {});
    const heldA = r.body && r.body.items && r.body.items.find((i) => i.job_id === job1), heldH = r.body && r.body.items && r.body.items.find((i) => i.job_id === jobH);
    check(r.status === 200 && heldA && heldH && heldA.phone_masked && MASK.test(heldA.phone_masked) && heldA.employer_id === A.id, 'held queue: lists both held jobs with a masked phone', r.text.slice(0, 300));
    check(!r.text.includes(SENT_ADDR) && !r.text.includes('Market Road') && !r.text.includes(PH.A) && !/9\.5712|76\.5513|lat|lng|address/i.test(JSON.stringify(Object.keys(heldA))), 'held queue: no address, pin or full phone', Object.keys(heldA));
    check(r.body.items.every((i, n, a) => n === 0 || new Date(a[n - 1].start_at) <= new Date(i.start_at)), 'held queue: soonest start first', r.body.items.map((i) => i.start_at));
    r = await rpc('admin_list_employers_to_verify', admin.token, {});
    check(r.status === 200 && r.body.items.some((i) => i.employer_id === A.id && MASK.test(i.phone_masked) && i.held_jobs === 1) && !r.text.includes(PH.A), 'employer queue: unverified employers with a masked phone and held count', r.text.slice(0, 200));
    r = await rpc('admin_reveal_phone', admin.token, { p_employer_id: A.id, p_purpose: 'browse' });
    check(isErr(r, 422, 'INVALID_PURPOSE'), 'reveal: only the purpose verify is allowed (HTTP 422 INVALID_PURPOSE)', r);
    r = await rpc('admin_reveal_phone', admin.token, { p_employer_id: A.id, p_purpose: 'verify' });
    check(r.status === 200 && r.body.phone === '+' + PH.A, 'reveal: one employer full number', r);
    r = await rpc('admin_reveal_phone', W.token, { p_employer_id: A.id, p_purpose: 'verify' });
    check(isErr(r, 403, 'FORBIDDEN') && !r.text.includes(PH.A), 'reveal: refused for a non-admin (no number in the error)', r);

    // ---------- verify, approve, remove, notifications ----------
    console.log('\n[verify, approve, remove]');
    r = await rpc('admin_verify_employer', admin.token, { p_employer_id: A.id, p_verified: true, p_note: 'call 98765 43210' });
    check(isErr(r, 422, 'INVALID_NOTE') && !r.text.includes('98765'), 'verify: a note with a phone number is INVALID_NOTE and not echoed', r);
    r = await rpc('admin_verify_employer', admin.token, { p_employer_id: A.id, p_verified: true, p_note: 'met in person', p_assisted: true });
    check(r.status === 200 && r.body.ok === true && r.body.verified === true && r.body.changed === true, 'S2-61: verify an employer', r);
    r = await rpc('admin_verify_employer', admin.token, { p_employer_id: A.id, p_verified: true });
    check(r.status === 200 && r.body.changed === false, 'S2-61: verifying again is a no-op', r);
    r = await rpc('get_me', A.token);
    check(r.body.employer.verification_level === 'verified' && r.body.employer.tier === 'verified' && r.body.employer.min_lead_minutes === 60 && r.body.employer.next_post_reviewed === false, 'S2-62: get_me shows verified, a 60 minute lead, no review', r.body.employer);
    r = await get('jobs?select=moderation_status&id=eq.' + job1, A.token);
    check(r.body[0].moderation_status === 'held', 'S2-62: verifying does not release the already held job', r.body);
    r = await post(A, { title: 'Second wedding shift', start_at: iso(2 * H), end_at: iso(2 * H + 6 * H) });
    const job3 = r.body.job_id;
    check(r.status === 200 && r.body.moderation === 'clear' && r.body.location_exposure === 'exact', 'S2-62/S2-42: after verification the next post is live, 60 minutes lead, exact pin', r);
    r = await get('jobs?select=id&id=eq.' + job3, W.token);
    check(r.body.length === 1, 'S2-01/S2-74: a seeker reads the live job', r.body);
    r = await rpc('admin_approve_job', admin.token, { p_job_id: job1 });
    check(r.status === 200 && r.body.ok === true && r.body.changed === true, 'S2-63: approve a held job', r);
    r = await rpc('admin_approve_job', admin.token, { p_job_id: job1 });
    check(r.status === 200 && r.body.changed === false, 'S2-63: a second approval is idempotent', r);
    r = await get('jobs?select=id&id=eq.' + job1, W.token);
    check(r.body.length === 1, 'S2-74: after approval a seeker reads the job', r.body);
    r = await get('employer_profiles?select=user_id,display_label&user_id=eq.' + A.id, W.token);
    check(r.body.length === 1, 'S2-66: and the employer row', r.body);
    r = await rpc('admin_approve_job', admin.token, { p_job_id: jobH });
    check(r.status === 200 && r.body.changed === true, 'approve the household job', r);
    r = await rpc('nearby_jobs', W.token, { p_lat: 9.5712, p_lng: 76.5513, p_radius_m: 30000 });
    check(r.status === 200 && Array.isArray(r.body) && r.body.some((j) => j.job_id === jobH), 'S2-46: the household job is in the seeker feed', r.text.slice(0, 200));
    leakScan('the seeker feed', r.text);
    r = await get('employer_profiles?select=user_id,display_label', W.token);
    leakScan('the seeker employer_profiles read', r.text);
    r = await rpc('admin_remove_job', admin.token, { p_job_id: job1, p_reason_code: 'ZZSENT' });
    check(isErr(r, 422, 'INVALID_REASON') && !r.text.includes('ZZSENT'), 'remove: a bad reason is HTTP 422 INVALID_REASON, not echoed', r);
    r = await rpc('admin_remove_job', admin.token, { p_job_id: job1, p_reason_code: 'duplicate' });
    check(r.status === 200 && r.body.changed === true, 'S2-64: remove a job', r);
    r = await get('jobs?select=id&id=eq.' + job1, W.token);
    check(r.body.length === 0, 'S2-74: a removed job is invisible to a seeker', r.body);
    r = await get('jobs?select=moderation_status&id=eq.' + job1, A.token);
    check(r.body.length === 1 && r.body[0].moderation_status === 'removed', 'S2-74: and still readable by its owner as removed', r.body);
    r = await get('notifications?select=type,payload&order=created_at', A.token);
    const types = r.body.map((n) => n.type);
    check(types.includes('job_published') && types.includes('job_removed') && r.body.every((n) => Object.keys(n.payload).every((k) => k === 'job_id')) &&
          !r.text.includes('duplicate'), 'Q39: the employer has job_published and job_removed notifications, ids only, no reason', r.body);
    r = await rpc('admin_approve_job', admin.token, { p_job_id: job1 });
    check(isErr(r, 409, 'INVALID_STATE'), 'S2-63: a removed job cannot be approved (HTTP 409)', r);

    // ---------- reject, categories, audit ----------
    console.log('\n[reject, categories, audit]');
    r = await rpc('admin_reject_employer', admin.token, { p_employer_id: O.id, p_reason_code: 'ZZSENT' });
    check(isErr(r, 422, 'INVALID_REASON'), 'reject: an unknown reason is INVALID_REASON', r);
    r = await rpc('admin_reject_employer', admin.token, { p_employer_id: O.id, p_reason_code: 'not_met', p_note: 'no show' });
    check(r.status === 200 && r.body.rejected === true, 'reject an employer', r);
    r = await rpc('admin_list_employers_to_verify', admin.token, {});
    check(!r.body.items.some((i) => i.employer_id === O.id), 'a rejected employer leaves the verification queue', r.body.items.map((i) => i.employer_id));
    r = await rpc('admin_upsert_category', W.token, { p_slug: 'zz_api_cat', p_label_en: 'API test thing' });
    check(isErr(r, 403, 'FORBIDDEN'), 'category: a non-admin is refused', r);
    r = await rpc('admin_upsert_category', admin.token, { p_slug: 'zz_api_cat', p_label_en: 'API test thing', p_sort_order: 950, p_is_active: true });
    check(r.status === 200 && r.body.created === true, 'category: created', r);
    r = await get('categories?select=slug,label_en&slug=eq.zz_api_cat', W.token);
    check(r.body.length === 1 && r.body[0].label_en === 'API test thing', 'D23: a seeker reads the new category at once (no app release)', r.body);
    r = await post(F, { category_slug: 'zz_api_cat' });
    check(r.status === 200 && r.body.ok === true, 'a new category can be posted to', r);
    r = await rpc('admin_upsert_category', admin.token, { p_slug: 'zz_api_cat', p_label_en: 'API test thing', p_is_active: false });
    check(r.status === 200 && r.body.is_active === false, 'category: switched off', r);
    r = await get('categories?select=slug&slug=eq.zz_api_cat', W.token);
    check(r.body.length === 0, 'category: an inactive one leaves the pickers', r.body);
    r = await post(F, { category_slug: 'zz_api_cat', title: 'After switching off' });
    check(isErr(r, 422, 'INVALID_CATEGORY'), 'category: and cannot be posted to', r);
    r = await rpc('admin_list_categories', admin.token, {});
    check(r.status === 200 && r.body.items.some((c) => c.slug === 'zz_api_cat' && c.is_active === false && c.jobs_count === 1), 'admin_list_categories: includes the switched-off one with its job count', r.text.slice(0, 200));
    r = await rpc('admin_list_audit', admin.token, { p_limit: 5 });
    check(r.status === 200 && r.body.items.length === 5 && r.body.next_cursor, 'audit list: limit and cursor', r.text.slice(0, 200));
    const page1 = r.body;
    r = await rpc('admin_list_audit', admin.token, { p_limit: 5, p_cursor: page1.next_cursor });
    check(r.status === 200 && r.body.items.length === 5 && r.body.items[0].id < page1.items[4].id, 'audit list: the next page continues below the cursor', r.text.slice(0, 200));
    r = await rpc('admin_list_audit', admin.token, { p_limit: 200 });
    const auditText = r.text;
    check(r.body.items.some((i) => i.action === 'reveal_phone' && i.target_id === A.id && JSON.stringify(i.details) === '{"purpose":"verify"}') &&
          r.body.items.some((i) => i.action === 'verify_employer' && JSON.stringify(i.details) === '{"assisted":true,"note_present":true}') &&
          r.body.items.some((i) => i.action === 'remove_job' && i.target_id === job1) && r.body.items.some((i) => i.action === 'reject_employer' && i.target_id === O.id) &&
          r.body.items.some((i) => i.action === 'upsert_category' && i.target_id === 'zz_api_cat'), 'S2-67: every admin action above is in the audit log with codes only', r.body.items.slice(0, 3));
    check(!/9199999|met in person|no show|API test thing/.test(auditText), 'audit rows hold no phone, note text or category label', null);
    r = await rpc('admin_list_audit', admin.token, { p_limit: 0 });
    check(isErr(r, 422, 'INVALID_LIMIT'), 'audit list: a bad limit is a stable error', r);

    // ---------- runbook snippets, exactly as written in docs/ADMIN_RUNBOOK.md ----------
    console.log('\n[ADMIN_RUNBOOK snippets through psql]');
    const md = fs.readFileSync(path.join(ROOT, 'docs', 'ADMIN_RUNBOOK.md'), 'utf8');
    const snip = (name) => { const m = md.match(new RegExp('```sql\\r?\\n-- @snippet ' + name + '\\r?\\n([\\s\\S]*?)```')); if (!m) throw new Error('snippet ' + name + ' not found'); return m[1]; };
    const fill = (sql, o = {}) => sql.split('<ADMIN_ID>').join(admin.id).split('<EMPLOYER_ID>').join(o.emp || '').split('<JOB_ID>').join(o.job || '');
    r = await post(E, { title: 'Echo first job' });
    const jobE1 = r.body.job_id; const rE2 = await post(E, { title: 'Echo second job', start_at: iso(2.5 * D), end_at: iso(2.5 * D + 6 * H) }); const jobE2 = rE2.body.job_id;
    check(jobE1 && jobE2, 'fixture: employer E has two held jobs', [r.text, rE2.text]);
    let out = psql(snip('Q1'));
    check(out.includes(E.id) && out.includes(F.id) && !out.includes(PH.E) && /\+91 [0-9]{2}xxx xx[0-9]{3}/.test(out), 'Q1 runs: lists employers waiting, phone masked', out.slice(0, 200));
    out = psql(snip('Q2'));
    check(out.includes(jobE1) && out.includes(jobE2) && out.indexOf(jobE2) < out.indexOf(jobE1) && !/Temple Road/.test(out), 'Q2 runs: held jobs, soonest start first (E2 before E1), no address', out.slice(0, 300));
    out = psql(fill(snip('P'), { emp: E.id }));
    check(out.includes('"phone": "+' + PH.E + '"'), 'snippet P runs: reveals one number', out);
    out = psql(fill(snip('V'), { emp: E.id }));
    check(/"changed": true/.test(out) && /"verified": true/.test(out), 'snippet V runs: employer verified', out);
    out = psql(fill(snip('A'), { job: jobE1 }));
    check(/"changed": true/.test(out), 'snippet A runs: job approved', out);
    out = psql(fill(snip('R'), { job: jobE2 }));
    check(/"changed": true/.test(out), 'snippet R runs: job removed', out);
    out = psql(fill(snip('X'), { emp: F.id }));
    check(/"rejected": true/.test(out), 'snippet X runs: employer rejected', out);
    out = psql(fill(snip('C')));
    check(/"created": true/.test(out), 'snippet C runs: category added', out);
    out = psql(snip('Q3'));
    check(['verify_employer', 'approve_job', 'remove_job', 'reject_employer', 'reveal_phone', 'upsert_category'].every((a) => out.includes(a)) && out.includes('admin'), 'Q3 runs: the audit rows of the snippets are there', out.slice(0, 300));
    let denied = false; try { psql(fill(snip('A'), { job: jobE1 }).replace('aal2', 'aal1')); } catch (e) { denied = /FORBIDDEN/.test(String(e.stderr || e.message)); }
    check(denied, 'a snippet with an aal1 claim is refused (FORBIDDEN) and rolls back', null);
  } catch (e) {
    failed++; failures.push('exception: ' + e.message); console.log('  FAIL exception ' + (e.stack || e.message));
  } finally {
    try { const ids = [...created, ...idsOfPhones()]; for (const id of ids) await deleteAuthUser(id); cleanup([...new Set(ids)]); dropCats(); } catch (e) { console.log('  (cleanup problem: ' + e.message + ')'); }
  }
  console.log('\n' + passed + ' passed, ' + failed + ' failed');
  if (failed) { console.log('FAILED: ' + failures.join(' | ')); process.exit(1); }
})();
