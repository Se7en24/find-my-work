// The disputes screen against the REAL local stack. Bookings are made, completed (worker marked No-show) and disputed through the same
// calls the app makes. The database is shared, so assertions look at this file's own rows and decide only those.
import { expect, test, type Page, type Route } from '@playwright/test';
import {
  ADMIN_EMAIL, K, MODERATOR_EMAIL, account, approvalOf, auditCount, auditDetails, callAs, cleanupAll, db, fillCode, makeEmployer, makeWorker, postHeldJob,
  recordRequests, setJobStart, signInUi, watchCsp, type Account, type Employer,
} from './fixtures';

declare const process: { env: Record<string, string | undefined> };
const DIR = process.env.SHOTS_DIR;
const H = 3_600_000;
const LIST = '**/rest/v1/rpc/admin_list_disputes';
const RESOLVE = '**/rest/v1/rpc/admin_resolve_dispute';
const ANOMALIES = '**/rest/v1/rpc/admin_list_marking_anomalies';
const PHONES = /99999068\d\d|98765\s?43210/;

test.describe.configure({ mode: 'serial' });

let admin: Account;
let page: Page;
let shop: Employer, shop2: Employer; // a new employer may post two jobs a day
let getCsp: () => Promise<string[]>;
let requests: string[];
type Key = 'up' | 'down' | 'stale' | 'gone';
const apps: Record<Key, string> = { up: '', down: '', stale: '', gone: '' };
const jobs: Record<Key, string> = { up: '', down: '', stale: '', gone: '' };

const shot = async (name: string, fullPage = true): Promise<void> => { if (DIR) await page.screenshot({ path: `${DIR}/${name}.png`, fullPage }); };
const byId = (id: string) => page.locator(`tbody tr[data-id="${id}"]`);
const notice = () => page.locator('#disp-notice');
const codePrompt = () => page.getByRole('heading', { name: 'Enter a new code' });
const resolveCalls = (): number => requests.filter((u) => u.endsWith('/admin_resolve_dispute')).length;
const one = <T>(sql: string, args: unknown[] = []): Promise<T> => db(async (c) => (await c.query(sql, args)).rows[0] as T);
const state = (id: string) => one<{ status: string; outcome: string | null; resolved: boolean }>('select status::text status, dispute_outcome outcome, dispute_resolved_at is not null resolved from public.applications where id = $1', [id]);
const openCount = async (): Promise<number> => Number((await one<{ n: string }>("select count(*) n from public.applications where disputed_at is not null and dispute_resolved_at is null and status = 'no_show'")).n);
const fail = (status: number, body: object) => async (r: Route): Promise<void> => {
  if (r.request().method() === 'POST') await r.fulfill({ status, contentType: 'application/json', body: JSON.stringify(body) }); else await r.continue();
};
async function reload(): Promise<void> {
  const refresh = page.getByRole('button', { name: 'Refresh', exact: true });
  await expect(refresh).toBeEnabled();
  const answered = page.waitForResponse((r) => r.url().endsWith('/admin_list_disputes') && r.request().method() === 'POST');
  await refresh.click();
  await answered;
  await expect(refresh).toBeEnabled();
}
async function openDispute(key: Key, workerLabel: string): Promise<void> {
  await byId(apps[key]).getByRole('button', { name: new RegExp(`^Open dispute: ${workerLabel}`) }).click();
  await expect(page.getByRole('dialog', { name: 'Dispute' })).toBeVisible();
}

/** A finished job whose one worker was marked No-show and disputed it. */
async function disputed(key: Key, e: Employer, title: string, phone: string, name: string, reason: string): Promise<void> {
  const jobId = await postHeldJob(e, { title, startInMs: 30 * H });
  await db((c) => c.query("update public.jobs set moderation_status = 'clear' where id = $1", [jobId]));
  const w = await makeWorker(phone, name);
  const a = await callAs(w.token, 'apply_to_job', { p_job_id: jobId });
  await callAs(e.token, 'decide_application', { p_application_id: a.application_id, p_decision: 'accept' });
  await setJobStart(jobId, -10 * H);
  await callAs(e.token, 'complete_job', { p_job_id: jobId, p_attendance: [{ application_id: a.application_id, attended: false }] });
  await callAs(w.token, 'dispute_attendance', { p_application_id: a.application_id, p_reason: reason });
  apps[key] = a.application_id; jobs[key] = jobId;
}

