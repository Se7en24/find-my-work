// Metrics (SA-95): admin_metrics is on the server but this site does not call it yet. Honest "not available yet" state, never zeros.
import { getMetrics } from '../api';
import { T } from '../lib/copy';
import { el, chip } from '../lib/dom';
import { pageHead, type Ctx } from '../ui/common';

export const METRIC_IDS = ['M1', 'M2', 'M3', 'M4', 'M5', 'M6', 'M7', 'M8', 'M9', 'M10', 'M11', 'M12'] as const;

export function mountMetrics(ctx: Ctx): () => void {
  const head = pageHead(T.metricsTitle, null);
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root, body);
  head.summary.textContent = T.metricsIntro;
  void getMetrics().then((m) => {
    if (!Array.isArray(m)) {
      body.append(el('div', { class: 'panel' }, el('p', {}, chip('info', T.metricsNotAvailable, 'info'), ' ', T.metricsNA),
        el('ul', { class: 'tiles-small' }, ...METRIC_IDS.map((id) => el('li', { class: 'tile' }, el('h3', { text: id }), el('p', { class: 'sub', text: T.metricsNotAvailable }))))));
    }
  });
  return () => undefined;
}
