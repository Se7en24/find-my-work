'use strict';
// Slice 3 API CONTRACT test: the worker feed (nearby_jobs), the job detail (get_job), set_seeker_area, the sentinel leak scan, the surface registry (seeker_surface.json), activity capture.
// runbook snippets. Users are created with the local service key (phone + password) so no extra OTP numbers are needed; behaviour under test always uses
// the user's own access token. The admin signs in with a real TOTP second factor (aal2).
//   node tests/api/slice3_feed.test.js   (part of npm run test:api)
// Needs the LOCAL stack running. Refuses to run against anything that is not 127.0.0.1 / localhost. Test rows are removed at the start and the end.
const { execSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const { createAdmin, localKeys, totp } = require('../../scripts/local/create_admin_user.js');

const ROOT = path.join(__dirname, '..', '..');
const DOCKER_BIN = process.env.LOCALAPPDATA ? path.join(process.env.LOCALAPPDATA, 'Programs', 'DockerDesktop', 'resources', 'bin') : '';
const K = localKeys();
const PASS = 'Api-test-pass-1!';
const PH = { EV: '919999906201', EH: '919999906202', EN: '919999906203', EM: '919999906204', W1: '919999906205', W2: '919999906206', UN: '919999906207', EO: '919999906208' };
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
const FEED_KEYS = ['job_id', 'title', 'category_slug', 'pay_type', 'pay_min_inr', 'pay_max_inr', 'start_at', 'end_at', 'listing_state', 'spots_left', 'backup_spots_left', 'location_exposure', 'public_radius_m',
  'distance_m', 'band_lo_km', 'band_hi_km', 'area_id', 'area_name', 'employer_name', 'employer_rating', 'employer_rating_count', 'ist_day', 'rescue_rank', 'sort_dist_m', 'blocked_reason'].sort();
const DETAIL_KEYS = ['job_id', 'title', 'description', 'requirements', 'category_slug', 'pay_type', 'pay_min_inr', 'pay_max_inr', 'start_at', 'end_at', 'needed_count', 'spots_left', 'backup_count', 'backup_spots_left',
  'listing_state', 'location_exposure', 'public_radius_m', 'lat', 'lng', 'distance_m', 'band_lo_km', 'band_hi_km', 'area_id', 'area_name', 'employer_id', 'employer_name', 'employer_business_type', 'employer_rating', 'employer_rating_count', 'job_status', 'under_review', 'applications_open', 'my_application', 'employer_cancels_late', 'blocked_reason', 'employer_late_reason'].sort();
const HIDDEN = ['photo_path', 'moderation_status', 'moderation_reason', 'pay_flag', 'screening_score', 'client_request_id', 'content_hash', 'version', 'confirmed_count', 'address_hint', 'address_text', 'phone'];
const keysOf = (o) => Object.keys(o).sort().join();
const istDay = (ms) => new Date(ms + 5.5 * H).toISOString().slice(0, 10);
const scan = makeScanner();

function job(over) {
  return { title: 'Waiter for a wedding', description: 'Help serve guests.', category_slug: 'catering_waiter', pay_type: 'per_day', pay_min_inr: 800,
    start_at: iso(3 * D), end_at: iso(3 * D + 8 * H), site_kind: 'business_premises', needed_count: 2, use_profile_place: true, ...over };
}
const post = (u, over) => rpc('post_job', u.token, { p_job: job(over), p_client_request_id: crypto.randomUUID() });
let MINE = [];
const mine = (r) => (r.body || []).filter((x) => MINE.includes(x.job_id));
const feed = async (label, tok, args) => { const r = await rpc('nearby_jobs', tok, args || {}); scan.scan('feed ' + label, r.text); return r; };
const detail = async (label, tok, id, area) => { const r = await rpc('get_job', tok, area ? { p_job_id: id, p_area_id: area } : { p_job_id: id }); scan.scan('detail ' + label, r.text); return r; };

require('./lib/gate.js').setGate(psql, false);      // D30: this file describes the rules without the approval gate
(async () => {
  console.log('API contract test (slice 3: worker feed and job detail) against ' + K.url);
  const orphans = psql("select id from public.profiles p where display_name like 'Api %' and not exists (select 1 from auth.users u where u.id = p.id)").trim();
  const oldIds = [...idsOfPhones(), ...(orphans ? orphans.split('\n').map((x) => x.trim()).filter(Boolean) : [])];
  for (const id of oldIds) await deleteAuthUser(id);
  cleanup(oldIds); dropCats();
  const created = [];
  try {
    const EV = await newUser(PH.EV), EH = await newUser(PH.EH), EN = await newUser(PH.EN), EM = await newUser(PH.EM), W1 = await newUser(PH.W1), W2 = await newUser(PH.W2), UN = await newUser(PH.UN), EO = await newUser(PH.EO);
    created.push(EV.id, EH.id, EN.id, EM.id, W1.id, W2.id, UN.id, EO.id);
    await onboard(EV, 'EV', 'Shop Verified', 'shop', 'Market Road', 9.595, 76.53);
    await onboard(EH, 'EH', SENT_NAME, 'household', SENT_ADDR, 9.5712, 76.5513);
    await onboard(EN, 'EN', 'Shop Newbie', 'restaurant', 'Temple Road', 9.601, 76.54);
    await onboard(EM, 'EM', 'Far Workshop', 'workshop', 'Canal Road', 9.4442, 76.541);
    await onboard(W1, 'W1'); await onboard(W2, 'W2'); await onboard(EO, 'EO', 'Only Shop', 'shop', 'Side Road', 9.6, 76.52);
    psql(`delete from public.seeker_profiles where user_id = '${EO.id}'`, 'supabase_admin');                       // an employer with no seeker space
    psql(`select app_private.set_employer_verified('${EV.id}'), app_private.set_employer_verified('${EM.id}')`);
    for (const [label, v] of [['address note', SENT_ADDR], ['household real name', SENT_NAME], ['employer id EV', EV.id], ['employer id EH', EH.id], ['employer id EN', EN.id], ['employer id EM', EM.id]]) scan.addSentinel(label, v);
    for (const [k, p] of Object.entries(PH)) { scan.addSentinel('phone ' + k, p); scan.addSentinel('phone tail ' + k, p.slice(2)); }
    const trueAprx = [[9.5712, 76.5513], [9.601, 76.54]];

    // ---------- fixtures through the real post_job ----------
    let r = await post(EV, { title: 'Exact premises job', start_at: iso(5 * H), end_at: iso(9 * H), description: 'Serve at the counter', requirements: 'Bring ID', pay_min_inr: 900 });
    const jV = r.body.job_id; check(r.status === 200 && r.body.moderation === 'clear' && r.body.location_exposure === 'exact', 'fixture: a verified employer posts exact premises (clear)', r.body);
    r = await post(EH, { title: 'Home function help', start_at: iso(6 * H), end_at: iso(10 * H), site_kind: 'private_or_home', pay_min_inr: 700 });
    const jH = r.body.job_id; check(r.status === 200 && r.body.moderation === 'held' && r.body.location_exposure === 'approx', 'fixture: a household first post is held and approximate', r.body);
    r = await post(EN, { title: 'New shop helper', start_at: iso(7 * H), end_at: iso(11 * H), pay_min_inr: 600 });
    const jN = r.body.job_id; check(r.status === 200 && r.body.moderation === 'held', 'fixture: a new business first post is held', r.body);
    r = await post(EM, { title: 'Far workshop job', start_at: iso(8 * H), end_at: iso(12 * H), pay_type: 'per_hour', pay_min_inr: 90, category_slug: 'workshop_assistant' });
    const jM = r.body.job_id; MINE = [jV, jH, jN, jM]; check(r.status === 200 && r.body.moderation === 'clear', 'fixture: a verified employer 16 km away posts per hour pay', r.body);
    psql(`update public.jobs set moderation_status = 'clear' where id in ('${jH}', '${jN}')`);                           // the founder approves both
    const trueV = psql(`select st_y(location::geometry) || ',' || st_x(location::geometry) from app_private.job_private where job_id = '${jV}'`).trim();

    // ---------- the area ----------
    console.log('\n[S3-24, S3-70: the saved area, never coordinates]');
    r = await rpc('set_seeker_area', W1.token, { p_area_id: 1 });
    check(r.status === 200 && r.body.ok === true && r.body.area_id === 1, 'set_seeker_area saves the area', r);
    r = await rpc('get_me', W1.token, {}); scan.scan('get_me W1', r.text);
    check(r.status === 200 && r.body.seeker && r.body.seeker.area_id === 1, 'the saved area reads back from get_me', r.body && r.body.seeker);
    r = await rpc('set_seeker_area', W2.token, { p_area_id: 3 });
    check(r.status === 200, 'second worker lives in Pala', r);
    r = await rpc('set_seeker_area', W1.token, { p_area_id: 99999 }); scan.scan('set area bad', r.text);
    check(isErr(r, 422, 'INVALID_AREA', 'area') && r.body.code === 'PT422', 'a bad area is 422 INVALID_AREA with hint area', r);
    r = await rpc('set_seeker_area', EO.token, { p_area_id: 1 });
    check(isErr(r, 412, 'NEEDS_SETUP', 'seeker'), 'an employer-only account gets 412 NEEDS_SETUP', r);
    r = await rpc('set_seeker_area', UN.token, { p_area_id: 1 });
    check(r.status === 412 && r.body.message === 'ONBOARDING_REQUIRED', 'an un-onboarded account gets 412 ONBOARDING_REQUIRED', r);
    r = await http('POST', '/rest/v1/rpc/set_seeker_area', { body: { p_area_id: 1 } });
    check(r.status === 401 || r.status === 403, 'anon cannot call set_seeker_area', r.status);

    // ---------- the feed ----------
    console.log('\n[S3-01, 03, 40 to 45: the feed]');
    r = await feed('W1 default', W1.token, {});
    const rows = r.body || [];
    const titles = rows.map((x) => x.title);
    check(r.status === 200 && Array.isArray(rows), 'the feed answers 200 with a list', r);
    check(['Exact premises job', 'Home function help', 'New shop helper'].every((t) => titles.includes(t)) && !titles.includes('Far workshop job'), 'S3-01: the three near jobs are listed (held ones released by the founder), the one 16 km away is not at 15 km', titles);
    check(rows.every((x) => keysOf(x) === FEED_KEYS.join()), 'S3-45: every row has exactly the 25 documented keys', rows[0] && Object.keys(rows[0]));
    check(rows.every((x) => HIDDEN.every((k) => !(k in x)) && !('employer_id' in x) && !('lat' in x) && !('lng' in x)), 'S3-45: no employer_id, photo_path, lat, lng, moderation or screening key in any row');
    const rV = rows.find((x) => x.title === 'Exact premises job'), rH = rows.find((x) => x.title === 'Home function help'), rN = rows.find((x) => x.title === 'New shop helper');
    check(rV && rV.location_exposure === 'exact' && rV.distance_m % 100 === 0 && rV.distance_m !== null, 'S3-41: exact premises show a distance in 100 m steps', rV);
    check(rH && rH.location_exposure === 'approx' && rH.distance_m === null && rH.public_radius_m === 750 && rH.band_hi_km - rH.band_lo_km === 2, 'S3-40: a household job is approximate: 750 m circle, 2 km band, no exact distance', rH);
    check(rN && rN.location_exposure === 'approx' && rN.distance_m === null, 'S3-40: so is the business of an employer who is not verified yet', rN);
    check(/^(Home in |Private home)/.test(rH.employer_name) && rV.employer_name === 'Shop Verified', 'S3-42: a household shows its label, a business its name', [rH.employer_name, rV.employer_name]);
    check(rows.every((x) => x.employer_rating === null && x.employer_rating_count === 0), 'the rating is null until slice 6 ("New")');
    check(rH.area_name === null || typeof rH.area_name === 'string', 'D27: area_name is present (a string, or null when the job has no area)', rH.area_name);
    const order = rows.map((x) => [x.rescue_rank, x.ist_day, x.sort_dist_m, x.job_id]);
    check(order.every((a, i) => i === 0 || JSON.stringify(a) !== JSON.stringify(order[i - 1]) && (a[0] > order[i - 1][0] || (a[0] === order[i - 1][0] && (a[1] > order[i - 1][1] || (a[1] === order[i - 1][1] && (a[2] > order[i - 1][2] || (a[2] === order[i - 1][2] && a[3] > order[i - 1][3]))))))), 'S3-05: the server order is rescue, IST day, distance (100 m), id');
    r = await feed('EV own', EV.token, { p_radius_m: 50000 });
    check(r.status === 200 && !(r.body || []).some((x) => x.title === 'Exact premises job'), 'S3-04: an employer who is also a worker does not see their own post in their feed', (r.body || []).map((x) => x.title));
    r = await detail('EV own', EV.token, jV);
    check(isErr(r, 404, 'JOB_NOT_FOUND'), 'S3-04: and get_job on their own post is JOB_NOT_FOUND', r);
    r = await feed('UN', UN.token, {});
    check(r.status === 200 && JSON.stringify(r.body) === '[]', 'S3-03: an un-onboarded user gets an empty list, no error', r);
    r = await feed('EO', EO.token, {});
    check(isErr(r, 412, 'SEEKER_PROFILE_REQUIRED', 'seeker'), 'S3-03: an employer with no seeker space gets 412 SEEKER_PROFILE_REQUIRED', r);
    r = await anon('POST', '/rest/v1/rpc/nearby_jobs');
    check(r.status === 401 || r.status === 403, 'S3-48: anon is refused (401)', r.status);
    r = await feed('W2 default', W2.token, {});
    check(r.status === 200 && JSON.stringify(r.body) === '[]', 'a worker in Pala (5 km radius) sees nothing near Pala', r.body);
    r = await feed('W2 area 1', W2.token, { p_area_id: 1, p_radius_m: 25000 });
    check(r.status === 200 && mine(r).length >= 3, 'p_area_id overrides the saved area for one call (the app sends an area id, never coordinates)', r.body && r.body.length);

    // ---------- filters ----------
    console.log('\n[S3-10 to 14: filters]');
    const day = istDay(Date.now() + 5 * H);
    r = await feed('date match', W1.token, { p_date_from: day, p_date_to: day });
    check(r.status === 200 && r.body.some((x) => x.title === 'Exact premises job') && r.body.every((x) => x.ist_day === day), 'S3-10: an IST day returns jobs of that IST day only', r.body && r.body.map((x) => x.ist_day));
    r = await feed('date none', W1.token, { p_date_from: istDay(Date.now() + 30 * D), p_date_to: istDay(Date.now() + 31 * D) });
    check(r.status === 200 && JSON.stringify(r.body) === '[]', 'S3-10: another day returns nothing', r.body);
    r = await feed('category', W1.token, { p_category_slugs: ['workshop_assistant', 'no_such_slug'], p_radius_m: 50000 });
    check(r.status === 200 && mine(r).length === 1 && mine(r)[0].title === 'Far workshop job', 'S3-12: categories any-of; an unknown slug just matches nothing', r.body && r.body.map((x) => x.title));
    r = await feed('pay hour', W1.token, { p_pay_type: 'per_hour', p_radius_m: 50000 });
    check(r.status === 200 && mine(r).length === 1 && r.body.every((x) => x.pay_type === 'per_hour'), 'S3-13: pay type per hour', r.body && r.body.map((x) => x.title));
    r = await feed('pay day min 500', W1.token, { p_pay_type: 'per_day', p_pay_min: 500, p_radius_m: 50000 });
    check(r.status === 200 && mine(r).length === 3 && r.body.every((x) => x.pay_type === 'per_day'), 'S3-13: a Rs 500 per day minimum never matches the Rs 90 per hour job', r.body && r.body.map((x) => x.title));
    r = await feed('pay day min 800', W1.token, { p_pay_type: 'per_day', p_pay_min: 800, p_radius_m: 50000 });
    check(r.status === 200 && mine(r).length === 1 && mine(r)[0].title === 'Exact premises job' && r.body.every((x) => x.pay_min_inr >= 800), 'S3-13: the minimum compares with the job pay (only the Rs 900 job meets Rs 800)', r.body && r.body.map((x) => x.title));
    r = await feed('radius 5', W1.token, { p_radius_m: 5000 });
    check(r.status === 200 && mine(r).length === 3, 'S3-14: 5 km holds the three near jobs', mine(r).length);
    r = await feed('radius 50', W1.token, { p_radius_m: 50000 });
    check(r.status === 200 && mine(r).length === 4, 'S3-14: Anywhere in Kottayam (50 km) adds the far job', r.body && r.body.length);

    // ---------- thin supply (S3-20) ----------
    console.log('\n[S3-20: Farther away]');
    r = await feed('thin default', W1.token, {});
    const inRange = mine(r).length;
    check(inRange < 4 && mine(r).length === 3, 'thin supply: fewer than 4 jobs in range at the default distance (' + inRange + ')');
    r = await feed('thin farther', W1.token, { p_radius_m: 50000, p_beyond_m: 15000, p_limit: 5 });
    check(r.status === 200 && mine(r).length === 1 && mine(r)[0].title === 'Far workshop job' && r.body.every((x) => x.sort_dist_m > 15000), 'D27: the one extra call (50 km, beyond the default distance) returns only the farther job', r.body && r.body.map((x) => x.title));
    r = await feed('thin farther cat', W1.token, { p_radius_m: 50000, p_beyond_m: 15000, p_limit: 5, p_category_slugs: ['kitchen_helper'] });
    check(r.status === 200 && r.body.every((x) => x.category_slug === 'kitchen_helper') && mine(r).length === 0, 'D27: the farther call keeps the active filters', r.body);

    // ---------- paging ----------
    console.log('\n[S3-06, 07: paging]');
    const walk = async (size) => { const ids = []; let cur = null, pages = 0; do { const a = { p_radius_m: 50000, p_limit: size, ...(cur || {}) }; const x = await feed('page ' + pages, W1.token, a); if (x.status !== 200) return { err: x }; pages++; ids.push(...x.body.map((q) => q.job_id)); const l = x.body[x.body.length - 1];
      cur = x.body.length === size ? { p_after_rank: l.rescue_rank, p_after_day: l.ist_day, p_after_dist: l.sort_dist_m, p_after_id: l.job_id } : null; } while (cur && pages < 50); return { ids, pages }; };
    const w1 = await walk(1), all = (await feed('all', W1.token, { p_radius_m: 50000, p_limit: 50 })).body.map((x) => x.job_id);
    check(!w1.err && JSON.stringify(w1.ids) === JSON.stringify(all) && w1.ids.length >= 4, 'S3-06: paging one row at a time follows the cursor: same list, no repeat, no gap', w1);
    r = await feed('cursor partial', W1.token, { p_after_id: crypto.randomUUID() });
    check(isErr(r, 422, 'INVALID_CURSOR', 'cursor') && r.body.code === 'PT422', 'S3-07: a partial cursor is 422 INVALID_CURSOR, not an empty page', r);

    // ---------- malformed calls (S3-16) ----------
    console.log('\n[S3-16: hardening, samples over HTTP]');
    const bad = [['limit 0', { p_limit: 0 }, 'INVALID_LIMIT', 'limit'], ['limit 51', { p_limit: 51 }, 'INVALID_LIMIT', 'limit'], ['one coordinate', { p_lat: 9.59 }, 'INVALID_LOCATION', 'point'],
      ['outside the pilot box', { p_lat: 12.9, p_lng: 77.6 }, 'INVALID_LOCATION', 'bbox'], ['unknown area', { p_area_id: 99999 }, 'INVALID_AREA', 'area'], ['radius 100000', { p_radius_m: 100000 }, 'INVALID_RADIUS', 'radius'],
      ['radius 0', { p_radius_m: 0 }, 'INVALID_RADIUS', 'radius'], ['dates reversed', { p_date_from: '2026-12-10', p_date_to: '2026-12-09' }, 'INVALID_DATE_RANGE', 'range'],
      ['range over 62 days', { p_date_from: '2026-12-01', p_date_to: '2027-03-01' }, 'INVALID_DATE_RANGE', 'range'], ['pay min without a type', { p_pay_min: 500 }, 'INVALID_FILTER', 'pay_min'],
      ['pay type weekly', { p_pay_type: 'ZZSENT-weekly' }, 'INVALID_FILTER', 'pay_type'], ['12 categories', { p_category_slugs: Array.from({ length: 12 }, (_, i) => 'ZZSENT' + i) }, 'INVALID_FILTER', 'categories'],
      ['cursor without id', { p_after_rank: 1, p_after_day: '2026-12-10', p_after_dist: 100 }, 'INVALID_CURSOR', 'cursor']];
    for (const [label, args, msg, hint] of bad) {
      r = await feed('bad ' + label, W1.token, args);
      check(isErr(r, 422, msg, hint) && r.body.code === 'PT422' && !r.text.includes('ZZSENT') && !/^(22|23)/.test(r.body.code), label + ': 422 ' + msg + ' hint ' + hint + ', no echo, never a raw 22 or 23 error', r);
    }

    // ---------- detail ----------
    console.log('\n[S3-30 to 34, 40 to 44: detail]');
    r = await detail('V', W1.token, jV);
    const dV = r.body;
    check(r.status === 200 && keysOf(dV) === DETAIL_KEYS.join(), 'S3-45: the detail has exactly the 36 documented keys (slice 3: 28, slice 7 adds employer_id (null unless an application exists), slice 4 adds job_status, under_review, applications_open, my_application, slice 5a adds employer_cancels_late)', r.status === 200 ? Object.keys(dV) : r);
    check(HIDDEN.every((k) => !(k in dV)), 'S3-34: no photo, phone, address, moderation or counter in the detail');
    check(dV.requirements === 'Bring ID' && dV.description === 'Serve at the counter' && dV.employer_business_type === 'shop' && dV.employer_name === 'Shop Verified', 'the detail carries description, requirements, label and business type');
    check(Math.abs(dV.lat - 9.595) < 1e-6 && Math.abs(dV.lng - 76.53) < 1e-6 && dV.location_exposure === 'exact' && dV.distance_m % 100 === 0, 'S3-41: an exact job shows the exact published point and a 100 m distance', [dV.lat, dV.lng, dV.distance_m]);
    r = await detail('H', W1.token, jH);
    const dH = r.body;
    check(r.status === 200 && dH.location_exposure === 'approx' && dH.distance_m === null && dH.employer_business_type === null && /^(Home in |Private home)/.test(dH.employer_name) && dH.public_radius_m === 750, 'S3-40/42: household detail: approximate, label only, no business type', dH);
    check(!(Math.abs(dH.lat - 9.5712) < 5e-5 && Math.abs(dH.lng - 76.5513) < 5e-5), 'S3-40: the detail shows the published centre, not the true point', [dH.lat, dH.lng]);
    const gap = Number(psql(`select round(st_distance(j.public_location, p.location)) from public.jobs j join app_private.job_private p on p.job_id = j.id where j.id = '${jH}'`).trim());
    check(gap >= 50, 'S3-40: the published centre is at least 50 m from the true point (so the check can fail)', gap);
    r = await detail('N', W1.token, jN);
    check(r.status === 200 && r.body.location_exposure === 'approx', 'an unverified business is approximate in the detail too', r.body);
    r = await detail('V area', W2.token, jV, 1);
    check(r.status === 200 && r.body.distance_m === dV.distance_m, 'p_area_id sets where the distance is measured from', r.body && r.body.distance_m);
    r = await detail('V bad area', W1.token, jV, 99999);
    check(isErr(r, 422, 'INVALID_AREA', 'area'), 'get_job with an unknown area is INVALID_AREA', r);
    const unknown = await detail('unknown', W1.token, crypto.randomUUID());
    check(isErr(unknown, 404, 'JOB_NOT_FOUND') && unknown.body.hint === null, 'S3-31: a job that does not exist is 404 JOB_NOT_FOUND with no hint', unknown);
    const cases = {
      held: `update public.jobs set moderation_status = 'held' where id = '${jN}'`, removed: `update public.jobs set moderation_status = 'removed' where id = '${jN}'`,
      cancelled: `update public.jobs set status = 'cancelled' where id = '${jN}'`, 'starts in 29 minutes': `update public.jobs set start_at = now() + interval '29 minutes', end_at = now() + interval '5 hours' where id = '${jN}'`,
      started: `update public.jobs set start_at = now() - interval '10 minutes', end_at = now() + interval '5 hours' where id = '${jN}'`, 'full, no standby': `update public.jobs set status = 'filled', confirmed_count = needed_count where id = '${jN}'`,
    };
    const orig = psql(`select moderation_status || '|' || status || '|' || start_at || '|' || end_at || '|' || confirmed_count from public.jobs where id = '${jN}'`).trim().split('|');
    for (const [label, sql] of Object.entries(cases)) {
      psql(`set session_replication_role = replica; ${sql}`, 'supabase_admin');
      r = await detail('N ' + label, W1.token, jN);
      check(r.status === 404 && r.text.replace(/\s/g, '') === unknown.text.replace(/\s/g, ''), 'S3-31: ' + label + ' answers byte-for-byte like a job that never existed', r.text);
      const f = await feed('N ' + label, W1.token, {}); check(f.status === 200 && !f.body.some((x) => x.job_id === jN), 'S3-01: ' + label + ': absent from the feed', f.body && f.body.length);
      psql(`set session_replication_role = replica; update public.jobs set moderation_status = '${orig[0]}', status = '${orig[1]}', start_at = '${orig[2]}', end_at = '${orig[3]}', confirmed_count = ${orig[4]} where id = '${jN}'`, 'supabase_admin');
    }
    r = await detail('N restored', W1.token, jN);
    check(r.status === 200, 'the job is visible again after restoring it', r);
    r = await detail('UN', UN.token, jV); check(r.status === 404 && r.text.replace(/\s/g, '') === unknown.text.replace(/\s/g, ''), 'S3-31: an un-onboarded caller gets the same answer', r);
    r = await detail('EO', EO.token, jV); check(isErr(r, 412, 'SEEKER_PROFILE_REQUIRED', 'seeker'), 'an employer with no seeker space gets 412 SEEKER_PROFILE_REQUIRED', r);
    r = await http('POST', '/rest/v1/rpc/get_job', { body: { p_job_id: crypto.randomUUID() } }); check(r.status === 401 || r.status === 403, 'anon is refused on get_job', r.status);

    // ---------- direct reads (S3-46), contact and location (S3-47), admin functions (S3-48) ----------
    console.log('\n[S3-46 to 48: direct reads, contact, admin calls]');
    r = await get('jobs?select=*', W1.token); scan.scan('jobs select=*', r.text);
    check(r.status === 403 && r.body.code === '42501', 'S3-46: select=* on jobs is refused (columns are granted one by one)', r.status);
    r = await get('jobs?select=id,title,status,start_at,pay_min_inr', W1.token); scan.scan('jobs granted columns', r.text);
    check(r.status === 200 && r.body.every((x) => !('employer_id' in x)), 'S3-46: granted columns work and carry nothing hidden', r.status);
    for (const col of ['client_request_id', 'moderation_reason', 'content_hash']) { r = await get('jobs?select=' + col, W1.token); scan.scan('jobs ' + col, r.text); check(r.status === 403 && r.body.code === '42501', 'S3-46: jobs.' + col + ' cannot be read', r.status); }
    r = await get('employer_profiles?select=business_name', W1.token); scan.scan('business_name', r.text);
    check(r.status === 403, 'S3-46: employer_profiles.business_name (the household real name) cannot be read', r.status);
    r = await get('employer_profiles?select=*', W1.token); scan.scan('employer_profiles *', r.text);
    check(r.status === 403, 'S3-46: select=* on employer_profiles is refused', r.status);
    for (const t of ['job_private', 'employer_private', 'place_centres', 'job_screening', 'activity_days']) { r = await get(t + '?select=*', W1.token); scan.scan(t, r.text); check(r.status === 404 || r.status === 403 || r.status === 406, 'S3-46: ' + t + ' is not reachable (HTTP ' + r.status + ')', r.status); }
    r = await rpc('apply_to_job', W1.token, { p_job_id: jV }); scan.scan('apply', r.text);
    const appId = psql(`select id from public.applications where job_id = '${jV}' and seeker_id = '${W1.id}'`).trim();
    check(r.status === 200 && appId, 'fixture: W1 applies (a pending application)', r);
    for (const fn of ['get_job_location', 'get_contact']) {
      r = await rpc(fn, W1.token, { p_application_id: appId }); scan.scan(fn + ' pending', r.text);
      check(r.status === 403 && !r.text.includes(SENT_ADDR) && !r.text.includes(PH.EV), 'S3-47: ' + fn + ' for a pending application is refused with a stable code and nothing leaks', r);
      r = await rpc(fn, W2.token, { p_application_id: appId }); scan.scan(fn + ' other', r.text);
      check(r.status >= 400 && !r.text.includes(PH.EV), 'S3-47: ' + fn + ' for a different worker application is refused', r.status);
    }
    for (const fn of ['admin_dashboard_counts', 'admin_metrics', 'admin_list_audit', 'admin_list_categories', 'admin_list_held_jobs', 'admin_list_employers_to_verify']) {
      r = await rpc(fn, W1.token, {}); scan.scan(fn, r.text); check(isErr(r, 403, 'FORBIDDEN'), 'S3-48: a worker calling ' + fn + ' is FORBIDDEN', r);
    }
    r = await rpc('admin_verify_employer', W1.token, { p_employer_id: EV.id, p_verified: true }); scan.scan('admin_verify', r.text); check(isErr(r, 403, 'FORBIDDEN'), 'S3-48: a worker calling admin_verify_employer is FORBIDDEN', r);
    r = await rpc('get_public_config', W1.token, {}); scan.scan('config', r.text);
    check(r.status === 200 && r.body.limits.feed && r.body.limits.feed.page_size === 20 && r.body.limits.feed.min_minutes_before_start === 30 && r.body.limits.feed.thin_supply_threshold === 4 && r.body.limits.feed.farther_max === 5, 'the feed thresholds come from get_public_config().limits.feed', r.body && r.body.limits.feed);

    // ---------- M10 (S3-62) ----------
    console.log('\n[S3-62: activity]');
    const rowsA = psql(`select role || '|' || day from app_private.activity_days where user_id = '${W1.id}'`).trim().split('\n').filter(Boolean);
    check(rowsA.length === 1 && rowsA[0] === 'seeker|' + istDay(Date.now()), 'S3-62: many first-page calls left exactly one activity_days row (user, IST day, seeker)', rowsA);
    check(psql(`select count(*) from app_private.activity_days where user_id in ('${UN.id}', '${EO.id}')`).trim() === '0', 'S3-62: an un-onboarded or employer-only caller wrote nothing');
    check(psql(`select count(*) from app_private.activity_days where user_id = '${W2.id}'`).trim() === '1', 'the second worker has one row too');

    // ---------- the surface registry (S3-49) ----------
    console.log('\n[S3-49: seeker_surface.json]');
    const reg = JSON.parse(fs.readFileSync(path.join(__dirname, 'seeker_surface.json'), 'utf8'));
    const liveRpcs = psql("select string_agg(distinct p.proname, ',' order by p.proname) from pg_proc p where p.pronamespace = 'public'::regnamespace and has_function_privilege('authenticated', p.oid, 'execute')").trim().split(',');
    const liveTables = psql("select string_agg(distinct c.relname, ',' order by c.relname) from pg_class c join information_schema.column_privileges cp on cp.table_name = c.relname and cp.table_schema = 'public' and cp.grantee = 'authenticated' and cp.privilege_type = 'SELECT' where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'v', 'm', 'p')").trim().split(',');
    const missingRpc = liveRpcs.filter((n) => !reg.rpcs[n]), staleRpc = Object.keys(reg.rpcs).filter((n) => !liveRpcs.includes(n));
    const missingTbl = liveTables.filter((n) => !reg.tables[n]), staleTbl = Object.keys(reg.tables).filter((n) => !liveTables.includes(n));
    check(missingRpc.length === 0, 'S3-49: every RPC a user can execute is listed in seeker_surface.json (add a new one there and scan it)', missingRpc);
    check(staleRpc.length === 0, 'S3-49: the registry lists no RPC that no longer exists', staleRpc);
    check(missingTbl.length === 0 && staleTbl.length === 0, 'S3-49: every table a user can read is listed, and no stale entry', [missingTbl, staleTbl]);
    const entries = [...Object.entries(reg.rpcs), ...Object.entries(reg.tables)];
    check(entries.every(([, e]) => (e.seeker === 'scanned') || (e.seeker === 'exempt' && typeof e.why === 'string' && e.why.length > 10)), 'S3-49: every entry is scanned or has a written exemption');
    const catalogue = psql("select string_agg(name, ',' order by name) from app_private.rpc_catalogue where status = 'written'").trim().split(',');
    check(liveRpcs.every((n) => catalogue.includes(n)), 'S3-49: every executable RPC is in the written catalogue');

    // ---------- the scan ----------
    console.log('\n[S3-43, 44, 48: the sentinel scan of every body above]');
    check(scan.selfTest().length === 0, 'S3-49: the scanner self-test finds every planted sentinel and pattern and has no false positive on uuids, dates and decimals', scan.selfTest());
    check(scan.count() >= 60, 'S3-48: at least 60 response bodies were scanned (' + scan.count() + ', ' + scan.bytes() + ' bytes)');
    const leaks = scan.report();
    check(leaks.length === 0, 'S3-43/44/42: no sentinel (address note, household name, phones, employer ids, +91, wa.me, tel:, digit runs) in any body', leaks);
    const nums = []; for (const b of ['x']) { /* numbers are checked against the true points below */ }
    const bodyText = JSON.stringify(rows) + JSON.stringify(dH) + JSON.stringify((await feed('final', W1.token, { p_radius_m: 50000 })).body);
    const decimals = (bodyText.match(/-?\d+\.\d+/g) || []).map((x) => Number(Number(x).toFixed(4)));
    check(trueAprx.every(([la, ln]) => !decimals.includes(la) && !decimals.includes(ln)), 'S3-40: no number in the feed or detail equals the true latitude or longitude of an approximate job to 4 decimals', decimals.length);
    check(decimals.includes(9.595) || JSON.stringify(dV).includes('9.595'), 'S3-41: the scan does see numbers (the exact point of the verified employer appears in its own detail)');
  } catch (e) {
    failed++; failures.push('exception: ' + e.message); console.log('  FAIL exception ' + (e.stack || e.message));
  } finally {
    try { const ids = [...created, ...idsOfPhones()]; for (const id of ids) await deleteAuthUser(id); cleanup([...new Set(ids)]); dropCats(); } catch (e) { console.log('  (cleanup problem: ' + e.message + ')'); }
  }
  console.log('\n' + passed + ' passed, ' + failed + ' failed');
  if (failed) { console.log('FAILED: ' + failures.join(' | ')); process.exit(1); }
})();
