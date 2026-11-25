// Session timer rules (G24 / SA-07), pure and driven by an injected clock so they are unit tested.
// Idle sign-out after 15 minutes without a click or key press, absolute sign-out 8 hours after sign-in,
// a visible countdown in the last minute.

export const IDLE_MS = 15 * 60_000;
export const TOTAL_MS = 8 * 60 * 60_000;
export const WARN_MS = 60_000;

export type SessionVerdict =
  | { state: 'ok'; warn: false }
  | { state: 'ok'; warn: true; reason: 'idle' | 'total'; msLeft: number }
  | { state: 'expired'; reason: 'idle' | 'total' };

export class SessionRules {
  private lastActivity: number;
  private readonly startedAt: number;
  constructor(
    private readonly now: () => number,
    startedAtMs?: number,
    private readonly idleMs = IDLE_MS,
    private readonly totalMs = TOTAL_MS,
    private readonly warnMs = WARN_MS,
  ) {
    this.lastActivity = now();
    this.startedAt = startedAtMs ?? now();
  }

  touch(): void { this.lastActivity = this.now(); }

  idleLeft(): number { return this.idleMs - (this.now() - this.lastActivity); }
  totalLeft(): number { return this.totalMs - (this.now() - this.startedAt); }
  /** Time until the session ends for whichever reason comes first. */
  msLeft(): number { return Math.min(this.idleLeft(), this.totalLeft()); }

  check(): SessionVerdict {
    const idle = this.idleLeft();
    const total = this.totalLeft();
    if (total <= 0) return { state: 'expired', reason: 'total' };
    if (idle <= 0) return { state: 'expired', reason: 'idle' };
    if (total <= this.warnMs) return { state: 'ok', warn: true, reason: 'total', msLeft: total };
    if (idle <= this.warnMs) return { state: 'ok', warn: true, reason: 'idle', msLeft: idle };
    return { state: 'ok', warn: false };
  }
}

/** TOTP code attempt limiter for the client: 5 wrong codes in a row lock the form for 60 seconds (SA-03). */
export class CodeLock {
  private fails = 0;
  private lockedUntil = 0;
  constructor(private readonly now: () => number, private readonly maxFails = 5, private readonly lockMs = 60_000) {}
  failure(): void {
    this.fails += 1;
    if (this.fails >= this.maxFails) { this.lockedUntil = this.now() + this.lockMs; this.fails = 0; }
  }
  success(): void { this.fails = 0; this.lockedUntil = 0; }
  lockedMs(): number { return Math.max(0, this.lockedUntil - this.now()); }
  locked(): boolean { return this.lockedMs() > 0; }
}
