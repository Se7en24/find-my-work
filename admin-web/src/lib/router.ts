// Tiny hash router: #/employers, #/jobs/held, #/jobs/held/<uuid>, ... Hosts need no rewrite rules.
import type { Page } from './keys';

export interface Route { page: Page; id: string | null }

const TABLE: Array<{ re: RegExp; page: Page }> = [
  { re: /^\/?$/, page: 'dashboard' },
  { re: /^\/employers(?:\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}))?\/?$/i, page: 'employers' },
  { re: /^\/jobs\/held(?:\/([0-9a-f-]{36}))?\/?$/i, page: 'held' },
  { re: /^\/categories\/?$/, page: 'categories' },
  { re: /^\/audit\/?$/, page: 'audit' },
  { re: /^\/metrics\/?$/, page: 'metrics' },
  { re: /^\/cancel-reasons\/?$/, page: 'cancels' },
  { re: /^\/compensation\/?$/, page: 'compensation' },
  { re: /^\/disputes\/?$/, page: 'disputes' },
  { re: /^\/reports\/?$/, page: 'reports' },
  { re: /^\/deletions\/?$/, page: 'deletions' },
  { re: /^\/watch\/?$/, page: 'watch' },
  { re: /^\/user-actions(?:\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}))?\/?$/i, page: 'useractions' },
];

export function parseHash(hash: string): Route {
  const path = hash.replace(/^#/, '');
  for (const t of TABLE) {
    const m = t.re.exec(path);
    if (m) return { page: t.page, id: m[1] ?? null };
  }
  return { page: 'dashboard', id: null };
}

export function hashFor(page: Page, id: string | null = null): string {
  switch (page) {
    case 'employers': return id ? `#/employers/${id}` : '#/employers';
    case 'held': return id ? `#/jobs/held/${id}` : '#/jobs/held';
    case 'categories': return '#/categories';
    case 'audit': return '#/audit';
    case 'metrics': return '#/metrics';
    case 'cancels': return '#/cancel-reasons';
    case 'compensation': return '#/compensation';
    case 'disputes': return '#/disputes';
    case 'reports': return '#/reports';
    case 'deletions': return '#/deletions';
    case 'watch': return '#/watch';
    case 'useractions': return id ? `#/user-actions/${id}` : '#/user-actions';
    default: return '#/';
  }
}
