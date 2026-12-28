// Reports and user actions against the REAL local stack (slice 7, D33). People report through the same call the app makes.
// The database is shared, so assertions look at this file's own rows.
import { expect, test, type Page, type Route } from '@playwright/test';
import {
  ADMIN_EMAIL, K, MODERATOR_EMAIL, account, auditCount, auditDetails, callAs, cleanupAll, db, fillCode, makeEmployer, makeWorker, postHeldJob, recordRequests,
  signInUi, watchCsp, type Account, type Employer,
} from './fixtures';

declare const process: { env: Record<string, string | undefined> };
const DIR = process.env.SHOTS_DIR;
const H = 3_600_000;
const RESOLVE = '**/rest/v1/rpc/admin_resolve_report';
const LIST = '**/rest/v1/rpc/admin_list_reports';
const PHONES = /99999069\d\d|98765\s?43210/;

test.describe.configure({ mode: 'serial' });
const started = new Date();

let admin: Account;
let page: Page;
let shop: Employer, cafe: Employer;
let getCsp: () => Promise<string[]>;
let jobShop = '', jobCafe = '';
const rep: Record<'scam' | 'under' | 'other' | 'cafe', string> = { scam: '', under: '', other: '', cafe: '' };
const workers: Record<string, { id: string; token: string }> = {};

const shot = async (name: string, fullPage = true): Promise<void> => { if (DIR) await page.screenshot({ path: `${DIR}/${name}.png`, fullPage }); };
const byId = (id: string) => page.locator(`tbody tr[data-id="${id}"]`);
const codePrompt = () => page.getByRole('heading', { name: 'Enter a new code' });
const one = <T>(sql: string, args: unknown[] = []): Promise<T> => db(async (c) => (await c.query(sql, args)).rows[0] as T);
const reportStatus = (id: string) => one<{ outcome: string }>('select status::text outcome from public.reports where id = $1', [id]); // the status holds the outcome
const accountStatus = async (id: string): Promise<string> => (await one<{ s: string }>('select account_status::text s from public.profiles where id = $1', [id])).s;
const jobStatus = async (id: string): Promise<string> => (await one<{ s: string }>('select status::text s from public.jobs where id = $1', [id])).s;
const openReports = async (): Promise<number> => Number((await one<{ n: string }>("select count(*) n from public.reports where status in ('open', 'reviewing')")).n);
const fail = (status: number, body: object) => async (r: Route): Promise<void> => {
  if (r.request().method() === 'POST') await r.fulfill({ status, contentType: 'application/json', body: JSON.stringify(body) }); else await r.continue();
};
async function openReport(id: string): Promise<void> {
  await byId(id).getByRole('button', { name: /^Open report/ }).click();
  await expect(page.getByRole('dialog', { name: 'Report' })).toBeVisible();
}
async function reportId(reporter: string, targetCol: 'target_job_id' | 'target_user_id', target: string): Promise<string> {
  return (await one<{ id: string }>(`select id from public.reports where reporter_id = $1 and ${targetCol} = $2`, [workers[reporter]!.id, target])).id;
}