test.beforeAll(async ({ browser }) => {
  test.setTimeout(240_000);
  admin = await account(ADMIN_EMAIL);
  await cleanupAll();
  shop = await makeEmployer('919999906801', 'E2E Dispute Shop');
  shop2 = await makeEmployer('919999906806', 'E2E Dispute Shop Two');
  await disputed('up', shop, 'E2E Dispute Wedding', '919999906802', 'Anita Kumar', 'there');
  await disputed('down', shop, 'E2E Dispute Kitchen', '919999906803', 'Biju Thomas', 'sent_away');
  await disputed('stale', shop2, 'E2E Dispute Counter', '919999906804', 'Chitra Nair', 'wrong_person');
  await disputed('gone', shop2, 'E2E Dispute Loading', '919999906805', 'Deepa Pillai', 'other');
  page = await browser.newPage({ viewport: { width: 1280, height: 900 } });
  getCsp = await watchCsp(page);
  requests = recordRequests(page);
  await page.clock.install();
  await signInUi(page, admin);
});

test.afterAll(async () => {
  await page?.close();
  await db(async (c) => {
    await c.query('begin');
    await c.query('set local session_replication_role = replica');
    await c.query("delete from app_private.audit_log where action = 'resolve_dispute' and target_id = any($1)", [Object.values(apps)]);
    await c.query('commit');
  });
  await cleanupAll();
});

