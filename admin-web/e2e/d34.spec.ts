// D34 on the admin site against the REAL local stack: a confirmed bad job report (remove the job, pause the employer, the job stays hidden),
// marking a person under 18, and the Deletions page. Reports are made through the same call the app makes.
import { expect, test, type Page } from '@playwright/test';
import { ADMIN_EMAIL, MODERATOR_EMAIL, account, auditCount, auditDetails, callAs, cleanupAll, db, makeEmployer, makeWorker, postHeldJob, signInUi, type Account, type Employer } from './fixtures';

declare const process: { env: Record<string, string | undefined> };
const DIR = process.env.SHOTS_DIR;
const H = 3_600_000;
const PHONES = /99999070\d\d/;

test.describe.configure({ mode: 'serial' });
const started = new Date();

let admin: Account;
let page: Page;
let shop: Employer;
let job = '', reportId = '';
let kid: { id: string; token: string };
const one = <T>(sql: string, args: unknown[] = []): Promise<T> => db(async (c) => (await c.query(sql, args)).rows[0] as T);
const shot = async (name: string, fullPage = true): Promise<void> => { if (DIR) await page.screenshot({ path: `${DIR}/${name}.png`, fullPage }); };
const jobRow = () => one<{ moderation_status: string; hidden: boolean; actioned: boolean }>('select moderation_status::text, report_held_at is not null hidden, report_actioned_at is not null actioned from public.jobs where id = $1', [job]);

test.beforeAll(async ({ browser }) => {
  test.setTimeout(180_000);
  admin = await account(ADMIN_EMAIL);
  await cleanupAll();
  shop = await makeEmployer('919999907001', 'E2E D34 Shop');
  job = await postHeldJob(shop, { title: 'E2E D34 Wedding', startInMs: 30 * H });
  await db((c) => c.query("update public.jobs set moderation_status = 'clear' where id = $1", [job]));
  const w = await makeWorker('919999907002', 'Anita Kumar');
  const a = await callAs(w.token, 'apply_to_job', { p_job_id: job });
  // accepted: admin_remove_job fails with PT409 on a PENDING application (pending to job_cancelled is not an allowed transition), see the report
  await callAs(shop.token, 'decide_application', { p_application_id: a.application_id, p_decision: 'accept' });
  await callAs(w.token, 'report_content', { p_target_type: 'job', p_target_id: job, p_reason: 'scam', p_details: null });
  reportId = (await one<{ id: string }>('select id from public.reports where reporter_id = $1', [w.id])).id;
  kid = await makeWorker('919999907003', 'Young Person');
  page = await browser.newPage({ viewport: { width: 1280, height: 900 } });
  await page.clock.install();
  await signInUi(page, admin);
});

test.afterAll(async () => {
  await page?.close();
  await db(async (c) => {
    await c.query('begin');
    await c.query('set local session_replication_role = replica');
    await c.query("delete from app_private.audit_log where target_id = any($1) or (action in ('resolve_report', 'report_job_kept_hidden', 'flag_minor', 'user_ban') and created_at >= $2)", [[reportId, job, kid?.id ?? ''], started]);
    await c.query("delete from app_private.identity_flags where kind in ('ban', 'minor_attempt') and created_at >= $1", [started]);
    await c.query('commit');
  });
  await cleanupAll();
});

