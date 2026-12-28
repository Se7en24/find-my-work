// Watch lists (slice 8, D35), admin role only and read only: compensation not yet settled, and the number harvest warning.
// Neither list carries a phone number. A warning does nothing by itself; the founder opens the account actions if needed.
import { listRevealWarnings, listUnpaid, type RevealWarnings, type UnpaidList } from '../api';
import { T } from '../lib/copy';
import { clear, el, chip } from '../lib/dom';
import { actionMessage } from '../lib/errors';
import { formatIst, formatRupees } from '../lib/format';
import { redactPhoneRuns } from '../lib/mask';
import { button, emptyState, errorPanel, pageHead, skeleton, startPoller, type Ctx } from '../ui/common';

export function mountWatch(ctx: Ctx): () => void {
  const allowed = ctx.role === 'admin';
  let data: { unpaid: UnpaidList; warnings: RevealWarnings } | null = null;
  let disposed = false;
  let failed = false;
  const head = pageHead(T.watchTitle, allowed ? () => void load(true) : null);
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root, body);
  if (!allowed) {
    body.append(el('div', { class: 'panel' }, el('p', { text: T.watchRoleOnly })));
    return () => undefined;
  }

  async function load(manual = false): Promise<void> {
    if (!data) { failed = false; draw(); }
    head.setRefreshing(true);
    const r = await ctx.guard(async () => ({ unpaid: await listUnpaid(), warnings: await listRevealWarnings() }), { consequential: false });
    if (disposed) return;
    head.setRefreshing(false);
    if (!r.ok) {
      if (!data) { failed = true; draw(); } else if (manual) ctx.announce(actionMessage(r.error.apiCode, r.error.detail), 'alert');
      return;
    }
    const before = JSON.stringify([data?.unpaid.items, data?.warnings.items]);
    data = r.value;
    head.setUpdated(Date.now());
    if (manual || before !== JSON.stringify([data.unpaid.items, data.warnings.items])) draw();
  }

  const table = (title: string, columns: string[], rows: HTMLElement[]): HTMLElement => el('div', { class: 'table-wrap', attrs: { tabindex: '0', role: 'region', 'aria-label': title } },
    el('table', { class: 'table' }, el('caption', { class: 'sr-only', text: title }),
      el('thead', {}, el('tr', {}, ...columns.map((h) => el('th', { text: h, attrs: { scope: 'col' } })))), el('tbody', {}, ...rows)));
  const who = (name: string | null, ref: string): HTMLElement => el('th', { attrs: { scope: 'row' } }, redactPhoneRuns(name ?? ''), el('span', { class: 'sub' }, el('code', { text: ref })));

  function draw(): void {
    clear(body);
    if (failed) { body.append(errorPanel(T.errPage, () => void load(true))); return; }
    if (!data) { body.append(skeleton()); return; }
    const { unpaid, warnings } = data;
    body.append(
      el('section', { class: 'section', attrs: { 'aria-label': T.unpaidTitle } }, el('h2', { text: T.unpaidTitle }),
        el('p', { class: 'hint', text: T.unpaidSummary(unpaid.total_records, formatRupees(unpaid.total_inr), unpaid.employers) }),
        unpaid.items.length
          ? table(T.unpaidTitle, [T.watchColEmployer, T.compColJob, T.compColWorker, T.compColAmount, T.unpaidColState, T.unpaidColSince], unpaid.items.map((it) =>
            el('tr', { attrs: { 'data-id': it.id } }, who(it.employer_name, it.employer_ref),
              el('td', { class: 'pre', text: redactPhoneRuns(it.job_title ?? '') }),
              el('td', { text: redactPhoneRuns(it.worker_name ?? '') }),
              el('td', { text: formatRupees(it.amount_inr) }),
              el('td', {}, it.status === 'owed' ? chip('warning', T.unpaidOwed, 'clock') : chip('info', T.unpaidMarked, 'info')),
              el('td', {}, el('time', { text: formatIst(it.created_at), attrs: { datetime: it.created_at } }), el('span', { class: 'sub', text: T.unpaidDays(it.days_waiting) })))))
          : emptyState(T.unpaidEmpty, T.unpaidEmptyHint),
        unpaid.total_records > unpaid.items.length ? el('p', { class: 'hint', text: T.unpaidCapped(unpaid.items.length) }) : null),
      el('section', { class: 'section', attrs: { 'aria-label': T.harvestTitle } }, el('h2', { text: T.harvestTitle }),
        el('p', { class: 'hint', text: T.harvestIntro(warnings.window_days, warnings.min_numbers) }),
        warnings.items.length
          ? table(T.harvestTitle, [T.watchColEmployer, T.harvestColOpened, T.harvestColJudged, T.harvestColAttended, T.harvestColUnmarked, T.harvestColAction], warnings.items.map((it) =>
            el('tr', { attrs: { 'data-ref': it.employer_ref } }, who(it.employer_name, it.employer_ref),
              el('td', { text: String(it.opened) }), el('td', { text: String(it.judged) }), el('td', { text: String(it.attended) }), el('td', { text: String(it.unmarked) }),
              el('td', {}, button(T.harvestOpen, () => ctx.navigate('useractions', it.employer_id), { kind: 'secondary', label: `${T.harvestOpen}: ${redactPhoneRuns(it.employer_name ?? it.employer_ref)}` })))))
          : emptyState(T.harvestEmpty, T.harvestEmptyHint)));
  }

  void load();
  const stop = startPoller(() => void load());
  return () => { disposed = true; stop(); };
}
