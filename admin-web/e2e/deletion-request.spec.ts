// A deletion asked for outside the app (security review L-6): the admin types the number, confirms the owner was checked, and the account closes.
import { expect, test, type Page } from '@playwright/test';
import { ADMIN_EMAIL, account, cleanupAll, db, makeWorker, signInUi, watchCsp, type Account } from './fixtures';

declare const process: { env: Record<string, string | undefined> };
const DIR = process.env.SHOTS_DIR;
test.describe.configure({ mode: 'serial' });

let admin: Account;
let page: Page;
let worker: { id: string; token: string };
let csp: () => Promise<string[]>;
const statusOf = async (id: string): Promise<string> => db(async (c) => (await c.query('select account_status::text s from public.profiles where id = $1', [id])).rows[0].s);

test.beforeAll(async ({ browser }) => {
  test.setTimeout(180_000);
  admin = await account(ADMIN_EMAIL);
  await cleanupAll();
  worker = await makeWorker('919999909001', 'Deepa Nair');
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
    await c.query('delete from app_private.deletion_ledger where user_id = $1', [worker.id]);
    await c.query("delete from app_private.audit_log where target_id = $1", [worker.id]);
    await c.query('commit');
  });
  await cleanupAll();
});

test('delete on request: checks, a wrong number, then the account closes; the number is never shown back', async () => {
  test.setTimeout(180_000);
  await page.getByRole('link', { name: 'User actions' }).click();
  const panel = page.getByRole('region', { name: 'Delete on request' });
  await panel.getByLabel('Phone number of the account').fill('12345');
  await panel.getByRole('button', { name: 'Delete this account' }).click();
  await expect(panel).toContainText('Enter a 10 digit mobile number.');
  await panel.getByLabel('Phone number of the account').fill('99999 00000');
  await panel.getByRole('button', { name: 'Delete this account' }).click();
  await expect(panel).toContainText('Confirm that you checked with the owner of the number.');
  await panel.getByLabel(/I called or messaged this number/).check();
  await panel.getByRole('button', { name: 'Delete this account' }).click();
  let dlg = page.getByRole('dialog', { name: 'Delete this account?' });
  await dlg.getByRole('button', { name: 'Yes, delete it' }).click();
  await expect(dlg).toContainText('No account uses that number. Nothing was changed.');
  await dlg.getByRole('button', { name: 'Cancel' }).click();

  await panel.getByLabel('Phone number of the account').fill('+91 99999 09001');
  await panel.getByRole('button', { name: 'Delete this account' }).click();
  dlg = page.getByRole('dialog', { name: 'Delete this account?' });
  await dlg.getByRole('button', { name: 'Yes, delete it' }).click();
  await expect(panel.locator('#ud-result')).toContainText(/is closed and will be erased on/);
  await expect(panel.getByLabel('Phone number of the account')).toHaveValue('');
  expect(await statusOf(worker.id)).toBe('pending_deletion');
  expect(await page.locator('main').innerText()).not.toMatch(/9999909001|Deepa/);
  if (DIR) await page.screenshot({ path: `${DIR}/03-delete-on-request.png`, fullPage: true });
  expect(await csp()).toEqual([]);
});