test('a job report: pause the employer, act (the job stays hidden), then remove the job; each says what it does', async () => {
  test.setTimeout(180_000);
  await page.getByRole('link', { name: 'Reports', exact: true }).click();
  const row = page.locator(`tbody tr[data-id="${reportId}"]`);
  await row.getByRole('button', { name: /^Open report/ }).click();
  let dlg = page.getByRole('dialog', { name: 'Report' });
  await expect(dlg.getByRole('button', { name: 'Remove job' })).toBeVisible();
  await expect(dlg.getByRole('button', { name: 'Open user actions' })).toBeVisible();
  await shot('01-report-detail', false);
  await dlg.getByRole('button', { name: 'Pause hiring' }).click();
  dlg = page.getByRole('dialog', { name: 'Pause hiring for this employer' });
  await dlg.getByRole('button', { name: 'Yes, pause hiring' }).click();
  await expect(dlg.getByText('Choose a reason.')).toBeVisible();
  await dlg.getByLabel('Reason (required)').selectOption('suspected_fraud');
  await dlg.getByRole('button', { name: 'Yes, pause hiring' }).click();
  await expect(page.locator('#live-status')).toHaveText('Hiring paused for the employer.');
  expect((await one<{ p: boolean }>('select app_private.hiring_paused($1) p', [shop.id])).p).toBe(true);
  expect(await auditDetails('pause_hiring', shop.id)).toEqual([{ reason: 'suspected_fraud', note_present: false }]);

  await expect(row.locator('.chip-warning', { hasText: 'Hiring paused' })).toBeVisible();
  await row.getByRole('button', { name: /^Open report/ }).click();
  await expect(page.getByRole('dialog', { name: 'Report' }).getByRole('button', { name: 'Pause hiring' })).toHaveCount(0); // already paused
  await page.getByRole('button', { name: 'Act', exact: true }).click();
  dlg = page.getByRole('dialog', { name: 'Act on this report' });
  await expect(dlg).toContainText('stays hidden for good');
  await dlg.getByRole('button', { name: 'Yes, act' }).click();
  await expect(page.locator('#live-status')).toHaveText('Closed as acted on. The job stays hidden.');
  expect(await jobRow()).toMatchObject({ hidden: true, actioned: true });

  await page.getByLabel('Show decided').check();
  await page.locator(`tbody tr[data-id="${reportId}"]`).getByRole('button', { name: /^Open report/ }).click();
  dlg = page.getByRole('dialog', { name: 'Report' });
  await expect(dlg.locator('.chip-warning', { hasText: 'Kept hidden' })).toBeVisible();
  await dlg.getByRole('button', { name: 'Remove job' }).click();
  dlg = page.getByRole('dialog', { name: 'Remove this job' });
  await expect(dlg).toContainText('The employer sees "Under review" and is not told why.');
  await dlg.getByRole('button', { name: 'Yes, remove job' }).click();
  await expect(dlg.getByText('Choose a reason.')).toBeVisible();
  await dlg.getByLabel('Reason (required)').selectOption('scam_fee');
  await shot('02-remove-job', false);
  await dlg.getByRole('button', { name: 'Yes, remove job' }).click();
  await expect(page.locator('#live-status')).toHaveText('Job removed.');
  expect((await jobRow()).moderation_status).toBe('removed');
  expect(await auditDetails('remove_job', job)).toEqual([{ reason: 'scam_fee', employer: shop.id }]);
  await page.locator(`tbody tr[data-id="${reportId}"]`).getByRole('button', { name: /^Open report/ }).click();
  dlg = page.getByRole('dialog', { name: 'Report' });
  await expect(dlg.locator('.chip-danger', { hasText: 'Job removed' })).toBeVisible();
  await expect(dlg.getByRole('button', { name: 'Remove job' })).toHaveCount(0);
  await dlg.getByRole('button', { name: 'Open user actions' }).click();
  await expect(page.getByLabel('User ID')).toHaveValue(shop.id);
});

