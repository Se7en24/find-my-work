import { describe, expect, it } from 'vitest';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { CodeLock, SessionRules, IDLE_MS, TOTAL_MS } from '../src/lib/session.ts';
import { ApiError, actionMessage, authMessage, mapAuthError, mapError } from '../src/lib/errors.ts';
import { checkLabel, checkNote, checkSlug, hasPhoneLikeRun, maskPhone, slugFromName } from '../src/lib/mask.ts';
import { capCount, countdown, formatIst, formatRupees, istDayKey, maskEmail, relative, relativeShort, shortId } from '../src/lib/format.ts';
import { KeyRouter, type KeyInput } from '../src/lib/keys.ts';
import { decodeClaims, firstPasswordAt, isFresh, lastTotpAt } from '../src/lib/jwt.ts';
import { hashFor, parseHash } from '../src/lib/router.ts';
import { cancelReasonLabel, AUDIT_ACTIONS } from '../src/lib/copy.ts';
import { safetyRevealMessage } from '../src/lib/errors.ts';
import { redactPhoneRuns } from '../src/lib/mask.ts';
import { hoursBefore } from '../src/lib/format.ts';
import { startChipInfo, matchCodes } from '../src/screens/held.ts';
import { detailPhrases, filterRows, targetText } from '../src/screens/audit.ts';
import { amountText } from '../src/screens/compensation.ts';
import { disputeOutcomeLabel, disputeReasonLabel } from '../src/lib/copy.ts';
import { reportNoteLabel, reportOutcomeLabel, reportReasonLabel } from '../src/lib/copy.ts';
import { targetText as reportTarget } from '../src/screens/reports.ts';
import { validDays, validPhone } from '../src/screens/userActions.ts';
import { dueState } from '../src/screens/employers.ts';
import { revealPurpose } from '../src/screens/employerReview.ts';
import { REJECT_REASONS, PAUSE_REASONS, FOLLOW_UP_REASONS, employerSees, reasonLabel, stateLabel, typeLabel } from '../src/lib/copy.ts';
import { formatDistance } from '../src/lib/format.ts';
import { T } from '../src/lib/copy.ts';

describe('session timers (SA-07)', () => {
  it('signs out after 15 minutes idle and after 8 hours total', () => {
    let now = 1_000_000;
    const r = new SessionRules(() => now);
    expect(r.check().state).toBe('ok');
    now += IDLE_MS - 61_000;
    expect(r.check()).toEqual({ state: 'ok', warn: false });
    now += 2_000;
    const w = r.check();
    expect(w.state === 'ok' && w.warn && w.reason === 'idle').toBe(true);
    now += 60_000;
    expect(r.check()).toEqual({ state: 'expired', reason: 'idle' });
  });
  it('activity resets the idle timer but not the 8 hour limit', () => {
    let now = 0;
    const r = new SessionRules(() => now);
    for (let i = 0; i < 30; i++) { now += 10 * 60_000; r.touch(); expect(r.check().state).toBe('ok'); }
    now = TOTAL_MS - 30_000; r.touch();
    const w = r.check();
    expect(w.state === 'ok' && w.warn && w.reason === 'total').toBe(true);
    now = TOTAL_MS + 1; r.touch();
    expect(r.check()).toEqual({ state: 'expired', reason: 'total' });
  });
  it('counts the total from the sign-in time, not from page load', () => {
    const now = 10 * 3_600_000;
    const r = new SessionRules(() => now, 0);
    expect(r.check()).toEqual({ state: 'expired', reason: 'total' });
  });
  it('locks the code form for 60 seconds after 5 wrong codes (SA-03)', () => {
    let now = 0;
    const l = new CodeLock(() => now);
    for (let i = 0; i < 4; i++) l.failure();
    expect(l.locked()).toBe(false);
    l.failure();
    expect(l.locked()).toBe(true);
    now += 59_000; expect(l.locked()).toBe(true);
    now += 2_000; expect(l.locked()).toBe(false);
  });
});

