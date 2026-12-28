'use strict';
// Slice 1 (identity) API CONTRACT test. Real HTTP only (no pg): GoTrue phone OTP, then PostgREST RPC and table calls, exactly as the Flutter app makes them.
//   npm run test:api
// Needs the LOCAL stack running with the test OTP numbers 919999900031..35 (supabase/local/config.local.toml, started by scripts/local/dev_up.ps1).
// Keys: taken from env (FMW_API_URL, FMW_ANON_KEY, FMW_SERVICE_KEY) or from `npx supabase status -o env`. The service key is used ONLY to delete the
// throw-away test users at the start and the end (so the run can be repeated); the behaviour under test always uses the user's own access token.
// Refuses to run against anything that is not 127.0.0.1 / localhost.
const { execSync } = require('node:child_process');
const path = require('node:path');

function keys() {
  let url = process.env.FMW_API_URL, anon = process.env.FMW_ANON_KEY, svc = process.env.FMW_SERVICE_KEY;
  if (!url || !anon || !svc) {
    const env = {};
    const dockerBin = process.env.LOCALAPPDATA ? path.join(process.env.LOCALAPPDATA, 'Programs', 'DockerDesktop', 'resources', 'bin') : '';
    const out = execSync('npx supabase status -o env', { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], cwd: path.join(__dirname, '..', '..'),
      env: { ...process.env, PATH: dockerBin + path.delimiter + process.env.PATH } });
    for (const l of out.split(/\r?\n/)) { const m = l.match(/^([A-Z0-9_]+)="(.*)"$/); if (m) env[m[1]] = m[2]; }
    url = url || env.API_URL; anon = anon || env.PUBLISHABLE_KEY || env.ANON_KEY; svc = svc || env.SECRET_KEY || env.SERVICE_ROLE_KEY;
  }
  if (!/^https?:\/\/(127\.0\.0\.1|localhost)(:\d+)?$/.test(url || '')) throw new Error('refusing to run against a non-local API: ' + url);
  return { url, anon, svc };
}
const K = keys();
const OTP = '123456';
const PHONES = { seeker: '+919999900031', employer: '+919999900032', minor: '+919999900033' };

