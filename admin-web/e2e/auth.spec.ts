import { expect, test } from '@playwright/test';
import { ADMIN_EMAIL, account, fillCode, makeNoFactorAdmin, makeNotAdmin, nextCode, recordRequests, signInUi, storageDump, watchCsp, K } from './fixtures';

test.describe('sign-in, second factor, access', () => {
  test('sign in with email, password and a real TOTP code (SA-01, SA-10)', async ({ page }) => {
    const admin = await account(ADMIN_EMAIL);
    const csp = await watchCsp(page);
    const urls = recordRequests(page);
    const resp = await page.goto('/');
    const h = resp?.headers() ?? {};
    expect(h['content-security-policy']).toContain("script-src 'self'");
    expect(h['content-security-policy']).toContain(`connect-src 'self' ${K.url}`);
    expect(h['referrer-policy']).toBe('no-referrer');
    expect(h['x-content-type-options']).toBe('nosniff');
    await expect(page).toHaveTitle('Admin sign in - Find My Work Admin');
    await signInUi(page, admin);
    await expect(page.getByText('Admin sign in')).toHaveCount(0);
    // the rail shows the six items
    for (const n of ['Dashboard', 'Employers to approve', 'Held jobs', 'Categories', 'Audit log', 'Metrics']) await expect(page.getByRole('link', { name: new RegExp(n) })).toBeVisible();
    // storage: no cookies, no IndexedDB, nothing in localStorage; the session lives in sessionStorage only
    const s = await storageDump(page);
    expect(s.cookies).toBe('');
    expect(s.local).toBe('{}');
    expect(s.session).toContain('fmw-admin-session');
    expect(s.idb).toEqual([]);
    // no third-party hosts, no CSP violation
    const origins = new Set(urls.map((u) => new URL(u).origin));
    for (const o of origins) expect(['http://127.0.0.1:4173', K.url]).toContain(o);
    expect(await csp()).toEqual([]);
    // URLs never hold tokens or emails
    for (const u of urls) { expect(u).not.toMatch(/access_token|refresh_token/); expect(u).not.toContain('local.test'); }
  });

  test('wrong password and unknown account give the same plain message (SA-02)', async ({ page }) => {
    await page.goto('/');
    await page.getByLabel('Email').fill(ADMIN_EMAIL);
    await page.getByLabel('Password', { exact: true }).fill('not the password');
    await page.locator('#signin-submit').click();
    await expect(page.locator('#signin-msg')).toHaveText('That email or password is not right.');
    await page.getByLabel('Email').fill('nobody-here@local.test');
    await page.getByLabel('Password', { exact: true }).fill('whatever-123');
    await page.locator('#signin-submit').click();
    await expect(page.locator('#signin-msg')).toHaveText('That email or password is not right.');
    expect(await page.locator('body').innerText()).not.toMatch(/invalid login|credentials|400|invalid_/i);
  });

  test('a wrong code shows a plain message and nothing opens (SA-03)', async ({ page }) => {
    const admin = await account(ADMIN_EMAIL);
    await page.goto('/');
    await page.getByLabel('Email').fill(admin.email);
    await page.getByLabel('Password', { exact: true }).fill(admin.password);
    await page.locator('#signin-submit').click();
    await expect(page.getByRole('heading', { name: 'Enter your code' })).toBeVisible();
    await page.getByLabel('6 digit code').fill('000000');
    await page.locator('#code-submit').click();
    await expect(page.locator('#code-msg')).toContainText('That code is not right.');
    await expect(page.getByRole('heading', { name: 'Dashboard' })).toHaveCount(0);
    // a code that does not look like six digits is refused before any call
    await page.getByLabel('6 digit code').fill('12');
    await page.locator('#code-submit').click();
    await expect(page.locator('#code-msg')).toContainText('That code is not right.');
    // the right code still works afterwards
    await fillCode(page, admin.secret);
    await expect(page.getByRole('heading', { level: 1, name: 'Dashboard' })).toBeVisible();
  });

  test('five wrong codes lock the form for a minute (SA-03)', async ({ page }) => {
    const admin = await account(ADMIN_EMAIL);
    await page.goto('/');
    await page.getByLabel('Email').fill(admin.email);
    await page.getByLabel('Password', { exact: true }).fill(admin.password);
    await page.locator('#signin-submit').click();
    for (let i = 0; i < 5; i++) {
      await page.getByLabel('6 digit code').fill('000000');
      await page.locator('#code-submit').click();
      if (i < 4) await expect(page.locator('#code-msg')).toContainText('That code is not right.');
    }
    await expect(page.locator('#code-msg')).toContainText(/Wait \d+ seconds/);
    await expect(page.locator('#code-submit')).toBeDisabled();
  });

  test('a signed-in user who is not an admin is refused and signed out (SA-05)', async ({ page }) => {
    const user = await makeNotAdmin();
    const urls = recordRequests(page);
    await signInUi(page, user, { expectDashboard: false });
    await expect(page.getByRole('heading', { name: 'You do not have access' })).toBeVisible();
    await expect(page.getByText('This account is not set up for the Find My Work admin site.')).toBeVisible();
    await expect(page.getByRole('navigation', { name: 'Main' })).toHaveCount(0);
    // only the role check was requested: no admin list function was called
    expect(urls.filter((u) => /rpc\/admin_/.test(u))).toEqual([]);
    expect((await storageDump(page)).session).not.toContain('fmw-admin-session');
    await page.getByRole('button', { name: 'Back to sign in' }).click();
    await expect(page.getByRole('heading', { name: 'Admin sign in' })).toBeVisible();
  });

  test('an admin with no second factor is sent to enrolment and no data is requested first (SA-01)', async ({ page }) => {
    const user = await makeNoFactorAdmin();
    const urls = recordRequests(page);
    await page.goto('/');
    await page.getByLabel('Email').fill(user.email);
    await page.getByLabel('Password', { exact: true }).fill(user.password);
    await page.locator('#signin-submit').click();
    await expect(page.getByRole('heading', { name: 'Set up your second step' })).toBeVisible();
    await expect(page.locator('img.qr')).toBeVisible();
    const keyText = (await page.locator('#totp-key').innerText()).replace(/\s+/g, '');
    expect(keyText).toMatch(/^[A-Z2-7]{16,}$/);
    // other routes redirect here too
    await page.goto('/#/employers');
    await expect(page.getByRole('heading', { name: 'Set up your second step' })).toBeVisible();
    expect(urls.filter((u) => /rpc\//.test(u))).toEqual([]);
    // the key is never in storage or in the URL
    const s = await storageDump(page);
    expect(s.local + s.session + s.cookies).not.toContain(keyText);
    expect(page.url()).not.toContain(keyText);
    // wrong code first, then the right one computed from the shown key
    await page.getByLabel('Enter the 6 digit code the app shows').fill('000000');
    await page.locator('#code-submit').click();
    await expect(page.locator('#code-msg')).toContainText('That code is not right.');
    // a reload replaces the unconfirmed factor with a fresh one: re-read the key after the reload
    await page.reload();
    await expect(page.getByRole('heading', { name: 'Set up your second step' })).toBeVisible();
    const key2 = (await page.locator('#totp-key').innerText()).replace(/\s+/g, '');
    expect(key2).not.toBe(keyText);
    await page.getByLabel('Enter the 6 digit code the app shows').fill(await nextCode(key2));
    await page.locator('#code-submit').click();
    // the page the admin first asked for (#/employers) opens after enrolment
    await expect(page.getByRole('heading', { level: 1, name: 'Employers to approve' })).toBeVisible();
    await expect(page.getByRole('navigation', { name: 'Main' })).toBeVisible();
  });

  test('sign out ends the session and Back shows no admin data (SA-09)', async ({ page }) => {
    const admin = await account(ADMIN_EMAIL);
    await signInUi(page, admin);
    await page.getByRole('link', { name: /Employers to approve/ }).click();
    await expect(page.getByRole('heading', { level: 1, name: 'Employers to approve' })).toBeVisible();
    await page.getByRole('button', { name: 'Sign out' }).click();
    await expect(page.getByRole('heading', { name: 'Admin sign in' })).toBeVisible();
    expect((await storageDump(page)).session).not.toContain('fmw-admin-session');
    expect(await page.locator('body').innerText()).not.toContain('Employers to approve');
    await page.goBack().catch(() => undefined);
    await expect(page.getByRole('heading', { name: 'Admin sign in' })).toBeVisible();
    await page.reload();
    await expect(page.getByRole('heading', { name: 'Admin sign in' })).toBeVisible();
  });
});
