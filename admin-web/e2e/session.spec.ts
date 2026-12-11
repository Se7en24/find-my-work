// Session rules and failure states against the real local stack, using Playwright's fake clock for the timers (SA-07, SA-08, SA-27, SA-51).
import { expect, test } from '@playwright/test';
import { ADMIN_EMAIL, MODERATOR_EMAIL, account, auditCount, cleanupAll, db, fillCode, makeEmployer, signInUi, storageDump } from './fixtures';

const PHONE = '919999906201';

test.afterAll(async () => { await cleanupAll(); });

test('15 minutes without a click signs out, with a visible countdown first (SA-07)', async ({ page }) => {
  const admin = await account(ADMIN_EMAIL);
  await page.clock.install();
  await signInUi(page, admin);
  await page.clock.fastForward('14:30');
  await expect(page.getByText(/Your session ends in 0:\d\d\./)).toBeVisible();
  // a click keeps the session alive
  await page.getByRole('button', { name: 'Stay signed in' }).click();
  await expect(page.getByText(/Your session ends in 0:\d\d\./)).toHaveCount(0);
  await page.clock.fastForward('16:00');
  await expect(page.getByRole('heading', { name: 'Admin sign in' })).toBeVisible();
  await expect(page.getByText('You were signed out after 15 minutes without use.')).toBeVisible();
  // nothing left on the page or in storage
  expect(await page.locator('body').innerText()).not.toContain('Employers to approve');
  expect((await storageDump(page)).session).not.toContain('fmw-admin-session');
});

test('8 hours after sign-in the session ends even with activity (SA-07)', async ({ page }) => {
  const admin = await account(ADMIN_EMAIL);
  await page.clock.install();
  await signInUi(page, admin);
  await page.clock.fastForward('08:01:00');
  await expect(page.getByRole('heading', { name: 'Admin sign in' })).toBeVisible();
  await expect(page.getByText('You were signed out after 8 hours. Sign in again to carry on.')).toBeVisible();
});

test('a consequential action asks for a fresh code after 5 minutes (SA-08)', async ({ page }) => {
  const admin = await account(ADMIN_EMAIL);
  const e = await makeEmployer(PHONE, 'E2E Fresh Shop');
  await page.clock.install();
  await signInUi(page, admin);
  await page.getByRole('link', { name: /Employers to approve/ }).click();
  // the code from sign-in is still fresh: opening the approval page asks for nothing
  await page.getByRole('button', { name: 'Open E2E Fresh Shop' }).click();
  const row = page.locator('#phone-cell');
  const reveal = row.getByRole('button', { name: 'Reveal number for E2E Fresh Shop' });
  await expect(reveal).toBeVisible();
  await reveal.click();
  await page.clock.fastForward('06:00');
  await row.getByRole('button', { name: /Show number/ }).click();
  const prompt = page.getByRole('heading', { name: 'Enter a new code' });
  await expect(prompt).toBeVisible();
  await expect(page.getByText('This action needs a code from the last 5 minutes.')).toBeVisible();
  // cancelling does nothing and records nothing
  await page.getByRole('dialog').getByRole('button', { name: 'Cancel' }).click();
  await expect(prompt).toHaveCount(0);
  expect(await auditCount('reveal_phone', e.id)).toBe(0);
  await expect(row.locator('[data-revealed]')).toHaveCount(0);
  // a wrong code is refused; the right one lets the action through
  await reveal.click();
  await row.getByRole('button', { name: /Show number/ }).click();
  await expect(prompt).toBeVisible();
  await page.getByLabel('6 digit code').fill('000000');
  await page.locator('#code-submit').click();
  await expect(page.locator('#code-msg')).toContainText('That code is not right.');
  await fillCode(page, admin.secret);
  await expect(row.locator('[data-revealed]')).toContainText('9999906201');
  expect(await auditCount('reveal_phone', e.id)).toBe(1);
});

