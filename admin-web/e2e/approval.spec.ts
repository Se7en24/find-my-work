// The employer approval gate (D30) on the admin site, against the REAL local stack with the gate ON. Employers sign up, edit and post
// through the same calls the app makes. The database is shared, so assertions look at this file's own employers only.
import { expect, test, type Page, type Route } from '@playwright/test';
import {
  ADMIN_EMAIL, MODERATOR_EMAIL, account, approvalOf, approveEmployer, auditCount, auditDetails, callAs, cleanupAll, db, fillCode, jobState,
  makeEmployer, makeWorker, postHeldJob, recordRequests, signInUi, storageDump, watchCsp, type Account, type Employer,
} from './fixtures';

declare const process: { env: Record<string, string | undefined> };
const DIR = process.env.SHOTS_DIR;
const H = 3_600_000;
const REVIEW = '**/rest/v1/rpc/admin_get_employer_review';
const APPROVE = '**/rest/v1/rpc/admin_approve_employer';
const PHONES = /99999067\d\d|98765\s?43210/;

test.describe.configure({ mode: 'serial' });

let admin: Account;
let page: Page;
let bakery: Employer, home: Employer, caterer: Employer, holder: Employer;
let heldJob = '', catererJob = '';
let getCsp: () => Promise<string[]>;
let requests: string[];

const shot = async (name: string, fullPage = true): Promise<void> => { if (DIR) await page.screenshot({ path: `${DIR}/${name}.png`, fullPage }); };
const rowOf = (name: string) => page.locator('tbody tr', { hasText: name });
const notice = () => page.locator('#review-notice');
const views = (id: string): Promise<number> => auditCount('view_employer_review', id);
const requestsTo = (fn: string): number => requests.filter((u) => u.endsWith('/' + fn)).length;
const one = <T>(sql: string, args: unknown[] = []): Promise<T> => db(async (c) => (await c.query(sql, args)).rows[0] as T);
const fail = (status: number, body: object) => async (r: Route): Promise<void> => {
  if (r.request().method() === 'POST') await r.fulfill({ status, contentType: 'application/json', body: JSON.stringify(body) }); else await r.continue();
};
const edit = (e: Employer, o: { name?: string; type?: string; address?: string; lat?: number }): Promise<unknown> => callAs(e.token, 'upsert_employer_profile', {
  p_business_name: o.name ?? e.name, p_business_type: o.type ?? 'shop', p_address_text: o.address ?? 'Market Road', p_lat: o.lat ?? 9.595, p_lng: 76.53, p_area_id: null,
});

