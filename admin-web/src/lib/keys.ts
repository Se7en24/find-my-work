// Keyboard shortcuts for queue work (UX 6.1). Pure: the caller passes what the event and focus look like, so it is unit tested.
// Letter shortcuts never fire with a modifier, inside a text field or a dialog (except 1 to 6 in a dialog), and can be turned off (WCAG 2.1.4).

export type Page = 'dashboard' | 'employers' | 'held' | 'categories' | 'audit' | 'metrics' | 'cancels' | 'compensation' | 'disputes' | 'reports' | 'useractions' | 'deletions' | 'watch' | 'other';

export type KeyAction =
  | { type: 'move'; dir: 1 | -1 }
  | { type: 'open' }
  | { type: 'approve' }
  | { type: 'remove' }
  | { type: 'reveal' }
  | { type: 'reason'; n: number }
  | { type: 'focusFilters' }
  | { type: 'go'; to: Page }
  | { type: 'help' }
  | { type: 'escape' };

export interface KeyInput {
  key: string;
  ctrlKey: boolean;
  metaKey: boolean;
  altKey: boolean;
  inField: boolean; // focus is in a text field, textarea or select
  inDialog: boolean;
}

const GO: Record<string, Page> = { d: 'dashboard', e: 'employers', h: 'held', c: 'categories', l: 'audit', m: 'metrics' };
const QUEUES: ReadonlySet<Page> = new Set<Page>(['employers', 'held', 'audit']);

export class KeyRouter {
  private pendingG: number | null = null;
  constructor(private readonly now: () => number, private readonly lettersOff: () => boolean) {}

  handle(k: KeyInput, page: Page): KeyAction | null {
    if (k.ctrlKey || k.metaKey || k.altKey) return null;
    if (k.key === 'Escape') { this.pendingG = null; return { type: 'escape' }; }
    if (k.inField) return null;
    if (k.key === '?') return { type: 'help' };
    if (k.inDialog) {
      if (/^[1-6]$/.test(k.key) && !this.lettersOff()) return { type: 'reason', n: Number(k.key) };
      return null;
    }
    if (this.lettersOff()) return null;
    if (this.pendingG !== null && this.now() - this.pendingG <= 1000) {
      this.pendingG = null;
      const to = GO[k.key];
      return to ? { type: 'go', to } : null;
    }
    this.pendingG = null;
    if (k.key === 'g') { this.pendingG = this.now(); return null; }
    if (!QUEUES.has(page)) return null;
    switch (k.key) {
      case 'j': return { type: 'move', dir: 1 };
      case 'k': return { type: 'move', dir: -1 };
      case 'Enter': return null; // Enter keeps its native meaning on buttons and links
      case '/': return page === 'audit' ? { type: 'focusFilters' } : null;
      case 'a': return page === 'audit' ? null : { type: 'approve' };
      case 'r': return page === 'audit' ? null : { type: 'remove' };
      case 'p': return page === 'audit' ? null : { type: 'reveal' };
      default: return null;
    }
  }
}

export const SHORTCUTS: ReadonlyArray<{ keys: string; what: string }> = [
  { keys: 'j / k', what: 'Next / previous row' },
  { keys: 'a', what: 'Employers: open the request. Held jobs: Approve' },
  { keys: 'r', what: 'Held jobs: open Remove' },
  { keys: 'p', what: 'Approval page: reveal phone number (asks first)' },
  { keys: '1 to 6', what: 'In the Remove dialog: choose a reason' },
  { keys: '/', what: 'Audit log: focus the filters' },
  { keys: 'g then d, e, h, c, l, m', what: 'Go to Dashboard, Employers, Held jobs, Categories, Audit log, Metrics' },
  { keys: '?', what: 'This list' },
  { keys: 'Esc', what: 'Close a dialog or cancel' },
];

const PREF_KEY = 'fmw-letters-off';
export function lettersOffPref(): boolean {
  try { return window.localStorage.getItem(PREF_KEY) === '1'; } catch { return false; }
}
export function setLettersOffPref(off: boolean): void {
  try { if (off) window.localStorage.setItem(PREF_KEY, '1'); else window.localStorage.removeItem(PREF_KEY); } catch { /* ignore */ }
}