describe('jwt and fresh code rule (SA-08)', () => {
  const tok = (p: object): string => `x.${btoa(JSON.stringify(p)).replace(/=+$/, '').replace(/\+/g, '-').replace(/\//g, '_')}.y`;
  it('reads amr timestamps', () => {
    const c = decodeClaims(tok({ aal: 'aal2', amr: [{ method: 'password', timestamp: 100 }, { method: 'totp', timestamp: 500 }] }));
    expect(lastTotpAt(c)).toBe(500);
    expect(firstPasswordAt(c)).toBe(100);
  });
  it('fresh within 5 minutes, stale after, stale without totp', () => {
    const c = decodeClaims(tok({ amr: [{ method: 'totp', timestamp: 1000 }] }));
    expect(isFresh(c, 1000 * 1000 + 299_000)).toBe(true);
    expect(isFresh(c, 1000 * 1000 + 301_000)).toBe(false);
    expect(isFresh(decodeClaims(tok({ amr: [{ method: 'password', timestamp: 1 }] })), 5000)).toBe(false);
    expect(isFresh(decodeClaims('garbage'), 5000)).toBe(false);
  });
});

describe('error mapping (SA-27)', () => {
  it('uses the app code, never the raw text', () => {
    expect(mapError({ message: 'FORBIDDEN', code: 'PT403', status: 403 }).code).toBe('FORBIDDEN');
    expect(mapError({ message: 'INVALID_STATE', status: 409 }).code).toBe('INVALID_STATE');
    expect(mapError({ message: 'JWT expired', code: 'PGRST301', status: 401 }).code).toBe('UNAUTHENTICATED');
    expect(mapError({ message: 'x', status: 429 }).code).toBe('RATE_LIMITED');
    expect(mapError({ message: 'Failed to fetch', name: 'TypeError' }).code).toBe('NETWORK');
    expect(mapError(null).code).toBe('UNKNOWN');
  });
  it('an unknown error shows a safe code only', () => {
    const m = mapError({ message: 'secret detail 9876543210 at /var/db', code: 'XX000', status: 500 });
    expect(m.code).toBe('UNKNOWN');
    const text = actionMessage(m.code, m.detail);
    expect(text).not.toContain('9876543210');
    expect(text).not.toContain('secret');
    expect(text).toContain('XX000');
    expect(mapError({ message: 'oops', code: 'weird code with spaces', status: 500 }).detail).toBe('HTTP_500');
  });
  it('ApiError carries the code as its message', () => { expect(new ApiError('RATE_LIMITED').message).toBe('RATE_LIMITED'); });
  it('sign-in failures give one message for wrong email, wrong password, unknown account (SA-02)', () => {
    const wrong = authMessage(mapAuthError({ status: 400, code: 'invalid_credentials', message: 'Invalid login credentials' }), 'password');
    const unknown = authMessage(mapAuthError({ status: 400, code: 'user_not_found', message: 'x' }), 'password');
    const banned = authMessage(mapAuthError({ status: 400, code: 'user_banned', message: 'x' }), 'password');
    expect(wrong).toBe(T.signInBad);
    expect(unknown).toBe(wrong);
    expect(banned).toBe(wrong);
    expect(authMessage(mapAuthError({ status: 429, code: 'over_request_rate_limit', message: 'x' }), 'password')).toBe(T.signInRate);
    expect(authMessage(mapAuthError({ status: 422, code: 'mfa_verification_failed', message: 'Invalid TOTP code entered' }), 'code')).toBe(T.codeBad);
  });
});

