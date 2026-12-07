// The cancel reasons screen against the REAL local stack. Bookings are made and cancelled through the same calls the app makes.
// The database is shared, so assertions look at this file's own rows and never mark anyone else's row.
import { expect, test, type Page } from '@playwright/test';
import {
  ADMIN_EMAIL, K, MODERATOR_EMAIL, account, auditCount, auditDetails, bookAndCancel, cleanupAll, db, fillCode, makeEmployer, makeWorker, postHeldJob, recordRequests,
  signInUi, storageDump, watchCsp, type Account, type Employer,
} from './fixtures';

declare const process: { env: Record<string, string | undefined> };
const DIR = process.env.SHOTS_DIR;
const MIN = 60_000;
const LIST = '**/rest/v1/rpc/admin_list_cancel_reasons';
const MARK = '**/rest/v1/rpc/admin_mark_cancel_reason_reviewed';
const PHONES = /99999064\d\d|98765\s?43210/;
const REVEAL = '**/rest/v1/rpc/admin_reveal_safety_phone';
const NUMBER = { unsafe: '+919999906402', emergency: '+919999906403' };
const consoleLines: string[] = [];

test.describe.configure({ mode: 'serial' });

let admin: Account;
let page: Page;
let employer: Employer;
let getCsp: () => Promise<string[]>;
let requests: string[];
let jobA = '', jobB = '';
const apps: Record<string, string> = {};
const ids: Record<string, number> = {};

const shot = async (name: string, p: Page = page): Promise<void> => { if (DIR) await p.screenshot({ path: `${DIR}/${name}.png`, fullPage: true }); };
const rowOf = (worker: string) => page.locator('tbody tr', { hasText: worker }).filter({ hasText: 'E2E Cancel' });
const reviewedAt = (id: number): Promise<string | null> => db(async (c) => (await c.query('select reviewed_at from app_private.cancel_reasons where id = $1', [id])).rows[0].reviewed_at);
const flaggedWaiting = (): Promise<number> => db(async (c) => Number((await c.query("select count(*) n from app_private.cancel_reasons where reviewed_at is null and reason_code in ('unsafe','emergency')")).rows[0].n));
const codePrompt = () => page.getByRole('heading', { name: 'Enter a new code' });

async function reload(): Promise<void> {
  await page.getByRole('button', { name: 'Refresh' }).click();
}

/** The 30 a day safety limit is per admin and survives between runs: only that counter is cleared. */
const clearRevealLimit = (): Promise<unknown> => db((c) => c.query("delete from app_private.rate_events where user_id = $1 and action = 'admin_reveal_safety_phone'", [admin.id]));
const byId = (id: number) => page.locator(`tbody tr[data-id="${id}"]`);
const revealAudits = (id: number): Promise<number> => auditCount('reveal_safety_phone', String(id));

/** The number is gone from the markup, URL, title, storage and console. */
async function expectNoNumber(): Promise<void> {
  await expect(page.locator('[data-revealed]')).toHaveCount(0);
  const everywhere = [await page.content(), page.url(), await page.title(), JSON.stringify(await storageDump(page)), consoleLines.join('\n')].join('\n');
  expect(everywhere).not.toMatch(PHONES);
}

async function askAndConfirm(id: number): Promise<void> {
  await byId(id).getByRole('button', { name: /^Show number for/ }).click();
  await byId(id).getByRole('button', { name: /^Yes, show it/ }).click();
}

async function removeAudit(): Promise<void> {
  await db(async (c) => {
    await c.query('begin');
    await c.query('set local session_replication_role = replica');
    await c.query("delete from app_private.audit_log where action in ('review_cancel_reason','reveal_safety_phone') and target_id = any($1)", [Object.values(ids).map(String)]);
    await c.query('commit');
  });
}

