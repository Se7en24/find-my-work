#!/usr/bin/env node
// Release guard for the public account deletion page (Google Play needs a working web link; security review L-6).
// FAILS (exit 1) while website/src/config.ts has no DELETION_EMAIL, or while DELETION_TEXT_FINAL is not true.
// Usage: node scripts/ci/check_site_ready.js [path-to-config.ts]
//        node scripts/ci/check_site_ready.js --warn [path]   (normal CI: prints a GitHub warning, exit 0)
//        node scripts/ci/check_site_ready.js --selftest
// Exit code 0 = ready (or not ready with --warn), 1 = not ready, 2 = file unreadable or a setting missing.
'use strict';
const fs = require('fs');
const path = require('path');
const DEFAULT = path.resolve(__dirname, '..', '..', 'website', 'src', 'config.ts');

function check(src) {
  const email = src.match(/export const DELETION_EMAIL\s*:\s*string\s*\|\s*null\s*=\s*(null|'([^']*)'|"([^"]*)")\s*;/);
  const final = src.match(/export const DELETION_TEXT_FINAL\s*=\s*(true|false)\s*;/);
  if (!email || !final) return { code: 2, problems: ['DELETION_EMAIL or DELETION_TEXT_FINAL is missing from the site config'] };
  const problems = [];
  const value = email[2] ?? email[3] ?? null;
  if (value === null) problems.push('DELETION_EMAIL is null: the deletion page has no address to write to');
  else if (!/^[^\s@<>"']+@[^\s@<>"']+\.[a-z]{2,}$/i.test(value) || /example\.|\.invalid$|\.test$|localhost/i.test(value)) problems.push(`DELETION_EMAIL "${value}" is not a real address`);
  if (final[1] !== 'true') problems.push('DELETION_TEXT_FINAL is false: the deletion page still shows "Draft text"');
  return { code: problems.length ? 1 : 0, problems };
}

function selftest() {
  const mk = (e, f) => `export const DELETION_EMAIL: string | null = ${e};\nexport const DELETION_TEXT_FINAL = ${f};\n`;
  const cases = [[mk("'help@findmywork.in'", 'true'), 0], [mk('null', 'true'), 1], [mk("'help@findmywork.in'", 'false'), 1],
    [mk("'you@example.com'", 'true'), 1], [mk("'not an address'", 'true'), 1], ['export const PRODUCT_NAME = 1;', 2]];
  let bad = 0;
  for (const [src, want] of cases) { const got = check(src).code; if (got !== want) { bad++; console.error(`selftest FAIL: wanted ${want}, got ${got} for ${JSON.stringify(src)}`); } }
  console.log(bad ? `selftest: ${bad} failure(s)` : `selftest: ${cases.length} cases pass`);
  return bad ? 1 : 0;
}

function main(argv) {
  if (argv.includes('--selftest')) return selftest();
  const warn = argv.includes('--warn');
  const file = argv.find((a) => !a.startsWith('--')) ?? DEFAULT;
  let src;
  try { src = fs.readFileSync(file, 'utf8'); } catch (e) { console.error(`cannot read ${file}: ${e.message}`); return 2; }
  const r = check(src);
  if (r.code === 0) { console.log('site check: the account deletion page is ready'); return 0; }
  for (const p of r.problems) console.log(warn && r.code === 1 ? `::warning title=Deletion page not ready::${p}` : `site check: ${p}`);
  return warn && r.code === 1 ? 0 : r.code;
}
process.exit(main(process.argv.slice(2)));
