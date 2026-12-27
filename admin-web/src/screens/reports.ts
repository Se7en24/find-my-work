// Reports (slice 7, D33): what people reported from the app. Moderators and admins read the queue and decide a report (dismiss or act);
// banning or suspending a person is a separate admin-only page. Under 18 comes first. The reporter is a masked reference and no phone
// number is shown. A dismissal can lift the hold the reports put on a job, so the dialog says so.
import { listReports, removeJob, resolveReport, setHiringPause, type ReportFilter, type ReportItem, type ReportOutcome } from '../api';
import { T, PAUSE_REASONS, REMOVE_REASONS, REPORT_NOTE_CODES, reportNoteLabel, reportOutcomeLabel, reportReasonLabel } from '../lib/copy';
import { clear, el, chip, icon } from '../lib/dom';
import { actionMessage } from '../lib/errors';
import { formatIst, relative } from '../lib/format';
import { redactPhoneRuns } from '../lib/mask';
import { button, dialogOpen, emptyState, errorPanel, field, openDialog, pageHead, skeleton, startPoller, type Ctx, type DialogHandle } from '../ui/common';

const PAGE = 50;
const FILTERS: ReadonlyArray<[string, string]> = [['', T.repFilterAll], ['underage', T.repFilterUnder], ['ping', T.repFilterPing], ['held', T.repFilterHeld]];

export function targetText(it: Pick<ReportItem, 'target_type' | 'target_label'>): string {
  const label = redactPhoneRuns(it.target_label ?? '');
  return it.target_type === 'job' ? T.repTargetJob(label) : T.repTargetUser(label);
}

