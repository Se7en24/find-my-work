// Held job queue (SA-70 to SA-75). With the D30 gate only the text check holds a job, and the job of an unapproved employer cannot be
// approved. Two panes, soonest start first, warning chips at 3 h and 1 h,
// approve in one press, remove with six reason codes (keys 1 to 6), JOB_STARTED conflict handling, double-click safety.
import { listHeldJobs, approveJob, removeJob, type HeldJobItem } from '../api';
import { T, REMOVE_REASONS, reasonLabel, stateLabel } from '../lib/copy';
import { clear, el, chip, icon } from '../lib/dom';
import { actionMessage, EMPLOYER_NOT_APPROVED } from '../lib/errors';
import { formatIstTime12, formatRupees, relative, relativeShort } from '../lib/format';
import type { KeyAction } from '../lib/keys';
import { maskPhone } from '../lib/mask';
import { hashFor } from '../lib/router';
import { button, emptyState, errorPanel, openDialog, pageHead, skeleton, startPoller, type Ctx } from '../ui/common';

const HOUR = 3_600_000;
const LIMIT = 100;

export function startChipInfo(startAt: string, now: number): { kind: 'started' | 'danger' | 'warning' | 'plain'; text: string } {
  const left = new Date(startAt).getTime() - now;
  if (left <= 0) return { kind: 'started', text: T.heldStarted };
  if (left < HOUR) return { kind: 'danger', text: T.heldStartsIn(relativeShort(left)) };
  if (left < 3 * HOUR) return { kind: 'warning', text: T.heldStartsIn(relativeShort(left)) };
  return { kind: 'plain', text: T.heldStartsIn(relativeShort(left)) };
}

function startChipEl(startAt: string, forceStarted: boolean): HTMLElement {
  const i = forceStarted ? { kind: 'started' as const, text: T.heldStarted } : startChipInfo(startAt, Date.now());
  const node = i.kind === 'plain' ? el('span', { class: 'when', text: i.text }) : chip(i.kind === 'warning' ? 'warning' : 'danger', i.text);
  node.setAttribute('data-start', startAt);
  if (forceStarted) node.setAttribute('data-forced', '1');
  return node;
}

/** Rule codes out of whatever shape the server stores (codes only are shown, never matched text). */
export function matchCodes(m: unknown): string[] {
  if (!Array.isArray(m)) return [];
  const out: string[] = [];
  for (const x of m) {
    if (typeof x === 'string') out.push(x);
    else if (x && typeof x === 'object') {
      const o = x as Record<string, unknown>;
      const v = o.rule ?? o.code ?? o.tag ?? o.kind ?? o.type;
      out.push(typeof v === 'string' ? v : typeof v === 'number' ? `rule_${v}` : 'rule');
    }
  }
  return out.filter((c) => /^[a-z0-9_.:-]{1,40}$/i.test(c));
}

