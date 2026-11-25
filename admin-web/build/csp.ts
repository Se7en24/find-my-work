// Content-Security-Policy and the other security headers (SA-21). Pure, so it is unit tested and shared by the Vite config,
// the preview server and the generated dist/_headers file.

export function buildCsp(supabaseUrl: string, opts: { dev?: boolean } = {}): string {
  const origin = new URL(supabaseUrl).origin;
  const connect = ["'self'", origin];
  const style = ["'self'"];
  if (opts.dev) {
    // Vite's dev server needs a websocket for hot reload and injects style tags. The policy under test is the preview one.
    connect.push('ws://localhost:*', 'ws://127.0.0.1:*');
    style.push("'unsafe-inline'");
  }
  return [
    "default-src 'none'",
    "script-src 'self'",
    `style-src ${style.join(' ')}`,
    "img-src 'self' data:",
    "font-src 'self'",
    `connect-src ${connect.join(' ')}`,
    "base-uri 'none'",
    "form-action 'self'",
    "frame-ancestors 'none'",
    "object-src 'none'",
  ].join('; ');
}

export function securityHeaders(supabaseUrl: string, opts: { dev?: boolean } = {}): Record<string, string> {
  return {
    'Content-Security-Policy': buildCsp(supabaseUrl, opts),
    'Referrer-Policy': 'no-referrer',
    'X-Content-Type-Options': 'nosniff',
    'Permissions-Policy':
      'accelerometer=(), camera=(), geolocation=(), gyroscope=(), magnetometer=(), microphone=(), payment=(), usb=(), clipboard-read=(), interest-cohort=()',
    'Cross-Origin-Opener-Policy': 'same-origin',
    'Cache-Control': 'no-store',
  };
}

// Netlify / Cloudflare Pages style _headers file.
export function headersFile(supabaseUrl: string): string {
  const h = securityHeaders(supabaseUrl);
  const lines = ['/*'];
  for (const [k, v] of Object.entries(h)) lines.push(`  ${k}: ${v}`);
  lines.push('', '/assets/*', '  Cache-Control: public, max-age=31536000, immutable', '', '/fonts/*', '  Cache-Control: public, max-age=31536000, immutable', '');
  return lines.join('\n');
}