async function openQueue(): Promise<void> {
  await page.getByRole('link', { name: /Employers to approve/ }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Employers to approve' })).toBeVisible();
}
async function openEmployer(name: string): Promise<void> {
  await openQueue();
  await page.getByRole('button', { name: `Open ${name}`, exact: true }).click();
  await expect(page.locator('.page-head .summary')).toHaveText(name);
}
async function tickAll(): Promise<void> {
  for (const box of await page.getByRole('region', { name: 'On the call' }).getByRole('checkbox').all()) await box.check();
}

/** Limits are per admin and survive between runs: only this admin's two counters are cleared. */
const clearLimits = (): Promise<unknown> => db((c) => c.query("delete from app_private.rate_events where user_id = $1 and action in ('admin_reveal_phone', 'admin_employer_review', 'admin_log_call')", [admin.id]));

test.beforeAll(async ({ browser }) => {
  test.setTimeout(180_000);
  admin = await account(ADMIN_EMAIL);
  await cleanupAll();
  await clearLimits();
  bakery = await makeEmployer('919999906701', 'E2E Approval Bakery');
  home = await makeEmployer('919999906702', 'E2E Approval Home');
  await edit(home, { type: 'household', address: 'Blue gate house' });
  // approved, with one live job and one confirmed worker, then they change name, address and pin
  caterer = await makeEmployer('919999906703', 'E2E Approval Caterer');
  catererJob = await postHeldJob(caterer, { title: 'E2E Approval Serving', startInMs: 40 * H });
  await db((c) => c.query("update public.jobs set moderation_status = 'clear' where id = $1", [catererJob]));
  const w = await makeWorker('919999906704', 'Gita Varma');
  const a = await callAs(w.token, 'apply_to_job', { p_job_id: catererJob });
  await callAs(caterer.token, 'decide_application', { p_application_id: a.application_id, p_decision: 'accept' });
  await edit(caterer, { name: 'E2E Approval Caterers New', address: 'Temple Road', lat: 9.605 });
  // a held job whose employer is not approved
  holder = await makeEmployer('919999906705', 'E2E Approval Holder');
  heldJob = await postHeldJob(holder, { title: 'E2E Approval Held Job', startInMs: 50 * H });
  await db((c) => c.query("update app_private.employer_approval set state = 'waiting', decided_at = null where user_id = $1", [holder.id]));
  // the bakery has waited well past one working day
  await db((c) => c.query("update app_private.employer_approval set submitted_at = now() - interval '5 days' where user_id = $1", [bakery.id]));

  const context = await browser.newContext({ viewport: { width: 1280, height: 900 }, permissions: ['clipboard-write'] });
  page = await context.newPage();
  getCsp = await watchCsp(page);
  requests = recordRequests(page);
  await page.clock.install();
  await signInUi(page, admin);
});

test.afterAll(async () => {
  await page?.context().close();
  await clearLimits();
  await cleanupAll();
});

test('dashboard counts and the queue: new and changed together, late in words, filters, no phone or address', async () => {
  const n = await one<{ waiting: number; late: number }>(
    'select count(*)::int waiting, (count(*) filter (where now() > app_private.approval_due_at(signed_up_at)))::int late from app_private.waiting_employers()');
  const tile = page.getByRole('region', { name: 'Employers to approve' });
  await expect(tile.locator('.big')).toHaveText(String(n.waiting));
  await expect(tile).toContainText(`${n.late} late`);
  await shot('01-dashboard');

  await openQueue();
  await expect(page.locator('thead th')).toHaveText(['Name', 'Type', 'Area', 'Request', 'Waiting', 'Call by (IST)', 'Calls', 'Actions']);
  await expect(rowOf('E2E Approval Bakery')).toContainText('New');
  await expect(rowOf('E2E Approval Bakery').locator('.chip-danger')).toHaveText('Late');
  await expect(rowOf('E2E Approval Home')).toContainText('Household');
  await expect(rowOf('E2E Approval Home').getByText('Late')).toHaveCount(0);
  await expect(rowOf('E2E Approval Caterer')).toContainText('Change');
  await expect(rowOf('E2E Approval Caterer')).toContainText('Wants: E2E Approval Caterers New');
  const names = await page.locator('tbody th .strong').allInnerTexts();
  expect(names.indexOf('E2E Approval Bakery')).toBeLessThan(names.indexOf('E2E Approval Home')); // longest waiting first
  const text = await page.locator('main').innerText();
  expect(text).not.toMatch(PHONES);
  expect(text).not.toMatch(/Market Road|Temple Road|Blue gate/);
  await shot('02-queue');

  const filter = page.getByLabel('Show');
  await filter.selectOption('new');
  await expect(rowOf('E2E Approval Caterer')).toHaveCount(0);
  await expect(rowOf('E2E Approval Bakery')).toBeVisible();
  await filter.selectOption('changed');
  await expect(rowOf('E2E Approval Caterer')).toBeVisible();
  await expect(rowOf('E2E Approval Bakery')).toHaveCount(0);
  await filter.selectOption('rejected');
  await expect(page.getByText(/E2E Approval/)).toHaveCount(0);
  await filter.selectOption('');
  await expect(rowOf('E2E Approval Bakery')).toBeVisible();
});

test('approval page: details, copyable pin, one recorded view and no re-read on a timer', async () => {
  const before = await views(bakery.id);
  await openEmployer('E2E Approval Bakery');
  const details = page.getByRole('region', { name: 'Details' });
  for (const t of ['E2E Approval Bakery', 'Shop', 'Market Road', '9.595000, 76.530000', '+91 99xxx xx701']) await expect(details).toContainText(t);
  expect(await views(bakery.id)).toBe(before + 1);
  expect(await auditDetails('view_employer_review', bakery.id)).toContainEqual({ state: 'waiting' });
  await details.getByRole('button', { name: 'Copy approved place' }).click();
  await expect(page.locator('#live-status')).toHaveText('Place copied. Paste it into a map.');
  await expect(page.locator('main a[href^="http"]')).toHaveCount(0);
  await expect(page.locator('main input[type=file], main img')).toHaveCount(0); // no documents
  await expect(page.getByRole('region', { name: 'On the call' })).toContainText('Do not ask for ID, Aadhaar or photos.');
  const reads = requestsTo('admin_get_employer_review');
  await page.clock.fastForward('02:00');
  expect(requestsTo('admin_get_employer_review')).toBe(reads);
  const stored = await storageDump(page);
  expect(stored.local + stored.session + page.url() + (await page.title())).not.toMatch(/Market Road|9\.595000, 76\.53/);
});

test('could not reach: each try is recorded and the request stays', async () => {
  const reads = requestsTo('admin_get_employer_review');
  for (let i = 1; i <= 3; i++) {
    await page.locator('#call-missed').click();
    await expect(notice()).toHaveText(`Recorded: no answer. ${i === 1 ? '1 try' : `${i} tries`} so far.`);
  }
  await expect(page.getByText('Three tries are recorded. Send one WhatsApp or SMS by hand. Do not reject for this.')).toBeVisible();
  await expect(page.getByRole('region', { name: 'History' })).toContainText('Called, no answer');
  expect(await auditCount('call_attempt', bakery.id)).toBe(3);
  expect(requestsTo('admin_get_employer_review')).toBe(reads);
  expect((await approvalOf(bakery.id)).state).toBe('waiting');
  await openQueue();
  await page.getByLabel('Show').selectOption('no_answer');
  await expect(rowOf('E2E Approval Bakery')).toContainText('3 tries, no answer');
  await expect(rowOf('E2E Approval Home')).toHaveCount(0);
  await page.getByLabel('Show').selectOption('');
});

test('approve needs all three ticks, then the employer can post and leaves the queue', async () => {
  await openEmployer('E2E Approval Bakery');
  const approve = page.locator('#approve-employer');
  const boxes = page.getByRole('region', { name: 'On the call' }).getByRole('checkbox');
  await expect(approve).toBeDisabled();
  await boxes.nth(0).check();
  await boxes.nth(1).check();
  await expect(approve).toBeDisabled();
  await boxes.nth(2).check();
  await expect(approve).toBeEnabled();
  await shot('03-approval-page');
  await approve.click();
  let dlg = page.getByRole('dialog', { name: 'Approve E2E Approval Bakery' });
  await expect(dlg).toContainText('This is not "met in person"');
  await dlg.getByRole('button', { name: 'Cancel' }).click();
  expect(requestsTo('admin_approve_employer')).toBe(0);

  await page.route(APPROVE, fail(500, { code: 'XX000', message: 'boom 9876543210 secret detail' }));
  await approve.click();
  dlg = page.getByRole('dialog', { name: 'Approve E2E Approval Bakery' });
  await dlg.getByRole('button', { name: 'Yes, approve' }).click();
  await expect(dlg).toContainText('That did not work. Nothing was changed. Code: XX000.');
  expect(await page.locator('body').innerText()).not.toMatch(/secret detail|boom|9876543210/);
  await page.unroute(APPROVE);

  await dlg.getByRole('button', { name: 'Yes, approve' }).click();
  await expect(notice()).toHaveText('Approved. Tell them to open the app and pull down.');
  await expect(page.getByRole('region', { name: 'Approved', exact: true })).toBeVisible();
  await expect(page.getByRole('region', { name: 'On the call' })).toHaveCount(0);
  expect((await approvalOf(bakery.id)).state).toBe('approved');
  expect(await auditDetails('approve_employer', bakery.id)).toEqual([{ kind: 'new', note_present: false }]);
  const posted = await callAs(bakery.token, 'post_job', {
    p_job: { title: 'E2E Approval Counter', description: 'Help at the counter.', category_slug: 'catering_waiter', pay_type: 'per_day', pay_min_inr: 800, start_at: new Date(Date.now() + 30 * H).toISOString(),
      end_at: new Date(Date.now() + 34 * H).toISOString(), site_kind: 'business_premises', needed_count: 1, use_profile_place: true },
    p_client_request_id: crypto.randomUUID(),
  });
  expect(posted.moderation).toBe('clear');
  await openQueue();
  await expect(rowOf('E2E Approval Home')).toBeVisible();
  await expect(rowOf('E2E Approval Bakery')).toHaveCount(0);
});

test('details changed while looking: nothing is decided, the new ones are shown; then not approved with the household wording', async () => {
  await openEmployer('E2E Approval Home');
  await expect(page.getByRole('region', { name: 'On the call' })).toContainText('The home is near the pin (ask for a landmark)');
  await tickAll();
  await edit(home, { type: 'household', address: 'Green gate house' });
  await page.locator('#approve-employer').click();
  await page.getByRole('button', { name: 'Yes, approve' }).click();
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await expect(notice()).toHaveText('They changed their details while you were looking. The latest version is shown. Check again before you decide.');
  await expect(page.getByRole('region', { name: 'Details' })).toContainText('Green gate house');
  await expect(page.locator('#approve-employer')).toBeDisabled(); // the ticks are cleared
  expect((await approvalOf(home.id)).state).toBe('waiting');

  await page.locator('#reject-employer').click();
  const dlg = page.getByRole('dialog', { name: 'Do not approve E2E Approval Home' });
  await dlg.getByLabel('Reason (required)').selectOption('cannot_confirm_business');
  await expect(dlg.locator('#reject-preview')).toHaveText('They will read: "We could not confirm your home. Check your details."');
  await expect(dlg.getByText('With this reason they cannot send it again.')).toBeHidden();
  await shot('04-not-approved', false);
  await dlg.getByLabel('Reason (required)').selectOption('unsuitable_business');
  await expect(dlg.getByText('With this reason they cannot send it again.')).toBeVisible();
  await dlg.getByLabel('Reason (required)').selectOption('cannot_confirm_business');
  await dlg.getByLabel(/Private note/).fill('call 9876543210');
  await dlg.getByRole('button', { name: 'Do not approve' }).click();
  await expect(dlg.getByText('Remove the phone number from the note.')).toBeVisible();
  await dlg.getByLabel(/Private note/).fill('');
  await dlg.getByRole('button', { name: 'Do not approve' }).click();
  await expect(notice()).toHaveText('Not approved. Tell them to open the app and pull down.');
  expect(await approvalOf(home.id)).toMatchObject({ state: 'rejected', reason_code: 'cannot_confirm_business' });
  await expect(page.locator('#reject-employer')).toHaveCount(0);
  await expect(page.locator('#call-missed')).toHaveCount(0);
});

test('re-check: what changed with the distance, reveal for the change, approve publishes the new details', async () => {
  await openEmployer('E2E Approval Caterer');
  const table = page.getByRole('region', { name: 'What changed' }).locator('table');
  await expect(table.locator('thead th')).toHaveText(['Field', 'Approved before', 'New']);
  const field = (key: string) => table.locator(`tr[data-field="${key}"]`);
  await expect(field('name')).toContainText('E2E Approval Caterers New');
  await expect(field('name')).toContainText('Changed');
  await expect(field('address')).toContainText('Market Road');
  await expect(field('address')).toContainText('Temple Road');
  await expect(field('business_type')).not.toContainText('Changed');
  await expect(field('place')).toContainText('9.605000, 76.530000');
  await expect(field('place')).toContainText(/Moved 1\.1 km/);
  await expect(page.getByRole('region', { name: 'Hiring' })).toContainText('1 live job, 1 confirmed worker.');
  await shot('05-what-changed');

  const phone = page.locator('#phone-cell');
  await phone.getByRole('button', { name: /^Reveal number for/ }).click();
  await phone.getByRole('button', { name: /Show number/ }).click();
  await expect(phone.locator('[data-revealed]')).toContainText('9999906703');
  expect(await auditDetails('reveal_phone', caterer.id)).toEqual([{ purpose: 'recheck' }]);

  await tickAll();
  await expect(page.locator('[data-revealed]')).toHaveCount(1);
  await page.locator('#approve-employer').click();
  await expect(page.locator('[data-revealed]')).toHaveCount(0); // a dialog drops the number
  const dlg = page.getByRole('dialog');
  await expect(dlg).toContainText('The new details replace the approved ones');
  await dlg.getByRole('button', { name: 'Yes, approve' }).click();
  await expect(notice()).toHaveText('Approved. Tell them to open the app and pull down.');
  await expect(page.getByRole('region', { name: 'What changed' })).toHaveCount(0);
  await expect(page.getByRole('region', { name: 'Details' })).toContainText('Temple Road');
  expect((await one<{ n: string }>('select business_name n from public.employer_profiles where user_id = $1', [caterer.id])).n).toBe('E2E Approval Caterers New');
  expect(await auditDetails('approve_employer', caterer.id)).toEqual([{ kind: 'change', note_present: false }]);
});

test('approved employer: a call needs a reason; pause stops new posts and lifting it restores them', async () => {
  const phone = page.locator('#phone-cell');
  await expect(phone.getByRole('button', { name: /Reveal number/ })).toHaveCount(0);
  await expect(phone).toContainText('Choose a reason, then the number can be shown.');
  await phone.getByLabel('Why do you need to call? (required)').selectOption('payment');
  await phone.getByRole('button', { name: /^Reveal number for/ }).click();
  await phone.getByRole('button', { name: /Show number/ }).click();
  await expect(phone.locator('[data-revealed]')).toContainText('9999906703');
  expect(await auditDetails('reveal_phone', caterer.id)).toContainEqual({ purpose: 'follow_up', reason: 'payment' });

  await page.locator('#pause').click();
  let dlg = page.getByRole('dialog');
  await expect(dlg).toContainText('Confirmed workers keep contact, attendance and payment.');
  await expect(dlg).toContainText('1 live job, 1 confirmed worker.');
  await dlg.getByRole('button', { name: 'Yes, pause hiring' }).click();
  await expect(dlg.getByText('Choose a reason.')).toBeVisible();
  expect((await approvalOf(caterer.id)).paused).toBe(false);
  await dlg.getByLabel('Reason (required)').selectOption('complaint');
  await shot('06-pause', false);
  await dlg.getByRole('button', { name: 'Yes, pause hiring' }).click();
  await expect(notice()).toHaveText('Hiring paused.');
  await expect(page.getByText('Hiring is paused. Reason: Complaint.')).toBeVisible();
  expect((await approvalOf(caterer.id)).paused).toBe(true);
  expect(await auditDetails('pause_hiring', caterer.id)).toEqual([{ reason: 'complaint', note_present: false }]);
  expect(await jobState(catererJob)).toMatchObject({ moderation_status: 'clear' }); // no job is touched
  await expect(callAs(caterer.token, 'post_job', { p_job: { title: 'E2E Paused' }, p_client_request_id: crypto.randomUUID() })).rejects.toThrow(/HIRING_PAUSED/);

  await page.locator('#unpause').click();
  dlg = page.getByRole('dialog');
  await dlg.getByRole('button', { name: 'Yes, lift the pause' }).click();
  await expect(notice()).toHaveText('Pause lifted.');
  expect((await approvalOf(caterer.id)).paused).toBe(false);
  expect(await auditCount('unpause_hiring', caterer.id)).toBe(1);
});

test('held job of an unapproved employer cannot be approved, also when the page is behind', async () => {
  await page.getByRole('link', { name: /Held jobs/ }).click();
  const item = page.locator('.queue-item', { hasText: 'E2E Approval Held Job' });
  await item.click();
  const approve = page.getByRole('button', { name: /^Approve/ });
  await expect(approve).toBeDisabled();
  await expect(page.getByText('Approve the employer before this job. You can still remove it.')).toBeVisible();
  await expect(page.locator('.only-you')).toContainText('Employer approval: Waiting.');
  await shot('07-held-unapproved');
  // the page was loaded while they were approved; the server knows better and says which rule it is
  await approveEmployer(holder.id);
  await page.getByRole('button', { name: 'Refresh' }).click();
  await expect(approve).toBeEnabled();
  await db((c) => c.query("update app_private.employer_approval set state = 'waiting' where user_id = $1", [holder.id]));
  await approve.click();
  await expect(page.locator('#live-alert')).toHaveText('Approve the employer before this job. You can still remove it.');
  await expect(item).toBeVisible();
  await expect(approve).toBeDisabled();
  expect((await jobState(heldJob)).moderation_status).toBe('held');
  await page.getByRole('button', { name: 'Open approval page: E2E Approval Holder' }).click();
  await expect(page.locator('.page-head .summary')).toHaveText('E2E Approval Holder');
});

test('audit log words the new actions and links to the employer; open by ID; failures stay calm', async () => {
  await page.getByRole('link', { name: 'Audit log' }).click();
  await expect(page.locator('tbody tr').first()).toBeVisible();
  const text = await page.locator('main').innerText();
  for (const a of ['Viewed employer approval page', 'Approved employer', 'Called employer, no answer', 'Paused hiring', 'Lifted hiring pause', 'Rejected employer', 'Changed details', 'New employer', 'Purpose: follow up', 'Reason: Payment', 'State: Waiting']) expect(text).toContain(a);
  expect((await page.locator('tbody tr td:nth-child(3)').allInnerTexts()).filter((a) => /^[a-z]+(_[a-z]+)+/.test(a))).toEqual([]);
  expect(text).not.toMatch(PHONES);
  await shot('08-audit');
  const link = page.getByRole('link', { name: `Open approval page for user ...${caterer.id.slice(-4)}` }).first();
  await link.click();
  await expect(page.locator('.page-head .summary')).toHaveText('E2E Approval Caterers New');

  await openQueue();
  const box = page.getByLabel('Open an employer by ID');
  await box.fill('nonsense');
  await page.getByRole('button', { name: 'Open employer' }).click();
  await expect(page.getByText('That is not an employer ID.')).toBeVisible();
  await box.fill('00000000-0000-4000-8000-00000000dead');
  await page.getByRole('button', { name: 'Open employer' }).click();
  await expect(page.getByText('This employer is not in the approval records.')).toBeVisible();

  await page.route(REVIEW, fail(500, { code: 'XX000', message: 'boom 9876543210 secret detail' }));
  await openQueue();
  await page.getByRole('button', { name: 'Open E2E Approval Holder' }).click();
  await expect(page.getByText('This page could not load. Nothing was changed.')).toBeVisible();
  expect(await page.locator('body').innerText()).not.toMatch(/secret detail|boom|9876543210/);
  await page.unroute(REVIEW);
  await page.getByRole('button', { name: 'Try again' }).click();
  await expect(page.locator('.page-head .summary')).toHaveText('E2E Approval Holder');
  expect(await getCsp()).toEqual([]);
  for (const u of requests) { expect(new URL(u).origin).toMatch(/127\.0\.0\.1:(4173|54321)$/); expect(u).not.toMatch(PHONES); }
});

test('opening the page with an old code asks for one first; cancelling records no view', async () => {
  test.setTimeout(180_000);
  await openQueue();
  await page.clock.fastForward('06:00');
  const before = await views(holder.id);
  await page.getByRole('button', { name: 'Open E2E Approval Holder' }).click();
  const prompt = page.getByRole('dialog', { name: 'Enter a new code' });
  await expect(prompt).toBeVisible();
  await prompt.getByRole('button', { name: 'Cancel' }).click();
  await expect(page.getByText('A new code is needed to open this page.')).toBeVisible();
  await expect(page.getByRole('region', { name: 'Details' })).toHaveCount(0);
  expect(await views(holder.id)).toBe(before);
  await page.getByRole('button', { name: 'Enter a code and open' }).click();
  await fillCode(page, admin.secret);
  await expect(page.getByRole('region', { name: 'Details' })).toContainText('Market Road');
  expect(await views(holder.id)).toBe(before + 1);
});

test('a moderator can work the queue too, as the server allows', async ({ browser }) => {
  const mod = await account(MODERATOR_EMAIL, { role: 'moderator', fresh: true });
  const p = await browser.newPage();
  await signInUi(p, mod);
  await p.getByRole('link', { name: /Employers to approve/ }).click();
  await p.getByRole('button', { name: 'Open E2E Approval Holder' }).click();
  await expect(p.getByRole('region', { name: 'Details' })).toContainText('Market Road');
  await expect(p.getByRole('heading', { name: 'On the call' })).toBeVisible();
  await p.close();
});
