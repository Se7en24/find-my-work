// The app controller: auth state machine, session rules, shell (rail, skip link, banner), router, shortcuts, guarded calls.
import { assurance, getClaims, getMyAdminRole, listEmployers, listHeldJobs, signOut, verifiedFactorId, verifyCode, type AdminRole } from './api';
import { config, configProblem } from './config';
import { ApiError } from './lib/errors';
import { clear, el, icon } from './lib/dom';
import { capCount, countdown, maskEmail, relative } from './lib/format';
import { isFresh, firstPasswordAt } from './lib/jwt';
import { KeyRouter, SHORTCUTS, lettersOffPref, setLettersOffPref, type KeyAction, type Page } from './lib/keys';
import { hashFor, parseHash } from './lib/router';
import { SessionRules } from './lib/session';
import { T } from './lib/copy';
import { showCode, showConfigProblem, showEnrol, showNoAccess, showSignIn, codeForm } from './screens/auth';
import { mountAudit } from './screens/audit';
import { mountCancels } from './screens/cancels';
import { mountCategories } from './screens/categories';
import { mountCompensation } from './screens/compensation';
import { mountDashboard } from './screens/dashboard';
import { mountDeletions } from './screens/deletions';
import { mountReports } from './screens/reports';
import { mountUserActions } from './screens/userActions';
import { mountDisputes } from './screens/disputes';
import { mountEmployerReview } from './screens/employerReview';
import { mountEmployers } from './screens/employers';
import { mountHeld } from './screens/held';
import { mountMetrics } from './screens/metrics';
import { mountWatch } from './screens/watch';
import { announce, button, closeAllDialogs, closeTopDialog, dialogOpen, mountLive, openDialog, setDialogOpenHook, type Counts, type Ctx, type GuardResult } from './ui/common';

const TITLES: Record<Page, string> = { dashboard: T.navDashboard, employers: T.navEmployers, held: T.navHeld, categories: T.navCategories, audit: T.navAudit, metrics: T.navMetrics, cancels: T.navCancels, compensation: T.navCompensation, disputes: T.navDisputes, reports: T.navReports2, useractions: T.navUserActions, deletions: T.navDeletions, watch: T.navWatch, other: T.appName };

