// End-to-end tests of the two queues, the categories manager and the audit log against the REAL local stack.
// One admin session is shared by the whole file (serial). All test data is created through the real API and removed afterwards.
import { expect, test, type Page } from '@playwright/test';
import {
  ADMIN_EMAIL, account, approvalOf, auditCount, auditDetails, cleanupAll, db, employerVerified, fillCode, jobState, makeEmployer, postHeldJob, recordRequests, setJobStart, signInUi,
  storageDump, watchCsp, type Account, type Employer,
} from './fixtures';

const PH = { verify: '919999906101', held: '919999906102', held2: '919999906103', reject: '919999906104' };
const XSS_TITLE = '<img src=x onerror=alert(1)>"><script>1</script>';
const MIN = 60_000;

test.describe.configure({ mode: 'serial' });

let admin: Account;
let page: Page;
let getCsp: () => Promise<string[]>;
let requests: string[];
const consoleLines: string[] = [];
const dialogsSeen: string[] = [];
let eVerify: Employer, eHeld: Employer, eHeld2: Employer, eReject: Employer;
let j1 = '', j2 = '', j3 = '';

async function fresh(): Promise<void> {
  // a consequential action asks for a code when the last one is older than 5 minutes (SA-08)
  const d = page.getByRole('heading', { name: 'Enter a new code' });
  try { await d.waitFor({ timeout: 1500 }); } catch { return; }
  await fillCode(page, admin.secret);
  await expect(d).toHaveCount(0);
}

test.beforeAll(async ({ browser }) => {
  admin = await account(ADMIN_EMAIL);
  await cleanupAll();
  eVerify = await makeEmployer(PH.verify, 'E2E Verify Shop');
  eReject = await makeEmployer(PH.reject, 'E2E Reject Shop');
  eHeld = await makeEmployer(PH.held, 'E2E Held Shop');
  eHeld2 = await makeEmployer(PH.held2, 'E2E Held Shop Two');
  j1 = await postHeldJob(eHeld, { title: 'E2E Cook', startInMs: 150 * MIN });
  j2 = await postHeldJob(eHeld, { title: XSS_TITLE, description: 'Plain "text" <b>not bold</b>', startInMs: 4 * 24 * 60 * MIN });
  j3 = await postHeldJob(eHeld2, { title: 'E2E Late Job', startInMs: 151 * MIN });
  page = await browser.newPage({ viewport: { width: 1280, height: 800 } });
  getCsp = await watchCsp(page);
  requests = recordRequests(page);
  page.on('console', (m) => consoleLines.push(m.text()));
  page.on('dialog', (d) => { dialogsSeen.push(d.message()); void d.dismiss(); });
  await signInUi(page, admin);
});

test.afterAll(async () => {
  await page?.close();
  await cleanupAll();
});

/** From the queue to one employer's approval page. The code from sign-in may be older than 5 minutes by now. */
async function openEmployer(name: string): Promise<void> {
  await page.getByRole('link', { name: /Employers to approve/ }).click();
  await page.getByRole('button', { name: `Open ${name}` }).click();
  await fresh();
  await expect(page.getByRole('heading', { level: 1, name: 'Approval page' })).toBeVisible();
  await expect(page.locator('.page-head .summary')).toHaveText(name);
}