describe('masking and notes (SA-40, SA-61)', () => {
  it('masks a full number to country code, two digits and the last three', () => {
    expect(maskPhone('+919876543041')).toBe('+91 98xxx xx041');
    expect(maskPhone('9876543041')).toBe('98xxx xx041');
    expect(maskPhone('+91 98xxx xx041')).toBe('+91 98xxx xx041');
    expect(maskPhone('12')).toBe('xxxxxxxx');
    expect(maskPhone('+919876543041')).not.toContain('6543');
  });
  it('detects phone-like runs the way the server does', () => {
    expect(hasPhoneLikeRun('call 98765 43210')).toBe(true);
    expect(hasPhoneLikeRun('9876-543-210')).toBe(true);
    expect(hasPhoneLikeRun('met him on 12 May')).toBe(false);
  });
  it('checks notes', () => {
    expect(checkNote('', { required: true })).toBe('short');
    expect(checkNote('', { required: false })).toBeNull();
    expect(checkNote('ab', { required: true })).toBe('short');
    expect(checkNote('x'.repeat(65), { required: false })).toBe('long');
    expect(checkNote('call 9876543210', { required: false })).toBe('number');
    expect(checkNote('met in person', { required: true })).toBeNull();
  });
  it('checks category slug and label like the server', () => {
    expect(checkSlug('painting_helper')).toBe(true);
    expect(checkSlug('Painting')).toBe(false);
    expect(checkSlug('a')).toBe(false);
    expect(checkSlug('abc-def')).toBe(false);
    expect(checkSlug('x12345678')).toBe(false);
    expect(checkLabel('A')).toBe(false);
    expect(checkLabel('Painting helper')).toBe(true);
    expect(slugFromName('  Painting Helper! ')).toBe('painting_helper');
  });
});

describe('formatters', () => {
  it('relative times', () => {
    expect(relative(30_000)).toBe('under a minute');
    expect(relative(40 * 60_000)).toBe('40 minutes');
    expect(relative(5 * 3_600_000)).toBe('5 hours');
    expect(relative(26 * 3_600_000)).toBe('1 day 2 hours');
    expect(relativeShort(100 * 60_000)).toBe('1 h 40 m');
    expect(relativeShort(28 * 3_600_000)).toBe('1 d 4 h');
  });
  it('IST time and day', () => {
    expect(formatIst('2026-11-23T08:32:11Z', true)).toContain('14:02:11');
    expect(istDayKey('2026-11-23T20:00:00Z')).toBe('2026-11-24');
  });
  it('misc', () => {
    expect(formatRupees(1500)).toBe('Rs 1,500');
    expect(maskEmail('anil@example.com')).toBe('an...@example.com');
    expect(shortId('abcdef-3f9a')).toBe('...3f9a');
    expect(capCount(120)).toBe('99+');
    expect(capCount(7)).toBe('7');
    expect(countdown(61_000)).toBe('1:01');
  });
});

describe('keyboard shortcuts (UX 6.1)', () => {
  const k = (key: string, o: Partial<KeyInput> = {}): KeyInput => ({ key, ctrlKey: false, metaKey: false, altKey: false, inField: false, inDialog: false, ...o });
  it('maps queue keys', () => {
    const r = new KeyRouter(() => 0, () => false);
    expect(r.handle(k('j'), 'held')).toEqual({ type: 'move', dir: 1 });
    expect(r.handle(k('k'), 'employers')).toEqual({ type: 'move', dir: -1 });
    expect(r.handle(k('a'), 'held')).toEqual({ type: 'approve' });
    expect(r.handle(k('r'), 'held')).toEqual({ type: 'remove' });
    expect(r.handle(k('p'), 'employers')).toEqual({ type: 'reveal' });
    expect(r.handle(k('/'), 'audit')).toEqual({ type: 'focusFilters' });
    expect(r.handle(k('a'), 'audit')).toBeNull();
    expect(r.handle(k('a'), 'categories')).toBeNull();
    expect(r.handle(k('?'), 'categories')).toEqual({ type: 'help' });
  });
  it('ignores modifiers, text fields and dialogs', () => {
    const r = new KeyRouter(() => 0, () => false);
    expect(r.handle(k('a', { ctrlKey: true }), 'held')).toBeNull();
    expect(r.handle(k('r', { metaKey: true }), 'held')).toBeNull();
    expect(r.handle(k('a', { inField: true }), 'held')).toBeNull();
    expect(r.handle(k('a', { inDialog: true }), 'held')).toBeNull();
    expect(r.handle(k('3', { inDialog: true }), 'held')).toEqual({ type: 'reason', n: 3 });
    expect(r.handle(k('7', { inDialog: true }), 'held')).toBeNull();
    expect(r.handle(k('Escape', { inField: true }), 'held')).toEqual({ type: 'escape' });
  });
  it('g then a letter goes to a page, within one second', () => {
    let now = 0;
    const r = new KeyRouter(() => now, () => false);
    expect(r.handle(k('g'), 'dashboard')).toBeNull();
    now = 500;
    expect(r.handle(k('h'), 'dashboard')).toEqual({ type: 'go', to: 'held' });
    r.handle(k('g'), 'dashboard'); now = 2000;
    expect(r.handle(k('h'), 'dashboard')).toBeNull();
  });
  it('letter shortcuts can be turned off, help and Esc stay', () => {
    const r = new KeyRouter(() => 0, () => true);
    expect(r.handle(k('j'), 'held')).toBeNull();
    expect(r.handle(k('g'), 'held')).toBeNull();
    expect(r.handle(k('2', { inDialog: true }), 'held')).toBeNull();
    expect(r.handle(k('?'), 'held')).toEqual({ type: 'help' });
    expect(r.handle(k('Escape'), 'held')).toEqual({ type: 'escape' });
  });
});

