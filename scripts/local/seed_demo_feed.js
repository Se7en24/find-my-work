'use strict';
// LOCAL ONLY. Builds (or rebuilds) the 15-case demo set of slice 3 through the REAL functions (post_job, set_seeker_area) plus local-only SQL for the states the API cannot reach
// (held-then-released, removed, cancelled, started, starting in 20 minutes, filled). Dates are relative to the moment you run it, so it never ages: run it again before a demo.
//   node scripts/local/seed_demo_feed.js            -> remove the old DEMO rows, build the set, print the table and the demo worker
//   node scripts/local/seed_demo_feed.js --clean    -> remove every DEMO user and job
// The demo worker is a throw-away phone user (see the output). Titles start with "DEMO nn". Refuses to run unless the stack is local (lib/local_tools.js).
const { K, PASS, psql, http, rpc, newUser, onboard, removeUsers, assertLocal } = require('./lib/local_tools.js');

const PHONES = { shop: '919999908001', home: '919999908002', cafe: '919999908003', pala: '919999908004', corner: '919999908005', worker: '919999908010', worker2: '919999908011' };
const H = 3600e3, D = 24 * H;
const iso = (ms) => new Date(Date.now() + ms).toISOString();

function oldIds() { const o = psql(`select id from auth.users where phone = any(array[${Object.values(PHONES).map((p) => `'${p}'`).join(',')}])`).trim(); return o ? o.split(/\r?\n/) : []; }
const sqlAdmin = (s) => psql('set session_replication_role = replica; ' + s, 'supabase_admin');

