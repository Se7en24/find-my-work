'use strict';
// Slice 4 API CONTRACT test: apply (note codes, cut-off), list_applicants, my_applications, decide, confirm, previews, removal rules, application-aware get_job, applications closed to direct reads, employer and worker leak scans, both surface registries.
// runbook snippets. Users are created with the local service key (phone + password) so no extra OTP numbers are needed; behaviour under test always uses
// the user's own access token. The admin signs in with a real TOTP second factor (aal2).
//   node tests/api/slice4_apply.test.js   (part of npm run test:api)
// Needs the LOCAL stack running. Refuses to run against anything that is not 127.0.0.1 / localhost. Test rows are removed at the start and the end.
const { execSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const { createAdmin, localKeys, totp } = require('../../scripts/local/create_admin_user.js');

const ROOT = path.join(__dirname, '..', '..');
const DOCKER_BIN = process.env.LOCALAPPDATA ? path.join(process.env.LOCALAPPDATA, 'Programs', 'DockerDesktop', 'resources', 'bin') : '';
const K = localKeys();
const PASS = 'Api-test-pass-1!';
const PH = { EV: '919999906301', EN: '919999906302', EH: '919999906303', EX: '919999906304', W1: '919999906305', W2: '919999906306', W3: '919999906307', W4: '919999906308', W5: '919999906309', UN: '919999906310', ST: '919999906311' };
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
function dropCats() { /* this test creates no categories */ }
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
const { makeScanner } = require('./lib/leak_scan.js');
const keysOf = (o) => Object.keys(o).sort().join();
const APPLICANT_KEYS = ['application_id', 'applied_at', 'attendance', 'attendance_marked_at', 'backup_position', 'can_correct_until', 'can_rate', 'rate_until', 'rated', 'can_swap', 'can_unaccept', 'confirmed_coming_at', 'contact_state', 'decided_at', 'disputed', 'display_name', 'jobs_done', 'notes', 'rating_avg', 'rating_count', 'reliability_label', 'said_yes', 'status', 'worker_id'].sort().join();
const MY_KEYS = ['was_booked', 'flag_at', 'paid_state', 'rated', 'can_rate', 'rate_until', 'dispute_state', 'can_dispute', 'application_id', 'applied_at', 'awaiting_completion', 'bucket', 'can_confirm', 'cancel_action', 'closed_automatically', 'closed_reason', 'compensation_id', 'compensation_inr', 'compensation_status', 'completed_at', 'confirmed_at', 'contact_allowed', 'contact_expires_at', 'decided_at', 'employer_id', 'employer_name', 'job', 'job_id', 'moved_up', 'notes', 'outcome', 'rescue_day', 'standby_position', 'status'].sort().join();
const MY_JOB_KEYS = ['area_name', 'category_slug', 'end_at', 'job_status', 'location_exposure', 'pay_max_inr', 'pay_min_inr', 'pay_type', 'start_at', 'title', 'under_review'].sort().join();
const FORBIDDEN_KEYS = ['seeker_id', 'phone', 'phone_e164', 'whatsapp_url', 'photo_path', 'cancel_kind', 'apply_count', 'message', 'area_id', 'area_name', 'date_of_birth', 'reliability', 'scored_events', 'no_shows', 'late_cancels'];
const empScan = makeScanner(), wrkScan = makeScanner();            // employer-facing bodies and worker-facing bodies
const jobBody = (over) => ({ title: 'Waiter for a wedding', description: 'Help serve guests.', category_slug: 'catering_waiter', pay_type: 'per_day', pay_min_inr: 800,
  start_at: iso(3 * D), end_at: iso(3 * D + 8 * H), site_kind: 'business_premises', needed_count: 2, use_profile_place: true, ...over });
const post = (u, over) => rpc('post_job', u.token, { p_job: jobBody(over), p_client_request_id: crypto.randomUUID() });
// slice 7 round 2: employer_id / worker_id are the only person ids a response may carry (rule asserted in tests/api/slice7_deletion.test.js); they are removed before the sentinel scan
const PERSON_ID = /"(employer_id|worker_id)": ?("[0-9a-f-]{36}"|null),?/g;
const E = async (label, tok, fn, args) => { const r = await rpc(fn, tok, args || {}); empScan.scan(label + ' ' + fn, r.text.replace(PERSON_ID, '')); return r; };
const Wk = async (label, tok, fn, args) => { const r = await rpc(fn, tok, args || {}); wrkScan.scan(label + ' ' + fn, r.text.replace(PERSON_ID, '')); return r; };
const hasForbidden = (o) => JSON.stringify(o).match(new RegExp('"(' + FORBIDDEN_KEYS.join('|') + ')"')) !== null;

require('./lib/gate.js').setGate(psql, false);      // D30: this file describes the rules without the approval gate
(async () => {
  console.log('API contract test (slice 4: apply, decide, lists, previews) against ' + K.url);
  const orphans = psql("select id from public.profiles p where display_name like 'Api %' and not exists (select 1 from auth.users u where u.id = p.id)").trim();
  const oldIds = [...idsOfPhones(), ...(orphans ? orphans.split('\n').map((x) => x.trim()).filter(Boolean) : [])];
  for (const id of oldIds) await deleteAuthUser(id);
  cleanup(oldIds); dropCats();
  const created = [];
  try {
    const EV = await newUser(PH.EV), EN = await newUser(PH.EN), EH = await newUser(PH.EH), EX = await newUser(PH.EX);
    const W1 = await newUser(PH.W1), W2 = await newUser(PH.W2), W3 = await newUser(PH.W3), W4 = await newUser(PH.W4), W5 = await newUser(PH.W5), UN = await newUser(PH.UN);
    created.push(EV.id, EN.id, EH.id, EX.id, W1.id, W2.id, W3.id, W4.id, W5.id, UN.id);
    await onboard(EV, 'EV', 'Shop Verified', 'shop', 'Market Road', 9.595, 76.53);
    await onboard(EN, 'EN', 'Shop Newbie', 'restaurant', 'Temple Road', 9.601, 76.54);
    await onboard(EH, 'EH', SENT_NAME, 'household', SENT_ADDR, 9.5712, 76.5513);
    await onboard(EX, 'EX', 'Other Shop', 'shop', 'Side Road', 9.6, 76.52);
    for (const w of [W1, W2, W3, W4, W5]) { await onboard(w, w.phone.slice(-3)); const r = await rpc('set_seeker_area', w.token, { p_area_id: 1 }); if (r.status !== 200) throw new Error('area ' + r.text); }
    psql(`select app_private.set_employer_verified('${EV.id}'), app_private.set_employer_verified('${EX.id}')`);
    const names = { [W1.id]: 'Arun Kumarsentinel', [W2.id]: 'anu  m', [W3.id]: 'Ravi', [W4.id]: '9876543210', [W5.id]: 'Divya Pillaisentinel' };
    for (const [id, n] of Object.entries(names)) psql(`update public.profiles set display_name = '${n}' where id = '${id}'`, 'supabase_admin');
    psql(`update public.profiles set photo_path = '${W1.id}/bbbbbbbb-3333-4333-8333-bbbbbbbbbbbb.webp' where id = '${W1.id}'`, 'supabase_admin');
    for (const [label, v] of [['worker photo', 'bbbbbbbb-3333-4333-8333-bbbbbbbbbbbb'], ['worker last name', 'Kumarsentinel'], ['worker last name 5', 'Pillaisentinel'], ['cancel_kind key', 'cancel_kind'], ['apply_count key', 'apply_count'], ['seeker_id key', 'seeker_id'],
      ['worker id W1', W1.id], ['worker id W2', W2.id], ['worker id W3', W3.id], ['worker id W5', W5.id], ['employer id EV', EV.id], ['employer id EN', EN.id], ['employer id EH', EH.id]]) empScan.addSentinel(label, v);
    for (const w of [W1, W2, W3, W4, W5]) { empScan.addSentinel('worker phone ' + w.phone.slice(-3), w.phone); empScan.addSentinel('worker phone tail ' + w.phone.slice(-3), w.phone.slice(2)); }
    for (const [label, v] of [['address note', SENT_ADDR], ['household real name', SENT_NAME], ['employer id EV', EV.id], ['employer id EN', EN.id], ['employer id EH', EH.id], ['worker id W1', W1.id], ['worker id W2', W2.id]]) wrkScan.addSentinel(label, v);
    for (const p of [PH.EV, PH.EN, PH.EH, PH.EX, PH.W1, PH.W2, PH.W3, PH.W4, PH.W5]) { wrkScan.addSentinel('phone ' + p.slice(-3), p); wrkScan.addSentinel('phone tail ' + p.slice(-3), p.slice(2)); }
    for (const s of [empScan, wrkScan]) { s.addSentinel('cancel reason code unsafe', 'unsafe'); s.addSentinel('reason_code field', 'reason_code'); s.addSentinel('cancel_reason name', 'cancel_reason'); }

    // ---------- fixtures ----------
    const day = (n) => iso(n * D + 3 * H);
    let r = await post(EV, { title: 'Counter helper', start_at: day(4), end_at: iso(4 * D + 9 * H), needed_count: 2, backup_count: 1, pay_min_inr: 900 }); const jV = r.body.job_id;
    check(r.status === 200 && r.body.moderation === 'clear', 'fixture: a verified employer posts a job (N=2, B=1)', r.body);
    r = await post(EN, { title: 'Newbie shop job', start_at: day(5), end_at: iso(5 * D + 9 * H), needed_count: 1, backup_count: 0 }); const jN = r.body.job_id;
    check(r.status === 200 && r.body.moderation === 'held', 'fixture: a new employer posts (held)', r.body);
    psql(`update public.jobs set moderation_status = 'clear' where id = '${jN}'`);
    r = await rpc('post_job', EH.token, { p_job: jobBody({ title: 'Home help', start_at: day(6), end_at: iso(6 * D + 9 * H), site_kind: 'private_or_home', needed_count: 1, backup_count: 0 }), p_client_request_id: crypto.randomUUID() }); const jH = r.body.job_id;
    check(r.status === 200, 'fixture: a household posts', r.body);
    psql(`update public.jobs set moderation_status = 'clear' where id = '${jH}'`);

    // ---------- apply ----------
    console.log('\n[apply: note codes, errors]');
    r = await Wk('W1', W1.token, 'apply_to_job', { p_job_id: jV, p_message: 'reach_on_time,have_bike' });
    check(r.status === 200 && keysOf(r.body) === 'application_id,ok,standby_only' && r.body.ok === true && r.body.standby_only === false, 'apply: answer keys are exactly application_id, ok, standby_only', r.body);
    const a1 = r.body.application_id;
    await new Promise((res) => setTimeout(res, 50));
    r = await Wk('W2', W2.token, 'apply_to_job', { p_job_id: jV, p_message: 'have_experience' }); const a2 = r.body.application_id;
    r = await Wk('W3', W3.token, 'apply_to_job', { p_job_id: jV }); const a3 = r.body.application_id;
    r = await Wk('W5', W5.token, 'apply_to_job', { p_job_id: jV, p_message: 'have_bike' }); const a5 = r.body.application_id;
    r = await Wk('W4', W4.token, 'apply_to_job', { p_job_id: jV, p_message: 'call me on 98765 43210' });
    check(r.status === 200 && r.body.ok === false && r.body.code === 'MESSAGE_REJECTED', 'S4-Q4: free text is {ok:false, code:MESSAGE_REJECTED}', r.body);
    r = await Wk('W4', W4.token, 'apply_to_job', { p_job_id: jV, p_message: 'have_bike,nope' });
    check(r.body.code === 'MESSAGE_REJECTED', 'S4-Q4: an unknown code is refused', r.body);
    r = await Wk('W4', W4.token, 'apply_to_job', { p_job_id: jV });
    const a4 = r.body.application_id; check(r.status === 200 && a4, 'W4 applies with no note', r.body);
    r = await Wk('W1', W1.token, 'apply_to_job', { p_job_id: jV });
    check(isErr(r, 409, 'ALREADY_APPLIED'), 'ALREADY_APPLIED is HTTP 409', r);
    r = await Wk('EV own', EV.token, 'apply_to_job', { p_job_id: jV });
    check(r.status === 403 && r.body.message === 'OWN_JOB', 'an employer cannot apply to their own job (OWN_JOB 403)', r.body);
    r = await Wk('stranger', UN.token, 'apply_to_job', { p_job_id: jV });
    check(r.status === 412 || r.status === 404, 'an un-onboarded user cannot apply', r.status);
    r = await Wk('unknown', W1.token, 'apply_to_job', { p_job_id: crypto.randomUUID() });
    check(isErr(r, 404, 'JOB_NOT_FOUND'), 'an unknown job is 404 JOB_NOT_FOUND', r);

    // ---------- list_applicants ----------
    console.log('\n[list_applicants]');
    psql(`update public.applications set applied_at = now() - interval '5 hours' where id = '${a1}'; update public.applications set applied_at = now() - interval '4 hours' where id = '${a2}';
          update public.applications set applied_at = now() - interval '3 hours' where id = '${a3}'; update public.applications set applied_at = now() - interval '2 hours' where id = '${a4}'; update public.applications set applied_at = now() - interval '1 hour', message = 'call me on 9876543210' where id = '${a5}'`, 'supabase_admin');
    r = await E('EV', EV.token, 'list_applicants', { p_job_id: jV, p_limit: 50 });
    const L = r.body;
    check(r.status === 200 && keysOf(L) === 'counts,items,job,next_cursor,ok', 'list: exactly counts, items, job, next_cursor, ok', L && Object.keys(L));
    check(L.items.length === 5 && L.items.every((i) => keysOf(i) === APPLICANT_KEYS), 'list: every row has exactly the 21 documented keys (worker_id added in slice 7 round 2)', L.items[0] && Object.keys(L.items[0]));
    check(!hasForbidden(L.items), 'list: no seeker_id, phone, photo, area, message, cancel_kind, apply_count or score key anywhere');
    check(JSON.stringify(L.items.map((i) => i.display_name)) === JSON.stringify(['Arun K.', 'anu M.', 'Ravi', 'Worker', 'Divya P.']), 'A4: names are first name and initial only; a single word stays; a number name is Worker', L.items.map((i) => i.display_name));
    check(JSON.stringify(L.items.map((i) => i.application_id)) === JSON.stringify([a1, a2, a3, a4, a5]), 'order: oldest application first');
    check(JSON.stringify(L.items[0].notes) === '["reach_on_time","have_bike"]' && JSON.stringify(L.items[4].notes) === '[]', 'notes: only the fixed codes; old free text never comes out');
    check(L.items.every((i) => i.reliability_label === 'new'), 'the pill: every worker with no history is New');
    check(L.counts.pending === 5 && L.job.needed_count === 2 && L.job.backup_count === 1 && L.job.under_review === false, 'counts and the job header', L.counts);
    r = await E('other employer', EX.token, 'list_applicants', { p_job_id: jV });
    check(isErr(r, 404, 'NOT_FOUND'), 'another employer gets 404 NOT_FOUND', r);
    r = await E('worker', W1.token, 'list_applicants', { p_job_id: jV });
    check(isErr(r, 404, 'NOT_FOUND'), 'a worker gets 404 NOT_FOUND', r);
    r = await E('unknown', EV.token, 'list_applicants', { p_job_id: crypto.randomUUID() });
    check(isErr(r, 404, 'NOT_FOUND'), 'an unknown job gets the same 404', r);
    for (const [label, args, msg, hint] of [['limit 0', { p_limit: 0 }, 'INVALID_LIMIT', 'limit'], ['limit 51', { p_limit: 51 }, 'INVALID_LIMIT', 'limit'], ['bad status', { p_status: 'ZZSENT' }, 'INVALID_FILTER', 'status'], ['half a cursor', { p_after_id: crypto.randomUUID() }, 'INVALID_CURSOR', 'cursor']]) {
      r = await E('bad ' + label, EV.token, 'list_applicants', { p_job_id: jV, ...args });
      check(isErr(r, 422, msg, hint) && !r.text.includes('ZZSENT'), 'list: ' + label + ' is 422 ' + msg, r);
    }
    const ids = []; let cur = null, pages = 0;
    do { r = await E('page', EV.token, 'list_applicants', { p_job_id: jV, p_limit: 2, p_after_at: cur && cur.at, p_after_id: cur && cur.id }); ids.push(...r.body.items.map((i) => i.application_id)); cur = r.body.next_cursor; pages++; } while (cur && pages < 10);
    check(JSON.stringify(ids) === JSON.stringify([a1, a2, a3, a4, a5]) && pages === 3, 'paging: pages of 2 follow next_cursor (3 pages, no repeat, no gap)', [ids.length, pages]);

    // ---------- decide ----------
    console.log('\n[decide, contact states]');
    r = await E('EV', EV.token, 'decide_application', { p_application_id: a1, p_decision: 'accept' });
    check(r.status === 200 && keysOf(r.body) === 'application_id,backup_spots_left,confirmed_count,job_id,job_status,outcome,spots_left' && r.body.outcome === 'confirmed', 'decide: keys and outcome confirmed', r.body);
    r = await E('EV', EV.token, 'decide_application', { p_application_id: a2, p_decision: 'accept' }); check(r.body.outcome === 'confirmed' && r.body.job_status === 'filled', 'decide: second confirmed, job filled', r.body);
    r = await E('EV', EV.token, 'decide_application', { p_application_id: a3, p_decision: 'accept' }); check(r.body.outcome === 'backup', 'decide: third becomes a backup', r.body);
    r = await E('EV', EV.token, 'decide_application', { p_application_id: a4, p_decision: 'accept' });
    check(isErr(r, 409, 'JOB_FULL'), 'decide: a fourth accept is 409 JOB_FULL', r);
    r = await E('EV', EV.token, 'decide_application', { p_application_id: a5, p_decision: 'reject' }); check(r.body.outcome === 'rejected', 'decide: reject', r.body);
    r = await E('worker', W1.token, 'decide_application', { p_application_id: a4, p_decision: 'accept' });
    check(isErr(r, 404, 'NOT_FOUND'), 'a worker cannot decide (NOT_FOUND)', r);
    r = await E('EV', EV.token, 'list_applicants', { p_job_id: jV, p_limit: 50 });
    const byId = Object.fromEntries(r.body.items.map((i) => [i.application_id, i]));
    check(r.body.counts.confirmed === 2 && r.body.counts.backup === 1 && r.body.counts.pending === 1 && r.body.counts.closed === 1, 'counts after decisions', r.body.counts);
    check(byId[a1].contact_state === 'available' && byId[a3].contact_state === 'none' && byId[a4].contact_state === 'none', 'D4: a trusted employer has contact available from acceptance; backup and pending have none');
    check(byId[a3].backup_position === 1 && byId[a1].backup_position === null && byId[a1].can_unaccept === true, 'backup position 1; can_unaccept for a confirmed worker');
    check(!hasForbidden(r.body.items), 'still no forbidden key in the list');
    r = await E('EV', EV.token, 'list_applicants', { p_job_id: jV, p_status: 'backup' }); check(r.body.items.length === 1, 'the backup chip');
    // new employer: waiting for the worker
    r = await Wk('W1', W1.token, 'apply_to_job', { p_job_id: jN }); const n1 = r.body.application_id;
    r = await E('EN', EN.token, 'decide_application', { p_application_id: n1, p_decision: 'accept' }); check(r.body.outcome === 'confirmed', 'new employer accepts W1', r.body);
    r = await E('EN', EN.token, 'list_applicants', { p_job_id: jN }); check(r.body.items[0].contact_state === 'waiting_worker_confirm' && r.body.items[0].said_yes === false, 'D2: a new employer sees waiting_worker_confirm');
    r = await E('EN', EN.token, 'get_contact', { p_application_id: n1 });
    check(isErr(r, 403, 'WORKER_NOT_CONFIRMED'), 'D2: get_contact is 403 WORKER_NOT_CONFIRMED (no number in any list)', r);
    r = await Wk('W1', W1.token, 'confirm_attendance', { p_application_id: n1 });
    check(r.status === 200 && keysOf(r.body) === 'application_id,confirmed' && r.body.confirmed === true, 'D3: confirm answers application_id, confirmed', r.body);
    r = await E('EN', EN.token, 'list_applicants', { p_job_id: jN }); check(r.body.items[0].contact_state === 'available' && r.body.items[0].said_yes === true && r.body.items[0].confirmed_coming_at, 'D3: contact available, said_yes, confirmed_coming_at set');
    r = await rpc('get_contact', EN.token, { p_application_id: n1 });
    check(r.status === 200 && keysOf(r.body) === 'expires_at,phone_e164,via,whatsapp_url' && r.body.phone_e164 === '+' + PH.W1, 'get_contact: the employer now gets the number from get_contact only', r.status);
    r = await rpc('get_contact', W2.token, { p_application_id: a1 }); check(isErr(r, 404, 'NOT_FOUND'), 'get_contact: someone who is not a party gets 404', r);
    r = await rpc('get_contact', W5.token, { p_application_id: a5 }); check(isErr(r, 403, 'NOT_ACCEPTED'), 'F2: a rejected worker gets 403 NOT_ACCEPTED', r);
    r = await rpc('get_contact', W3.token, { p_application_id: a3 }); check(isErr(r, 403, 'NOT_ACCEPTED'), 'F2: a backup gets 403 NOT_ACCEPTED', r);

    // ---------- my_applications ----------
    console.log('\n[my_applications]');
    r = await Wk('W1', W1.token, 'my_applications', {});
    const M = r.body;
    check(r.status === 200 && keysOf(M) === 'as_of,counts,items,next_cursor,ok', 'my_applications: exactly as_of, counts, items, next_cursor, ok', M && Object.keys(M));
    check(M.items.length === 2 && M.items.every((i) => keysOf(i) === MY_KEYS && keysOf(i.job) === MY_JOB_KEYS), 'rows: exactly the 34 documented keys (employer_id added in slice 7 round 2) and the 11 job keys', M.items[0] && Object.keys(M.items[0]));
    check(!hasForbidden(M.items.map((i) => ({ ...i, job: { ...i.job, area_name: undefined } }))), 'rows: no phone, id of another user, photo or score key');
    check(M.counts.confirmed === 2 && M.counts.pending === 0, 'W1 has two confirmed bookings', M.counts);
    const mv = M.items.find((i) => i.application_id === a1);
    check(mv.bucket === 'confirmed' && mv.can_confirm === true && mv.cancel_action === 'cancel_booking' && mv.contact_allowed === true && mv.employer_name === 'Shop Verified', 'D1/D5: a confirmed booking: can_confirm, cancel_booking, contact_allowed (a flag only), the label', mv);
    r = await Wk('W3', W3.token, 'my_applications', { p_bucket: 'standby' });
    check(r.body.items.length === 1 && r.body.items[0].standby_position === 1 && r.body.items[0].can_confirm === false && r.body.items[0].cancel_action === 'leave_standby' && r.body.items[0].contact_allowed === false, 'B3: a backup sees Standby #1, cannot confirm, can leave, no contact', r.body.items[0]);
    r = await Wk('W5', W5.token, 'my_applications', { p_bucket: 'closed' });
    check(r.body.items.length === 1 && r.body.items[0].status === 'rejected' && r.body.items[0].cancel_action === null, 'closed bucket: the rejected application, no action', r.body.items[0]);
    r = await Wk('W4', W4.token, 'my_applications', { p_bucket: 'pending' });
    check(r.body.items.length === 1 && r.body.items[0].cancel_action === 'withdraw' && r.body.items[0].job.title === 'Counter helper', 'pending bucket: withdraw', r.body.items[0]);
    r = await Wk('W1', W1.token, 'my_applications', { p_bucket: 'weekly' }); check(isErr(r, 422, 'INVALID_FILTER', 'bucket'), 'a bad bucket is 422', r);
    r = await Wk('UN', UN.token, 'my_applications', {}); check(r.status === 412, 'un-onboarded is refused (412)', r.status);
    r = await Wk('W1', W1.token, 'my_applications', { p_limit: 1 });
    check(r.body.items.length === 1 && r.body.next_cursor && r.body.next_cursor.id, 'paging: a page of 1 has a next_cursor');
    r = await Wk('W1', W1.token, 'my_applications', { p_limit: 1, p_after_at: r.body.next_cursor.at, p_after_id: r.body.next_cursor.id });
    check(r.body.items.length === 1 && r.body.next_cursor === null, 'paging: the second page ends the list');

    // ---------- get_job: application-aware ----------
    console.log('\n[get_job: my application]');
    r = await Wk('W1 job', W1.token, 'get_job', { p_job_id: jV });
    check(r.status === 200 && r.body.my_application && r.body.my_application.status === 'accepted' && r.body.job_status === 'filled' && r.body.applications_open === false, 'W1 (accepted) opens the filled job: my_application accepted, applications_open false', r.body);
    psql(`update public.jobs set backup_filled = backup_count where id = '${jV}'`);
    const unknown = await Wk('unknown', W2.token, 'get_job', { p_job_id: crypto.randomUUID() });
    r = await Wk('stranger', UN.token, 'get_job', { p_job_id: jV });
    r = await rpc('get_job', W5.token, { p_job_id: jV }); check(r.status === 200 && r.body.my_application.status === 'rejected' && r.body.applications_open === false, 'a rejected worker still opens their job and is not offered Apply', r.body && r.body.my_application);
    const stranger = await newUser(PH.ST); created.push(stranger.id);
    await onboard(stranger, 'ST'); await rpc('set_seeker_area', stranger.token, { p_area_id: 1 });
    r = await rpc('get_job', stranger.token, { p_job_id: jV });
    check(r.status === 404 && r.text.replace(/\s/g, '') === unknown.text.replace(/\s/g, ''), 'gap 4: a stranger gets the byte-identical PT404 for a full job; the accepted worker above did not', r.text);

    // ---------- previews and removal ----------
    console.log('\n[previews and removal]');
    r = await Wk('W1', W1.token, 'get_cancel_preview', { p_application_id: a1 });
    check(r.status === 200 && keysOf(r.body) === 'action,affects_reliability,free_until,kind,late_from,ok,would_be_excused' && r.body.action === 'cancel_booking', 'cancel preview keys', r.body);
    r = await Wk('W3', W3.token, 'get_cancel_preview', { p_application_id: a3 }); check(r.body.action === 'leave_standby' && r.body.affects_reliability === false, 'cancel preview: a backup leaves standby, no effect');
    r = await Wk('W2', W2.token, 'get_cancel_preview', { p_application_id: a1 }); check(isErr(r, 404, 'NOT_FOUND'), 'cancel preview: not my application is 404', r);
    r = await E('EV', EV.token, 'get_remove_preview', { p_application_id: a1 });
    check(r.status === 200 && keysOf(r.body) === 'amount_inr,available,backup_moves_up,backup_name,cap_inr,hours_to_start,ok,percent,reasons,tier,worker_name' && r.body.tier === 0 && r.body.available === true && r.body.worker_name === 'Arun K.' && r.body.backup_name === 'Ravi', 'remove preview: tier 0, names as first name and initial', r.body);
    r = await E('worker', W1.token, 'get_remove_preview', { p_application_id: a1 }); check(isErr(r, 404, 'NOT_FOUND'), 'remove preview: a worker gets 404', r);
    // move the start to 90 minutes ahead: tier 3
    psql(`set session_replication_role = replica; update public.jobs set start_at = now() + interval '90 minutes', end_at = now() + interval '5 hours' where id = '${jV}'`, 'supabase_admin');
    const flagS4 = psql("select value ->> 'remove_tiers_2_3_enabled' from app_private.app_config where key = 'cancel_tiers'").trim();
    psql("update app_private.app_config set value = value || '{\"remove_tiers_2_3_enabled\": false}' where key = 'cancel_tiers'");     // slice 5a turns the flag on for good; this test proves the rollback behaviour
    r = await E('EV', EV.token, 'get_remove_preview', { p_application_id: a1 });
    check(r.body.tier === 3 && r.body.available === false && r.body.amount_inr === 300, 'remove preview: 90 minutes before the start is tier 3, unavailable (flag off), amount Rs 300', r.body);
    r = await E('EV', EV.token, 'unaccept_worker', { p_application_id: a1, p_reason: 'other' });
    check(isErr(r, 409, 'REMOVAL_UNAVAILABLE', 'contact_support'), 'D28: unaccept at tier 3 is 409 REMOVAL_UNAVAILABLE (hint contact_support)', r);
    check(psql(`select status || '/' || (select count(*) from public.compensation_records where application_id = '${a1}') from public.applications where id = '${a1}'`).trim() === 'accepted/0', 'D28: nothing changed and nothing recorded');
    psql(`update app_private.app_config set value = value || '{"remove_tiers_2_3_enabled": ${flagS4 === 'true'}}' where key = 'cancel_tiers'`);
    psql(`set session_replication_role = replica; update public.jobs set start_at = now() + interval '3 days', end_at = now() + interval '3 days 6 hours' where id = '${jV}'`, 'supabase_admin');
    r = await E('EV', EV.token, 'unaccept_worker', { p_application_id: a1, p_reason: 'found_other_worker' });
    check(r.status === 200 && keysOf(r.body) === 'compensation_inr,promoted_application_id,released_application_id,tier,under_review,worker_status' && r.body.tier === 0 && r.body.promoted_application_id === a3, 'unaccept: tier 0 works, keys, the first backup is promoted', r.body);
    r = await Wk('W1', W1.token, 'withdraw_application', { p_application_id: a1 });
    check(isErr(r, 409, 'INVALID_STATE'), 'a removed worker cannot cancel any more (INVALID_STATE)', r);
    r = await Wk('W3', W3.token, 'my_applications', { p_bucket: 'confirmed' }); check(r.body.items.length === 1 && r.body.items[0].moved_up === true && r.body.items[0].can_confirm === true, 'W07: the promoted backup is Confirmed with moved_up and can_confirm');
    r = await Wk('W2', W2.token, 'withdraw_application', { p_application_id: a2, p_reason: 'I broke my leg' });
    check(isErr(r, 422, 'INVALID_REASON', 'reason') && !r.text.includes('leg'), 'cancel reason: free text is 422 INVALID_REASON and not echoed', r);
    r = await Wk('W2', W2.token, 'withdraw_application', { p_application_id: a2, p_reason: 'unsafe' });
    check(r.status === 200 && keysOf(r.body) === 'application_id,backup_promoted,cancel_kind,excused,free,status', 'withdraw: keys', r.body);
    r = await E('EV', EV.token, 'list_applicants', { p_job_id: jV, p_limit: 50 });
    const wd = r.body.items.find((i) => i.application_id === a2);
    check(wd && wd.status === 'withdrawn' && !('cancel_kind' in wd), 'Q20: the employer sees the cancelled worker as withdrawn with no kind', wd);
    check(psql(`select count(*) from public.notifications where user_id = '${EV.id}' and type = 'application_withdrawn' and payload ? 'kind'`).trim() === '0', 'Q20: the employer notification carries no early or late kind');

    r = await E('EV', EV.token, 'list_applicants', { p_job_id: jV, p_limit: 50 });
    check(r.status === 200 && !/unsafe|reason/i.test(r.text), 'the employer list says nothing about the reason');
    r = await rpc('get_me', EV.token, {}); check(r.status === 200 && !/unsafe/i.test(r.text), 'nor does get_me of the employer (not part of the id scan: it is the caller own data)');
    r = await Wk('W2', W2.token, 'my_applications', {}); check(r.status === 200 && !/unsafe|reason_code/i.test(r.text), 'nor the worker list');
    check(psql(`select count(*) from public.notifications where payload::text ~* 'unsafe'`).trim() === '0', 'no notification carries the reason');
    r = await get('cancel_reasons?select=*', EV.token); check(r.status === 404, 'the private table is not exposed by the API', r.status);

    console.log('\n[cancel reasons: the founder queue]');
    const admin = await createAdmin({ email: 'api-admin@local.test' });
    r = await rpc('admin_list_cancel_reasons', admin.token, { p_limit: 100 });
    const rec = r.status === 200 && r.body.items.find((i) => i.reason_code === 'unsafe' && i.job_title === 'Counter helper');
    check(rec && keysOf(rec) === 'cancelled_at,employer_name,flagged,hours_before_start,id,job_title,reason_code,reviewed_at,worker_name' && rec.flagged === true && rec.worker_name === 'anu M.' && rec.employer_name === 'Shop Verified', 'the admin sees it: 9 keys, flagged, worker first name and initial', rec || r.body);
    check(!r.text.includes(PH.W2) && !r.text.includes(PH.W2.slice(2)) && !r.text.includes(W2.id), 'no phone and no user id in the admin list');
    check(r.body.unreviewed_flagged >= 1 && (await rpc('admin_dashboard_counts', admin.token, {})).body.cancel_reasons_to_review === r.body.unreviewed_flagged, 'the dashboard count matches');
    r = await rpc('admin_list_cancel_reasons', EV.token, {}); empScan.scan('employer admin call', r.text); check(isErr(r, 403, 'FORBIDDEN'), 'the employer calling the admin list is FORBIDDEN', r);
    r = await rpc('admin_list_cancel_reasons', W2.token, {}); check(isErr(r, 403, 'FORBIDDEN'), 'so is the worker', r);
    // the two runbook snippets, exactly as written
    const md = fs.readFileSync(path.join(ROOT, 'docs', 'ADMIN_RUNBOOK.md'), 'utf8');
    const snip = (name) => { const m = md.match(new RegExp('```sql\\r?\\n-- @snippet ' + name + '\\r?\\n([\\s\\S]*?)```')); if (!m) throw new Error('snippet ' + name + ' not found'); return m[1].replace(/<ADMIN_ID>/g, admin.id); };
    check(psql(snip('K')).includes('"reason_code": "unsafe"'), 'runbook snippet K runs and shows the queue');
    r = await rpc('admin_mark_cancel_reason_reviewed', admin.token, { p_id: rec.id });
    check(r.status === 200 && r.body.changed === true, 'marking it reviewed works with a fresh code', r.body);
    r = await rpc('admin_list_cancel_reasons', admin.token, { p_limit: 100 }); check(!r.body.items.some((i) => i.id === rec.id), 'it leaves the default queue', r.status);
    check(/"changed": false/.test(psql(snip('KR').replace('<REASON_ID>', String(rec.id)))), 'runbook snippet KR runs (already reviewed, so changed false)');

    console.log('\n[safety follow-up: the audited phone reveal]');
    r = await rpc('admin_reveal_safety_phone', admin.token, { p_cancel_reason_id: rec.id });
    check(r.status === 200 && keysOf(r.body) === 'id,ok,phone' && r.body.id === rec.id && r.body.phone === '+' + PH.W2, 'the admin gets the worker number of an unsafe cancel (a reviewed row too): exactly id, ok, phone', r.status === 200 ? keysOf(r.body) : r.body);
    const audit = (await rpc('admin_list_audit', admin.token, { p_limit: 5, p_action: 'reveal_safety_phone' }));
    check(audit.status === 200 && audit.body.items[0].target_type === 'cancel_reason' && audit.body.items[0].target_id === String(rec.id) && audit.body.items[0].actor_id === admin.id && JSON.stringify(audit.body.items[0].details) === '{"purpose":"safety_follow_up"}', 'one audit row: who, which row, purpose safety_follow_up', audit.body.items && audit.body.items[0]);
    check(!audit.text.includes(PH.W2.slice(2)) && !/unsafe|emergency/.test(audit.text), 'the audit page holds no number and no reason code');
    check(psql(snip('KP').replace('<REASON_ID>', String(rec.id))).includes('"phone": "+' + PH.W2 + '"'), 'runbook snippet KP runs and reveals that one number');
    for (const [who, tok] of [['the employer', EV.token], ['the worker', W2.token]]) {
      r = await rpc('admin_reveal_safety_phone', tok, { p_cancel_reason_id: rec.id }); empScan.scan('safety reveal by ' + who, r.text);
      check(isErr(r, 403, 'FORBIDDEN'), who + ' calling the safety reveal is FORBIDDEN', r);
    }
    r = await Wk('W3', W3.token, 'withdraw_application', { p_application_id: a3, p_reason: 'transport' });
    check(r.status === 200, 'fixture: another worker cancels for transport', r.body);
    const t = (await rpc('admin_list_cancel_reasons', admin.token, { p_limit: 100 })).body.items.find((i) => i.reason_code === 'transport' && i.job_title === 'Counter helper');
    r = await rpc('admin_reveal_safety_phone', admin.token, { p_cancel_reason_id: t.id });
    check(isErr(r, 409, 'INVALID_STATE') && !r.text.includes(PH.W3.slice(2)), 'a transport reason cannot be revealed (409 INVALID_STATE)', r);
    r = await rpc('admin_list_cancel_reasons', admin.token, { p_limit: 100, p_include_reviewed: true });
    check(![PH.W2, PH.W3].some((p) => r.text.includes(p.slice(2))), 'the cancel-reason list still carries no number');

    // ---------- cut-off over HTTP ----------
    console.log('\n[cut-off]');
    r = await post(EX, { title: 'Soon job', start_at: iso(3 * H), end_at: iso(8 * H), pay_min_inr: 700 }); const jS = r.body.job_id;
    check(r.status === 200, 'fixture: a job for the cut-off', r.body);
    psql(`set session_replication_role = replica; update public.jobs set start_at = now() + interval '29 minutes', end_at = now() + interval '5 hours' where id = '${jS}'`, 'supabase_admin');
    r = await Wk('W4', W4.token, 'apply_to_job', { p_job_id: jS }); check(isErr(r, 409, 'APPLICATIONS_CLOSED'), 'S4-Q5: 29 minutes before the start: 409 APPLICATIONS_CLOSED', r);
    psql(`set session_replication_role = replica; update public.jobs set start_at = now() + interval '31 minutes' where id = '${jS}'`, 'supabase_admin');
    r = await Wk('W4', W4.token, 'apply_to_job', { p_job_id: jS }); check(r.status === 200 && r.body.ok === true, 'S4-Q5: 31 minutes before the start Apply works', r.body);
    const sA = r.body.application_id;
    psql(`set session_replication_role = replica; update public.jobs set start_at = now() + interval '29 minutes' where id = '${jS}'`, 'supabase_admin');
    r = await E('EX', EX.token, 'decide_application', { p_application_id: sA, p_decision: 'accept' }); check(isErr(r, 409, 'APPLICATIONS_CLOSED'), 'S4-Q5: accepting inside the cut-off is 409 APPLICATIONS_CLOSED', r);
    psql(`set session_replication_role = replica; update public.jobs set start_at = now() - interval '5 minutes', end_at = now() + interval '5 hours' where id = '${jS}'`, 'supabase_admin');
    r = await Wk('W5', W5.token, 'apply_to_job', { p_job_id: jS }); check(isErr(r, 409, 'JOB_STARTED'), 'a started job is 409 JOB_STARTED', r);

    // ---------- applications closed to direct reads ----------
    console.log('\n[applications: no direct reads]');
    for (const [who, tok] of [['employer', EV.token], ['worker', W1.token]]) {
      r = await get('applications?select=*', tok); empScan.scan('direct ' + who, r.text); check(r.status === 403 && r.body.code === '42501', 'risk 2: ' + who + ' cannot read applications (select=*)', r.status);
      r = await get('applications?select=cancel_kind,apply_count,seeker_id', tok); check(r.status === 403, 'risk 2: ' + who + ' cannot read cancel_kind, apply_count, seeker_id', r.status);
    }

    // ---------- worker-side scan: a household booking never shows the real name or address except through get_job_location ----------
    console.log('\n[household booking: privacy]');
    r = await Wk('W5', W5.token, 'apply_to_job', { p_job_id: jH }); const hA = r.body.application_id;
    r = await E('EH', EH.token, 'decide_application', { p_application_id: hA, p_decision: 'accept' }); check(r.body.outcome === 'confirmed', 'the household accepts', r.body);
    r = await Wk('W5', W5.token, 'my_applications', {}); check(r.status === 200 && r.body.items.some((i) => i.application_id === hA && /^(Home in |Private home)/.test(i.employer_name)), 'my_applications shows the household by label', r.body.items.map((i) => i.employer_name));
    r = await Wk('W5', W5.token, 'get_job', { p_job_id: jH }); check(r.status === 200 && r.body.my_application.status === 'accepted' && r.body.lat !== 9.5712, 'get_job of an accepted household booking shows only the published centre', [r.body.lat, r.body.lng]);
    r = await rpc('get_job_location', W5.token, { p_application_id: hA });
    check(r.status === 200 && keysOf(r.body) === 'address_hint,employer_name,lat,lng' && r.body.employer_name === SENT_NAME, 'get_job_location is the one door: it carries the real name for the accepted worker only', Object.keys(r.body || {}));
    r = await rpc('get_job_location', W3.token, { p_application_id: hA }); check(isErr(r, 403, 'NOT_ACCEPTED'), 'another worker is refused (NOT_ACCEPTED)', r);

    // ---------- registries and scan ----------
    console.log('\n[surface registries and the scan]');
    const reg = JSON.parse(fs.readFileSync(path.join(__dirname, 'employer_surface.json'), 'utf8')), sreg = JSON.parse(fs.readFileSync(path.join(__dirname, 'seeker_surface.json'), 'utf8'));
    const liveRpcs = psql("select string_agg(distinct p.proname, ',' order by p.proname) from pg_proc p where p.pronamespace = 'public'::regnamespace and has_function_privilege('authenticated', p.oid, 'execute')").trim().split(',');
    const liveTables = psql("select string_agg(distinct c.relname, ',' order by c.relname) from pg_class c join information_schema.column_privileges cp on cp.table_name = c.relname and cp.table_schema = 'public' and cp.grantee = 'authenticated' and cp.privilege_type = 'SELECT' where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'v', 'm', 'p')").trim().split(',');
    const eRpcsMissing = liveRpcs.filter((n) => !reg.rpcs[n]), eRpcsStale = Object.keys(reg.rpcs).filter((n) => !liveRpcs.includes(n));
    check(eRpcsMissing.length === 0 && eRpcsStale.length === 0, 'employer_surface.json lists every executable RPC and nothing stale', [eRpcsMissing, eRpcsStale]);
    const eTblMissing = liveTables.filter((n) => !reg.tables[n]), eTblStale = Object.keys(reg.tables).filter((n) => !liveTables.includes(n) && reg.tables[n].employer !== 'closed');
    check(eTblMissing.length === 0 && eTblStale.length === 0, 'employer_surface.json lists every readable table (applications is marked closed)', [eTblMissing, eTblStale]);
    check(!liveTables.includes('applications') && reg.tables.applications.employer === 'closed', 'applications is not a readable table any more');
    check(Object.values(reg.rpcs).every((e) => e.employer === 'scanned' || (e.employer === 'exempt' && e.why.length > 10)), 'every employer registry entry is scanned or has a written exemption');
    const sMiss = liveRpcs.filter((n) => !sreg.rpcs[n]); check(sMiss.length === 0, 'seeker_surface.json still lists every RPC', sMiss);
    for (const n of ['list_applicants', 'my_applications', 'get_cancel_preview', 'get_remove_preview', 'apply_to_job', 'decide_application', 'unaccept_worker', 'withdraw_application', 'confirm_attendance']) check(sreg.rpcs[n] && sreg.rpcs[n].seeker === 'scanned', 'seeker registry: ' + n + ' is scanned');
    const catalogue = psql("select string_agg(name, ',' order by name) from app_private.rpc_catalogue where status = 'written'").trim().split(',');
    check(liveRpcs.every((n) => catalogue.includes(n)) && ['list_applicants', 'my_applications'].every((n) => catalogue.includes(n)), 'the catalogue has list_applicants and my_applications as written');
    check(empScan.selfTest().length === 0 && wrkScan.selfTest().length === 0, 'both scanners pass their self-test (every planted sentinel and pattern found, no false positive)', [empScan.selfTest(), wrkScan.selfTest()]);
    check(empScan.count() >= 30 && wrkScan.count() >= 25, 'bodies scanned: employer-facing ' + empScan.count() + ', worker-facing ' + wrkScan.count());
    const el = empScan.report(), wl = wrkScan.report();
    check(el.length === 0, 'employer-facing bodies: no worker phone, photo path, last name, id, cancel_kind or apply_count anywhere', el);
    check(wl.length === 0, 'worker-facing bodies: no phone, address note, household real name or id (get_job_location and get_contact are the only doors and are not in this scan)', wl);
  } catch (e) {
    failed++; failures.push('exception: ' + e.message); console.log('  FAIL exception ' + (e.stack || e.message));
  } finally {
    try { const ids = [...created, ...idsOfPhones()]; for (const id of ids) await deleteAuthUser(id); cleanup([...new Set(ids)]); dropCats(); } catch (e) { console.log('  (cleanup problem: ' + e.message + ')'); }
  }
  console.log('\n' + passed + ' passed, ' + failed + ' failed');
  if (failed) { console.log('FAILED: ' + failures.join(' | ')); process.exit(1); }
})();
