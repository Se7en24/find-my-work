import { describe, expect, it } from 'vitest';
import type { MetricRow } from '../src/api';
import { metricValue, metricsCsv } from '../src/lib/metrics';

const row = (o: Partial<MetricRow>): MetricRow => ({ id: 'M1', name: 'Fill rate', unit: 'ratio', value: null, numerator: 1, denominator: 4, sample_size: 4, min_sample: 30,
  decision_grade: false, available: true, attendance_dependent: false, informational: false, gated_by: null, detail: {}, ...o });

describe('metrics', () => {
  it('shows no figure when the server withheld it', () => {
    expect(metricValue(row({}))).toBeNull();
    expect(metricValue(row({ value: 0 }))).toBe('0%');
  });
  it('formats by unit', () => {
    expect(metricValue(row({ value: 0.5234 }))).toBe('52.3%');
    expect(metricValue(row({ unit: 'hours', value: 1.25 }))).toBe('1.3 h');
    expect(metricValue(row({ unit: 'per_job', value: 5.5 }))).toBe('5.5');
    expect(metricValue(row({ unit: 'count', value: 12 }))).toBe('12');
  });
  it('writes a CSV with one line per metric, empty cells for withheld figures and quoted commas', () => {
    const csv = metricsCsv([row({ name: 'A, "b"' })], '7d', '2026-12-27T10:00:00Z').split('\r\n');
    expect(csv[0]).toBe('id,name,unit,value,numerator,denominator,sample_size,min_sample,decision_grade,attendance_dependent,available,period,as_of');
    expect(csv[1]).toBe('M1,"A, ""b""",ratio,,1,4,4,30,no,no,yes,7d,2026-12-27T10:00:00Z');
    expect(csv).toHaveLength(3);
  });
});
