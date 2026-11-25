// Step 0 spike: GoTrue TOTP flow with the pinned supabase-js, against the LOCAL stack only.
// Run: node spike/spike.mjs   (needs the local stack; uses the local test admin from scripts/local/create_admin_user.js)
import { createClient } from '@supabase/supabase-js';
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const { createAdmin, totp, localKeys } = require('../../scripts/local/create_admin_user.js');
const k = localKeys();
const jwt = (t) => JSON.parse(Buffer.from(t.split('.')[1], 'base64url').toString());
const mk = () => createClient(k.url, k.anon, { auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false } });
const adm = await createAdmin({ email: 'spike@local.test' });
console.log('admin ready', adm.email);
const c = mk();
let r = await c.auth.signInWithPassword({ email: adm.email, password: adm.password });
console.log('1 password sign-in error:', r.error?.message ?? null);
console.log('  amr after password:', JSON.stringify(jwt(r.data.session.access_token).amr), 'aal', jwt(r.data.session.access_token).aal);
let a = await c.auth.mfa.getAuthenticatorAssuranceLevel();
console.log('2 AAL:', JSON.stringify(a.data));
const role1 = await c.rpc('get_my_admin_role');
console.log('3 get_my_admin_role at aal1:', JSON.stringify(role1.data), role1.error?.message ?? '');
const lf = await c.auth.mfa.listFactors();
const f = lf.data.totp[0];
console.log('4 totp factors (verified only):', lf.data.totp.length, f?.status);
const ch = await c.auth.mfa.challenge({ factorId: f.id });
const vf = await c.auth.mfa.verify({ factorId: f.id, challengeId: ch.data.id, code: totp(adm.secret) });
console.log('5 verify error:', vf.error?.message ?? null);
const s = (await c.auth.getSession()).data.session; const p = jwt(s.access_token);
console.log('  aal:', p.aal, 'amr:', JSON.stringify(p.amr), 'exp-iat s:', p.exp - p.iat);
const role2 = await c.rpc('get_my_admin_role');
console.log('6 get_my_admin_role at aal2:', JSON.stringify(role2.data));
const rf = await c.auth.refreshSession();
const p2 = jwt(rf.data.session.access_token);
console.log('7 after refresh aal:', p2.aal, 'amr:', JSON.stringify(p2.amr));
const wrong = await c.auth.mfa.verify({ factorId: f.id, challengeId: (await c.auth.mfa.challenge({ factorId: f.id })).data.id, code: '000000' });
console.log('8 wrong code error:', wrong.error?.status, wrong.error?.code, wrong.error?.message);
const bad = await mk().auth.signInWithPassword({ email: adm.email, password: 'nope' });
console.log('9 wrong password:', bad.error?.status, bad.error?.code, bad.error?.message);
// enrol on a fresh user path: enroll returns qr svg + secret + uri
const e = await mk();
await e.auth.signInWithPassword({ email: adm.email, password: adm.password });
const en = await e.auth.mfa.enroll({ factorType: 'totp', friendlyName: 'spike-' + Date.now(), issuer: 'Find My Work Admin' });
console.log('10 enroll (aal1 with a verified factor present):', en.error?.status, en.error?.code, en.error?.message ?? Object.keys(en.data.totp));
if (!en.error) console.log('   qr starts', en.data.totp.qr_code.slice(0, 40), 'uri', en.data.totp.uri.replace(/secret=[A-Z2-7]+/, 'secret=***'));
// signOut
const so = await c.auth.signOut();
console.log('11 signOut error:', so.error?.message ?? null);
// CORS preflight from a browser origin
const pre = await fetch(k.url + '/rest/v1/rpc/get_my_admin_role', { method: 'OPTIONS', headers: { Origin: 'http://localhost:4173', 'Access-Control-Request-Method': 'POST', 'Access-Control-Request-Headers': 'authorization,apikey,content-type' } });
console.log('12 CORS preflight', pre.status, pre.headers.get('access-control-allow-origin'));
