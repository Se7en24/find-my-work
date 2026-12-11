// Test helpers for the browser tests: local admin accounts with real TOTP factors, employers and held jobs through the REAL API, cleanup.
// LOCAL ONLY (the create_admin_user script refuses anything else). TOTP codes are computed with node:crypto (RFC 6238), same method as
// scripts/local/create_admin_user.js --code. No test data is committed; everything created here is removed afterwards.
import { createRequire } from 'node:module';
import { expect, type Page } from '@playwright/test';

/* eslint-disable @typescript-eslint/no-explicit-any */
const req = createRequire(import.meta.url);
const script = req('../../scripts/local/create_admin_user.js') as any;
const pgReq = createRequire(new URL('../../scripts/local/create_admin_user.js', import.meta.url));
const { Client } = pgReq('pg') as any;

export const K = script.localKeys() as { url: string; anon: string; svc: string; db: string };
export const totp = script.totp as (secret: string, t?: number) => string;

export interface Account { id: string; email: string; password: string; secret: string }

export const ADMIN_EMAIL = 'admin@local.test';
export const NOT_ADMIN_EMAIL = 'e2e-notadmin@local.test';
export const NO_FACTOR_EMAIL = 'e2e-nofactor@local.test';
export const MODERATOR_EMAIL = 'e2e-moderator@local.test';

const cache = new Map<string, Account>();
export async function account(email: string, opts: { role?: string; fresh?: boolean } = {}): Promise<Account> {
  const key = email + (opts.fresh ? ':fresh' : '');
  const hit = cache.get(key);
  if (hit && !opts.fresh) return hit;
  const a = (await script.createAdmin({ email, role: opts.role ?? 'admin', fresh: !!opts.fresh })) as Account;
  cache.set(key, a);
  return a;
}

async function svc(method: string, path: string): Promise<{ status: number; body: any }> {
  const r = await fetch(K.url + path, { method, headers: { apikey: K.svc, authorization: 'Bearer ' + K.svc, 'content-type': 'application/json' } });
  const t = await r.text();
  let body: any = null;
  try { body = t ? JSON.parse(t) : null; } catch { /* not json */ }
  return { status: r.status, body };
}

export async function db<T>(fn: (c: any) => Promise<T>): Promise<T> {
  const c = new Client({ connectionString: K.db.replace('postgres:postgres@', 'supabase_admin:postgres@') });
  await c.connect();
  try { return await fn(c); } finally { await c.end(); }
}

/** An admin_roles-less user that DOES have a verified TOTP factor (SA-05). */
export async function makeNotAdmin(): Promise<Account> {
  const a = await account(NOT_ADMIN_EMAIL, { fresh: true });
  await db((c) => c.query('delete from app_private.admin_roles where user_id = $1', [a.id]));
  return a;
}

/** An admin_roles user with NO verified factor, so the site must send them to enrolment (SA-01). */
export async function makeNoFactorAdmin(): Promise<Account> {
  const a = await account(NO_FACTOR_EMAIL, { fresh: true });
  const u = await svc('GET', '/auth/v1/admin/users/' + a.id);
  for (const f of u.body?.factors ?? []) await svc('DELETE', `/auth/v1/admin/users/${a.id}/factors/${f.id}`);
  return a;
}

// ---- codes: GoTrue must not see the same code twice in a 30 s step, so wait for the next step when the last one was used ----
let lastStep = -1;
export async function nextCode(secret: string): Promise<string> {
  let step = Math.floor(Date.now() / 30000);
  if (step === lastStep) {
    await new Promise((r) => setTimeout(r, (step + 1) * 30000 - Date.now() + 300));
    step = Math.floor(Date.now() / 30000);
  }
  lastStep = step;
  return totp(secret);
}

export async function fillCode(page: Page, secret: string): Promise<void> {
  const code = await nextCode(secret);
  await page.getByLabel(/6 digit code|Enter the 6 digit code/).fill(code);
  await page.locator('#code-submit').click();
}

