// Dashboard (SA-50, SA-51): the two queue tiles come from the list functions (counted up to 100). The "today" figures, the 24 hour and
// pay-flag lines, the cancel reasons tile and the compensation reviews tile (both admin role only) come from
// admin_dashboard_counts. A failed count is never shown as 0.
import { getDashboardCounts, listDisputes, listEmployers, listReports, listHeldJobs, type DashboardCounts } from '../api';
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
    const [e, h, d, dp, rp] = await Promise.all([
      ctx.guard(() => listEmployers(CAP), { consequential: false }),
      ctx.guard(() => listHeldJobs(CAP), { consequential: false }),
      ctx.guard(() => getDashboardCounts(), { consequential: false }),
      ctx.guard(() => listDisputes(1, null, 'open'), { consequential: false }), // the count comes with the list (open_count)
      ctx.guard(() => listReports(1, null, 'open', null), { consequential: false }), // counts come with the list
    ]);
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
    const counts: DashboardCounts | null = d.ok ? d.value : null;
    // null from the server (moderator) hides the tile; a failed call keeps it, so a safety queue never silently disappears
    const showCancels = ctx.role === 'admin' && (counts === null || typeof counts.cancel_reasons_to_review === 'number');
    const cancels = counts?.cancel_reasons_to_review ?? null;
    const showReviews = ctx.role === 'admin' && (counts === null || typeof counts.compensation_reviews_to_decide === 'number');
    const reviews = counts?.compensation_reviews_to_decide ?? null;
    const disputes = dp.ok ? dp.value.openCount : null;
    const reports = rp.ok ? rp.value : null;
    if (manual && !d.ok) ctx.announce(actionMessage(d.error.apiCode, d.error.detail), 'alert');
    ctx.setCounts({ employers: emps.length, held: held.length, soonestHeldMs: held[0] ? new Date(held[0].start_at).getTime() - Date.now() : null });
    clear(body);
    const nothing = emps.length === 0 && held.length === 0 && (!showCancels || cancels === 0) && (!showReviews || reviews === 0) && disputes === 0 && reports?.openCount === 0;
    head.summary.textContent = nothing ? T.dashNothing : '';
    const oldestEmp = emps[0] ? Date.now() - new Date(emps[0].submitted_at).getTime() : 0;
    const waiting = counts?.employers_waiting ?? emps.length; // the count function is not capped at 100
    const late = counts?.employers_late ?? emps.filter((x) => x.late).length;
    const soonest = held[0] ? new Date(held[0].start_at).getTime() - Date.now() : null;
    const count = (n: number): string => (n === CAP ? T.dashCapped(CAP) : String(n));
    const tile = (title: string, n: number, lines: Array<Node | string>, page: 'employers' | 'held'): HTMLElement =>
      el('section', { class: 'tile', attrs: { 'aria-label': title } }, el('h3', { text: title }), el('p', { class: 'big', text: count(n) }),
        ...(n === 0 ? [el('p', { class: 'sub', text: T.dashNothing })] : lines.map((l) => el('p', { class: 'sub' }, l))),
        button(T.dashOpenQueue, () => ctx.navigate(page), { kind: 'secondary', label: `${T.dashOpenQueue}: ${title}` }));
    body.append(el('section', { class: 'panel', attrs: { 'aria-label': T.dashWaiting } }, el('h2', { text: T.dashWaiting }),
      el('div', { class: 'tiles' },
        tile(T.navEmployers, waiting, [T.dashOldest(relative(oldestEmp)), late > 0 ? chip('danger', T.dashLate(late)) : T.dashPromise], 'employers'),
        tile(T.navHeld, held.length, [soonest !== null ? (soonest <= 0 ? chip('danger', T.heldStarted) : T.dashSoonest(relative(soonest))) : '', soonest !== null && soonest > 0 && soonest < 3 * 3_600_000 ? chip('warning', T.navStartsSoon) : '',
          ...(counts && counts.held_starting_24h > 0 ? [T.dashStarting24h(counts.held_starting_24h)] : []),
          ...(counts && counts.pay_flagged > 0 ? [T.dashPayFlagged(counts.pay_flagged)] : [])], 'held'),
        showCancels ? cancelTile(cancels) : null,
        showReviews ? reviewTile(reviews) : null,
        disputeTile(disputes), reportTile(reports))));
    const first = held[0];
    if (first && soonest !== null && soonest > 0 && soonest < 3 * 3_600_000) {
      body.append(el('section', { class: 'panel panel-warning', attrs: { 'aria-label': T.dashNeedsLook } }, el('h2', { text: T.dashNeedsLook }),
        el('p', {}, icon('alert'), ' ', T.dashStartsIn(relative(soonest), first.title)), button(T.dashReviewNow, () => ctx.navigate('held', first.job_id), { kind: 'primary' })));
    }
    body.append(todayPanel(counts));
  }

  function cancelTile(n: number | null): HTMLElement {
    return el('section', { class: 'tile', attrs: { 'aria-label': T.dashCancels } }, el('h3', { text: T.dashCancels }),
      n === null ? el('p', { class: 'sub' }, icon('alert'), ' ', T.dashCancelsError) : el('p', { class: 'big', text: String(n) }),
      n === 0 ? el('p', { class: 'sub', text: T.dashNothing }) : el('p', { class: 'sub', text: T.dashCancelsWhat }),
      n !== null && n > 0 ? el('p', { class: 'sub' }, chip('danger', T.cancelFollowUp)) : null,
      button(T.dashOpenQueue, () => ctx.navigate('cancels'), { kind: 'secondary', label: `${T.dashOpenQueue}: ${T.dashCancels}` }));
  }

  function reviewTile(n: number | null): HTMLElement {
    return el('section', { class: 'tile', attrs: { 'aria-label': T.dashReviews } }, el('h3', { text: T.dashReviews }),
      n === null ? el('p', { class: 'sub' }, icon('alert'), ' ', T.dashCancelsError) : el('p', { class: 'big', text: String(n) }),
      n === 0 ? el('p', { class: 'sub', text: T.dashNothing }) : el('p', { class: 'sub', text: T.dashReviewsWhat }),
      n !== null && n > 0 ? el('p', { class: 'sub' }, chip('warning', T.compNeedsDecision)) : null,
      button(T.dashOpenQueue, () => ctx.navigate('compensation'), { kind: 'secondary', label: `${T.dashOpenQueue}: ${T.dashReviews}` }));
  }

  function reportTile(r: { openCount: number; underageOpen: number; pingCount: number } | null): HTMLElement {
    return el('section', { class: 'tile', attrs: { 'aria-label': T.dashReports } }, el('h3', { text: T.dashReports }),
      r === null ? el('p', { class: 'sub' }, icon('alert'), ' ', T.dashCancelsError) : el('p', { class: 'big', text: String(r.openCount) }),
      r !== null && r.openCount === 0 ? el('p', { class: 'sub', text: T.dashNothing }) : r !== null ? el('p', { class: 'sub', text: T.dashReportsWhat(r.underageOpen, r.pingCount) }) : null,
      r !== null && r.underageOpen > 0 ? el('p', { class: 'sub' }, chip('danger', T.repUnder18)) : null,
      button(T.dashOpenQueue, () => ctx.navigate('reports'), { kind: 'secondary', label: `${T.dashOpenQueue}: ${T.dashReports}` }));
  }

  function disputeTile(n: number | null): HTMLElement {
    return el('section', { class: 'tile', attrs: { 'aria-label': T.dashDisputes } }, el('h3', { text: T.dashDisputes }),
      n === null ? el('p', { class: 'sub' }, icon('alert'), ' ', T.dashCancelsError) : el('p', { class: 'big', text: String(n) }),
      n === 0 ? el('p', { class: 'sub', text: T.dashNothing }) : el('p', { class: 'sub', text: T.dashDisputesWhat }),
      n !== null && n > 0 ? el('p', { class: 'sub' }, chip('warning', T.compNeedsDecision)) : null,
      button(T.dashOpenQueue, () => ctx.navigate('disputes'), { kind: 'secondary', label: `${T.dashOpenQueue}: ${T.dashDisputes}` }));
  }

  function todayPanel(counts: DashboardCounts | null): HTMLElement {
    const panel = el('section', { class: 'panel', attrs: { 'aria-label': T.dashToday } }, el('h2', { text: T.dashToday }));
    if (!counts) {
      panel.append(el('p', {}, icon('alert'), ' ', T.dashTodayError), button(T.tryAgain, () => void load(true), { kind: 'secondary' }));
      return panel;
    }
    const t = counts.today;
    const figures: Array<[string, number]> = [
      [T.dashNewEmployers, t.new_employers], [T.dashJobsPosted, t.jobs_posted], [T.dashJobsApproved, t.jobs_approved], [T.dashJobsRemoved, t.jobs_removed],
      [T.dashNewSeekers, t.new_seekers], [T.dashApplications, t.applications], [T.dashVerified, t.verified], [T.dashActions, t.admin_actions],
    ];
    panel.append(el('ul', { class: 'tiles-small' }, ...figures.map(([label, n]) => el('li', { class: 'tile' }, el('span', { class: 'sub', text: label }), el('span', { class: 'strong', text: String(n) })))));
    return panel;
  }

  void load();
  const stop = startPoller(() => void load());
  return () => { disposed = true; stop(); };
}
