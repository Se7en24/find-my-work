// Shared UI pieces: context passed to screens, live region, dialogs with focus trap, page header, poller, buttons and fields.
import type { AdminRole } from '../api';
import { ApiError } from '../lib/errors';
import { clear, el, icon } from '../lib/dom';
import type { KeyAction, Page } from '../lib/keys';
import { relative } from '../lib/format';
import { T } from '../lib/copy';

export interface Counts { employers?: number; held?: number; soonestHeldMs?: number | null }

export type GuardResult<V> = { ok: true; value: V } | { ok: false; error: ApiError };

export interface Ctx {
  main: HTMLElement;
  role: AdminRole;
  announce(msg: string, kind?: 'status' | 'alert'): void;
  /** Runs a consequential call: asks for a fresh code first when the last one is older than 5 minutes (SA-08), maps errors, routes auth loss. */
  guard<V>(fn: () => Promise<V>, opts?: { consequential?: boolean }): Promise<GuardResult<V>>;
  setCounts(c: Counts): void;
  navigate(page: Page, id?: string | null): void;
  setKeyHandler(h: ((a: KeyAction) => void) | null): void;
  /** Clears anything sensitive held by the page (revealed numbers). Called on sign out, tab hide, dialog open. */
  onSensitiveClear(fn: () => void): () => void;
}

// ---------- live region ----------
let statusEl: HTMLElement | null = null;
let alertEl: HTMLElement | null = null;
export function mountLive(parent: HTMLElement): void {
  statusEl = el('div', { class: 'sr-only', attrs: { role: 'status', 'aria-live': 'polite', id: 'live-status' } });
  alertEl = el('div', { class: 'sr-only', attrs: { role: 'alert', id: 'live-alert' } });
  parent.append(statusEl, alertEl);
}
export function announce(msg: string, kind: 'status' | 'alert' = 'status'): void {
  const t = kind === 'alert' ? alertEl : statusEl;
  if (!t) return;
  t.textContent = '';
  // a tick later so a repeated message is announced again
  window.setTimeout(() => { t.textContent = msg; }, 20);
}

// ---------- buttons and fields ----------
export interface BtnOpts { kind?: 'primary' | 'secondary' | 'danger' | 'link'; label?: string; disabled?: boolean; id?: string; type?: 'button' | 'submit'; big?: boolean }
export function button(text: string, onClick: ((ev: MouseEvent) => void) | null, o: BtnOpts = {}): HTMLButtonElement {
  const b = el('button', {
    class: `btn btn-${o.kind ?? 'secondary'}${o.big ? ' btn-big' : ''}`, text, id: o.id,
    attrs: { type: o.type ?? 'button', 'aria-label': o.label, disabled: o.disabled },
  });
  if (onClick) b.addEventListener('click', onClick);
  return b;
}

export function field(label: string, input: HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement, hint?: string): { root: HTMLDivElement; error: HTMLElement } {
  const id = input.id || `f-${Math.random().toString(36).slice(2, 9)}`;
  input.id = id;
  const error = el('p', { class: 'field-error', attrs: { id: `${id}-err`, role: 'alert' } });
  const hintEl = hint ? el('p', { class: 'hint', text: hint, attrs: { id: `${id}-hint` } }) : null;
  input.setAttribute('aria-describedby', [hintEl ? `${id}-hint` : '', `${id}-err`].filter(Boolean).join(' '));
  const root = el('div', { class: 'field' }, el('label', { text: label, attrs: { for: id } }), input, hintEl, error);
  return { root, error };
}

export function textInput(o: { type?: string; name?: string; autocomplete?: string; maxlength?: number; inputmode?: string; value?: string } = {}): HTMLInputElement {
  return el('input', {
    class: 'input',
    attrs: { type: o.type ?? 'text', name: o.name, autocomplete: o.autocomplete ?? 'off', maxlength: o.maxlength, inputmode: o.inputmode, spellcheck: 'false', autocapitalize: 'off' },
  });
}

// ---------- dialogs ----------
interface OpenDialog { backdrop: HTMLElement; box: HTMLElement; opener: HTMLElement | null; onClose: (() => void) | null; trap: (e: KeyboardEvent) => void }
const stack: OpenDialog[] = [];
let onDialogOpen: (() => void) | null = null;
export function setDialogOpenHook(fn: () => void): void { onDialogOpen = fn; }
export function dialogOpen(): boolean { return stack.length > 0; }

const FOCUSABLE = 'a[href],button:not([disabled]),input:not([disabled]),select:not([disabled]),textarea:not([disabled]),[tabindex]:not([tabindex="-1"])';

