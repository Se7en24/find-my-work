// The compensation screen against the REAL local stack. Emergency claims are made through the same calls the app makes
// (cancel_job and unaccept_worker). The database is shared, so assertions look at this file's own rows and decide only those.
import { expect, test, type Page, type Route } from '@playwright/test';
import {
  ADMIN_EMAIL, K, MODERATOR_EMAIL, account, auditCount, auditDetails, callAs, cleanupAll, db, fillCode, makeEmployer, makeWorker, postHeldJob, recordRequests,
  setJobStart, signInUi, watchCsp, type Account, type Employer,
} from './fixtures';

declare const process: { env: Record<string, string | undefined> };
const DIR = process.env.SHOTS_DIR;
const H = 3_600_000;
const LIST = '**/rest/v1/rpc/admin_list_compensation_issues';
const RESOLVE = '**/rest/v1/rpc/admin_resolve_cancel_review';
const COUNTS = '**/rest/v1/rpc/admin_dashboard_counts';
const PHONES = /99999066\d\d|98765\s?43210/;

test.describe.configure({ mode: 'serial' });

let admin: Account;
let page: Page;
let shop: Employer, cafe: Employer;
let getCsp: () => Promise<string[]>;
let requests: string[];
const jobs: Record<'whole' | 'removed' | 'noMoney' | 'auto', string> = { whole: '', removed: '', noMoney: '', auto: '' };
const ids: Record<'whole' | 'removed' | 'noMoney' | 'auto', string> = { whole: '', removed: '', noMoney: '', auto: '' };
const madeIncidents: string[] = [];

const shot = async (name: string): Promise<void> => { if (DIR) await page.screenshot({ path: `${DIR}/${name}.png`, fullPage: true }); };
const byId = (id: string) => page.locator(`tbody tr[data-id="${id}"]`);
/** Refresh and wait for THIS read: a background re-read after a decision must not stand in for it. */
async function reload(): Promise<void> {
  const refresh = page.getByRole('button', { name: 'Refresh', exact: true }); // reads "Refreshing" while a read is running
  await expect(refresh).toBeEnabled();
  const answered = page.waitForResponse((r) => r.url().endsWith('/admin_list_compensation_issues') && r.request().method() === 'POST');
  await refresh.click();
  await answered;
  await expect(refresh).toBeEnabled();
}
const codePrompt = () => page.getByRole('heading', { name: 'Enter a new code' });
const resolveCalls = (): number => requests.filter((u) => u.endsWith('/admin_resolve_cancel_review')).length;
const one = <T>(sql: string, args: unknown[] = []): Promise<T> => db(async (c) => (await c.query(sql, args)).rows[0] as T);
const reviewStatus = async (id: string): Promise<string> => (await one<{ s: string }>('select review_status s from app_private.employer_incidents where id = $1', [id])).s;
const recordStates = (jobId: string): Promise<string[]> => db(async (c) => (await c.query('select status::text s from public.compensation_records where job_id = $1 order by 1', [jobId])).rows.map((r: { s: string }) => r.s));
const pending = async (): Promise<number> => Number((await one<{ n: string }>("select count(*) n from app_private.employer_incidents where review_status = 'pending' and emergency_claimed")).n);
const fail = (status: number, body: object) => async (r: Route): Promise<void> => {
  if (r.request().method() === 'POST') await r.fulfill({ status, contentType: 'application/json', body: JSON.stringify(body) }); else await r.continue();
};

async function openDecide(id: string, choice: 'Money is owed' | 'Nothing is owed') {
  await byId(id).getByRole('button', { name: new RegExp(`^${choice}:`) }).click();
  return page.getByRole('dialog', { name: `Decide: ${choice.toLowerCase()}` });
}

/** A job that starts in 30 hours, cleared by hand, then moved to `startInMs` after the workers are confirmed. */
async function bookedJob(e: Employer, title: string, workers: Array<[string, string]>): Promise<{ jobId: string; apps: string[] }> {
  const jobId = await postHeldJob(e, { title, startInMs: 30 * H });
  await db((c) => c.query("update public.jobs set moderation_status = 'clear' where id = $1", [jobId]));
  const apps: string[] = [];
  for (const [phone, name] of workers) {
    const w = await makeWorker(phone, name);
    const a = await callAs(w.token, 'apply_to_job', { p_job_id: jobId });
    await callAs(e.token, 'decide_application', { p_application_id: a.application_id, p_decision: 'accept' });
    apps.push(a.application_id);
  }
  return { jobId, apps };
}

