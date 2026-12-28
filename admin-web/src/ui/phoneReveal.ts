// The audited phone reveal, shared by the employer queue and the cancel reasons screen (SA-41): confirm first, show for 30 seconds,
// then forget. The number lives only in this module's memory and the one cell; it is dropped on hide, timeout, opening any dialog,
// tab hide, leaving the page and sign out. It is never put in the URL, storage, the title, an attribute, an announcement or a log.
import { T } from '../lib/copy';
import { el } from '../lib/dom';
import type { ApiError } from '../lib/errors';
import { button, type Ctx } from './common';

export const REVEAL_MS = 30_000;

export interface PhoneRevealOptions<K> {
  ctx: Ctx;
  /** The question asked before the call. It must say that the reveal is recorded. */
  confirmText: string;
  openLabel: string;
  confirmLabel: string;
  openAria(name: string): string;
  fetch(key: K): Promise<string>;
  onFail(error: ApiError, key: K): void;
  /** Keys with a call in flight; shared with the screen so its other row buttons can be disabled too. */
  working: Set<K>;
  render(): void;
  /** Focus a control inside the row of `key`. */
  focus(key: K, selector: string): void;
}

export interface PhoneReveal<K> {
  cell(key: K, name: string, masked: string | null): Node;
  /** Opens the confirm step (keyboard shortcut). */
  ask(key: K): void;
  /** Forgets one key without redrawing (its row is going away). */
  drop(key: K): void;
  clearAll(): void;
  dispose(): void;
}

export function createPhoneReveal<K>(o: PhoneRevealOptions<K>): PhoneReveal<K> {
  const revealed = new Map<K, { phone: string; timer: number }>();
  let confirming: K | null = null;
  let disposed = false;

  const drop = (key: K): void => {
    const r = revealed.get(key);
    if (r) window.clearTimeout(r.timer);
    revealed.delete(key);
  };
  const clearAll = (): void => {
    for (const key of [...revealed.keys()]) drop(key);
    confirming = null;
  };
  const off = o.ctx.onSensitiveClear(() => { clearAll(); if (!disposed) o.render(); });

  const hide = (key: K): void => {
    drop(key);
    o.render();
    o.focus(key, '.phone button');
  };
  const ask = (key: K): void => {
    if (revealed.has(key)) return;
    confirming = key;
    o.render();
    o.focus(key, '.phone-confirm button');
  };

  async function copy(phone: string): Promise<void> {
    try { await navigator.clipboard.writeText(phone); o.ctx.announce(T.phoneCopied); } catch { o.ctx.announce(T.errUnknown('CLIPBOARD'), 'alert'); }
  }

  async function reveal(key: K): Promise<void> {
    if (o.working.has(key)) return;
    o.working.add(key);
    o.render();
    const r = await o.ctx.guard(() => o.fetch(key), { consequential: true });
    o.working.delete(key);
    confirming = null;
    if (disposed) return;
    if (!r.ok) {
      o.render();
      o.focus(key, '.phone button');
      o.onFail(r.error, key);
      return;
    }
    drop(key);
    revealed.set(key, { phone: r.value, timer: window.setTimeout(() => hide(key), REVEAL_MS) });
    o.ctx.announce(T.phoneShown);
    o.render();
    o.focus(key, '.phone button');
  }

  function cell(key: K, name: string, masked: string | null): Node {
    const busy = o.working.has(key);
    const r = revealed.get(key);
    if (r) {
      return el('div', { class: 'phone' },
        el('span', { class: 'phone-full', text: r.phone, attrs: { 'data-revealed': 'true' } }),
        el('span', { class: 'sub', text: T.phoneShown }),
        el('div', { class: 'inline-actions' },
          button(T.phoneCopy, () => void copy(r.phone), { kind: 'secondary' }),
          button(T.phoneHide, () => hide(key), { kind: 'secondary', label: `${T.phoneHide}: ${name}` })));
    }
    if (confirming === key) {
      return el('div', { class: 'phone-confirm', attrs: { role: 'group', 'aria-label': o.confirmText } },
        el('span', { text: o.confirmText }),
        el('div', { class: 'inline-actions' },
          button(o.confirmLabel, () => void reveal(key), { kind: 'primary', label: `${o.confirmLabel}: ${name}`, disabled: busy }),
          button(T.cancel, () => { confirming = null; o.render(); o.focus(key, '.phone button'); }, { kind: 'secondary' })));
    }
    return el('div', { class: 'phone' },
      masked === null ? null : el('span', { class: 'phone-masked', text: masked }),
      button(o.openLabel, () => ask(key), { kind: 'link', label: o.openAria(name), disabled: busy }));
  }

  return { cell, ask, drop, clearAll, dispose: () => { disposed = true; off(); clearAll(); } };
}
