// User actions (slice 7, D33 #4): ban, restore, suspend 1 to 30 days, lift a suspension. Admin role only, fresh code, audited. The server
// refuses an admin account and yourself. There is no user lookup on the server, so the page is opened from a report about a person or by
// pasting the ID; each dialog states what the action does before it is confirmed.
import { userAction, type UserAction } from '../api';
import { T, USER_ACTION_REASONS } from '../lib/copy';
import { clear, el, icon } from '../lib/dom';
import { actionMessage } from '../lib/errors';
import { formatIst } from '../lib/format';
import { button, field, openDialog, pageHead, textInput, type Ctx, type DialogHandle } from '../ui/common';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function validDays(v: string): number | null {
  return /^[0-9]{1,2}$/.test(v.trim()) && Number(v) >= 1 && Number(v) <= 30 ? Number(v) : null;
}

export function mountUserActions(ctx: Ctx, routeId: string | null, meId: string): () => void {
  let disposed = false;
  const head = pageHead(T.uaTitle, null);
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root, body);
  if (ctx.role !== 'admin') { body.append(el('div', { class: 'panel' }, el('p', { text: T.uaRoleOnly }))); return () => undefined; }

  const input = textInput({ maxlength: 36 });
  input.value = routeId ?? '';
  const idField = field(T.uaId, input, T.uaIdHint);
  const result = el('div', { class: 'strip strip-info', attrs: { hidden: true, role: 'status', id: 'ua-result' } });
  const problem = el('div', { class: 'strip strip-danger', attrs: { hidden: true, role: 'alert', id: 'ua-problem' } });
  const show = (n: HTMLElement, m: string): void => { clear(n); n.hidden = !m; if (m) n.append(icon(n === problem ? 'alert' : 'check'), ' ', m); };
  const buttons = el('div', { class: 'actions' },
    button(T.uaBan, () => open('ban'), { kind: 'danger', id: 'ua-ban' }), button(T.uaRestore, () => open('restore'), { kind: 'secondary', id: 'ua-restore' }),
    button(T.uaSuspend, () => open('suspend'), { kind: 'secondary', id: 'ua-suspend' }), button(T.uaUnsuspend, () => open('unsuspend'), { kind: 'secondary', id: 'ua-unsuspend' }));
  body.append(el('p', { class: 'hint', text: T.uaIntro }), el('div', { class: 'panel' }, idField.root, buttons), problem, result,
    el('p', {}, button(T.uaBackToReports, () => ctx.navigate('reports'), { kind: 'link' })));

  function target(): string | null {
    const id = input.value.trim().toLowerCase();
    idField.error.textContent = '';
    if (!UUID.test(id)) { idField.error.textContent = T.uaBad; return null; }
    return id;
  }

  function open(action: UserAction): void {
    show(result, ''); show(problem, '');
    const found = target();
    if (!found) return;
    const id: string = found;
    const withReason = action === 'ban' || action === 'suspend';
    const reason = el('select', { class: 'input', attrs: { id: 'ua-reason' } }, el('option', { text: '', attrs: { value: '' } }), ...USER_ACTION_REASONS.map((x) => el('option', { text: x.label, attrs: { value: x.code } })));
    const rf = field(T.uaReason, reason);
    const days = textInput({ maxlength: 2, inputmode: 'numeric' });
    const df = field(T.uaDays, days);
    const effect = action === 'ban' ? T.uaBanEffect : action === 'restore' ? T.uaRestoreEffect : action === 'suspend' ? T.uaSuspendEffectAny : T.uaUnsuspendEffect;
    const title = { ban: T.uaBanTitle, restore: T.uaRestoreTitle, suspend: T.uaSuspendTitle, unsuspend: T.uaUnsuspendTitle }[action];
    const confirm = { ban: T.uaConfirmBan, restore: T.uaConfirmRestore, suspend: T.uaConfirmSuspend, unsuspend: T.uaConfirmUnsuspend }[action];
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    reason.addEventListener('change', () => { rf.error.textContent = ''; });
    days.addEventListener('input', () => { df.error.textContent = ''; });
    openDialog({
      title,
      build(b, h) {
        b.append(el('p', { class: 'strong', text: T.uaForId(id.slice(-4)) }), el('p', { text: effect }), ...(withReason ? [rf.root] : []), ...(action === 'suspend' ? [df.root] : []), msg,
          el('p', { class: 'hint', text: T.uaRecorded }),
          el('div', { class: 'dialog-actions' }, button(T.cancel, () => h.close(), { kind: 'secondary' }), button(confirm, () => void submit(h), { kind: action === 'ban' ? 'danger' : 'primary', id: 'ua-confirm' })));
      },
      focus: () => (withReason ? reason : null),
    });
    async function submit(h: DialogHandle): Promise<void> {
      if (withReason && !reason.value) { rf.error.textContent = T.removeReasonNeeded; return; }
      const d = action === 'suspend' ? validDays(days.value) : null;
      if (action === 'suspend' && d === null) { df.error.textContent = T.uaDaysBad; return; }
      msg.textContent = '';
      h.setBusy(true);
      const r = await ctx.guard(() => userAction(id, action, withReason ? reason.value : null, d), { consequential: true });
      if (disposed) return;
      if (!r.ok) {
        h.setBusy(false);
        const c = r.error.apiCode;
        msg.textContent = c === 'INVALID_STATE' && r.error.detail === 'admin' ? T.uaNotAllowed : actionMessage(c, r.error.detail);
        return;
      }
      h.close();
      const v = r.value;
      const text = !v.changed ? T.uaAlready : action === 'ban' ? T.uaBanned(v.cancelled_jobs, v.released_applications) : action === 'restore' ? T.uaRestored
        : action === 'suspend' ? T.uaSuspended(v.suspended_until ? formatIst(v.suspended_until) : '') : T.uaUnsuspended;
      show(result, text);
      ctx.announce(text);
      head.h1.focus();
    }
  }
  void meId; // the server refuses yourself with the same answer as an admin account
  return () => { disposed = true; };
}