export async function signInUi(page: Page, a: { email: string; password: string; secret: string }, opts: { expectDashboard?: boolean } = {}): Promise<void> {
  await page.goto('/');
  await page.getByLabel('Email').fill(a.email);
  await page.getByLabel('Password', { exact: true }).fill(a.password);
  await page.locator('#signin-submit').click();
  await expect(page.getByRole('heading', { name: 'Enter your code' })).toBeVisible();
  await fillCode(page, a.secret);
  if (opts.expectDashboard !== false) await expect(page.getByRole('heading', { level: 1, name: 'Dashboard' })).toBeVisible();
}

// ---- employers and held jobs through the real API ----
const PASS = 'E2e-test-pass-1!';
export interface Employer { id: string; token: string; phone: string; name: string }
const created: string[] = [];

async function http(method: string, p: string, o: { token?: string; body?: unknown; svc?: boolean } = {}): Promise<{ status: number; body: any }> {
  const r = await fetch(K.url + p, { method, headers: { apikey: o.svc ? K.svc : K.anon, 'content-type': 'application/json', authorization: 'Bearer ' + (o.token ?? (o.svc ? K.svc : K.anon)) }, body: o.body === undefined ? undefined : JSON.stringify(o.body) });
  const t = await r.text();
  let body: any = null;
  try { body = t ? JSON.parse(t) : null; } catch { /* not json */ }
  return { status: r.status, body };
}
const rpc = (name: string, token: string, args: object): Promise<{ status: number; body: any }> => http('POST', '/rest/v1/rpc/' + name, { token, body: args });

/** A new employer: with the D30 gate on they are WAITING for approval and cannot post. */
export async function makeEmployer(phone: string, name: string): Promise<Employer> {
  await removeUserByPhone(phone);
  const u = await fetch(K.url + '/auth/v1/admin/users', { method: 'POST', headers: { apikey: K.svc, authorization: 'Bearer ' + K.svc, 'content-type': 'application/json' }, body: JSON.stringify({ phone, phone_confirm: true, password: PASS }) });
  const user = (await u.json()) as any;
  if (u.status !== 200) throw new Error('create employer failed ' + u.status);
  created.push(user.id);
  const s = await http('POST', '/auth/v1/token?grant_type=password', { body: { phone, password: PASS } });
  const token = s.body.access_token as string;
  const v = (await rpc('get_public_config', token, {})).body.versions;
  await rpc('accept_terms', token, { p_terms_version: v.terms_version, p_privacy_version: v.privacy_version, p_age_confirmed: true, p_locale: 'en' });
  const ob = await rpc('complete_onboarding', token, { p_mode: 'seeker', p_display_name: 'E2e ' + name, p_dob: '1990-01-01', p_area_id: null, p_lat: 9.5916, p_lng: 76.5222, p_skills: ['catering_waiter'], p_radius_km: 15 });
  if (!ob.body?.ok) throw new Error('complete_onboarding failed');
  const sp = await rpc('setup_space', token, { p_mode: 'employer', p_details: { business_name: name, business_type: 'shop', address_text: 'Market Road', lat: 9.595, lng: 76.53 } });
  if (!sp.body?.ok) throw new Error('setup_space failed');
  return { id: user.id, token, phone, name };
}

/** A seeker only (no employer space), made through the real API. */
export async function makeWorker(phone: string, displayName: string): Promise<{ id: string; token: string }> {
  await removeUserByPhone(phone);
  const u = await fetch(K.url + '/auth/v1/admin/users', { method: 'POST', headers: { apikey: K.svc, authorization: 'Bearer ' + K.svc, 'content-type': 'application/json' }, body: JSON.stringify({ phone, phone_confirm: true, password: PASS }) });
  const user = (await u.json()) as any;
  if (u.status !== 200) throw new Error('create worker failed ' + u.status);
  created.push(user.id);
  const token = (await http('POST', '/auth/v1/token?grant_type=password', { body: { phone, password: PASS } })).body.access_token as string;
  const v = (await rpc('get_public_config', token, {})).body.versions;
  await rpc('accept_terms', token, { p_terms_version: v.terms_version, p_privacy_version: v.privacy_version, p_age_confirmed: true, p_locale: 'en' });
  const ob = await rpc('complete_onboarding', token, { p_mode: 'seeker', p_display_name: displayName, p_dob: '1990-01-01', p_area_id: null, p_lat: 9.5916, p_lng: 76.5222, p_skills: ['catering_waiter'], p_radius_km: 15 });
  if (!ob.body?.ok) throw new Error('complete_onboarding failed');
  return { id: user.id, token };
}