describe('router', () => {
  it('parses and builds hashes', () => {
    expect(parseHash('#/employers').page).toBe('employers');
    expect(parseHash('#/jobs/held/10000000-0000-4000-8000-000000000003')).toEqual({ page: 'held', id: '10000000-0000-4000-8000-000000000003' });
    expect(parseHash('#/nonsense').page).toBe('dashboard');
    expect(hashFor('audit')).toBe('#/audit');
  });
});

describe('held queue helpers (SA-74)', () => {
  const now = Date.parse('2026-11-24T10:00:00Z');
  const at = (mins: number): string => new Date(now + mins * 60_000).toISOString();
  it('chip kinds at 3 hours and 1 hour and after start', () => {
    expect(startChipInfo(at(300), now).kind).toBe('plain');
    expect(startChipInfo(at(179), now).kind).toBe('warning');
    expect(startChipInfo(at(59), now).kind).toBe('danger');
    expect(startChipInfo(at(-1), now)).toEqual({ kind: 'started', text: 'Started' });
    expect(startChipInfo(at(100), now).text).toBe('Starts in 1 h 40 m');
  });
  it('rule codes only, no matched text', () => {
    expect(matchCodes([{ rule: 'phone_number', text: '98765 43210' }, 'link', { foo: 1 }])).toEqual(['phone_number', 'link', 'rule']);
    expect(matchCodes([{ rule: 1, action: 'hold' }])).toEqual(['rule_1']);
    expect(matchCodes(null)).toEqual([]);
    expect(matchCodes([{ rule: 'has spaces and 9876543210' }])).toEqual([]);
  });
});

describe('audit viewer helpers (SA-91)', () => {
  it('renders only allow-listed coded details', () => {
    const out = detailPhrases({ reason: 'scam_fee', assisted: true, employer: 'uuid', phone: '+919876543210', note: 'free text', purpose: 'verify', created: false, active: true, note_present: true });
    expect(out.join('|')).toContain('Reason: Fee asked from the worker');
    expect(out.join('|')).not.toContain('9876');
    expect(out.join('|')).not.toContain('free text');
    expect(out.join('|')).not.toContain('uuid');
    expect(detailPhrases({ reason: 'has spaces 9876543210' })).toEqual([]);
    expect(detailPhrases(null)).toEqual([]);
  });
  it('filters loaded rows by action and IST day', () => {
    const rows = [
      { id: 3, created_at: '2026-11-24T10:00:00Z', actor_id: 'a', actor_kind: 'admin', action: 'approve_job', target_type: 'job', target_id: 'x', details: null },
      { id: 2, created_at: '2026-11-23T10:00:00Z', actor_id: 'a', actor_kind: 'admin', action: 'remove_job', target_type: 'job', target_id: 'y', details: null },
    ];
    expect(filterRows(rows, 'approve_job', '', '').map((r) => r.id)).toEqual([3]);
    expect(filterRows(rows, '', '2026-11-24', '').map((r) => r.id)).toEqual([3]);
    expect(filterRows(rows, '', '', '2026-11-23').map((r) => r.id)).toEqual([2]);
  });
});

describe('copy table (UX 8 test 24)', () => {
  it('no please and no exclamation mark in any static string', () => {
    for (const v of Object.values(T)) if (typeof v === 'string') { expect(v.toLowerCase()).not.toMatch(/\bplease\b/); expect(v).not.toContain('!'); }
  });
});

