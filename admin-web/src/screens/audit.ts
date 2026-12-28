// Audit log viewer (SA-90, SA-91): read only, newest first, cursor paging, codes only. Only allow-listed detail keys are rendered.
import { listAudit, type AuditItem } from '../api';
import { T, AUDIT_ACTIONS, auditTargetLabel, reasonLabel, reportNoteLabel, stateLabel } from '../lib/copy';
import { clear, el, chip } from '../lib/dom';
import { actionMessage } from '../lib/errors';
import { formatIst, istDayKey, shortId } from '../lib/format';
import type { KeyAction } from '../lib/keys';
import { hashFor } from '../lib/router';
import { button, emptyState, errorPanel, field, pageHead, skeleton, type Ctx } from '../ui/common';

const PAGE = 50;
const CODE = /^[a-z_]{2,32}$/;
const SENSITIVE: ReadonlySet<string> = new Set(['reveal_phone', 'reveal_safety_phone', 'view_employer_review']);
const PURPOSES: Readonly<Record<string, string>> = { safety_follow_up: T.auditPurposeSafety, recheck: T.auditPurposeRecheck, follow_up: T.auditPurposeFollowUp };
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Turns the details object into short coded phrases. Unknown keys and any non-code value are dropped. */
export function detailPhrases(d: Record<string, unknown> | null, action = ''): string[] {
  if (!d || typeof d !== 'object') return [];
  const out: string[] = [];
  if (typeof d.reason === 'string' && CODE.test(d.reason)) out.push(T.auditDetailReason(reasonLabel(d.reason)));
  if (typeof d.assisted === 'boolean') out.push(T.auditDetailAssisted(d.assisted));
  if (typeof d.purpose === 'string' && CODE.test(d.purpose)) out.push(T.auditDetailPurpose(Object.prototype.hasOwnProperty.call(PURPOSES, d.purpose) ? (PURPOSES[d.purpose] as string) : d.purpose));
  if (typeof d.created === 'boolean') out.push(T.auditDetailCreated(d.created));
  if (typeof d.active === 'boolean') out.push(T.auditDetailActive(d.active));
  if (d.note_present === true) out.push(T.auditDetailNote);
  if (action === 'resolve_report') { if (d.outcome === 'actioned' || d.outcome === 'dismissed') out.push(T.auditDetailReportOutcome(d.outcome === 'actioned')); }
  else if (action === 'resolve_dispute') { if (d.outcome === 'upheld' || d.outcome === 'rejected') out.push(T.auditDetailOutcomeDispute(d.outcome === 'upheld')); }
  else if (d.outcome === 'upheld' || d.outcome === 'waived') out.push(T.auditDetailOutcome(d.outcome === 'upheld'));
  if (d.emergency_claimed === true) out.push(T.auditDetailEmergency);
  if (typeof d.note === 'string' && CODE.test(d.note) && d.note !== 'none') out.push(T.auditDetailNoteCode(reportNoteLabel(d.note)));
  if (typeof d.days === 'number' && Number.isInteger(d.days) && d.days > 0 && d.days <= 30) out.push(T.auditDetailDays(d.days));
  if (d.kind === 'new' || d.kind === 'change') out.push(T.auditDetailKind(d.kind === 'change'));
  if (typeof d.state === 'string' && CODE.test(d.state)) out.push(T.auditDetailState(stateLabel(d.state)));
  return out;
}

/** "job ...3f9a". A category target is its slug, which is shown whole. */
export function targetText(type: string | null, id: string | null): string {
  return `${auditTargetLabel(type ?? '')} ${id ? (type === 'category' ? id : shortId(id)) : ''}`.trim();
}

export function filterRows(rows: AuditItem[], action: string, from: string, to: string): AuditItem[] {
  return rows.filter((r) => {
    if (action && r.action !== action) return false;
    const day = istDayKey(r.created_at);
    if (from && day < from) return false;
    if (to && day > to) return false;
    return true;
  });
}