/** Apply, accept, then cancel the confirmed booking with a reason: the same calls the app makes. */
export async function bookAndCancel(employer: Employer, worker: { token: string }, jobId: string, reason: string): Promise<string> {
  const a = await rpc('apply_to_job', worker.token, { p_job_id: jobId });
  if (!a.body?.application_id) throw new Error('apply_to_job failed: ' + JSON.stringify(a.body));
  const d = await rpc('decide_application', employer.token, { p_application_id: a.body.application_id, p_decision: 'accept' });
  if (d.status !== 200) throw new Error('decide_application failed: ' + JSON.stringify(d.body));
  const w = await rpc('withdraw_application', worker.token, { p_application_id: a.body.application_id, p_reason: reason });
  if (w.status !== 200) throw new Error('withdraw_application failed: ' + JSON.stringify(w.body));
  return a.body.application_id as string;
}

/** Any app function with one user's own token: the same call the app makes. */
export async function callAs(token: string, name: string, args: object): Promise<any> {
  const r = await rpc(name, token, args);
  if (r.status !== 200 || r.body?.ok === false) throw new Error(name + ' failed: ' + r.status + ' ' + JSON.stringify(r.body));
  return r.body;
}

const H = 3_600_000;

/** What the phone call ends with, written directly (D30 gate is on): used where a test needs an employer who may post. */
export async function approveEmployer(id: string): Promise<void> {
  await db((c) => c.query("update app_private.employer_approval set state = 'approved', reason_code = null, decided_at = now() where user_id = $1 and state <> 'approved'", [id]));
}

export async function approvalOf(id: string): Promise<{ state: string; reason_code: string | null; paused: boolean }> {
  return db(async (c) => (await c.query('select app_private.employer_state($1) state, app_private.approval_reason($1) reason_code, app_private.hiring_paused($1) paused', [id])).rows[0]);
}

/** A job held for review. With the gate on an approved employer's post comes back clear, so it is held by hand, as the text check would. */
export async function postHeldJob(e: Employer, o: { title: string; description?: string; startInMs: number; category?: string }): Promise<string> {
  const start = new Date(Date.now() + o.startInMs);
  const end = new Date(start.getTime() + 8 * H);
  await approveEmployer(e.id);
  const r = await rpc('post_job', e.token, {
    p_job: { title: o.title, description: o.description ?? 'Help serve guests.', category_slug: o.category ?? 'catering_waiter', pay_type: 'per_day', pay_min_inr: 800, start_at: start.toISOString(), end_at: end.toISOString(), site_kind: 'business_premises', needed_count: 2, use_profile_place: true },
    p_client_request_id: crypto.randomUUID(),
  });
  if (!r.body?.ok) throw new Error('post_job failed: ' + JSON.stringify(r.body));
  // an approved employer's job is clear unless the text check holds it (a phone number in the text does); otherwise it is held by hand
  if (r.body.moderation !== 'clear' && r.body.moderation !== 'held') throw new Error('unexpected moderation ' + r.body.moderation);
  await db((c) => c.query("update public.jobs set moderation_status = 'held' where id = $1", [r.body.job_id]));
  return r.body.job_id as string;
}

export async function setJobStart(jobId: string, startInMs: number): Promise<void> {
  const start = new Date(Date.now() + startInMs);
  await db((c) => c.query('update public.jobs set start_at = $2, end_at = $3 where id = $1', [jobId, start.toISOString(), new Date(start.getTime() + 8 * H).toISOString()]));
}

