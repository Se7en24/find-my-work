// Build-time guard (SA-20): the build fails when a service-role / secret key could end up in the bundle.
// Pure functions so they are unit tested; the Vite plugin in vite.config.ts calls them.

const JWT_RE = /eyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}/g;

function b64urlDecode(s: string): string {
  const pad = s + '='.repeat((4 - (s.length % 4)) % 4);
  return atob(pad.replace(/-/g, '+').replace(/_/g, '/'));
}

/** True if the text contains a JWT whose payload says role service_role. */
export function containsServiceJwt(text: string): boolean {
  for (const m of text.match(JWT_RE) ?? []) {
    const payload = m.split('.')[1] ?? '';
    try {
      const obj = JSON.parse(b64urlDecode(payload)) as { role?: unknown };
      if (obj.role === 'service_role') return true;
    } catch {
      /* not a JWT */
    }
  }
  return false;
}

/** Findings for a piece of text (a bundle file or a source file). Empty array = clean. */
export function secretFindings(text: string): string[] {
  const out: string[] = [];
  if (/service[_-]?role/i.test(text)) out.push('contains the text "service_role"');
  if (containsServiceJwt(text)) out.push('contains a JWT with role service_role');
  if (/sb_secret_[A-Za-z0-9_-]{8,}/.test(text)) out.push('contains an sb_secret_ key');
  return out;
}

/** Environment check: names and values that look like a secret key. Only VITE_ variables reach the bundle. */
export function envFindings(env: Record<string, string | undefined>): string[] {
  const out: string[] = [];
  for (const [k, v] of Object.entries(env)) {
    if (!k.startsWith('VITE_')) continue;
    if (/SERVICE|SECRET|PRIVATE|PASSWORD/i.test(k)) out.push(`environment variable name ${k} looks like a secret`);
    if (v && (containsServiceJwt(v) || /sb_secret_/.test(v) || /service[_-]?role/i.test(v))) out.push(`environment variable ${k} holds a service-role or secret key`);
  }
  return out;
}

export function assertCleanBundle(files: Record<string, string>): void {
  const bad: string[] = [];
  for (const [name, text] of Object.entries(files)) for (const f of secretFindings(text)) bad.push(`${name}: ${f}`);
  if (bad.length) throw new Error('Build refused (secret key check):\n  ' + bad.join('\n  '));
}

export function assertCleanEnv(env: Record<string, string | undefined>): void {
  const bad = envFindings(env);
  if (bad.length) throw new Error('Build refused (secret key check):\n  ' + bad.join('\n  '));
}
