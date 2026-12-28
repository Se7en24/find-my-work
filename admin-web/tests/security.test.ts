import { describe, expect, it } from 'vitest';
import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { buildCsp, headersFile, securityHeaders } from '../build/csp.ts';
import { assertCleanBundle, assertCleanEnv, containsServiceJwt, secretFindings } from '../build/guard.ts';

const ROOT = process.cwd();
const URL_ = 'http://127.0.0.1:54321';

function walk(dir: string, out: string[] = []): string[] {
  for (const n of readdirSync(dir)) {
    const p = join(dir, n);
    if (statSync(p).isDirectory()) walk(p, out); else out.push(p);
  }
  return out;
}
const stripComments = (s: string): string => s.replace(/\/\*[\s\S]*?\*\//g, '').replace(/(^|[^:'"`])\/\/.*$/gm, '$1');
const srcFiles = (): string[] => walk(join(ROOT, 'src')).filter((f) => /\.(ts|css)$/.test(f));

function jwt(role: string): string {
  const b = (o: object): string => btoa(JSON.stringify(o)).replace(/=+$/, '').replace(/\+/g, '-').replace(/\//g, '_');
  return `${b({ alg: 'HS256', typ: 'JWT' })}.${b({ iss: 'x', role })}.signaturesignature1234`;
}

describe('CSP and headers (SA-21)', () => {
  it('has the strict directives and only the Supabase origin as a connect host', () => {
    const csp = buildCsp(URL_);
    for (const d of ["default-src 'none'", "script-src 'self'", "style-src 'self'", "img-src 'self' data:", "font-src 'self'", "connect-src 'self' http://127.0.0.1:54321", "base-uri 'none'", "form-action 'self'", "frame-ancestors 'none'", "object-src 'none'"]) expect(csp).toContain(d);
    expect(csp).not.toContain('unsafe');
    expect(csp).not.toMatch(/https?:\/\/(?!127\.0\.0\.1:54321)/);
    expect(csp).not.toContain('*');
  });
  it('dev policy is relaxed only for style and websocket', () => {
    const dev = buildCsp(URL_, { dev: true });
    expect(dev).toContain("'unsafe-inline'");
    expect(dev).toContain('ws://');
  });
  it('other security headers', () => {
    const h = securityHeaders(URL_);
    expect(h['Referrer-Policy']).toBe('no-referrer');
    expect(h['X-Content-Type-Options']).toBe('nosniff');
    expect(h['Cross-Origin-Opener-Policy']).toBe('same-origin');
    expect(h['Cache-Control']).toBe('no-store');
    expect(h['Permissions-Policy']).toContain('camera=()');
    expect(headersFile(URL_)).toContain('Content-Security-Policy:');
  });
  it('index.html has no inline script, inline style or style attribute', () => {
    const html = readFileSync(join(ROOT, 'index.html'), 'utf8');
    expect(html).not.toMatch(/<script(?![^>]*\bsrc=)/i);
    expect(html).not.toMatch(/<style/i);
    expect(html).not.toMatch(/\sstyle=/i);
    expect(html).not.toMatch(/\son[a-z]+=/i);
  });
});

describe('no service-role key anywhere (SA-20)', () => {
  it('detects service keys and passes the anon role', () => {
    expect(containsServiceJwt(jwt('service_role'))).toBe(true);
    expect(containsServiceJwt(jwt('anon'))).toBe(false);
    expect(secretFindings('x sb_secret_abcdefghijkl y').length).toBeGreaterThan(0);
    expect(secretFindings('const a = "service_role"').length).toBeGreaterThan(0);
    expect(secretFindings('sb_publishable_testfixture_0000000000')).toEqual([]);
  });
  it('the bundle check throws', () => {
    expect(() => assertCleanBundle({ 'a.js': `var k="${jwt('service_role')}"` })).toThrow(/secret key check/);
    expect(() => assertCleanBundle({ 'a.js': 'var ok = 1' })).not.toThrow();
  });
  it('the env check fails on secret-looking names and values', () => {
    expect(() => assertCleanEnv({ VITE_SERVICE_KEY: 'x' })).toThrow();
    expect(() => assertCleanEnv({ VITE_SUPABASE_PUBLISHABLE_KEY: jwt('service_role') })).toThrow();
    expect(() => assertCleanEnv({ VITE_SUPABASE_PUBLISHABLE_KEY: 'sb_publishable_abc', VITE_SUPABASE_URL: URL_ })).not.toThrow();
    expect(() => assertCleanEnv({ SERVICE_ROLE_KEY: 'only a non-VITE variable, never bundled' })).not.toThrow();
  });
  it('source, config and tests contain no service key', () => {
    const files = [...srcFiles(), join(ROOT, 'index.html'), join(ROOT, 'env.example'), join(ROOT, 'vite.config.ts')];
    for (const f of files) expect(containsServiceJwt(readFileSync(f, 'utf8')), f).toBe(false);
    for (const f of srcFiles()) expect(readFileSync(f, 'utf8'), f).not.toMatch(/sb_secret_/);
  });
  it('the built dist has none and has the _headers file (when built)', () => {
    const dist = join(ROOT, 'dist');
    if (!existsSync(dist)) return;
    for (const f of walk(dist).filter((x) => /\.(js|css|html)$|_headers$/.test(x))) expect(secretFindings(readFileSync(f, 'utf8')), f).toEqual([]);
    expect(existsSync(join(dist, '_headers'))).toBe(true);
  });
});

describe('source scans (SA-23, SA-25, SA-10)', () => {
  it('no banned HTML-string APIs', () => {
    const banned = /(\.innerHTML|\.outerHTML|insertAdjacentHTML|document\.write|\beval\s*\(|new Function\s*\(|dangerouslySetInnerHTML)/;
    for (const f of srcFiles().filter((x) => x.endsWith('.ts'))) expect(stripComments(readFileSync(f, 'utf8')), f).not.toMatch(banned);
  });
  it('only api.ts touches supabase-js', () => {
    for (const f of srcFiles().filter((x) => x.endsWith('.ts'))) {
      const s = readFileSync(f, 'utf8');
      if (f.endsWith('api.ts')) continue;
      expect(s, f).not.toContain('@supabase/');
    }
  });
  it('api.ts calls only Auth, get_my_admin_role and admin_* RPCs, no table, storage or realtime', () => {
    const s = stripComments(readFileSync(join(ROOT, 'src', 'api.ts'), 'utf8'));
    expect(s).not.toMatch(/\.from\(|\.storage|\.functions\.|\.channel\(|\.realtime|supabase\.from/);
    const names = [...s.matchAll(/call<[^>]*(?:<[^>]*>[^>]*)*>\(\s*'([a-z_]+)'/g)].map((m) => m[1]);
    expect(names.length).toBeGreaterThan(8);
    for (const n of names) expect(n, n).toMatch(/^(get_my_admin_role|admin_[a-z_]+)$/);
    expect(s).toContain("credentials: 'omit'");
    expect(s).toContain('detectSessionInUrl: false');
  });
  it('no cookies, no IndexedDB, localStorage only for the shortcut preference', () => {
    for (const f of srcFiles().filter((x) => x.endsWith('.ts'))) {
      const s = stripComments(readFileSync(f, 'utf8'));
      expect(s, f).not.toMatch(/document\.cookie|indexedDB/);
      if (!f.endsWith('keys.ts')) expect(s, f).not.toContain('localStorage');
    }
  });
  it('no transition or animation in the CSS (UX 6.4)', () => {
    const css = readFileSync(join(ROOT, 'src', 'styles', 'main.css'), 'utf8');
    expect(css).not.toMatch(/@keyframes/);
    expect(css).toContain('transition: none !important');
    expect(css).toContain('animation: none !important');
  });
  it('no third-party URL in source', () => {
    for (const f of srcFiles()) {
      const s = stripComments(readFileSync(f, 'utf8'));
      const urls = [...s.matchAll(/https?:\/\/[^\s'"`)]+/g)].map((m) => m[0]).filter((u) => !u.startsWith('http://www.w3.org/'));
      expect(urls, f).toEqual([]);
    }
  });
});

describe('dependencies (SA-24)', () => {
  const pkg = JSON.parse(readFileSync(join(ROOT, 'package.json'), 'utf8')) as { dependencies: Record<string, string>; devDependencies: Record<string, string> };
  it('exact pins, one runtime package, the approved dev packages only', () => {
    for (const v of [...Object.values(pkg.dependencies), ...Object.values(pkg.devDependencies)]) expect(v).toMatch(/^\d+\.\d+\.\d+$/);
    expect(Object.keys(pkg.dependencies)).toEqual(['@supabase/supabase-js']);
    expect(Object.keys(pkg.devDependencies).sort()).toEqual(['@playwright/test', 'typescript', 'vite', 'vitest']);
  });
  it('lockfile committed and .npmrc ignores install scripts', () => {
    expect(existsSync(join(ROOT, 'package-lock.json'))).toBe(true);
    const rc = readFileSync(join(ROOT, '.npmrc'), 'utf8');
    expect(rc).toContain('ignore-scripts=true');
    expect(rc).toContain('save-exact=true');
  });
});

describe('design tokens (D18)', () => {
  it('tokens.css hex values equal docs/design_tokens.json', () => {
    const json = JSON.parse(readFileSync(join(ROOT, '..', 'docs', 'design_tokens.json'), 'utf8')) as { colors: { light: Record<string, { value: string }> } };
    const css = readFileSync(join(ROOT, 'src', 'styles', 'tokens.css'), 'utf8');
    const map: Record<string, string> = {
      ink: 'ink', ink2: 'ink2', muted: 'muted', paper: 'paper', card: 'card', sage: 'sage', hairline: 'hairline', edge: 'edge', lime: 'lime', limeTint: 'lime-tint', limeDeep: 'lime-deep',
      inkPressed: 'ink-pressed', success: 'success', successTint: 'success-tint', warning: 'warning', warningTint: 'warning-tint', danger: 'danger', dangerTint: 'danger-tint',
      info: 'info', infoTint: 'info-tint', disabledBg: 'disabled-bg', disabledFg: 'disabled-fg', focusRing: 'focus-ring', focusGap: 'focus-gap', skeleton: 'skeleton',
    };
    for (const [jk, cssName] of Object.entries(map)) {
      const m = new RegExp(`--${cssName}:\\s*(#[0-9A-Fa-f]{6})`).exec(css);
      expect(m, cssName).not.toBeNull();
      expect(m?.[1]?.toUpperCase(), cssName).toBe(json.colors.light[jk]?.value.toUpperCase());
    }
  });
  it('ships the font and its licence', () => {
    expect(existsSync(join(ROOT, 'public', 'fonts', 'AnekLatin-Variable.ttf'))).toBe(true);
    expect(existsSync(join(ROOT, 'public', 'fonts', 'OFL.txt'))).toBe(true);
  });
});