async function http(method, p, { token, body, headers } = {}) {
  const r = await fetch(K.url + p, { method, headers: { apikey: K.anon, 'content-type': 'application/json', ...(token ? { authorization: 'Bearer ' + token } : {}), ...headers },
    body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await r.text(); let json = null; try { json = text ? JSON.parse(text) : null; } catch { /* not json */ }
  return { status: r.status, body: json, text };
}
const rpc = (name, token, args) => http('POST', '/rest/v1/rpc/' + name, { token, body: args || {} });
async function signIn(phone) {
  let r = await http('POST', '/auth/v1/otp', { body: { phone } });
  // local GoTrue allows one OTP per phone per second (dev_up.ps1 patches the 60 s default in the temporary merged config only)
  for (let i = 0; i < 4 && r.status === 429; i++) { await new Promise((res) => setTimeout(res, 1200)); r = await http('POST', '/auth/v1/otp', { body: { phone } }); }
  if (r.status !== 200) throw new Error('otp request failed ' + r.status + ' ' + r.text);
  r = await http('POST', '/auth/v1/verify', { body: { type: 'sms', phone, token: OTP } });
  if (r.status !== 200) throw new Error('otp verify failed ' + r.status + ' ' + r.text);
  return { token: r.body.access_token, id: r.body.user.id, refresh: r.body.refresh_token };
}
async function deleteUser(id) {
  const r = await fetch(K.url + '/auth/v1/admin/users/' + id, { method: 'DELETE', headers: { apikey: K.svc, authorization: 'Bearer ' + K.svc } });
  return r.status;
}
// A user from a previous run is removed so every run starts from an un-onboarded account with a new id.
async function freshUser(phone) {
  let u = await signIn(phone);
  const me = await rpc('get_me', u.token);
  if (me.body && (me.body.onboarded || me.body.next_step !== 'accept_terms')) { await deleteUser(u.id); u = await signIn(phone); }
  return u;
}

let passed = 0, failed = 0; const failures = [];
function check(cond, label, detail) {
  if (cond) { passed++; console.log('  ok   ' + label); } else { failed++; failures.push(label); console.log('  FAIL ' + label + (detail !== undefined ? '\n         got: ' + JSON.stringify(detail) : '')); }
}
// PostgREST error envelope: { code: 'PT412', message: 'NEEDS_SETUP', hint: 'employer', details: null }
function isErr(r, status, message, hint) {
  return r.status === status && r.body && r.body.message === message && (hint === undefined || r.body.hint === hint);
}
const D18 = '1990-01-01';

(async () => {
  console.log('API contract test against ' + K.url);
  const created = [];
  try {
    // ---------- anonymous and config ----------
    console.log('\n[anonymous]');
    let r = await http('POST', '/rest/v1/rpc/get_me', { body: {} });
    check(r.status === 401 && r.body.code === '42501', 'get_me without a user token: 401, code 42501', r);
    r = await http('POST', '/rest/v1/rpc/get_public_config', { body: {} });
    check(r.status === 401, 'get_public_config without a user token: 401', r);

    // ---------- seeker home, then the employer space (D19) ----------
    console.log('\n[user A: seeker home space, later employer setup]');
    const A = await freshUser(PHONES.seeker); created.push(A.id);
    r = await rpc('get_public_config', A.token);
    check(r.status === 200 && r.body.versions && r.body.versions.terms_version, 'get_public_config: 200 with versions', r);
    const ver = r.body.versions;
    r = await rpc('get_me', A.token);
    check(r.status === 200 && r.body.next_step === 'accept_terms' && r.body.onboarded === false && r.body.active_mode === null &&
          r.body.terms_to_accept && r.body.terms_to_accept.terms_version === ver.terms_version, 'get_me (new user): next_step accept_terms, terms_to_accept set', r);
    check(r.body.can_use_app === true && r.body.account_status === 'active' && JSON.stringify(r.body.spaces) === '{"seeker":false,"employer":false}', 'get_me (new user): active, no spaces', r.body);
    r = await rpc('set_active_mode', A.token, { p_mode: 'seeker' });
    check(isErr(r, 412, 'ONBOARDING_REQUIRED') && r.body.code === 'PT412', 'set_active_mode before onboarding: HTTP 412 ONBOARDING_REQUIRED', r);
    r = await rpc('setup_space', A.token, { p_mode: 'employer', p_details: { business_name: 'Shop One', business_type: 'shop', lat: 9.595, lng: 76.53 } });
    check(isErr(r, 412, 'ONBOARDING_REQUIRED'), 'setup_space before onboarding: HTTP 412 ONBOARDING_REQUIRED', r);
    r = await rpc('complete_onboarding', A.token, { p_mode: 'seeker', p_display_name: 'Anu Test', p_dob: D18, p_area_id: null, p_lat: 9.5916, p_lng: 76.5222 });
    check(isErr(r, 412, 'CONSENT_REQUIRED'), 'complete_onboarding before the terms: HTTP 412 CONSENT_REQUIRED', r);
    r = await rpc('accept_terms', A.token, { p_terms_version: '0.0', p_privacy_version: ver.privacy_version, p_age_confirmed: true });
    check(isErr(r, 409, 'VERSION_MISMATCH'), 'accept_terms with an old version: HTTP 409 VERSION_MISMATCH', r);
    r = await rpc('accept_terms', A.token, { p_terms_version: ver.terms_version, p_privacy_version: ver.privacy_version, p_age_confirmed: false });
    check(isErr(r, 422, 'AGE_DECLARATION_REQUIRED'), 'accept_terms without the 18+ box: HTTP 422 AGE_DECLARATION_REQUIRED', r);
    r = await rpc('accept_terms', A.token, { p_terms_version: ver.terms_version, p_privacy_version: ver.privacy_version, p_age_confirmed: true, p_locale: 'en' });
    check(r.status === 200 && r.body.ok === true, 'accept_terms: 200 {ok:true}', r);
    r = await rpc('get_me', A.token);
    check(r.body.next_step === 'complete_onboarding' && r.body.terms_to_accept === null, 'get_me after the terms: next_step complete_onboarding', r.body);
    r = await rpc('complete_onboarding', A.token, { p_mode: 'seeker', p_display_name: 'Call 98765 43210', p_dob: D18, p_area_id: null, p_lat: 9.5916, p_lng: 76.5222 });
    check(r.status === 200 && r.body.ok === false && r.body.code === 'TEXT_REJECTED', 'complete_onboarding with a phone number in the name: HTTP 200 {ok:false, code:TEXT_REJECTED}', r);
    r = await rpc('complete_onboarding', A.token, { p_mode: 'seeker', p_display_name: 'Anu Test', p_dob: D18, p_area_id: null, p_lat: 28.6, p_lng: 77.2 });
    check(isErr(r, 422, 'OUTSIDE_PILOT_AREA'), 'complete_onboarding outside the pilot area: HTTP 422 OUTSIDE_PILOT_AREA', r);
    r = await rpc('complete_onboarding', A.token, { p_mode: 'admin', p_display_name: 'Anu Test', p_dob: D18, p_area_id: null, p_lat: 9.5, p_lng: 76.5 });
    check(r.status === 400 && r.body.code === '22P02', 'complete_onboarding with an unknown mode: HTTP 400 (invalid enum, client bug)', r);
    r = await rpc('complete_onboarding', A.token, { p_mode: 'seeker', p_display_name: 'Anu Test', p_dob: D18, p_area_id: null, p_lat: 9.5916, p_lng: 76.5222, p_skills: ['catering_waiter', 'kitchen_helper'], p_radius_km: 12 });
    check(r.status === 200 && r.body.ok === true && r.body.mode === 'seeker' && r.body.has_seeker_profile === true && r.body.has_employer_profile === false, 'complete_onboarding (seeker home): 200 {ok:true, mode:seeker, has_seeker_profile:true, has_employer_profile:false}', r);
    r = await rpc('complete_onboarding', A.token, { p_mode: 'seeker', p_display_name: 'Anu Test', p_dob: D18, p_area_id: null, p_lat: 9.5916, p_lng: 76.5222 });
    check(isErr(r, 409, 'ALREADY_ONBOARDED'), 'complete_onboarding twice: HTTP 409 ALREADY_ONBOARDED', r);
    r = await rpc('get_me', A.token);
    const me = r.body;
    check(me.onboarded === true && me.active_mode === 'seeker' && me.next_step === 'home' && me.display_name === 'Anu Test', 'get_me: onboarded, active_mode seeker, next_step home', me);
    check(JSON.stringify(me.spaces) === '{"seeker":true,"employer":false}' && me.employer === null && JSON.stringify(me.seeker.skills) === '["catering_waiter","kitchen_helper"]' && me.seeker.radius_km === 12, 'get_me: seeker space with skills and radius, no employer space', me);
    check(!('date_of_birth' in me) && !('phone' in me) && !('lat' in me) && !JSON.stringify(me).includes(D18), 'get_me: no date of birth, phone or coordinates', me);
    r = await rpc('set_active_mode', A.token, { p_mode: 'employer' });
    check(isErr(r, 412, 'NEEDS_SETUP', 'employer') && r.body.code === 'PT412', 'set_active_mode(employer) without an employer space: HTTP 412 NEEDS_SETUP, hint employer', r);
    r = await rpc('get_me', A.token);
    check(r.body.active_mode === 'seeker', 'a refused switch leaves the active mode unchanged', r.body);
    r = await rpc('setup_space', A.token, { p_mode: 'employer', p_details: { date_of_birth: '1985-05-05', business_name: 'Shop One', business_type: 'shop', lat: 9.595, lng: 76.53 } });
    check(isErr(r, 422, 'UNKNOWN_FIELD', 'date_of_birth'), 'setup_space with a date_of_birth key: HTTP 422 UNKNOWN_FIELD (DOB is never asked again)', r);
    r = await rpc('setup_space', A.token, { p_mode: 'employer', p_details: { business_type: 'shop', lat: 9.595, lng: 76.53 } });
    check(isErr(r, 422, 'INVALID_NAME'), 'setup_space without a business name: HTTP 422 INVALID_NAME', r);
    r = await rpc('setup_space', A.token, { p_mode: 'employer', p_details: { business_name: 'Shop One', business_type: 'bogus', lat: 9.595, lng: 76.53 } });
    check(isErr(r, 422, 'INVALID_BUSINESS_TYPE'), 'setup_space with a bad business type: HTTP 422 INVALID_BUSINESS_TYPE', r);
    r = await rpc('setup_space', A.token, { p_mode: 'employer', p_details: { business_name: 'Shop One', business_type: 'shop' } });
    check(isErr(r, 422, 'INVALID_LOCATION'), 'setup_space without the location pin: HTTP 422 INVALID_LOCATION', r);
    r = await rpc('setup_space', A.token, { p_mode: 'employer', p_details: { business_name: 'Shop One', business_type: 'shop', lat: 28.6, lng: 77.2 } });
    check(isErr(r, 422, 'OUTSIDE_PILOT_AREA'), 'setup_space outside the pilot area: HTTP 422 OUTSIDE_PILOT_AREA', r);
    r = await rpc('setup_space', A.token, { p_mode: 'employer', p_details: { business_name: 'Call 98765 43210', business_type: 'shop', lat: 9.595, lng: 76.53 } });
    check(r.status === 200 && r.body.ok === false && r.body.code === 'TEXT_REJECTED', 'setup_space with a phone number in the business name: HTTP 200 {ok:false, code:TEXT_REJECTED}', r);
    r = await rpc('setup_space', A.token, { p_mode: 'employer', p_details: { business_name: 'Shop One', business_type: 'shop', address_text: 'see www.example.com', lat: 9.595, lng: 76.53 } });
    check(r.status === 200 && r.body.ok === false && r.body.code === 'TEXT_REJECTED', 'setup_space with a link in the address: HTTP 200 {ok:false, code:TEXT_REJECTED}', r);
    r = await rpc('get_me', A.token);
    check(r.body.spaces.employer === false && r.body.active_mode === 'seeker', 'rejected setups leave no employer space and keep the seeker space active', r.body);
    r = await rpc('setup_space', A.token, { p_mode: 'employer', p_details: { business_name: 'Shop One', business_type: 'shop', address_text: 'Market Road', lat: 9.595, lng: 76.53 } });
    check(r.status === 200 && r.body.ok === true && r.body.mode === 'employer' && r.body.has_employer_profile === true && r.body.has_seeker_profile === true, 'setup_space(employer): 200 {ok:true, mode:employer, has_employer_profile:true, has_seeker_profile:true}', r);
    r = await rpc('setup_space', A.token, { p_mode: 'employer', p_details: { business_name: 'Shop Two', business_type: 'shop', lat: 9.595, lng: 76.53 } });
    check(isErr(r, 409, 'ALREADY_SET_UP', 'employer'), 'setup_space twice: HTTP 409 ALREADY_SET_UP, hint employer', r);
    r = await rpc('get_me', A.token);
    check(r.body.active_mode === 'employer' && JSON.stringify(r.body.spaces) === '{"seeker":true,"employer":true}' && r.body.employer.business_name === 'Shop One' &&
          r.body.employer.location_exposure === 'approx' && r.body.employer.display_label === 'Shop One' && r.body.employer.verification_level === 'phone', 'get_me: both spaces, employer active, employer summary (C10: an unverified business is published approximate)', r.body);
    r = await rpc('set_active_mode', A.token, { p_mode: 'seeker' });
    check(r.status === 200 && r.body.ok === true && r.body.mode === 'seeker' && r.body.has_employer_profile === true && r.body.has_seeker_profile === true, 'set_active_mode(seeker): instant, 200 {ok:true, mode, has_*_profile}', r);
    r = await rpc('update_profile', A.token, { p_display_name: 'Anu K Test' });
    check(r.status === 200 && r.body.ok === true, 'update_profile: 200 {ok:true}', r);
    r = await rpc('update_profile', A.token, { p_display_name: 'wa.me/919876543210' });
    check(r.status === 200 && r.body.ok === false && r.body.code === 'TEXT_REJECTED', 'update_profile with a link: HTTP 200 {ok:false, code:TEXT_REJECTED}', r);
    r = await rpc('update_profile', A.token, { p_display_name: '   ' });
    check(isErr(r, 422, 'INVALID_NAME'), 'update_profile with a blank name: HTTP 422 INVALID_NAME', r);
    r = await rpc('upsert_seeker_profile', A.token, { p_skills: ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j', 'k', 'l', 'm'], p_languages: [], p_bio: null, p_home_area_id: null, p_radius_km: 10 });
    check(isErr(r, 422, 'INVALID_SKILLS'), 'upsert_seeker_profile with 13 skills: HTTP 422 INVALID_SKILLS', r);
    r = await rpc('upsert_seeker_profile', A.token, { p_skills: ['catering_waiter'], p_languages: ['malayalam'], p_bio: null, p_home_area_id: null, p_radius_km: 99 });
    check(isErr(r, 422, 'INVALID_RADIUS'), 'upsert_seeker_profile with radius 99: HTTP 422 INVALID_RADIUS', r);
    r = await rpc('upsert_seeker_profile', A.token, { p_skills: ['catering_waiter'], p_languages: ['malayalam'], p_bio: 'Experienced', p_home_area_id: null, p_radius_km: 9 });
    check(r.status === 200 && r.body.ok === true, 'upsert_seeker_profile (edit): 200 {ok:true}', r);
    r = await rpc('apply_to_job', A.token, { p_job_id: '00000000-0000-4000-8000-00000000dead' });
    check(isErr(r, 404, 'JOB_NOT_FOUND'), 'apply_to_job on an unknown job: HTTP 404 JOB_NOT_FOUND', r);

    // ---------- table access is read-only ----------
    console.log('\n[direct table access]');
    r = await http('GET', '/rest/v1/profiles?select=id,display_name,active_mode,account_status,onboarded_at', { token: A.token });
    check(r.status === 200 && Array.isArray(r.body) && r.body.length === 1 && r.body[0].id === A.id, 'GET /profiles returns only the own row', r);
    r = await http('PATCH', '/rest/v1/profiles?id=eq.' + A.id, { token: A.token, body: { active_mode: 'employer' } });
    check(r.status === 403 && r.body.code === '42501', 'PATCH /profiles (active_mode): 403 42501 (RPC-only writes)', r);
    r = await http('PATCH', '/rest/v1/employer_profiles?user_id=eq.' + A.id, { token: A.token, body: { verification_level: 'verified' } });
    check(r.status === 403 && r.body.code === '42501', 'PATCH /employer_profiles (verification_level): 403 42501', r);
    r = await http('POST', '/rest/v1/seeker_profiles', { token: A.token, body: { user_id: A.id, skills: [] } });
    check(r.status === 403 && r.body.code === '42501', 'POST /seeker_profiles: 403 42501', r);
    r = await http('GET', '/rest/v1/employer_profiles?select=business_name', { token: A.token });
    check(r.status === 403 && r.body.code === '42501', 'C10: GET /employer_profiles?select=business_name: 403 42501 (only display_label is readable)', r);
    r = await http('GET', '/rest/v1/employer_profiles?select=user_id,display_label', { token: A.token });
    const jobsOpen = await http('GET', '/rest/v1/jobs?select=employer_id&status=in.(open,filled)', { token: A.token });
    const withJob = new Set((jobsOpen.body || []).map((x) => x.employer_id));
    check(r.status === 200 && Array.isArray(r.body) && r.body.some((x) => x.user_id === A.id && x.display_label === 'Shop One') && r.body.every((x) => x.user_id === A.id || withJob.has(x.user_id)),
          'C10/C11: GET /employer_profiles returns the own row (label) and only employers that have an open job: no browsing', r.body);
    r = await http('GET', '/rest/v1/saved_searches?select=id', { token: A.token });
    check(r.status === 404, 'C12: saved_searches no longer exists over the API (status ' + r.status + ')', r);
    r = await rpc('upsert_seeker_profile', A.token, { p_skills: ['not_a_category'], p_languages: [], p_bio: null, p_home_area_id: null, p_radius_km: 10 });
    check(isErr(r, 422, 'INVALID_SKILLS'), 'C5: upsert_seeker_profile with a free-text skill: HTTP 422 INVALID_SKILLS', r);
    r = await rpc('upsert_seeker_profile', A.token, { p_skills: ['cleaning'], p_languages: ['klingon'], p_bio: null, p_home_area_id: null, p_radius_km: 10 });
    check(isErr(r, 422, 'INVALID_LANGUAGES'), 'C5: a language outside the fixed list: HTTP 422 INVALID_LANGUAGES', r);
    r = await rpc('get_public_config', A.token);
    check(r.status === 200 && Array.isArray(r.body.languages) && r.body.languages.includes('malayalam') && r.body.languages.includes('hindi'), 'C5: get_public_config carries the fixed language list', r.body);
    r = await rpc('get_me', A.token);
    check(r.body.seeker && !('bio' in r.body.seeker), 'C5: get_me has no bio', r.body);
    r = await http('GET', '/rest/v1/profile_private?select=date_of_birth', { token: A.token });
    check(r.status === 404 || r.status === 403 || r.status === 401, 'profile_private is not exposed over the API (status ' + r.status + ')', r);
    r = await rpc('get_me', A.token);
    check(r.body.active_mode === 'seeker', 'after the refused writes the state is unchanged', r.body);

    // ---------- login by an existing user returns the last active space ----------
    console.log('\n[login again]');
    r = await rpc('set_active_mode', A.token, { p_mode: 'employer' });
    check(r.status === 200 && r.body.mode === 'employer', 'switch to employer before logging out', r);
    const A2 = await signIn(PHONES.seeker);
    check(A2.id === A.id, 'a second OTP login is the same user id', { first: A.id, second: A2.id });
    r = await rpc('get_me', A2.token);
    check(r.body.active_mode === 'employer' && r.body.next_step === 'home' && r.body.onboarded === true, 'get_me after login: last active space (employer), next_step home', r.body);
    r = await http('POST', '/auth/v1/token?grant_type=refresh_token', { body: { refresh_token: A2.refresh } });
    check(r.status === 200 && r.body.access_token, 'refresh token exchange works', r);

    // L-5: a stolen session must not be able to add a password to a phone-only account (a way back in without the SMS)
    r = await http('PUT', '/auth/v1/user', { token: A2.token, body: { password: 'Stolen-session-pass-1!' } });
    check(r.status >= 400, 'L-5: a phone-only account cannot add a password through the Auth API', { status: r.status });
    r = await http('POST', '/auth/v1/token?grant_type=password', { body: { phone: PHONES.seeker, password: 'Stolen-session-pass-1!' } });
    check(r.status === 400 || r.status === 401 || r.status === 422, 'L-5: and no password sign-in works afterwards', { status: r.status });

    // ---------- employer home space ----------
    console.log('\n[user B: employer home space, later seeker setup]');
    const B = await freshUser(PHONES.employer); created.push(B.id);
    await rpc('accept_terms', B.token, { p_terms_version: ver.terms_version, p_privacy_version: ver.privacy_version, p_age_confirmed: true });
    r = await rpc('complete_onboarding', B.token, { p_mode: 'employer', p_display_name: 'Ravi Kumar', p_dob: '1985-03-04', p_area_id: null, p_lat: 9.595, p_lng: 76.53 });
    check(isErr(r, 422, 'INVALID_NAME'), 'employer home onboarding without a business name: HTTP 422 INVALID_NAME', r);
    r = await rpc('complete_onboarding', B.token, { p_mode: 'employer', p_display_name: 'Ravi Kumar', p_dob: '1985-03-04', p_area_id: null, p_lat: null, p_lng: null, p_business_name: 'Kumar Caterers', p_business_type: 'caterer' });
    check(isErr(r, 422, 'INVALID_LOCATION'), 'employer home onboarding without a pin: HTTP 422 INVALID_LOCATION', r);
    r = await rpc('complete_onboarding', B.token, { p_mode: 'employer', p_display_name: 'Ravi Kumar', p_dob: '1985-03-04', p_area_id: null, p_lat: 9.595, p_lng: 76.53, p_business_name: 'Kumar Caterers', p_business_type: 'caterer', p_address_text: 'Bus stand road' });
    check(r.status === 200 && r.body.ok === true && r.body.mode === 'employer' && r.body.has_employer_profile === true && r.body.has_seeker_profile === false, 'complete_onboarding (employer home): 200 {ok:true, mode:employer, has_employer_profile:true, has_seeker_profile:false}', r);
    r = await rpc('get_me', B.token);
    check(r.body.active_mode === 'employer' && JSON.stringify(r.body.spaces) === '{"seeker":false,"employer":true}' && r.body.seeker === null && r.body.employer.business_type === 'caterer', 'get_me: only the employer space exists', r.body);
    r = await rpc('set_active_mode', B.token, { p_mode: 'seeker' });
    check(isErr(r, 412, 'NEEDS_SETUP', 'seeker'), 'set_active_mode(seeker) without a seeker space: HTTP 412 NEEDS_SETUP, hint seeker', r);
    r = await rpc('apply_to_job', B.token, { p_job_id: '00000000-0000-4000-8000-00000000dead' });
    check(isErr(r, 412, 'SEEKER_PROFILE_REQUIRED'), 'apply_to_job without a seeker space: HTTP 412 SEEKER_PROFILE_REQUIRED', r);
    r = await rpc('setup_space', B.token, { p_mode: 'seeker', p_details: { skills: [], radius_km: 10 } });
    check(isErr(r, 422, 'INVALID_SKILLS'), 'setup_space(seeker) without skills: HTTP 422 INVALID_SKILLS', r);
    r = await rpc('setup_space', B.token, { p_mode: 'seeker', p_details: { skills: ['catering_waiter'], radius_km: 99 } });
    check(isErr(r, 422, 'INVALID_RADIUS'), 'setup_space(seeker) with radius 99: HTTP 422 INVALID_RADIUS', r);
    r = await rpc('setup_space', B.token, { p_mode: 'seeker', p_details: { skills: ['catering_waiter', 'delivery'], radius_km: 8, lat: 9.5916, lng: 76.5222 } });
    check(r.status === 200 && r.body.ok === true && r.body.mode === 'seeker' && r.body.has_seeker_profile === true && r.body.has_employer_profile === true, 'setup_space(seeker): 200 {ok:true, mode:seeker, both has_*:true}', r);
    r = await rpc('get_me', B.token);
    check(r.body.active_mode === 'seeker' && JSON.stringify(r.body.seeker.skills) === '["catering_waiter","delivery"]' && r.body.seeker.radius_km === 8, 'get_me: seeker summary after setup', r.body);

    // ---------- age gate ----------
    console.log('\n[user C: under 18]');
    const C = await freshUser(PHONES.minor); created.push(C.id);
    await rpc('accept_terms', C.token, { p_terms_version: ver.terms_version, p_privacy_version: ver.privacy_version, p_age_confirmed: true });
    const today = new Date(); const minor = new Date(Date.UTC(today.getUTCFullYear() - 17, today.getUTCMonth(), Math.min(today.getUTCDate(), 28))).toISOString().slice(0, 10);
    r = await rpc('complete_onboarding', C.token, { p_mode: 'seeker', p_display_name: 'Young Person', p_dob: minor, p_area_id: null, p_lat: 9.59, p_lng: 76.52 });
    check(r.status === 200 && r.body.ok === false && r.body.code === 'AGE_NOT_ELIGIBLE', 'under 18: HTTP 200 {ok:false, code:AGE_NOT_ELIGIBLE} (returned, not raised)', r);
    r = await rpc('complete_onboarding', C.token, { p_mode: 'seeker', p_display_name: 'Young Person', p_dob: D18, p_area_id: null, p_lat: 9.59, p_lng: 76.52 });
    check(r.status === 200 && r.body.code === 'AGE_NOT_ELIGIBLE', 'an adult date of birth right after is still refused (cooldown)', r);
    r = await rpc('get_me', C.token);
    check(r.body.next_step === 'age_blocked' && r.body.onboarded === false, 'get_me: next_step age_blocked', r.body);
    r = await rpc('set_active_mode', C.token, { p_mode: 'seeker' });
    check(isErr(r, 412, 'ONBOARDING_REQUIRED'), 'the refused user still cannot use other RPCs: HTTP 412 ONBOARDING_REQUIRED', r);
  } catch (e) {
    failed++; failures.push('unexpected error: ' + e.message); console.log('  FAIL unexpected error: ' + (e.stack || e));
  } finally {
    for (const id of created) { try { await deleteUser(id); } catch { /* best effort */ } }
  }
  console.log(`\n${passed} passed, ${failed} failed`);
  if (failed) { console.log('Failures:\n - ' + failures.join('\n - ')); process.exit(1); }
  console.log('RESULT PASS');
})();