(async () => {
  assertLocal();
  await removeUsers(oldIds());
  if (process.argv.includes('--clean')) { console.log('Demo rows removed.'); return; }
  const U = {};
  U.shop = await newUser(PHONES.shop); U.home = await newUser(PHONES.home); U.cafe = await newUser(PHONES.cafe); U.pala = await newUser(PHONES.pala); U.corner = await newUser(PHONES.corner);
  U.worker = await newUser(PHONES.worker); U.worker2 = await newUser(PHONES.worker2);
  await onboard(U.shop, 'Shop', { type: 'shop', name: 'Demo Shop (verified)', address: 'Market Road', lat: 9.595, lng: 76.53 });
  await onboard(U.home, 'Home', { type: 'household', name: 'Demo Household', address: 'Behind the temple gate', lat: 9.5712, lng: 76.5513 });
  await onboard(U.cafe, 'Cafe', { type: 'restaurant', name: 'Demo New Cafe', address: 'Station Road', lat: 9.6, lng: 76.54 });
  await onboard(U.pala, 'Pala', { type: 'workshop', name: 'Demo Pala Works', address: 'Bypass', lat: 9.714, lng: 76.685 });
  await onboard(U.corner, 'Corner', { type: 'shop', name: 'Demo Corner Shop (new)', address: 'Corner Road', lat: 9.585, lng: 76.51 });
  await onboard(U.worker, 'Worker', { areaId: 1, radiusKm: 10 });
  await onboard(U.worker2, 'Worker 2', { areaId: 1, radiusKm: 10 });
  psql(`select app_private.set_employer_verified('${U.shop.id}'), app_private.set_employer_verified('${U.pala.id}')`);
  psql(`update app_private.employer_approval set state = 'approved', decided_at = now() where user_id in ('${U.home.id}', '${U.cafe.id}', '${U.corner.id}')`, 'supabase_admin');    // D30: approved by phone, not met in person

  const ids = {};
  async function make(n, title, u, over, after) {
    psql(`delete from app_private.rate_events where user_id = '${u.id}'`, 'supabase_admin');
    const body = { title: 'DEMO ' + String(n).padStart(2, '0') + ' ' + title, description: 'Demo job for the slice 3 recording.', category_slug: 'catering_waiter', pay_type: 'per_day', pay_min_inr: 800,
      start_at: iso(2 * H), end_at: iso(8 * H), site_kind: 'business_premises', needed_count: 2, backup_count: 0, use_profile_place: true, ...over };
    const r = await rpc('post_job', u.token, { p_job: body, p_client_request_id: crypto.randomUUID() });
    if (r.status !== 200 || !r.body.job_id) throw new Error('post ' + n + ' failed: ' + r.text);
    ids[n] = r.body.job_id;
    if (after) sqlAdmin(after.replace(/\$J/g, ids[n]));
    return r.body;
  }
  await make(1, 'Today, exact premises, verified, near', U.shop, { start_at: iso(2 * H), end_at: iso(8 * H) });
  await make(2, 'Today, household (approximate circle)', U.home, { start_at: iso(3 * H), end_at: iso(9 * H), site_kind: 'private_or_home', category_slug: 'kitchen_helper', pay_min_inr: 700 }, `update public.jobs set moderation_status = 'clear' where id = '$J'`);
  await make(3, 'Tomorrow, per hour', U.shop, { start_at: iso(26 * H), end_at: iso(32 * H), pay_type: 'per_hour', pay_min_inr: 90, category_slug: 'delivery' });
  await make(4, 'In 3 days, whole job pay', U.shop, { start_at: iso(3 * D), end_at: iso(3 * D + 8 * H), pay_type: 'fixed', pay_min_inr: 3000, category_slug: 'cleaning' });
  await make(5, 'Day 6', U.shop, { start_at: iso(6 * D), end_at: iso(6 * D + 8 * H), category_slug: 'event_staff', pay_min_inr: 1000 });
  await make(6, 'Filled, one standby place open', U.shop, { start_at: iso(2 * D), end_at: iso(2 * D + 8 * H), backup_count: 1 }, `update public.jobs set status = 'filled', confirmed_count = needed_count, filled_at = now() where id = '$J'`);
  await make(7, 'Filled, no standby (absent)', U.shop, { start_at: iso(2 * D), end_at: iso(2 * D + 8 * H), backup_count: 0 }, `update public.jobs set status = 'filled', confirmed_count = needed_count, filled_at = now() where id = '$J'`);
  await make(8, 'About 21 km away in Pala (absent at 10 km, present at 25 km)', U.pala, { start_at: iso(30 * H), end_at: iso(36 * H), category_slug: 'workshop_assistant' });
  await make(9, 'Same-day work (rescue window for the demo worker)', U.shop, { start_at: iso(5 * H), end_at: iso(11 * H), category_slug: 'loading_unloading' },
    `insert into app_private.rescue_windows(user_id, ist_day, expires_at) select '${U.worker.id}', (start_at at time zone 'Asia/Kolkata')::date, now() + interval '1 day' from public.jobs where id = '$J'`);
  await make(10, 'Held for review (absent)', U.cafe, { start_at: iso(12 * H), end_at: iso(18 * H) }, `update public.jobs set moderation_status = 'held' where id = '$J'`);
  await make(11, 'Removed by the founder (absent)', U.shop, { start_at: iso(9 * H), end_at: iso(15 * H) }, `update public.jobs set moderation_status = 'removed' where id = '$J'`);
  await make(12, 'Cancelled by the employer (absent)', U.shop, { start_at: iso(9 * H), end_at: iso(15 * H) }, `update public.jobs set status = 'cancelled', cancelled_at = now() where id = '$J'`);
  await make(13, 'Started 10 minutes ago (absent)', U.shop, { start_at: iso(9 * H), end_at: iso(15 * H) }, `update public.jobs set start_at = now() - interval '10 minutes', end_at = now() + interval '4 hours' where id = '$J'`);
  await make(14, 'Starts in 20 minutes (absent, 30 minute rule)', U.shop, { start_at: iso(9 * H), end_at: iso(15 * H) }, `update public.jobs set start_at = now() + interval '20 minutes', end_at = now() + interval '5 hours' where id = '$J'`);
  await make(15, 'New business after approval (approximate circle, business name)', U.corner, { start_at: iso(14 * H), end_at: iso(20 * H), category_slug: 'shop_assistant' }, `update public.jobs set moderation_status = 'clear' where id = '$J'`);

  const check = async (token, args) => ((await rpc('nearby_jobs', token, args)).body || []).filter((x) => x.title.startsWith('DEMO')).map((x) => x.title.slice(5, 7));
  const at10 = await check(U.worker.token, {}), at25 = await check(U.worker.token, { p_radius_m: 25000 }), top = (await rpc('nearby_jobs', U.worker.token, {})).body.filter((x) => x.title.startsWith('DEMO'))[0];
  console.log('Demo set built (dates relative to now: ' + new Date().toISOString() + ')');
  console.log('  worker (radius 10 km, area Kottayam): sees cases ' + at10.join(', '));
  console.log('  with 25 km:                           sees cases ' + at25.join(', '));
  console.log('  first row for the worker: ' + (top && top.title) + ' (rescue_rank ' + (top && top.rescue_rank) + ')');
  console.log('  absent on purpose: 07, 10, 11, 12, 13, 14; 08 only beyond 10 km; 09 first only for the worker; 06 shows "standby open"');
  console.log('Demo worker phone ' + PHONES.worker + ', demo password ' + PASS + ' (local test values; sign in through the local API or use the OTP shortcut of the local stack).');
  console.log('Remove with: node scripts/local/seed_demo_feed.js --clean');
})().catch((e) => { console.error('FAILED: ' + e.message); process.exit(1); });
