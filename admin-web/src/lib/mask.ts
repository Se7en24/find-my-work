// Phone masking and note screening on the client. The server masks first; this is the second line of defence (SA-40)
// and gives the founder an early message before the server refuses a note (SA-61).

/** "+91 98xxx xx041" for any phone-like string. A value that is already masked stays as it is. */
export function maskPhone(raw: string): string {
  if (/^\+?\d{0,3} ?\d{2}xxx xx\d{3}$/.test(raw.trim())) return raw.trim();
  const digits = raw.replace(/\D/g, '');
  if (digits.length < 10) return 'xxxxxxxx';
  const cc = digits.slice(0, digits.length - 10);
  const national = digits.slice(-10);
  return `${cc ? '+' + cc + ' ' : ''}${national.slice(0, 2)}xxx xx${national.slice(-3)}`;
}

/** True when the text holds 8 or more digits, ignoring spaces, dots, brackets and dashes (same rule as the server's note check). */
export function hasPhoneLikeRun(text: string): boolean {
  return /[0-9]{8,}/.test(text.replace(/[\s.()-]/g, ''));
}

/** Replaces any run of 8 or more digits (spaces, dots, brackets, dashes ignored; any script) in text typed by users. */
export function redactPhoneRuns(text: string): string {
  return text.replace(/\+?\p{Nd}(?:[\s.()-]*\p{Nd}){7,}/gu, '(number hidden)');
}

export type NoteProblem = 'short' | 'long' | 'number' | 'control' | null;

export function checkNote(text: string, opts: { required: boolean; min?: number; max?: number }): NoteProblem {
  const t = text.trim();
  const min = opts.min ?? 3;
  const max = opts.max ?? 64;
  if (t.length === 0) return opts.required ? 'short' : null;
  if (t.length < min) return 'short';
  if (t.length > max) return 'long';
  // eslint-disable-next-line no-control-regex
  if (/[\u0000-\u001f\u007f]/.test(t)) return 'control';
  if (hasPhoneLikeRun(t)) return 'number';
  return null;
}

// Category slug and label rules, as the server enforces them (admin_upsert_category).
export const SLUG_RE = /^[a-z0-9_]{2,40}$/;
export function checkSlug(slug: string): boolean {
  return SLUG_RE.test(slug) && !/[0-9]{8,}/.test(slug);
}
export function checkLabel(label: string): boolean {
  const t = label.trim();
  // eslint-disable-next-line no-control-regex
  return t.length >= 2 && t.length <= 40 && !/[\u0000-\u001f\u007f]/.test(t);
}
export function slugFromName(name: string): string {
  return name.trim().toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$/g, '').slice(0, 40);
}