test('nav link, dashboard count and the queue with facts, no phone number, no decision for the wrong role of data', async () => {
  const tile = page.getByRole('region', { name: 'Disputes to decide' });
  await expect(tile.locator('.big')).toHaveText(String(await openCount()));
  await shot('01-dashboard-tile');
  await tile.getByRole('button', { name: 'Open queue: Disputes to decide' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Disputes' })).toBeVisible();
  await expect(page.getByRole('link', { name: 'Disputes' })).toHaveAttribute('aria-current', 'page');
  const table = page.getByRole('region', { name: 'Disputes', exact: true }).first();
  await expect(table.locator('thead th')).toHaveText(['Disputed (IST)', 'Job', 'Employer', 'Worker', 'Worker said', 'Waiting', 'Action']);
  const up = byId(apps.up);
  for (const t of ['E2E Dispute Wedding', 'E2E Dispute Shop', 'Anita K.', 'I was there', 'Needs a decision']) await expect(up).toContainText(t);
  await expect(byId(apps.down)).toContainText('The employer sent me away');
  const rows = await page.locator('tbody tr[data-id]').evaluateAll((t) => t.map((x) => x.getAttribute('data-id')));
  expect(rows.indexOf(apps.up)).toBeLessThan(rows.indexOf(apps.gone)); // oldest first
  const text = await page.locator('main').innerText();
  expect(text).not.toMatch(PHONES);
  expect(text).not.toMatch(/Kumar|Thomas|Nair|Pillai/);
  await shot('02-queue');
  await openDispute('up', 'Anita K.');
  const dlg = page.getByRole('dialog', { name: 'Dispute' });
  for (const t of ['Marked No-show', 'Disputed', 'Employer, last 90 days', 'slots marked']) await expect(dlg).toContainText(t);
  await shot('03-detail', false);
  await dlg.getByRole('button', { name: 'Close' }).click();
});

test('uphold: the dialog says what happens, a server REAUTH_REQUIRED asks for a code, the slot becomes Came', async () => {
  test.setTimeout(180_000);
  let calls = 0;
  await page.route(RESOLVE, (r) => {
    if (r.request().method() !== 'POST') return r.continue();
    calls += 1;
    return calls === 1 ? r.fulfill({ status: 403, contentType: 'application/json', body: JSON.stringify({ code: 'PT403', message: 'REAUTH_REQUIRED', hint: 'reauth' }) }) : r.continue();
  });
  await openDispute('up', 'Anita K.');
  await page.getByRole('button', { name: 'Uphold' }).click();
  const dlg = page.getByRole('dialog', { name: 'Uphold this dispute' });
  for (const t of ['counted as Came', 'penalty is cancelled', 'fresh 7 days to rate', 'cannot be changed afterwards']) await expect(dlg).toContainText(t);
  await shot('04-confirm-uphold', false);
  await dlg.getByLabel(/Private note/).fill('call 9876543210');
  await dlg.getByRole('button', { name: 'Yes, uphold' }).click();
  await expect(dlg.getByText('Remove the phone number from the note.')).toBeVisible();
  expect(calls).toBe(0);
  await dlg.getByLabel(/Private note/).fill('checked with both');
  await dlg.getByRole('button', { name: 'Yes, uphold' }).click();
  await expect(codePrompt()).toBeVisible();
  await fillCode(page, admin.secret);
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await expect(page.locator('#live-status')).toHaveText('Upheld. The worker is counted as Came.');
  await expect(byId(apps.up)).toHaveCount(0);
  expect(calls).toBe(2);
  expect(await state(apps.up)).toEqual({ status: 'attended', outcome: 'upheld', resolved: true });
  expect(await auditDetails('resolve_dispute', apps.up)).toEqual([{ outcome: 'upheld', note_present: true }]);
  await page.unroute(RESOLVE);
});

test('reject: the No-show stands; cancelling records nothing', async () => {
  await openDispute('down', 'Biju T.');
  await page.getByRole('button', { name: 'Reject' }).click();
  const dlg = page.getByRole('dialog', { name: 'Reject this dispute' });
  await expect(dlg).toContainText('The No-show stands and counts against the worker from today.');
  const before = resolveCalls();
  await dlg.getByRole('button', { name: 'Cancel' }).click();
  expect(resolveCalls()).toBe(before);
  expect((await state(apps.down)).outcome).toBeNull();
  await openDispute('down', 'Biju T.');
  await page.getByRole('button', { name: 'Reject' }).click();
  await page.getByRole('button', { name: 'Yes, reject' }).click();
  await expect(page.locator('#live-status')).toHaveText('Rejected. The No-show stands.');
  await expect(byId(apps.down)).toHaveCount(0);
  expect(await state(apps.down)).toEqual({ status: 'no_show', outcome: 'rejected', resolved: true });
  expect(await auditDetails('resolve_dispute', apps.down)).toEqual([{ outcome: 'rejected', note_present: false }]);
});

test('decided elsewhere: the other way is reported fixed, the same way says nothing changed, a missing one says so', async () => {
  const raw = { code: 'XX000', message: 'boom 9876543210 secret detail' };
  // decided the other way by someone else (real server answer 409)
  await db((c) => c.query("update public.applications set dispute_resolved_at = now(), dispute_outcome = 'rejected' where id = $1", [apps.stale]));
  await openDispute('stale', 'Chitra N.');
  await page.getByRole('button', { name: 'Uphold' }).click();
  await page.getByRole('button', { name: 'Yes, uphold' }).click();
  await expect(notice()).toHaveText('This dispute was already decided the other way, or the employer corrected the mark. Nothing changed. The latest list is shown.');
  await expect(byId(apps.stale)).toHaveCount(0);
  expect(await auditCount('resolve_dispute', apps.stale)).toBe(0);
  // failures of the call itself
  await openDispute('gone', 'Deepa P.');
  await page.getByRole('button', { name: 'Reject' }).click();
  await page.route(RESOLVE, fail(500, raw));
  await page.getByRole('button', { name: 'Yes, reject' }).click();
  const dlg = page.getByRole('dialog', { name: 'Reject this dispute' });
  await expect(dlg).toContainText('That did not work. Nothing was changed. Code: XX000.');
  expect(await page.locator('body').innerText()).not.toMatch(/secret detail|boom|9876543210/);
  await page.unroute(RESOLVE);
  await page.route(RESOLVE, (r) => r.abort());
  await dlg.getByRole('button', { name: 'Yes, reject' }).click();
  await expect(dlg).toContainText('Could not reach the server.');
  await page.unroute(RESOLVE);
  await page.keyboard.press('Escape');
  expect((await state(apps.gone)).outcome).toBeNull();
});

test('decided list, anomalies and failed loads', async () => {
  await page.getByLabel('Show decided').check();
  await expect(byId(apps.up)).toContainText('Upheld: counted as Came');
  await expect(byId(apps.down)).toContainText('Rejected: No-show stands');
  await expect(page.locator('thead th').first()).toHaveText('Decided (IST)');
  await expect(byId(apps.up).getByRole('button', { name: /^Open dispute/ })).toBeVisible();
  await byId(apps.up).getByRole('button', { name: /^Open dispute/ }).click();
  await expect(page.getByRole('dialog', { name: 'Dispute' })).toContainText('Upheld: counted as Came');
  await expect(page.getByRole('button', { name: 'Uphold' })).toHaveCount(0);
  await page.keyboard.press('Escape');
  await page.getByLabel('Show decided').uncheck();

  // anomalies: the thresholds are not reachable here, so the answer is the documented shape
  await page.route(ANOMALIES, fail(200, { ok: true, items: [{ employer_id: '00000000-0000-4000-8000-0000000000aa', employer_name: 'E2E Anomaly Cafe', marked: 12, no_shows: 6, no_show_share: 0.5, unmarked_jobs: 3, window_days: 90 }] }));
  await reload();
  const anomalies = page.getByRole('region', { name: 'Marking anomalies' }).first();
  await expect(anomalies).toContainText('E2E Anomaly Cafe');
  await expect(anomalies).toContainText('50%');
  await expect(anomalies.getByRole('button')).toHaveCount(0);
  await shot('05-anomalies');
  await page.unroute(ANOMALIES);
  await page.route(ANOMALIES, fail(200, { ok: true, items: [] }));
  await reload();
  await expect(page.getByText('No employer stands out.')).toBeVisible();
  await page.unroute(ANOMALIES);

  const raw = { code: 'XX000', message: 'boom 9876543210 secret detail' };
  await page.route(LIST, fail(500, raw));
  await reload();
  await expect(notice()).toHaveText('That did not work. Nothing was changed. Code: XX000.');
  await page.getByRole('link', { name: 'Dashboard' }).click();
  await page.getByRole('link', { name: 'Disputes' }).click();
  await expect(page.getByText('This page could not load. Nothing was changed.')).toBeVisible();
  expect(await page.locator('body').innerText()).not.toMatch(/secret detail|boom|9876543210/);
  await page.unroute(LIST);
  await page.route(LIST, fail(200, { ok: true, items: [], next_cursor: null, open_count: 0 }));
  await page.getByRole('button', { name: 'Try again' }).click();
  await expect(page.getByRole('heading', { name: 'No disputes are waiting.' })).toBeVisible();
  await shot('06-empty');
  await page.unroute(LIST);
});

test('the audit log words the decision', async () => {
  await page.getByRole('link', { name: 'Audit log' }).click();
  const entry = page.locator('tbody tr', { hasText: 'Decided dispute' }).filter({ hasText: `booking ...${apps.up.slice(-4)}` });
  await expect(entry).toContainText('Decision: counted as Came');
  await expect(page.locator('tbody tr', { hasText: 'Decided dispute' }).filter({ hasText: `booking ...${apps.down.slice(-4)}` })).toContainText('Decision: No-show stands');
  expect((await page.getByLabel('Action').locator('option').allInnerTexts())).toContain('Decided dispute');
  expect(await page.locator('main').innerText()).not.toMatch(PHONES);
  expect(await getCsp()).toEqual([]);
});

test('a moderator can read the queue and the facts but not decide, and the server refuses', async ({ browser }) => {
  const mod = await account(MODERATOR_EMAIL, { role: 'moderator', fresh: true });
  const p = await browser.newPage();
  const urls = recordRequests(p);
  await signInUi(p, mod);
  await p.getByRole('link', { name: 'Disputes' }).click();
  await expect(p.getByRole('heading', { level: 1, name: 'Disputes' })).toBeVisible();
  const row = p.locator(`tbody tr[data-id="${apps.gone}"]`);
  await row.getByRole('button', { name: /^Open dispute/ }).click();
  const dlg = p.getByRole('dialog', { name: 'Dispute' });
  await expect(dlg).toContainText('Only the admin role can decide.');
  await expect(dlg.getByRole('button', { name: 'Uphold' })).toHaveCount(0);
  await expect(dlg.getByRole('button', { name: 'Reject' })).toHaveCount(0);
  expect(urls.filter((u) => u.endsWith('/admin_resolve_dispute'))).toEqual([]);
  const r = await fetch(`${K.url}/rest/v1/rpc/admin_resolve_dispute`, {
    method: 'POST', headers: { apikey: K.anon, authorization: `Bearer ${(mod as Account & { token: string }).token}`, 'content-type': 'application/json' },
    body: JSON.stringify({ p_application_id: apps.gone, p_outcome: 'upheld' }),
  });
  expect(r.status).toBe(403);
  expect(await r.text()).toContain('FORBIDDEN');
  expect((await state(apps.gone)).outcome).toBeNull();
  expect((await approvalOf(shop.id)).state).toBe('approved');
  await p.close();
});
