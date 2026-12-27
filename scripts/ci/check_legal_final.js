#!/usr/bin/env node
// Release guard for the Terms of use and the Privacy notice (D33 #7, UX plan 5): real users must never read
// placeholder legal text. The text is bundled in the app (mobile/lib/l10n/app_en.arb) and carries a status key:
//   "legalTextStatus": "draft"   -> placeholder, test builds only (they show the strip "Draft text. Not final.")
//   "legalTextStatus": "final"   -> the lawyer's text is in; release builds may ship
// This script FAILS (exit 1) while the status is not "final", or while the texts still contain a placeholder
// marker. Run it only in the RELEASE pipeline, next to check_release_manifest.js; it is a separate script on
// purpose, so the manifest check keeps reporting its own results while the text is still a draft.
//
// Usage: node scripts/ci/check_legal_final.js [path-to-app_en.arb]
//        node scripts/ci/check_legal_final.js --warn [path]   (normal CI: a draft prints a GitHub warning, exit 0)
//        node scripts/ci/check_legal_final.js --selftest
// Exit code 0 = final text (or draft with --warn), 1 = draft or placeholder text found, 2 = file unreadable or key missing.
'use strict';

const fs = require('fs');
const path = require('path');

const DEFAULT_ARB = path.resolve(__dirname, '..', '..', 'mobile', 'lib', 'l10n', 'app_en.arb');
const MARKERS = [/placeholder/i, /\blorem\b/i, /\bTODO\b/, /\bTBD\b/, /draft text/i, /not final/i, /written with a lawyer/i];

function check(arb) {
  const problems = [];
  const status = arb.legalTextStatus;
  if (status !== 'draft' && status !== 'final') return { code: 2, problems: ['legalTextStatus must be "draft" or "final"'] };
  if (status === 'draft') problems.push('legalTextStatus is "draft": the Terms and the Privacy notice are placeholder text');
  for (const key of ['legalTermsText', 'legalPrivacyText']) {
    const text = arb[key];
    if (typeof text !== 'string' || !text.trim()) {
      problems.push(`${key} is missing or empty`);
      continue;
    }
    for (const m of MARKERS) if (m.test(text)) problems.push(`${key} contains a placeholder marker (${m})`);
  }
  return { code: problems.length ? 1 : 0, problems };
}

function selftest() {
  const good = { legalTextStatus: 'final', legalTermsText: 'Real terms.', legalPrivacyText: 'Real privacy notice.' };
  const cases = [
    [good, 0],
    [{ ...good, legalTextStatus: 'draft' }, 1],
    [{ ...good, legalTermsText: 'Placeholder terms' }, 1],
    [{ ...good, legalPrivacyText: 'Draft text. Not final.' }, 1],
    [{ ...good, legalPrivacyText: '' }, 1],
    [{ ...good, legalTextStatus: undefined }, 2],
    [{ ...good, legalTextStatus: 'ready' }, 2],
  ];
  let bad = 0;
  for (const [arb, want] of cases) {
    const got = check(arb).code;
    if (got !== want) {
      bad++;
      console.error(`selftest FAIL: wanted ${want}, got ${got} for ${JSON.stringify(arb)}`);
    }
  }
  console.log(bad ? `selftest: ${bad} failure(s)` : `selftest: ${cases.length} cases pass`);
  return bad ? 1 : 0;
}

if (process.argv[2] === '--selftest') process.exit(selftest());

const warnOnly = process.argv[2] === '--warn';
const file = (warnOnly ? process.argv[3] : process.argv[2]) || DEFAULT_ARB;
let arb;
try {
  arb = JSON.parse(fs.readFileSync(file, 'utf8'));
} catch (e) {
  console.error(`cannot read ${file}: ${e.message}`);
  process.exit(2);
}
const r = check(arb);
if (r.code === 0) console.log('PASS: the legal text is final');
else if (r.code === 1 && warnOnly) {
  // Not a failure here: normal CI runs while the text is still a draft. The release run uses the strict mode.
  for (const p of r.problems) console.log(`::warning title=Legal text is a draft::${p}`);
  console.log('WARN: the legal text is not final. A release build would be refused.');
  process.exit(0);
} else for (const p of r.problems) console.error(`FAIL: ${p}`);
process.exit(r.code);
