// Disputes (slice 6, D32): a worker marked No-show says they were there. Moderators and admins read the queue; only the admin role decides
// (fresh code, confirm dialog stating the effect). Below it, the marking anomalies list (list only). No phone numbers anywhere.
import { listDisputes, listMarkingAnomalies, resolveDispute, type AnomalyItem, type DisputeItem, type DisputeOutcome } from '../api';
import { T, disputeOutcomeLabel, disputeReasonLabel } from '../lib/copy';
import { clear, el, chip, icon } from '../lib/dom';
import { actionMessage } from '../lib/errors';
import { formatIst, relative } from '../lib/format';
import { checkNote, redactPhoneRuns } from '../lib/mask';
import { button, dialogOpen, emptyState, errorPanel, field, openDialog, pageHead, skeleton, startPoller, textInput, type Ctx, type DialogHandle } from '../ui/common';

const PAGE = 50;

export function mountDisputes(ctx: Ctx): () => void {
  let items: DisputeItem[] = [];
  let next: string | null = null;
  let waiting = 0;
  let anomalies: AnomalyItem[] | null = null;
  let status: 'loading' | 'ready' | 'error' = 'loading';
  let disposed = false;
  let seq = 0;
  let extraPages = false;
  const admin = ctx.role === 'admin';

  const head = pageHead(T.dispTitle, () => void load(true));
  const toggle = el('input', { attrs: { type: 'checkbox', id: 'show-decided' } });
  const notice = el('div', { class: 'strip strip-danger', attrs: { hidden: true, role: 'alert', id: 'disp-notice' } });
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root, el('div', { class: 'toolbar' }, el('p', { class: 'hint', text: T.dispIntro }),
    el('div', { class: 'check' }, toggle, el('label', { text: T.dispShowResolved, attrs: { for: 'show-decided' } }))), notice, body);
  toggle.addEventListener('change', () => { status = 'loading'; items = []; next = null; draw(); void load(); });
  const decided = (): boolean => toggle.checked;

  function setNotice(m: string): void {
    clear(notice);
    notice.hidden = !m;
    if (m) notice.append(icon('alert'), ' ', m);
  }
  const signature = (): string => `${items.map((i) => JSON.stringify(i)).join(',')}|${next ?? ''}|${waiting}|${JSON.stringify(anomalies)}`;

  async function load(manual = false): Promise<void> {
    const mine = ++seq;
    if (status !== 'ready') { status = 'loading'; draw(); }
    head.setRefreshing(true);
    const [r, a] = await Promise.all([
      ctx.guard(() => listDisputes(PAGE, null, decided() ? 'resolved' : 'open'), { consequential: false }),
      ctx.guard(() => listMarkingAnomalies(), { consequential: false }),
    ]);
    if (disposed || mine !== seq) return;
    head.setRefreshing(false);
    if (!r.ok) {
      if (status !== 'ready') { status = 'error'; draw(); } else if (manual) setNotice(actionMessage(r.error.apiCode, r.error.detail));
      return;
    }
    const before = status === 'ready' ? signature() : '';
    items = r.value.items; next = r.value.nextCursor; waiting = r.value.openCount;
    anomalies = a.ok ? a.value : anomalies; // a failed second list keeps what was shown
    extraPages = false;
    status = 'ready';
    if (manual) setNotice('');
    head.setUpdated(Date.now());
    if (before !== signature()) draw();
  }

  async function more(): Promise<void> {
    if (next === null) return;
    const cursor = next; const mine = seq;
    const r = await ctx.guard(() => listDisputes(PAGE, cursor, decided() ? 'resolved' : 'open'), { consequential: false });
    if (disposed || mine !== seq) return;
    if (!r.ok) { setNotice(actionMessage(r.error.apiCode, r.error.detail)); if (r.error.apiCode === 'INVALID_CURSOR') void load(); return; }
    const seen = new Set(items.map((x) => x.application_id));
    items = items.concat(r.value.items.filter((x) => !seen.has(x.application_id)));
    next = r.value.nextCursor; waiting = r.value.openCount; extraPages = true;
    draw();
  }

  const jobOf = (it: DisputeItem): string => redactPhoneRuns(it.job_title ?? '');
  const employerOf = (it: DisputeItem): string => redactPhoneRuns(it.employer_name ?? '');
  const workerOf = (it: DisputeItem): string => redactPhoneRuns(it.worker_name ?? '');

  function table(title: string, cols: string[], rows: HTMLElement[]): HTMLElement {
    const t = el('table', { class: 'table' }, el('caption', { class: 'sr-only', text: title }), el('thead', {}, el('tr', {}, ...cols.map((h) => el('th', { text: h, attrs: { scope: 'col' } })))));
    t.append(el('tbody', {}, ...rows));
    return el('div', { class: 'table-wrap', attrs: { tabindex: '0', role: 'region', 'aria-label': title } }, t);
  }

  function draw(): void {
    clear(body);
    head.summary.textContent = '';
    if (status === 'loading') { body.append(skeleton()); return; }
    if (status === 'error') { body.append(errorPanel(T.errPage, () => void load(true))); return; }
    head.summary.textContent = T.dispWaiting(waiting);
    if (!items.length) body.append(decided() ? emptyState(T.dispEmptyResolved, '') : emptyState(T.dispEmpty, T.dispEmptyHint));
    else if (decided()) {
      body.append(table(T.dispTitle, [T.dispColDecided, T.dispColJob, T.dispColEmployer, T.dispColWorker, T.dispColReason, T.dispColOutcome, T.dispColAction],
        items.map((it) => row(it, [it.resolved_at ? formatIst(it.resolved_at) : '', el('td', { text: disputeOutcomeLabel(it.outcome) })]))));
    } else {
      body.append(table(T.dispTitle, [T.dispColDisputed, T.dispColJob, T.dispColEmployer, T.dispColWorker, T.dispColReason, T.dispColWaiting, T.dispColAction],
        items.map((it) => row(it, [formatIst(it.disputed_at), el('td', {}, relative(it.dispute_age_hours * 3_600_000), el('span', { class: 'sub' }, chip('warning', T.dispOpenStatus, 'clock')))]))));
    }
    body.append(next !== null ? button(T.dispMore, () => void more(), { kind: 'secondary', id: 'disp-more' }) : el('p', { class: 'hint', text: T.dispNoMore }));
    body.append(anomalyPanel());
  }

  function row(it: DisputeItem, lead: [string, HTMLElement]): HTMLElement {
    return el('tr', { attrs: { 'data-id': it.application_id, tabindex: '-1' } },
      el('th', { attrs: { scope: 'row' } }, el('time', { text: lead[0], attrs: { datetime: it.disputed_at, title: it.disputed_at } })),
      el('td', { class: 'pre', text: jobOf(it) }), el('td', { text: employerOf(it) }), el('td', { text: workerOf(it) }),
      el('td', { text: disputeReasonLabel(it.reason_code) }), lead[1],
      el('td', {}, button(T.dispOpen, () => openDetail(it), { kind: 'secondary', label: T.dispOpenFor(workerOf(it), jobOf(it)) })));
  }

  function anomalyPanel(): HTMLElement {
    const list = anomalies ?? [];
    return el('section', { class: 'section', attrs: { 'aria-label': T.dispAnomalyTitle } }, el('h2', { text: T.dispAnomalyTitle }), el('p', { class: 'hint', text: T.dispAnomalyNote }),
      list.length ? table(T.dispAnomalyTitle, [T.dispAnomalyColEmployer, T.dispAnomalyColMarked, T.dispAnomalyColNoShows, T.dispAnomalyColShare, T.dispAnomalyColUnmarked],
        list.map((a) => el('tr', { attrs: { 'data-employer': a.employer_id } }, el('th', { attrs: { scope: 'row' } }, redactPhoneRuns(a.employer_name ?? ''), el('span', { class: 'sub', text: T.dispAnomalyFor(a.window_days) })),
          el('td', { text: String(a.marked) }), el('td', { text: String(a.no_shows) }), el('td', { text: `${Math.round(a.no_show_share * 100)}%` }), el('td', { text: String(a.unmarked_jobs) }))))
        : el('p', { class: 'hint', text: T.dispAnomalyEmpty }));
  }

  function facts(it: DisputeItem): HTMLElement {
    const rows: Array<[string, string]> = [
      [T.dispColJob, jobOf(it)], [T.dispColEmployer, employerOf(it)], [T.dispColWorker, workerOf(it)], [T.dispColReason, disputeReasonLabel(it.reason_code)],
      [T.dispFactMarked, it.marked_at ? formatIst(it.marked_at) : T.notGiven], [T.dispFactDisputed, formatIst(it.disputed_at)],
      [T.dispFactWaiting, relative(it.dispute_age_hours * 3_600_000)], [T.dispFactEmployerMarks, T.dispEmployerMarks(it.employer_marked_90d, it.employer_no_shows_90d)],
    ];
    if (it.status === 'resolved') rows.push([T.dispColOutcome, `${disputeOutcomeLabel(it.outcome)}${it.resolved_at ? `, ${formatIst(it.resolved_at)}` : ''}`]);
    return el('dl', { class: 'facts' }, ...rows.flatMap(([k, v]) => [el('dt', { text: k }), el('dd', { class: 'pre', text: v })]));
  }

  function openDetail(it: DisputeItem): void {
    const canDecide = admin && it.status === 'open';
    openDialog({
      title: T.dispDetailTitle, wide: true,
      build(b, h) {
        b.append(facts(it), ...(!admin && it.status === 'open' ? [el('p', { class: 'hint', text: T.dispModeratorOnly })] : []),
          el('div', { class: 'dialog-actions' }, button(T.close, () => h.close(), { kind: 'secondary' }),
            canDecide ? button(T.dispReject, () => { h.close(); openDecide(it, 'rejected'); }, { kind: 'danger', id: 'disp-reject' }) : null,
            canDecide ? button(T.dispUphold, () => { h.close(); openDecide(it, 'upheld'); }, { kind: 'primary', id: 'disp-uphold' }) : null));
      },
    });
  }

  function openDecide(it: DisputeItem, outcome: DisputeOutcome): void {
    const up = outcome === 'upheld';
    const input = textInput({ maxlength: 64 });
    const nf = field(T.dispNote, input);
    input.addEventListener('input', () => { nf.error.textContent = ''; });
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    setNotice('');
    openDialog({
      title: up ? T.dispUpholdTitle : T.dispRejectTitle,
      build(b, h) {
        b.append(el('p', {}, el('span', { class: 'strong', text: `${workerOf(it)}, ${jobOf(it)}` }), el('span', { class: 'sub', text: employerOf(it) })),
          el('p', { text: up ? T.dispUpholdEffect : T.dispRejectEffect }), el('p', { text: T.dispNoUndo }), nf.root, msg,
          el('div', { class: 'dialog-actions' }, button(T.cancel, () => h.close(), { kind: 'secondary' }),
            button(up ? T.dispUpholdConfirm : T.dispRejectConfirm, () => void submit(h), { kind: up ? 'primary' : 'danger', id: 'decide-confirm' })));
      },
    });
    async function submit(h: DialogHandle): Promise<void> {
      const p = checkNote(input.value, { required: false });
      if (p) { nf.error.textContent = p === 'number' ? T.noteHasNumber : p === 'long' ? T.noteTooLong : T.noteTooShort; return; }
      msg.textContent = '';
      h.setBusy(true);
      const r = await ctx.guard(() => resolveDispute(it.application_id, outcome, input.value.trim() || null), { consequential: true });
      if (disposed) return;
      if (!r.ok) {
        h.setBusy(false);
        const c = r.error.apiCode;
        if (c === 'INVALID_STATE' || c === 'NOT_FOUND') { h.close(); setNotice(c === 'NOT_FOUND' ? actionMessage(c) : T.dispOtherState); void load(); return; }
        msg.textContent = c === 'INVALID_NOTE' ? T.noteHasNumber : actionMessage(c, r.error.detail);
        return;
      }
      h.close();
      ctx.announce(r.value.changed === false ? T.dispAlready : up ? T.dispUpholdDone : T.dispRejectDone);
      const i = items.findIndex((x) => x.application_id === it.application_id);
      if (i >= 0) { items.splice(i, 1); waiting = Math.max(0, waiting - 1); }
      draw();
      (body.querySelector<HTMLElement>('tbody tr button') ?? head.h1).focus();
      if (!extraPages) void load();
    }
  }

  void load();
  const stop = startPoller(() => { if (!extraPages && !dialogOpen()) void load(); });
  return () => { disposed = true; stop(); };
}