describe('cancel reasons screen logic', () => {
  it('maps the five codes and never prints an unknown code', () => {
    expect(['emergency', 'unsafe', 'transport', 'other_job', 'other'].map(cancelReasonLabel)).toEqual(['Medical or family emergency', 'Felt unsafe', 'Transport problem', 'Got another job', 'Other']);
    expect(cancelReasonLabel('new_code')).toBe('Other');
    expect(cancelReasonLabel('constructor')).toBe('Other');
  });
  it('formats hours before the start', () => {
    expect([hoursBefore(0.5), hoursBefore(1), hoursBefore(25.46), hoursBefore(-1), hoursBefore(Number.NaN)]).toEqual(['30 minutes', '1 hour', '25.5 hours', '', '']);
  });
  it('hides phone-like runs in typed text and keeps ordinary numbers', () => {
    expect(redactPhoneRuns('Cook, call +91 98765-43210 now')).toBe('Cook, call (number hidden) now');
    expect(redactPhoneRuns('\u0D6F\u0D6E\u0D6D\u0D6C\u0D6B\u0D6A\u0D69\u0D68\u0D67\u0D66')).toBe('(number hidden)');
    expect(redactPhoneRuns('Hall 2, 150 guests')).toBe('Hall 2, 150 guests');
  });
  it('routes to the cancel reasons screen', () => {
    expect(parseHash('#/cancel-reasons').page).toBe('cancels');
    expect(hashFor('cancels')).toBe('#/cancel-reasons');
  });
});

describe('safety follow-up reveal', () => {
  it('chooses a fixed message by code', () => {
    expect(safetyRevealMessage('RATE_LIMITED')).toContain('limit of 30');
    expect(safetyRevealMessage('NOT_FOUND')).toContain('not available');
    expect(safetyRevealMessage('INVALID_STATE')).toContain('only for a felt unsafe or emergency');
    expect(safetyRevealMessage('NETWORK')).toContain('Could not reach the server');
    expect(safetyRevealMessage('FORBIDDEN')).toBe('Your role cannot do this.');
    expect(safetyRevealMessage('INVALID_PAYLOAD')).toBe('Could not show the number. Code: INVALID_PAYLOAD.');
    expect(safetyRevealMessage('UNKNOWN', 'XX000')).toBe('Could not show the number. Code: XX000.');
  });
  it('has a readable audit label and purpose', () => {
    expect(AUDIT_ACTIONS.reveal_safety_phone).toBe('Revealed worker number (safety)');
    expect(detailPhrases({ purpose: 'safety_follow_up' })).toEqual(['Purpose: safety follow-up']);
  });
});