export function start(root: HTMLElement): void {
  const problem = configProblem();
  mountLive(document.body);
  if (problem) { showConfigProblem(root, problem); return; }

  let phase: 'auth' | 'ready' = 'auth';
  let role: AdminRole = 'admin';
  let email = '';
  let meId = '';
  let rules: SessionRules | null = null;
  let unmount: (() => void) | null = null;
  let keyHandler: ((a: KeyAction) => void) | null = null;
  let currentPage: Page = 'dashboard';
  let tick = 0;
  let countsTimer = 0;
  let sessionEndedOpen = false;
  let routeRendered = false;
  const sensitive = new Set<() => void>();
  const keys = new KeyRouter(() => Date.now(), lettersOffPref);

  let railChips: { employers: HTMLElement; held: HTMLElement } | null = null;
  let sessionText: HTMLElement | null = null;
  let sessionStrip: HTMLElement | null = null;
  let mainEl: HTMLElement | null = null;
  let counts: Counts = {};
  let navLinks: Partial<Record<Page, HTMLAnchorElement>> = {};

  const clearSensitive = (): void => { for (const f of sensitive) f(); };
  setDialogOpenHook(clearSensitive);
  document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'hidden') clearSensitive(); });

  // ---------- guarded calls ----------
  async function ensureFresh(): Promise<boolean> {
    const c = await getClaims();
    if (c && isFresh(c, Date.now())) return true;
    return askForCode();
  }

  async function askForCode(): Promise<boolean> {
    const factorId = await verifiedFactorId();
    if (!factorId) return false;
    return new Promise<boolean>((resolve) => {
      let done = false;
      const finish = (v: boolean): void => { if (!done) { done = true; resolve(v); } };
      openDialog({
        title: T.codeFreshTitle,
        build(b, h) {
          const form = codeForm({ label: T.codeLabel, button: T.codeContinue, submit: async (code) => { const r = await verifyCode(factorId, code); return r.ok ? null : r.failure; }, afterSuccess: () => { finish(true); h.close(); } });
          b.append(el('p', { text: T.codeFreshBody }), form.root, el('div', { class: 'dialog-actions' }, button(T.cancel, () => h.close(), { kind: 'secondary' })));
        },
        onClose: () => finish(false),
      });
    });
  }

  async function guard<V>(fn: () => Promise<V>, opts: { consequential?: boolean } = {}): Promise<GuardResult<V>> {
    if (phase !== 'ready') return { ok: false, error: new ApiError('UNAUTHENTICATED') };
    if (opts.consequential) {
      const ok = await ensureFresh();
      if (!ok) return { ok: false, error: new ApiError('REAUTH_REQUIRED') };
    }
    try {
      try {
        return { ok: true, value: await fn() };
      } catch (e) {
        // The server is the authority on freshness (its clock, not this one). REAUTH_REQUIRED means nothing was written,
        // so it is safe to ask for a code and run the same call once more.
        if (!(opts.consequential && e instanceof ApiError && e.apiCode === 'REAUTH_REQUIRED' && await askForCode())) throw e;
        return { ok: true, value: await fn() };
      }
    } catch (e) {
      const err = e instanceof ApiError ? e : new ApiError('UNKNOWN', 'UNEXPECTED');
      if (err.apiCode === 'UNAUTHENTICATED') void sessionEnded();
      else if (err.apiCode === 'FORBIDDEN') {
        const a = await assurance();
        const r = a.state === 'aal2' ? await getMyAdminRole().catch(() => null) : null;
        if (!r) void evaluate(); // stepped down or no longer an admin: back to the right page, nothing else shown
      }
      return { ok: false, error: err };
    }
  }

  // ---------- auth state machine ----------
  async function evaluate(notice: string | null = null): Promise<void> {
    stopSession();
    phase = 'auth';
    closeAllDialogs();
    let a;
    try { a = await assurance(); } catch { a = { state: 'signed_out' as const }; }
    if (a.state === 'signed_out') { renderSignIn(notice); return; }
    if (a.state === 'no_factor') { showEnrol(root, () => void evaluate(), () => void logout(null)); return; }
    if (a.state === 'needs_code') { showCode(root, a.factorId, () => void evaluate(), () => void logout(null)); return; }
    let r: AdminRole | null = null;
    try { r = await getMyAdminRole(); } catch { r = null; }
    if (!r) { await signOut(); showNoAccess(root, () => renderSignIn(null)); return; }
    const c = await getClaims();
    role = r; email = c?.email ?? ''; meId = c?.sub ?? '';
    enterReady(c ? firstPasswordAt(c) : null);
  }

  function renderSignIn(notice: string | null): void {
    phase = 'auth';
    clear(root);
    document.title = `${T.signInTitle} - ${T.appName}`;
    showSignIn(root, notice, () => void evaluate());
  }

  async function logout(notice: string | null): Promise<void> {
    stopSession();
    clearSensitive();
    closeAllDialogs();
    phase = 'auth';
    clear(root);            // no queue data stays on the page
    await signOut();
    renderSignIn(notice);
  }

  async function sessionEnded(): Promise<void> {
    if (sessionEndedOpen || phase !== 'ready') return;
    sessionEndedOpen = true;
    clearSensitive();
    openDialog({
      title: T.sessionEndedTitle,
      build(b, h) { b.append(el('p', { text: T.sessionEndedBody }), el('div', { class: 'dialog-actions' }, button(T.sessionEndedButton, () => { h.close(); sessionEndedOpen = false; void logout(null); }, { kind: 'primary', id: 'session-ended-btn' }))); },
    });
  }

  // ---------- session timers ----------
  function enterReady(startedAtSec: number | null): void {
    phase = 'ready';
    routeRendered = false;
    rules = new SessionRules(() => Date.now(), startedAtSec ? startedAtSec * 1000 : undefined);
    buildShell();
    window.addEventListener('pointerdown', touch, true);
    window.addEventListener('keydown', touch, true);
    tick = window.setInterval(onTick, 1000);
    onTick();
    void refreshCounts();
    countsTimer = window.setInterval(() => { if (document.visibilityState === 'visible') void refreshCounts(); }, 60_000);
    renderRoute();
  }

  function touch(): void { rules?.touch(); }

  function stopSession(): void {
    if (tick) window.clearInterval(tick);
    if (countsTimer) window.clearInterval(countsTimer);
    tick = 0; countsTimer = 0;
    window.removeEventListener('pointerdown', touch, true);
    window.removeEventListener('keydown', touch, true);
    unmount?.(); unmount = null;
    rules = null;
    railChips = null; sessionText = null; sessionStrip = null; mainEl = null;
  }

  function onTick(): void {
    if (!rules || phase !== 'ready') return;
    const v = rules.check();
    if (v.state === 'expired') { void logout(v.reason === 'idle' ? T.inactiveOut : T.totalOut); return; }
    if (sessionText) sessionText.textContent = T.sessionEnds(rules.msLeft() < 60_000 ? countdown(rules.msLeft()) : relative(rules.msLeft()));
    if (sessionStrip) {
      if (v.warn) {
        clear(sessionStrip);
        sessionStrip.hidden = false;
        sessionStrip.append(icon('clock'), ` ${T.sessionWarn(countdown(v.msLeft))} `, v.reason === 'idle' ? button(T.sessionStay, () => rules?.touch(), { kind: 'secondary', id: 'stay-btn' }) : '');
      } else if (!sessionStrip.hidden) { sessionStrip.hidden = true; clear(sessionStrip); }
    }
  }

  // ---------- counts for the rail ----------
  async function refreshCounts(): Promise<void> {
    if (phase !== 'ready') return;
    const [e, h] = await Promise.all([guard(() => listEmployers(100)), guard(() => listHeldJobs(100))]);
    const c: Counts = { ...counts };
    if (e.ok) c.employers = e.value.length;
    if (h.ok) { c.held = h.value.length; c.soonestHeldMs = h.value[0] ? new Date(h.value[0].start_at).getTime() - Date.now() : null; }
    setCounts(c);
  }

  function setCounts(c: Counts): void {
    counts = { ...counts, ...c };
    if (!railChips) return;
    const draw = (node: HTMLElement, n: number | undefined, soon: boolean): void => {
      clear(node);
      if (!n) { node.hidden = true; return; }
      node.hidden = false;
      node.setAttribute('aria-label', T.navWaiting(n));
      node.append(soon ? icon('alert') : '', capCount(n), el('span', { class: 'sr-only', text: soon ? ` waiting. ${T.navStartsSoon}` : ' waiting' }));
    };
    draw(railChips.employers, counts.employers, false);
    draw(railChips.held, counts.held, counts.soonestHeldMs !== null && counts.soonestHeldMs !== undefined && counts.soonestHeldMs < 3 * 3_600_000);
  }

  // ---------- shell ----------
  function buildShell(): void {
    clear(root);
    const banner = el('div', { class: 'env-banner', text: T.envBanner(config.envLabel), attrs: { role: 'note' } });
    const skip = el('a', { class: 'skip-link', text: T.skipToMain, attrs: { href: '#main' } });
    skip.addEventListener('click', (e) => { e.preventDefault(); mainEl?.focus(); });
    navLinks = {};
    const item = (page: Page, text: string, chipEl?: HTMLElement): HTMLElement => {
      const a = el('a', { class: 'nav-link', attrs: { href: hashFor(page) } }, el('span', { text }), chipEl ?? null);
      navLinks[page] = a;
      return el('li', {}, a);
    };
    const chipE = el('span', { class: 'count', attrs: { hidden: true } });
    const chipH = el('span', { class: 'count', attrs: { hidden: true } });
    railChips = { employers: chipE, held: chipH };
    const list = el('ul', { class: 'nav-list' }, item('dashboard', T.navDashboard), item('employers', T.navEmployers, chipE), item('held', T.navHeld, chipH));
    if (role === 'admin') { list.append(item('cancels', T.navCancels), item('compensation', T.navCompensation), item('categories', T.navCategories), item('audit', T.navAudit)); }
    list.append(item('disputes', T.navDisputes), item('reports', T.navReports2), item('deletions', T.navDeletions));
    if (role === 'admin') list.append(item('useractions', T.navUserActions), item('watch', T.navWatch));
    list.append(item('metrics', T.navMetrics));
    const later = el('ul', { class: 'nav-list nav-later' },
      el('li', {}, el('span', { class: 'nav-disabled', attrs: { 'aria-disabled': 'true' } }, T.navUsers, el('span', { class: 'later', text: T.navLater }))));
    sessionText = el('p', { class: 'rail-session' });
    const who = el('p', { class: 'rail-who', text: `${email ? maskEmail(email) : ''} (${role})` });
    const menuBtn = button(T.navMenu, null, { kind: 'secondary', id: 'menu-btn' });
    menuBtn.setAttribute('aria-expanded', 'false');
    menuBtn.setAttribute('aria-controls', 'rail-body');
    const railBody = el('div', { class: 'rail-body', id: 'rail-body' },
      el('nav', { attrs: { 'aria-label': T.navMain } }, list, later),
      el('div', { class: 'rail-foot' }, who, button(T.shortcutsOpen, () => openHelp(), { kind: 'secondary', id: 'help-btn' }), button(T.signOut, () => void logout(null), { kind: 'secondary', id: 'signout-btn' }), sessionText));
    menuBtn.addEventListener('click', () => { const open = railBody.classList.toggle('open'); menuBtn.setAttribute('aria-expanded', String(open)); });
    const rail = el('aside', { class: 'rail' }, el('div', { class: 'rail-top' }, el('p', { class: 'wordmark' }, 'Find My Work', el('span', { class: 'wordmark-sub', text: 'Admin' })), menuBtn), railBody);
    sessionStrip = el('div', { class: 'strip strip-warning session-strip', attrs: { hidden: true, role: 'status' } });
    mainEl = el('main', { class: 'main', attrs: { id: 'main', tabindex: '-1' } });
    root.append(skip, banner, el('div', { class: 'layout' }, rail, el('div', { class: 'content' }, sessionStrip, mainEl)));
    setCounts({});
  }

  function openHelp(): void {
    openDialog({
      title: T.helpTitle, wide: true,
      build(b, h) {
        const off = el('input', { attrs: { type: 'checkbox', id: 'letters-off' } });
        off.checked = lettersOffPref();
        off.addEventListener('change', () => setLettersOffPref(off.checked));
        b.append(el('p', { text: T.helpIntro }),
          el('table', { class: 'table' }, el('caption', { class: 'sr-only', text: T.helpTitle }), el('tbody', {}, ...SHORTCUTS.map((s) => el('tr', {}, el('th', { text: s.keys, attrs: { scope: 'row' } }), el('td', { text: s.what }))))),
          el('div', { class: 'check' }, off, el('label', { text: T.shortcutsOff, attrs: { for: 'letters-off' } })),
          el('div', { class: 'dialog-actions' }, button(T.close, () => h.close(), { kind: 'primary' })));
      },
    });
  }

  // ---------- routing ----------
  function ctxFor(main: HTMLElement): Ctx {
    return {
      main, role,
      announce,
      guard,
      setCounts,
      navigate: (page, id) => { window.location.hash = hashFor(page, id ?? null); },
      setKeyHandler: (h) => { keyHandler = h; },
      onSensitiveClear: (fn) => { sensitive.add(fn); return () => { sensitive.delete(fn); }; },
    };
  }

  function renderRoute(): void {
    if (phase !== 'ready' || !mainEl) return;
    const route = parseHash(window.location.hash);
    unmount?.(); unmount = null; keyHandler = null;
    clear(mainEl);
    currentPage = route.page;
    document.title = `${TITLES[route.page]} - ${T.appName}`;
    for (const [p, a] of Object.entries(navLinks)) { if (p === route.page) a?.setAttribute('aria-current', 'page'); else a?.removeAttribute('aria-current'); }
    const ctx = ctxFor(mainEl);
    switch (route.page) {
      case 'employers': unmount = route.id ? mountEmployerReview(ctx, route.id) : mountEmployers(ctx); break;
      case 'held': unmount = mountHeld(ctx, route.id); break;
      case 'categories': unmount = mountCategories(ctx); break;
      case 'audit': unmount = mountAudit(ctx, meId); break;
      case 'metrics': unmount = mountMetrics(ctx); break;
      case 'cancels': unmount = mountCancels(ctx); break;
      case 'compensation': unmount = mountCompensation(ctx); break;
      case 'disputes': unmount = mountDisputes(ctx); break;
      case 'reports': unmount = mountReports(ctx); break;
      case 'deletions': unmount = mountDeletions(ctx); break;
      case 'watch': unmount = mountWatch(ctx); break;
      case 'useractions': unmount = mountUserActions(ctx, route.id, meId); break;
      default: unmount = mountDashboard(ctx);
    }
    // focus moves to the heading on a route change; on the first page after sign-in focus stays at the start so the skip link is the first stop
    if (routeRendered) document.getElementById('page-title')?.focus();
    routeRendered = true;
    document.getElementById('rail-body')?.classList.remove('open');
  }
  window.addEventListener('hashchange', () => renderRoute());

  // ---------- shortcuts ----------
  document.addEventListener('keydown', (e) => {
    if (phase !== 'ready') return;
    const t = e.target instanceof HTMLElement ? e.target : null;
    const tag = t?.tagName ?? '';
    const type = t instanceof HTMLInputElement ? t.type : '';
    const inField = tag === 'TEXTAREA' || tag === 'SELECT' || (tag === 'INPUT' && type !== 'radio' && type !== 'checkbox' && type !== 'button') || !!t?.isContentEditable;
    const a = keys.handle({ key: e.key, ctrlKey: e.ctrlKey, metaKey: e.metaKey, altKey: e.altKey, inField, inDialog: dialogOpen() }, currentPage);
    if (!a) return;
    if (a.type === 'escape') { if (closeTopDialog()) e.preventDefault(); return; }
    if (a.type === 'help') { e.preventDefault(); if (!dialogOpen()) openHelp(); return; }
    if (a.type === 'go') { e.preventDefault(); if (a.to !== 'other') window.location.hash = hashFor(a.to); return; }
    e.preventDefault();
    keyHandler?.(a);
  });

  void evaluate();
}
