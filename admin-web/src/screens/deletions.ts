// Deletions (slice 7 round 2, D34): accounts waiting for erasure, deleted by the person or marked under 18. Read only. A held erasure
// waits on purpose and says why. No name and no phone number: a masked reference only.
import { listDeletions, type DeletionItem } from '../api';
import { T } from '../lib/copy';
import { clear, el, chip } from '../lib/dom';
import { actionMessage } from '../lib/errors';
import { formatIst } from '../lib/format';
import { emptyState, errorPanel, pageHead, skeleton, startPoller, type Ctx } from '../ui/common';

export function mountDeletions(ctx: Ctx): () => void {
  let items: DeletionItem[] = [];
  let counts = { held: 0, failed: 0 };
  let status: 'loading' | 'ready' | 'error' = 'loading';
  let disposed = false;
  const head = pageHead(T.delTitle, () => void load(true));
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root, el('p', { class: 'hint', text: T.delIntro }), body);

  async function load(manual = false): Promise<void> {
    if (status !== 'ready') { status = 'loading'; draw(); }
    head.setRefreshing(true);
    const r = await ctx.guard(() => listDeletions(100), { consequential: false });
    if (disposed) return;
    head.setRefreshing(false);
    if (!r.ok) {
      if (status !== 'ready') { status = 'error'; draw(); } else if (manual) ctx.announce(actionMessage(r.error.apiCode, r.error.detail), 'alert');
      return;
    }
    const before = JSON.stringify([items, counts]);
    items = r.value.items; counts = { held: r.value.heldCount, failed: r.value.failedCount };
    status = 'ready';
    head.setUpdated(Date.now());
    if (before !== JSON.stringify([items, counts]) || manual) draw();
  }

  function draw(): void {
    clear(body);
    head.summary.textContent = '';
    if (status === 'loading') { body.append(skeleton()); return; }
    if (status === 'error') { body.append(errorPanel(T.errPage, () => void load(true))); return; }
    head.summary.textContent = T.delSummary(counts.held, counts.failed);
    if (!items.length) { body.append(emptyState(T.delEmpty, T.delEmptyHint)); return; }
    const t = el('table', { class: 'table' }, el('caption', { class: 'sr-only', text: T.delTitle }),
      el('thead', {}, el('tr', {}, ...[T.delColRef, T.delColKind, T.delColStatus, T.delColRequested, T.delColPurge, T.delColHeld].map((h) => el('th', { text: h, attrs: { scope: 'col' } })))));
    t.append(el('tbody', {}, ...items.map((it) => el('tr', { attrs: { 'data-ref': it.ref } },
      el('th', { attrs: { scope: 'row' } }, el('code', { text: it.ref })),
      el('td', { text: it.kind === 'minor' ? T.delKindMinor : T.delKindUser }),
      el('td', { text: it.status === 'banned' ? T.delStatusBanned : T.delStatusPending }),
      el('td', { text: it.requested_at ? formatIst(it.requested_at) : '' }),
      el('td', { text: it.purge_at ? formatIst(it.purge_at) : '' }),
      el('td', {}, it.held_reason === 'compensation' ? chip('warning', T.delHeldCompensation, 'lock') : it.held_reason === 'reports' ? chip('warning', T.delHeldReports, 'lock') : T.delHeldNone,
        it.failed ? el('span', { class: 'sub' }, chip('danger', T.delFailed), ' ', T.delFailedNote) : null)))));
    body.append(el('div', { class: 'table-wrap', attrs: { tabindex: '0', role: 'region', 'aria-label': T.delTitle } }, t));
  }

  void load();
  const stop = startPoller(() => void load());
  return () => { disposed = true; stop(); };
}
