// Error mapping (SA-27): the site shows a stable message chosen by CODE and never the raw server text, details or hint.
import { T } from './copy';

export type ApiCode =
  | 'FORBIDDEN' | 'NOT_FOUND' | 'INVALID_STATE' | 'INVALID_REASON' | 'INVALID_NOTE' | 'INVALID_PAYLOAD' | 'INVALID_SLUG' | 'INVALID_LABEL'
  | 'INVALID_SORT' | 'INVALID_PURPOSE' | 'INVALID_LIMIT' | 'INVALID_CURSOR' | 'RATE_LIMITED' | 'JOB_STARTED' | 'REAUTH_REQUIRED'
  | 'VERSION_CONFLICT' | 'STALE_DETAILS' | 'INVALID_DAYS' | 'INVALID_ACTION' | 'INVALID_OUTCOME' | 'COMPENSATION_OWED' | 'UNAUTHENTICATED' | 'NETWORK' | 'UNKNOWN';

const KNOWN: ReadonlySet<string> = new Set<ApiCode>([
  'FORBIDDEN', 'NOT_FOUND', 'INVALID_STATE', 'INVALID_REASON', 'INVALID_NOTE', 'INVALID_PAYLOAD', 'INVALID_SLUG', 'INVALID_LABEL', 'INVALID_SORT',
  'INVALID_PURPOSE', 'INVALID_LIMIT', 'INVALID_CURSOR', 'RATE_LIMITED', 'JOB_STARTED', 'REAUTH_REQUIRED', 'VERSION_CONFLICT', 'STALE_DETAILS', 'INVALID_DAYS', 'INVALID_ACTION', 'INVALID_OUTCOME', 'COMPENSATION_OWED',
]);

export interface RawError { message?: string; code?: string; status?: number; name?: string; hint?: string }

export const EMPLOYER_NOT_APPROVED = 'employer_not_approved';

export class ApiError extends Error {
  constructor(public readonly apiCode: ApiCode, public readonly detail: string = '') {
    super(apiCode); // the message is the code only; raw server text is never carried
    this.name = 'ApiError';
  }
}

/** Turns whatever supabase-js hands back into one stable code. The raw message is only compared, never shown. */
export function mapError(e: RawError | null | undefined): { code: ApiCode; detail: string } {
  if (!e) return { code: 'UNKNOWN', detail: 'EMPTY' };
  const msg = (e.message ?? '').trim();
  // one server hint changes what the page says: it is compared with a fixed value, never shown
  if (msg === 'INVALID_STATE' && e.hint === 'admin') return { code: 'INVALID_STATE', detail: 'admin' };
  if (msg === 'INVALID_STATE' && e.hint === EMPLOYER_NOT_APPROVED) return { code: 'INVALID_STATE', detail: EMPLOYER_NOT_APPROVED };
  if (KNOWN.has(msg)) return { code: msg as ApiCode, detail: msg };
  const status = e.status ?? 0;
  const pgc = e.code ?? '';
  if (status === 401 || pgc === 'PGRST301' || pgc === 'PGRST303' || /jwt|not authenticated|session_not_found|refresh_token/i.test(msg + ' ' + pgc)) return { code: 'UNAUTHENTICATED', detail: 'AUTH' };
  if (status === 429 || /rate.?limit/i.test(pgc)) return { code: 'RATE_LIMITED', detail: 'HTTP_429' };
  if (status === 403 || pgc === 'PT403' || pgc === '42501') return { code: 'FORBIDDEN', detail: 'HTTP_403' };
  if (status === 404 && pgc === 'PT404') return { code: 'NOT_FOUND', detail: 'HTTP_404' };
  if (status === 0 || e.name === 'TypeError' || /failed to fetch|networkerror|load failed|fetch failed|AuthRetryableFetchError/i.test(msg + ' ' + (e.name ?? ''))) return { code: 'NETWORK', detail: 'NETWORK' };
  return { code: 'UNKNOWN', detail: safeCode(pgc, status) };
}

/** Only a short upper-case code or an HTTP status may reach the screen. */
export function safeCode(pgc: string, status: number): string {
  if (/^[A-Z0-9_]{2,24}$/.test(pgc)) return pgc;
  return status ? `HTTP_${status}` : 'UNKNOWN';
}

/** Sign-in and second-step errors from GoTrue. Same message for wrong email, wrong password and unknown account (SA-02). */
export type AuthFailure = 'bad_credentials' | 'rate_limited' | 'bad_code' | 'network' | 'unknown';
export function mapAuthError(e: RawError | null | undefined): AuthFailure {
  if (!e) return 'unknown';
  const status = e.status ?? 0;
  const c = e.code ?? '';
  const m = e.message ?? '';
  if (status === 429 || /over_.*rate_limit|rate.?limit|too many/i.test(c + ' ' + m)) return 'rate_limited';
  if (c === 'mfa_verification_failed' || /invalid totp/i.test(m)) return 'bad_code';
  if (c === 'invalid_credentials' || c === 'user_not_found' || c === 'user_banned' || c === 'email_not_confirmed' || status === 400 || status === 422) return 'bad_credentials';
  if (status === 0 || /fetch/i.test(m + (e.name ?? ''))) return 'network';
  return 'unknown';
}

export function authMessage(f: AuthFailure, step: 'password' | 'code'): string {
  if (f === 'rate_limited') return step === 'password' ? T.signInRate : T.codeRate;
  if (f === 'bad_code') return T.codeBad;
  if (f === 'bad_credentials') return step === 'password' ? T.signInBad : T.codeBad;
  if (f === 'network') return T.errNetwork;
  return T.errUnknown('AUTH');
}

/** Why a safety follow-up number was not shown. Chosen by code only. */
export function safetyRevealMessage(code: ApiCode, detail = ''): string {
  switch (code) {
    case 'RATE_LIMITED': return T.safetyRate;
    case 'NOT_FOUND': return T.safetyNotFound;
    case 'INVALID_STATE': return T.safetyNotAllowed;
    case 'NETWORK': return T.safetyNetwork;
    case 'REAUTH_REQUIRED': case 'FORBIDDEN': case 'UNAUTHENTICATED': return actionMessage(code);
    default: return T.safetyFail(code === 'UNKNOWN' ? detail || 'UNKNOWN' : code);
  }
}

/** Message for a failed admin action, by code. `ctx` lets a screen word the conflict for its own item. */
export function actionMessage(code: ApiCode, detail = ''): string {
  switch (code) {
    case 'RATE_LIMITED': return T.errRate;
    case 'NETWORK': return T.errNetwork;
    case 'VERSION_CONFLICT': return T.errConflict;
    case 'INVALID_STATE': return T.errInvalidState;
    case 'NOT_FOUND': return T.errNotFound;
    case 'FORBIDDEN': return T.errForbidden;
    case 'REAUTH_REQUIRED': return T.codeNeeded;
    case 'UNAUTHENTICATED': return T.sessionEndedTitle;
    case 'UNKNOWN': return T.errUnknown(detail || 'UNKNOWN');
    default: return T.errUnknown(code);
  }
}
