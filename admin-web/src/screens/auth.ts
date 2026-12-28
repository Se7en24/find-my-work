// Sign-in, TOTP enrolment, TOTP prompt and the no-access page (SA-01 to SA-05, SA-09).
import { signIn, startEnrolment, verifyCode, type Enrolment } from '../api';
import { T } from '../lib/copy';
import { clear, el } from '../lib/dom';
import { authMessage, type AuthFailure } from '../lib/errors';
import { CodeLock } from '../lib/session';
import { announce, button, field, textInput } from '../ui/common';

const lock = new CodeLock(() => Date.now());

function card(title: string, ...children: Array<Node | null>): HTMLElement {
  const h1 = el('h1', { text: title, attrs: { tabindex: '-1', id: 'page-title' } });
  return el('main', { class: 'auth-wrap', attrs: { id: 'main' } }, el('div', { class: 'auth-card' }, el('p', { class: 'brand', text: 'Find My Work' }), h1, ...children));
}

function show(root: HTMLElement, node: HTMLElement): void {
  clear(root);
  root.append(node);
  (node.querySelector<HTMLElement>('[autofocus-first]') ?? node.querySelector<HTMLElement>('#page-title'))?.focus();
}

export function codeInput(): HTMLInputElement {
  return textInput({ name: 'code', autocomplete: 'one-time-code', maxlength: 8, inputmode: 'numeric' });
}
export function cleanCode(v: string): string { return v.replace(/\s+/g, ''); }
export function codeLooksRight(v: string): boolean { return /^[0-9]{6}$/.test(cleanCode(v)); }

/** One form for entering a 6 digit code. `submit` returns null on success or a failure code. Used by the prompt and the fresh-code dialog. */
export function codeForm(o: { label: string; button: string; submit: (code: string) => Promise<AuthFailure | null>; afterSuccess: () => void; extra?: Node }): { root: HTMLFormElement; input: HTMLInputElement } {
  const input = codeInput();
  input.setAttribute('autofocus-first', '');
  const f = field(o.label, input);
  const btn = button(o.button, null, { kind: 'primary', type: 'submit', id: 'code-submit' });
  const msg = el('p', { class: 'field-error', attrs: { role: 'alert', id: 'code-msg' } });
  let busy = false;
  let lockTimer = 0;
  const refreshLock = (): void => {
    if (lock.locked()) {
      btn.disabled = true;
      msg.textContent = T.codeLocked(Math.ceil(lock.lockedMs() / 1000));
      lockTimer = window.setTimeout(refreshLock, 1000);
    } else if (!busy) { btn.disabled = false; if (lockTimer) { lockTimer = 0; msg.textContent = ''; } }
  };
  const root = el('form', { class: 'form', attrs: { novalidate: true } }, f.root, msg, el('div', { class: 'form-actions' }, btn, o.extra ?? null));
  root.addEventListener('submit', (e) => {
    e.preventDefault();
    if (busy || lock.locked()) return;
    if (!codeLooksRight(input.value)) { msg.textContent = T.codeBad; return; }
    busy = true; btn.disabled = true; msg.textContent = '';
    void o.submit(cleanCode(input.value)).then((fail) => {
      busy = false;
      if (!fail) { lock.success(); o.afterSuccess(); return; }
      if (fail === 'bad_code') lock.failure();
      btn.disabled = false;
      msg.textContent = authMessage(fail, 'code') + (fail === 'bad_code' ? ` ${T.codeClock}` : '');
      input.value = ''; input.focus();
      refreshLock();
    });
  });
  return { root, input };
}

