// The approval page (D30): everything needed on the phone. Address and exact pin are shown ONLY here and every read of this page is
// recorded, so it is read once when opened and never on a timer: after an action the page is updated from the server's answer.
// The pin is shown as numbers to copy; the site never puts a place into a link to another service. No ID documents anywhere.
import {
  approveEmployer, getEmployerReview, logCallAttempt, rejectEmployer, revealPhone, setHiringPause, verifyEmployer,
  type EmployerDetails, type EmployerReview, type RevealPurpose,
} from '../api';
import { T, FINAL_REASONS, FOLLOW_UP_REASONS, PAUSE_REASONS, REJECT_REASONS, employerSees, historyLabel, reasonLabel, stateLabel, typeLabel } from '../lib/copy';
import { clear, el, chip, icon } from '../lib/dom';
import { actionMessage, type ApiCode } from '../lib/errors';
import { formatDistance, formatIst, relative } from '../lib/format';
import type { KeyAction } from '../lib/keys';
import { checkNote, maskPhone, redactPhoneRuns } from '../lib/mask';
import { createPhoneReveal } from '../ui/phoneReveal';
import { button, errorPanel, field, openDialog, pageHead, skeleton, textInput, type Ctx, type DialogHandle } from '../ui/common';

const PHONE_KEY = 'phone';

/** Which audited purpose the server accepts for this employer's number. */
export function revealPurpose(r: Pick<EmployerReview, 'approval_state' | 'verification_level'>): RevealPurpose {
  if (r.approval_state === 'recheck' || r.approval_state === 'recheck_rejected') return 'recheck';
  if ((r.approval_state === 'waiting' || r.approval_state === 'rejected') && r.verification_level !== 'verified') return 'verify';
  return 'follow_up';
}

