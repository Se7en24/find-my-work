'use strict';
// Slice 5b-1 API CONTRACT test over real HTTP: devices, the Alerts centre, and the push-dispatcher Edge Function against the pretend FCM server
// (scripts/local/fake_fcm.js in a throw-away container). No Firebase, no real push, no real key (the signing key is made in memory for each run).
//   node tests/api/slice5b_push.test.js   (part of npm run test:api)
// Needs the LOCAL stack running (refuses anything else) and docker. Test rows are removed at the start and the end.
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const { psql, rpc, http, newUser, onboard, removeUsers, assertLocal, K } = require('../../scripts/local/lib/local_tools.js');
const { setGate } = require('./lib/gate.js');
const { makeScanner } = require('./lib/leak_scan.js');
const { startFake, startFunction, FN_URL } = require('./lib/push_stack.js');

const PH = { E: '919999906601', W1: '919999906602', W2: '919999906603', W3: '919999906604', W4: '919999906605' };
const SENT_ADDR = 'ZZ-SENTINEL-ADDR-5B';
const H = 3600e3, D = 24 * H;
const iso = (ms) => new Date(Date.now() + ms).toISOString();
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let passed = 0, failed = 0; const failures = [];
function check(cond, label, detail) {
  if (cond) { passed++; console.log('  ok   ' + label); } else { failed++; failures.push(label); console.log('  FAIL ' + label + (detail !== undefined ? '\n         got: ' + JSON.stringify(detail) : '')); }
}
const isErr = (r, status, message, hint) => r.status === status && r.body && r.body.message === message && (hint === undefined || r.body.hint === hint);
const keysOf = (o) => Object.keys(o || {}).sort().join();
const job = (over) => ({ title: 'Shop helper', description: 'Help in the shop.', category_slug: 'shop_assistant', pay_type: 'per_day', pay_min_inr: 800,
  start_at: iso(3 * D), end_at: iso(3 * D + 8 * H), site_kind: 'business_premises', needed_count: 2, backup_count: 1, use_profile_place: true, ...over });
const post = (u, over) => rpc('post_job', u.token, { p_job: job(over), p_client_request_id: crypto.randomUUID() });
const oldIds = () => { const o = psql(`select id from auth.users where phone = any(array[${Object.values(PH).map((p) => `'${p}'`).join(',')}])`).trim(); return o ? o.split(/\r?\n/) : []; };
const rowOf = (id) => psql(`select push || '|' || push_attempts || '|' || coalesce(push_error_code, '-') || '|' || (push_next_at > now())::text from public.notifications where id = '${id}'`).trim();
const lastNote = (user, type) => psql(`select id from public.notifications where user_id = '${user}' and type = '${type}' order by created_at desc, id desc limit 1`).trim();
const pastDue = (id) => psql(`update public.notifications set push_next_at = now() - interval '1 second' where id = '${id}'`);
const scan = makeScanner();

