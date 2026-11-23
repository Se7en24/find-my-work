#!/usr/bin/env node
// Checks the merged RELEASE AndroidManifest.xml of the mobile app against the
// PII/AppSec rules (docs/PII_SECURITY_NOTES.md F-01, F-04, F-05, F-16):
//   - android:usesCleartextTraffic must not be true
//   - android:allowBackup must be exactly "false"
//   - no android:debuggable="true" on <application>
//   - no exported activity other than MainActivity (activities with an
//     intent-filter count as exported on API 31+ only when exported="true"; an
//     explicit android:exported="true" is what is checked, plus a missing
//     attribute on an activity with an intent-filter)
//
// Usage: node scripts/ci/check_release_manifest.js [path-to-merged-manifest]
// Default path: the Gradle output of `flutter build apk --release`.
// Exit code 0 = pass, 1 = rule violated, 2 = manifest not found or unreadable.
'use strict';

const fs = require('fs');
const path = require('path');

const REPO = path.resolve(__dirname, '..', '..');
const DEFAULT_MANIFEST = path.join(
  REPO,
  'mobile', 'build', 'app', 'intermediates', 'merged_manifests', 'release', 'processReleaseManifest', 'AndroidManifest.xml',
);
const ALLOWED_EXPORTED = new Set(['MainActivity', 'com.findmywork.find_my_work.MainActivity']);

function attrs(tagText) {
  const out = {};
  const re = /([A-Za-z_][\w.:-]*)\s*=\s*"([^"]*)"/g;
  let m;
  while ((m = re.exec(tagText)) !== null) out[m[1]] = m[2];
  return out;
}

function check(xml) {
  const problems = [];
  const stripped = xml.replace(/<!--[\s\S]*?-->/g, '');

  const app = /<application\b[^>]*>/.exec(stripped);
  if (!app) return ['no <application> element found'];
  const a = attrs(app[0]);

  if (a['android:usesCleartextTraffic'] === 'true') problems.push('usesCleartextTraffic is true');
  if (a['android:allowBackup'] !== 'false') {
    problems.push(`allowBackup is ${a['android:allowBackup'] === undefined ? 'not set (defaults to true)' : `"${a['android:allowBackup']}"`}, must be "false"`);
  }
  if (a['android:debuggable'] === 'true') problems.push('<application> has debuggable="true"');

  // Every <activity ...> and <activity-alias ...> element with its body.
  const re = /<(activity|activity-alias)\b([^>]*?)(\/>|>([\s\S]*?)<\/\1>)/g;
  let m;
  while ((m = re.exec(stripped)) !== null) {
    const at = attrs(m[2]);
    const name = at['android:name'] || '(unnamed)';
    const hasFilter = /<intent-filter\b/.test(m[4] || '');
    const exported = at['android:exported'] === 'true' || (at['android:exported'] === undefined && hasFilter);
    const short = name.split('.').pop();
    if (exported && !ALLOWED_EXPORTED.has(name) && !ALLOWED_EXPORTED.has(short)) {
      problems.push(`exported ${m[1]} other than MainActivity: ${name}`);
    }
  }
  return problems;
}

function main() {
  const file = path.resolve(process.argv[2] || DEFAULT_MANIFEST);
  let xml;
  try {
    xml = fs.readFileSync(file, 'utf8');
  } catch (e) {
    console.error(`cannot read manifest: ${file} (${e.code || e.message})`);
    process.exit(2);
  }
  const problems = check(xml);
  console.log(`manifest: ${file}`);
  if (problems.length === 0) {
    console.log('PASS: release manifest has no cleartext, backup disabled, no debuggable flag, only MainActivity exported');
    process.exit(0);
  }
  for (const p of problems) console.log(`FAIL: ${p}`);
  process.exit(1);
}

main();