test.beforeAll(async ({ browser }) => {
  test.setTimeout(180_000);
  admin = await account(ADMIN_EMAIL);
  await cleanupAll();
  employer = await makeEmployer('919999906401', 'E2E Cancel Shop');
  jobA = await postHeldJob(employer, { title: 'E2E Cancel Catering', startInMs: 30 * 60 * MIN });
  jobB = await postHeldJob(employer, { title: 'E2E Cancel Kitchen', startInMs: 50 * 60 * MIN });
  await db((c) => c.query("update public.jobs set moderation_status = 'clear' where id = any($1)", [[jobA, jobB]]));
  // the transport one is cancelled LAST, so "flagged first" cannot be explained by "newest first"
  for (const [key, phone, name, job, reason] of [
    ['unsafe', '919999906402', 'Anita Kumar', jobA, 'unsafe'],
    ['emergency', '919999906403', 'Biju Thomas', jobA, 'emergency'],
    ['transport', '919999906404', 'Chitra Nair', jobB, 'transport'],
  ] as const) {
    const w = await makeWorker(phone, name);
    apps[key] = await bookAndCancel(employer, w, job, reason);
    ids[key] = await db(async (c) => Number((await c.query('select id from app_private.cancel_reasons where application_id = $1', [apps[key]])).rows[0].id));
  }
  page = await browser.newPage({ viewport: { width: 1280, height: 800 } });
  getCsp = await watchCsp(page);
  requests = recordRequests(page);
  page.on('console', (m) => consoleLines.push(m.text()));
  await clearRevealLimit();
  await page.clock.install();
  await signInUi(page, admin);
});

test.afterAll(async () => {
  await page?.close();
  await removeAudit();
  await clearRevealLimit();
  await cleanupAll();
});