test.beforeAll(async ({ browser }) => {
  test.setTimeout(240_000);
  admin = await account(ADMIN_EMAIL);
  await cleanupAll();
  shop = await makeEmployer('919999906901', 'E2E Report Shop');
  cafe = await makeEmployer('919999906902', 'E2E Report Cafe');
  jobShop = await postHeldJob(shop, { title: 'E2E Report Wedding', startInMs: 30 * H });
  jobCafe = await postHeldJob(cafe, { title: 'E2E Report Counter', startInMs: 31 * H });
  await db((c) => c.query("update public.jobs set moderation_status = 'clear' where id = any($1)", [[jobShop, jobCafe]]));
  const book = async (key: string, phone: string, name: string, job: string): Promise<void> => {
    workers[key] = await makeWorker(phone, name);
    await callAs(workers[key]!.token, 'apply_to_job', { p_job_id: job });
  };
  await book('w1', '919999906903', 'Anita Kumar', jobShop);
  await book('w2', '919999906904', 'Biju Thomas', jobShop);
  await book('w3', '919999906905', 'Chitra Nair', jobShop);
  await book('w4', '919999906906', 'Deepa Pillai', jobCafe);
  await callAs(workers.w1!.token, 'report_content', { p_target_type: 'job', p_target_id: jobShop, p_reason: 'scam', p_details: 'Asked me to pay first. Call 98765 43210' });
  await callAs(workers.w2!.token, 'report_content', { p_target_type: 'user', p_target_id: shop.id, p_reason: 'underage', p_details: null });
  await callAs(workers.w3!.token, 'report_content', { p_target_type: 'job', p_target_id: jobShop, p_reason: 'inappropriate', p_details: null });
  await callAs(workers.w4!.token, 'report_content', { p_target_type: 'user', p_target_id: cafe.id, p_reason: 'scam', p_details: null });
  rep.scam = await reportId('w1', 'target_job_id', jobShop);
  rep.under = await reportId('w2', 'target_user_id', shop.id);
  rep.other = await reportId('w3', 'target_job_id', jobShop);
  rep.cafe = await reportId('w4', 'target_user_id', cafe.id);
  page = await browser.newPage({ viewport: { width: 1280, height: 900 } });
  getCsp = await watchCsp(page);
  await page.clock.install();
  await signInUi(page, admin);
});

test.afterAll(async () => {
  await page?.close();
  await db(async (c) => {
    await c.query('begin');
    await c.query('set local session_replication_role = replica');
    await c.query("delete from app_private.audit_log where action in ('resolve_report', 'report_release') and target_id = any($1)", [[...Object.values(rep), jobShop]]);
    await c.query("delete from app_private.identity_flags where kind = 'ban' and created_at >= $1", [started]); // a ban remembers the phone: a failed run must not block the next one
    await c.query('commit');
  });
  await cleanupAll();
});