const incidentOf = async (jobId: string): Promise<string> => (await one<{ id: string }>('select id from app_private.employer_incidents where job_id = $1', [jobId])).id;

test.beforeAll(async ({ browser }) => {
  test.setTimeout(240_000);
  admin = await account(ADMIN_EMAIL);
  await cleanupAll();
  // two employers: one is allowed only two emergency claims in 90 days
  shop = await makeEmployer('919999906601', 'E2E Money Shop');
  cafe = await makeEmployer('919999906602', 'E2E Money Cafe');
  const whole = await bookedJob(shop, 'E2E Money Wedding', [['919999906603', 'Anita Kumar'], ['919999906604', 'Biju Thomas']]);
  const removed = await bookedJob(shop, 'E2E Money Kitchen', [['919999906605', 'Chitra Nair']]);
  const noMoney = await bookedJob(cafe, 'E2E Money Counter', [['919999906606', 'Deepa Pillai']]);
  const auto = await bookedJob(cafe, 'E2E Money Loading', [['919999906607', 'Faisal Rahman']]);
  jobs.whole = whole.jobId; jobs.removed = removed.jobId; jobs.noMoney = noMoney.jobId; jobs.auto = auto.jobId;

  // under 8 hours: 25 percent of Rs 800. 12 hours: late, but no money.
  await setJobStart(jobs.whole, 5 * H);
  await setJobStart(jobs.removed, 6 * H);
  await setJobStart(jobs.noMoney, 12 * H);
  await setJobStart(jobs.auto, 7 * H);
  await callAs(cafe.token, 'cancel_job', { p_job_id: jobs.auto, p_reason_code: 'no_longer_needed' });
  await callAs(shop.token, 'unaccept_worker', { p_application_id: removed.apps[0], p_reason: 'emergency' });
  await callAs(shop.token, 'cancel_job', { p_job_id: jobs.whole, p_reason_code: 'emergency' });
  await callAs(cafe.token, 'cancel_job', { p_job_id: jobs.noMoney, p_reason_code: 'emergency' });
  for (const k of ['whole', 'removed', 'noMoney'] as const) ids[k] = await incidentOf(jobs[k]);
  // what the nightly job does after 7 days
  ids.auto = (await one<{ id: string }>("update public.compensation_records set status = 'received', auto_settled = true, settled_at = now() where job_id = $1 returning id", [jobs.auto])).id;
  madeIncidents.push(ids.whole, ids.removed, ids.noMoney, await incidentOf(jobs.auto));

  page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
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
    await c.query("delete from app_private.audit_log where action = 'resolve_cancel_review' and target_id = any($1)", [madeIncidents]);
    await c.query('delete from app_private.employer_incidents where id = any($1::uuid[])', [madeIncidents]);
    await c.query('commit');
  });
  await cleanupAll();
});