export function mountReports(ctx: Ctx): () => void {
  let items: ReportItem[] = [];
  let next: string | null = null;
  let counts = { open: 0, under: 0, ping: 0 };
  let status: 'loading' | 'ready' | 'error' = 'loading';
  let disposed = false;
  let seq = 0;
  let extraPages = false;
  const admin = ctx.role === 'admin';

  const head = pageHead(T.repTitle, () => void load(true));
  const filter = el('select', { class: 'input', attrs: { id: 'report-filter' } }, ...FILTERS.map(([v, l]) => el('option', { text: l, attrs: { value: v } })));
  const toggle = el('input', { attrs: { type: 'checkbox', id: 'show-decided' } });
  const notice = el('div', { class: 'strip strip-danger', attrs: { hidden: true, role: 'alert', id: 'rep-notice' } });
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root, el('div', { class: 'toolbar' }, el('p', { class: 'hint', text: T.repIntro }),
    el('div', { class: 'filters' }, field(T.repFilter, filter).root, el('div', { class: 'check' }, toggle, el('label', { text: T.repShowDecided, attrs: { for: 'show-decided' } })))), notice, body);
  const reset = (): void => { status = 'loading'; items = []; next = null; draw(); void load(); };
  filter.addEventListener('change', reset);
  toggle.addEventListener('change', () => { filter.disabled = toggle.checked; reset(); });
  const decided = (): boolean => toggle.checked;
  const chosen = (): ReportFilter | null => (decided() ? null : (filter.value || null) as ReportFilter | null);

  function setNotice(m: string): void {
    clear(notice);
    notice.hidden = !m;
    if (m) notice.append(icon('alert'), ' ', m);
  }
  const signature = (): string => `${items.map((i) => JSON.stringify(i)).join(',')}|${next ?? ''}|${JSON.stringify(counts)}`;

  async function load(manual = false): Promise<void> {
    const mine = ++seq;
    if (status !== 'ready') { status = 'loading'; draw(); }
    head.setRefreshing(true);
    const r = await ctx.guard(() => listReports(PAGE, null, decided() ? 'resolved' : 'open', chosen()), { consequential: false });
    if (disposed || mine !== seq) return;
    head.setRefreshing(false);
    if (!r.ok) {
      if (status !== 'ready') { status = 'error'; draw(); } else if (manual) setNotice(actionMessage(r.error.apiCode, r.error.detail));
      return;
    }
    const before = status === 'ready' ? signature() : '';
    items = r.value.items; next = r.value.nextCursor; counts = { open: r.value.openCount, under: r.value.underageOpen, ping: r.value.pingCount };
    extraPages = false;
    status = 'ready';
    if (manual) setNotice('');
    head.setUpdated(Date.now());
    if (before !== signature()) draw();
  }

  async function more(): Promise<void> {
    if (next === null) return;
    const cursor = next; const mine = seq;
    const r = await ctx.guard(() => listReports(PAGE, cursor, decided() ? 'resolved' : 'open', chosen()), { consequential: false });
    if (disposed || mine !== seq) return;
    if (!r.ok) { setNotice(actionMessage(r.error.apiCode, r.error.detail)); if (r.error.apiCode === 'INVALID_CURSOR') void load(); return; }
    const seen = new Set(items.map((x) => x.report_id));
    items = items.concat(r.value.items.filter((x) => !seen.has(x.report_id)));
    next = r.value.nextCursor; extraPages = true;
    draw();
  }

  function flags(it: ReportItem): Array<HTMLElement> {
    return [it.underage ? chip('danger', T.repUnder18) : null, it.job_held_by_reports ? chip('warning', T.repHeld, 'lock') : null, it.founder_ping ? chip('info', T.repPing) : null,
      it.job_removed ? chip('danger', T.repJobRemoved) : it.job_actioned ? chip('warning', T.repJobActioned, 'lock') : null, it.hiring_paused ? chip('warning', T.repHiringPaused, 'lock') : null]
      .filter((x): x is HTMLSpanElement => x !== null);
  }

  function draw(): void {
    clear(body);
    head.summary.textContent = '';
    if (status === 'loading') { body.append(skeleton()); return; }
    if (status === 'error') { body.append(errorPanel(T.errPage, () => void load(true))); return; }
    head.summary.textContent = T.repSummary(counts.open, counts.under, counts.ping);
    if (!items.length) body.append(decided() ? emptyState(T.repEmptyDecided, '') : chosen() ? emptyState(T.repEmptyFiltered, '') : emptyState(T.repEmpty, T.repEmptyHint));
    else {
      const cols = decided() ? [T.repColDecided, T.repColTarget, T.repColReason, T.repColReports, T.repColOutcome, T.repColAction]
        : [T.repColWhen, T.repColTarget, T.repColReason, T.repColReports, T.repColFlags, T.repColWaiting, T.repColAction];
      const t = el('table', { class: 'table' }, el('caption', { class: 'sr-only', text: T.repTitle }), el('thead', {}, el('tr', {}, ...cols.map((h) => el('th', { text: h, attrs: { scope: 'col' } })))));
      t.append(el('tbody', {}, ...items.map(row)));
      body.append(el('div', { class: 'table-wrap', attrs: { tabindex: '0', role: 'region', 'aria-label': T.repTitle } }, t));
    }
    body.append(next !== null ? button(T.repMore, () => void more(), { kind: 'secondary', id: 'rep-more' }) : el('p', { class: 'hint', text: T.repNoMore }));
  }

  function row(it: ReportItem): HTMLElement {
    const when = decided() ? it.resolved_at ?? it.created_at : it.created_at;
    const cells: HTMLElement[] = [
      el('td', {}, el('span', { class: 'strong', text: targetText(it) }), it.employer_name && it.target_type === 'job' ? el('span', { class: 'sub', text: redactPhoneRuns(it.employer_name) }) : null),
      el('td', { text: reportReasonLabel(it.reason) }),
      el('td', { text: T.repCounts(it.open_reports_on_target, it.counted_reporters) }),
    ];
    if (decided()) cells.push(el('td', { text: reportOutcomeLabel(it.outcome) }));
    else cells.push(el('td', {}, ...flags(it)), el('td', { text: relative(it.age_hours * 3_600_000) }));
    cells.push(el('td', {}, button(T.repOpen, () => openDetail(it), { kind: 'secondary', label: T.repOpenFor(targetText(it), reportReasonLabel(it.reason)) })));
    return el('tr', { class: it.underage && !decided() ? 'row-flagged' : '', attrs: { 'data-id': it.report_id, tabindex: '-1' } },
      el('th', { attrs: { scope: 'row' } }, el('time', { text: formatIst(when), attrs: { datetime: when, title: when } })), ...cells);
  }

  function facts(it: ReportItem): HTMLElement {
    const rows: Array<[string, string]> = [
      [T.repFactAbout, targetText(it)],
      ...(it.target_type === 'job' ? [[T.repFactEmployer, redactPhoneRuns(it.employer_name ?? '')] as [string, string], [T.repFactJobState, it.job_status ?? T.notGiven] as [string, string]] : []),
      [T.repFactReason, reportReasonLabel(it.reason)], [T.repFactReported, `${formatIst(it.created_at)}, ${relative(it.age_hours * 3_600_000)} ago`],
      [T.repFactReports, T.repCountedOf(it.open_reports_on_target, it.counted_reporters)], [T.repFactCounted, it.counted ? T.yes : T.no],
      [T.repFactReporter, it.reporter_ref], [T.repFactNote, it.details ? redactPhoneRuns(it.details) : T.repNoNote],
    ];
    if (it.status !== 'open') rows.push([T.repFactDecision, `${reportOutcomeLabel(it.outcome)}${it.resolution_code ? `. ${reportNoteLabel(it.resolution_code)}` : ''}`]);
    return el('dl', { class: 'facts' }, ...rows.flatMap(([k, v]) => [el('dt', { text: k }), el('dd', { class: 'pre', text: v })]));
  }

  function openDetail(it: ReportItem): void {
    const open = it.status === 'open';
    openDialog({
      title: T.repDetailTitle, wide: true,
      build(b, h) {
        const flagRow = flags(it);
        b.append(...(flagRow.length ? [el('p', {}, ...flagRow)] : []), facts(it),
          el('div', { class: 'dialog-actions' }, button(T.close, () => h.close(), { kind: 'secondary' }),
            it.target_type === 'job' && it.job_removable ? button(T.repRemoveJob, () => { h.close(); openRemove(it); }, { kind: 'danger', id: 'rep-remove-job' }) : null,
            it.target_type === 'job' && it.employer_id && it.hiring_paused === false ? button(T.repPauseHiring, () => { h.close(); openPause(it); }, { kind: 'secondary', id: 'rep-pause' }) : null,
            admin && it.target_type === 'job' && it.employer_id ? button(T.repUserActions, () => { h.close(); ctx.navigate('useractions', it.employer_id as string); }, { kind: 'secondary', id: 'rep-user-actions' }) : null,
            admin && it.target_type === 'user' ? button(T.repUserActions, () => { h.close(); ctx.navigate('useractions', it.target_id); }, { kind: 'secondary', id: 'rep-user-actions' }) : null,
            open ? button(T.repAct, () => { h.close(); openDecide(it, 'actioned'); }, { kind: 'secondary', id: 'rep-act' }) : null,
            open ? button(T.repDismiss, () => { h.close(); openDecide(it, 'dismissed'); }, { kind: 'primary', id: 'rep-dismiss' }) : null));
      },
    });
  }

  function openDecide(it: ReportItem, outcome: ReportOutcome): void {
    const act = outcome === 'actioned';
    const note = el('select', { class: 'input', attrs: { id: 'rep-note' } }, el('option', { text: T.repNoteNone, attrs: { value: '' } }), ...REPORT_NOTE_CODES.map((x) => el('option', { text: x.label, attrs: { value: x.code } })));
    const nf = field(T.repNoteCode, note);
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    setNotice('');
    openDialog({
      title: act ? T.repActTitle : T.repDismissTitle,
      build(b, h) {
        b.append(el('p', {}, el('span', { class: 'strong', text: targetText(it) }), el('span', { class: 'sub', text: reportReasonLabel(it.reason) })),
          el('p', { text: act ? T.repActEffect : T.repDismissEffect }), el('p', { text: T.repNoUndo }), nf.root, msg,
          el('div', { class: 'dialog-actions' }, button(T.cancel, () => h.close(), { kind: 'secondary' }),
            button(act ? T.repActConfirm : T.repDismissConfirm, () => void submit(h), { kind: act ? 'primary' : 'danger', id: 'rep-confirm' })));
      },
    });
    async function submit(h: DialogHandle): Promise<void> {
      msg.textContent = '';
      h.setBusy(true);
      const r = await ctx.guard(() => resolveReport(it.report_id, outcome, note.value || null), { consequential: true });
      if (disposed) return;
      if (!r.ok) {
        h.setBusy(false);
        const c = r.error.apiCode;
        if (c === 'INVALID_STATE' || c === 'NOT_FOUND') { h.close(); setNotice(c === 'NOT_FOUND' ? actionMessage(c) : T.repOtherState); void load(); return; }
        msg.textContent = actionMessage(c, r.error.detail);
        return;
      }
      h.close();
      ctx.announce(r.value.changed === false ? T.repAlready : r.value.hold_released ? T.repDismissReleased : act ? (r.value.job_kept_hidden ? T.repActDoneHidden : T.repActDone) : T.repDismissDone);
      const i = items.findIndex((x) => x.report_id === it.report_id);
      if (i >= 0) { items.splice(i, 1); counts = { ...counts, open: Math.max(0, counts.open - 1), under: it.underage ? Math.max(0, counts.under - 1) : counts.under }; }
      draw();
      (body.querySelector<HTMLElement>('tbody tr button') ?? head.h1).focus();
      if (!extraPages) void load();
    }
  }

  /** Remove the reported job (fresh code). The report stays open: deciding it is a separate step. */
  function openRemove(it: ReportItem): void {
    const reason = el('select', { class: 'input', attrs: { id: 'rep-remove-reason' } }, el('option', { text: '', attrs: { value: '' } }), ...REMOVE_REASONS.map((x) => el('option', { text: x.label, attrs: { value: x.code } })));
    const rf = field(T.repRemoveReason, reason);
    reason.addEventListener('change', () => { rf.error.textContent = ''; });
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    setNotice('');
    openDialog({
      title: T.repRemoveTitle,
      build(b, h) {
        b.append(el('p', {}, el('span', { class: 'strong', text: targetText(it) }), el('span', { class: 'sub', text: redactPhoneRuns(it.employer_name ?? '') })), el('p', { text: T.repRemoveEffect }), rf.root, msg,
          el('div', { class: 'dialog-actions' }, button(T.cancel, () => h.close(), { kind: 'secondary' }), button(T.repRemoveConfirm, () => void submit(h), { kind: 'danger', id: 'rep-remove-confirm' })));
      },
      focus: () => reason,
    });
    async function submit(h: DialogHandle): Promise<void> {
      if (!reason.value) { rf.error.textContent = T.removeReasonNeeded; return; }
      msg.textContent = '';
      h.setBusy(true);
      const r = await ctx.guard(() => removeJob(it.target_id, reason.value), { consequential: true });
      if (disposed) return;
      if (!r.ok) {
        h.setBusy(false);
        const c = r.error.apiCode;
        if (c === 'INVALID_STATE' || c === 'NOT_FOUND') { h.close(); setNotice(T.repRemoveGone); void load(); return; }
        msg.textContent = actionMessage(c, r.error.detail);
        return;
      }
      h.close();
      ctx.announce(r.value.changed === false ? T.repRemoveAlready : T.repRemoveDone);
      void load(true);
    }
  }

  function openPause(it: ReportItem): void {
    const reason = el('select', { class: 'input', attrs: { id: 'rep-pause-reason' } }, el('option', { text: '', attrs: { value: '' } }), ...PAUSE_REASONS.map((x) => el('option', { text: x.label, attrs: { value: x.code } })));
    const rf = field(T.pauseReason, reason);
    reason.addEventListener('change', () => { rf.error.textContent = ''; });
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    setNotice('');
    openDialog({
      title: T.repPauseTitle,
      build(b, h) {
        b.append(el('p', {}, el('span', { class: 'strong', text: redactPhoneRuns(it.employer_name ?? '') })), el('p', { text: T.pauseBody }), rf.root, msg,
          el('div', { class: 'dialog-actions' }, button(T.cancel, () => h.close(), { kind: 'secondary' }), button(T.repPauseConfirm, () => void submit(h), { kind: 'danger', id: 'rep-pause-confirm' })));
      },
      focus: () => reason,
    });
    async function submit(h: DialogHandle): Promise<void> {
      if (!reason.value) { rf.error.textContent = T.removeReasonNeeded; return; }
      msg.textContent = '';
      h.setBusy(true);
      const r = await ctx.guard(() => setHiringPause(it.employer_id as string, true, reason.value, null), { consequential: true });
      if (disposed) return;
      if (!r.ok) { h.setBusy(false); msg.textContent = actionMessage(r.error.apiCode, r.error.detail); return; }
      h.close();
      ctx.announce(r.value.changed === false ? T.pauseAlready : T.repPauseDone);
      void load(true);
    }
  }

  void load();
  const stop = startPoller(() => { if (!extraPages && !dialogOpen()) void load(); });
  return () => { disposed = true; stop(); };
}
