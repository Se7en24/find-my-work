'use strict';
// Shared harness: real parallel connections, PostgREST-style impersonation, fixtures, purge, invariants.
const { Client } = require('pg');

const CFG = {
  host: process.env.PGHOST || '127.0.0.1',
  port: Number(process.env.PGPORT || 54322),
  database: process.env.PGDATABASE || 'postgres',
  adminUser: process.env.ADMIN_USER || 'supabase_admin',   // superuser: setup, purge, invariant checks only
  actorUser: process.env.ACTOR_USER || 'postgres',          // actors log in as this role, then `set local role authenticated` (PostgREST style)
  password: process.env.PGPASSWORD || 'postgres',
};
const PREFIX = 'fc000000-0000-4000-8000-';                  // every harness-owned user id starts with this; seed personas start with 00000000-
const empId = (n) => PREFIX + 'e' + String(n).padStart(11, '0');
const skrId = (n) => PREFIX + '5' + String(n).padStart(11, '0');

async function connect(user) {
  const c = new Client({ host: CFG.host, port: CFG.port, database: CFG.database, user: user || CFG.actorUser, password: CFG.password, application_name: 'fmw-concurrency' });
  c.on('error', () => {});
  await c.connect();
  return c;
}
const admin = () => connect(CFG.adminUser);