export function mountAudit(ctx: Ctx, meId: string): () => void {
  let rows: AuditItem[] = [];
  let next: number | null = null;
  let status: 'loading' | 'ready' | 'error' = 'loading';
  let disposed = false;
  let selected = 0;

  const head = pageHead(T.auditTitle, () => void load(true));
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root, body);

  const action = el('select', { class: 'input', attrs: { id: 'f-action' } }, el('option', { text: T.auditAny, attrs: { value: '' } }), ...Object.entries(AUDIT_ACTIONS).map(([k, v]) => el('option', { text: v, attrs: { value: k } })));
  const from = el('input', { class: 'input', attrs: { type: 'date', id: 'f-from' } });
  const to = el('input', { class: 'input', attrs: { type: 'date', id: 'f-to' } });
  const filters = el('form', { class: 'filters', attrs: { 'aria-label': 'Filters' } },
    field(T.auditFilterAction, action).root, field(T.auditFilterFrom, from).root, field(T.auditFilterTo, to).root,
    el('div', { class: 'filter-buttons' }, button(T.auditApply, null, { kind: 'primary', type: 'submit' }), button(T.auditClear, () => { action.value = ''; from.value = ''; to.value = ''; draw(); }, { kind: 'secondary' })));
  filters.addEventListener('submit', (e) => { e.preventDefault(); selected = 0; draw(); });

  async function load(manual = false): Promise<void> {
    if (ctx.role !== 'admin') { draw(); return; }
    if (status !== 'ready') { status = 'loading'; draw(); }
    head.setRefreshing(true);
    const r = await ctx.guard(() => listAudit(PAGE, null), { consequential: false });
    head.setRefreshing(false);
    if (disposed) return;
    if (!r.ok) { if (status !== 'ready') { status = 'error'; draw(); } if (manual) ctx.announce(actionMessage(r.error.apiCode, r.error.detail), 'alert'); return; }
    rows = r.value.items; next = r.value.nextCursor; status = 'ready';
    head.setUpdated(Date.now());
    draw();
  }

  async function older(): Promise<void> {
    if (next === null) return;
    const cursor = next;
    const r = await ctx.guard(() => listAudit(PAGE, cursor), { consequential: false });
    if (disposed) return;
    if (!r.ok) { ctx.announce(actionMessage(r.error.apiCode, r.error.detail), 'alert'); return; }
    const seen = new Set(rows.map((x) => x.id));
    rows = rows.concat(r.value.items.filter((x) => !seen.has(x.id)));
    next = r.value.nextCursor;
    draw();
  }

  function draw(): void {
    clear(body);
    head.summary.textContent = '';
    if (ctx.role !== 'admin') { body.append(el('div', { class: 'panel' }, el('p', { text: T.auditRoleOnly }))); return; }
    if (status === 'loading') { body.append(skeleton()); return; }
    if (status === 'error') { body.append(errorPanel(T.errPage, () => void load(true))); return; }
    body.append(filters, el('p', { class: 'hint', text: T.auditFilterNote }));
    const shown = filterRows(rows, action.value, from.value, to.value);
    if (!rows.length) { body.append(emptyState(T.auditEmpty, '')); return; }
    if (!shown.length) body.append(emptyState(T.auditNoMatch, ''));
    else {
      head.summary.textContent = T.auditRange(shown.length, formatIst(shown[0]!.created_at), formatIst(shown[shown.length - 1]!.created_at));
      const table = el('table', { class: 'table' }, el('caption', { class: 'sr-only', text: T.auditTitle }),
        el('thead', {}, el('tr', {}, ...[T.auditColWhen, T.auditColAdmin, T.auditColAction, T.auditColTarget, T.auditColDetail].map((h) => el('th', { text: h, attrs: { scope: 'col' } })))));
      const tb = el('tbody');
      shown.forEach((r, i) => {
        const sensitive = SENSITIVE.has(r.action);
        const tr = el('tr', { class: `${sensitive ? 'row-sensitive ' : ''}${i === selected ? 'row-selected' : ''}`, attrs: { tabindex: i === selected ? '0' : '-1', 'data-audit': String(r.id) } },
          el('th', { attrs: { scope: 'row' } }, el('time', { text: formatIst(r.created_at, true), attrs: { datetime: r.created_at, title: r.created_at } })),
          el('td', { text: r.actor_id === meId ? T.auditYou : r.actor_id ? r.actor_id.slice(0, 6) : r.actor_kind }),
          el('td', {}, AUDIT_ACTIONS[r.action] ?? r.action, sensitive ? el('span', { class: 'sub' }, chip('warning', T.auditSensitive)) : null),
          // an admin action on a user is always about an employer, so it links to their approval page
          el('td', {}, r.actor_kind === 'admin' && r.target_type === 'user' && r.target_id && UUID.test(r.target_id) && (r.action.startsWith('user_') || r.action === 'flag_minor' || r.action === 'request_deletion_for_user')
            ? el('a', { text: targetText(r.target_type, r.target_id), attrs: { href: hashFor('useractions', r.target_id), 'aria-label': T.auditOpenUser(shortId(r.target_id)) } })
            : r.actor_kind === 'admin' && r.target_type === 'user' && r.target_id && UUID.test(r.target_id)
            ? el('a', { text: targetText(r.target_type, r.target_id), attrs: { href: hashFor('employers', r.target_id), 'aria-label': T.auditOpenEmployer(shortId(r.target_id)) } })
            : targetText(r.target_type, r.target_id)),
          el('td', { text: detailPhrases(r.details, r.action).join('. ') }));
        tr.addEventListener('focus', () => { selected = i; }, true);
        tb.append(tr);
      });
      table.append(tb);
      body.append(el('div', { class: 'table-wrap', attrs: { tabindex: '0', role: 'region', 'aria-label': T.auditTitle } }, table));
    }
    body.append(next !== null ? button(T.auditOlder, () => void older(), { kind: 'secondary', id: 'audit-older' }) : el('p', { class: 'hint', text: T.auditNoMore }));
  }

  function onKey(a: KeyAction): void {
    const trs = Array.from(body.querySelectorAll<HTMLElement>('tbody tr'));
    if (a.type === 'move' && trs.length) {
      selected = Math.max(0, Math.min(trs.length - 1, selected + a.dir));
      trs.forEach((t, i) => { t.tabIndex = i === selected ? 0 : -1; t.classList.toggle('row-selected', i === selected); });
      trs[selected]?.focus();
    } else if (a.type === 'focusFilters') action.focus();
  }
  ctx.setKeyHandler(onKey);

  void load();
  return () => { disposed = true; ctx.setKeyHandler(null); };
}