test('mark as under 18: a clear confirmation, then banned with the erasure date; an admin is refused; Deletions shows it without a name or phone', async () => {
  test.setTimeout(180_000);
  await page.getByLabel('User ID').fill(kid.id);
  await page.locator('#ua-minor').click();
  const dlg = page.getByRole('dialog', { name: 'Mark this person as under 18' });
  for (const t of ['confirmed is under 18', 'erased after 7 days', 'unless you restore', 'does not start the erasure; this does']) await expect(dlg).toContainText(t);
  await dlg.getByLabel(/Private note/).fill('call 9876543210');
  await dlg.getByRole('button', { name: 'Yes, mark as under 18' }).click();
  await expect(dlg.getByText('Remove the phone number from the note.')).toBeVisible();
  expect((await one<{ s: string }>('select account_status::text s from public.profiles where id = $1', [kid.id])).s).toBe('active');
  await dlg.getByLabel(/Private note/).fill('told us his age on the call');
  await shot('03-mark-minor', false);
  await dlg.getByRole('button', { name: 'Yes, mark as under 18' }).click();
  await expect(page.locator('#ua-result')).toContainText('Marked as under 18. Erasure on');
  const p = await one<{ s: string; m: boolean }>('select account_status::text s, minor_purge_at is not null m from public.profiles where id = $1', [kid.id]);
  expect(p).toEqual({ s: 'banned', m: true });
  expect(await auditCount('flag_minor', kid.id)).toBeGreaterThanOrEqual(1);
  await page.locator('#ua-minor').click();
  await page.getByRole('dialog').getByRole('button', { name: 'Yes, mark as under 18' }).click();
  await expect(page.locator('#ua-result')).toContainText('Already so. Nothing changed.');
  await page.getByLabel('User ID').fill(admin.id);
  await page.locator('#ua-minor').click();
  await page.getByRole('dialog').getByRole('button', { name: 'Yes, mark as under 18' }).click();
  await expect(page.getByRole('dialog')).toContainText('Not allowed on an admin account or on yourself. Nothing was changed.');
  await page.keyboard.press('Escape');

  await page.getByRole('link', { name: 'Deletions' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Deletions' })).toBeVisible();
  const ref = (await one<{ r: string }>('select app_private.report_ref($1) r', [kid.id])).r;
  const row = page.locator('tbody tr', { has: page.locator('code', { hasText: ref }) });
  await expect(row).toContainText('Under 18');
  await expect(row).toContainText('Banned, waiting for erasure');
  await expect(row).toContainText('Not held');
  const text = await page.locator('main').innerText();
  expect(text).not.toMatch(PHONES);
  expect(text).not.toMatch(/Young|Person/);
  await shot('04-deletions');
});

test('Deletions says why an erasure is held and flags a failed one; a moderator can read it, not mark under 18', async ({ browser }) => {
  test.setTimeout(180_000);
  const raw = (items: object[], held: number, failed: number) => async (r: import('@playwright/test').Route): Promise<void> => {
    if (r.request().method() === 'POST') await r.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify({ ok: true, items, failed_count: failed, held_count: held }) }); else await r.continue();
  };
  const when = new Date(Date.now() + 3 * 24 * H).toISOString();
  await page.route('**/rest/v1/rpc/admin_list_deletions', raw([
    { user_id: '00000000-0000-4000-8000-0000000000a1', ref: 'raaaa1111', kind: 'user', status: 'pending_deletion', requested_at: when, purge_at: when, held_reason: 'compensation', failed: false },
    { user_id: '00000000-0000-4000-8000-0000000000a2', ref: 'rbbbb2222', kind: 'user', status: 'pending_deletion', requested_at: when, purge_at: when, held_reason: 'reports', failed: true },
  ], 2, 1));
  await page.getByRole('button', { name: 'Refresh', exact: true }).click();
  await expect(page.getByText('2 held. 1 failed.')).toBeVisible();
  await expect(page.locator('tbody tr', { hasText: 'raaaa1111' })).toContainText('Still owes money');
  await expect(page.locator('tbody tr', { hasText: 'rbbbb2222' })).toContainText('An open report');
  await expect(page.locator('tbody tr', { hasText: 'rbbbb2222' }).locator('.chip-danger')).toHaveText('Erasure failed');
  await shot('05-deletions-held');
  await page.unroute('**/rest/v1/rpc/admin_list_deletions');
  await page.route('**/rest/v1/rpc/admin_list_deletions', raw([], 0, 0));
  await page.getByRole('button', { name: 'Refresh', exact: true }).click();
  await expect(page.getByRole('heading', { name: 'No accounts are waiting for erasure.' })).toBeVisible();
  await page.unroute('**/rest/v1/rpc/admin_list_deletions');

  const mod = await account(MODERATOR_EMAIL, { role: 'moderator', fresh: true });
  const p = await browser.newPage();
  await signInUi(p, mod);
  await p.getByRole('link', { name: 'Deletions' }).click();
  await expect(p.getByRole('heading', { level: 1, name: 'Deletions' })).toBeVisible();
  await p.goto('/#/user-actions');
  await expect(p.getByText('User actions are for the admin role only.')).toBeVisible();
  await expect(p.locator('#ua-minor')).toHaveCount(0);
  await p.close();
});
