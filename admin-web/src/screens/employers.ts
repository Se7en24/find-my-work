// Employers to approve (D30, SA-60): new employers and changed details, longest waiting first. Deciding, calling and revealing the number
// happen on the approval page (employerReview.ts). The list carries a masked phone at most and this screen does not show it.
import { listApprovalQueue, type EmployerItem, type QueueFilter } from '../api';
import { T, reasonLabel, typeLabel } from '../lib/copy';
import { clear, el, chip } from '../lib/dom';
import { actionMessage } from '../lib/errors';
import { formatIst, relative } from '../lib/format';
import type { KeyAction } from '../lib/keys';
import { redactPhoneRuns } from '../lib/mask';
import { button, emptyState, errorPanel, field, pageHead, skeleton, startPoller, textInput, type Ctx } from '../ui/common';

const LIMIT = 100;
const SOON_MS = 3 * 3_600_000;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const FILTERS: ReadonlyArray<[string, string]> = [['', T.empFilterAll], ['new', T.empFilterNew], ['changed', T.empFilterChanged], ['no_answer', T.empFilterNoAnswer], ['rejected', T.empFilterRejected]];

/** "Late" and "Due soon" are words; null means the call is not due yet. Only the server says that a request is late. */
export function dueState(it: Pick<EmployerItem, 'late' | 'due_at' | 'approval_state'>, now: number): 'late' | 'soon' | null {
  if (it.approval_state !== 'waiting' && it.approval_state !== 'recheck') return null;
  if (it.late) return 'late';
  return it.due_at && new Date(it.due_at).getTime() - now < SOON_MS ? 'soon' : null;
}