test('admin sees the nav link, the dashboard tile and the list with the urgent ones first', async () => {
  const tile = page.getByRole('region', { name: 'Cancel reasons to review' });
  await expect(tile.locator('.big')).toHaveText(String(await flaggedWaiting()));
  await expect(tile).toContainText('Follow up');
  await shot('01-dashboard-tile');
  await tile.getByRole('button', { name: 'Open queue: Cancel reasons to review' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Cancel reasons' })).toBeVisible();
  await expect(page.getByRole('link', { name: 'Cancel reasons' })).toHaveAttribute('aria-current', 'page');
  await expect(page.locator('thead th')).toHaveText(['When (IST)', 'Reason', 'Before start', 'Job', 'Employer', 'Worker', 'Review']);

  const unsafe = rowOf('Anita K.');
  await expect(unsafe).toContainText('Felt unsafe');
  await expect(unsafe).toContainText('E2E Cancel Catering');
  await expect(unsafe).toContainText('E2E Cancel Shop');
  await expect(unsafe).toContainText(/(29|30)(\.\d)? hours/);
  await expect(unsafe).toContainText('Not reviewed');
  // marked with a word and an icon, not colour alone
  await expect(unsafe.locator('.chip-danger')).toHaveText('Follow up');
  await expect(unsafe.locator('.chip-danger svg')).toHaveCount(1);
  await expect(rowOf('Biju T.')).toContainText('Medical or family emergency');
  await expect(rowOf('Biju T.').locator('.chip-danger')).toHaveText('Follow up');
  await expect(rowOf('Chitra N.')).toContainText('Transport problem');
  await expect(rowOf('Chitra N.').locator('.chip-danger')).toHaveCount(0);

  const rows = await page.locator('tbody tr').allInnerTexts();
  const at = (n: string): number => rows.findIndex((r) => r.includes(n));
  expect(at('Biju T.')).toBeLessThan(at('Anita K.')); // newest first among the flagged
  expect(at('Anita K.')).toBeLessThan(at('Chitra N.'));
  const flags = rows.map((r) => r.includes('Follow up'));
  expect(flags.lastIndexOf(true)).toBeLessThan(flags.includes(false) ? flags.indexOf(false) : flags.length);

  // no phone number or full surname in the list; the reveal exists on the two flagged kinds only
  const text = await page.locator('main').innerText();
  expect(text).not.toMatch(PHONES);
  expect(text).not.toMatch(/Kumar|Thomas|Nair/);
  await expect(rowOf('Anita K.').getByRole('button', { name: 'Show number for Anita K.' })).toHaveText('Show number');
  await expect(rowOf('Biju T.').getByRole('button', { name: 'Show number for Biju T.' })).toHaveText('Show number');
  await expect(rowOf('Chitra N.').getByRole('button', { name: /number|phone|reveal/i })).toHaveCount(0);
  await expect(page.locator('tbody tr').getByRole('button', { name: /^Show number/ })).toHaveCount(await page.locator('tbody tr', { hasText: 'Follow up' }).count());
  await expect(page.locator('main')).toContainText('recorded in the audit log, up to 30 a day');
  await shot('02-list');
});

test('safety reveal: asks first, shows one number, then hide, timeout and a dialog all remove it', async () => {
  const id = ids.emergency!;
  const calls = (): number => requests.filter((u) => u.endsWith('/admin_reveal_safety_phone')).length;
  await byId(id).getByRole('button', { name: 'Show number for Biju T.' }).click();
  await expect(byId(id)).toContainText('This is recorded in the audit log.');
  await shot('09-reveal-confirm');
  await byId(id).getByRole('button', { name: 'Cancel', exact: true }).click();
  expect(calls()).toBe(0);
  expect(await revealAudits(id)).toBe(0);

  await askAndConfirm(id);
  await expect(byId(id).locator('[data-revealed]')).toHaveText(NUMBER.emergency);
  await expect(page.locator('[data-revealed]')).toHaveCount(1);
  expect((await page.content()).split('9999906403').length - 1).toBe(1); // in that one cell only
  expect(await page.content()).not.toContain('9999906402');
  expect(page.url() + (await page.title()) + JSON.stringify(await storageDump(page)) + consoleLines.join()).not.toMatch(PHONES);
  await expect(page.locator('#live-status')).toHaveText('Shown. Recorded.');
  expect(await revealAudits(id)).toBe(1);
  expect(await auditDetails('reveal_safety_phone', String(id))).toEqual([{ purpose: 'safety_follow_up' }]);
  await shot('10-reveal-shown');

  await byId(id).getByRole('button', { name: 'Hide number: Biju T.' }).click();
  await expectNoNumber();
  // hides by itself after 30 seconds
  await askAndConfirm(id);
  await expect(page.locator('[data-revealed]')).toHaveCount(1);
  await page.clock.fastForward('00:31');
  await expectNoNumber();
  // opening a dialog drops it
  await askAndConfirm(id);
  await expect(page.locator('[data-revealed]')).toHaveCount(1);
  await byId(ids.unsafe!).getByRole('button', { name: /^Mark reviewed/ }).click();
  await expectNoNumber();
  await page.keyboard.press('Escape');
  // leaving the page forgets it
  await askAndConfirm(id);
  await expect(page.locator('[data-revealed]')).toHaveCount(1);
  await page.getByRole('link', { name: 'Dashboard' }).click();
  await expectNoNumber();
  await page.getByRole('link', { name: 'Cancel reasons' }).click();
  await expect(byId(id)).toBeVisible();
  await expectNoNumber();
  expect(await revealAudits(id)).toBe(4);

  await page.getByRole('link', { name: 'Audit log' }).click();
  const entry = page.locator('tbody tr', { hasText: 'Revealed worker number (safety)' }).first();
  await expect(entry.getByText('Sensitive')).toBeVisible();
  await expect(entry).toContainText('Purpose: safety follow-up');
  await expect(entry).toHaveClass(/row-sensitive/);
  expect(await page.locator('main').innerText()).not.toMatch(PHONES);
  await shot('11-audit-sensitive');
  await page.getByRole('link', { name: 'Cancel reasons' }).click();
  await expect(byId(id)).toBeVisible();
});

test('safety reveal refusals from the real server give fixed messages and show nothing', async () => {
  // two extra urgent rows to break after the page has loaded them
  const spare = async (): Promise<number> => db(async (c) => Number((await c.query(
    `insert into app_private.cancel_reasons(application_id, job_id, worker_id, reason_code, hours_before, cancelled_at)
     select a.id, a.job_id, a.seeker_id, 'unsafe', 5, now() from public.applications a where a.id = $1 returning id`, [apps.unsafe])).rows[0].id));
  ids.gone = await spare();
  ids.changed = await spare();
  await reload();
  await expect(byId(ids.changed)).toBeVisible();
  const notice = page.locator('#cancel-notice');

  await db((c) => c.query('delete from app_private.cancel_reasons where id = $1', [ids.gone]));
  await askAndConfirm(ids.gone);
  await expect(notice).toHaveText('That number is not available. The record was removed or the account was deleted.');
  await expect(byId(ids.gone)).toHaveCount(0); // the list was reloaded
  await expectNoNumber();

  await db((c) => c.query("update app_private.cancel_reasons set reason_code = 'transport' where id = $1", [ids.changed]));
  await askAndConfirm(ids.changed);
  await expect(notice).toHaveText('A number can be shown only for a felt unsafe or emergency cancellation. No number was shown.');
  await expect(byId(ids.changed).getByRole('button', { name: /^Show number/ })).toHaveCount(0);
  await expectNoNumber();

  await db((c) => c.query("insert into app_private.rate_events(user_id, action) select $1, 'admin_reveal_safety_phone' from generate_series(1, 30)", [admin.id]));
  await askAndConfirm(ids.unsafe!);
  await expect(notice).toHaveText('You have reached the limit of 30 safety numbers in a day. No number was shown. Try again later.');
  await expectNoNumber();
  expect(await revealAudits(ids.unsafe!)).toBe(0);
  await shot('12-reveal-limit');
  await clearRevealLimit();

  // answers that cannot be provoked on the real server
  await page.route(REVEAL, (r) => r.request().method() === 'POST'
    ? r.fulfill({ status: 500, contentType: 'application/json', body: JSON.stringify({ code: 'XX000', message: 'boom 9876543210 secret detail' }) }) : r.continue());
  await askAndConfirm(ids.unsafe!);
  await expect(notice).toHaveText('Could not show the number. Code: XX000.');
  expect(await page.locator('body').innerText()).not.toMatch(/secret detail|boom|9876543210/);
  await page.unroute(REVEAL);
  await page.route(REVEAL, (r) => r.abort());
  await askAndConfirm(ids.unsafe!);
  await expect(notice).toHaveText('Could not reach the server. No number was shown. Try again.');
  await page.unroute(REVEAL);
  await expectNoNumber();

  await db((c) => c.query('delete from app_private.cancel_reasons where id = $1', [ids.changed]));
  await reload();
  await expect(byId(ids.changed)).toHaveCount(0);
});

test('paging passes the opaque cursor back and keeps every row once', async () => {
  await db((c) => c.query(
    `insert into app_private.cancel_reasons(application_id, job_id, worker_id, reason_code, hours_before, cancelled_at)
     select a.id, a.job_id, a.seeker_id, 'other_job', 5, now() - make_interval(secs => g) from public.applications a, generate_series(1, 55) g where a.id = $1`, [apps.transport]));
  const bodies: Array<{ p_cursor: string | null; p_include_reviewed: boolean }> = [];
  const cursors: Array<string | null> = [];
  page.on('request', (r) => { if (r.url().endsWith('/admin_list_cancel_reasons') && r.method() === 'POST') bodies.push(r.postDataJSON()); });
  page.on('response', (r) => { if (r.url().endsWith('/admin_list_cancel_reasons') && r.request().method() === 'POST') void r.json().then((j) => cursors.push(j.next_cursor)); });
  await reload();
  await expect(page.locator('tbody tr')).toHaveCount(50);
  await page.locator('#cancel-more').click();
  await expect.poll(() => page.locator('tbody tr').count()).toBeGreaterThan(50);
  expect(bodies.at(-1)?.p_cursor).toBe(cursors[0]);
  expect(cursors[0]).toBeTruthy();
  const shown = await page.locator('tbody tr').evaluateAll((t) => t.map((x) => x.getAttribute('data-id')));
  expect(new Set(shown).size).toBe(shown.length);
  await db((c) => c.query("delete from app_private.cancel_reasons where application_id = $1 and reason_code = 'other_job'", [apps.transport]));
  await reload();
  await expect.poll(() => page.locator('tbody tr').count()).toBeLessThan(50);
});

test('mark reviewed: asks to confirm; a server REAUTH_REQUIRED asks for a code and retries once', async () => {
  let calls = 0;
  await page.route(MARK, (r) => {
    if (r.request().method() !== 'POST') return r.continue();
    calls += 1;
    // the exact answer of a server that finds the code too old (ADMIN_RUNBOOK section 7)
    return calls === 1 ? r.fulfill({ status: 403, contentType: 'application/json', body: JSON.stringify({ code: 'PT403', message: 'REAUTH_REQUIRED', hint: 'reauth' }) }) : r.continue();
  });
  const row = rowOf('Biju T.');
  await row.getByRole('button', { name: 'Mark reviewed: Biju T., E2E Cancel Catering' }).click();
  const dlg = page.getByRole('dialog', { name: 'Mark as reviewed' });
  await expect(dlg).toContainText('Medical or family emergency');
  await shot('03-confirm');
  await dlg.getByRole('button', { name: 'Cancel' }).click();
  expect(calls).toBe(0);
  expect(await reviewedAt(ids.emergency!)).toBeNull();
  await row.getByRole('button', { name: /^Mark reviewed/ }).click();
  await dlg.getByRole('button', { name: 'Yes, mark reviewed' }).click();
  await expect(codePrompt()).toBeVisible();
  await shot('04-fresh-code');
  await fillCode(page, admin.secret);
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await expect(page.locator('#live-status')).toHaveText('Marked reviewed.');
  await expect(rowOf('Biju T.')).toHaveCount(0);
  expect(calls).toBe(2);
  expect(await reviewedAt(ids.emergency!)).not.toBeNull();
  expect(await auditCount('review_cancel_reason', String(ids.emergency))).toBe(1);
  expect(await auditDetails('review_cancel_reason', String(ids.emergency))).toEqual([{}]);
  await page.unroute(MARK);
});

test('mark reviewed: a code older than 5 minutes is asked for first; cancelling records nothing; Show reviewed lists it', async () => {
  test.setTimeout(180_000); // each fresh code can wait up to 30 s for the next TOTP step
  await page.clock.fastForward('06:00');
  const before = requests.filter((u) => u.endsWith('/admin_mark_cancel_reason_reviewed')).length;
  await rowOf('Anita K.').getByRole('button', { name: /^Mark reviewed/ }).click();
  const dlg = page.getByRole('dialog', { name: 'Mark as reviewed' });
  await dlg.getByRole('button', { name: 'Yes, mark reviewed' }).click();
  await expect(codePrompt()).toBeVisible();
  await page.getByRole('dialog', { name: 'Enter a new code' }).getByRole('button', { name: 'Cancel' }).click();
  await expect(dlg.getByText('Enter your code to continue.')).toBeVisible();
  expect(requests.filter((u) => u.endsWith('/admin_mark_cancel_reason_reviewed')).length).toBe(before);
  expect(await reviewedAt(ids.unsafe!)).toBeNull();
  await dlg.getByRole('button', { name: 'Yes, mark reviewed' }).click();
  await fillCode(page, admin.secret);
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await expect(rowOf('Anita K.')).toHaveCount(0);
  expect(await reviewedAt(ids.unsafe!)).not.toBeNull();

  await expect(rowOf('Biju T.')).toHaveCount(0);
  await page.getByLabel('Show reviewed').check();
  await expect(rowOf('Biju T.')).toContainText('Reviewed');
  await expect(rowOf('Anita K.').getByRole('button', { name: /^Mark reviewed/ })).toHaveCount(0);
  await expect(rowOf('Chitra N.').getByRole('button', { name: /^Mark reviewed/ })).toHaveCount(1);
  await shot('05-show-reviewed');
  await page.getByLabel('Show reviewed').uncheck();
  await expect(rowOf('Biju T.')).toHaveCount(0);
});

test('safety reveal on a reviewed row: an old code is asked for first, cancelling records nothing', async () => {
  test.setTimeout(180_000);
  const id = ids.unsafe!;
  await page.getByLabel('Show reviewed').check();
  await expect(byId(id)).toContainText('Reviewed');
  const before = await revealAudits(id);
  const calls = requests.filter((u) => u.endsWith('/admin_reveal_safety_phone')).length;
  await askAndConfirm(id);
  await expect(codePrompt()).toBeVisible();
  await page.getByRole('dialog', { name: 'Enter a new code' }).getByRole('button', { name: 'Cancel' }).click();
  await expect(page.locator('#cancel-notice')).toHaveText('Enter your code to continue.');
  expect(requests.filter((u) => u.endsWith('/admin_reveal_safety_phone')).length).toBe(calls);
  expect(await revealAudits(id)).toBe(before);
  await askAndConfirm(id);
  await expect(codePrompt()).toBeVisible();
  await fillCode(page, admin.secret);
  await expect(byId(id).locator('[data-revealed]')).toHaveText(NUMBER.unsafe);
  await expect(page.locator('#cancel-notice')).toBeHidden();
  expect(await revealAudits(id)).toBe(before + 1);
  // changing the filter drops it
  await page.getByLabel('Show reviewed').uncheck();
  await expect(byId(id)).toHaveCount(0);
  await expectNoNumber();
});

test('error states use stable messages and never raw server text; phone-like text in a title is hidden', async () => {
  test.setTimeout(180_000); // each fresh code can wait up to 30 s for the next TOTP step
  await db((c) => c.query("update public.jobs set title = 'E2E Cancel Kitchen call 98765 43210' where id = $1", [jobB]));
  await reload();
  await expect(rowOf('Chitra N.')).toContainText('E2E Cancel Kitchen call (number hidden)');
  expect(await page.locator('body').innerText()).not.toMatch(PHONES);

  const raw = { code: 'XX000', message: 'boom 9876543210 secret detail', hint: 'phone 9876543210' };
  const clean = async (): Promise<void> => expect(await page.locator('body').innerText()).not.toMatch(/9876543210|secret detail|boom/);
  const fail = (status: number, body: object) => async (r: import('@playwright/test').Route): Promise<void> => {
    if (r.request().method() === 'POST') await r.fulfill({ status, contentType: 'application/json', body: JSON.stringify(body) }); else await r.continue();
  };

  // refresh fails with rows on screen: the rows stay and the message is visible
  await page.route(LIST, fail(500, raw));
  await reload();
  await expect(page.locator('#cancel-notice')).toHaveText(/That did not work\. Nothing was changed\. Code: XX000\./);
  await expect(rowOf('Chitra N.')).toBeVisible();
  await clean();
  await shot('06-refresh-error');
  // first load fails: error panel, never an empty queue
  await page.getByRole('link', { name: 'Dashboard' }).click();
  await page.getByRole('link', { name: 'Cancel reasons' }).click();
  await expect(page.getByText('This page could not load. Nothing was changed.')).toBeVisible();
  await expect(page.getByText('No cancel reasons are waiting.')).toHaveCount(0);
  await clean();
  await shot('07-load-error');
  await page.unroute(LIST);
  await page.getByRole('button', { name: 'Try again' }).click();
  await expect(rowOf('Chitra N.')).toBeVisible();

  // mark failures: server error, no network, row already gone (the clock is past 5 minutes, so each asks for a code first)
  const mark = async (): Promise<void> => {
    await rowOf('Chitra N.').getByRole('button', { name: /^Mark reviewed/ }).click();
    await page.getByRole('button', { name: 'Yes, mark reviewed' }).click();
    await fillCode(page, admin.secret);
  };
  const dlg = page.getByRole('dialog', { name: 'Mark as reviewed' });
  await page.route(MARK, fail(500, raw));
  await mark();
  await expect(dlg).toContainText('That did not work. Nothing was changed. Code: XX000.');
  await clean();
  await page.keyboard.press('Escape');
  await page.unroute(MARK);
  await page.route(MARK, (r) => r.abort());
  await mark();
  await expect(dlg).toContainText('Could not reach the server.');
  await page.keyboard.press('Escape');
  await page.unroute(MARK);
  await page.route(MARK, fail(404, { code: 'PT404', message: 'NOT_FOUND' }));
  await mark();
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await expect(page.locator('#cancel-notice')).toContainText('That item no longer exists.');
  await page.unroute(MARK);
  expect(await reviewedAt(ids.transport!)).toBeNull();

  // empty queue
  await page.route(LIST, fail(200, { ok: true, items: [], next_cursor: null, unreviewed_flagged: 0 }));
  await reload();
  await expect(page.getByRole('heading', { name: 'No cancel reasons are waiting.' })).toBeVisible();
  await page.unroute(LIST);

  // dashboard: a failed count is said so, never shown as 0, and the tile does not disappear
  await page.route('**/rest/v1/rpc/admin_dashboard_counts', fail(500, raw));
  await page.getByRole('link', { name: 'Dashboard' }).click();
  const tile = page.getByRole('region', { name: 'Cancel reasons to review' });
  await expect(tile).toContainText('Could not load this count.');
  await expect(tile.locator('.big')).toHaveCount(0);
  await expect(page.getByRole('region', { name: 'Today' })).toContainText('Counts for today could not be loaded.');
  await clean();
  await page.unroute('**/rest/v1/rpc/admin_dashboard_counts');
});

test('adding and renaming a category ask for a fresh code, which the server now requires', async () => {
  test.setTimeout(180_000); // each fresh code can wait up to 30 s for the next TOTP step
  await page.getByRole('link', { name: 'Categories' }).click();
  await page.getByRole('button', { name: 'Add category' }).click();
  let dlg = page.getByRole('dialog', { name: 'Add category' });
  await dlg.getByLabel('Name shown to workers and employers').fill('E2E Plumbing');
  await dlg.getByLabel(/^Slug/).fill('zz_e2e_plumb');
  await dlg.getByRole('button', { name: 'Add category' }).click();
  await expect(codePrompt()).toBeVisible();
  await fillCode(page, admin.secret);
  await expect(page.locator('#live-status')).toHaveText('Added: E2E Plumbing.');
  await page.getByRole('button', { name: 'Rename E2E Plumbing' }).click();
  dlg = page.getByRole('dialog', { name: 'Rename E2E Plumbing' });
  await dlg.getByLabel('New name shown').fill('E2E Plumber');
  await dlg.getByRole('button', { name: 'Save name' }).click();
  await expect(codePrompt()).toBeVisible();
  await fillCode(page, admin.secret);
  await expect(page.locator('#live-status')).toHaveText('Renamed to E2E Plumber.');
  expect(await getCsp()).toEqual([]);
});

test('a moderator sees no link, no tile, no data and no reveal, and the server refuses one', async ({ browser }) => {
  const mod = await account(MODERATOR_EMAIL, { role: 'moderator', fresh: true });
  const p = await browser.newPage();
  const urls = recordRequests(p);
  await signInUi(p, mod);
  await expect(p.getByRole('region', { name: 'Today' })).toContainText('Jobs posted');
  await expect(p.getByRole('link', { name: 'Cancel reasons' })).toHaveCount(0);
  await expect(p.getByRole('region', { name: 'Cancel reasons to review' })).toHaveCount(0);
  await shot('08-moderator-dashboard', p);
  await p.goto('/#/cancel-reasons');
  await expect(p.getByText('Cancel reasons are for the admin role only.')).toBeVisible();
  await expect(p.locator('tbody tr')).toHaveCount(0);
  await expect(p.getByLabel('Show reviewed')).toHaveCount(0);
  await expect(p.getByRole('button', { name: /Show number/ })).toHaveCount(0);
  expect(urls.filter((u) => /admin_list_cancel_reasons|admin_mark_cancel|admin_reveal_safety/.test(u))).toEqual([]);
  // not only hidden: the server refuses this moderator's own fresh token
  const before = await revealAudits(ids.unsafe!);
  const direct = await fetch(`${K.url}/rest/v1/rpc/admin_reveal_safety_phone`, {
    method: 'POST', headers: { apikey: K.anon, authorization: `Bearer ${(mod as Account & { token: string }).token}`, 'content-type': 'application/json' },
    body: JSON.stringify({ p_cancel_reason_id: ids.unsafe }),
  });
  expect(direct.status).toBe(403);
  const answer = await direct.text();
  expect(answer).toContain('FORBIDDEN');
  expect(answer).not.toMatch(PHONES);
  expect(await revealAudits(ids.unsafe!)).toBe(before);
  await p.close();
});
