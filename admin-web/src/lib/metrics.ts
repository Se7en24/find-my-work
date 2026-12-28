// Pure metric formatting and the CSV download (unit tested). Totals only: the server sends no id, name or phone number.
import type { MetricPeriod, MetricRow } from '../api';

/** The figure, or null when the server withheld it (too few cases) or there is no data. Never a made-up zero. */
export function metricValue(m: MetricRow): string | null {
  if (m.value === null || m.value === undefined) return null;
  const v = Number(m.value);
  if (m.unit === 'ratio') return `${Math.round(v * 1000) / 10}%`;
  if (m.unit === 'hours') return `${Math.round(v * 10) / 10} h`;
  return String(Math.round(v * 100) / 100);
}

const cell = (v: unknown): string => {
  const s = v === null || v === undefined ? '' : String(v);
  return /[",\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
};

export function metricsCsv(items: MetricRow[], period: MetricPeriod, asOf: string): string {
  const head = ['id', 'name', 'unit', 'value', 'numerator', 'denominator', 'sample_size', 'min_sample', 'decision_grade', 'attendance_dependent', 'available', 'period', 'as_of'];
  const rows = items.map((m) => [m.id, m.name, m.unit, m.value, m.numerator, m.denominator, m.sample_size, m.min_sample,
    m.decision_grade ? 'yes' : 'no', m.attendance_dependent ? 'yes' : 'no', m.available ? 'yes' : 'no', period, asOf]);
  return [head, ...rows].map((r) => r.map(cell).join(',')).join('\r\n') + '\r\n';
}