export function mountHeld(ctx: Ctx, routeId: string | null): () => void {
  let items: HeldJobItem[] = [];
  let status: 'loading' | 'ready' | 'error' = 'loading';
  let selectedId: string | null = routeId;
  const working = new Set<string>();
  const forcedStarted = new Set<string>();
  let loadedOnce = false;
  let disposed = false;
  let pickReason: ((n: number) => void) | null = null;

  const head = pageHead(T.heldTitle, () => void load(true));
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root, body);
  const listEl = el('ul', { class: 'queue-list', attrs: { 'aria-label': T.heldTitle } });
  const preview = el('section', { class: 'review', attrs: { 'aria-label': T.heldOnlyYou } });
  const status2 = el('div');

  /** D30: the server refuses to approve a job while its employer is waiting or not approved. */
  const unapproved = (j: HeldJobItem): boolean => j.employer_approval_state === 'waiting' || j.employer_approval_state === 'rejected';

  function isStarted(j: HeldJobItem): boolean { return forcedStarted.has(j.job_id) || new Date(j.start_at).getTime() <= Date.now(); }

  async function load(manual = false): Promise<void> {
    if (!loadedOnce) { status = 'loading'; draw(); }
    head.setRefreshing(true);
    const r = await ctx.guard(() => listHeldJobs(LIMIT), { consequential: false });
    head.setRefreshing(false);
    if (disposed) return;
    if (!r.ok) {
      if (!loadedOnce) { status = 'error'; draw(); }
      if (manual) ctx.announce(actionMessage(r.error.apiCode, r.error.detail), 'alert');
      return;
    }
    const sig = (x: HeldJobItem[]): string => x.map((j) => j.job_id + j.employer_approval_state).join(',');
    const same = loadedOnce && sig(items) === sig(r.value);
    items = r.value;
    loadedOnce = true;
    status = 'ready';
    if (!selectedId || !items.some((j) => j.job_id === selectedId)) selectedId = items[0]?.job_id ?? null;
    head.setUpdated(Date.now());
    pushCounts();
    if (!same) draw();
  }

  function pushCounts(): void {
    const first = items[0];
    ctx.setCounts({ held: items.length, soonestHeldMs: first ? new Date(first.start_at).getTime() - Date.now() : null });
  }

  function draw(): void {
    clear(body);
    head.summary.textContent = '';
    if (status === 'loading') { body.append(skeleton()); return; }
    if (status === 'error') { body.append(errorPanel(T.errPage, () => void load(true))); return; }
    if (!items.length) { body.append(emptyState(T.heldEmpty, T.heldEmptyHint)); return; }
    const oldest = Math.min(...items.map((j) => new Date(j.created_at).getTime()));
    head.summary.textContent = `${T.heldSummary(items.length, relative(Date.now() - oldest))} ${T.heldSort}.`;
    drawList();
    drawPreview();
    body.append(el('div', { class: 'two-pane' }, el('div', { class: 'pane-list' }, listEl, el('p', { class: 'hint kb-hint', text: T.shortcutsHint })), preview), status2);
  }

  function drawList(): void {
    clear(listEl);
    for (const j of items) {
      const sel = j.job_id === selectedId;
      const hits = matchCodes(j.screening_matches).length;
      const b = el('button', { class: `queue-item${sel ? ' is-selected' : ''}`, attrs: { type: 'button', 'data-id': j.job_id, 'aria-current': sel ? 'true' : null } },
        startChipEl(j.start_at, forcedStarted.has(j.job_id)),
        el('span', { class: 'strong', text: j.title }),
        el('span', { class: 'sub', text: `${j.employer_label || j.business_name || 'Employer'}` }),
        hits > 0 ? chip('warning', `${T.heldHit}: ${hits}`) : null);
      b.addEventListener('click', () => select(j.job_id));
      listEl.append(el('li', {}, b));
    }
  }

  function select(id: string, focus = false): void {
    selectedId = id;
    try { window.history.replaceState(null, '', hashFor('held', id)); } catch { /* ignore */ }
    drawList();
    drawPreview();
    if (focus) listEl.querySelector<HTMLElement>(`[data-id="${CSS.escape(id)}"]`)?.focus();
  }

  function drawPreview(): void {
    clear(preview);
    const j = items.find((x) => x.job_id === selectedId);
    if (!j) { preview.append(el('p', { class: 'hint', text: T.heldNoSelection })); return; }
    const busy = working.has(j.job_id);
    const started = isStarted(j);
    const unit = j.pay_type === 'per_day' ? '/day' : j.pay_type === 'per_hour' ? '/hour' : ' fixed';
    const codes = matchCodes(j.screening_matches);
    const employer = j.employer_label || j.business_name || 'Employer';
    const card = el('div', { class: 'job-card', attrs: { role: 'region', 'aria-label': T.heldPreviewLabel } },
      el('p', { class: 'overline', text: T.heldPreviewLabel }),
      el('div', { class: 'job-card-top' }, el('h2', { class: 'job-title', text: j.title, attrs: { id: 'job-title' } }), el('span', { class: 'pay', text: `${formatRupees(j.amount_inr)}${unit}` })),
      el('p', { class: 'strong', text: employer }),
      el('p', { text: `${formatIstTime12(j.start_at)} to ${formatIstTime12(j.end_at)}. ${j.needed_count} needed, ${j.backup_count} backup.` }),
      j.location_exposure ? el('p', { class: 'sub', text: j.location_exposure === 'exact' ? 'Place shown exactly to workers' : 'Place shown as a circle to workers' }) : null,
      j.category_label ? el('p', { class: 'sub', text: j.category_label }) : null,
      el('p', { class: 'pre', text: j.description || '' }),
      j.requirements ? el('p', { class: 'pre sub', text: j.requirements }) : null);
    const payNote = j.pay_flag === 'low' ? T.heldPayLow : j.pay_flag === 'high' ? T.heldPayHigh : T.heldPayOk;
    const only = el('div', { class: 'only-you' },
      el('h3', { text: T.heldOnlyYou }),
      el('p', {}, `Employer: ${employer} (${j.verification_level === 'verified' ? T.heldEmployerVerified : T.heldEmployerNew})`),
      el('p', {}, T.heldApproval(stateLabel(j.employer_approval_state)), ' ', button(T.heldOpenEmployer, () => ctx.navigate('employers', j.employer_id), { kind: 'link', label: `${T.heldOpenEmployer}: ${employer}` })),
      el('p', {}, `Phone: `, el('span', { class: 'phone-masked', text: j.phone_masked ? maskPhone(j.phone_masked) : '' })),
      el('p', {}, `${T.heldPosted(relative(Date.now() - new Date(j.created_at).getTime()))}. ${T.heldFirstJob(!j.first_job_cleared)}`),
      el('p', {}, j.pay_flag ? chip('warning', payNote) : payNote),
      el('p', {}, codes.length ? chip('warning', T.heldHits(codes.length)) : T.heldNoHits),
      ...codes.map((c) => el('p', { class: 'hit' }, chip('warning', T.heldHit), ' ', T.heldRule(c))),
      el('p', { class: 'sub', text: `Request ...${j.job_id.slice(-4)}` }));
    const actions = el('div', { class: 'review-actions' },
      button(T.approveButton, () => void approve(j), { kind: 'primary', big: true, disabled: busy || started || unapproved(j), id: 'approve-btn', label: `${T.approveButton}: ${j.title}` }),
      button(T.removeButton, () => openRemove(j), { kind: 'danger', big: true, disabled: busy, id: 'remove-btn', label: `${T.removeButton}: ${j.title}` }),
      busy ? el('span', { class: 'sub', text: T.working }) : null);
    preview.append(card, only, actions, el('p', { class: 'hint', text: started ? T.approveStartedDisabled : unapproved(j) ? T.heldNeedsApproval : T.approveNote }));
  }

  function finishRemoval(id: string): void {
    const idx = items.findIndex((x) => x.job_id === id);
    items = items.filter((x) => x.job_id !== id);
    forcedStarted.delete(id);
    const next = items[Math.min(idx, items.length - 1)];
    selectedId = next?.job_id ?? null;
    pushCounts();
    draw();
    if (next) listEl.querySelector<HTMLElement>(`[data-id="${CSS.escape(next.job_id)}"]`)?.focus();
    else (body.querySelector<HTMLElement>('.empty-title') ?? head.h1).focus();
  }

  async function approve(j: HeldJobItem): Promise<void> {
    if (working.has(j.job_id)) return;
    if (isStarted(j)) { ctx.announce(T.approveStarted, 'alert'); return; }
    if (unapproved(j)) { ctx.announce(T.heldNeedsApproval, 'alert'); return; }
    working.add(j.job_id);
    drawPreview();
    const r = await ctx.guard(() => approveJob(j.job_id), { consequential: true });
    working.delete(j.job_id);
    if (disposed) return;
    if (!r.ok) {
      const c = r.error.apiCode;
      if (r.error.detail === EMPLOYER_NOT_APPROVED) { ctx.announce(T.heldNeedsApproval, 'alert'); drawPreview(); void load(); return; } // still held
      ctx.announce(c === 'NOT_FOUND' ? T.approveGone : c === 'INVALID_STATE' ? T.approveGone : actionMessage(c, r.error.detail), 'alert');
      if (c === 'NOT_FOUND' || c === 'INVALID_STATE') { finishRemoval(j.job_id); return; }
      drawPreview();
      void load();
      return;
    }
    if (r.value.ok === false && r.value.code === 'JOB_STARTED') {
      forcedStarted.add(j.job_id);
      ctx.announce(T.approveStarted, 'alert');
      drawList(); drawPreview();
      return;
    }
    if (r.value.ok === false) { ctx.announce(T.errUnknown(r.value.code ?? 'UNKNOWN'), 'alert'); drawPreview(); return; }
    ctx.announce(r.value.changed === false ? T.approveAlready : T.approveDone);
    finishRemoval(j.job_id);
  }

  function openRemove(j: HeldJobItem): void {
    if (working.has(j.job_id)) return;
    const started = isStarted(j);
    let chosen = '';
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    const word = el('input', { class: 'input', attrs: { type: 'text', autocomplete: 'off', id: 'remove-word', 'aria-label': T.removeTypeWord, spellcheck: 'false' } });
    const wordRow = el('div', { class: 'field' }, el('label', { text: T.removeTypeWord, attrs: { for: 'remove-word' } }), word);
    const radios: HTMLInputElement[] = [];
    let confirmBtn: HTMLButtonElement | null = null;
    const needWord = (): boolean => started || chosen === 'other';
    const update = (): void => {
      wordRow.hidden = !needWord();
      if (confirmBtn) confirmBtn.disabled = !chosen || (needWord() && word.value.trim() !== 'REMOVE');
    };
    openDialog({
      title: T.removeTitle,
      role: 'alertdialog',
      build(b, h) {
        const group = el('fieldset', { class: 'fieldset' }, el('legend', { text: T.removeReasonLabel }));
        REMOVE_REASONS.forEach((r, i) => {
          const input = el('input', { attrs: { type: 'radio', name: 'reason', value: r.code, id: `reason-${r.code}` } });
          input.addEventListener('change', () => { chosen = r.code; msg.textContent = ''; update(); });
          radios.push(input);
          group.append(el('div', { class: 'radio' }, input, el('label', { attrs: { for: `reason-${r.code}` } }, `${i + 1}. ${r.label}`)));
        });
        word.addEventListener('input', update);
        confirmBtn = button(T.removeConfirm, () => void submit(h), { kind: 'danger', id: 'remove-confirm', disabled: true });
        b.append(el('p', { text: T.removeBody }), started ? el('p', { class: 'strip strip-danger' }, icon('alert'), T.removeStartedWarn) : '',
          group, wordRow, msg, el('div', { class: 'dialog-actions' }, button(T.cancel, () => h.close(), { kind: 'secondary' }), confirmBtn));
        pickReason = (n) => { const r = radios[n - 1]; if (r) { r.checked = true; r.dispatchEvent(new Event('change')); } };
        update();
      },
      onClose: () => { pickReason = null; },
      focus: () => radios[0] ?? null,
    });
    async function submit(h: { close(): void; setBusy(b: boolean): void }): Promise<void> {
      if (working.has(j.job_id)) return;
      if (!chosen) { msg.textContent = T.removeReasonNeeded; return; }
      if (needWord() && word.value.trim() !== 'REMOVE') return;
      working.add(j.job_id);
      h.setBusy(true);
      const r = await ctx.guard(() => removeJob(j.job_id, chosen), { consequential: true });
      working.delete(j.job_id);
      if (disposed) return;
      if (!r.ok) {
        h.setBusy(false);
        update();
        msg.textContent = actionMessage(r.error.apiCode, r.error.detail);
        if (r.error.apiCode === 'INVALID_STATE' || r.error.apiCode === 'NOT_FOUND') { h.close(); finishRemoval(j.job_id); }
        return;
      }
      h.close();
      ctx.announce(r.value.changed === false ? T.removeAlready : T.removeDone(reasonLabel(chosen)));
      finishRemoval(j.job_id);
    }
  }

  function onKey(a: KeyAction): void {
    if (a.type === 'reason') { pickReason?.(a.n); return; }
    const idx = items.findIndex((x) => x.job_id === selectedId);
    const cur = items[idx];
    if (a.type === 'move') {
      const n = items[Math.max(0, Math.min(items.length - 1, idx + a.dir))];
      if (n) select(n.job_id, true);
    } else if (!cur) return;
    else if (a.type === 'approve') { if (isStarted(cur)) ctx.announce(T.approveStarted, 'alert'); else void approve(cur); }
    else if (a.type === 'remove') openRemove(cur);
    else if (a.type === 'reveal') ctx.announce('Phone numbers can be revealed on the employer approval page.');
  }
  ctx.setKeyHandler(onKey);

  // times recompute each minute without reordering or moving focus
  const tick = window.setInterval(() => {
    listEl.querySelectorAll<HTMLElement>('[data-start]').forEach((n) => {
      const fresh = startChipEl(n.getAttribute('data-start') ?? '', n.hasAttribute('data-forced'));
      if (fresh.className !== n.className || fresh.textContent !== n.textContent) n.replaceWith(fresh);
    });
    pushCounts();
  }, 30_000);

  void load();
  const stopPoll = startPoller(() => void load());
  return () => { disposed = true; window.clearInterval(tick); stopPoll(); ctx.setKeyHandler(null); };
}