test('approval page: masked phone, audited reveal that re-masks after 30 s (SA-41, SA-60)', async () => {
  await page.getByRole('link', { name: /Employers to approve/ }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Employers to approve' })).toBeVisible();
  await expect(page.locator('tr', { hasText: 'E2E Verify Shop' })).toBeVisible();
  await expect(page.locator('table caption')).toHaveText('Employers to approve');
  expect(await page.locator('body').innerText()).not.toContain('9999906101');
  await openEmployer('E2E Verify Shop');
  const row = page.locator('#phone-cell');
  await expect(row.locator('.phone-masked')).toHaveText('+91 99xxx xx101');
  // reveal asks first, and nothing is recorded until Show number is pressed
  await row.getByRole('button', { name: 'Reveal number for E2E Verify Shop' }).click();
  await expect(row.getByText('Show this number? This is recorded in the audit log.')).toBeVisible();
  expect(await auditCount('reveal_phone', eVerify.id)).toBe(0);
  await row.getByRole('button', { name: /Show number/ }).click();
  await fresh();
  await expect(row.locator('[data-revealed]')).toContainText('9999906101');
  await expect(row.getByText('Shown. Recorded.')).toBeVisible();
  expect(await auditCount('reveal_phone', eVerify.id)).toBe(1);
  expect(await auditDetails('reveal_phone', eVerify.id)).toEqual([{ purpose: 'verify' }]);
  // the number is not in the title, URL or storage while shown
  expect(await page.title()).not.toContain('9999906101');
  expect(page.url()).not.toContain('9999906101');
  const s = await storageDump(page);
  expect(s.local + s.session + s.cookies).not.toContain('9999906101');
  // it masks again after 30 seconds
  await expect(row.locator('[data-revealed]')).toHaveCount(1);
  await page.waitForTimeout(31_000);
  await expect(row.locator('[data-revealed]')).toHaveCount(0);
  await expect(row.locator('.phone-masked')).toHaveText('+91 99xxx xx101');
});

test('approval page: hide number button, a dialog clears it, no digits left behind', async () => {
  const row = page.locator('#phone-cell');
  await row.getByRole('button', { name: 'Reveal number for E2E Verify Shop' }).click();
  await row.getByRole('button', { name: /Show number/ }).click();
  await fresh();
  await expect(row.locator('[data-revealed]')).toBeVisible();
  await row.getByRole('button', { name: /Hide number/ }).click();
  await expect(row.locator('[data-revealed]')).toHaveCount(0);
  // opening any dialog clears revealed numbers
  await row.getByRole('button', { name: 'Reveal number for E2E Verify Shop' }).click();
  await row.getByRole('button', { name: /Show number/ }).click();
  await fresh();
  await expect(row.locator('[data-revealed]')).toBeVisible();
  await page.getByRole('button', { name: 'Keyboard shortcuts' }).click();
  await expect(row.locator('[data-revealed]')).toHaveCount(0);
  await page.keyboard.press('Escape');
});

test('met in person with the assisted flag and a note also approves (SA-61)', async () => {
  await page.getByRole('button', { name: 'Met in person' }).click();
  const dlg = page.getByRole('dialog');
  await expect(dlg.getByRole('heading', { name: 'Met in person: E2E Verify Shop' })).toBeVisible();
  await expect(dlg.getByText('This cannot be undone on this site.')).toBeVisible();
  // a note with a phone number is refused before any call
  await dlg.getByLabel(/Note \(optional\)/).fill('call 9876543210 now');
  await dlg.getByRole('button', { name: 'Mark as met' }).click();
  await expect(dlg.getByText('Remove the phone number from the note.')).toBeVisible();
  expect(await employerVerified(eVerify.id)).not.toBe('verified');
  await dlg.getByLabel(/Note \(optional\)/).fill('seen at the shop');
  await dlg.getByLabel('I sat with this employer').check();
  await dlg.getByRole('button', { name: 'Mark as met' }).click();
  await fresh();
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await expect(page.locator('#live-status')).toHaveText('Marked as met: E2E Verify Shop.');
  await expect(page.getByRole('region', { name: 'Approved', exact: true })).toBeVisible();
  await expect(page.getByRole('button', { name: 'Met in person' })).toHaveCount(0);
  expect(await employerVerified(eVerify.id)).toBe('verified');
  expect((await approvalOf(eVerify.id)).state).toBe('approved');
  expect(await auditCount('verify_employer', eVerify.id)).toBe(1);
  expect(await auditDetails('verify_employer', eVerify.id)).toEqual([{ assisted: true, note_present: true }]);
  // focus moved to the heading, never to the body
  expect(await page.evaluate(() => document.activeElement?.tagName)).not.toBe('BODY');
  await page.getByRole('button', { name: 'Back to the list' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Employers to approve' })).toBeVisible();
  await expect(page.locator('tbody tr, .empty-title').first()).toBeVisible(); // the queue may be empty on a clean database
  await expect(page.locator('tr', { hasText: 'E2E Verify Shop' })).toHaveCount(0);
});

test('not approved needs a reason, shows the sentence they will read, and leaves the list', async () => {
  await openEmployer('E2E Reject Shop');
  await page.locator('#reject-employer').click();
  const dlg = page.getByRole('dialog');
  await dlg.getByRole('button', { name: 'Do not approve' }).click();
  await expect(dlg.getByText('Choose a reason.')).toBeVisible();
  await dlg.getByLabel('Reason (required)').selectOption('wrong_place');
  await expect(dlg.locator('#reject-preview')).toHaveText('They will read: "We could not find your place at the pin. Check the pin and address."');
  await dlg.getByLabel(/Private note/).fill('pin is in a field');
  await dlg.getByRole('button', { name: 'Do not approve' }).click();
  await fresh();
  await expect(page.locator('#review-notice')).toHaveText('Not approved. Tell them to open the app and pull down.');
  expect(await approvalOf(eReject.id)).toMatchObject({ state: 'rejected', reason_code: 'wrong_place' });
  expect(await auditCount('reject_employer', eReject.id)).toBe(1);
  expect(await auditDetails('reject_employer', eReject.id)).toEqual([{ reason: 'wrong_place', note_present: true }]);
  await page.getByRole('button', { name: 'Back to the list' }).click();
  await expect(page.locator('tbody tr, .empty-title').first()).toBeVisible();
  await expect(page.locator('tr', { hasText: 'E2E Reject Shop' })).toHaveCount(0);
  await page.getByLabel('Show').selectOption('rejected');
  await expect(page.locator('tr', { hasText: 'E2E Reject Shop' })).toContainText('Place not found at the pin');
  await page.getByLabel('Show').selectOption('');
});

test('held queue: soonest start first, warning and danger chips, plain text for markup (SA-70, SA-74, SA-75)', async () => {
  await page.getByRole('link', { name: /Held jobs/ }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Held jobs' })).toBeVisible();
  const items = page.locator('.queue-item');
  await expect(items.first()).toBeVisible();
  const titles = await items.locator('.strong').allInnerTexts();
  const iCook = titles.indexOf('E2E Cook'), iLate = titles.indexOf('E2E Late Job'), iXss = titles.indexOf(XSS_TITLE);
  expect(iCook).toBeGreaterThanOrEqual(0);
  expect(iXss).toBeGreaterThanOrEqual(0);
  expect(iCook).toBeLessThan(iLate);
  expect(iLate).toBeLessThan(iXss);
  // 150 minutes ahead is under 3 hours: a warning chip with an icon and words
  const cook = items.filter({ hasText: 'E2E Cook' });
  await expect(cook.locator('.chip-warning')).toContainText(/Starts in 2 h/);
  // the markup in the title is inert text (SA-23)
  await items.filter({ hasText: 'not bold' }).count();
  await page.locator('.queue-item', { hasText: 'script' }).click();
  await expect(page.locator('.job-title')).toHaveText(XSS_TITLE);
  await expect(page.locator('img[src="x"]')).toHaveCount(0);
  await expect(page.locator('.job-card script')).toHaveCount(0);
  await expect(page.locator('.job-card .pre').first()).toContainText('<b>not bold</b>');
  await expect(page.locator('.job-card b')).toHaveCount(0);
  expect(dialogsSeen).toEqual([]);
  // under one hour: a danger chip
  await setJobStart(j3, 50 * MIN);
  await page.getByRole('button', { name: 'Refresh' }).click();
  await expect(page.locator('.queue-item', { hasText: 'E2E Late Job' }).locator('.chip-danger')).toContainText(/Starts in \d+ m/);
  // only codes and masked phone for the founder: no address
  await page.locator('.queue-item', { hasText: 'E2E Cook' }).click();
  const only = await page.locator('.only-you').innerText();
  expect(only).toContain('+91 99xxx xx102');
  expect(only).not.toContain('9999906102');
  expect(only).not.toMatch(/Market Road/);
  expect(page.url()).toContain('#/jobs/held/' + j1);
});

test('held queue: approve once even on a double click (SA-71, double-click safety)', async () => {
  await page.locator('.queue-item', { hasText: 'E2E Cook' }).click();
  const before = requests.filter((u) => u.includes('admin_approve_job')).length;
  await page.getByRole('button', { name: /^Approve/ }).dblclick();
  await fresh();
  await expect(page.locator('#live-status')).toHaveText('Approved. Workers can see this job.');
  await expect(page.locator('.queue-item', { hasText: 'E2E Cook' })).toHaveCount(0);
  expect(requests.filter((u) => u.includes('admin_approve_job')).length - before).toBe(1);
  const st = await jobState(j1);
  expect(st.moderation_status).toBe('clear');
  expect(await auditCount('approve_job', j1)).toBe(1);
});

test('held queue: remove with a reason by keyboard (keys r and 1) (SA-72)', async () => {
  await page.locator('.queue-item', { hasText: 'script' }).click();
  await page.locator('.queue-item.is-selected').focus();
  await page.keyboard.press('r');
  const dlg = page.getByRole('alertdialog');
  await expect(dlg.getByRole('heading', { name: 'Remove this job' })).toBeVisible();
  await expect(dlg.getByRole('button', { name: 'Remove job' })).toBeDisabled();
  await expect(dlg.getByText('Choose a reason.')).toHaveCount(0);
  // exactly the six reasons, no free text field
  await expect(dlg.getByRole('radio')).toHaveCount(6);
  await expect(dlg.locator('textarea')).toHaveCount(0);
  await page.keyboard.press('1');
  await expect(dlg.getByLabel(/Fee asked from the worker/)).toBeChecked();
  await dlg.getByRole('button', { name: 'Remove job' }).click();
  await fresh();
  await expect(page.locator('#live-status')).toHaveText('Removed. Reason: Fee asked from the worker.');
  expect((await jobState(j2)).moderation_status).toBe('removed');
  expect(await auditDetails('remove_job', j2)).toEqual([{ reason: 'scam_fee', employer: eHeld.id }]);
});

test('held queue: a job that started meanwhile answers JOB_STARTED and keeps Remove (SA-71)', async () => {
  const item = page.locator('.queue-item', { hasText: 'E2E Late Job' });
  await item.click();
  // the page still thinks it starts soon; the server knows it started
  await setJobStart(j3, -5 * MIN);
  await page.getByRole('button', { name: /^Approve/ }).click();
  await fresh();
  await expect(page.locator('#live-alert')).toHaveText('This job has already started. It cannot be approved. You can remove it.');
  await expect(page.getByRole('button', { name: /^Approve/ })).toBeDisabled();
  await expect(page.locator('.queue-item', { hasText: 'E2E Late Job' }).locator('.chip-danger')).toHaveText(/Started/);
  expect((await jobState(j3)).moderation_status).toBe('held');
  // removing a started job always needs the typed word
  await page.getByRole('button', { name: /^Remove/ }).click();
  const dlg = page.getByRole('alertdialog');
  await expect(dlg.getByText(/already started/)).toBeVisible();
  await dlg.getByLabel(/Contact outside the app/).check();
  await expect(dlg.getByRole('button', { name: 'Remove job' })).toBeDisabled();
  await dlg.getByLabel('Type REMOVE to confirm').fill('REMOVE');
  await expect(dlg.getByRole('button', { name: 'Remove job' })).toBeEnabled();
  await dlg.getByRole('button', { name: 'Remove job' }).click();
  await fresh();
  await expect(page.locator('#live-status')).toHaveText('Removed. Reason: Contact outside the app.');
  expect((await jobState(j3)).moderation_status).toBe('removed');
});

test('categories: add, rename, hide with counts, show, Other protected (SA-80 to SA-85)', async () => {
  await page.getByRole('link', { name: 'Categories' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Categories' })).toBeVisible();
  const other = page.locator('tr', { hasText: 'Other' }).filter({ has: page.locator('code', { hasText: /^other$/ }) });
  await expect(other.getByText('Always shown')).toBeVisible();
  await expect(other.getByRole('button', { name: /^Hide/ })).toHaveCount(0);
  // a duplicate slug is refused on the page (the server would otherwise rename it)
  await page.getByRole('button', { name: 'Add category' }).click();
  let dlg = page.getByRole('dialog');
  await dlg.getByLabel('Name shown to workers and employers').fill('Totally New Name');
  await dlg.getByLabel(/^Slug/).fill('other');
  await dlg.getByRole('button', { name: 'Add category' }).click();
  await expect(dlg.getByText('That slug is already used.')).toBeVisible();
  await dlg.getByLabel(/^Slug/).fill('Bad Slug');
  await dlg.getByRole('button', { name: 'Add category' }).click();
  await expect(dlg.getByText(/Use 2 to 40 lowercase letters/)).toBeVisible();
  await dlg.getByLabel('Name shown to workers and employers').fill('E2E Painting');
  await dlg.getByLabel(/^Slug/).fill('zz_e2e_paint');
  await dlg.getByRole('button', { name: 'Add category' }).click();
  await fresh();
  await expect(page.locator('#live-status')).toHaveText('Added: E2E Painting.');
  const row = page.locator('tr', { has: page.locator('code', { hasText: 'zz_e2e_paint' }) });
  await expect(row).toContainText('E2E Painting');
  await expect(row).toContainText('Shown');
  await expect(row).toContainText('Not used yet');
  // rename changes the label only
  await row.getByRole('button', { name: 'Rename E2E Painting' }).click();
  dlg = page.getByRole('dialog');
  await expect(dlg.getByText(/The slug never changes/)).toBeVisible();
  await dlg.getByLabel('New name shown').fill('E2E Painter');
  await dlg.getByRole('button', { name: 'Save name' }).click();
  await fresh();
  await expect(row).toContainText('E2E Painter');
  await expect(row.locator('code')).toHaveText('zz_e2e_paint');
  // hide asks first, then shows as Hidden
  await row.getByRole('button', { name: 'Hide E2E Painter' }).click();
  dlg = page.getByRole('dialog');
  await expect(dlg.getByText(/New jobs and profiles cannot use it\. 0 existing jobs and 0 seekers keep it\./)).toBeVisible();
  await dlg.getByRole('button', { name: 'Hide category' }).click();
  await fresh();
  await expect(row).toContainText('Hidden');
  const act = await db(async (c) => (await c.query("select is_active from public.categories where slug = 'zz_e2e_paint'")).rows[0].is_active as boolean);
  expect(act).toBe(false);
  await row.getByRole('button', { name: 'Show E2E Painter' }).click();
  await fresh();
  await expect(row).toContainText('Shown');
  expect(await auditCount('upsert_category', 'zz_e2e_paint')).toBeGreaterThanOrEqual(4);
  await expect(page.getByText(/Changing the order is not available yet/)).toBeVisible();
});

test('audit log: rows appear with codes only, reveals are marked, filters work (SA-90, SA-91)', async () => {
  await page.getByRole('link', { name: 'Audit log' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Audit log' })).toBeVisible();
  const table = page.locator('table');
  await expect(table.locator('tbody tr').first()).toBeVisible();
  const text = await table.innerText();
  for (const a of ['Approved job', 'Removed job', 'Verified employer', 'Rejected employer', 'Revealed phone number', 'Changed category', 'Viewed employer approval page']) expect(text).toContain(a);
  expect(text).toContain('Reason: Fee asked from the worker');
  expect(text).toContain('Assisted: yes');
  const reveal = table.locator('tr', { hasText: 'Revealed phone number' }).first();
  await expect(reveal.getByText('Sensitive')).toBeVisible();
  await expect(reveal).toContainText('Purpose: verify');
  // nothing personal: no phone digits, no business names, no note text
  const body = await page.locator('main').innerText();
  expect(body).not.toMatch(/99999061\d\d/);
  expect(body).not.toContain('E2E Verify Shop');
  expect(body).not.toContain('seen at the shop');
  expect(body).not.toContain('pin is in a field');
  // the newest rows come first and the log offers no edit or delete control
  await expect(page.getByRole('button', { name: /delete|edit/i })).toHaveCount(0);
  // action filter
  await page.getByLabel('Action').selectOption('approve_job');
  await page.getByRole('button', { name: 'Apply' }).click();
  const filtered = await table.locator('tbody tr').allInnerTexts();
  expect(filtered.length).toBeGreaterThan(0);
  for (const r of filtered) expect(r).toContain('Approved job');
  await page.getByRole('button', { name: 'Clear' }).click();
  // a date range with no rows says so
  await page.getByLabel('From').fill('2099-01-01');
  await page.getByRole('button', { name: 'Apply' }).click();
  await expect(page.getByText('Nothing matches these filters.')).toBeVisible();
  await page.getByRole('button', { name: 'Clear' }).click();
  // cursor paging: older rows load when there are more than one page
  const more = page.locator('#audit-older');
  if (await more.count()) {
    const before = await table.locator('tbody tr').count();
    await more.click();
    await expect.poll(async () => table.locator('tbody tr').count()).toBeGreaterThan(before);
  }
});

test('dashboard shows the server counts for today; metrics show server totals without made-up rates', async () => {
  await page.getByRole('link', { name: 'Dashboard' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Dashboard' })).toBeVisible();
  await expect(page.getByRole('region', { name: 'Today' })).toContainText('Jobs posted');
  await expect(page.getByRole('region', { name: 'Today' })).toContainText('Admin actions');
  await expect(page.getByRole('region', { name: 'Waiting for you' })).toContainText('Employers to approve');
  await page.getByRole('link', { name: 'Metrics' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Metrics' })).toBeVisible();
  await expect(page.locator('li[data-metric]')).toHaveCount(12);
  await expect(page.locator('li[data-metric="M9"] .big')).toHaveText('No data');
  await expect(page.locator('li[data-metric="M1"]')).toContainText('Needs 30.');
  expect(await page.locator('main').innerText()).not.toMatch(/\b0%/);
});

test('keyboard: skip link, focus on the page heading, shortcuts, help dialog, letters off (UX 6)', async () => {
  await page.goto('/#/');
  await page.reload();
  await expect(page.getByRole('heading', { level: 1, name: 'Dashboard' })).toBeVisible();
  // route change moves focus to the page heading
  await page.getByRole('link', { name: /Employers to approve/ }).click();
  await expect(page.locator('#page-title')).toBeFocused();
  // skip link is the first stop on a fresh page
  await page.reload();
  await expect(page.locator('#page-title')).toBeVisible();
  await page.keyboard.press('Tab');
  await expect(page.getByRole('link', { name: 'Skip to main content' })).toBeFocused();
  await page.keyboard.press('Enter');
  await expect(page.locator('#main')).toBeFocused();
  // g then h goes to the held queue
  await page.keyboard.press('g');
  await page.keyboard.press('h');
  await expect(page.getByRole('heading', { level: 1, name: 'Held jobs' })).toBeVisible();
  await page.keyboard.press('g');
  await page.keyboard.press('e');
  await expect(page.getByRole('heading', { level: 1, name: 'Employers to approve' })).toBeVisible();
  // j and k move the selected row
  const rows = page.locator('tbody tr');
  if ((await rows.count()) >= 2) {
    await expect(rows.nth(0)).toHaveAttribute('aria-current', 'true');
    await page.keyboard.press('j');
    await expect(rows.nth(1)).toHaveAttribute('aria-current', 'true');
    await page.keyboard.press('k');
    await expect(rows.nth(0)).toHaveAttribute('aria-current', 'true');
  }
  // help dialog: focus trapped, Esc closes and returns focus to the opener
  const helpBtn = page.getByRole('button', { name: 'Keyboard shortcuts' });
  await helpBtn.click();
  const dlg = page.getByRole('dialog', { name: 'Keyboard shortcuts' });
  await expect(dlg).toBeVisible();
  for (let i = 0; i < 6; i++) {
    await page.keyboard.press('Tab');
    expect(await page.evaluate(() => !!document.activeElement?.closest('[role=dialog]'))).toBe(true);
  }
  // letter shortcuts can be turned off (WCAG 2.1.4); the preference is the only thing in localStorage
  await dlg.getByLabel('Turn off letter shortcuts').check();
  expect((await storageDump(page)).local).toBe('{"fmw-letters-off":"1"}');
  await page.keyboard.press('Escape');
  await expect(dlg).toHaveCount(0);
  await expect(helpBtn).toBeFocused();
  await page.keyboard.press('g');
  await page.keyboard.press('h');
  await expect(page.getByRole('heading', { level: 1, name: 'Employers to approve' })).toBeVisible();
  await helpBtn.click();
  await page.getByLabel('Turn off letter shortcuts').uncheck();
  await page.keyboard.press('Escape');
  expect((await storageDump(page)).local).toBe('{}');
});

test('no motion, 1024 px layout and 768 px single column (UX 6.4, SA-99)', async () => {
  await page.goto('/#/employers');
  await page.reload();
  await expect(page.getByRole('heading', { level: 1, name: 'Employers to approve' })).toBeVisible();
  const motion = await page.evaluate(() => {
    const bad: string[] = [];
    for (const e of Array.from(document.querySelectorAll('*'))) {
      const s = getComputedStyle(e);
      if (s.animationName !== 'none' || parseFloat(s.transitionDuration) > 0 || parseFloat(s.animationDuration) > 0) bad.push(e.tagName);
    }
    return { bad, spinners: document.querySelectorAll('[class*=spinner],progress').length };
  });
  expect(motion.bad).toEqual([]);
  expect(motion.spinners).toBe(0);
  // 1024: rail beside the content, no page scroll sideways
  await page.setViewportSize({ width: 1024, height: 768 });
  const rail = await page.locator('aside.rail').boundingBox();
  expect(rail?.width).toBeGreaterThan(200);
  expect(rail?.x).toBe(0);
  expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
  await page.getByRole('link', { name: /Held jobs/ }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Held jobs' })).toBeVisible();
  // 768: single column, rail becomes a top bar with a Menu button, nothing scrolls sideways
  await page.setViewportSize({ width: 768, height: 1024 });
  expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
  const menu = page.getByRole('button', { name: 'Menu' });
  await expect(menu).toBeVisible();
  await expect(page.getByRole('link', { name: /Categories/ })).toBeHidden();
  await menu.click();
  await expect(menu).toHaveAttribute('aria-expanded', 'true');
  await expect(page.getByRole('link', { name: /Categories/ })).toBeVisible();
  await page.getByRole('link', { name: 'Audit log' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Audit log' })).toBeVisible();
  expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
  const grid = await page.evaluate(() => { const t = document.querySelector('.two-pane'); return t ? getComputedStyle(t).gridTemplateColumns.split(' ').length : 1; });
  expect(grid).toBe(1);
  await page.setViewportSize({ width: 1280, height: 800 });
});

test('whole run: no CSP violation, only own origin and Supabase, no phone or token in any URL, title or console (SA-22, SA-27, SA-44)', async () => {
  expect(await getCsp()).toEqual([]);
  const origins = new Set(requests.map((u) => new URL(u).origin));
  for (const o of origins) expect(['http://127.0.0.1:4173', 'http://127.0.0.1:54321']).toContain(o);
  for (const u of requests) {
    expect(u).not.toMatch(/99999061\d\d/);
    expect(u).not.toMatch(/access_token|refresh_token|local\.test/);
  }
  // only auth endpoints, get_my_admin_role and admin_* RPCs, never a table (SA-25)
  const api = requests.filter((u) => u.startsWith('http://127.0.0.1:54321')).map((u) => new URL(u).pathname);
  for (const p of api) expect(p, p).toMatch(/^\/(auth\/v1\/.*|rest\/v1\/rpc\/(get_my_admin_role|admin_[a-z_]+))$/);
  for (const l of consoleLines) { expect(l).not.toMatch(/99999061\d\d|Bearer|eyJ/); }
  expect(await page.title()).not.toMatch(/E2E|9999/);
});