export function showSignIn(root: HTMLElement, notice: string | null, onSuccess: () => void): void {
  const email = textInput({ type: 'email', name: 'email', autocomplete: 'username' });
  email.setAttribute('autofocus-first', '');
  const pw = textInput({ type: 'password', name: 'password', autocomplete: 'current-password' });
  const ef = field(T.signInEmail, email);
  const pf = field(T.signInPassword, pw);
  const toggle = button(T.signInShow, () => { const hidden = pw.type === 'password'; pw.type = hidden ? 'text' : 'password'; toggle.textContent = hidden ? T.signInHide : T.signInShow; }, { kind: 'link', label: 'Show password' });
  const msg = el('p', { class: 'field-error', attrs: { role: 'alert', id: 'signin-msg' } });
  const note = notice ? el('p', { class: 'strip strip-info', text: notice, attrs: { role: 'status' } }) : null;
  const submit = button(T.signInButton, null, { kind: 'primary', type: 'submit', id: 'signin-submit' });
  let busy = false;
  const form = el('form', { class: 'form', attrs: { novalidate: true } }, ef.root, el('div', { class: 'with-toggle' }, pf.root, toggle), msg, el('div', { class: 'form-actions' }, submit));
  form.addEventListener('submit', (e) => {
    e.preventDefault();
    if (busy) return;
    if (!email.value.trim() || !pw.value) { msg.textContent = T.signInBad; return; }
    busy = true; submit.disabled = true; submit.textContent = T.signInWorking; msg.textContent = '';
    void signIn(email.value.trim(), pw.value).then((r) => {
      busy = false;
      if (r.ok) { pw.value = ''; onSuccess(); return; }
      msg.textContent = authMessage(r.failure, 'password');
      pw.value = '';
      submit.textContent = T.signInButton;
      if (r.failure === 'rate_limited') {
        submit.disabled = true;
        window.setTimeout(() => { submit.disabled = false; }, 60_000);
      } else { submit.disabled = false; pw.focus(); }
    });
  });
  show(root, card(T.signInTitle, note, form, el('p', { class: 'hint', text: T.signInFootnote }), el('p', { class: 'hint', text: T.signInLocked })));
}

export function showCode(root: HTMLElement, factorId: string, onDone: () => void, onOtherAccount: () => void): void {
  const other = button(T.codeOtherAccount, onOtherAccount, { kind: 'link' });
  const form = codeForm({ label: T.codeLabel, button: T.codeContinue, submit: async (c) => { const r = await verifyCode(factorId, c); return r.ok ? null : r.failure; }, afterSuccess: onDone, extra: other });
  show(root, card(T.codeTitle, el('p', { text: T.codeIntro }), form.root));
}

export function groupKey(secret: string): string { return secret.replace(/\s+/g, '').replace(/(.{4})/g, '$1 ').trim(); }

export function showEnrol(root: HTMLElement, onDone: () => void, onOtherAccount: () => void): void {
  const holder = el('div', {}, el('p', { text: T.stateLoading }));
  show(root, card(T.enrolTitle, el('p', { class: 'hint', text: T.enrolStep(1) }), el('p', { text: T.enrolIntro }), holder));
  void startEnrolment().then((en: Enrolment | null) => {
    clear(holder);
    if (!en) { holder.append(el('p', { class: 'field-error', text: T.enrolFail, attrs: { role: 'alert' } }), button(T.tryAgain, () => showEnrol(root, onDone, onOtherAccount), { kind: 'secondary' })); return; }
    const keyText = groupKey(en.secret);
    const copied = el('span', { class: 'hint', attrs: { role: 'status' } });
    const copy = button(T.enrolCopyKey, () => {
      void navigator.clipboard.writeText(en.secret.replace(/\s+/g, '')).then(() => { copied.textContent = T.enrolKeyCopied; announce(T.enrolKeyCopied); }, () => { copied.textContent = ''; });
    }, { kind: 'secondary' });
    const form = codeForm({ label: T.enrolEnter, button: T.enrolConfirm, submit: async (c) => { const r = await verifyCode(en.factorId, c); return r.ok ? null : r.failure; }, afterSuccess: onDone, extra: button(T.codeOtherAccount, onOtherAccount, { kind: 'link' }) });
    holder.append(
      el('h2', { text: `1. ${T.enrolScan}`, class: 'step' }),
      el('div', { class: 'enrol-row' },
        el('img', { class: 'qr', attrs: { src: en.qrSvgDataUri, alt: 'QR code for the authenticator app', width: 180, height: 180 } }),
        el('div', {}, el('p', { text: T.enrolManual }), el('p', { class: 'secret', text: keyText, attrs: { id: 'totp-key' } }), el('p', { class: 'sub', text: T.enrolType }), copy, copied)),
      el('h2', { text: `2. ${T.enrolEnter}`, class: 'step' }), form.root,
      el('h2', { text: T.enrolRecoveryTitle, class: 'step' }),
      el('ul', {}, el('li', { text: T.enrolRecovery1 }), el('li', { text: T.enrolRecovery2 }), el('li', { text: T.enrolRecovery3 })));
    form.input.focus();
  });
}

export function showNoAccess(root: HTMLElement, onBack: () => void): void {
  show(root, card(T.noAccessTitle, el('p', { text: T.noAccessBody }), el('p', { class: 'hint', text: T.noAccessHelp }), button(T.backToSignIn, onBack, { kind: 'primary', id: 'back-to-signin' })));
}

export function showConfigProblem(root: HTMLElement, problem: string): void {
  show(root, card(T.appName, el('p', { class: 'field-error', text: problem, attrs: { role: 'alert' } })));
}
