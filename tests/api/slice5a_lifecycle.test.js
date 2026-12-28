'use strict';
// Slice 5a (round 1) API CONTRACT test: cancel preview and cancel with tiers, my_compensation, the closed compensation table, idempotent settle calls, attendance and completion, the Done bucket, emergency review and the founder side, employer and worker leak scans, both surface registries.
// runbook snippets. Users are created with the local service key (phone + password) so no extra OTP numbers are needed; behaviour under test always uses
// the user's own access token. The admin signs in with a real TOTP second factor (aal2).
//   node tests/api/slice5a_lifecycle.test.js   (part of npm run test:api)
// Needs the LOCAL stack running. Refuses to run against anything that is not 127.0.0.1 / localhost. Test rows are removed at the start and the end.
const { execSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const { createAdmin, localKeys, totp } = require('../../scripts/local/create_admin_user.js');

const ROOT = path.join(__dirname, '..', '..');
const DOCKER_BIN = process.env.LOCALAPPDATA ? path.join(process.env.LOCALAPPDATA, 'Programs', 'DockerDesktop', 'resources', 'bin') : '';
const K = localKeys();
const PASS = 'Api-test-pass-1!';
const PH = { EV: '919999906401', EX: '919999906402', W1: '919999906403', W2: '919999906404', W3: '919999906405', W4: '919999906406', W5: '919999906407' };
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
const empScan = makeScanner(), wrkScan = makeScanner();
const jobBody = (over) => ({ title: 'Waiter for a wedding', description: 'Help serve guests.', category_slug: 'catering_waiter', pay_type: 'per_day', pay_min_inr: 800,
  start_at: iso(3 * D), end_at: iso(3 * D + 8 * H), site_kind: 'business_premises', needed_count: 2, backup_count: 0, use_profile_place: true, ...over });
const post = (u, over) => rpc('post_job', u.token, { p_job: jobBody(over), p_client_request_id: crypto.randomUUID() });
// slice 7 round 2: employer_id / worker_id are the only person ids a response may carry; removed before the sentinel scan (rule asserted in tests/api/slice7_deletion.test.js)
const PERSON_ID = /"(employer_id|worker_id)": ?("[0-9a-f-]{36}"|null),?/g;
const E = async (label, tok, fn, args) => { const r = await rpc(fn, tok, args || {}); empScan.scan(label + ' ' + fn, r.text.replace(PERSON_ID, '')); return r; };
const Wk = async (label, tok, fn, args) => { const r = await rpc(fn, tok, args || {}); wrkScan.scan(label + ' ' + fn, r.text.replace(PERSON_ID, '')); return r; };
const shift = (jobId, startSql, endSql) => psql(`set session_replication_role = replica; update public.jobs set start_at = ${startSql}, end_at = ${endSql} where id = '${jobId}'`, 'supabase_admin');
const sqlq = (q) => psql(q).trim();

require('./lib/gate.js').setGate(psql, false);      // D30: this file describes the rules without the approval gate
(async () => {
  console.log('API contract test (slice 5a round 1: money, cancel preview, completion, founder review) against ' + K.url);
  const orphans = psql("select id from public.profiles p where display_name like 'Api %' and not exists (select 1 from auth.users u where u.id = p.id)").trim();
  const oldIds = [...idsOfPhones(), ...(orphans ? orphans.split('\n').map((x) => x.trim()).filter(Boolean) : [])];
  for (const id of oldIds) await deleteAuthUser(id);
  cleanup(oldIds); dropCats();
  const created = [];
  const flagBefore = sqlq("select value ->> 'remove_tiers_2_3_enabled' from app_private.app_config where key = 'cancel_tiers'");
  try {
    const EV = await newUser(PH.EV), EX = await newUser(PH.EX);
    const W1 = await newUser(PH.W1), W2 = await newUser(PH.W2), W3 = await newUser(PH.W3), W4 = await newUser(PH.W4), W5 = await newUser(PH.W5);
    created.push(EV.id, EX.id, W1.id, W2.id, W3.id, W4.id, W5.id);
    await onboard(EV, 'EV', 'Shop Verified', 'shop', 'Market Road', 9.595, 76.53);
    await onboard(EX, 'EX', 'Other Shop', 'shop', 'Side Road', 9.6, 76.52);
    for (const w of [W1, W2, W3, W4, W5]) { await onboard(w, w.phone.slice(-3)); const r = await rpc('set_seeker_area', w.token, { p_area_id: 1 }); if (r.status !== 200) throw new Error('area ' + r.text); }
    psql(`select app_private.set_employer_verified('${EV.id}'), app_private.set_employer_verified('${EX.id}')`);
    const names = { [W1.id]: 'Arun Kumarsentinel', [W2.id]: 'Anu Menonsentinel', [W3.id]: 'Ravi', [W4.id]: 'Divya Pillaisentinel', [W5.id]: 'Sunil' };
    for (const [id, n] of Object.entries(names)) psql(`update public.profiles set display_name = '${n}' where id = '${id}'`, 'supabase_admin');
    for (const [label, v] of [['worker last name 1', 'Kumarsentinel'], ['worker last name 2', 'Menonsentinel'], ['worker last name 4', 'Pillaisentinel'], ['cancel_kind key', 'cancel_kind'], ['apply_count key', 'apply_count'], ['seeker_id key', 'seeker_id'], ['worker_id key', 'worker_id'],
      ['worker id W1', W1.id], ['worker id W2', W2.id], ['worker id W3', W3.id], ['worker id W4', W4.id], ['employer id EV', EV.id], ['employer id EX', EX.id]]) empScan.addSentinel(label, v);
    for (const w of [W1, W2, W3, W4, W5]) { empScan.addSentinel('worker phone ' + w.phone.slice(-3), w.phone); empScan.addSentinel('worker phone tail ' + w.phone.slice(-3), w.phone.slice(2)); }
    for (const [label, v] of [['employer id EV', EV.id], ['employer id EX', EX.id], ['worker id W1', W1.id], ['worker id W2', W2.id], ['worker_id key', 'worker_id'], ['employer_id key', 'employer_id'], ['cancel tier key', '"tier"']]) wrkScan.addSentinel(label, v);
    for (const p of [PH.EV, PH.EX, PH.W1, PH.W2, PH.W3, PH.W4, PH.W5]) { wrkScan.addSentinel('phone ' + p.slice(-3), p); wrkScan.addSentinel('phone tail ' + p.slice(-3), p.slice(2)); }

    // ---------- a tier 2 cancel owes two workers ----------
    console.log('\n[cancel with tiers: preview, cancel, owed]');
    let r = await post(EV, { title: 'Wedding waiter', start_at: iso(5 * H), end_at: iso(9 * H), needed_count: 2 }); const jC = r.body.job_id;
    check(r.status === 200 && r.body.moderation === 'clear', 'fixture: a verified employer posts a job 5 hours ahead', r.body);
    r = await Wk('W1', W1.token, 'apply_to_job', { p_job_id: jC }); const a1 = r.body.application_id;
    r = await Wk('W2', W2.token, 'apply_to_job', { p_job_id: jC }); const a2 = r.body.application_id;
    r = await E('EV', EV.token, 'decide_application', { p_application_id: a1, p_decision: 'accept' }); check(r.body.outcome === 'confirmed', 'W1 confirmed', r.body);
    r = await E('EV', EV.token, 'decide_application', { p_application_id: a2, p_decision: 'accept' }); check(r.body.outcome === 'confirmed', 'W2 confirmed', r.body);
    r = await E('EV', EV.token, 'get_job_cancel_preview', { p_job_id: jC });
    check(r.status === 200 && keysOf(r.body) === 'backup_count,base_inr,cap_inr,confirmed_count,emergency_available,hours_to_start,is_hourly,logged_on_record,next_tier_at,ok,pending_count,per_worker_inr,percent,tier,total_inr,will_block_posting,workers', 'cancel preview: exactly the 17 documented keys', r.status === 200 ? keysOf(r.body) : r.body);
    check(r.body.tier === 2 && r.body.per_worker_inr === 200 && r.body.total_inr === 400 && r.body.percent === 25 && r.body.will_block_posting === true && r.body.cap_inr === 300 && r.body.emergency_available === true, 'cancel preview: tier 2, Rs 200 each, Rs 400, 25 percent, would block posting', r.body);
    check(r.body.workers.length === 2 && r.body.workers.every((w) => keysOf(w) === 'amount_inr,display_name') && r.body.workers.map((w) => w.display_name).sort().join() === 'Anu M.,Arun K.', 'cancel preview: workers are first name and initial with an amount, nothing else', r.body.workers);
    r = await E('EX', EX.token, 'get_job_cancel_preview', { p_job_id: jC }); check(isErr(r, 404, 'NOT_FOUND'), 'cancel preview: another employer gets 404', r);
    r = await Wk('W1', W1.token, 'get_job_cancel_preview', { p_job_id: jC }); check(isErr(r, 404, 'NOT_FOUND'), 'cancel preview: a worker gets 404', r);
    r = await E('EV', EV.token, 'cancel_job', { p_job_id: jC, p_reason_code: 'ZZSENT' }); check(isErr(r, 422, 'INVALID_REASON') && !r.text.includes('ZZSENT'), 'cancel_job: a bad reason is 422 and not echoed', r);
    r = await E('EV', EV.token, 'cancel_job', { p_job_id: jC, p_reason_code: 'no_longer_needed' });
    check(r.status === 200 && keysOf(r.body) === 'compensation_per_worker_inr,status,tier,under_review' && r.body.tier === 2 && r.body.compensation_per_worker_inr === 200 && r.body.under_review === false, 'cancel_job: keys compensation_per_worker_inr, status, tier, under_review', r.body);
    r = await E('EV', EV.token, 'cancel_job', { p_job_id: jC, p_reason_code: 'other' }); check(isErr(r, 409, 'INVALID_STATE'), 'a second cancel is 409 INVALID_STATE', r);

    console.log('\n[my_compensation, the posting block, the closed table]');
    r = await Wk('W1', W1.token, 'my_compensation', {});
    const mw = r.body;
    check(r.status === 200 && keysOf(mw) === 'as_of,employer,ok,worker' && mw.employer === null && keysOf(mw.worker) === 'items,owed_count,owed_total_inr', 'worker view: as_of, employer(null), ok, worker', mw && Object.keys(mw));
    const it = mw.worker.items[0];
    check(mw.worker.items.length === 1 && keysOf(it) === 'amount_inr,application_id,auto_settles_at,can_settle,contact_allowed,contact_until,created_at,employer_name,job_start_at,job_title,record_id,settled_at,state' && it.state === 'owed' && it.amount_inr === 200 && it.contact_allowed === true && it.can_settle === true, 'worker item: 13 keys, owed Rs 200, contact allowed (a flag), can settle', it);
    check(new Date(it.auto_settles_at) - new Date(it.created_at) === 7 * 864e5 && new Date(it.contact_until) - new Date(it.created_at) === 7 * 864e5, 'auto_settles_at and contact_until are 7 days after creation', [it.created_at, it.auto_settles_at]);
    r = await E('EV', EV.token, 'my_compensation', {});
    const me = r.body.employer;
    check(r.status === 200 && keysOf(me) === 'cancels_late,flagged_review_count,items,owed_count,owed_total_inr,posting_blocked' && me.owed_total_inr === 400 && me.owed_count === 2 && me.posting_blocked === true && me.cancels_late === false, 'employer view: owes Rs 400 to 2, posting blocked, no Cancels late', me);
    check(me.items.every((x) => keysOf(x) === 'amount_inr,application_id,auto_settles_at,can_mark_paid,contact_state,contact_until,created_at,job_id,job_start_at,job_title,record_id,settled_at,state,worker_name') && me.items.map((x) => x.worker_name).sort().join() === 'Anu M.,Arun K.' && me.items.every((x) => x.contact_state === 'available'), 'employer items: 14 keys, workers as first name and initial, contact available (exception B)', me.items[0]);
    r = await rpc('get_me', EV.token, {});
    check(r.status === 200 && r.body.employer.owed_total_inr === 400 && r.body.employer.owed_count === 2 && r.body.employer.posting_blocked === true && r.body.employer.cancels_late === false, 'get_me: owed_total_inr, owed_count, posting_blocked, cancels_late', r.body.employer);
    r = await post(EV, { title: 'Blocked post', start_at: iso(3 * D), end_at: iso(3 * D + 4 * H) });
    check(isErr(r, 403, 'COMPENSATION_OWED', 'owed_inr:400'), 'COMPENSATION_OWED is 403 and names the amount (hint owed_inr:400)', r);
    r = await get('compensation_records?select=*', EV.token); check(r.status === 403 && r.body.code === '42501', 'RLS: the employer cannot read compensation_records', r.status);
    r = await get('compensation_records?select=worker_id', EV.token); check(r.status === 403, 'RLS: not worker_id either', r.status);
    r = await get('compensation_records?select=*', W1.token); check(r.status === 403, 'RLS: the worker cannot read the table either', r.status);
    r = await Wk('W1', W1.token, 'my_applications', { p_bucket: 'closed' });
    const card = r.body.items.find((i) => i.application_id === a1);
    check(card && card.compensation_id === it.record_id && card.compensation_status === 'owed' && card.compensation_inr === 200 && card.contact_allowed === true && card.closed_reason === 'job_cancelled' && card.bucket === 'closed', 'my_applications: the cancelled card names the record, owed Rs 200, contact allowed, closed because the job was cancelled', card);
    r = await E('EV', EV.token, 'list_applicants', { p_job_id: jC, p_limit: 50 });
    check(r.body.items.every((i) => i.contact_state === 'available'), 'L1: list_applicants shows contact available for the owed workers (exception B)', r.body.items.map((i) => i.contact_state));
    r = await rpc('get_contact', EV.token, { p_application_id: a1 });
    check(r.status === 200 && keysOf(r.body) === 'expires_at,phone_e164,via,whatsapp_url' && r.body.via === 'compensation' && r.body.phone_e164 === '+' + PH.W1, 'L1: get_contact agrees and is the only place a number appears (via compensation)', r.status);

    console.log('\n[settling: idempotent, INVALID_STATE, NOT_FOUND]');
    r = await E('EV', EV.token, 'employer_mark_compensation_paid', { p_record_id: it.record_id });
    check(r.status === 200 && keysOf(r.body) === 'changed,status' && r.body.status === 'employer_marked_paid' && r.body.changed === true, '"I paid": keys changed, status', r.body);
    r = await E('EV', EV.token, 'employer_mark_compensation_paid', { p_record_id: it.record_id }); check(r.status === 200 && r.body.changed === false, '"I paid" twice: no error, changed false', r);
    r = await E('EX', EX.token, 'employer_mark_compensation_paid', { p_record_id: it.record_id }); check(isErr(r, 404, 'NOT_FOUND'), '"I paid" on another employer\'s record: 404', r);
    r = await Wk('W1', W1.token, 'my_compensation', {}); check(r.body.worker.items[0].state === 'employer_says_paid', 'the worker sees "employer says paid"', r.body.worker.items[0].state);
    r = await Wk('W1', W1.token, 'confirm_compensation_received', { p_record_id: it.record_id });
    check(r.status === 200 && keysOf(r.body) === 'changed,status' && r.body.status === 'received' && r.body.changed === true, '"I received it": keys changed, status', r.body);
    r = await Wk('W1', W1.token, 'confirm_compensation_received', { p_record_id: it.record_id }); check(r.status === 200 && r.body.changed === false, '"I received it" twice: no error', r);
    r = await E('EV', EV.token, 'employer_mark_compensation_paid', { p_record_id: it.record_id }); check(isErr(r, 409, 'INVALID_STATE'), '"I paid" after it was received is 409 INVALID_STATE', r);
    const rec2 = (await Wk('W2', W2.token, 'my_compensation', {})).body.worker.items[0].record_id;
    r = await Wk('W1', W1.token, 'confirm_compensation_received', { p_record_id: rec2 }); check(isErr(r, 404, 'NOT_FOUND'), 'someone else\'s record: 404', r);
    r = await Wk('W2', W2.token, 'waive_compensation', { p_record_id: rec2 }); check(r.status === 200 && keysOf(r.body) === 'changed,status' && r.body.status === 'waived', 'waive: keys changed, status', r.body);
    r = await Wk('W2', W2.token, 'waive_compensation', { p_record_id: rec2 }); check(r.status === 200 && r.body.changed === false, 'waive twice: no error', r);
    r = await rpc('get_contact', EV.token, { p_application_id: a1 }); check(isErr(r, 403, 'NOT_ACCEPTED'), 'after the settlement the contact is closed (403 NOT_ACCEPTED)', r);
    r = await E('EV', EV.token, 'my_compensation', {}); check(r.body.employer.posting_blocked === false && r.body.employer.owed_total_inr === 0, 'nothing owed: posting is no longer blocked', r.body.employer);
    r = await Wk('W1', W1.token, 'my_compensation', {}); check(r.body.worker.items[0].state === 'received', 'a received record stays in the worker view for 30 days', r.body.worker.items[0].state);

    // ---------- completion ----------
    console.log('\n[attendance and completion]');
    r = await post(EV, { title: 'Counter helpers', start_at: iso(3 * H), end_at: iso(4 * H), needed_count: 2, backup_count: 1 }); const jK = r.body.job_id;
    check(r.status === 200, 'fixture: a job for the attendance test', r.body);
    const ap = {};
    for (const [n, w] of [['W3', W3], ['W4', W4], ['W5', W5]]) { r = await Wk(n, w.token, 'apply_to_job', { p_job_id: jK }); ap[n] = r.body.application_id; }
    await E('EV', EV.token, 'decide_application', { p_application_id: ap.W3, p_decision: 'accept' }); await E('EV', EV.token, 'decide_application', { p_application_id: ap.W4, p_decision: 'accept' });
    r = await E('EV', EV.token, 'decide_application', { p_application_id: ap.W5, p_decision: 'accept' }); check(r.body.outcome === 'backup', 'W5 is the backup', r.body);
    r = await E('EV', EV.token, 'complete_job', { p_job_id: jK, p_attendance: [] }); check(isErr(r, 409, 'NOT_ENDED'), 'before the end: 409 NOT_ENDED', r);
    shift(jK, "now() - interval '3 hours'", "now() - interval '2 hours'");
    r = await E('EV', EV.token, 'list_applicants', { p_job_id: jK, p_limit: 50 });
    check(r.body.job.can_complete === true && keysOf(r.body.job) === 'auto_closed,auto_complete_at,backup_count,backup_filled,can_complete,completed_at,confirmed_count,end_at,job_id,needed_count,paid_confirmed,start_at,status,title,under_review', 'list_applicants job header: can_complete true and the 14 documented keys', keysOf(r.body.job));
    const att = (arr) => E('EV', EV.token, 'complete_job', { p_job_id: jK, p_attendance: arr });
    r = await att([{ application_id: ap.W3 }]); check(isErr(r, 422, 'INVALID_PAYLOAD'), 'attendance: a missing attended is 422 INVALID_PAYLOAD', r);
    r = await att([{ application_id: ap.W3, attended: null }, { application_id: ap.W4, attended: true }]); check(isErr(r, 422, 'INVALID_PAYLOAD'), 'attendance: attended null is 422 INVALID_PAYLOAD', r);
    r = await att([{ application_id: ap.W3, attended: true }, { application_id: ap.W3, attended: false }]); check(isErr(r, 422, 'INVALID_PAYLOAD'), 'attendance: the same worker twice is 422', r);
    r = await att([{ application_id: ap.W3, attended: true }, { application_id: ap.W4, attended: true }, { application_id: ap.W5, attended: true }]); check(isErr(r, 422, 'INVALID_PAYLOAD'), 'attendance: a backup in the list is 422 INVALID_PAYLOAD', r);
    r = await att([{ application_id: ap.W3, attended: true }]); check(isErr(r, 422, 'ATTENDANCE_INCOMPLETE'), 'attendance: not everyone marked is 422 ATTENDANCE_INCOMPLETE', r);
    r = await att([{ application_id: 'not-a-uuid', attended: true }]); check(isErr(r, 422, 'INVALID_PAYLOAD') && !/22P02|invalid input/i.test(r.text), 'attendance: a bad id is 422 INVALID_PAYLOAD, never a raw cast error', r);
    r = await att([{ application_id: ap.W3, attended: true }, { application_id: ap.W4, attended: false }]);
    check(r.status === 200 && keysOf(r.body) === 'job_id,status' && r.body.status === 'completed', 'complete_job: keys job_id, status', r.body);
    r = await E('EV', EV.token, 'complete_job', { p_job_id: jK, p_attendance: [] }); check(r.status === 409, 'a second completion is refused (409)', r.status);
    r = await Wk('W3', W3.token, 'my_applications', { p_bucket: 'done' });
    check(r.body.items.length === 1 && r.body.items[0].outcome === 'attended' && r.body.items[0].bucket === 'done' && r.body.counts.done === 1 && r.body.items[0].closed_automatically === false, 'Done bucket: W3 marked present', r.body.items[0]);
    r = await Wk('W4', W4.token, 'my_applications', { p_bucket: 'done' }); check(r.body.items[0].outcome === 'no_show', 'Done bucket: W4 marked not there', r.body.items[0]);
    r = await Wk('W5', W5.token, 'my_applications', { p_bucket: 'closed' }); check(r.body.items.some((i) => i.application_id === ap.W5 && i.closed_reason === 'not_needed'), 'W5 (backup) is Closed: not needed', r.body.items.map((i) => i.closed_reason));
    r = await E('EV', EV.token, 'list_applicants', { p_job_id: jK, p_limit: 50 });
    check(r.body.counts.confirmed === 2 && r.body.items.filter((i) => i.attendance).length === 2 && r.body.items.some((i) => i.attendance === 'no_show' && i.can_correct_until) && r.body.job.status === 'completed' && r.body.job.auto_closed === false, 'list_applicants: marked workers stay confirmed with their mark and can_correct_until', r.body.counts);
    check(!/seeker_id|"phone|cancel_kind/.test(r.text), 'list_applicants after completion: no seeker id, phone or cancel kind');
    r = await E('EV', EV.token, 'mark_attendance', { p_application_id: ap.W4, p_attended: true }); check(r.status === 200 && keysOf(r.body) === 'status' && r.body.status === 'attended', 'mark_attendance: keys status, a correction within 48 hours works', r.body);
    psql(`set session_replication_role = replica; update public.applications set attendance_marked_at = now() - interval '49 hours' where id = '${ap.W4}'`, 'supabase_admin');
    r = await E('EV', EV.token, 'mark_attendance', { p_application_id: ap.W4, p_attended: false }); check(isErr(r, 409, 'CORRECTION_WINDOW_CLOSED'), 'mark_attendance after 48 hours: 409 CORRECTION_WINDOW_CLOSED', r);
    // closed automatically
    r = await post(EX, { title: 'Nobody marks this', start_at: iso(3 * H), end_at: iso(4 * H), needed_count: 1 }); const jA = r.body.job_id;
    r = await Wk('W5', W5.token, 'apply_to_job', { p_job_id: jA }); const aa = r.body.application_id;
    await E('EX', EX.token, 'decide_application', { p_application_id: aa, p_decision: 'accept' });
    shift(jA, "now() - interval '82 hours'", "now() - interval '80 hours'");
    psql('select app_private.run_job_lifecycle()');
    r = await Wk('W5', W5.token, 'my_applications', { p_bucket: 'done' });
    const auto = r.body.items.find((i) => i.application_id === aa);
    check(auto && auto.outcome === 'not_marked' && auto.closed_automatically === true, 'a tick at +80 hours closes the job by itself: Done, outcome not_marked, closed_automatically', auto);
    r = await E('EX', EX.token, 'mark_attendance', { p_application_id: aa, p_attended: true }); check(isErr(r, 409, 'INVALID_STATE'), 'no marking after an automatic completion (409 INVALID_STATE)', r);

    // ---------- emergency removal and the founder ----------
    console.log('\n[emergency review and the founder side]');
    psql("update app_private.app_config set value = value || '{\"remove_tiers_2_3_enabled\": true}' where key = 'cancel_tiers'");
    r = await post(EV, { title: 'Evening helpers', start_at: iso(5 * H), end_at: iso(9 * H), needed_count: 2 }); const jL = r.body.job_id;
    r = await Wk('W1', W1.token, 'apply_to_job', { p_job_id: jL }); const l1 = r.body.application_id;
    r = await Wk('W2', W2.token, 'apply_to_job', { p_job_id: jL });
    await E('EV', EV.token, 'decide_application', { p_application_id: l1, p_decision: 'accept' });
    r = await E('EV', EV.token, 'get_remove_preview', { p_application_id: l1 }); check(r.body.tier === 2 && r.body.available === true && r.body.amount_inr === 200, 'remove preview: tier 2 available, Rs 200', r.body);
    r = await E('EV', EV.token, 'unaccept_worker', { p_application_id: l1, p_reason: 'emergency' });
    check(r.status === 200 && keysOf(r.body) === 'compensation_inr,promoted_application_id,released_application_id,tier,under_review,worker_status' && r.body.under_review === true && r.body.compensation_inr === 0 && r.body.tier === 2, 'unaccept emergency: under_review true, no amount', r.body);
    r = await Wk('W1', W1.token, 'my_compensation', {}); const ur = r.body.worker.items.find((x) => x.state === 'under_review');
    check(ur && ur.amount_inr === null && ur.can_settle === false || (ur && ur.amount_inr === null), 'the worker sees "under review" and no amount', ur);
    r = await E('EV', EV.token, 'my_compensation', {}); check(r.body.employer.flagged_review_count === 1 && r.body.employer.posting_blocked === false, 'the employer: one review waits, posting is not blocked', r.body.employer);
    const admin = await createAdmin({ email: 'api-admin@local.test' }), mod = await createAdmin({ email: 'api-mod@local.test', role: 'moderator' });
    r = await rpc('admin_list_compensation_issues', admin.token, { p_kind: 'review' });
    const rev = r.status === 200 && r.body.items.find((i) => i.job_title === 'Evening helpers');
    check(rev && keysOf(rev) === 'created_at,employer_name,hours_before,id,job_title,kind,per_worker_inr,reason_code,source,tier,total_inr,worker_name,workers' && rev.worker_name === 'Arun K.' && rev.per_worker_inr === 200 && rev.reason_code === 'emergency', 'founder list: the review with its 13 keys, worker as first name and initial', rev || r.body);
    check(!r.text.includes(PH.W1.slice(2)) && !r.text.includes(W1.id), 'founder list: no phone and no user id');
    r = await rpc('admin_list_compensation_issues', mod.token, {}); check(isErr(r, 403, 'FORBIDDEN'), 'a moderator is FORBIDDEN', r);
    r = await rpc('admin_list_compensation_issues', EV.token, {}); empScan.scan('employer admin list', r.text); check(isErr(r, 403, 'FORBIDDEN'), 'the employer is FORBIDDEN', r);
    r = await rpc('admin_resolve_cancel_review', mod.token, { p_incident_id: rev.id, p_outcome: 'upheld' }); check(isErr(r, 403, 'FORBIDDEN'), 'resolve: a moderator is FORBIDDEN', r);
    r = await rpc('admin_resolve_cancel_review', admin.token, { p_incident_id: rev.id, p_outcome: 'maybe' }); check(isErr(r, 422, 'INVALID_OUTCOME'), 'resolve: a bad outcome is 422 INVALID_OUTCOME', r);
    r = await rpc('admin_resolve_cancel_review', admin.token, { p_incident_id: rev.id, p_outcome: 'upheld' });
    check(r.status === 200 && keysOf(r.body) === 'changed,id,ok,outcome,records' && r.body.changed === true && r.body.records === 1, 'resolve upheld: keys changed, id, ok, outcome, records', r.body);
    const md = fs.readFileSync(path.join(ROOT, 'docs', 'ADMIN_RUNBOOK.md'), 'utf8');
    const snip = (name) => { const m = md.match(new RegExp('```sql\\r?\\n-- @snippet ' + name + '\\r?\\n([\\s\\S]*?)```')); if (!m) throw new Error('snippet ' + name + ' not found'); return m[1].replace(/<ADMIN_ID>/g, admin.id).replace(/<INCIDENT_ID>/g, rev.id); };
    check(psql(snip('CR')).includes('Evening helpers') || psql(snip('CR')).includes('"ok": true'), 'runbook snippet CR runs and lists the queue');
    check(/"changed": false/.test(psql(snip('CRR'))), 'runbook snippet CRR runs (already decided: changed false)');
    r = await rpc('admin_resolve_cancel_review', admin.token, { p_incident_id: rev.id, p_outcome: 'waived' }); check(isErr(r, 409, 'INVALID_STATE'), 'the other outcome afterwards is 409 INVALID_STATE', r);
    r = await Wk('W1', W1.token, 'my_compensation', {}); check(r.body.worker.items.some((x) => x.state === 'owed' && x.amount_inr === 200), 'upheld: the worker is now owed Rs 200', r.body.worker.items.map((x) => x.state));
    r = await E('EV', EV.token, 'my_compensation', {}); check(r.body.employer.posting_blocked === true, 'upheld: the employer is blocked until settled', r.body.employer.owed_total_inr);
    r = await rpc('admin_dashboard_counts', admin.token, {}); check(r.status === 200 && Number.isInteger(r.body.compensation_reviews_to_decide) && Number.isInteger(r.body.cancel_reasons_to_review), 'the dashboard carries compensation_reviews_to_decide', r.body.compensation_reviews_to_decide);
    r = await rpc('admin_dashboard_counts', mod.token, {}); check(r.body.compensation_reviews_to_decide === null, 'a moderator gets null for it');
    const auditRow = (await rpc('admin_list_audit', admin.token, { p_limit: 5, p_action: 'resolve_cancel_review' })).body.items[0];
    check(auditRow && JSON.stringify(auditRow.details) === '{"outcome":"upheld"}' && auditRow.target_type === 'incident', 'audit: one row with the outcome only', auditRow);

    // ---------- registries and the scan ----------
    console.log('\n[surface registries and the scan]');
    const ereg = JSON.parse(fs.readFileSync(path.join(__dirname, 'employer_surface.json'), 'utf8')), sreg = JSON.parse(fs.readFileSync(path.join(__dirname, 'seeker_surface.json'), 'utf8'));
    const liveRpcs = psql("select string_agg(distinct p.proname, ',' order by p.proname) from pg_proc p where p.pronamespace = 'public'::regnamespace and has_function_privilege('authenticated', p.oid, 'execute')").trim().split(',');
    const liveTables = psql("select string_agg(distinct c.relname, ',' order by c.relname) from pg_class c join information_schema.column_privileges cp on cp.table_name = c.relname and cp.table_schema = 'public' and cp.grantee = 'authenticated' and cp.privilege_type = 'SELECT' where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'v', 'm', 'p')").trim().split(',');
    check(liveRpcs.every((n) => ereg.rpcs[n] && sreg.rpcs[n]) && Object.keys(ereg.rpcs).concat(Object.keys(sreg.rpcs)).every((n) => liveRpcs.includes(n)), 'both registries list every executable RPC and nothing stale', liveRpcs.filter((n) => !ereg.rpcs[n] || !sreg.rpcs[n]));
    check(!liveTables.includes('compensation_records') && ereg.tables.compensation_records.employer === 'closed' && !sreg.tables.compensation_records, 'compensation_records is not a readable table, and the registries say so');
    check(liveTables.every((n) => ereg.tables[n] && sreg.tables[n]), 'every readable table is listed in both registries', liveTables.filter((n) => !ereg.tables[n] || !sreg.tables[n]));
    for (const n of ['cancel_job', 'complete_job', 'mark_attendance', 'employer_mark_compensation_paid', 'confirm_compensation_received', 'waive_compensation', 'my_compensation', 'get_job_cancel_preview']) check(sreg.rpcs[n].seeker === 'scanned' && ereg.rpcs[n].employer === 'scanned', 'registries: ' + n + ' is scanned (was exempt)');
    check(empScan.selfTest().length === 0 && wrkScan.selfTest().length === 0, 'both scanners pass their self-test', [empScan.selfTest(), wrkScan.selfTest()]);
    check(empScan.count() >= 30 && wrkScan.count() >= 20, 'bodies scanned: employer-facing ' + empScan.count() + ', worker-facing ' + wrkScan.count());
    const el = empScan.report(), wl = wrkScan.report();
    check(el.length === 0, 'employer-facing bodies: no worker phone, last name, worker id, cancel_kind or apply_count (get_contact is the one door and is not in the scan)', el);
    check(wl.length === 0, 'worker-facing bodies: no phone, employer or worker id, worker_id or employer_id key, tier number', wl);
  } catch (e) {
    failed++; failures.push('exception: ' + e.message); console.log('  FAIL exception ' + (e.stack || e.message));
  } finally {
    try { psql(`update app_private.app_config set value = value || '{"remove_tiers_2_3_enabled": ${flagBefore === 'true'}}' where key = 'cancel_tiers'`); } catch (e) { /* ignore */ }
    try { const ids = [...created, ...idsOfPhones()]; for (const id of ids) await deleteAuthUser(id); cleanup([...new Set(ids)]); dropCats(); } catch (e) { console.log('  (cleanup problem: ' + e.message + ')'); }
  }
  console.log('\n' + passed + ' passed, ' + failed + ' failed');
  if (failed) { console.log('FAILED: ' + failures.join(' | ')); process.exit(1); }
})();
