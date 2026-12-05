'use strict';
// LOCAL ONLY helpers shared by seed_demo_feed.js, seed_perf_jobs.js and perf_feed.js: psql into the local database container, a small HTTP client for the local API, throw-away
// users, and a data cleaner for the users these scripts create. Everything refuses to run unless the API is 127.0.0.1 or localhost, the database is the local stack and the
// database says app_config runtime env = local (the same guard idea as create_admin_user.js and gate 8). Never run against a hosted project.
const { execSync } = require('node:child_process');
const path = require('node:path');
const { localKeys } = require('../create_admin_user.js');

const DOCKER_BIN = process.env.LOCALAPPDATA ? path.join(process.env.LOCALAPPDATA, 'Programs', 'DockerDesktop', 'resources', 'bin') : '';
const K = localKeys();
const PASS = 'Local-demo-pass-1!';

function psql(sql, user = 'postgres') {
  return execSync(`docker exec -i supabase_db_app psql -U ${user} -d postgres -X -q -At -v ON_ERROR_STOP=1`, { input: sql, encoding: 'utf8', maxBuffer: 64 * 1024 * 1024,
    env: { ...process.env, PATH: DOCKER_BIN + path.delimiter + process.env.PATH }, stdio: ['pipe', 'pipe', 'pipe'] });
}
function assertLocal() {
  const env = psql("select value ->> 'env' from app_private.app_config where key = 'runtime'").trim();
  if (env !== 'local') throw new Error('refusing to run: app_config runtime env is "' + env + '", not local');
}
async function http(method, p, { token, body, svc } = {}) {
  const r = await fetch(K.url + p, { method, headers: { apikey: svc ? K.svc : K.anon, 'content-type': 'application/json', authorization: 'Bearer ' + (token || (svc ? K.svc : K.anon)) },
    body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await r.text(); let json = null; try { json = text ? JSON.parse(text) : null; } catch { /* not json */ }
  return { status: r.status, body: json, text };
}
const rpc = (name, token, args) => http('POST', '/rest/v1/rpc/' + name, { token, body: args || {} });

async function newUser(phone) {
  const existing = psql(`select id from auth.users where phone = '${phone}'`).trim();
  if (existing) await deleteAuthUser(existing);
  let r = await http('POST', '/auth/v1/admin/users', { svc: true, body: { phone, phone_confirm: true, password: PASS } });
  if (r.status !== 200) throw new Error('create user ' + r.status + ' ' + r.text);
  const id = r.body.id;
  r = await http('POST', '/auth/v1/token?grant_type=password', { body: { phone, password: PASS } });
  if (r.status !== 200) throw new Error('sign in ' + r.status + ' ' + r.text);
  return { id, token: r.body.access_token, phone };
}
async function deleteAuthUser(id) { await http('DELETE', '/auth/v1/admin/users/' + id, { svc: true }); }

// seeker onboarding, then (when type is given) the employer space. area_id null with a point lets the server pick; the feed needs a saved area, so set_seeker_area is called when areaId is given.
async function onboard(u, label, { type, name, address, lat, lng, areaId, radiusKm = 15 } = {}) {
  const v = (await rpc('get_public_config', u.token)).body.versions;
  let r = await rpc('accept_terms', u.token, { p_terms_version: v.terms_version, p_privacy_version: v.privacy_version, p_age_confirmed: true, p_locale: 'en' });
  if (r.status !== 200) throw new Error('accept_terms ' + r.text);
  r = await rpc('complete_onboarding', u.token, { p_mode: 'seeker', p_display_name: 'Demo ' + label, p_dob: '1990-01-01', p_area_id: null, p_lat: 9.5916, p_lng: 76.5222, p_skills: ['catering_waiter'], p_radius_km: radiusKm });
  if (r.status !== 200 || !r.body.ok) throw new Error('complete_onboarding ' + r.text);
  if (type) {
    r = await rpc('setup_space', u.token, { p_mode: 'employer', p_details: { business_name: name, business_type: type, address_text: address, lat, lng } });
    if (r.status !== 200 || !r.body.ok) throw new Error('setup_space ' + r.text);
  }
  if (areaId) { r = await rpc('set_seeker_area', u.token, { p_area_id: areaId }); if (r.status !== 200) throw new Error('set_seeker_area ' + r.text); }
}

// removes everything the given users own (jobs, applications, notifications, profile rows ...) without touching reference data. The audit log is append-only and is left alone.
function cleanup(ids) {
  if (!ids.length) return;
  const arr = '(select id from t_ids)';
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
              and c.table_name not in ('profiles','categories','areas','audit_log') loop
    if r.col = 'id' and r.t not in ('jobs','applications') then continue; end if;
    pred := case r.col when 'job_id' then 'job_id in (select id from t_jobs)' when 'application_id' then 'application_id in (select id from t_apps)'
                       when 'id' then case r.t when 'jobs' then 'id in (select id from t_jobs)' else 'id in (select id from t_apps)' end
                       else format('%I in (select id from t_ids)', r.col) end;
    execute format('delete from %I.%I where %s', r.s, r.t, pred);
  end loop;
  delete from public.profiles where id in ${arr};
  delete from app_private.rate_events where user_id in ${arr};
end $$;
commit;`, 'supabase_admin');
}
async function removeUsers(ids) { for (const id of ids) await deleteAuthUser(id); cleanup(ids); }

module.exports = { K, PASS, psql, http, rpc, newUser, deleteAuthUser, onboard, cleanup, removeUsers, assertLocal };
