'use strict';
// LOCAL ONLY. Adds N open, clear jobs (default 1,000) across 40 fixture employers inside the pilot box for the feed timing check (S3-63), and removes them again.
//   node scripts/local/seed_perf_jobs.js              -> remove old PERF rows, add 1,000 jobs
//   node scripts/local/seed_perf_jobs.js --count 10000
//   node scripts/local/seed_perf_jobs.js --clean      -> remove every PERF job and the 40 PERF employers
// Titles start with "PERF-"; employers are business_name "PERF Employer nn" (ids 00000000-0000-4000-8000-0000009nnnnn). Rows are written as the database owner with triggers off
// (this is test data, not a user flow). Refuses to run unless the stack is local and app_config says runtime env = local (lib/local_tools.js).
const { psql, assertLocal, cleanup } = require('./lib/local_tools.js');

const EMP = 40;
const ids = () => Array.from({ length: EMP }, (_, i) => '00000000-0000-4000-8000-0000009' + String(i + 1).padStart(5, '0'));

function clean() {
  psql("set session_replication_role = replica; delete from public.jobs where title like 'PERF-%'", 'supabase_admin');
  for (const id of ids()) psql(`delete from auth.users where id = '${id}'`, 'supabase_admin');
  cleanup(ids());
}
(function main() {
  assertLocal();
  const a = process.argv.slice(2);
  clean();
  if (a.includes('--clean')) { console.log('PERF rows removed.'); return; }
  const n = Number(a[a.indexOf('--count') + 1]) || 1000;
  psql(`
set session_replication_role = replica;
do $$
declare i int; v uuid; kott int := (select id from public.areas where name = 'Kottayam');
begin
  for i in 1..${EMP} loop
    v := ('00000000-0000-4000-8000-0000009' || lpad(i::text, 5, '0'))::uuid;
    insert into auth.users(id, instance_id, aud, role, phone, phone_confirmed_at, created_at, updated_at, raw_app_meta_data, raw_user_meta_data,
                           confirmation_token, recovery_token, email_change_token_new, email_change, phone_change, phone_change_token, email_change_token_current, reauthentication_token)
    values (v, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', '919999909' || lpad(i::text, 3, '0'), now() - interval '60 days', now() - interval '60 days', now(),
            '{"provider":"phone","providers":["phone"]}', '{}', '', '', '', '', '', '', '', '');
    insert into public.profiles(id, display_name, onboarded_at, active_mode, account_status, created_at) values (v, 'PERF ' || i, now() - interval '59 days', 'employer', 'active', now() - interval '60 days')
      on conflict (id) do update set display_name = excluded.display_name, onboarded_at = excluded.onboarded_at, active_mode = 'employer', account_status = 'active';
    insert into public.employer_profiles(user_id, business_name, business_type, area_id, public_location, location_exposure, public_radius_m, verification_level, display_label)
    values (v, 'PERF Employer ' || lpad(i::text, 2, '0'), 'shop', kott, st_setsrid(st_makepoint(76.52 + (i % 7) * 0.01, 9.59 + (i % 5) * 0.01), 4326)::geography, 'exact', 0, 'verified', 'PERF Employer ' || lpad(i::text, 2, '0'));
  end loop;
  insert into public.jobs(id, employer_id, client_request_id, category_slug, title, description, pay_type, pay_min_inr, pay_max_inr, start_at, end_at, public_location, public_radius_m,
                          location_exposure, site_kind, area_id, needed_count, backup_count, confirmed_count, backup_filled, status, moderation_status, published_at, filled_at)
  select gen_random_uuid(), ('00000000-0000-4000-8000-0000009' || lpad((1 + g % ${EMP})::text, 5, '0'))::uuid, gen_random_uuid(),
         (array(select slug from public.categories where is_active order by slug))[1 + g % (select count(*) from public.categories where is_active)],
         'PERF-' || lpad(g::text, 5, '0'), 'Performance fixture', (array['per_day','per_hour','fixed'])[1 + g % 3]::pay_type, 100 + (g % 20) * 50, 100 + (g % 20) * 50,
         s, s + interval '4 hours', st_setsrid(st_makepoint(76.40 + random() * 0.30, 9.45 + random() * 0.30), 4326)::geography, case when g % 10 < 3 then 750 else 0 end,
         case when g % 10 < 3 then 'approx' else 'exact' end, 'business_premises', kott, 3, 1, case when g % 20 = 0 then 3 else 0 end, 0,
         case when g % 20 = 0 then 'filled' else 'open' end::job_status, 'clear', now(), case when g % 20 = 0 then now() end
    from generate_series(1, ${n}) g, lateral (select now() + interval '1 hour' + random() * interval '30 days' s) t;
end $$;
analyze public.jobs;`, 'supabase_admin');
  console.log(psql("select count(*) || ' PERF jobs, ' || (select count(*) from public.jobs where title not like 'PERF-%') || ' other jobs' from public.jobs where title like 'PERF-%'").trim());
  console.log('Time it with: node scripts/local/perf_feed.js    Remove with: node scripts/local/seed_perf_jobs.js --clean');
})();
