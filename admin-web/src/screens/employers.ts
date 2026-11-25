// Employer verification queue (SA-60 to SA-64, SA-41): verify, reject with a short note, audited phone reveal that re-masks after 30 s.
import { listEmployers, verifyEmployer, rejectEmployer, revealPhone, type EmployerItem } from '../api';
import { T, REJECT_REASONS } from '../lib/copy';
import { clear, el, chip } from '../lib/dom';
import { actionMessage } from '../lib/errors';
import { relative } from '../lib/format';
import type { KeyAction } from '../lib/keys';
import { checkNote, maskPhone } from '../lib/mask';
import { button, emptyState, errorPanel, field, openDialog, pageHead, skeleton, startPoller, textInput, type Ctx } from '../ui/common';

const REVEAL_MS = 30_000;
const LIMIT = 100;

export function mountEmployers(ctx: Ctx): () => void {
  let items: EmployerItem[] = [];
  let status: 'loading' | 'ready' | 'error' = 'loading';
  let selected = 0;
  let confirming: string | null = null; // employer id with the inline reveal confirm open
  const working = new Set<string>();
  const revealed = new Map<string, { phone: string; timer: number }>();
  let loadedOnce = false;
  let disposed = false;

  const head = pageHead(T.empTitle, () => void load(true));
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root, body);

  const clearReveals = (): void => {
    for (const r of revealed.values()) window.clearTimeout(r.timer);
    revealed.clear();
    confirming = null;
    if (!disposed) render();
  };
  const offSensitive = ctx.onSensitiveClear(clearReveals);

  async function load(manual = false): Promise<void> {
    if (!loadedOnce) { status = 'loading'; render(); }
    head.setRefreshing(true);
    const r = await ctx.guard(() => listEmployers(LIMIT), { consequential: false });
    head.setRefreshing(false);
    if (disposed) return;
    if (!r.ok) {
      if (!loadedOnce) { status = 'error'; render(); }
      if (manual) ctx.announce(actionMessage(r.error.apiCode, r.error.detail), 'alert');
      return;
    }
    const sig = (x: EmployerItem[]): string => x.map((e) => e.employer_id + e.held_jobs).join(",");
    const same = loadedOnce && sig(items) === sig(r.value);
    items = r.value;
    loadedOnce = true;
    status = 'ready';
    selected = Math.min(selected, Math.max(0, items.length - 1));
    head.setUpdated(Date.now());
    ctx.setCounts({ employers: items.length });
    if (!same) render();
  }

  function summary(): string {
    if (!items.length) return '';
    const oldest = Date.now() - new Date(items[0]!.signed_up_at).getTime();
    return items.length >= LIMIT ? `${T.empSummaryCapped(LIMIT)} Oldest has waited ${relative(oldest)}.` : T.empSummary(items.length, relative(oldest));
  }

  function render(): void {
    clear(body);
    head.summary.textContent = status === 'ready' ? summary() : '';
    if (status === 'loading') { body.append(skeleton()); return; }
    if (status === 'error') { body.append(errorPanel(T.errPage, () => void load(true))); return; }
    if (!items.length) { body.append(emptyState(T.empEmpty, T.empEmptyHint)); return; }
    const table = el('table', { class: 'table' },
      el('caption', { class: 'sr-only', text: T.empTitle }),
      el('thead', {}, el('tr', {}, ...[T.empColBusiness, T.empColType, T.empColArea, T.empColJoined, T.empColPhone, T.empColWaiting, T.empColActions].map((h) => el('th', { text: h, attrs: { scope: 'col' } })))));
    const tbody = el('tbody');
    items.forEach((it, i) => tbody.append(row(it, i)));
    table.append(tbody);
    body.append(el('div', { class: 'table-wrap', attrs: { tabindex: '0', role: 'region', 'aria-label': T.empTitle } }, table), el('p', { class: 'hint kb-hint', text: T.shortcutsHint }));
  }

  function label(it: EmployerItem): string { return it.display_label || it.business_name || 'Employer'; }

  function row(it: EmployerItem, i: number): HTMLElement {
    const name = label(it);
    const busy = working.has(it.employer_id);
    const waiting = Date.now() - new Date(it.signed_up_at).getTime();
    const tr = el('tr', { class: i === selected ? 'row-selected' : '', attrs: { 'data-id': it.employer_id, tabindex: i === selected ? '0' : '-1', 'aria-current': i === selected ? 'true' : null } },
      el('th', { attrs: { scope: 'row' } }, el('span', { class: 'strong', text: name }), it.held_jobs > 0 ? el('span', { class: 'sub' }, chip('info', T.empJobsHeld(it.held_jobs))) : null),
      el('td', { text: it.business_type ?? '' }),
      el('td', { text: it.area_id === null || it.area_id === undefined ? '' : `Area ${it.area_id}` }),
      el('td', {}, it.assisted_onboarding ? T.empJoinedAssisted : T.empJoinedSelf, el('span', { class: 'sub', text: it.assisted_onboarding ? T.empAssistedYes : T.empAssistedNo })),
      el('td', {}, phoneCell(it, name, busy)),
      el('td', {}, el('time', { text: relative(waiting), attrs: { datetime: it.signed_up_at, title: it.signed_up_at } })),
      el('td', {}, el('div', { class: 'actions' },
        button(T.verifyButton, () => openVerify(it), { kind: 'primary', label: T.verifyFor(name), disabled: busy }),
        button(T.rejectButton, () => openReject(it), { kind: 'secondary', label: T.rejectFor(name), disabled: busy }),
        busy ? el('span', { class: 'sub', text: T.working }) : null)),
    );
    tr.addEventListener('focus', () => { selected = i; }, true);
    return tr;
  }

  function phoneCell(it: EmployerItem, name: string, busy: boolean): Node {
    const r = revealed.get(it.employer_id);
    if (r) {
      return el('div', { class: 'phone' },
        el('span', { class: 'phone-full', text: r.phone, attrs: { 'data-revealed': 'true' } }),
        el('span', { class: 'sub', text: T.phoneShown }),
        el('div', { class: 'inline-actions' },
          button(T.phoneCopy, () => void copyPhone(r.phone), { kind: 'secondary' }),
          button(T.phoneHide, () => hide(it.employer_id), { kind: 'secondary', label: `${T.phoneHide}: ${name}` })));
    }
    if (confirming === it.employer_id) {
      return el('div', { class: 'phone-confirm', attrs: { role: 'group', 'aria-label': T.phoneConfirm } },
        el('span', { text: T.phoneConfirm }),
        el('div', { class: 'inline-actions' },
          button(T.phoneShow, () => void doReveal(it), { kind: 'primary', label: `${T.phoneShow}: ${name}`, disabled: busy }),
          button(T.cancel, () => { confirming = null; render(); focusRow(it.employer_id, '.phone button'); }, { kind: 'secondary' })));
    }
    return el('div', { class: 'phone' },
      el('span', { class: 'phone-masked', text: it.phone_masked ? maskPhone(it.phone_masked) : '' }),
      button(T.phoneReveal, () => { confirming = it.employer_id; render(); focusRow(it.employer_id, '.phone-confirm button'); }, { kind: 'link', label: T.phoneRevealFor(name), disabled: busy }));
  }

  function focusRow(id: string, sel?: string): void {
    const tr = body.querySelector<HTMLElement>(`tr[data-id="${CSS.escape(id)}"]`);
    (sel ? tr?.querySelector<HTMLElement>(sel) : tr)?.focus();
  }

  function hide(id: string): void {
    const r = revealed.get(id);
    if (r) window.clearTimeout(r.timer);
    revealed.delete(id);
    render();
    focusRow(id, '.phone button');
  }

  async function copyPhone(p: string): Promise<void> {
    try { await navigator.clipboard.writeText(p); ctx.announce(T.phoneCopied); } catch { ctx.announce(T.errUnknown('CLIPBOARD'), 'alert'); }
  }

  async function doReveal(it: EmployerItem): Promise<void> {
    if (working.has(it.employer_id)) return;
    working.add(it.employer_id);
    render();
    const r = await ctx.guard(() => revealPhone(it.employer_id), { consequential: true });
    working.delete(it.employer_id);
    confirming = null;
    if (disposed) return;
    if (!r.ok) {
      ctx.announce(r.error.apiCode === 'RATE_LIMITED' ? `${T.phoneFail} ${T.errRate}` : T.phoneFail, 'alert');
      render();
      focusRow(it.employer_id, '.phone button');
      return;
    }
    const timer = window.setTimeout(() => hide(it.employer_id), REVEAL_MS);
    revealed.set(it.employer_id, { phone: r.value, timer });
    ctx.announce(T.phoneShown);
    render();
    focusRow(it.employer_id, '.phone button');
  }

  function afterRemoved(id: string): void {
    const idx = items.findIndex((x) => x.employer_id === id);
    items = items.filter((x) => x.employer_id !== id);
    const r = revealed.get(id);
    if (r) { window.clearTimeout(r.timer); revealed.delete(id); }
    selected = Math.min(idx, items.length - 1);
    ctx.setCounts({ employers: items.length });
    render();
    const next = items[selected];
    if (next) focusRow(next.employer_id);
    else (body.querySelector<HTMLElement>('.empty-title') ?? head.h1).focus();
  }

  function openVerify(it: EmployerItem): void {
    const name = label(it);
    const assisted = el('input', { attrs: { type: 'checkbox', id: 'v-assisted' } });
    assisted.checked = it.assisted_onboarding;
    const note = textInput({ maxlength: 64 });
    const nf = field(T.verifyNote, note);
    const count = el('p', { class: 'hint', text: T.noteCount(0) });
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    note.addEventListener('input', () => { count.textContent = T.noteCount(note.value.length); nf.error.textContent = ''; });
    openDialog({
      title: T.verifyTitle(name),
      build(b, h) {
        b.append(el('p', { text: T.verifyEffects }), el('p', { class: 'hint', text: T.verifyNoUndo }),
          el('div', { class: 'check' }, assisted, el('label', { text: T.verifyAssisted, attrs: { for: 'v-assisted' } })), nf.root, count, msg,
          el('div', { class: 'dialog-actions' },
            button(T.cancel, () => h.close(), { kind: 'secondary' }),
            button(T.verifyConfirm, () => void submit(h), { kind: 'primary', id: 'verify-confirm' })));
        note.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); void submit(h); } });
      },
      focus: () => note,
    });
    async function submit(h: { close(): void; setBusy(b: boolean): void }): Promise<void> {
      if (working.has(it.employer_id)) return;
      const problem = checkNote(note.value, { required: false });
      if (problem) { nf.error.textContent = problem === 'number' ? T.noteHasNumber : problem === 'long' ? T.noteTooLong : T.noteTooShort; return; }
      working.add(it.employer_id);
      h.setBusy(true);
      const r = await ctx.guard(() => verifyEmployer(it.employer_id, note.value.trim() || null, assisted.checked), { consequential: true });
      working.delete(it.employer_id);
      if (disposed) return;
      if (!r.ok) {
        h.setBusy(false);
        msg.textContent = r.error.apiCode === 'INVALID_NOTE' ? T.noteHasNumber : actionMessage(r.error.apiCode, r.error.detail);
        return;
      }
      h.close();
      ctx.announce(r.value.changed === false ? T.verifyAlready : T.verifyDone(name));
      afterRemoved(it.employer_id);
    }
  }

  function openReject(it: EmployerItem): void {
    const name = label(it);
    const reason = el('select', { class: 'input', attrs: { id: 'r-reason' } }, el('option', { text: '', attrs: { value: '' } }), ...REJECT_REASONS.map((r) => el('option', { text: r.label, attrs: { value: r.code } })));
    const rf = field(T.rejectReason, reason);
    const note = textInput({ maxlength: 64 });
    const nf = field(T.rejectNote, note);
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    openDialog({
      title: T.rejectTitle(name),
      build(b, h) {
        b.append(el('p', { text: T.rejectBody }), rf.root, nf.root, msg,
          el('div', { class: 'dialog-actions' },
            button(T.cancel, () => h.close(), { kind: 'secondary' }),
            button(T.rejectConfirm, () => void submit(h), { kind: 'danger', id: 'reject-confirm' })));
      },
      focus: () => reason,
    });
    async function submit(h: { close(): void; setBusy(b: boolean): void }): Promise<void> {
      if (working.has(it.employer_id)) return;
      rf.error.textContent = ''; nf.error.textContent = '';
      if (!reason.value) { rf.error.textContent = T.removeReasonNeeded; return; }
      const problem = checkNote(note.value, { required: true });
      if (problem) { nf.error.textContent = problem === 'number' ? T.noteHasNumber : problem === 'long' ? T.noteTooLong : T.noteTooShort; return; }
      working.add(it.employer_id);
      h.setBusy(true);
      const r = await ctx.guard(() => rejectEmployer(it.employer_id, reason.value, note.value.trim()), { consequential: true });
      working.delete(it.employer_id);
      if (disposed) return;
      if (!r.ok) {
        h.setBusy(false);
        msg.textContent = r.error.apiCode === 'INVALID_NOTE' ? T.noteHasNumber : actionMessage(r.error.apiCode, r.error.detail);
        return;
      }
      h.close();
      ctx.announce(T.rejectDone(name));
      afterRemoved(it.employer_id);
    }
  }

  function onKey(a: KeyAction): void {
    const cur = items[selected];
    if (a.type === 'move') {
      if (!items.length) return;
      selected = Math.max(0, Math.min(items.length - 1, selected + a.dir));
      render();
      const n = items[selected];
      if (n) focusRow(n.employer_id);
    } else if (!cur) return;
    else if (a.type === 'approve') openVerify(cur);
    else if (a.type === 'remove') openReject(cur);
    else if (a.type === 'reveal') { if (!revealed.has(cur.employer_id)) { confirming = cur.employer_id; render(); focusRow(cur.employer_id, '.phone-confirm button'); } }
  }
  ctx.setKeyHandler(onKey);

  void load();
  const stopPoll = startPoller(() => void load());
  return () => {
    disposed = true;
    stopPoll();
    offSensitive();
    for (const r of revealed.values()) window.clearTimeout(r.timer);
    revealed.clear();
    ctx.setKeyHandler(null);
  };
}
