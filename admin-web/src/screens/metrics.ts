// Metrics (SA-95, slice 8): pilot totals M1 to M12 from admin_metrics. A tile with too few cases shows the raw counts, never a rate.
import { getMetrics, type MetricPeriod, type MetricRow } from '../api';
import { T } from '../lib/copy';
import { clear, el, chip } from '../lib/dom';
import { formatIst, istDayKey } from '../lib/format';
import { metricValue, metricsCsv } from '../lib/metrics';
import { button, errorPanel, field, pageHead, skeleton, type Ctx } from '../ui/common';

export function mountMetrics(ctx: Ctx): () => void {
  const allowed = ctx.role === 'admin';
  let period: MetricPeriod = 'all';
  let data: { items: MetricRow[]; as_of: string } | null = null;
  let disposed = false;
  let seq = 0;
  const head = pageHead(T.metricsTitle, allowed ? () => void load() : null);
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root);
  if (!allowed) {
    ctx.main.append(el('div', { class: 'panel' }, el('p', { text: T.metricsRoleOnly })));
    return () => undefined;
  }
  const select = el('select', { class: 'input', id: 'metrics-period' }, ...(['all', '28d', '7d'] as const).map((p) => el('option', { text: T.metricsPeriods[p], attrs: { value: p } })));
  select.addEventListener('change', () => { period = select.value as MetricPeriod; data = null; void load(); });
  const download = button(T.metricsDownload, save, { kind: 'secondary', id: 'metrics-csv', disabled: true });
  ctx.main.append(el('p', { class: 'hint intro', text: T.metricsIntro }), el('div', { class: 'metrics-bar' }, field(T.metricsPeriod, select).root, download), body);

  async function load(): Promise<void> {
    const mine = ++seq;
    const wanted = period;
    if (!data) draw();
    head.setRefreshing(true);
    const r = await ctx.guard(() => getMetrics(wanted), { consequential: false });
    if (disposed || mine !== seq) return;
    head.setRefreshing(false);
    if (!r.ok) {
      if (!data) { clear(body); body.append(errorPanel(T.errPage, () => void load())); }
      return;
    }
    data = r.value;
    head.setUpdated(Date.now());
    draw();
  }

  function draw(): void {
    clear(body);
    download.disabled = !data;
    head.summary.textContent = data ? T.metricsAsOf(formatIst(data.as_of)) : '';
    if (!data) { body.append(skeleton()); return; }
    body.append(el('ul', { class: 'tiles-small metrics' }, ...data.items.map(tile)));
  }

  function tile(m: MetricRow): HTMLElement {
    const value = metricValue(m);
    const counts = !m.available ? T.metricsNoData
      : m.unit === 'ratio' ? T.metricsOf(m.numerator ?? 0, m.denominator ?? 0)
        : T.metricsCases(m.sample_size);
    const zero = m.detail?.zero_application_share;
    const none = m.detail?.jobs_without_applicant;
    const weeks = m.detail?.weeks;
    return el('li', { class: 'tile', attrs: { 'data-metric': m.id } },
      el('h2', { class: 'tile-title', text: `${m.id} ${m.name}` }),
      el('p', { class: 'big', text: value ?? (m.available ? T.metricsNotEnough : T.metricsNoData) }),
      m.available && m.unit !== 'count' ? el('p', { text: counts }) : null,
      el('p', { class: 'sub', text: T.metricsSample(m.sample_size, m.min_sample) }),
      el('p', {}, m.decision_grade ? chip('info', T.metricsGradeYes, 'info') : chip('warning', T.metricsGradeNo, 'clock')),
      m.informational ? el('p', { class: 'sub', text: T.metricsInfoOnly }) : null,
      m.attendance_dependent ? el('p', { class: 'sub', text: m.gated_by ? T.metricsGated : T.metricsAttendance }) : null,
      zero === null || zero === undefined ? null : el('p', { class: 'sub', text: T.metricsZeroShare(m.decision_grade ? `${Math.round(zero * 100)}%` : String(none ?? 0)) }),   // a share only with enough cases
      weeks ? el('ul', { class: 'sub' }, ...weeks.map((w) => el('li', { text: T.metricsWeek(w.week_start, w.seeker, w.employer) }))) : null);
  }

  function save(): void {
    if (!data) return;
    const url = URL.createObjectURL(new Blob([metricsCsv(data.items, period, data.as_of)], { type: 'text/csv' }));
    const a = el('a', { attrs: { href: url, download: `fmw-metrics-${period}-${istDayKey(data.as_of)}.csv` } });
    document.body.append(a);
    a.click();
    a.remove();
    window.setTimeout(() => URL.revokeObjectURL(url), 1000);
  }

  void load();
  return () => { disposed = true; };
}
