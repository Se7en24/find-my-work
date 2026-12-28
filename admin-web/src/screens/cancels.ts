// Cancel reasons (admin role only): why workers cancelled a confirmed booking. The server puts "felt unsafe" and "medical or family
// emergency" first; the order is never changed here. The list carries no phone number; on those two kinds of row only, the worker's
// number can be revealed for a safety follow-up through the same audited component as the employer queue.
import { listCancelReasons, markCancelReasonReviewed, revealSafetyPhone, type CancelReasonItem } from '../api';
import { T, cancelReasonLabel } from '../lib/copy';
import { clear, el, chip, icon } from '../lib/dom';
import { actionMessage, safetyRevealMessage } from '../lib/errors';
import { formatIst, hoursBefore } from '../lib/format';
import { redactPhoneRuns } from '../lib/mask';
import { button, dialogOpen, emptyState, errorPanel, openDialog, pageHead, skeleton, startPoller, type Ctx } from '../ui/common';
import { createPhoneReveal } from '../ui/phoneReveal';

const PAGE = 50;

export function mountCancels(ctx: Ctx): () => void {
  let items: CancelReasonItem[] = [];
  let next: string | null = null;
  let waiting = 0;
  let status: 'loading' | 'ready' | 'error' = 'loading';
  let disposed = false;
  let seq = 0; // an answer for an older list (toggle changed, page reloaded) is dropped
  let extraPages = false;
  let loadingMore = false;

  const allowed = ctx.role === 'admin';
  const head = pageHead(T.cancelTitle, allowed ? () => void load(true) : null);
  const toggle = el('input', { attrs: { type: 'checkbox', id: 'show-reviewed' } });
  const toolbar = el('div', { class: 'toolbar' }, el('p', { class: 'hint', text: T.cancelIntro }),
    el('div', { class: 'check' }, toggle, el('label', { text: T.cancelShowReviewed, attrs: { for: 'show-reviewed' } })));
  const notice = el('div', { class: 'strip strip-danger', attrs: { hidden: true, role: 'alert', id: 'cancel-notice' } });
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root, ...(allowed ? [toolbar, notice] : []), body);
  toggle.addEventListener('change', () => { phones.clearAll(); status = 'loading'; items = []; next = null; void load(true); });

  const phones = createPhoneReveal<number>({
    ctx,
    confirmText: T.safetyConfirm,
    openLabel: T.phoneShow,
    confirmLabel: T.safetyConfirmButton,
    openAria: T.safetyOpenFor,
    fetch: (id) => { setNotice(''); return revealSafetyPhone(id); },
    onFail: (err) => {
      setNotice(safetyRevealMessage(err.apiCode, err.detail));
      if (err.apiCode === 'NOT_FOUND' || err.apiCode === 'INVALID_STATE') void load();
    },
    working: new Set<number>(),
    render: () => draw(),
    focus: (id, sel) => body.querySelector<HTMLElement>(`tr[data-id="${id}"] ${sel}`)?.focus(),
  });

  function setNotice(message: string): void {
    clear(notice);
    notice.hidden = !message;
    if (message) notice.append(icon('alert'), ' ', message);
  }

  const signature = (x: CancelReasonItem[], more: string | null, n: number): string => `${x.map((i) => JSON.stringify(i)).join(',')}|${more ?? ''}|${n}`; // every shown field, so a changed title or name is drawn

  async function load(manual = false): Promise<void> {
    if (!allowed) { draw(); return; }
    const mine = ++seq;
    loadingMore = false;
    if (status !== 'ready') { status = 'loading'; draw(); }
    head.setRefreshing(true);
    const r = await ctx.guard(() => listCancelReasons(PAGE, null, toggle.checked), { consequential: false });
    if (disposed || mine !== seq) return;
    head.setRefreshing(false);
    if (!r.ok) {
      if (status !== 'ready') { status = 'error'; draw(); }
      else if (manual) setNotice(actionMessage(r.error.apiCode, r.error.detail));
      return;
    }
    const same = status === 'ready' && signature(items, next, waiting) === signature(r.value.items, r.value.nextCursor, r.value.unreviewedFlagged);
    items = r.value.items; next = r.value.nextCursor; waiting = r.value.unreviewedFlagged;
    extraPages = false;
    status = 'ready';
    if (manual) setNotice('');
    head.setUpdated(Date.now());
    if (!same) draw();
  }

  async function more(): Promise<void> {
    if (next === null || loadingMore) return;
    const cursor = next;
    const mine = seq;
    loadingMore = true;
    setNotice('');
    const r = await ctx.guard(() => listCancelReasons(PAGE, cursor, toggle.checked), { consequential: false });
    if (disposed || mine !== seq) return;
    loadingMore = false;
    if (!r.ok) {
      setNotice(actionMessage(r.error.apiCode, r.error.detail));
      if (r.error.apiCode === 'INVALID_CURSOR') void load();
      return;
    }
    const seen = new Set(items.map((x) => x.id));
    const added = r.value.items.filter((x) => !seen.has(x.id));
    items = items.concat(added);
    next = r.value.nextCursor; waiting = r.value.unreviewedFlagged;
    extraPages = true;
    draw();
    if (added[0]) focusRow(added[0].id);
  }

  const jobOf = (it: CancelReasonItem): string => redactPhoneRuns(it.job_title ?? '');
  const workerOf = (it: CancelReasonItem): string => redactPhoneRuns(it.worker_name ?? '');

  function draw(): void {
    clear(body);
    head.summary.textContent = '';
    if (!allowed) { body.append(el('div', { class: 'panel' }, el('p', { text: T.cancelRoleOnly }))); return; }
    if (status === 'loading') { body.append(skeleton()); return; }
    if (status === 'error') { body.append(errorPanel(T.errPage, () => void load(true))); return; }
    head.summary.textContent = T.cancelWaiting(waiting);
    if (!items.length) {
      if (next !== null) body.append(emptyState(T.cancelPageEmpty, ''), button(T.cancelMore, () => void more(), { kind: 'secondary', id: 'cancel-more' }));
      else body.append(toggle.checked ? emptyState(T.cancelEmptyAll, T.cancelEmptyAllHint) : emptyState(T.cancelEmpty, T.cancelEmptyHint));
      return;
    }
    const table = el('table', { class: 'table' }, el('caption', { class: 'sr-only', text: T.cancelTitle }),
      el('thead', {}, el('tr', {}, ...[T.cancelColWhen, T.cancelColReason, T.cancelColHours, T.cancelColJob, T.cancelColEmployer, T.cancelColWorker, T.cancelColReview]
        .map((h) => el('th', { text: h, attrs: { scope: 'col' } })))));
    table.append(el('tbody', {}, ...items.map(row)));
    body.append(el('div', { class: 'table-wrap', attrs: { tabindex: '0', role: 'region', 'aria-label': T.cancelTitle } }, table),
      next !== null ? button(T.cancelMore, () => void more(), { kind: 'secondary', id: 'cancel-more' }) : el('p', { class: 'hint', text: T.cancelNoMore }));
  }

  function row(it: CancelReasonItem): HTMLElement {
    const review = it.reviewed_at
      ? el('div', { class: 'review-cell' }, chip('success', T.cancelReviewed), el('time', { class: 'sub', text: formatIst(it.reviewed_at), attrs: { datetime: it.reviewed_at } }))
      : el('div', { class: 'review-cell' }, chip('info', T.cancelNotReviewed, 'clock'),
        button(T.cancelMark, () => openMark(it), { kind: 'secondary', label: T.cancelMarkFor(workerOf(it), jobOf(it)) }));
    return el('tr', { class: it.flagged && !it.reviewed_at ? 'row-flagged' : '', attrs: { 'data-id': it.id, tabindex: '-1' } },
      el('th', { attrs: { scope: 'row' } }, el('time', { text: formatIst(it.cancelled_at), attrs: { datetime: it.cancelled_at, title: it.cancelled_at } })),
      el('td', {}, el('span', { class: 'strong', text: cancelReasonLabel(it.reason_code) }), it.flagged ? chip('danger', T.cancelFollowUp) : null),
      el('td', { text: hoursBefore(Number(it.hours_before_start)) }),
      el('td', { class: 'pre', text: jobOf(it) }),
      el('td', { text: redactPhoneRuns(it.employer_name ?? '') }),
      el('td', { class: 'worker-cell' }, el('span', { text: workerOf(it) }), it.flagged ? phones.cell(it.id, workerOf(it), null) : null),
      el('td', {}, review));
  }

  function focusRow(id: number): void {
    const tr = body.querySelector<HTMLElement>(`tr[data-id="${id}"]`);
    (tr?.querySelector<HTMLElement>('.review-cell button') ?? tr)?.focus();
  }

  function openMark(it: CancelReasonItem): void {
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    openDialog({
      title: T.cancelMarkTitle,
      build(b, h) {
        b.append(el('p', { class: 'strong', text: `${cancelReasonLabel(it.reason_code)}. ${workerOf(it)}, ${jobOf(it)}.` }), el('p', { text: T.cancelMarkBody }), msg,
          el('div', { class: 'dialog-actions' },
            button(T.cancel, () => h.close(), { kind: 'secondary' }),
            button(T.cancelMarkConfirm, () => void submit(h), { kind: 'primary', id: 'review-confirm' })));
      },
    });
    async function submit(h: { close(): void; setBusy(b: boolean): void }): Promise<void> {
      msg.textContent = '';
      h.setBusy(true);
      const r = await ctx.guard(() => markCancelReasonReviewed(it.id), { consequential: true });
      if (disposed) return;
      if (!r.ok) {
        h.setBusy(false);
        if (r.error.apiCode === 'NOT_FOUND') { h.close(); setNotice(actionMessage('NOT_FOUND')); void load(); return; }
        msg.textContent = actionMessage(r.error.apiCode, r.error.detail);
        return;
      }
      h.close();
      setNotice('');
      if (r.value.changed === false) { ctx.announce(T.cancelMarkAlready); void load(); return; }
      ctx.announce(T.cancelMarkDone);
      afterReviewed(it.id);
    }
  }

  /** Updates the rows in place so loaded pages are kept. */
  function afterReviewed(id: number): void {
    const i = items.findIndex((x) => x.id === id);
    const it = items[i];
    if (!it) return;
    if (it.flagged) waiting = Math.max(0, waiting - 1);
    if (toggle.checked) items[i] = { ...it, reviewed_at: new Date().toISOString() };
    else items.splice(i, 1);
    draw();
    const target = items[Math.min(i, items.length - 1)];
    if (target) focusRow(target.id);
    else (body.querySelector<HTMLElement>('.empty-title') ?? head.h1).focus();
  }

  void load();
  // quiet refresh of the first page only: it never throws away loaded pages or moves under an open dialog
  const stop = allowed ? startPoller(() => { if (!extraPages && !loadingMore && !dialogOpen()) void load(); }) : () => undefined;
  return () => { disposed = true; stop(); phones.dispose(); };
}