test('nav links, dashboard counts and the queue: Under 18 first, masked reporter, no phone number', async () => {
  const tile = page.getByRole('region', { name: 'Reports to review' });
  await expect(tile.locator('.big')).toHaveText(String(await openReports()));
  await expect(tile).toContainText('Under 18');
  await shot('01-dashboard-tile');
  await page.getByRole('link', { name: 'Reports', exact: true }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Reports' })).toBeVisible();
  await expect(page.getByRole('link', { name: 'User actions' })).toBeVisible();
  await expect(byId(rep.under)).toBeVisible(); // the list has loaded
  const rows = await page.locator('tbody tr[data-id]').evaluateAll((t) => t.map((x) => x.getAttribute('data-id')));
  expect(rows[0]).toBe(rep.under);
  await expect(byId(rep.under).locator('.chip-danger')).toHaveText('Under 18');
  await expect(byId(rep.scam)).toContainText('Job: E2E Report Wedding');
  await expect(byId(rep.scam)).toContainText('Scam or fee asked');
  await expect(byId(rep.other)).toContainText('Inappropriate or unsafe');
  await expect(byId(rep.cafe)).toContainText('Person: E2E Report Cafe');
  const text = await page.locator('main').innerText();
  expect(text).not.toMatch(PHONES);
  expect(text).not.toMatch(/Kumar|Thomas|Nair|Pillai/);
  await shot('02-queue');
  await page.locator('#report-filter').selectOption('underage');
  await expect(byId(rep.scam)).toHaveCount(0);
  await expect(byId(rep.under)).toBeVisible();
  await page.locator('#report-filter').selectOption('');
  await openReport(rep.scam);
  const dlg = page.getByRole('dialog', { name: 'Report' });
  for (const t of ['Job: E2E Report Wedding', 'E2E Report Shop', 'Scam or fee asked', 'Asked me to pay first.']) await expect(dlg).toContainText(t);
  await expect(dlg).toContainText(/Reporter\s*r[0-9a-f]{8}/);
  expect(await dlg.innerText()).not.toMatch(PHONES);
  await shot('03-detail', false);
  await dlg.getByRole('button', { name: 'Close' }).click();
});

test('dismiss: the dialog states the effect, a server REAUTH_REQUIRED asks for a code and retries once', async () => {
  test.setTimeout(180_000);
  let calls = 0;
  await page.route(RESOLVE, (r) => {
    if (r.request().method() !== 'POST') return r.continue();
    calls += 1;
    return calls === 1 ? r.fulfill({ status: 403, contentType: 'application/json', body: JSON.stringify({ code: 'PT403', message: 'REAUTH_REQUIRED', hint: 'reauth' }) }) : r.continue();
  });
  await openReport(rep.scam);
  await page.getByRole('button', { name: 'Dismiss' }).click();
  const dlg = page.getByRole('dialog', { name: 'Dismiss this report' });
  for (const t of ['the hold is lifted', 'only told it was reviewed', 'cannot be changed afterwards']) await expect(dlg).toContainText(t);
  await shot('04-confirm-dismiss', false);
  await dlg.getByLabel('Why (optional)').selectOption('not_a_violation');
  await dlg.getByRole('button', { name: 'Yes, dismiss' }).click();
  await expect(codePrompt()).toBeVisible();
  await fillCode(page, admin.secret);
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await expect(page.locator('#live-status')).toHaveText('Dismissed.');
  await expect(byId(rep.scam)).toHaveCount(0);
  expect(calls).toBe(2);
  expect(await reportStatus(rep.scam)).toMatchObject({ outcome: 'dismissed' });
  expect(await auditDetails('resolve_report', rep.scam)).toEqual([{ outcome: 'dismissed', reason: 'scam_or_fee', note: 'not_a_violation' }]);
  await page.unroute(RESOLVE);
});

test('act: closes the report and says nothing else happens by itself; failures and decided-elsewhere are fixed messages', async () => {
  const raw = { code: 'XX000', message: 'boom 9876543210 secret detail' };
  await openReport(rep.other);
  await page.getByRole('button', { name: 'Act', exact: true }).click();
  const dlg = page.getByRole('dialog', { name: 'Act on this report' });
  await expect(dlg).toContainText('Nothing else happens by itself');
  await page.route(RESOLVE, fail(500, raw));
  await dlg.getByRole('button', { name: 'Yes, act' }).click();
  await expect(dlg).toContainText('That did not work. Nothing was changed. Code: XX000.');
  expect(await page.locator('body').innerText()).not.toMatch(/secret detail|boom|9876543210/);
  await page.unroute(RESOLVE);
  // decided by someone else meanwhile: the real server answers 409
  await db((c) => c.query("update public.reports set status = 'dismissed', resolved_at = now() where id = $1", [rep.other]));
  await dlg.getByRole('button', { name: 'Yes, act' }).click();
  await expect(page.locator('#rep-notice')).toHaveText('This report was already decided. Nothing changed. The latest list is shown.');
  await expect(byId(rep.other)).toHaveCount(0);
  await db((c) => c.query("update public.reports set status = 'open', resolved_at = null where id = $1", [rep.other]));
  await page.getByRole('button', { name: 'Refresh', exact: true }).click();
  await openReport(rep.other);
  await page.getByRole('button', { name: 'Act', exact: true }).click();
  await page.getByRole('button', { name: 'Yes, act' }).click();
  await expect(page.locator('#live-status')).toHaveText('Closed as acted on. The job stays hidden.');
  expect(await reportStatus(rep.other)).toMatchObject({ outcome: 'actioned' });
  await page.getByLabel('Show decided').check();
  await expect(byId(rep.scam)).toContainText('Dismissed');
  await expect(byId(rep.other)).toContainText('Acted on');
  await page.getByLabel('Show decided').uncheck();
});

test('user actions from a report: suspend with days and reason, lift it, ban cancels the employer job, restore', async () => {
  test.setTimeout(180_000);
  await openReport(rep.cafe);
  await page.getByRole('button', { name: 'Open user actions' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'User actions' })).toBeVisible();
  await expect(page.getByLabel('User ID')).toHaveValue(cafe.id);
  await shot('05-user-actions');
  // suspend: reason and 1 to 30 days are checked on the page
  await page.locator('#ua-suspend').click();
  let dlg = page.getByRole('dialog', { name: 'Suspend this account' });
  await dlg.getByRole('button', { name: 'Yes, suspend' }).click();
  await expect(dlg.getByText('Choose a reason.')).toBeVisible();
  await dlg.getByLabel('Reason (required)').selectOption('abuse');
  await dlg.getByLabel('Days (1 to 30)').fill('31');
  await dlg.getByRole('button', { name: 'Yes, suspend' }).click();
  await expect(dlg.getByText('Use a whole number from 1 to 30.')).toBeVisible();
  expect(await accountStatus(cafe.id)).toBe('active');
  await dlg.getByLabel('Days (1 to 30)').fill('7');
  await dlg.getByRole('button', { name: 'Yes, suspend' }).click();
  await expect(page.locator('#ua-result')).toContainText('Suspended until');
  expect(await auditDetails('user_suspend', cafe.id)).toEqual([{ reason: 'abuse', days: 7 }]);
  expect(await jobStatus(jobCafe)).toBe('open'); // nothing is cancelled
  await page.locator('#ua-unsuspend').click();
  await page.getByRole('dialog').getByRole('button', { name: 'Yes, lift suspension' }).click();
  await expect(page.locator('#ua-result')).toContainText('Suspension lifted.');
  // ban
  await page.locator('#ua-ban').click();
  dlg = page.getByRole('dialog', { name: 'Ban this account' });
  for (const t of ['no penalty for the workers', 'no compensation', 'phone number is remembered', 'handled by hand']) await expect(dlg).toContainText(t);
  await shot('06-confirm-ban', false);
  await dlg.getByLabel('Reason (required)').selectOption('scam');
  await dlg.getByRole('button', { name: 'Yes, ban' }).click();
  await expect(page.locator('#ua-result')).toContainText('Banned. 1 job cancelled, 1 booking ended.');
  expect(await accountStatus(cafe.id)).toBe('banned');
  expect(await jobStatus(jobCafe)).toBe('cancelled');
  expect(await auditDetails('user_ban', cafe.id)).toEqual([{ reason: 'scam' }]);
  await page.locator('#ua-ban').click();
  await page.getByRole('dialog').getByLabel('Reason (required)').selectOption('scam');
  await page.getByRole('dialog').getByRole('button', { name: 'Yes, ban' }).click();
  await expect(page.locator('#ua-result')).toContainText('Already so. Nothing changed.');
  await page.locator('#ua-restore').click();
  await page.getByRole('dialog').getByRole('button', { name: 'Yes, restore' }).click();
  await expect(page.locator('#ua-result')).toContainText('Restored. Cancelled jobs stay cancelled.');
  expect(await accountStatus(cafe.id)).toBe('active');
  expect(await jobStatus(jobCafe)).toBe('cancelled');
});

