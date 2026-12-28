// Reads claims out of the access token the server issued. Used only to know WHEN the last password and TOTP steps happened
// (the amr list), so the site can ask for a fresh code. The server stays the authority; this is for the screen only.

export interface Amr { method: string; timestamp: number }
export interface Claims { aal?: string; amr?: Amr[]; exp?: number; iat?: number; email?: string; sub?: string }

export function decodeClaims(token: string): Claims {
  const part = token.split('.')[1];
  if (!part) return {};
  try {
    const pad = part + '='.repeat((4 - (part.length % 4)) % 4);
    const json = atob(pad.replace(/-/g, '+').replace(/_/g, '/'));
    const obj = JSON.parse(json) as Claims;
    return obj && typeof obj === 'object' ? obj : {};
  } catch {
    return {};
  }
}

function latest(amr: Amr[] | undefined, method: string): number | null {
  const t = (amr ?? []).filter((a) => a.method === method && typeof a.timestamp === 'number').map((a) => a.timestamp);
  return t.length ? Math.max(...t) : null;
}

export function lastTotpAt(c: Claims): number | null { return latest(c.amr, 'totp'); }
export function firstPasswordAt(c: Claims): number | null {
  const t = (c.amr ?? []).filter((a) => a.method === 'password').map((a) => a.timestamp);
  return t.length ? Math.min(...t) : null;
}

/** Is the last TOTP step recent enough for a consequential action (G24: 5 minutes)? */
export function isFresh(c: Claims, nowMs: number, maxAgeSec = 300): boolean {
  const t = lastTotpAt(c);
  if (t === null) return false;
  return nowMs / 1000 - t <= maxAgeSec;
}