export function mountEmployers(ctx: Ctx): () => void {
  let items: EmployerItem[] = [];
  let next: string | null = null;
  let status: 'loading' | 'ready' | 'error' = 'loading';
  let selected = 0;
  let disposed = false;
  let seq = 0; // an answer for an older list (filter changed) is dropped
  let extraPages = false;

  const head = pageHead(T.empTitle, () => void load(true));
  const filter = el('select', { class: 'input', attrs: { id: 'queue-filter' } }, ...FILTERS.map(([v, l]) => el('option', { text: l, attrs: { value: v } })));
  const byId = textInput({ maxlength: 36 });
  const byIdField = field(T.empById, byId, T.empByIdHint);
  const open = el('form', { class: 'filters' }, byIdField.root, button(T.empByIdButton, null, { kind: 'secondary', type: 'submit' }));
  open.addEventListener('submit', (e) => {
    e.preventDefault();
    const id = byId.value.trim().toLowerCase();
    if (!UUID.test(id)) { byIdField.error.textContent = T.empByIdBad; return; }
    ctx.navigate('employers', id);
  });
  const toolbar = el('div', { class: 'toolbar' }, el('p', { class: 'hint', text: T.empIntro }), el('div', { class: 'filters' }, field(T.empFilter, filter).root));
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root, toolbar, body, el('div', { class: 'panel by-id' }, open));
  filter.addEventListener('change', () => { status = 'loading'; items = []; next = null; selected = 0; render(); void load(); });

  const chosen = (): QueueFilter | null => (filter.value || null) as QueueFilter | null;
  const signature = (x: EmployerItem[], more: string | null): string =>
    `${x.map((e) => [e.employer_id, e.approval_state, e.details_version, e.call_attempts, e.late, e.hiring_paused, e.held_jobs].join(':')).join(',')}|${more ?? ''}`;

  async function load(manual = false): Promise<void> {
    const mine = ++seq;
    if (status !== 'ready') { status = 'loading'; render(); }
    head.setRefreshing(true);
    const f = chosen();
    const r = await ctx.guard(() => listApprovalQueue(LIMIT, null, f), { consequential: false });
    if (disposed || mine !== seq) return;
    head.setRefreshing(false);
    if (!r.ok) {
      if (status !== 'ready') { status = 'error'; render(); }
      if (manual) ctx.announce(actionMessage(r.error.apiCode, r.error.detail), 'alert');
      return;
    }
    const same = status === 'ready' && signature(items, next) === signature(r.value.items, r.value.nextCursor);
    items = r.value.items; next = r.value.nextCursor;
    extraPages = false;
    status = 'ready';
    selected = Math.min(selected, Math.max(0, items.length - 1));
    head.setUpdated(Date.now());
    if (f === null) ctx.setCounts({ employers: items.length });
    if (!same) render();
  }

  async function more(): Promise<void> {
    if (next === null) return;
    const cursor = next;
    const mine = seq;
    const r = await ctx.guard(() => listApprovalQueue(LIMIT, cursor, chosen()), { consequential: false });
    if (disposed || mine !== seq) return;
    if (!r.ok) { ctx.announce(actionMessage(r.error.apiCode, r.error.detail), 'alert'); if (r.error.apiCode === 'INVALID_CURSOR') void load(); return; }
    const seen = new Set(items.map((x) => x.employer_id));
    items = items.concat(r.value.items.filter((x) => !seen.has(x.employer_id)));
    next = r.value.nextCursor;
    extraPages = true;
    render();
  }

  function summary(): string {
    if (!items.length) return '';
    if (chosen() !== null) return T.empCount(items.length);
    const oldest = relative(Date.now() - new Date(items[0]!.submitted_at).getTime());
    return next !== null ? `${T.empSummaryMore(items.length)} Oldest has waited ${oldest}.` : T.empSummary(items.length, oldest);
  }

  function render(): void {
    clear(body);
    head.summary.textContent = status === 'ready' ? summary() : '';
    if (status === 'loading') { body.append(skeleton()); return; }
    if (status === 'error') { body.append(errorPanel(T.errPage, () => void load(true))); return; }
    if (!items.length) { body.append(chosen() === null ? emptyState(T.empEmpty, T.empEmptyHint) : emptyState(T.empEmptyFiltered, '')); return; }
    const table = el('table', { class: 'table' },
      el('caption', { class: 'sr-only', text: T.empTitle }),
      el('thead', {}, el('tr', {}, ...[T.empColBusiness, T.empColType, T.empColArea, T.empColKind, T.empColWaiting, T.empColDue, T.empColCalls, T.empColActions].map((h) => el('th', { text: h, attrs: { scope: 'col' } })))));
    const tbody = el('tbody');
    items.forEach((it, i) => tbody.append(row(it, i)));
    table.append(tbody);
    body.append(el('div', { class: 'table-wrap', attrs: { tabindex: '0', role: 'region', 'aria-label': T.empTitle } }, table));
    if (next !== null) body.append(button(T.empMore, () => void more(), { kind: 'secondary', id: 'queue-more' }));
    body.append(el('p', { class: 'hint kb-hint', text: T.empShortcutsHint }));
  }

  const label = (it: EmployerItem): string => redactPhoneRuns(it.business_name || it.display_label || 'Employer');

  function row(it: EmployerItem, i: number): HTMLElement {
    const name = label(it);
    const due = dueState(it, Date.now());
    const waiting = Date.now() - new Date(it.submitted_at).getTime();
    const renamed = it.new_business_name && it.new_business_name !== it.business_name ? redactPhoneRuns(it.new_business_name) : null;
    const tr = el('tr', { class: i === selected ? 'row-selected' : '', attrs: { 'data-id': it.employer_id, tabindex: i === selected ? '0' : '-1', 'aria-current': i === selected ? 'true' : null } },
      el('th', { attrs: { scope: 'row' } }, el('span', { class: 'strong', text: name }),
        renamed ? el('span', { class: 'sub', text: T.empNewName(renamed) }) : null,
        it.contact_name ? el('span', { class: 'sub', text: T.empContact(redactPhoneRuns(it.contact_name)) }) : null,
        it.assisted_onboarding ? el('span', { class: 'sub', text: T.empAssisted }) : null,
        it.held_jobs > 0 ? el('span', { class: 'sub' }, chip('info', T.empJobsHeld(it.held_jobs))) : null,
        it.hiring_paused ? el('span', { class: 'sub' }, chip('danger', T.empPaused, 'lock')) : null),
      el('td', { text: typeLabel(it.business_type) }),
      el('td', { text: it.area_name ?? '' }),
      el('td', {}, it.kind === 'change' ? T.empKindChange : T.empKindNew, it.reason_code ? el('span', { class: 'sub', text: T.reviewReason(reasonLabel(it.reason_code)) }) : null),
      el('td', {}, el('time', { text: relative(waiting), attrs: { datetime: it.submitted_at, title: it.submitted_at } })),
      el('td', {}, it.due_at && (it.approval_state === 'waiting' || it.approval_state === 'recheck') ? formatIst(it.due_at) : '',
        due ? el('span', { class: 'sub' }, due === 'late' ? chip('danger', T.empLate, 'clock') : chip('warning', T.empDueSoon, 'clock')) : null),
      el('td', {}, T.empNoAnswer(it.call_attempts), it.last_call_attempt_at ? el('span', { class: 'sub', text: formatIst(it.last_call_attempt_at) }) : null),
      el('td', {}, button(T.empOpen, () => ctx.navigate('employers', it.employer_id), { kind: 'primary', label: T.empOpenFor(name) })));
    tr.addEventListener('focus', () => { selected = i; }, true);
    return tr;
  }

  function focusRow(id: string): void {
    body.querySelector<HTMLElement>(`tr[data-id="${CSS.escape(id)}"]`)?.focus();
  }

  function onKey(a: KeyAction): void {
    const cur = items[selected];
    if (a.type === 'move') {
      if (!items.length) return;
      selected = Math.max(0, Math.min(items.length - 1, selected + a.dir));
      render();
      const n = items[selected];
      if (n) focusRow(n.employer_id);
    } else if (a.type === 'approve' && cur) ctx.navigate('employers', cur.employer_id);
  }
  ctx.setKeyHandler(onKey);

  void load();
  const stopPoll = startPoller(() => { if (!extraPages) void load(); });
  return () => { disposed = true; stopPoll(); ctx.setKeyHandler(null); };
}