describe('compensation screen logic (slice 5a)', () => {
  const money = (workers: number, per: number, total: number): string => amountText({ workers, per_worker_inr: per, total_inr: total });
  it('words the amount for none, one, several equal and several different records', () => {
    expect(money(0, 0, 0)).toBe('No money in this case');
    expect(money(1, 200, 200)).toBe('Rs 200');
    expect(money(2, 200, 400)).toBe('Rs 200 each, Rs 400 in total');
    expect(money(2, 300, 500)).toBe('Up to Rs 300 each, Rs 500 in total');
  });
  it('routes to the compensation screen', () => {
    expect(parseHash('#/compensation').page).toBe('compensation');
    expect(hashFor('compensation')).toBe('#/compensation');
  });
  it('has a readable label for every action the server writes to the audit log', () => {
    const dir = join(process.cwd(), '..', 'supabase', 'migrations');
    const sql = readdirSync(dir).map((f) => readFileSync(join(dir, f), 'utf8')).join('\n');
    // every insert statement names the action just before the target type
    const inserts = [...sql.matchAll(/insert into app_private\.audit_log\([^;]*;/g)].map((m) => m[0]).join('\n');
    const written = new Set([...inserts.matchAll(/'([a-z_]+)',\s*'(?:job|user|category|cancel_reason|incident|application|report)'/g)].map((m) => m[1]!));
    for (const a of ['resolve_cancel_review', 'create_category', 'cancel_job', 'counter_mismatch', 'approve_job', 'verify_employer', 'dispute_attendance', 'view_employer_review', 'approve_employer', 'call_attempt', 'resolve_dispute', 'resolve_report', 'report_release', 'report_auto_hold', 'report_founder_ping', 'report_hold_expired', 'report_job_kept_hidden', 'purge_user', 'purge_failed', 'request_account_deletion', 'cancel_account_deletion']) expect([...written]).toContain(a);
    // these two are chosen by a CASE in the insert, so the pattern above cannot see them
    for (const a of ['pause_hiring', 'unpause_hiring']) { expect(sql).toContain(`'${a}'`); expect(AUDIT_ACTIONS[a], a).toBeTruthy(); }
    // the user actions are named 'user_' plus the action
    expect(sql).toContain("'user_' || p_action");
    for (const a of ['ban', 'restore', 'suspend', 'unsuspend']) expect(AUDIT_ACTIONS['user_' + a], a).toBeTruthy();
    for (const a of written) expect(AUDIT_ACTIONS[a], a).toBeTruthy();
  });
  it('words the new audit details and targets', () => {
    expect(detailPhrases({ outcome: 'upheld' })).toEqual(['Decision: money is owed']);
    expect(detailPhrases({ outcome: 'waived' })).toEqual(['Decision: nothing is owed']);
    expect(detailPhrases({ outcome: 'something 9876543210' })).toEqual([]);
    expect(detailPhrases({ tier: 2, reason: 'found_worker_elsewhere', emergency_claimed: true })).toEqual(['Reason: Found a worker elsewhere', 'Emergency claimed']);
    expect(targetText('incident', '0b6f2a10-1111-4222-8333-444455556666')).toBe('review ...6666');
    expect(targetText('cancel_reason', '12')).toBe('cancel reason 12');
    expect(targetText('category', 'catering_waiter')).toBe('category catering_waiter');
    expect(targetText('category', null)).toBe('category');
  });
});

describe('employer approval (D30)', () => {
  const now = Date.parse('2026-12-10T10:00:00Z');
  const at = (hours: number): string => new Date(now + hours * 3_600_000).toISOString();
  it('says Late only when the server does, Due soon within 3 hours, nothing after a decision', () => {
    expect(dueState({ late: true, due_at: at(-1), approval_state: 'waiting' }, now)).toBe('late');
    expect(dueState({ late: false, due_at: at(2), approval_state: 'recheck' }, now)).toBe('soon');
    expect(dueState({ late: false, due_at: at(20), approval_state: 'waiting' }, now)).toBeNull();
    expect(dueState({ late: false, due_at: at(1), approval_state: 'rejected' }, now)).toBeNull();
  });
  it('picks the audited reveal purpose the server accepts', () => {
    expect(revealPurpose({ approval_state: 'waiting', verification_level: 'phone' })).toBe('verify');
    expect(revealPurpose({ approval_state: 'rejected', verification_level: 'phone' })).toBe('verify');
    expect(revealPurpose({ approval_state: 'recheck', verification_level: 'phone' })).toBe('recheck');
    expect(revealPurpose({ approval_state: 'recheck_rejected', verification_level: 'verified' })).toBe('recheck');
    expect(revealPurpose({ approval_state: 'approved', verification_level: 'phone' })).toBe('follow_up');
    expect(revealPurpose({ approval_state: 'rejected', verification_level: 'verified' })).toBe('follow_up');
  });
  it('offers exactly the server reason codes and never prints a raw one', () => {
    expect(REJECT_REASONS.map((r) => r.code)).toEqual(['wrong_details', 'wrong_place', 'cannot_confirm_business', 'unsuitable_business', 'duplicate_account', 'other']);
    expect(PAUSE_REASONS.map((r) => r.code)).toEqual(['complaint', 'safety', 'non_payment', 'suspected_fraud', 'other']);
    expect(FOLLOW_UP_REASONS.map((r) => r.code)).toEqual(['complaint', 'payment', 'safety', 'other']);
    for (const c of ['not_met', 'non_payment', 'suspected_fraud', 'payment', 'wrong_place', 'complaint', 'safety']) expect(reasonLabel(c)).not.toBe(c);
    expect(['waiting', 'approved', 'rejected', 'recheck', 'recheck_rejected'].map(stateLabel)).toEqual(['Waiting', 'Approved', 'Not approved', 'Checking a change', 'Change not approved']);
    expect([typeLabel('event_org'), typeLabel('household'), typeLabel('new_type'), typeLabel(null)]).toEqual(['Event organiser', 'Household', 'Other', 'Not given']);
  });
  it('shows the sentence the employer will read, with the household wording', () => {
    expect(employerSees('cannot_confirm_business', false)).toBe('We could not confirm your business. Check your details.');
    expect(employerSees('cannot_confirm_business', true)).toBe('We could not confirm your home. Check your details.');
    expect(employerSees('wrong_place', true)).toBe('We could not find your place at the pin. Check the pin and address.');
  });
  it('words distances, audit details and the one server hint', () => {
    expect([formatDistance(40), formatDistance(999), formatDistance(1234), formatDistance(-1)]).toEqual(['40 m', '999 m', '1.2 km', '']);
    expect(detailPhrases({ kind: 'change', note_present: true })).toEqual(['Note present', 'Changed details']);
    expect(detailPhrases({ state: 'recheck_rejected' })).toEqual(['State: Change not approved']);
    expect(detailPhrases({ purpose: 'follow_up', reason: 'payment' })).toEqual(['Reason: Payment', 'Purpose: follow up']);
    expect(detailPhrases({ reason: null, note_present: false })).toEqual([]);
    expect(mapError({ message: 'INVALID_STATE', hint: 'employer_not_approved', status: 409 })).toEqual({ code: 'INVALID_STATE', detail: 'employer_not_approved' });
    expect(mapError({ message: 'INVALID_STATE', hint: 'call 9876543210', status: 409 })).toEqual({ code: 'INVALID_STATE', detail: 'INVALID_STATE' });
    expect(mapError({ message: 'STALE_DETAILS', status: 409 }).code).toBe('STALE_DETAILS');
  });
  it('routes to the queue and to one approval page, and only for a real id', () => {
    const id = '10000000-0000-4000-8000-000000000003';
    expect(parseHash(`#/employers/${id}`)).toEqual({ page: 'employers', id });
    expect(hashFor('employers', id)).toBe(`#/employers/${id}`);
    expect(parseHash('#/employers')).toEqual({ page: 'employers', id: null });
    expect(parseHash('#/employers/not-an-id').page).toBe('dashboard');
  });
});

describe('disputes (slice 6)', () => {
  it('words reasons and outcomes and never prints an unknown code', () => {
    expect(['there', 'sent_away', 'wrong_person', 'other'].map(disputeReasonLabel)).toEqual(['I was there', 'The employer sent me away', 'Wrong person marked', 'Another reason']);
    expect([disputeReasonLabel('x 9876543210'), disputeReasonLabel(null), disputeReasonLabel('constructor')]).toEqual(['Another reason', 'Another reason', 'Another reason']);
    expect([disputeOutcomeLabel('upheld'), disputeOutcomeLabel('rejected'), disputeOutcomeLabel('corrected_by_employer')]).toEqual(['Upheld: counted as Came', 'Rejected: No-show stands', 'Closed']);
  });
  it('words the decision in the audit log by action, not by outcome alone', () => {
    expect(detailPhrases({ outcome: 'upheld', note_present: true }, 'resolve_dispute')).toEqual(['Note present', 'Decision: counted as Came']);
    expect(detailPhrases({ outcome: 'rejected' }, 'resolve_dispute')).toEqual(['Decision: No-show stands']);
    expect(detailPhrases({ outcome: 'upheld' }, 'resolve_cancel_review')).toEqual(['Decision: money is owed']);
    expect(AUDIT_ACTIONS.resolve_dispute).toBe('Decided dispute');
    expect(targetText('application', '0b6f2a10-1111-4222-8333-444455556666')).toBe('booking ...6666');
  });
  it('routes to the disputes page', () => {
    expect(parseHash('#/disputes').page).toBe('disputes');
    expect(hashFor('disputes')).toBe('#/disputes');
  });
});

describe('reports and user actions (slice 7)', () => {
  it('words report reasons, outcomes and note codes and never prints an unknown code', () => {
    expect(['scam_or_fee', 'harassment', 'underage', 'no_show_or_nonpayment', 'other'].map(reportReasonLabel)).toEqual(['Scam or fee asked', 'Inappropriate or unsafe', 'Under 18', 'Not paid or no-show', 'Other']);
    expect([reportReasonLabel('x 9876543210'), reportReasonLabel(null)]).toEqual(['Other', 'Other']);
    expect([reportOutcomeLabel('actioned'), reportOutcomeLabel('dismissed'), reportNoteLabel('not_a_violation'), reportNoteLabel(null)]).toEqual(['Acted on', 'Dismissed', 'Not a violation', 'No reason']);
    expect(reportTarget({ target_type: 'job', target_label: 'Cook 98765 43210' })).toBe('Job: Cook (number hidden)');
    expect(reportTarget({ target_type: 'user', target_label: 'Shop' })).toBe('Person: Shop');
  });
  it('checks the days of a suspension like the server', () => {
    expect(['1', '30', ' 7 '].map(validDays)).toEqual([1, 30, 7]);
    expect(['9876543210', '+91 98765 43210', '919876543210', '(+91) 98765-43210'].map(validPhone)).toEqual(Array(4).fill('919876543210'));
    expect(['12345', '5876543210', '+1 2025550123', '98765432100'].map(validPhone)).toEqual([null, null, null, null]);
    expect(['0', '31', '', 'x', '1.5', '-3', '100'].map(validDays)).toEqual([null, null, null, null, null, null, null]);
  });
  it('words the audit details of the new actions', () => {
    expect(detailPhrases({ outcome: 'dismissed', reason: 'underage', note: 'not_a_violation' }, 'resolve_report')).toEqual(['Reason: Under 18', 'Decision: dismissed', 'Why: Not a violation']);
    expect(detailPhrases({ outcome: 'actioned', reason: 'scam_or_fee', note: 'none' }, 'resolve_report')).toEqual(['Reason: Scam or fee asked', 'Decision: acted on']);
    expect(detailPhrases({ reason: 'fee_asked', days: 7 }, 'user_suspend')).toEqual(['Reason: Asked for a fee', '7 days']);
    expect(detailPhrases({ reason: 'scam' }, 'user_ban')).toEqual(['Reason: Scam']);
    expect(detailPhrases({ days: 'x 9876543210' }, 'user_suspend')).toEqual([]);
    expect(['resolve_report', 'report_release', 'report_auto_hold', 'report_founder_ping', 'user_ban', 'user_restore', 'user_suspend', 'user_unsuspend'].map((a) => AUDIT_ACTIONS[a])).not.toContain(undefined);
    expect(targetText('report', '0b6f2a10-1111-4222-8333-444455556666')).toBe('report ...6666');
  });
  it('maps the admin hint to its own answer and routes the pages', () => {
    expect(mapError({ message: 'INVALID_STATE', hint: 'admin', status: 409 })).toEqual({ code: 'INVALID_STATE', detail: 'admin' });
    expect(mapError({ message: 'INVALID_DAYS', status: 422 }).code).toBe('INVALID_DAYS');
    const id = '10000000-0000-4000-8000-000000000003';
    expect(parseHash('#/reports').page).toBe('reports');
    expect(parseHash(`#/user-actions/${id}`)).toEqual({ page: 'useractions', id });
    expect(hashFor('useractions', id)).toBe(`#/user-actions/${id}`);
    expect(hashFor('useractions')).toBe('#/user-actions');
  });
});

describe('D34 admin pages', () => {
  it('words the new audit codes and routes the deletions page', () => {
    for (const a of ['report_job_kept_hidden', 'purge_user', 'purge_failed', 'request_account_deletion', 'cancel_account_deletion', 'flag_minor']) expect(AUDIT_ACTIONS[a], a).toBeTruthy();
    expect(parseHash('#/deletions').page).toBe('deletions');
    expect(hashFor('deletions')).toBe('#/deletions');
  });
  it('says the reported job stays hidden when a job report is acted on', () => {
    expect(T.repActEffect).toContain('stays hidden for good');
    expect(T.repActDoneHidden).toBe('Closed as acted on. The job stays hidden.');
    expect(T.uaMinorEffect).toContain('does not start the erasure');
  });
});