export interface DialogHandle { box: HTMLElement; close(): void; setBusy(b: boolean): void }
export function openDialog(o: {
  title: string; role?: 'dialog' | 'alertdialog'; description?: string; build(body: HTMLElement, h: DialogHandle): void; onClose?: () => void; focus?: () => HTMLElement | null; wide?: boolean;
}): DialogHandle {
  onDialogOpen?.();
  const opener = document.activeElement instanceof HTMLElement ? document.activeElement : null;
  const titleId = `dlg-t-${stack.length}-${Math.random().toString(36).slice(2, 7)}`;
  const body = el('div', { class: 'dialog-body' });
  const box = el('div', { class: `dialog${o.wide ? ' dialog-wide' : ''}`, attrs: { role: o.role ?? 'dialog', 'aria-modal': 'true', 'aria-labelledby': titleId } },
    el('h2', { class: 'dialog-title', text: o.title, id: titleId }), body);
  const backdrop = el('div', { class: 'backdrop' }, box);
  const trap = (e: KeyboardEvent): void => {
    if (e.key !== 'Tab') return;
    if (stack[stack.length - 1]?.box !== box) return;
    const items = Array.from(box.querySelectorAll<HTMLElement>(FOCUSABLE)).filter((x) => x.offsetParent !== null);
    if (!items.length) return;
    const first = items[0] as HTMLElement; const last = items[items.length - 1] as HTMLElement;
    if (e.shiftKey && document.activeElement === first) { e.preventDefault(); last.focus(); }
    else if (!e.shiftKey && document.activeElement === last) { e.preventDefault(); first.focus(); }
    else if (!box.contains(document.activeElement)) { e.preventDefault(); first.focus(); }
  };
  const entry: OpenDialog = { backdrop, box, opener, onClose: o.onClose ?? null, trap };
  stack.push(entry);
  document.addEventListener('keydown', trap, true);
  document.body.appendChild(backdrop);
  document.getElementById('app')?.setAttribute('aria-hidden', 'true');
  const handle: DialogHandle = {
    box,
    close: () => closeDialog(entry),
    setBusy: (b) => { box.setAttribute('aria-busy', String(b)); box.querySelectorAll<HTMLButtonElement>('button').forEach((x) => { x.disabled = b; }); },
  };
  o.build(body, handle);
  const target = o.focus?.() ?? body.querySelector<HTMLElement>('input:not([type=hidden]),select,textarea') ?? body.querySelector<HTMLElement>('button.btn-secondary') ?? box.querySelector<HTMLElement>('button');
  (target ?? box).focus();
  return handle;
}

function closeDialog(entry: OpenDialog): void {
  const i = stack.indexOf(entry);
  if (i < 0) return;
  stack.splice(i, 1);
  document.removeEventListener('keydown', entry.trap, true);
  entry.backdrop.remove();
  if (!stack.length) document.getElementById('app')?.removeAttribute('aria-hidden');
  entry.onClose?.();
  const o = entry.opener;
  if (o && document.contains(o)) o.focus();
}
export function closeTopDialog(): boolean {
  const top = stack[stack.length - 1];
  if (!top) return false;
  closeDialog(top);
  return true;
}
export function closeAllDialogs(): void { while (closeTopDialog()) { /* loop */ } }

// ---------- page header with "Updated ..." and refresh ----------
export interface PageHead {
  root: HTMLElement; h1: HTMLElement; summary: HTMLElement; strip: HTMLElement;
  setUpdated(at: number | null): void; setRefreshing(b: boolean): void;
}
export function pageHead(title: string, onRefresh: (() => void) | null, extra?: Node): PageHead {
  const h1 = el('h1', { text: title, attrs: { tabindex: '-1', id: 'page-title' } });
  const updated = el('span', { class: 'updated', text: T.updatedNever });
  const refreshBtn = button(T.refresh, onRefresh, { kind: 'secondary' });
  const summary = el('p', { class: 'summary', attrs: { 'aria-live': 'off' } });
  const strip = el('div', { class: 'strip strip-warning', attrs: { hidden: true } });
  const root = el('header', { class: 'page-head' }, el('div', { class: 'page-head-row' }, h1, el('div', { class: 'page-head-tools' }, extra, updated, onRefresh ? refreshBtn : null)), summary, strip);
  let lastAt: number | null = null;
  const draw = (): void => {
    if (lastAt === null) { updated.textContent = T.updatedNever; strip.hidden = true; return; }
    const age = Date.now() - lastAt;
    updated.textContent = T.updated(age < 60_000 ? 'just now' : `${relative(age)} ago`);
    updated.setAttribute('title', new Date(lastAt).toISOString());
    const stale = age > 5 * 60_000;
    strip.hidden = !stale;
    if (stale) { clear(strip); strip.append(icon('alert'), T.stateStale(relative(age))); }
  };
  const timer = window.setInterval(() => { if (!document.contains(root)) window.clearInterval(timer); else draw(); }, 15_000);
  return {
    root, h1, summary, strip,
    setUpdated(at) { lastAt = at; draw(); },
    setRefreshing(b) { refreshBtn.disabled = b; refreshBtn.textContent = b ? T.refreshing : T.refresh; },
  };
}

// ---------- polling: every 60 s while the tab is visible, at once on return ----------
export function startPoller(run: () => void, ms = 60_000): () => void {
  const t = window.setInterval(() => { if (document.visibilityState === 'visible') run(); }, ms);
  const vis = (): void => { if (document.visibilityState === 'visible') run(); };
  document.addEventListener('visibilitychange', vis);
  return () => { window.clearInterval(t); document.removeEventListener('visibilitychange', vis); };
}

export function skeleton(rows = 4): HTMLElement {
  const w = el('div', { class: 'skeleton-wrap', attrs: { 'aria-busy': 'true' } }, el('p', { class: 'sr-only', text: T.stateLoading }));
  for (let i = 0; i < rows; i++) w.append(el('div', { class: 'skeleton-row' }));
  return w;
}

export function errorPanel(message: string, retry: () => void): HTMLElement {
  return el('div', { class: 'panel panel-error', attrs: { role: 'alert' } }, el('p', {}, icon('alert'), ' ', message), button(T.tryAgain, retry, { kind: 'secondary' }));
}

export function emptyState(title: string, hint: string): HTMLElement {
  return el('div', { class: 'panel empty' }, el('h2', { class: 'empty-title', text: title, attrs: { tabindex: '-1' } }), el('p', { class: 'hint', text: hint }));
}

export function bySoonest<A extends { start_at: string }>(a: A[]): A[] { return [...a].sort((x, y) => x.start_at.localeCompare(y.start_at)); }