export function mountEmployerReview(ctx: Ctx, id: string): () => void {
  let data: EmployerReview | null = null;
  let status: 'loading' | 'ready' | 'error' | 'needs_code' | 'gone' = 'loading';
  let disposed = false;
  let followReason = '';
  let notice: { kind: 'success' | 'danger'; text: string } | null = null;
  let ticked = [false, false, false];
  const working = new Set<string>();

  const head = pageHead(T.reviewTitle, () => void load());
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root, el('div', { class: 'toolbar' }, button(T.reviewBack, () => ctx.navigate('employers'), { kind: 'link' }), el('p', { class: 'hint', text: T.reviewRecorded })), body);

  const phones = createPhoneReveal<string>({
    ctx,
    confirmText: T.phoneConfirm,
    openLabel: T.phoneReveal,
    confirmLabel: T.phoneShow,
    openAria: T.phoneRevealFor,
    fetch: () => {
      const purpose = revealPurpose(data!);
      return revealPhone(id, purpose, purpose === 'follow_up' ? followReason : null);
    },
    onFail: (err) => ctx.announce(
      err.apiCode === 'RATE_LIMITED' ? `${T.phoneFail} ${T.errRate}` : err.apiCode === 'INVALID_STATE' ? T.phoneStateChanged : T.phoneFail, 'alert'),
    working,
    render: () => draw(),
    focus: (_k, sel) => body.querySelector<HTMLElement>(`#phone-cell ${sel}`)?.focus(),
  });

  async function load(): Promise<void> {
    if (!data) { status = 'loading'; draw(); }
    head.setRefreshing(true);
    const r = await ctx.guard(() => getEmployerReview(id), { consequential: true });
    if (disposed) return;
    head.setRefreshing(false);
    if (!r.ok) {
      const code = r.error.apiCode;
      if (code === 'NOT_FOUND') { data = null; status = 'gone'; draw(); }
      else if (!data) { status = code === 'REAUTH_REQUIRED' ? 'needs_code' : 'error'; draw(); }
      else { notice = { kind: 'danger', text: actionMessage(code, r.error.detail) }; draw(); }
      return;
    }
    data = r.value;
    status = 'ready';
    ticked = [false, false, false]; // the details may differ from the ones that were checked
    phones.clearAll();
    head.setUpdated(Date.now());
    draw();
  }

  const nameOf = (r: EmployerReview): string => redactPhoneRuns(r.current.business_name || r.contact_name || 'Employer');
  const text = (v: string | null | undefined): string => (v ? redactPhoneRuns(v) : T.notGiven);
  const household = (r: EmployerReview): boolean => (r.pending?.business_type ?? r.current.business_type) === 'household';
  const open = (r: EmployerReview): boolean => r.approval_state === 'waiting' || r.approval_state === 'recheck';

  // ---------- drawing ----------
  function draw(): void {
    clear(body);
    head.summary.textContent = '';
    if (status === 'loading') { body.append(skeleton()); return; }
    if (status === 'error') { body.append(errorPanel(T.errPage, () => void load())); return; }
    if (status === 'needs_code') {
      body.append(el('div', { class: 'panel' }, el('p', { text: T.reviewNeedsCode }), button(T.reviewOpenAgain, () => void load(), { kind: 'primary' })));
      return;
    }
    if (status === 'gone' || !data) { body.append(el('div', { class: 'panel' }, el('p', { text: T.reviewGone }))); return; }
    const r = data;
    head.summary.textContent = nameOf(r);
    if (notice) body.append(el('div', { class: `strip strip-${notice.kind === 'success' ? 'info' : 'danger'}`, attrs: { id: 'review-notice', role: notice.kind === 'success' ? 'status' : 'alert' } }, icon(notice.kind === 'success' ? 'check' : 'alert'), ' ', notice.text));
    body.append(statusPanel(r), detailsPanel(r));
    if (r.pending) body.append(changePanel(r, r.pending));
    if (r.approval_state !== 'approved') body.append(decidePanel(r));
    body.append(hiringPanel(r), historyPanel(r));
  }

  const panel = (title: string, ...children: Array<Node | null>): HTMLElement =>
    el('section', { class: 'panel', attrs: { 'aria-label': title } }, el('h2', { text: title }), ...children);

  function statusPanel(r: EmployerReview): HTMLElement {
    const kind = r.approval_state === 'approved' ? 'success' : open(r) ? 'info' : 'danger';
    return el('section', { class: 'panel', attrs: { 'aria-label': stateLabel(r.approval_state) } },
      el('p', {}, chip(kind, stateLabel(r.approval_state), open(r) ? 'clock' : undefined), r.hiring_paused ? ' ' : null, r.hiring_paused ? chip('danger', T.empPaused, 'lock') : null),
      r.reason_code ? el('p', { text: T.reviewReason(reasonLabel(r.reason_code)) }) : null,
      open(r) ? el('p', { text: `${T.reviewSince(relative(Date.now() - new Date(r.submitted_at).getTime()))}${r.due_at ? ` ${T.reviewCallBy(formatIst(r.due_at))}` : ''}` }) : null,
      r.call_attempts > 0 ? el('p', { text: `${T.empNoAnswer(r.call_attempts)}.${r.last_call_attempt_at ? ` ${T.callLast(formatIst(r.last_call_attempt_at))}` : ''}` }) : null);
  }

  function pin(d: EmployerDetails, which: string): Node {
    if (d.lat === null || d.lng === null) return document.createTextNode(T.notGiven);
    const value = `${d.lat.toFixed(6)}, ${d.lng.toFixed(6)}`;
    return el('span', {}, el('code', { class: 'pin', text: value }), ' ',
      button(T.pinCopy, () => void copyPin(value), { kind: 'link', label: T.pinCopyFor(which) }));
  }
  async function copyPin(value: string): Promise<void> {
    try { await navigator.clipboard.writeText(value); ctx.announce(T.pinCopied); } catch { ctx.announce(T.errUnknown('CLIPBOARD'), 'alert'); }
  }

  function detailsPanel(r: EmployerReview): HTMLElement {
    const rows: Array<[string, Node | string]> = [
      [T.reviewName, text(r.current.business_name)],
      [T.reviewType, typeLabel(r.current.business_type)],
      [T.reviewContact, text(r.contact_name)],
      [T.reviewArea, r.current.area_name ?? T.notGiven],
      [T.reviewAddress, el('span', { class: 'pre', text: text(r.current.address_text) })],
      [T.reviewPin, pin(r.current, T.pinApproved)],
      [T.reviewPhone, phoneCell(r)],
      [T.reviewSignedUp, formatIst(r.signed_up_at)],
      [T.reviewMet, r.verification_level === 'verified' ? T.yes : T.no],
    ];
    return panel(r.pending ? T.reviewDetailsApproved : T.reviewDetails,
      el('dl', { class: 'facts' }, ...rows.flatMap(([k, v]) => [el('dt', { text: k }), el('dd', {}, v)])),
      el('p', { class: 'hint', text: T.pinHint }));
  }

  function phoneCell(r: EmployerReview): Node {
    const followUp = revealPurpose(r) === 'follow_up';
    const masked = r.phone_masked ? maskPhone(r.phone_masked) : '';
    const wrap = el('div', { attrs: { id: 'phone-cell' } });
    if (followUp) {
      const pick = el('select', { class: 'input', attrs: { id: 'follow-reason' } }, el('option', { text: '', attrs: { value: '' } }),
        ...FOLLOW_UP_REASONS.map((x) => el('option', { text: x.label, attrs: { value: x.code } })));
      pick.value = followReason;
      pick.addEventListener('change', () => { followReason = pick.value; phones.clearAll(); draw(); body.querySelector<HTMLElement>('#follow-reason')?.focus(); });
      wrap.append(field(T.phoneFollowReason, pick).root);
    }
    wrap.append(followUp && !followReason
      ? el('div', { class: 'phone' }, el('span', { class: 'phone-masked', text: masked }), el('span', { class: 'sub', text: T.phoneFollowPick }))
      : phones.cell(PHONE_KEY, nameOf(r), masked));
    return wrap;
  }

  function changePanel(r: EmployerReview, now: EmployerDetails): HTMLElement {
    const changed = new Set(r.changed_fields);
    const address = (d: EmployerDetails): Node => el('span', { class: 'pre', text: `${text(d.address_text)}${d.area_name ? `\n${d.area_name}` : ''}` });
    const rows: Array<[string, string, Node | string, Node | string]> = [
      ['name', T.reviewName, text(r.current.business_name), text(now.business_name)],
      ['business_type', T.reviewType, typeLabel(r.current.business_type), typeLabel(now.business_type)],
      ['address', T.reviewAddress, address(r.current), address(now)],
      ['place', T.reviewPin, pin(r.current, T.pinApproved), pin(now, T.pinNew)],
    ];
    const table = el('table', { class: 'table' }, el('caption', { class: 'sr-only', text: T.changeTitle }),
      el('thead', {}, el('tr', {}, ...[T.changeField, T.changeBefore, T.changeAfter].map((h) => el('th', { text: h, attrs: { scope: 'col' } })))),
      el('tbody', {}, ...rows.map(([key, labelText, before, after]) => el('tr', { class: changed.has(key) ? 'row-changed' : '', attrs: { 'data-field': key } },
        el('th', { attrs: { scope: 'row' } }, labelText, changed.has(key) ? el('span', { class: 'sub' }, chip('warning', T.changeMark)) : null),
        el('td', {}, before),
        el('td', {}, after, key === 'place' && r.pin_moved_m !== null ? el('span', { class: 'sub', text: T.changeMoved(formatDistance(r.pin_moved_m)) }) : null)))));
    return panel(T.changeTitle, el('div', { class: 'table-wrap', attrs: { tabindex: '0', role: 'region', 'aria-label': T.changeTitle } }, table));
  }

  function decidePanel(r: EmployerReview): HTMLElement {
    const home = household(r);
    const busy = working.has('decide');
    const approve = button(T.approveEmployer, () => openApprove(r), { kind: 'primary', id: 'approve-employer', disabled: busy || !ticked.every(Boolean) });
    const hint = el('p', { class: 'hint', text: T.checkNeeded, attrs: { hidden: ticked.every(Boolean) } });
    const items = (home ? [T.checkHome1, T.checkHome2, T.checkHome3] : [T.checkBusiness1, T.checkBusiness2, T.checkBusiness3]).map((label, i) => {
      const box = el('input', { attrs: { type: 'checkbox', id: `check-${i}` } });
      box.checked = ticked[i] === true;
      box.addEventListener('change', () => { ticked[i] = box.checked; approve.disabled = !ticked.every(Boolean); hint.hidden = ticked.every(Boolean); });
      return el('div', { class: 'check' }, box, el('label', { text: label, attrs: { for: `check-${i}` } }));
    });
    return panel(T.checkTitle, el('p', { text: T.checkIntro }), ...items, el('p', { class: 'strong', text: T.checkNoId }), hint,
      el('div', { class: 'actions' }, approve,
        open(r) ? button(T.rejectButton, () => openReject(r), { kind: 'secondary', id: 'reject-employer', disabled: busy }) : null,
        open(r) ? button(T.callMissed, () => void missed(), { kind: 'secondary', id: 'call-missed', disabled: busy }) : null),
      open(r) ? el('p', { class: 'hint', text: r.call_attempts >= 3 ? T.callThree : T.callRule }) : null);
  }

  function hiringPanel(r: EmployerReview): HTMLElement {
    const busy = working.has('hiring');
    return panel(T.hiringTitle, el('p', { text: T.hiringCounts(r.live_jobs, r.confirmed_workers) }),
      r.hiring_paused ? el('p', { text: T.pausedBecause(reasonLabel(r.pause_reason ?? 'other')) }) : null,
      el('div', { class: 'actions' },
        r.hiring_paused ? button(T.unpauseButton, () => openUnpause(r), { kind: 'secondary', id: 'unpause', disabled: busy })
          : button(T.pauseButton, () => openPause(r), { kind: 'danger', id: 'pause', disabled: busy }),
        // met in person also approves; while a change waits it is decided above, not here
        r.verification_level !== 'verified' && r.approval_state !== 'recheck' && r.approval_state !== 'recheck_rejected'
          ? button(T.verifyButton, () => openVerify(r), { kind: 'secondary', id: 'met-in-person' }) : null));
  }

  function historyPanel(r: EmployerReview): HTMLElement {
    return panel(T.historyTitle, r.history.length
      ? el('ul', { class: 'history' }, ...r.history.map((h) => el('li', {}, el('time', { text: formatIst(h.at), attrs: { datetime: h.at } }),
        ` ${historyLabel(h.decision)}${h.reason_code ? `. ${T.reviewReason(reasonLabel(h.reason_code))}` : ''}`)))
      : el('p', { class: 'hint', text: T.historyEmpty }));
  }

  // ---------- actions ----------
  const added = (decision: string, reason: string | null = null): EmployerReview['history'] =>
    [{ decision, reason_code: reason, at: new Date().toISOString() }, ...(data?.history ?? [])];

  function done(message: string): void {
    notice = { kind: 'success', text: message };
    ctx.announce(message);
    draw();
    head.h1.focus();
  }

  /** The request moved under us: say so and read it again (a new, recorded view). */
  function changedUnderUs(code: ApiCode): void {
    notice = { kind: 'danger', text: code === 'STALE_DETAILS' ? T.errStale : T.errReviewChanged };
    void load();
  }

  /** Runs a dialog's call with the shared error handling. Returns the value, or undefined when it did not happen. */
  async function submitDialog<V>(h: DialogHandle, msg: HTMLElement, fn: () => Promise<V>): Promise<V | undefined> {
    msg.textContent = '';
    h.setBusy(true);
    const r = await ctx.guard(fn, { consequential: true });
    if (disposed) return undefined;
    if (r.ok) { h.close(); return r.value; }
    h.setBusy(false);
    const code = r.error.apiCode;
    if (code === 'STALE_DETAILS' || code === 'INVALID_STATE' || code === 'NOT_FOUND') { h.close(); changedUnderUs(code); return undefined; }
    msg.textContent = code === 'INVALID_NOTE' ? T.noteHasNumber : actionMessage(code, r.error.detail);
    return undefined;
  }

  function noteField(label: string): { root: HTMLElement; value(): string | null; check(): boolean } {
    const input = textInput({ maxlength: 64 });
    const f = field(label, input);
    input.addEventListener('input', () => { f.error.textContent = ''; });
    return {
      root: f.root,
      value: () => input.value.trim() || null,
      check: () => {
        const p = checkNote(input.value, { required: false });
        f.error.textContent = p === 'number' ? T.noteHasNumber : p === 'long' ? T.noteTooLong : p ? T.noteTooShort : '';
        return !p;
      },
    };
  }

  const dialogButtons = (h: DialogHandle, confirm: HTMLButtonElement): HTMLElement =>
    el('div', { class: 'dialog-actions' }, button(T.cancel, () => h.close(), { kind: 'secondary' }), confirm);

  function openApprove(r: EmployerReview): void {
    const note = noteField(T.verifyNote);
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    openDialog({
      title: T.approveEmployerTitle(nameOf(r)),
      build(b, h) {
        b.append(el('p', { text: r.pending ? T.approveEmployerChange : T.approveEmployerNew }), note.root, msg,
          dialogButtons(h, button(T.approveEmployerConfirm, () => void submit(h), { kind: 'primary', id: 'approve-confirm' })));
      },
    });
    async function submit(h: DialogHandle): Promise<void> {
      if (!note.check()) return;
      const v = await submitDialog(h, msg, () => approveEmployer(id, r.details_version, note.value()));
      if (!v || !data) return;
      if (v.changed === false) { data = { ...data, approval_state: 'approved' }; done(T.approveEmployerAlready); return; }
      data = { ...data, approval_state: 'approved', reason_code: null, current: data.pending ?? data.current, pending: null, changed_fields: [], pin_moved_m: null, history: added('approved') };
      done(T.approveEmployerDone);
    }
  }

  function openReject(r: EmployerReview): void {
    const reason = el('select', { class: 'input', attrs: { id: 'reject-reason' } }, el('option', { text: '', attrs: { value: '' } }), ...REJECT_REASONS.map((x) => el('option', { text: x.label, attrs: { value: x.code } })));
    const rf = field(T.rejectReason, reason);
    const sees = el('p', { class: 'strip strip-info', attrs: { hidden: true, id: 'reject-preview' } });
    const final = el('p', { class: 'hint', text: T.rejectFinal, attrs: { hidden: true } });
    reason.addEventListener('change', () => {
      rf.error.textContent = '';
      sees.hidden = !reason.value;
      sees.textContent = reason.value ? T.rejectTheySee(employerSees(reason.value, household(r))) : '';
      final.hidden = !FINAL_REASONS.has(reason.value);
    });
    const note = noteField(T.rejectNote);
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    openDialog({
      title: T.rejectTitle(nameOf(r)),
      build(b, h) {
        b.append(el('p', { text: r.pending ? T.rejectBodyChange : T.rejectBodyNew }), rf.root, sees, final, note.root, msg,
          dialogButtons(h, button(T.rejectConfirm, () => void submit(h), { kind: 'danger', id: 'reject-confirm' })));
      },
      focus: () => reason,
    });
    async function submit(h: DialogHandle): Promise<void> {
      if (!reason.value) { rf.error.textContent = T.removeReasonNeeded; return; }
      if (!note.check()) return;
      const code = reason.value;
      const v = await submitDialog(h, msg, () => rejectEmployer(id, code, note.value(), r.details_version));
      if (!v || !data) return;
      data = { ...data, approval_state: v.approval_state, reason_code: code, history: added('rejected', code) };
      done(T.rejectDone);
    }
  }

  async function missed(): Promise<void> {
    if (working.has('decide')) return;
    working.add('decide');
    draw();
    const r = await ctx.guard(() => logCallAttempt(id), { consequential: false });
    working.delete('decide');
    if (disposed || !data) return;
    if (!r.ok) {
      const code = r.error.apiCode;
      if (code === 'INVALID_STATE' || code === 'NOT_FOUND') { changedUnderUs(code); return; }
      notice = { kind: 'danger', text: actionMessage(code, r.error.detail) };
      draw();
      return;
    }
    data = { ...data, call_attempts: r.value.call_attempts, last_call_attempt_at: new Date().toISOString(), history: added('no_answer') };
    done(T.callMissedDone(r.value.call_attempts));
    body.querySelector<HTMLElement>('#call-missed')?.focus();
  }

  function openPause(r: EmployerReview): void {
    const reason = el('select', { class: 'input', attrs: { id: 'pause-reason' } }, el('option', { text: '', attrs: { value: '' } }), ...PAUSE_REASONS.map((x) => el('option', { text: x.label, attrs: { value: x.code } })));
    const rf = field(T.pauseReason, reason);
    reason.addEventListener('change', () => { rf.error.textContent = ''; });
    const note = noteField(T.pauseNote);
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    openDialog({
      title: T.pauseTitle(nameOf(r)),
      build(b, h) {
        b.append(el('p', { text: T.pauseBody }), el('p', { class: 'strong', text: T.hiringCounts(r.live_jobs, r.confirmed_workers) }), rf.root, note.root, msg,
          dialogButtons(h, button(T.pauseConfirm, () => void submit(h), { kind: 'danger', id: 'pause-confirm' })));
      },
      focus: () => reason,
    });
    async function submit(h: DialogHandle): Promise<void> {
      rf.error.textContent = '';
      if (!reason.value) { rf.error.textContent = T.removeReasonNeeded; return; }
      if (!note.check()) return;
      const code = reason.value;
      const v = await submitDialog(h, msg, () => setHiringPause(id, true, code, note.value()));
      if (!v || !data) return;
      data = { ...data, hiring_paused: true, pause_reason: v.changed ? code : data.pause_reason, live_jobs: v.live_jobs, confirmed_workers: v.confirmed_workers };
      done(v.changed ? T.pauseDone : T.pauseAlready);
    }
  }

  function openUnpause(r: EmployerReview): void {
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    openDialog({
      title: T.unpauseTitle(nameOf(r)),
      build(b, h) {
        b.append(el('p', { text: T.unpauseBody }), msg, dialogButtons(h, button(T.unpauseConfirm, () => void submit(h), { kind: 'primary', id: 'unpause-confirm' })));
      },
    });
    async function submit(h: DialogHandle): Promise<void> {
      const v = await submitDialog(h, msg, () => setHiringPause(id, false, null, null));
      if (!v || !data) return;
      data = { ...data, hiring_paused: false, pause_reason: null, live_jobs: v.live_jobs, confirmed_workers: v.confirmed_workers };
      done(v.changed ? T.unpauseDone : T.pauseAlready);
    }
  }

  function openVerify(r: EmployerReview): void {
    const assisted = el('input', { attrs: { type: 'checkbox', id: 'v-assisted' } });
    const note = noteField(T.verifyNote);
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    openDialog({
      title: T.verifyTitle(nameOf(r)),
      build(b, h) {
        b.append(el('p', { text: T.verifyEffects }), el('p', { class: 'hint', text: T.verifyNoUndo }),
          el('div', { class: 'check' }, assisted, el('label', { text: T.verifyAssisted, attrs: { for: 'v-assisted' } })), note.root, msg,
          dialogButtons(h, button(T.verifyConfirm, () => void submit(h), { kind: 'primary', id: 'verify-confirm' })));
      },
    });
    async function submit(h: DialogHandle): Promise<void> {
      if (!note.check()) return;
      const v = await submitDialog(h, msg, () => verifyEmployer(id, note.value(), assisted.checked));
      if (!v || !data) return;
      data = { ...data, verification_level: 'verified', approval_state: 'approved', reason_code: null, history: v.changed === false ? data.history : added('verified') };
      done(v.changed === false ? T.verifyAlready : T.verifyDone(nameOf(r)));
    }
  }

  ctx.setKeyHandler((a: KeyAction) => {
    // only the reveal has a key here; deciding is always a deliberate press
    if (a.type === 'reveal' && data && (revealPurpose(data) !== 'follow_up' || followReason)) phones.ask(PHONE_KEY);
  });

  void load();
  return () => { disposed = true; data = null; phones.dispose(); ctx.setKeyHandler(null); };
}
