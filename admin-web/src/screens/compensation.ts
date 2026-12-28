// Compensation (admin role only, slice 5a, ADMIN_RUNBOOK section 9): emergency cancellation reviews to decide, then money records the
// server closed by itself. The server puts the reviews first. Neither list carries a phone number and none can be revealed here.
// A decision cannot be changed, so it is confirmed in a dialog and needs a fresh code.
import { listCompensationIssues, resolveCancelReview, type CompensationIssueItem, type ReviewOutcome } from '../api';
import { T } from '../lib/copy';
import { clear, el, chip, icon } from '../lib/dom';
import { actionMessage } from '../lib/errors';
import { formatIst, formatRupees, hoursBefore } from '../lib/format';
import { redactPhoneRuns } from '../lib/mask';
import { button, dialogOpen, emptyState, errorPanel, openDialog, pageHead, skeleton, startPoller, type Ctx } from '../ui/common';

const PAGE = 50;

/** What the money column says. A review can have no money at all (8 to under 24 hours before the start). */
export function amountText(it: Pick<CompensationIssueItem, 'workers' | 'per_worker_inr' | 'total_inr'>): string {
  if (it.workers === 0) return T.compNoMoney;
  if (it.workers === 1) return formatRupees(it.total_inr);
  const text = it.per_worker_inr * it.workers === it.total_inr ? T.compEach : T.compUpTo;
  return text(formatRupees(it.per_worker_inr), formatRupees(it.total_inr));
}