(async () => {
  assertLocal();
  console.log('API contract test (slice 5b-1: devices, Alerts centre, push dispatcher)');
  setGate(psql, false);
  await removeUsers(oldIds());
  const created = []; let fake = null, fn = null;
  const KEY = 'local-push-key-' + crypto.randomBytes(12).toString('hex');
  try {
    const E = await newUser(PH.E), W1 = await newUser(PH.W1), W2 = await newUser(PH.W2), W3 = await newUser(PH.W3), W4 = await newUser(PH.W4);
    created.push(E.id, W1.id, W2.id, W3.id, W4.id);
    await onboard(E, 'E', { type: 'shop', name: 'Push Shop', address: SENT_ADDR, lat: 9.595, lng: 76.53 });
    psql(`select app_private.set_employer_verified('${E.id}', false, null)`);
    for (const [w, l] of [[W1, 'W1'], [W2, 'W2'], [W3, 'W3'], [W4, 'W4']]) await onboard(w, l, { areaId: 1 });
    [['E', E.phone], ['W1', W1.phone], ['W2', W2.phone], ['W3', W3.phone], ['W4', W4.phone]].forEach(([l, p]) => scan.addSentinel('phone ' + l, p));
    scan.addSentinel('phone local form', '9999906601'); scan.addSentinel('address', SENT_ADDR);
    const S = async (label, r) => { scan.scan(label, r.text); return r; };
    psql(`delete from app_private.device_tokens where user_id in (${[E, W1, W2, W3, W4].map((u) => `'${u.id}'`).join(',')})`);

    console.log('\n[devices over HTTP]');
    let r = await S('register', await rpc('register_device', W1.token, { p_token: 'tokenW1-PHONE-0001', p_platform: 'android', p_app_version: '0.9.0' }));
    check(r.status === 200 && keysOf(r.body) === 'ok,show_details' && r.body.ok === true && r.body.show_details === true && !r.text.includes('tokenW1'), 'register_device: answer holds no token', r.body);
    r = await rpc('register_device', W1.token, { p_token: 'bad token!', p_platform: 'android' });
    check(isErr(r, 422, 'INVALID_TOKEN') && !r.text.includes('bad token'), 'a bad token: 422 INVALID_TOKEN, not echoed', r);
    r = await rpc('register_device', W1.token, { p_token: 'tokenW1-PHONE-0002', p_platform: 'windows' });
    check(isErr(r, 422, 'INVALID_PLATFORM'), 'a bad platform: 422', r);
    r = await rpc('register_device', null, { p_token: 'tokenANON-00000001', p_platform: 'android' });
    check(r.status === 401 || r.status === 403, 'no sign-in: refused', r.status);
    r = await http('GET', '/rest/v1/device_tokens?select=*', { token: W1.token });
    check(r.status === 404 || r.status === 401 || r.status === 403, 'the token table is not reachable through the API', r.status);
    // E and W2..W4 phones
    await rpc('register_device', E.token, { p_token: 'tokenE-PHONE-00001', p_platform: 'android' });
    await rpc('register_device', W2.token, { p_token: 'tokenW2-PHONE-0001', p_platform: 'android' });
    await rpc('register_device', W3.token, { p_token: 'tokenW3-PHONE-0001', p_platform: 'android', p_show_details: false });

    console.log('\n[the function: three rejections]');
    fake = await startFake();
    fn = await startFunction({ key: KEY });
    let c = await fn.call({});
    check(c.status === 401 && c.text === '', 'no secret: 401, empty body', c);
    c = await fn.call({ authorization: 'Bearer wrong-' + KEY });
    check(c.status === 401 && c.text === '', 'wrong secret: 401, empty body', c);
    c = await fn.call({ authorization: 'Bearer ' + K.anon, apikey: K.anon });
    check(c.status === 401 && c.text === '', 'the anon key: 401, empty body', c);
    c = await fn.call({ authorization: 'Bearer ' + W1.token });
    check(c.status === 401 && c.text === '', 'a signed-in user token: 401, empty body', c);
    c = await fn.call({ authorization: 'Bearer' });
    check(c.status === 401, 'an empty bearer: 401', c);
    const getR = await fetch(FN_URL, { method: 'GET', headers: { authorization: 'Bearer ' + KEY } });
    check(getR.status === 405, 'the right secret with GET: 405', getR.status);
    const src = fs.readFileSync(path.join(__dirname, '..', '..', 'supabase', 'functions', 'push-dispatcher', 'index.ts'), 'utf8');
    check(/LOCAL && Deno\.env\.get\("FCM_API_BASE"\)/.test(src) && /LOCAL && Deno\.env\.get\("FCM_TOKEN_URL"\)/.test(src) && /FMW_ENV"\) === "local"/.test(src), 'the FCM address overrides are honoured only when FMW_ENV=local (source check)');
    check(/constant|digest\("SHA-256"/.test(src) && !/===\s*expected|expected\s*===/.test(src), 'the secret is compared through a hash, never with ===');

    console.log('\n[events become messages]');
    await fake.reset();
    r = await post(E); const jobId = r.body && r.body.job_id;
    check(r.status === 200 && jobId, 'fixture: a job is posted', r);
    const t0 = Date.now();
    r = await rpc('apply_to_job', W1.token, { p_job_id: jobId }); const a1 = r.body.application_id;
    c = await fn.call({ authorization: 'Bearer ' + KEY });
    const body0 = c.status === 200 ? JSON.parse(c.text) : {};
    check(c.status === 200 && keysOf(body0) === 'claimed,dropped,failed,retry,sent,skipped' && body0.sent >= 1, 'a call with the right secret sends what is pending', c);
    let sent = await fake.sent();
    const toE = sent.filter((m) => m.token === 'tokenE-PHONE-00001');
    check(toE.length === 1 && Date.now() - t0 < 15000, 'the employer phone received exactly one message, ' + (Date.now() - t0) + ' ms after the event (one function call)', sent.length);
    const m1 = toE[0] && toE[0].message;
    check(m1 && m1.notification.title === 'New applicant' && /^Shop helper, [A-Z][a-z]{2} [0-9]{1,2}(:[0-9]{2})? (AM|PM)\. Tap to review\.$/.test(m1.notification.body), 'title and body are the approved text', m1 && m1.notification);
    check(m1 && m1.android.notification.channel_id === 'hiring' && m1.android.notification.visibility === 'PRIVATE' && m1.android.priority === 'HIGH', 'channel hiring, lock screen PRIVATE, high priority', m1 && m1.android);
    check(m1 && keysOf(m1.data) === 'job_id,notification_id,type' && m1.data.job_id === jobId && m1.data.type === 'application_received', 'the data part is the type and opaque ids only', m1 && m1.data);
    check(JSON.stringify(sent).split(SENT_ADDR).length === 1 && !JSON.stringify(sent).includes(PH.W1) && !JSON.stringify(sent).includes(PH.E), 'no phone and no address anywhere in what was sent');
    const oauth = await fake.oauth();
    check(oauth.length >= 1 && oauth[0].parts === 3 && oauth[0].grant_type === 'urn:ietf:params:oauth:grant-type:jwt-bearer', 'the function asked for a token with a three-part JWT assertion');
    const [hd, bd, sg] = oauth[0].assertion.split('.');
    const okSig = crypto.verify('RSA-SHA256', Buffer.from(hd + '.' + bd), fn.publicKey, Buffer.from(sg.replace(/-/g, '+').replace(/_/g, '/'), 'base64'));
    check(okSig && JSON.parse(Buffer.from(bd, 'base64url').toString()).scope === 'https://www.googleapis.com/auth/firebase.messaging', 'the assertion is really signed (RS256) for the firebase.messaging scope');
    check(sent.every((m) => m.auth_ok), 'every send carried the access token');
    const noteE = lastNote(E.id, 'application_received');
    check(rowOf(noteE).startsWith('sent|'), 'the row is marked sent', rowOf(noteE));
    c = await fn.call({ authorization: 'Bearer ' + KEY });
    check(JSON.parse(c.text).claimed === 0 && (await fake.sent()).length === sent.length, 'a second call finds nothing and sends nothing (no duplicate)');

    console.log('\n[accept, then the same phone for another person]');
    await fake.reset();
    r = await rpc('decide_application', E.token, { p_application_id: a1, p_decision: 'accept' });
    check(r.status === 200 && r.body.outcome === 'confirmed', 'fixture: W1 accepted', r);
    await fn.call({ authorization: 'Bearer ' + KEY });
    sent = await fake.sent();
    const toW1 = sent.filter((m) => m.token === 'tokenW1-PHONE-0001');
    check(toW1.length === 1 && toW1[0].message.notification.title === 'You are confirmed', 'W1 is told "You are confirmed"', toW1.map((m) => m.message.notification));
    // W2 takes over W1's phone
    await fake.reset();
    r = await rpc('register_device', W2.token, { p_token: 'tokenW1-PHONE-0001', p_platform: 'android' });
    check(r.status === 200, 'W2 registers W1\'s phone', r);
    r = await rpc('apply_to_job', W2.token, { p_job_id: jobId }); const a2 = r.body.application_id;
    r = await rpc('decide_application', E.token, { p_application_id: a2, p_decision: 'accept' });
    r = await rpc('decide_application', E.token, { p_application_id: a1, p_decision: 'reject' }).catch(() => ({}));
    await fn.call({ authorization: 'Bearer ' + KEY });
    sent = await fake.sent();
    const onShared = sent.filter((m) => m.token === 'tokenW1-PHONE-0001').map((m) => m.message.notification.title);
    check(onShared.includes('You are confirmed'), 'the shared phone now gets W2\'s message', onShared);
    check(psql(`select count(*) from app_private.device_tokens where token = 'tokenW1-PHONE-0001' and user_id = '${W2.id}'`).trim() === '1', 'the phone belongs to W2');
    r = await rpc('unregister_device', W1.token, { p_token: 'tokenW1-PHONE-0001' });
    check(r.status === 200 && r.body.removed === false && psql(`select count(*) from app_private.device_tokens where token = 'tokenW1-PHONE-0001'`).trim() === '1', 'W1 signing out later cannot remove the new owner\'s token', r.body);

    console.log('\n[retry, drop, hide details, timeout]');
    psql("delete from app_private.device_tokens where token = 'tokenW1-PHONE-0001'");        // W2 keeps one phone, so a failure on it is the whole delivery
    // forced 500: pending with a short code and a later time, then sent
    await fake.reset(); await fake.behave('tokenW2-PHONE-0001', '500', 1);
    r = await rpc('apply_to_job', W3.token, { p_job_id: jobId });
    await rpc('register_device', W4.token, { p_token: 'tokenW4-PHONE-0001', p_platform: 'android' });
    r = await rpc('decide_application', E.token, { p_application_id: r.body.application_id, p_decision: 'accept' });       // W3: backup or confirmed; a push to W3 (hide details on)
    await fn.call({ authorization: 'Bearer ' + KEY });
    sent = await fake.sent();
    const w3msg = sent.find((m) => m.token === 'tokenW3-PHONE-0001');
    check(w3msg && w3msg.message.notification.title === 'Find My Work' && w3msg.message.notification.body === 'You have a new alert.', 'a phone with "show details" off gets only the generic line', w3msg && w3msg.message.notification);
    // an event for W2 whose phone answers 500 once
    await fake.reset(); await fake.behave('tokenW2-PHONE-0001', '500', 1);
    r = await rpc('withdraw_application', W2.token, { p_application_id: a2 });
    check(r.status === 200, 'fixture: W2 withdraws (E gets a message; W2 is not messaged)', r);
    // use a worker event that reaches W2: W2 applies to a second job and is accepted
    const j2 = (await post(E, { title: 'Second shop helper' })).body.job_id;
    r = await rpc('apply_to_job', W2.token, { p_job_id: j2 }); const a2b = r.body.application_id;
    await fn.call({ authorization: 'Bearer ' + KEY }); await fake.reset(); await fake.behave('tokenW2-PHONE-0001', '500', 1);
    await rpc('decide_application', E.token, { p_application_id: a2b, p_decision: 'accept' });
    const noteW2 = lastNote(W2.id, 'application_accepted');
    c = await fn.call({ authorization: 'Bearer ' + KEY });
    check(JSON.parse(c.text).retry === 1 && rowOf(noteW2).startsWith('pending|1|fcm_500|true'), 'a 500 from FCM: the row stays pending, attempt 1, code fcm_500, next try later', rowOf(noteW2));
    c = await fn.call({ authorization: 'Bearer ' + KEY });
    check(JSON.parse(c.text).claimed === 0, 'it is not tried again before its time');
    pastDue(noteW2);
    c = await fn.call({ authorization: 'Bearer ' + KEY });
    check(JSON.parse(c.text).sent === 1 && rowOf(noteW2).startsWith('sent|2|'), 'after its time it is sent (attempt 2)', rowOf(noteW2));
    check((await fake.sent()).filter((m) => m.token === 'tokenW2-PHONE-0001').length === 2, 'FCM saw it twice');
    // 404 UNREGISTERED: the token goes away
    await fake.reset(); await fake.behave('tokenW2-PHONE-0001', 'unregistered');
    const j3 = (await post(E, { title: 'Third shop helper' })).body.job_id;
    r = await rpc('apply_to_job', W2.token, { p_job_id: j3 });
    await rpc('decide_application', E.token, { p_application_id: r.body.application_id, p_decision: 'reject' });
    const noteRej = lastNote(W2.id, 'application_rejected');
    c = await fn.call({ authorization: 'Bearer ' + KEY });
    check(JSON.parse(c.text).dropped === 1 && psql(`select count(*) from app_private.device_tokens where token = 'tokenW2-PHONE-0001'`).trim() === '0', 'FCM says unregistered: the token is dropped');
    check(rowOf(noteRej).startsWith('skipped|1|unregistered'), 'and the row is skipped (still in the Alerts list)', rowOf(noteRej));
    // timeout: the function gives up after its own limit and tries later
    await rpc('register_device', W4.token, { p_token: 'tokenW4-PHONE-0001', p_platform: 'android' });
    await fake.reset(); await fake.behave('tokenW4-PHONE-0001', 'timeout', 1);
    r = await rpc('apply_to_job', W4.token, { p_job_id: j3 });
    await rpc('decide_application', E.token, { p_application_id: r.body.application_id, p_decision: 'reject' });
    const noteT = lastNote(W4.id, 'application_rejected');
    c = await fn.call({ authorization: 'Bearer ' + KEY });
    check(JSON.parse(c.text).retry === 1 && rowOf(noteT).startsWith('pending|1|timeout'), 'a silent FCM: retry later with code timeout', rowOf(noteT));
    // the user sees the row either way
    r = await S('list W2', await rpc('list_notifications', W2.token, { p_limit: 50 }));
    check(r.body.items.some((i) => i.type === 'application_rejected') && r.body.items.every((i) => keysOf(i) === 'amount_inr,created_at,id,job_title,payload,read_at,space,start_at,type'), 'every message is in the Alerts list with the closed key set', r.body.items[0]);
    check(!r.text.includes('push') && !r.text.includes('dedupe'), 'the list never shows push state or dedupe keys');

    console.log('\n[the Alerts centre over HTTP]');
    r = await S('unread', await rpc('unread_count', W2.token, {}));
    check(r.status === 200 && keysOf(r.body) === 'employer,seeker,total' && r.body.total === r.body.seeker + r.body.employer && r.body.seeker >= 3, 'unread_count: total and per space', r.body);
    const ids = (await rpc('list_notifications', W2.token, { p_limit: 2 })).body;
    check(ids.items.length === 2 && ids.has_more === true && ids.next_before && ids.next_before_id, 'list: page 1 has a cursor', keysOf(ids));
    const p2 = await S('list p2', await rpc('list_notifications', W2.token, { p_limit: 50, p_before: ids.next_before, p_before_id: ids.next_before_id }));
    check(p2.status === 200 && p2.body.items.every((i) => !ids.items.some((j) => j.id === i.id)), 'page 2 repeats nothing');
    r = await rpc('mark_notifications_read', W2.token, { p_ids: [ids.items[0].id] });
    check(r.status === 200 && r.body.changed === 1, 'mark one read', r.body);
    r = await rpc('mark_notifications_read', W1.token, { p_ids: [ids.items[1].id] });
    check(r.status === 200 && r.body.changed === 0, 'another user cannot mark my row', r.body);
    r = await rpc('mark_notifications_read', W2.token, { p_up_to: new Date().toISOString() });
    check(r.status === 200 && (await rpc('unread_count', W2.token, {})).body.total === 0, 'mark all up to now');
    r = await rpc('delete_notifications', W1.token, { p_ids: [ids.items[1].id] });
    check(r.status === 200 && r.body.deleted === 0, 'another user cannot delete my row', r.body);
    r = await rpc('delete_notifications', W2.token, { p_ids: [ids.items[1].id] });
    check(r.status === 200 && r.body.deleted === 1, 'delete mine', r.body);
    r = await rpc('list_notifications', W2.token, { p_limit: 0 });
    check(isErr(r, 422, 'INVALID_LIMIT', 'limit'), 'limit 0: 422', r);
    r = await http('GET', '/rest/v1/notifications?select=id,push', { token: W2.token });
    check(r.status === 401 || r.status === 403 || (r.body && r.body.code === '42501'), 'the push state column cannot be selected', r.body);
    r = await http('GET', '/rest/v1/notifications?select=id,type,payload,read_at', { token: W2.token });
    check(r.status === 200 && r.body.every((x) => keysOf(x) === 'id,payload,read_at,type'), 'the granted columns still read', r.status);
    r = await http('PATCH', '/rest/v1/notifications?id=eq.' + ids.items[0].id, { token: W2.token, body: { read_at: null } });
    check(r.status === 401 || r.status === 403, 'no direct update of a row', r.status);
    r = await S('rescue', await rpc('rescue_jobs', W1.token, {}));
    check(r.status === 200 && keysOf(r.body) === 'day,hidden,items', 'rescue_jobs: answer keys', r.body);
    r = await S('employer list', await rpc('list_notifications', E.token, { p_limit: 50, p_space: 'employer' }));
    check(r.body.items.length >= 1 && r.body.items.every((i) => i.space === 'employer'), 'the employer list is the employer space', r.body.items.map((i) => i.space));

    console.log('\n[follow-up: rows, flag_at, Remind, hide, waiting]');
    r = await S('list E', await rpc('list_notifications', E.token, { p_limit: 50 }));
    check(r.body.items.some((i) => i.type === 'application_received' && i.job_title === 'Shop helper' && typeof i.start_at === 'string'), 'a list row carries its job title and start', r.body.items[0]);
    const jobMine = (await post(E, { title: 'Remind job', start_at: iso(2 * D), end_at: iso(2 * D + 4 * H) })).body.job_id;
    r = await rpc('apply_to_job', W4.token, { p_job_id: jobMine }); const a4 = r.body.application_id;
    await rpc('decide_application', E.token, { p_application_id: a4, p_decision: 'accept' });
    r = await S('my_applications', await rpc('my_applications', W4.token, { p_bucket: 'confirmed' }));
    const it = r.body.items.find((x) => x.job_id === jobMine);
    check(it && typeof it.flag_at === 'string', 'my_applications: flag_at is set for a booking that has not said yes', it && it.flag_at);
    r = await S('get_job', await rpc('get_job', W4.token, { p_job_id: jobMine }));
    check(r.body.my_application && keysOf(r.body.my_application) === 'application_id,applied_at,confirmed,flag_at,standby_position,status', 'get_job: my_application keys', r.body.my_application);
    r = await rpc('remind_worker', E.token, { p_application_id: a4 });
    check(isErr(r, 409, 'INVALID_STATE'), 'Remind before the prompt is out: 409 INVALID_STATE', r);
    psql(`update public.applications set confirmation_requested_at = now() where id = '${a4}'`);
    r = await rpc('remind_worker', W1.token, { p_application_id: a4 });
    check(isErr(r, 404, 'NOT_FOUND'), 'a worker cannot Remind: 404', r);
    r = await S('remind', await rpc('remind_worker', E.token, { p_application_id: a4 }));
    check(r.status === 200 && r.body.ok === true && keysOf(r.body) === 'next_allowed_at,ok', 'Remind: ok with next_allowed_at', r.body);
    r = await rpc('remind_worker', E.token, { p_application_id: a4 });
    check(r.status === 429 && r.body.message === 'REMIND_TOO_SOON' && /^[0-9]+$/.test(r.body.hint), 'a second Remind: 429 REMIND_TOO_SOON with the time it is allowed again', r.body);
    await rpc('register_device', W4.token, { p_token: 'tokenW4-PHONE-0001', p_platform: 'android' });
    await fake.reset(); await fn.call({ authorization: 'Bearer ' + KEY });
    const rm = (await fake.sent()).find((m) => m.token === 'tokenW4-PHONE-0001' && /is waiting$/.test(m.message.notification.title));
    check(!!rm && rm.message.notification.body === 'Tap to say you are coming to Remind job.' && rm.message.data.type === 'confirm_attendance', 'the worker phone gets "<place> is waiting"', rm && rm.message.notification);
    r = await S('hide', await rpc('hide_rescue', W4.token, { p_hidden: true }));
    check(isErr(r, 404, 'NOT_FOUND'), 'hide_rescue with no open rescue window: 404', r);
    r = await S('rescue hidden', await rpc('rescue_jobs', W4.token, {}));
    check(r.body.hidden === false, 'rescue_jobs carries hidden', r.body);
    check(['remind_worker', 'hide_rescue'].every((n) => JSON.parse(fs.readFileSync(path.join(__dirname, 'seeker_surface.json'), 'utf8')).rpcs[n] && JSON.parse(fs.readFileSync(path.join(__dirname, 'employer_surface.json'), 'utf8')).rpcs[n]), 'remind_worker and hide_rescue are in both registries');

    console.log('\n[scan]');
    const leak = scan.report();
    check(scan.selfTest().length === 0, 'the scanner passes its self-test', scan.selfTest());
    check(leak.length === 0, 'no phone number and no address in any 5b response (' + scan.count() + ' bodies scanned)', leak);
    const ereg = JSON.parse(fs.readFileSync(path.join(__dirname, 'employer_surface.json'), 'utf8')), sreg = JSON.parse(fs.readFileSync(path.join(__dirname, 'seeker_surface.json'), 'utf8'));
    check(['register_device', 'unregister_device', 'rescue_jobs', 'list_notifications', 'mark_notifications_read', 'delete_notifications', 'unread_count'].every((n) => ereg.rpcs[n] && sreg.rpcs[n]), 'the seven calls are in both surface registries');
    check(!/token/i.test(JSON.stringify((await rpc('list_notifications', W3.token, { p_limit: 50 })).body)), 'no token string in any list answer');
    const logs = fn.log();
    check(!logs.includes('tokenW') && !logs.includes('BEGIN PRIVATE KEY') && !logs.includes(KEY), 'the function log holds no token, key or secret');
  } catch (e) {
    failed++; failures.push('exception: ' + e.message); console.log('  FAIL exception ' + (e.stack || e.message));
  } finally {
    try { if (fn) fn.stop(); } catch (e) { /* ignore */ }
    try { if (fake) fake.stop(); } catch (e) { /* ignore */ }
    try { await removeUsers([...new Set([...created, ...oldIds()])]); } catch (e) { console.log('  (cleanup problem: ' + e.message + ')'); }
  }
  console.log('\n' + passed + ' passed, ' + failed + ' failed');
  if (failed) { console.log('FAILED: ' + failures.join(' | ')); process.exit(1); }
})();
