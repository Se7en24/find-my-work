'use strict';
// LOCAL ONLY. Times the worker feed first page over real HTTP (PostgREST + the database) with a throw-away worker, reports p50/p95/max and the payload size, and writes the plan of
// the feed query (auto_explain, nested) to backups/perf-feed-explain.txt. Run seed_perf_jobs.js first. Not a gate by itself: the API test and the slice notes quote the numbers.
//   node scripts/local/perf_feed.js [--calls 100] [--radius 10000] [--no-explain]
const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { psql, rpc, newUser, onboard, removeUsers, assertLocal } = require('./lib/local_tools.js');

(async () => {
  assertLocal();
  const a = process.argv.slice(2); const arg = (n, d) => (a.includes(n) ? Number(a[a.indexOf(n) + 1]) : d);
  const calls = arg('--calls', 100), radius = arg('--radius', 10000);
  const total = psql("select count(*) from public.jobs where status in ('open','filled') and moderation_status = 'clear' and start_at > now()").trim();
  const w = await newUser('919999909990');
  try {
    await onboard(w, 'Perf', { areaId: 1, radiusKm: 10 });
    const ms = []; let bytes = 0, rows = 0;
    await rpc('nearby_jobs', w.token, { p_radius_m: radius });                                        // warm-up (plan cache, connection)
    for (let i = 0; i < calls; i++) {
      const t = process.hrtime.bigint(); const r = await rpc('nearby_jobs', w.token, { p_radius_m: radius, p_limit: 20 });
      ms.push(Number(process.hrtime.bigint() - t) / 1e6); if (r.status !== 200) throw new Error('call failed ' + r.status + ' ' + r.text); bytes = Buffer.byteLength(r.text); rows = r.body.length;
    }
    ms.sort((x, y) => x - y); const p = (q) => ms[Math.min(ms.length - 1, Math.ceil(q * ms.length) - 1)].toFixed(1);
    console.log(`feed first page: ${calls} sequential HTTP calls, ${total} open clear future jobs in the database, radius ${radius} m`);
    console.log(`  rows returned ${rows}, payload ${bytes} bytes (limit 20 KB: ${bytes < 20480 ? 'ok' : 'OVER'})`);
    console.log(`  p50 ${p(0.5)} ms   p75 ${p(0.75)} ms   p95 ${p(0.95)} ms   max ${ms[ms.length - 1].toFixed(1)} ms   (HTTP round trip on this machine; target p95 under 150 ms at 1,000 jobs)`);
    // server-only timing and the plan: run the function as the worker inside the database with auto_explain
    if (!a.includes('--no-explain')) {
      const sql = `load 'auto_explain'; set auto_explain.log_min_duration = 0; set auto_explain.log_nested_statements = on; set auto_explain.log_analyze = on; set auto_explain.log_buffers = on;
set client_min_messages = log; begin; select set_config('request.jwt.claims', json_build_object('sub', '${w.id}', 'role', 'authenticated', 'aal', 'aal1')::text, true); set local role authenticated;
select count(*) from public.nearby_jobs(p_radius_m => ${radius}); rollback;`;
      const rr = spawnSync('docker', ['exec', '-i', 'supabase_db_app', 'psql', '-U', 'supabase_admin', '-d', 'postgres', '-X', '-q', '-At'], { input: sql, encoding: 'utf8',
        env: { ...process.env, PATH: path.join(process.env.LOCALAPPDATA || '', 'Programs', 'DockerDesktop', 'resources', 'bin') + path.delimiter + process.env.PATH } });
      const out = (rr.stderr || '') + (rr.stdout || ''); fs.mkdirSync('backups', { recursive: true }); fs.writeFileSync(path.join('backups', 'perf-feed-explain.txt'), out);
      const exec = out.match(/Execution Time: ([0-9.]+) ms/g) || []; const idx = out.match(/Index (Only )?Scan using ([a-z_]+)/g) || [];
      console.log('  server time of the nested statements (ms): ' + exec.map((x) => x.replace(/[^0-9.]/g, '')).join(', ') + '; indexes used: ' + [...new Set(idx)].join(', '));
      console.log('  full plan: backups/perf-feed-explain.txt');
    }
  } finally { await removeUsers([w.id]); }
})().catch((e) => { console.error('FAILED: ' + e.message); process.exit(1); });