test('admin sees the nav link, the dashboard count and both lists with exact amounts and no phone number', async () => {
  const tile = page.getByRole('region', { name: 'Compensation reviews to decide' });
  await expect(tile.locator('.big')).toHaveText(String(await pending()));
  await expect(tile).toContainText('Needs a decision');
  await shot('01-dashboard-count');
  await tile.getByRole('button', { name: 'Open queue: Compensation reviews to decide' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Compensation' })).toBeVisible();
  await expect(page.getByRole('link', { name: 'Compensation' })).toHaveAttribute('aria-current', 'page');

  const waiting = page.getByRole('region', { name: 'Waiting for your decision' }).first();
  await expect(waiting.locator('thead th')).toHaveText(['When (IST)', 'What happened', 'Before start', 'Job', 'Employer', 'Worker', 'Amount', 'Decision']);
  const whole = byId(ids.whole);
  for (const t of ['Cancelled the whole job', 'medical or family emergency', 'E2E Money Wedding', 'E2E Money Shop', '2 workers', 'Rs 200 each, Rs 400 in total']) await expect(whole).toContainText(t);
  await expect(whole).toContainText(/(4\.9|5) hours/);
  const removed = byId(ids.removed);
  for (const t of ['Removed a confirmed worker', 'E2E Money Kitchen', 'Chitra N.', 'Rs 200']) await expect(removed).toContainText(t);
  const noMoney = byId(ids.noMoney);
  for (const t of ['E2E Money Cafe', 'No money record', 'No money in this case']) await expect(noMoney).toContainText(t);

  const auto = byId(ids.auto);
  for (const t of ['E2E Money Loading', 'E2E Money Cafe', 'Faisal R.', 'Rs 200']) await expect(auto).toContainText(t);
  await expect(page.getByRole('region', { name: 'Closed automatically' }).first().locator(`tr[data-id="${ids.auto}"]`)).toHaveCount(1);
  await expect(auto.getByRole('button')).toHaveCount(0);

  const text = await page.locator('main').innerText();
  expect(text).not.toMatch(PHONES);
  expect(text).not.toMatch(/Kumar|Thomas|Nair|Pillai|Rahman/);
  await expect(page.getByRole('button', { name: /number|phone|reveal/i })).toHaveCount(0);
  await shot('02-list');
});

test('nothing is owed: a server REAUTH_REQUIRED asks for a code and retries once', async () => {
  test.setTimeout(180_000);
  let calls = 0;
  await page.route(RESOLVE, (r) => {
    if (r.request().method() !== 'POST') return r.continue();
    calls += 1;
    // the exact answer of a server that finds the code too old (ADMIN_RUNBOOK section 7)
    return calls === 1 ? r.fulfill({ status: 403, contentType: 'application/json', body: JSON.stringify({ code: 'PT403', message: 'REAUTH_REQUIRED', hint: 'reauth' }) }) : r.continue();
  });
  const dlg = await openDecide(ids.removed, 'Nothing is owed');
  await expect(dlg).toContainText('The workers get no message about this.');
  await shot('03-confirm');
  await dlg.getByRole('button', { name: 'Yes, nothing is owed' }).click();
  await expect(codePrompt()).toBeVisible();
  await fillCode(page, admin.secret);
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await expect(page.locator('#live-status')).toHaveText('Decided: nothing is owed.');
  await expect(byId(ids.removed)).toHaveCount(0);
  expect(calls).toBe(2);
  expect(await recordStates(jobs.removed)).toEqual(['void']);
  expect(await auditCount('resolve_cancel_review', ids.removed)).toBe(1);
  await page.unroute(RESOLVE);
});

test('failures use fixed messages; a review decided elsewhere is reported and the list is read again', async () => {
  test.setTimeout(180_000);
  const id = ids.noMoney;
  const raw = { code: 'XX000', message: 'boom 9876543210 secret detail', hint: 'phone 9876543210' };
  const clean = async (): Promise<void> => expect(await page.locator('body').innerText()).not.toMatch(/9876543210|secret detail|boom/);
  // the code entered in the last test is still fresh, so none is asked for
  await page.route(RESOLVE, fail(500, raw));
  let dlg = await openDecide(id, 'Money is owed');
  await expect(dlg).toContainText('There is no money record for this case, so nothing becomes owed.');
  await dlg.getByRole('button', { name: 'Yes, money is owed' }).click();
  await expect(dlg).toContainText('That did not work. Nothing was changed. Code: XX000.');
  await clean();
  await page.unroute(RESOLVE);
  await page.route(RESOLVE, (r) => r.abort());
  await dlg.getByRole('button', { name: 'Yes, money is owed' }).click();
  await expect(dlg).toContainText('Could not reach the server.');
  await page.keyboard.press('Escape');
  await page.unroute(RESOLVE);
  expect(await reviewStatus(id)).toBe('pending');

  // decided the other way by someone else while the page was open (real server answer)
  await db((c) => c.query("update app_private.employer_incidents set review_status = 'waived' where id = $1", [id]));
  dlg = await openDecide(id, 'Money is owed');
  await dlg.getByRole('button', { name: 'Yes, money is owed' }).click();
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await expect(page.locator('#comp-notice')).toHaveText('This review was already decided the other way. Nothing changed.');
  await expect(byId(id)).toHaveCount(0);
  expect(await auditCount('resolve_cancel_review', id)).toBe(0);

  // decided the same way by someone else (real server answer: changed false)
  await db((c) => c.query("update app_private.employer_incidents set review_status = 'pending' where id = $1", [id]));
  await reload();
  await expect(byId(id)).toBeVisible();
  await db((c) => c.query("update app_private.employer_incidents set review_status = 'upheld' where id = $1", [id]));
  dlg = await openDecide(id, 'Money is owed');
  await dlg.getByRole('button', { name: 'Yes, money is owed' }).click();
  await expect(page.locator('#live-status')).toHaveText('Already decided this way. Nothing changed.');
  await expect(byId(id)).toHaveCount(0);

  // gone (real server answer: NOT_FOUND)
  await db((c) => c.query("update app_private.employer_incidents set review_status = 'pending' where id = $1", [id]));
  await reload();
  await expect(byId(id)).toBeVisible();
  await db((c) => c.query('update app_private.employer_incidents set emergency_claimed = false where id = $1', [id]));
  dlg = await openDecide(id, 'Nothing is owed');
  await dlg.getByRole('button', { name: 'Yes, nothing is owed' }).click();
  await expect(page.locator('#comp-notice')).toHaveText('That item no longer exists. The latest list is shown.');
  await expect(byId(id)).toHaveCount(0);
});

test('money is owed: confirm first; a code older than 5 minutes is asked for; cancelling records nothing', async () => {
  test.setTimeout(180_000); // each fresh code can wait up to 30 s for the next TOTP step
  await page.clock.fastForward('06:00');
  const before = resolveCalls();
  let dlg = await openDecide(ids.whole, 'Money is owed');
  await expect(dlg).toContainText('The employer owes Rs 400 to 2 workers.');
  await expect(dlg).toContainText('cannot be changed afterwards');
  await dlg.getByRole('button', { name: 'Cancel' }).click();
  expect(resolveCalls()).toBe(before);

  dlg = await openDecide(ids.whole, 'Money is owed');
  await dlg.getByRole('button', { name: 'Yes, money is owed' }).click();
  await expect(codePrompt()).toBeVisible();
  await page.getByRole('dialog', { name: 'Enter a new code' }).getByRole('button', { name: 'Cancel' }).click();
  await expect(dlg.getByText('Enter your code to continue.')).toBeVisible();
  expect(resolveCalls()).toBe(before);
  expect(await reviewStatus(ids.whole)).toBe('pending');
  expect(await recordStates(jobs.whole)).toEqual(['flagged_review', 'flagged_review']);

  await dlg.getByRole('button', { name: 'Yes, money is owed' }).click();
  await fillCode(page, admin.secret);
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await expect(page.locator('#live-status')).toHaveText('Decided: money is owed.');
  await expect(byId(ids.whole)).toHaveCount(0);
  expect(await reviewStatus(ids.whole)).toBe('upheld');
  expect(await recordStates(jobs.whole)).toEqual(['owed', 'owed']);
  expect(await auditDetails('resolve_cancel_review', ids.whole)).toEqual([{ outcome: 'upheld' }]);
});

test('load errors, the empty state and a failed dashboard count', async () => {
  const raw = { code: 'XX000', message: 'boom 9876543210 secret detail' };
  const clean = async (): Promise<void> => expect(await page.locator('body').innerText()).not.toMatch(/9876543210|secret detail|boom/);
  await page.route(LIST, fail(500, raw));
  await reload();
  await expect(page.locator('#comp-notice')).toHaveText('That did not work. Nothing was changed. Code: XX000.');
  await expect(byId(ids.auto)).toBeVisible(); // rows stay
  await clean();
  await page.getByRole('link', { name: 'Dashboard' }).click();
  await page.getByRole('link', { name: 'Compensation' }).click();
  await expect(page.getByText('This page could not load. Nothing was changed.')).toBeVisible();
  await expect(page.getByText('No reviews are waiting.')).toHaveCount(0);
  await clean();
  await page.unroute(LIST);
  await page.getByRole('button', { name: 'Try again' }).click();
  await expect(byId(ids.auto)).toBeVisible();

  await page.route(LIST, fail(200, { ok: true, items: [], next_cursor: null, reviews_waiting: 0 }));
  await reload();
  await expect(page.getByRole('heading', { name: 'No reviews are waiting.' })).toBeVisible();
  await expect(page.getByText('No records were closed automatically in the last 60 days.')).toBeVisible();
  await page.unroute(LIST);

  await page.route(COUNTS, fail(500, raw));
  await page.getByRole('link', { name: 'Dashboard' }).click();
  const tile = page.getByRole('region', { name: 'Compensation reviews to decide' });
  await expect(tile).toContainText('Could not load this count.');
  await expect(tile.locator('.big')).toHaveCount(0);
  await clean();
  await page.unroute(COUNTS);
});

test('paging passes the opaque cursor back and keeps every row once', async () => {
  const added: string[] = await db(async (c) => (await c.query(
    `insert into app_private.employer_incidents(employer_id, job_id, kind, hours_before, tier, emergency_claimed, review_status, created_at)
     select $1, $2, 'job_cancel', 12, 1, true, 'pending', now() - make_interval(secs => g) from generate_series(1, 55) g returning id`, [cafe.id, jobs.noMoney])).rows.map((r: { id: string }) => r.id));
  madeIncidents.push(...added);
  const bodies: Array<{ p_cursor: string | null }> = [];
  const cursors: Array<string | null> = [];
  page.on('request', (r) => { if (r.url().endsWith('/admin_list_compensation_issues') && r.method() === 'POST') bodies.push(r.postDataJSON()); });
  page.on('response', (r) => { if (r.url().endsWith('/admin_list_compensation_issues') && r.request().method() === 'POST') void r.json().then((j) => cursors.push(j.next_cursor)); });
  await page.getByRole('link', { name: 'Compensation' }).click();
  await expect(page.locator('tbody tr')).toHaveCount(50);
  await page.locator('#comp-more').click();
  await expect.poll(() => page.locator('tbody tr').count()).toBeGreaterThan(55);
  expect(cursors[0]).toBeTruthy();
  expect(bodies.at(-1)?.p_cursor).toBe(cursors[0]);
  const shown = await page.locator('tbody tr').evaluateAll((t) => t.map((x) => x.getAttribute('data-id')));
  expect(new Set(shown).size).toBe(shown.length);
  await db((c) => c.query('delete from app_private.employer_incidents where id = any($1::uuid[])', [added]));
  await reload();
  await expect.poll(() => page.locator('tbody tr').count()).toBeLessThan(50);
});

test('the audit log words the decision and the category actions', async () => {
  await page.getByRole('link', { name: 'Audit log' }).click();
  const entry = page.locator('tbody tr', { hasText: 'Decided emergency review' }).filter({ hasText: `review ...${ids.whole.slice(-4)}` });
  await expect(entry).toContainText('Decision: money is owed');
  const options = await page.getByLabel('Action').locator('option').allInnerTexts();
  for (const a of ['Decided emergency review', 'Added category', 'Renamed category', 'Showed or hid category', 'Changed category order']) expect(options).toContain(a);
  const actions = await page.locator('tbody tr td:nth-child(3)').allInnerTexts();
  expect(actions.filter((a) => /^[a-z]+(_[a-z]+)+/.test(a))).toEqual([]);
  await shot('04-audit');
  expect(await getCsp()).toEqual([]);
});

test('a moderator sees no link, no count and no data, and the server refuses both functions', async ({ browser }) => {
  const mod = await account(MODERATOR_EMAIL, { role: 'moderator', fresh: true });
  const p = await browser.newPage();
  const urls = recordRequests(p);
  await signInUi(p, mod);
  await expect(p.getByRole('region', { name: 'Today' })).toContainText('Jobs posted');
  await expect(p.getByRole('link', { name: 'Compensation' })).toHaveCount(0);
  await expect(p.getByRole('region', { name: 'Compensation reviews to decide' })).toHaveCount(0);
  await p.goto('/#/compensation');
  await expect(p.getByText('Compensation is for the admin role only.')).toBeVisible();
  await expect(p.locator('tbody tr')).toHaveCount(0);
  expect(urls.filter((u) => /admin_list_compensation|admin_resolve_cancel/.test(u))).toEqual([]);
  const token = (mod as Account & { token: string }).token;
  for (const [fn, args] of [['admin_list_compensation_issues', {}], ['admin_resolve_cancel_review', { p_incident_id: ids.whole, p_outcome: 'waived' }]] as const) {
    const r = await fetch(`${K.url}/rest/v1/rpc/${fn}`, { method: 'POST', headers: { apikey: K.anon, authorization: `Bearer ${token}`, 'content-type': 'application/json' }, body: JSON.stringify(args) });
    expect(r.status).toBe(403);
    expect(await r.text()).toContain('FORBIDDEN');
  }
  expect(await reviewStatus(ids.whole)).toBe('upheld');
  await p.close();
});
