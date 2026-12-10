// Captures screenshots of the main screens into SHOTS_DIR (not an assertion suite; it only fails if a screen does not render).
import { expect, test } from '@playwright/test';
import { ADMIN_EMAIL, account, cleanupAll, fillCode, makeEmployer, makeNoFactorAdmin, postHeldJob } from './fixtures';

declare const process: { env: Record<string, string | undefined> };
const DIR = process.env.SHOTS_DIR ?? 'test-results/screens';
const MIN = 60_000;

test.afterAll(async () => { await cleanupAll(); });

test('screenshots', async ({ page }) => {
  test.setTimeout(240_000);
  const admin = await account(ADMIN_EMAIL);
  await cleanupAll();
  const e1 = await makeEmployer('919999906301', 'Hotel Anjali');
  await makeEmployer('919999906302', 'Raju Workshop');
  await postHeldJob(e1, { title: 'Cook for a party', description: 'Need a cook for a family party. Call 98765 43210 after 6 pm.', startInMs: 125 * MIN });
  const e3 = await makeEmployer('919999906303', 'Pala Home Helpers');
  await postHeldJob(e3, { title: 'Helper for a workshop', description: 'Lifting and cleaning.', startInMs: 26 * 60 * MIN });
  const shot = async (name: string): Promise<void> => { await page.screenshot({ path: `${DIR}/${name}.png`, fullPage: true }); };

  await page.goto('/');
  await expect(page.getByRole('heading', { name: 'Admin sign in' })).toBeVisible();
  await shot('01-sign-in');
  await page.getByLabel('Email').fill(admin.email);
  await page.getByLabel('Password', { exact: true }).fill(admin.password);
  await page.locator('#signin-submit').click();
  await expect(page.getByRole('heading', { name: 'Enter your code' })).toBeVisible();
  await shot('02-totp-prompt');
  await fillCode(page, admin.secret);
  await expect(page.getByRole('heading', { level: 1, name: 'Dashboard' })).toBeVisible();
  await page.waitForTimeout(800);
  await shot('03-dashboard');

  await page.getByRole('link', { name: /Employers to approve/ }).click();
  await expect(page.locator('tr', { hasText: 'Raju Workshop' })).toBeVisible();
  await shot('04-employers-queue');
  await page.getByRole('button', { name: 'Open Raju Workshop' }).click();
  await expect(page.getByRole('heading', { name: 'On the call' })).toBeVisible();
  await shot('05-approval-page');

  await page.getByRole('link', { name: /Held jobs/ }).click();
  await expect(page.locator('.queue-item').first()).toBeVisible();
  await page.locator('.queue-item', { hasText: 'Cook for a party' }).click();
  await shot('06-held-jobs');
  await page.getByRole('button', { name: /^Remove/ }).click();
  await shot('07-remove-dialog');
  await page.keyboard.press('Escape');

  await page.getByRole('link', { name: 'Categories' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Categories' })).toBeVisible();
  await expect(page.locator('tbody tr').first()).toBeVisible();
  await shot('08-categories');
  await page.getByRole('link', { name: 'Audit log' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Audit log' })).toBeVisible();
  await expect(page.locator('tbody tr').first()).toBeVisible();
  await shot('09-audit-log');
  await page.getByRole('link', { name: 'Metrics' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Metrics' })).toBeVisible();
  await shot('10-metrics');

  await page.setViewportSize({ width: 768, height: 900 });
  await page.getByRole('button', { name: 'Menu' }).click();
  await page.getByRole('link', { name: /Held jobs/ }).click();
  await expect(page.locator('.queue-item').first()).toBeVisible();
  await shot('11-held-768');
  await page.setViewportSize({ width: 1280, height: 800 });
  await page.getByRole('button', { name: 'Sign out' }).click();

  const nf = await makeNoFactorAdmin();
  await page.getByLabel('Email').fill(nf.email);
  await page.getByLabel('Password', { exact: true }).fill(nf.password);
  await page.locator('#signin-submit').click();
  await expect(page.getByRole('heading', { name: 'Set up your second step' })).toBeVisible();
  await expect(page.locator('img.qr')).toBeVisible();
  await page.waitForTimeout(300);
  await shot('12-enrolment');
});
