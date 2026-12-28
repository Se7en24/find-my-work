// Slice 8 on the admin site against the REAL local stack: the metrics download, the two watch lists, and what a moderator sees.
import { expect, test, type Page } from '@playwright/test';
import { readFileSync } from 'node:fs';
import { ADMIN_EMAIL, MODERATOR_EMAIL, account, cleanupAll, db, makeEmployer, makeWorker, postHeldJob, signInUi, watchCsp, type Account, type Employer } from './fixtures';

declare const process: { env: Record<string, string | undefined> };
const DIR = process.env.SHOTS_DIR;
const H = 3_600_000;

test.describe.configure({ mode: 'serial' });

let admin: Account;
let page: Page;
let shop: Employer;
let csp: () => Promise<string[]>;
const shot = async (name: string): Promise<void> => { if (DIR) await page.screenshot({ path: `${DIR}/${name}.png`, fullPage: true }); };

test.beforeAll(async ({ browser }) => {
  test.setTimeout(240_000);
  admin = await account(ADMIN_EMAIL);
  await cleanupAll();
  shop = await makeEmployer('919999908001', 'E2E S8 Shop');
  const job = await postHeldJob(shop, { title: 'E2E S8 Catering', startInMs: 30 * H });
  await db((c) => c.query("update public.jobs set moderation_status = 'clear' where id = $1", [job]));
  const workers: string[] = [];
  for (let i = 0; i < 15; i++) workers.push((await makeWorker(`9199999081${String(i).padStart(2, '0')}`, `Worker ${i}`)).id);
  // applications, opened numbers and one owed amount are set directly: the app flows that make them are covered by the database and API tests
  await db(async (c) => {
    await c.query('begin');
    await c.query('set local session_replication_role = replica');
    for (const w of workers) {
      const a = (await c.query('insert into public.applications(job_id, seeker_id, status) values ($1, $2, \'pending\') returning id', [job, w])).rows[0].id;
      await c.query('insert into app_private.contact_reveals(viewer_id, subject_id, application_id) values ($1, $2, $3)', [shop.id, w, a]);
    }
    await c.query("insert into public.compensation_records(job_id, application_id, employer_id, worker_id, tier, amount_inr, status, created_at) select job_id, id, $1, seeker_id, 2, 250, 'owed', now() - interval '3 days' from public.applications where job_id = $2 and seeker_id = $3", [shop.id, job, workers[0]]);
    await c.query("update public.jobs set start_at = now() - interval '6 hours', end_at = now() - interval '2 hours' where id = $1", [job]);
    await c.query('commit');
  });
  page = await browser.newPage({ viewport: { width: 1280, height: 900 } });
  csp = await watchCsp(page);
  await page.clock.install();
  await signInUi(page, admin);
});

test.afterAll(async () => {
  await page?.close();
  await db(async (c) => {
    await c.query('begin');
    await c.query('set local session_replication_role = replica');
    await c.query('delete from public.compensation_records where employer_id = $1', [shop.id]);
    await c.query('delete from app_private.contact_reveals where viewer_id = $1', [shop.id]);
    await c.query('delete from public.applications where job_id in (select id from public.jobs where employer_id = $1)', [shop.id]);
    await c.query('commit');
  });
  await cleanupAll();
});

test('watch lists: what is owed and the number warning, with no phone number', async () => {
  await page.getByRole('link', { name: 'Watch lists' }).click();
  const unpaid = page.getByRole('region', { name: 'Compensation not settled' });
  const mine = unpaid.locator('tbody tr', { hasText: 'E2E S8' });
  await expect(mine).toContainText('Rs 250');
  await expect(mine).toContainText('Not paid');
  await expect(mine).toContainText('3 days');
  const warn = page.getByRole('region', { name: 'Phone number warnings' }).locator('tbody tr', { hasText: 'E2E S8' });
  await expect(warn.locator('td').nth(0)).toHaveText('15');
  await expect(warn.locator('td').nth(2)).toHaveText('0');
  expect(await page.locator('main').innerText()).not.toMatch(/99999081\d\d|999990800/);
  await shot('01-watch');
  await warn.getByRole('button', { name: /^Account actions/ }).click();
  await expect(page).toHaveURL(new RegExp(`#/user-actions/${shop.id}`));
});

test('metrics: totals, a period filter and a CSV with no ids or phone numbers', async () => {
  await page.getByRole('link', { name: 'Metrics' }).click();
  await expect(page.locator('li[data-metric]')).toHaveCount(12);
  await page.getByLabel('Period').selectOption('28d');
  await expect(page.locator('li[data-metric]')).toHaveCount(12);
  await shot('02-metrics');
  const [file] = await Promise.all([page.waitForEvent('download'), page.getByRole('button', { name: 'Download totals (CSV)' }).click()]);
  expect(file.suggestedFilename()).toMatch(/^fmw-metrics-28d-\d{4}-\d{2}-\d{2}\.csv$/);
  const csv = readFileSync(await file.path(), 'utf8');
  expect(csv.trim().split('\r\n')).toHaveLength(13);
  expect(csv).not.toMatch(/99999\d{5}|[0-9a-f]{8}-[0-9a-f]{4}-/);
  expect(await csp()).toEqual([]);
});

test('a moderator sees no watch lists link and no metric figures', async ({ browser }) => {
  const mod = await account(MODERATOR_EMAIL, { role: 'moderator' });
  const p = await browser.newPage();
  await p.clock.install();
  await signInUi(p, mod);
  await expect(p.getByRole('link', { name: 'Watch lists' })).toHaveCount(0);
  await p.goto('/#/watch');
  await expect(p.locator('main')).toContainText('Watch lists are for the admin role only.');
  await p.goto('/#/metrics');
  await expect(p.locator('main')).toContainText('Metrics are for the admin role only.');
  await p.close();
});