// ---------- deterministic RNG (seed is printed so a failing run can be replayed in shape) ----------
function rng(seed) {
  let a = seed >>> 0;
  return () => { a |= 0; a = (a + 0x6D2B79F5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}
const ri = (r, lo, hi) => lo + Math.floor(r() * (hi - lo + 1));
const pick = (r, arr) => arr[Math.floor(r() * arr.length)];
const shuffle = (r, arr) => { const a = arr.slice(); for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(r() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// ---------- impersonation ----------
// begin; set local role authenticated; request.jwt.claims for THIS transaction only (is_local = true), exactly what PostgREST does.
async function begin(client, uid) {
  const claims = JSON.stringify({ sub: uid, role: 'authenticated', aal: 'aal1', aud: 'authenticated' });
  await client.query(`begin; set local role authenticated; select set_config('request.jwt.claims', '${claims}', true), set_config('request.jwt.claim.sub', '${uid}', true)`);
}
// App-level errors carry PT4xx SQLSTATEs; anything else reaching the client is a defect candidate (raw 23xxx, 40P01, XX000 ...).
function classify(e) {
  const st = e.code || '';
  if (st === '40P01') return 'DEADLOCK';
  if (st === '40001') return 'SERIALIZATION';
  if (st.startsWith('PT')) return 'APP';
  return 'RAW';
}
const SIGS = {
  apply_to_job: '$1::uuid, $2::text',
  decide_application: '$1::uuid, $2::text',
  withdraw_application: '$1::uuid',
  cancel_job: '$1::uuid, $2::text, $3::text',
  unaccept_worker: '$1::uuid, $2::text, $3::uuid',
  register_device: '$1::text, $2::text, $3::text, $4::boolean',
  submit_rating: '$1::uuid, $2::int, $3::text',
  complete_job: '$1::uuid, $2::jsonb',
  report_content: '$1::text, $2::uuid, $3::text, $4::text',
  block_user: '$1::uuid',
};
// Prepared call: opens the txn now, returns a function that fires the RPC and commits (so many calls can be barrier-released together).
async function prepare(client, uid, fn, args) {
  await begin(client, uid);
  return async () => {
    const t0 = process.hrtime.bigint();
    try {
      const r = await client.query(`select public.${fn}(${SIGS[fn]}) as r`, args);
      await client.query('commit');
      return { ok: true, data: r.rows[0].r, ms: Number(process.hrtime.bigint() - t0) / 1e6 };
    } catch (e) {
      try { await client.query('rollback'); } catch (_) {}
      return { ok: false, msg: e.message, sqlstate: e.code, where: e.where, kind: classify(e), ms: Number(process.hrtime.bigint() - t0) / 1e6 };
    }
  };
}
async function call(client, uid, fn, args) { return (await prepare(client, uid, fn, args))(); }

// Fire many prepared calls at once. calls: [{client, uid, fn, args}]. Results keep input order.
async function fireAll(calls) {
  const fns = await Promise.all(calls.map((c) => prepare(c.client, c.uid, c.fn, c.args)));
  return Promise.all(fns.map((f) => f()));
}

class Pool {
  constructor(n) { this.n = n; this.clients = []; }
  async open() { this.clients = await Promise.all(Array.from({ length: this.n }, () => connect())); return this; }
  at(i) { return this.clients[i % this.clients.length]; }
  async close() { await Promise.all(this.clients.map((c) => c.end().catch(() => {}))); }
}

// ---------- fixtures ----------
const SQL_USERS = `
do $$
declare n_emp int := $1; n_skr int := $2; i int; u uuid; kott int := (select id from public.areas where name = 'Kottayam');
        loc geography := st_setsrid(st_makepoint(76.5300, 9.5950), 4326)::geography; role_ text;
begin
  for i in 1 .. (n_emp + n_skr) loop
    if i <= n_emp then u := ('${PREFIX}e' || lpad(i::text, 11, '0'))::uuid; role_ := 'employer';
    else u := ('${PREFIX}5' || lpad((i - n_emp)::text, 11, '0'))::uuid; role_ := 'seeker'; end if;
    continue when exists (select 1 from auth.users where id = u);
    insert into auth.users(id, instance_id, aud, role, phone, phone_confirmed_at, created_at, updated_at, raw_app_meta_data, raw_user_meta_data)
    values (u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', '9199980' || lpad(i::text, 5, '0'), now() - interval '60 days',
            now() - interval '60 days', now(), '{"provider":"phone","providers":["phone"]}', '{}');
    update public.profiles set created_at = now() - interval '60 days', display_name = 'Harness ' || role_ || ' ' || i, active_mode = role_::app_mode,
           onboarded_at = now() - interval '59 days' where id = u;
    insert into app_private.profile_private(user_id, date_of_birth, age_confirmed_at) values (u, date '1995-01-01', now() - interval '59 days')
      on conflict (user_id) do nothing;
    insert into public.consents(user_id, doc_type, doc_version, granted, app_locale) values (u, 'terms', '0.1', true, 'en'), (u, 'privacy', '0.1', true, 'en'), (u, 'age_declaration', 'v1', true, 'en');
    if role_ = 'seeker' then
      insert into public.seeker_profiles(user_id, skills, languages, home_area_id, radius_km) values (u, array['waiter'], array['malayalam'], kott, 15) on conflict (user_id) do nothing;
    else
      insert into app_private.employer_private(user_id, location) values (u, loc) on conflict (user_id) do nothing;
      insert into public.employer_profiles(user_id, business_name, business_type, area_id, public_location, location_exposure, public_radius_m)
        values (u, 'Harness Employer ' || i, 'restaurant', kott, loc, 'exact', 0) on conflict (user_id) do nothing;
      insert into app_private.employer_trust(user_id) values (u) on conflict do nothing;
      perform app_private.set_employer_verified(u, true, null);
    end if;
  end loop;
end $$`;
async function ensureUsers(adm, nEmp, nSkr) { await adm.query(SQL_USERS.replace('$1', String(nEmp)).replace('$2', String(nSkr))); }

// Job inserted directly (as the seed does): committed, unique id. Default start 72 h out keeps cancel tier 0 (no compensation rows).
async function createJob(adm, { employer, needed, backup = 0, startInHours = 72, durationH = 4 }) {
  const r = await adm.query(`
    with j as (
      insert into public.jobs(employer_id, client_request_id, category_slug, title, description, pay_type, pay_min_inr, pay_max_inr, start_at, end_at,
          public_location, public_radius_m, location_exposure, site_kind, area_id, needed_count, backup_count, status, moderation_status, published_at)
      select $1::uuid, gen_random_uuid(), 'catering_waiter', 'Harness job', 'concurrency harness job', 'per_day', 800, 800,
             date_trunc('hour', now()) + make_interval(hours => $4::int), date_trunc('hour', now()) + make_interval(hours => $4::int + $5::int),
             st_setsrid(st_makepoint(76.53, 9.595), 4326)::geography, 0, 'exact', 'business_premises', (select id from public.areas where name = 'Kottayam'),
             $2::int, $3::int, 'open', 'clear', now()
      returning id)
    , jp as (insert into app_private.job_private(job_id, location) select id, st_setsrid(st_makepoint(76.53, 9.595), 4326)::geography from j)
    , js as (insert into app_private.job_screening(job_id, score, decision, matches) select id, 0, 'clear', '[]' from j)
    select id from j`, [employer, needed, backup, startInHours, durationH]);
  return r.rows[0].id;
}
// Pending applications written directly (isolates the race under test from apply_to_job's own locks).
async function seedPending(adm, jobId, seekers) {
  const r = await adm.query(`insert into public.applications(job_id, seeker_id, status, applied_at)
      select $1::uuid, s, 'pending', now() - interval '1 hour' from unnest($2::uuid[]) s returning id, seeker_id`, [jobId, seekers]);
  const m = new Map(r.rows.map((x) => [x.seeker_id, x.id]));
  return seekers.map((s) => m.get(s));
}

// ---------- purge (superuser; replica mode so order and trigger guards do not matter; ONLY rows owned by harness ids) ----------
const PURGE = (withUsers) => `
begin;
set local session_replication_role = replica;
create temp table h_jobs on commit drop as select id from public.jobs where employer_id::text like '${PREFIX}%';
create temp table h_apps on commit drop as select id from public.applications where job_id in (select id from h_jobs) or seeker_id::text like '${PREFIX}%';
do $$
declare r record; pred text; skip text[] := ${withUsers ? 'array[]::text[]' : "array['profiles','profile_private','seeker_profiles','employer_profiles','employer_private','employer_trust','consents','blocks']"};
begin
  for r in select c.table_schema s, c.table_name t, c.column_name col from information_schema.columns c
             join information_schema.tables tb on tb.table_schema = c.table_schema and tb.table_name = c.table_name and tb.table_type = 'BASE TABLE'
            where c.table_schema in ('public','app_private') and c.udt_name in ('uuid','text')
              and c.column_name in ('job_id','application_id','user_id','employer_id','seeker_id','worker_id','actor_id','ratee_id','rater_id','blocker_id','blocked_id','reporter_id','target_user_id','reported_user_id')
              and not (c.table_name = any(skip)) loop
    pred := case r.col when 'job_id' then format('%I in (select id from h_jobs)', r.col) when 'application_id' then format('%I in (select id from h_apps)', r.col)
                       else format('%I::text like %L', r.col, '${PREFIX}%') end;
    execute format('delete from %I.%I where %s', r.s, r.t, pred);
  end loop;
  delete from app_private.audit_log where target_id in (select id::text from h_jobs union select id::text from h_apps) or target_id like '${PREFIX}%';
  delete from public.applications where id in (select id from h_apps);
  delete from public.jobs where id in (select id from h_jobs);
  ${withUsers ? `delete from public.profiles where id::text like '${PREFIX}%'; delete from auth.identities where user_id::text like '${PREFIX}%'; delete from auth.users where id::text like '${PREFIX}%';` : ''}
end $$;
commit;`;
async function purge(adm, withUsers = false) { await adm.query(PURGE(withUsers)); }

// ---------- invariants (ONE statement => one snapshot => consistent even while writers are active) ----------
const INV_SQL = `
with hj as (select * from public.jobs where employer_id::text like '${PREFIX}%'),
ha as (select a.* from public.applications a where a.job_id in (select id from hj)),
cnt as (select j.id, j.status, j.needed_count, j.backup_count, j.confirmed_count cc, j.backup_filled bf,
               count(a.id) filter (where a.status = 'accepted') rc, count(a.id) filter (where a.status = 'backup') rb
          from hj j left join ha a on a.job_id = j.id group by j.id, j.status, j.needed_count, j.backup_count, j.confirmed_count, j.backup_filled)
select
  (select count(*) from cnt where status in ('open','filled') and cc <> rc)                           as i1_confirmed_mismatch,
  (select count(*) from cnt where status in ('open','filled') and bf <> rb)                           as i2_backup_mismatch,
  (select count(*) from cnt where rc > needed_count or cc > needed_count or rb > backup_count or bf > backup_count) as i3_over_capacity,
  (select count(*) from cnt where status in ('open','filled') and ((status = 'filled') <> (cc >= needed_count))) as i4_status_mismatch,
  (select count(*) from ha x join ha y on x.seeker_id = y.seeker_id and x.id < y.id
      where x.status in ('accepted','attended','no_show') and y.status in ('accepted','attended','no_show') and x.accepted_period && y.accepted_period) as i5_double_booked,
  (select count(*) from cnt where status = 'cancelled' and (rc > 0 or rb > 0 or cc <> 0 or bf <> 0)) as i6_cancelled_with_holders,
  (select count(*) from ha where status = 'accepted' and accepted_period is null) as i7_accepted_no_period,
  (select count(*) from cnt) as jobs, (select count(*) from ha) as apps,
  (select count(*) from ha where status = 'accepted') as accepted, (select count(*) from ha where status = 'backup') as backups`;
async function invariants(adm, { reconcile = true } = {}) {
  const r = (await adm.query(INV_SQL)).rows[0];
  const bad = Object.entries(r).filter(([k, v]) => /^i\d/.test(k) && Number(v) > 0).map(([k, v]) => `${k}=${v}`);
  if (reconcile) {
    const rec = Number((await adm.query('select app_private.reconcile_counters() n')).rows[0].n);   // T14 (also scans the seed jobs)
    if (rec > 0) bad.push(`T14_reconcile_counters_mismatches=${rec}`);
  }
  return { stats: { jobs: +r.jobs, apps: +r.apps, accepted: +r.accepted, backups: +r.backups }, violations: bad };
}
async function jobState(adm, jobId) {
  return (await adm.query('select status, needed_count nn, backup_count bb, confirmed_count cc, backup_filled bf from public.jobs where id = $1', [jobId])).rows[0];
}
async function deadlocks(adm) { return Number((await adm.query('select deadlocks d from pg_stat_database where datname = current_database()')).rows[0].d); }

// Row-count snapshot of every app-owned table (seed pollution check).
async function snapshot(adm) {
  const r = await adm.query(`select table_schema || '.' || table_name t,
      (xpath('/row/c/text()', query_to_xml(format('select count(*) as c from %I.%I', table_schema, table_name), false, true, '')))[1]::text::bigint n
    from information_schema.tables where table_type = 'BASE TABLE' and (table_schema in ('public','app_private') or (table_schema = 'auth' and table_name in ('users','identities')))`);
  return Object.fromEntries(r.rows.map((x) => [x.t, Number(x.n)]));
}
function diffSnap(a, b) { const d = {}; for (const k of new Set([...Object.keys(a), ...Object.keys(b)])) if ((a[k] || 0) !== (b[k] || 0)) d[k] = `${a[k] || 0} -> ${b[k] || 0}`; return d; }

function pct(arr, p) { if (!arr.length) return 0; const s = arr.slice().sort((x, y) => x - y); return s[Math.min(s.length - 1, Math.floor(p * s.length))]; }
function tally(results, into = {}) { for (const r of results) { const k = r.ok ? 'ok' : `${r.sqlstate}:${r.msg}`; into[k] = (into[k] || 0) + 1; } return into; }

module.exports = { CFG, PREFIX, empId, skrId, connect, admin, rng, ri, pick, shuffle, sleep, prepare, call, fireAll, Pool, ensureUsers, createJob, seedPending, purge,
  invariants, jobState, deadlocks, snapshot, diffSnap, pct, tally, classify, begin };
