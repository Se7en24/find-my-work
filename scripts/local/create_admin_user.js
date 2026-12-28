'use strict';
// LOCAL ONLY. Creates (or reuses) a test admin: an auth user with email + password, an app_private.admin_roles row, and a verified TOTP factor,
// then prints what is needed to sign in at aal2 (the admin website, or tests/api/post_job.test.js).
//   node scripts/local/create_admin_user.js                       -> admin@local.test, role admin
//   node scripts/local/create_admin_user.js --email me@local.test --role moderator
//   node scripts/local/create_admin_user.js --code                -> only print the current 6-digit code for the saved secret
//   node scripts/local/create_admin_user.js --token               -> print a fresh aal2 access token (the TOTP step was just verified, so it passes the 5-minute freshness rule)
// The TOTP secret is stored in backups/local-admin-totp.json (git-ignored folder, test data only) so a code can be printed again.
// Refuses to run unless the API is 127.0.0.1 / localhost and the database is the local stack. Never run against a hosted project.
const { execSync } = require('node:child_process');
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');

const ROOT = path.join(__dirname, '..', '..');
const SECRET_FILE = path.join(ROOT, 'backups', 'local-admin-totp.json');

function localKeys() {
  const dockerBin = process.env.LOCALAPPDATA ? path.join(process.env.LOCALAPPDATA, 'Programs', 'DockerDesktop', 'resources', 'bin') : '';
  const out = execSync('npx supabase status -o env', { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], cwd: ROOT,
    env: { ...process.env, PATH: dockerBin + path.delimiter + process.env.PATH } });
  const env = {};
  for (const l of out.split(/\r?\n/)) { const m = l.match(/^([A-Z0-9_]+)="(.*)"$/); if (m) env[m[1]] = m[2]; }
  const k = { url: env.API_URL, anon: env.PUBLISHABLE_KEY || env.ANON_KEY, svc: env.SECRET_KEY || env.SERVICE_ROLE_KEY, db: env.DB_URL };
  if (!/^https?:\/\/(127\.0\.0\.1|localhost)(:\d+)?$/.test(k.url || '')) throw new Error('refusing to run against a non-local API: ' + k.url);
  if (!/@(127\.0\.0\.1|localhost)[:/]/.test(k.db || '')) throw new Error('refusing to run against a non-local database');
  return k;
}

// RFC 6238, SHA-1, 6 digits, 30 s
function base32Decode(s) {
  const A = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'; let bits = ''; for (const c of s.replace(/=+$/, '').toUpperCase()) bits += A.indexOf(c).toString(2).padStart(5, '0');
  const bytes = []; for (let i = 0; i + 8 <= bits.length; i += 8) bytes.push(parseInt(bits.slice(i, i + 8), 2)); return Buffer.from(bytes);
}
function totp(secret, t = Date.now()) {
  const ctr = Buffer.alloc(8); ctr.writeBigUInt64BE(BigInt(Math.floor(t / 30000)));
  const h = crypto.createHmac('sha1', base32Decode(secret)).update(ctr).digest(); const o = h[h.length - 1] & 15;
  return String(((h.readUInt32BE(o) & 0x7fffffff) % 1000000)).padStart(6, '0');
}