test('never on an admin or yourself, a bad ID is refused on the page, failures are fixed messages', async () => {
  await page.getByLabel('User ID').fill('nonsense');
  await page.locator('#ua-ban').click();
  await expect(page.getByText('That is not a user ID.')).toBeVisible();
  await page.getByLabel('User ID').fill(admin.id);
  await page.locator('#ua-suspend').click();
  const dlg = page.getByRole('dialog', { name: 'Suspend this account' });
  await dlg.getByLabel('Reason (required)').selectOption('other');
  await dlg.getByLabel('Days (1 to 30)').fill('3');
  await dlg.getByRole('button', { name: 'Yes, suspend' }).click();
  await expect(dlg).toContainText('Not allowed on an admin account or on yourself. Nothing was changed.');
  expect(await auditCount('user_suspend', admin.id)).toBe(0);
  await page.keyboard.press('Escape');
  const raw = { code: 'XX000', message: 'boom 9876543210 secret detail' };
  await page.getByLabel('User ID').fill(cafe.id);
  await page.route('**/rest/v1/rpc/admin_user_action', fail(500, raw));
  await page.locator('#ua-unsuspend').click();
  await page.getByRole('dialog').getByRole('button', { name: 'Yes, lift suspension' }).click();
  await expect(page.getByRole('dialog')).toContainText('That did not work. Nothing was changed. Code: XX000.');
  expect(await page.locator('body').innerText()).not.toMatch(/secret detail|boom|9876543210/);
  await page.unroute('**/rest/v1/rpc/admin_user_action');
  await page.keyboard.press('Escape');
});

