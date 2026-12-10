// Pure formatters (unit tested). Times are shown in IST (Asia/Kolkata) as the UX copy table asks.

const MIN = 60_000;
const HOUR = 60 * MIN;
const DAY = 24 * HOUR;

/** "1 day 2 hours", "5 hours", "40 minutes", "under a minute". Used for waits and time-to-start. */
export function relative(ms: number): string {
  const a = Math.abs(ms);
  if (a < MIN) return 'under a minute';
  const d = Math.floor(a / DAY);
  const h = Math.floor((a % DAY) / HOUR);
  const m = Math.floor((a % HOUR) / MIN);
  const unit = (n: number, w: string) => `${n} ${w}${n === 1 ? '' : 's'}`;
  if (d > 0) return h > 0 ? `${unit(d, 'day')} ${unit(h, 'hour')}` : unit(d, 'day');
  if (h > 0) return m > 0 && h < 3 ? `${unit(h, 'hour')} ${unit(m, 'minute')}` : unit(h, 'hour');
  return unit(m, 'minute');
}

/** Short form for chips: "1 h 40 m", "40 m", "1 d 4 h". */
export function relativeShort(ms: number): string {
  const a = Math.abs(ms);
  if (a < MIN) return '<1 m';
  const d = Math.floor(a / DAY);
  const h = Math.floor((a % DAY) / HOUR);
  const m = Math.floor((a % HOUR) / MIN);
  if (d > 0) return h > 0 ? `${d} d ${h} h` : `${d} d`;
  if (h > 0) return m > 0 ? `${h} h ${m} m` : `${h} h`;
  return `${m} m`;
}

const IST = 'Asia/Kolkata';

export function formatIst(iso: string, withSeconds = false): string {
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '';
  const parts = new Intl.DateTimeFormat('en-GB', {
    timeZone: IST, day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit', second: withSeconds ? '2-digit' : undefined, hour12: false,
  }).format(d);
  return parts.replace(',', '');
}

/** "2:02 PM" style, for start and end times. */
export function formatIstTime12(iso: string): string {
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '';
  return new Intl.DateTimeFormat('en-IN', { timeZone: IST, day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit', hour12: true }).format(d);
}

/** Day key in IST, "2026-11-24". Used by the audit date filter. */
export function istDayKey(iso: string): string {
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '';
  const p = new Intl.DateTimeFormat('en-CA', { timeZone: IST, year: 'numeric', month: '2-digit', day: '2-digit' }).format(d);
  return p;
}

export function formatRupees(n: number): string {
  return `Rs ${new Intl.NumberFormat('en-IN').format(n)}`;
}

/** "your@x" style masking for the rail: first 2 characters and the domain. */
export function maskEmail(email: string): string {
  const at = email.indexOf('@');
  if (at < 0) return '';
  return `${email.slice(0, Math.min(2, at))}...${email.slice(at)}`;
}

/** Last 4 characters of an id, for audit rows and request ids. */
export function shortId(id: string): string {
  return id.length <= 4 ? id : `...${id.slice(-4)}`;
}

/** Rail count chip: exact up to 99, then 99+ (UX Q11). */
export function capCount(n: number): string {
  return n > 99 ? '99+' : String(n);
}

/** "30 minutes", "1 hour", "25.5 hours": how long before the start a booking was cancelled. */
export function hoursBefore(h: number): string {
  if (!Number.isFinite(h) || h < 0) return '';
  if (h < 1) { const m = Math.round(h * 60); return `${m} ${m === 1 ? 'minute' : 'minutes'}`; }
  const v = Math.round(h * 10) / 10;
  return `${v} ${v === 1 ? 'hour' : 'hours'}`;
}

/** "40 m", "1.2 km": how far a pin moved. */
export function formatDistance(m: number): string {
  if (!Number.isFinite(m) || m < 0) return '';
  return m < 1000 ? `${Math.round(m)} m` : `${(Math.round(m / 100) / 10).toString()} km`;
}

/** "m:ss" countdown. */
export function countdown(ms: number): string {
  const s = Math.max(0, Math.ceil(ms / 1000));
  return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
}