test('a rejected session mid-action shows the session-ended dialog (UX 5.8)', async ({ page }) => {
  const admin = await account(ADMIN_EMAIL);
  await signInUi(page, admin);
  await page.route('**/rest/v1/rpc/admin_list_employers_to_verify', (r) => r.fulfill({ status: 401, contentType: 'application/json', body: JSON.stringify({ code: 'PGRST301', message: 'JWT expired' }) }));
  await page.getByRole('link', { name: /Employers to approve/ }).click();
  const dlg = page.getByRole('dialog', { name: 'Your session has ended' });
  await expect(dlg).toBeVisible();
  await dlg.getByRole('button', { name: 'Sign in again' }).click();
  await expect(page.getByRole('heading', { name: 'Admin sign in' })).toBeVisible();
});

test('server errors show a stable message, never raw text or digits (SA-27, SA-51)', async ({ page }) => {
  const admin = await account(ADMIN_EMAIL);
  const consoleLines: string[] = [];
  page.on('console', (m) => consoleLines.push(m.text()));
  await signInUi(page, admin);
  await page.route('**/rest/v1/rpc/admin_list_held_jobs', (r) => r.fulfill({ status: 500, contentType: 'application/json', body: JSON.stringify({ code: 'XX000', message: 'boom 9876543210 secret detail', hint: 'phone 9876543210' }) }));
  await page.getByRole('link', { name: /Held jobs/ }).click();
  await expect(page.getByText('This page could not load. Nothing was changed.')).toBeVisible();
  const text = await page.locator('main').innerText();
  expect(text).not.toContain('9876543210');
  expect(text).not.toContain('secret detail');
  expect(text).not.toContain('boom');
  // a network failure is the same calm state with Try again, and the queue is not shown as empty
  await page.unroute('**/rest/v1/rpc/admin_list_held_jobs');
  await page.route('**/rest/v1/rpc/admin_list_held_jobs', (r) => r.abort());
  await page.getByRole('link', { name: /Employers to approve/ }).click();
  await page.getByRole('link', { name: /Held jobs/ }).click();
  await expect(page.getByRole('button', { name: 'Try again' })).toBeVisible();
  await expect(page.getByText('No jobs are held.')).toHaveCount(0);
  await page.unroute('**/rest/v1/rpc/admin_list_held_jobs');
  await page.getByRole('button', { name: 'Try again' }).click();
  await expect(page.getByRole('button', { name: 'Try again' })).toHaveCount(0);
  for (const l of consoleLines) { expect(l).not.toContain('9876543210'); expect(l).not.toContain('secret detail'); }
});

test('moderator sees fewer items; a revoked admin is moved to the no-access page on the next call (UX 5.3)', async ({ page }) => {
  const mod = await account(MODERATOR_EMAIL, { role: 'moderator', fresh: true });
  await signInUi(page, mod);
  await expect(page.getByRole('link', { name: /Employers to approve/ })).toBeVisible();
  await expect(page.getByRole('link', { name: 'Categories' })).toHaveCount(0);
  await expect(page.getByRole('link', { name: 'Audit log' })).toHaveCount(0);
  await page.goto('/#/audit');
  await expect(page.getByText('The audit log is for the admin role only.')).toBeVisible();
  await page.getByRole('link', { name: /Employers to approve/ }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Employers to approve' })).toBeVisible();
  await expect(page.locator('.updated')).toContainText('Updated'); // the first read has finished: the revoke below must be met by the NEXT call
  await db((c) => c.query('update app_private.admin_roles set revoked_at = now() where user_id = $1', [mod.id]));
  await page.getByRole('button', { name: 'Refresh' }).click();
  await expect(page.getByRole('heading', { name: 'You do not have access' })).toBeVisible();
  await expect(page.getByRole('navigation', { name: 'Main' })).toHaveCount(0);
  expect(await page.locator('body').innerText()).not.toContain('Employers to approve');
});