test('load errors and the empty state; the audit log words every new action', async () => {
  const raw = { code: 'XX000', message: 'boom 9876543210 secret detail' };
  await page.getByRole('link', { name: 'Reports', exact: true }).click();
  await expect(page.locator('tbody tr[data-id]').first()).toBeVisible();
  await page.route(LIST, fail(500, raw));
  await page.getByRole('button', { name: 'Refresh', exact: true }).click();
  await expect(page.locator('#rep-notice')).toHaveText('That did not work. Nothing was changed. Code: XX000.');
  await page.getByRole('link', { name: 'Dashboard' }).click();
  await page.getByRole('link', { name: 'Reports', exact: true }).click();
  await expect(page.getByText('This page could not load. Nothing was changed.')).toBeVisible();
  await page.unroute(LIST);
  await page.route(LIST, fail(200, { ok: true, items: [], next_cursor: null, open_count: 0, underage_open: 0, ping_count: 0 }));
  await page.getByRole('button', { name: 'Try again' }).click();
  await expect(page.getByRole('heading', { name: 'No reports are waiting.' })).toBeVisible();
  await page.unroute(LIST);
  await page.getByRole('link', { name: 'Audit log' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Audit log' })).toBeVisible();
  await expect(page.locator('tbody tr').first()).toBeVisible();
  const text = await page.locator('main').innerText();
  for (const a of ['Decided report', 'Banned account', 'Restored account', 'Suspended account', 'Lifted suspension', 'Decision: dismissed', 'Decision: acted on', '7 days', 'Why: Not a violation']) expect(text).toContain(a);
  expect((await page.locator('tbody tr td:nth-child(3)').allInnerTexts()).filter((a) => /^[a-z]+(_[a-z]+)+/.test(a))).toEqual([]);
  expect(text).not.toMatch(PHONES);
  await expect(page.getByRole('link', { name: `Open user actions for ...${cafe.id.slice(-4)}` }).first()).toBeVisible();
  await shot('07-audit');
  expect(await getCsp()).toEqual([]);
  expect(await auditCount('user_ban', cafe.id)).toBe(1);
});

test('a moderator can read and decide reports as the server allows, but has no user actions', async ({ browser }) => {
  test.setTimeout(120_000);
  const mod = await account(MODERATOR_EMAIL, { role: 'moderator', fresh: true });
  const p = await browser.newPage();
  const urls = recordRequests(p);
  await signInUi(p, mod);
  await expect(p.getByRole('link', { name: 'User actions' })).toHaveCount(0);
  await p.getByRole('link', { name: 'Reports', exact: true }).click();
  await p.locator(`tbody tr[data-id="${rep.under}"]`).getByRole('button', { name: /^Open report/ }).click();
  const dlg = p.getByRole('dialog', { name: 'Report' });
  await expect(dlg.getByRole('button', { name: 'Dismiss' })).toBeVisible();
  await expect(dlg.getByRole('button', { name: 'Open user actions' })).toHaveCount(0);
  await p.keyboard.press('Escape');
  await p.goto('/#/user-actions');
  await expect(p.getByText('User actions are for the admin role only.')).toBeVisible();
  expect(urls.filter((u) => u.endsWith('/admin_user_action'))).toEqual([]);
  const r = await fetch(`${K.url}/rest/v1/rpc/admin_user_action`, {
    method: 'POST', headers: { apikey: K.anon, authorization: `Bearer ${(mod as Account & { token: string }).token}`, 'content-type': 'application/json' },
    body: JSON.stringify({ p_user_id: cafe.id, p_action: 'ban', p_reason_code: 'scam', p_days: null }),
  });
  expect(r.status).toBe(403);
  expect(await r.text()).toContain('FORBIDDEN');
  expect(await accountStatus(cafe.id)).toBe('active');
  await p.close();
});
