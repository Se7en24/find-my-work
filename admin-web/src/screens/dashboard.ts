// Dashboard (SA-50, SA-51): the two queue counts come from the existing list functions (counted up to 100). The "today" figures need
// admin_dashboard_counts, which does not exist yet, so that panel says so honestly instead of showing zeros.
import { getDashboardCounts, listEmployers, listHeldJobs } from '../api';
import { T } from '../lib/copy';
import { clear, el, chip, icon } from '../lib/dom';
import { actionMessage } from '../lib/errors';
import { relative } from '../lib/format';
import { button, errorPanel, pageHead, skeleton, startPoller, type Ctx } from '../ui/common';

const CAP = 100;

export function mountDashboard(ctx: Ctx): () => void {
  let disposed = false;
  const head = pageHead(T.dashTitle, () => void load(true));
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root, body);
  let loaded = false;

  async function load(manual = false): Promise<void> {
    if (!loaded) { clear(body); body.append(skeleton(2)); }
    head.setRefreshing(true);
    const [e, h] = await Promise.all([ctx.guard(() => listEmployers(CAP), { consequential: false }), ctx.guard(() => listHeldJobs(CAP), { consequential: false })]);
    const na = await getDashboardCounts();
    head.setRefreshing(false);
    if (disposed) return;
    const err = !e.ok ? e.error : !h.ok ? h.error : null;
    if (err || !e.ok || !h.ok) {
      if (!loaded) { clear(body); body.append(errorPanel(T.errPage, () => void load(true))); }
      if (manual && err) ctx.announce(actionMessage(err.apiCode, err.detail), 'alert');
      return; // counts are never shown as 0 on failure
    }
    loaded = true;
    head.setUpdated(Date.now());
    const emps = e.value; const held = h.value;
    ctx.setCounts({ employers: emps.length, held: held.length, soonestHeldMs: held[0] ? new Date(held[0].start_at).getTime() - Date.now() : null });
    clear(body);
    const nothing = emps.length === 0 && held.length === 0;
    head.summary.textContent = nothing ? T.dashNothing : '';
    const oldestEmp = emps[0] ? Date.now() - new Date(emps[0].signed_up_at).getTime() : 0;
    const soonest = held[0] ? new Date(held[0].start_at).getTime() - Date.now() : null;
    const count = (n: number): string => (n >= CAP ? T.dashCapped(CAP) : String(n));
    const tile = (title: string, n: number, lines: Array<Node | string>, page: 'employers' | 'held'): HTMLElement =>
      el('section', { class: 'tile', attrs: { 'aria-label': title } }, el('h3', { text: title }), el('p', { class: 'big', text: count(n) }),
        ...(n === 0 ? [el('p', { class: 'sub', text: T.dashNothing })] : lines.map((l) => el('p', { class: 'sub' }, l))),
        button(T.dashOpenQueue, () => ctx.navigate(page), { kind: 'secondary', label: `${T.dashOpenQueue}: ${title}` }));
    body.append(el('section', { class: 'panel', attrs: { 'aria-label': T.dashWaiting } }, el('h2', { text: T.dashWaiting }),
      el('div', { class: 'tiles' },
        tile(T.navEmployers, emps.length, [T.dashOldest(relative(oldestEmp)), oldestEmp > 24 * 3_600_000 ? chip('warning', T.dashOverDay) : T.dashPromise], 'employers'),
        tile(T.navHeld, held.length, [soonest !== null ? (soonest <= 0 ? chip('danger', T.heldStarted) : T.dashSoonest(relative(soonest))) : '', soonest !== null && soonest > 0 && soonest < 3 * 3_600_000 ? chip('warning', T.navStartsSoon) : ''], 'held'))));
    const first = held[0];
    if (first && soonest !== null && soonest > 0 && soonest < 3 * 3_600_000) {
      body.append(el('section', { class: 'panel panel-warning', attrs: { 'aria-label': T.dashNeedsLook } }, el('h2', { text: T.dashNeedsLook }),
        el('p', {}, icon('alert'), ' ', T.dashStartsIn(relative(soonest), first.title)), button(T.dashReviewNow, () => ctx.navigate('held', first.job_id), { kind: 'primary' })));
    }
    body.append(el('section', { class: 'panel', attrs: { 'aria-label': T.dashToday } }, el('h2', { text: T.dashToday }),
      el('p', { class: 'na' }, chip('info', T.metricsNotAvailable, 'info'), ' ', na.available ? '' : T.dashTodayNA)));
  }

  void load();
  const stop = startPoller(() => void load());
  return () => { disposed = true; stop(); };
}