export function mountCompensation(ctx: Ctx): () => void {
  let items: CompensationIssueItem[] = [];
  let next: string | null = null;
  let waiting = 0;
  let status: 'loading' | 'ready' | 'error' = 'loading';
  let disposed = false;
  let seq = 0; // an answer for an older list (page reloaded) is dropped
  let extraPages = false;
  let loadingMore = false;

  const allowed = ctx.role === 'admin';
  const head = pageHead(T.compTitle, allowed ? () => void load(true) : null);
  const notice = el('div', { class: 'strip strip-danger', attrs: { hidden: true, role: 'alert', id: 'comp-notice' } });
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root, ...(allowed ? [el('p', { class: 'hint intro', text: T.compIntro }), notice] : []), body);

  function setNotice(message: string): void {
    clear(notice);
    notice.hidden = !message;
    if (message) notice.append(icon('alert'), ' ', message);
  }

  const signature = (x: CompensationIssueItem[], more: string | null, n: number): string =>
    `${x.map((i) => JSON.stringify(i)).join(',')}|${more ?? ''}|${n}`; // every shown field, so a changed title or name is drawn

  async function load(manual = false): Promise<void> {
    if (!allowed) { draw(); return; }
    const mine = ++seq;
    loadingMore = false;
    if (status !== 'ready') { status = 'loading'; draw(); }
    head.setRefreshing(true);
    const r = await ctx.guard(() => listCompensationIssues(PAGE, null), { consequential: false });
    if (disposed || mine !== seq) return;
    head.setRefreshing(false);
    if (!r.ok) {
      if (status !== 'ready') { status = 'error'; draw(); }
      else if (manual) setNotice(actionMessage(r.error.apiCode, r.error.detail));
      return;
    }
    const same = status === 'ready' && signature(items, next, waiting) === signature(r.value.items, r.value.nextCursor, r.value.reviewsWaiting);
    items = r.value.items; next = r.value.nextCursor; waiting = r.value.reviewsWaiting;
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
    const r = await ctx.guard(() => listCompensationIssues(PAGE, cursor), { consequential: false });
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
    next = r.value.nextCursor; waiting = r.value.reviewsWaiting;
    extraPages = true;
    draw();
    if (added[0]) focusRow(added[0].id);
  }

  const jobOf = (it: CompensationIssueItem): string => redactPhoneRuns(it.job_title ?? '');
  const employerOf = (it: CompensationIssueItem): string => redactPhoneRuns(it.employer_name ?? '');
  /** A whole-job cancel names no single worker: only the number of money records. */
  const workerOf = (it: CompensationIssueItem): string => (it.worker_name ? redactPhoneRuns(it.worker_name) : T.compWorkers(it.workers));

  function table(title: string, columns: string[], rows: HTMLElement[]): HTMLElement {
    const t = el('table', { class: 'table' }, el('caption', { class: 'sr-only', text: title }),
      el('thead', {}, el('tr', {}, ...columns.map((h) => el('th', { text: h, attrs: { scope: 'col' } })))));
    t.append(el('tbody', {}, ...rows));
    return el('div', { class: 'table-wrap', attrs: { tabindex: '0', role: 'region', 'aria-label': title } }, t);
  }

  const section = (title: string, ...children: Node[]): HTMLElement =>
    el('section', { class: 'section', attrs: { 'aria-label': title } }, el('h2', { text: title }), ...children);

  function draw(): void {
    clear(body);
    head.summary.textContent = '';
    if (!allowed) { body.append(el('div', { class: 'panel' }, el('p', { text: T.compRoleOnly }))); return; }
    if (status === 'loading') { body.append(skeleton()); return; }
    if (status === 'error') { body.append(errorPanel(T.errPage, () => void load(true))); return; }
    head.summary.textContent = T.compWaiting(waiting);
    const reviews = items.filter((x) => x.kind === 'review');
    const auto = items.filter((x) => x.kind === 'auto_settled');
    // with more pages to come, an empty section is not yet known to be empty
    body.append(section(T.compReviewsTitle,
      reviews.length ? table(T.compReviewsTitle, [T.compColWhen, T.compColWhat, T.compColHours, T.compColJob, T.compColEmployer, T.compColWorker, T.compColAmount, T.compColDecide], reviews.map(reviewRow))
        : waiting === 0 ? emptyState(T.compEmptyReviews, T.compEmptyReviewsHint) : el('p', { class: 'hint', text: T.compWaiting(waiting) })));
    if (auto.length || next === null) {
      body.append(section(T.compAutoTitle, el('p', { class: 'hint', text: T.compAutoNote }),
        auto.length ? table(T.compAutoTitle, [T.compColClosed, T.compColJob, T.compColEmployer, T.compColWorker, T.compColAmount], auto.map(autoRow))
          : el('p', { class: 'hint', text: T.compEmptyAuto })));
    }
    body.append(next !== null ? button(T.compMore, () => void more(), { kind: 'secondary', id: 'comp-more' }) : el('p', { class: 'hint', text: T.compNoMore }));
  }

  const when = (iso: string): HTMLElement => el('th', { attrs: { scope: 'row' } }, el('time', { text: formatIst(iso), attrs: { datetime: iso, title: iso } }));

  function reviewRow(it: CompensationIssueItem): HTMLElement {
    const choose = (outcome: ReviewOutcome, label: string): HTMLButtonElement =>
      button(label, () => openDecide(it, outcome), { kind: 'secondary', label: T.compDecideFor(label, employerOf(it), jobOf(it)) });
    return el('tr', { attrs: { 'data-id': it.id, tabindex: '-1' } },
      when(it.created_at),
      el('td', {}, el('span', { class: 'strong', text: it.source === 'unaccept' ? T.compRemoved : T.compWholeJob }), el('span', { class: 'sub', text: T.compReason })),
      el('td', { text: it.hours_before === null ? '' : hoursBefore(Number(it.hours_before)) }),
      el('td', { class: 'pre', text: jobOf(it) }),
      el('td', { text: employerOf(it) }),
      el('td', { text: workerOf(it) }),
      el('td', { text: amountText(it) }),
      el('td', {}, el('div', { class: 'review-cell' }, chip('warning', T.compNeedsDecision, 'clock'), choose('upheld', T.compOwed), choose('waived', T.compNotOwed))));
  }

  function autoRow(it: CompensationIssueItem): HTMLElement {
    return el('tr', { attrs: { 'data-id': it.id, tabindex: '-1' } },
      when(it.created_at),
      el('td', { class: 'pre', text: jobOf(it) }),
      el('td', { text: employerOf(it) }),
      el('td', { text: workerOf(it) }),
      el('td', { text: amountText(it) }));
  }

  function focusRow(id: string): void {
    const tr = body.querySelector<HTMLElement>(`tr[data-id="${id}"]`);
    (tr?.querySelector<HTMLElement>('.review-cell button') ?? tr)?.focus();
  }

  function openDecide(it: CompensationIssueItem, outcome: ReviewOutcome): void {
    const owed = outcome === 'upheld';
    const money = it.workers > 0;
    setNotice('');
    const effect = owed
      ? (money ? T.compOwedBody(formatRupees(it.total_inr), it.workers) : T.compOwedNoMoney)
      : (money ? T.compNotOwedBody : T.compNotOwedNoMoney);
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    openDialog({
      title: owed ? T.compOwedTitle : T.compNotOwedTitle,
      build(b, h) {
        b.append(el('p', {}, el('span', { class: 'strong', text: `${employerOf(it)}, ${jobOf(it)}` }),
          el('span', { class: 'sub', text: it.worker_name ? `${T.compColWorker}: ${workerOf(it)}` : workerOf(it) }), el('span', { class: 'sub', text: `${T.compColAmount}: ${amountText(it)}` })),
          el('p', { text: effect }), el('p', { text: T.compNoUndo }), msg,
          el('div', { class: 'dialog-actions' },
            button(T.cancel, () => h.close(), { kind: 'secondary' }),
            button(owed ? T.compOwedConfirm : T.compNotOwedConfirm, () => void submit(h), { kind: 'primary', id: 'decide-confirm' })));
      },
    });
    async function submit(h: { close(): void; setBusy(b: boolean): void }): Promise<void> {
      msg.textContent = '';
      h.setBusy(true);
      const r = await ctx.guard(() => resolveCancelReview(it.id, outcome), { consequential: true });
      if (disposed) return;
      if (!r.ok) {
        h.setBusy(false);
        const code = r.error.apiCode;
        if (code === 'NOT_FOUND' || code === 'INVALID_STATE') {
          h.close();
          setNotice(code === 'INVALID_STATE' ? T.compOtherWay : actionMessage(code));
          void load();
          return;
        }
        msg.textContent = actionMessage(code, r.error.detail);
        return;
      }
      h.close();
      setNotice('');
      ctx.announce(r.value.changed === false ? T.compAlready : owed ? T.compOwedDone : T.compNotOwedDone);
      afterDecided(it.id);
    }
  }

  /** Takes the decided row out at once, then reads the first page again (unless more pages are loaded). */
  function afterDecided(id: string): void {
    const i = items.findIndex((x) => x.id === id);
    if (i < 0) return;
    items.splice(i, 1);
    waiting = Math.max(0, waiting - 1);
    draw();
    const target = items.filter((x) => x.kind === 'review')[0];
    if (target) focusRow(target.id);
    else (body.querySelector<HTMLElement>('.empty-title') ?? head.h1).focus();
    if (!extraPages) void load();
  }

  void load();
  // quiet refresh of the first page only: it never throws away loaded pages or moves under an open dialog
  const stop = allowed ? startPoller(() => { if (!extraPages && !loadingMore && !dialogOpen()) void load(); }) : () => undefined;
  return () => { disposed = true; stop(); };
}