async function call(k, method, p, { token, body, svc } = {}) {
  const r = await fetch(k.url + p, { method, headers: { apikey: svc ? k.svc : k.anon, 'content-type': 'application/json', authorization: 'Bearer ' + (token || (svc ? k.svc : k.anon)) },
    body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await r.text(); let json = null; try { json = text ? JSON.parse(text) : null; } catch { /* not json */ }
  return { status: r.status, body: json, text };
}

// Returns { id, email, password, secret, token (aal2 access token), refresh }. Idempotent for an existing email.
async function createAdmin({ email = 'admin@local.test', password = 'Local-admin-pass-1!', role = 'admin', fresh = false } = {}) {
  const k = localKeys();
  const { Client } = require('pg');
  const db = new Client({ connectionString: k.db }); await db.connect();
  try {
    let id = (await db.query('select id from auth.users where lower(email) = lower($1)', [email])).rows[0]?.id;
    if (id && fresh) { await call(k, 'DELETE', '/auth/v1/admin/users/' + id, { svc: true }); id = null; }
    if (!id) {
      const r = await call(k, 'POST', '/auth/v1/admin/users', { svc: true, body: { email, password, email_confirm: true } });
      if (r.status !== 200) throw new Error('create user failed ' + r.status + ' ' + r.text);
      id = r.body.id;
    }
    await db.query(`insert into app_private.admin_roles(user_id, role) values ($1, $2::admin_role)
                    on conflict (user_id) do update set role = excluded.role, revoked_at = null`, [id, role]);
    let saved = {}; try { saved = JSON.parse(fs.readFileSync(SECRET_FILE, 'utf8')); } catch { /* none */ }
    let secret = saved[id];
    let s = await call(k, 'POST', '/auth/v1/token?grant_type=password', { body: { email, password } });
    if (s.status !== 200) throw new Error('password sign-in failed ' + s.status + ' ' + s.text);
    let token = s.body.access_token;
    const factors = await call(k, 'GET', '/auth/v1/user', { token });
    const verified = (factors.body.factors || []).filter((f) => f.factor_type === 'totp' && f.status === 'verified');
    if (!secret || !verified.length) {
      for (const f of (factors.body.factors || [])) await call(k, 'DELETE', '/auth/v1/factors/' + f.id, { token });   // unverified leftovers
      const e = await call(k, 'POST', '/auth/v1/factors', { token, body: { factor_type: 'totp', friendly_name: 'local-admin-' + Date.now() } });
      if (e.status !== 200) throw new Error('enroll failed ' + e.status + ' ' + e.text);
      secret = e.body.totp.secret;
      const ch = await call(k, 'POST', '/auth/v1/factors/' + e.body.id + '/challenge', { token, body: {} });
      const v = await call(k, 'POST', '/auth/v1/factors/' + e.body.id + '/verify', { token, body: { challenge_id: ch.body.id, code: totp(secret) } });
      if (v.status !== 200) throw new Error('verify failed ' + v.status + ' ' + v.text);
      saved[id] = secret; fs.mkdirSync(path.dirname(SECRET_FILE), { recursive: true }); fs.writeFileSync(SECRET_FILE, JSON.stringify(saved));
      token = v.body.access_token; s = { body: { refresh_token: v.body.refresh_token } };
    } else {
      // second factor on an existing factor: challenge and verify with the current code
      const f = verified[0];
      const ch = await call(k, 'POST', '/auth/v1/factors/' + f.id + '/challenge', { token, body: {} });
      let v = await call(k, 'POST', '/auth/v1/factors/' + f.id + '/verify', { token, body: { challenge_id: ch.body.id, code: totp(secret) } });
      if (v.status !== 200) throw new Error('verify failed ' + v.status + ' ' + v.text);
      token = v.body.access_token; s = { body: { refresh_token: v.body.refresh_token } };
    }
    return { id, email, password, secret, token, refresh: s.body.refresh_token, keys: k };
  } finally { await db.end(); }
}

module.exports = { createAdmin, totp, localKeys };

if (require.main === module) {
  (async () => {
    const a = process.argv.slice(2); const get = (n, d) => { const i = a.indexOf(n); return i >= 0 ? a[i + 1] : d; };
    if (a.includes('--code')) {
      const saved = JSON.parse(fs.readFileSync(SECRET_FILE, 'utf8')); for (const [id, sec] of Object.entries(saved)) console.log(id, totp(sec)); return;
    }
    const r = await createAdmin({ email: get('--email', 'admin@local.test'), password: get('--password', 'Local-admin-pass-1!'), role: get('--role', 'admin'), fresh: a.includes('--fresh') });
    if (a.includes('--token')) { console.log(r.token); console.error('(fresh aal2 access token for ' + r.email + ', valid for 5 minutes of admin actions; local stack only)'); return; }
    console.log('Local admin ready (aal2 sign-in worked).');
    console.log('  user id : ' + r.id + '\n  email   : ' + r.email + '\n  password: ' + r.password + '  (test value, local only)');
    console.log('  TOTP key: ' + r.secret + '  (add it to an authenticator app, or run: node scripts/local/create_admin_user.js --code)');
  })().catch((e) => { console.error('FAILED: ' + e.message); process.exit(1); });
}