export async function jobState(jobId: string): Promise<{ moderation_status: string; status: string }> {
  return db(async (c) => (await c.query('select moderation_status, status from public.jobs where id = $1', [jobId])).rows[0]);
}
export async function employerVerified(id: string): Promise<string> {
  return db(async (c) => (await c.query('select verification_level from public.employer_profiles where user_id = $1', [id])).rows[0]?.verification_level);
}
export async function auditCount(action: string, target: string): Promise<number> {
  return db(async (c) => Number((await c.query('select count(*) n from app_private.audit_log where action = $1 and target_id = $2', [action, target])).rows[0].n));
}
export async function auditDetails(action: string, target: string): Promise<any[]> {
  return db(async (c) => (await c.query('select details from app_private.audit_log where action = $1 and target_id = $2 order by id', [action, target])).rows.map((r: any) => r.details));
}

async function removeUserByPhone(phone: string): Promise<void> {
  const ids = await db(async (c) => (await c.query('select id from auth.users where phone = $1', [phone])).rows.map((r: any) => r.id as string));
  if (ids.length) { await cleanupIds(ids); for (const id of ids) await svc('DELETE', '/auth/v1/admin/users/' + id); }
}

/** Removes everything the fixtures created (rows by user id, audit rows by target, auth users). Same method as tests/api/post_job.test.js. */
export async function cleanupIds(ids: string[]): Promise<void> {
  if (!ids.length) return;
  await db(async (c) => {
    await c.query('begin');
    await c.query('set local session_replication_role = replica');
    await c.query('create temp table t_ids(id uuid) on commit drop');
    for (const i of ids) await c.query('insert into t_ids values ($1)', [i]);
    await c.query('create temp table t_jobs on commit drop as select id from public.jobs where employer_id in (select id from t_ids)');
    await c.query('create temp table t_apps on commit drop as select id from public.applications where job_id in (select id from t_jobs) or seeker_id in (select id from t_ids)');
    await c.query(`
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
  delete from public.profiles where id in (select id from t_ids);
  delete from app_private.rate_events where user_id in (select id from t_ids);
end $$`);
    await c.query('commit');
  });
}

export async function cleanupAll(): Promise<void> {
  await cleanupIds([...created]);
  for (const id of created) await svc('DELETE', '/auth/v1/admin/users/' + id);
  created.length = 0;
  await db((c) => c.query("delete from public.categories where slug like 'zz_e2e%'"));
  await db(async (c) => {
    await c.query('begin');
    await c.query('set local session_replication_role = replica'); // the audit log is append-only; only rows about test data are removed
    await c.query("delete from app_private.audit_log where action = 'upsert_category' and target_id like 'zz_e2e%'");
    await c.query('commit');
  });
}

/** Rows of the test admin's own audit entries are left alone (the audit log is append-only by design); only entries about test data are removed. */

// ---- page guards ----
export async function watchCsp(page: Page): Promise<() => Promise<string[]>> {
  await page.addInitScript(() => {
    (window as any).__csp = [];
    document.addEventListener('securitypolicyviolation', (e) => (window as any).__csp.push(`${e.violatedDirective} ${e.blockedURI}`));
  });
  return async () => (await page.evaluate(() => (window as any).__csp)) as string[];
}

export function recordRequests(page: Page): string[] {
  const urls: string[] = [];
  page.on('request', (r) => urls.push(r.url()));
  return urls;
}

export async function storageDump(page: Page): Promise<{ local: string; session: string; cookies: string; idb: string[] }> {
  return page.evaluate(async () => {
    const dump = (s: Storage): string => JSON.stringify(Object.fromEntries(Object.keys(s).map((k) => [k, s.getItem(k)])));
    const dbs = (await (indexedDB as any).databases?.()) ?? [];
    return { local: dump(localStorage), session: dump(sessionStorage), cookies: document.cookie, idb: dbs.map((d: any) => d.name) };
  });
}
