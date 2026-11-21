-- =====================================================================
-- FMW | ARCHITECTURE v0.3 | UNEXECUTED DESIGN DDL (never run)
-- Becomes supabase/migrations/20261121000200_tables.sql
-- =====================================================================

-- ---------- reference data ----------
create table public.categories (slug text primary key check (slug ~ '^[a-z0-9_]{2,40}$'),
  admin_label text not null, sort_order smallint not null default 100, is_active boolean not null default true);
create table public.areas (id integer generated always as identity primary key,
  district text not null default 'Kottayam', name text not null, names_i18n jsonb not null default '{}',
  centroid extensions.geography(Point,4326) not null, is_active boolean not null default true, unique (district, name));
create table public.rating_tags (slug text primary key, direction rating_direction not null,
  admin_label text not null, is_active boolean not null default true);

-- ---------- identity ----------
create table public.profiles (
  id uuid primary key,                                  -- == auth.users.id, deliberately NO FK (tombstones survive auth deletion)
  display_name text not null default 'New user' check (char_length(display_name) between 1 and 60),
  photo_path text,
  locale text not null default 'en' check (locale in ('en')),
  active_mode app_mode not null default 'seeker',
  account_status account_status not null default 'active',
  suspended_until timestamptz, onboarded_at timestamptz, deletion_requested_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  constraint profiles_photo_path_ok check (photo_path is null or photo_path ~ ('^' || id::text || '/[0-9a-f-]{36}\.webp$')));  -- M-16
create trigger profiles_touch before update on public.profiles for each row execute function app_private.touch_updated_at();

create table app_private.profile_private (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  date_of_birth date,                                   -- set once (trigger below); admin-only correction, audited (M-15)
  age_confirmed_at timestamptz,
  age_gate_failures smallint not null default 0,
  age_gate_failed_at timestamptz,                       -- N-03: retry cooldown (config age_gate.cooldown_days) and permanent block at age_gate.max_failures
  approx_location extensions.geography(Point,4326),     -- snapped to ~1.1 km by trigger
  last_seen_at timestamptz);

create function app_private.profile_private_guard() returns trigger language plpgsql as $$
begin
  if tg_op = 'UPDATE' and old.date_of_birth is not null and new.date_of_birth is distinct from old.date_of_birth
     and coalesce(current_setting('app.admin_dob_fix', true), '') <> 'on' then
    raise exception 'DOB_IMMUTABLE' using errcode = 'PT409'; end if;
  if new.approx_location is not null then
    new.approx_location := st_snaptogrid(new.approx_location::geometry, 0.01)::geography; end if;   -- ~1.1 km grid
  return new; end $$;
create trigger profile_private_guard before insert or update on app_private.profile_private
  for each row execute function app_private.profile_private_guard();

create table public.consents (                          -- DPDP: provable consent per document version; written by RPC only
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id),
  doc_type text not null check (doc_type in ('terms','privacy','analytics_optin','age_declaration')),
  doc_version text not null, granted boolean not null,
  app_locale text not null,                             -- 'en' now; 'ml' allowed for the static notice (M-14, pending counsel)
  created_at timestamptz not null default now());
create index consents_user_ix on public.consents (user_id, doc_type, created_at desc);

create table public.seeker_profiles (                   -- written by upsert_seeker_profile only (C-01)
  user_id uuid primary key references public.profiles(id) on delete cascade,
  skills text[] not null default '{}' check (cardinality(skills) <= 12),
  languages text[] not null default '{}' check (cardinality(languages) <= 6),
  bio text check (char_length(bio) <= 280),
  home_area_id integer references public.areas(id),
  radius_km smallint not null default 10 check (radius_km between 1 and 50),
  updated_at timestamptz not null default now());

create table public.employer_profiles (                 -- written by upsert_employer_profile only (C-01)
  user_id uuid primary key references public.profiles(id) on delete cascade,
  business_name text not null check (char_length(business_name) between 2 and 80),
  business_type text not null check (business_type in ('caterer','restaurant','workshop','shop','farm','event_org','household','other')),
  area_id integer references public.areas(id),
  public_location extensions.geography(Point,4326) not null,   -- exact for business premises, fixed offset centre otherwise (D12)
  location_exposure text not null check (location_exposure in ('exact','approx')),
  public_radius_m integer not null default 0,
  photo_path text,
  verification_level text not null default 'phone' check (verification_level in ('phone','verified')),  -- admin RPC only (C-01)
  verified_at timestamptz,
  -- server-maintained storefront stats (so the feed needs no read access to reputation)
  rating_avg numeric(3,2), rating_count integer not null default 0, jobs_completed integer not null default 0,
  updated_at timestamptz not null default now(),
  constraint employer_photo_path_ok check (photo_path is null or photo_path ~ ('^' || user_id::text || '/[0-9a-f-]{36}\.webp$')));
create index employer_profiles_geo_gix on public.employer_profiles using gist (public_location);

create table app_private.employer_private (             -- H-05: exact business location and address are never in the API schema
  user_id uuid primary key references public.profiles(id) on delete cascade,
  location extensions.geography(Point,4326) not null, address_text text check (char_length(address_text) <= 200));

create table app_private.employer_trust (               -- "established" is computed server-side, never self-attested (C-02)
  user_id uuid primary key, established boolean not null default false, evaluated_at timestamptz not null default now(), basis jsonb,
  first_job_cleared_at timestamptz,                     -- N-02: set ONLY when a moderator releases a held job. While null, every job of a 'new' employer is held.
  frozen boolean not null default false,                -- N-05: admin switch; a frozen employer can never be 'established'
  assisted_onboarding boolean);                         -- BACKLOG S2 (M11): set by the verify helper

-- N-01 (D12): published circle centres are PER PLACE, not per job. Looked up by exact point (within location.place_reuse_m) before any new centre is derived.
-- Holds exact household points with no user link beyond owner_id: purge_user deletes by owner_id; retention follows the owner.
create table app_private.place_centres (
  id uuid primary key default gen_random_uuid(), owner_id uuid,
  exact extensions.geography(Point,4326) not null, centre extensions.geography(Point,4326) not null, radius_m integer not null,
  created_at timestamptz not null default now());
create index place_centres_exact_gix on app_private.place_centres using gist (exact);
create index place_centres_owner_ix on app_private.place_centres (owner_id);

create table app_private.admin_roles (user_id uuid primary key references auth.users(id) on delete cascade,
  role admin_role not null, granted_by uuid, granted_at timestamptz not null default now(), revoked_at timestamptz);

-- ---------- reputation (server-written; read only through RPC, H-02) ----------
create table public.reputation (
  user_id uuid not null references public.profiles(id) on delete cascade,
  role app_mode not null,
  -- seeker side (derived from app_private.reliability_events)
  jobs_attended integer not null default 0, no_shows integer not null default 0,
  early_cancels integer not null default 0, late_cancels integer not null default 0,
  backups_released integer not null default 0,
  scored_events integer not null default 0,
  reliability numeric(4,3), reliability_state reliability_state not null default 'normal', paused_until timestamptz,
  -- employer side
  jobs_posted integer not null default 0, jobs_filled integer not null default 0, jobs_completed integer not null default 0,
  cancels_tier1_180d integer not null default 0, cancels_tier2_180d integer not null default 0, cancels_tier3_180d integer not null default 0,
  unaccepts_180d integer not null default 0, unmarked_jobs integer not null default 0,
  paid_confirmed integer not null default 0, paid_eligible integer not null default 0,
  -- shared
  rating_sum integer not null default 0, rating_count integer not null default 0,
  refreshed_at timestamptz, updated_at timestamptz not null default now(),
  primary key (user_id, role));

-- Append-only scoring ledger (D13). Reputation is recomputed from this, never from application statuses (L-03b).
create table app_private.reliability_events (
  id bigint generated always as identity primary key,
  user_id uuid not null, application_id uuid, job_id uuid,
  kind reliability_event_kind not null,
  excused boolean not null default false,               -- one excused cancellation per rolling 30 days
  disputed boolean not null default false,              -- frozen (ignored in scoring) while an attendance dispute is open
  voided boolean not null default false,                -- superseded by an attendance correction or upheld dispute
  event_at timestamptz not null default now(), created_at timestamptz not null default now());
create unique index reliability_events_live_ux on app_private.reliability_events (application_id, kind) where not voided;
create index reliability_events_user_ix on app_private.reliability_events (user_id, event_at desc) where not voided;
-- N-19: append-only. Only voided/disputed may change; DELETE only during an audited purge (app.purge = 'on', set by purge_user).
create function app_private.reliability_events_guard() returns trigger language plpgsql as $$
begin
  if tg_op = 'DELETE' then
    if coalesce(current_setting('app.purge', true), '') <> 'on' then raise exception 'reliability_events is append-only'; end if;
    return old; end if;
  if (to_jsonb(new) - 'voided' - 'disputed') is distinct from (to_jsonb(old) - 'voided' - 'disputed') then
    raise exception 'reliability_events is append-only (only voided/disputed may change)'; end if;
  return new; end $$;
create trigger reliability_events_guard before update or delete on app_private.reliability_events for each row execute function app_private.reliability_events_guard();
create table app_private.reputation_dirty (user_id uuid not null, role app_mode not null, queued_at timestamptz not null default now(),
  primary key (user_id, role));                         -- async recompute queue: user-facing txns never lock reputation rows (M-02)

-- ---------- jobs ----------
create table public.jobs (
  id uuid primary key default gen_random_uuid(),
  employer_id uuid not null references public.profiles(id),
  client_request_id uuid not null,
  category_slug text not null references public.categories(slug),
  title text not null check (char_length(title) between 3 and 80),
  description text not null check (char_length(description) <= 2000),
  requirements text check (char_length(requirements) <= 500),
  pay_type pay_type not null,
  pay_min_inr integer not null check (pay_min_inr between 1 and 100000),
  pay_max_inr integer not null check (pay_max_inr between 1 and 100000),
  start_at timestamptz not null, end_at timestamptz not null,
  -- D12 / H-05: the API schema holds only the PUBLIC point. Exact point and address live in app_private.job_private.
  public_location extensions.geography(Point,4326) not null,   -- exact (business premises) or FIXED per-job offset centre
  public_radius_m integer not null default 0,                  -- 0 when exact; circle radius when approximate
  location_exposure text not null check (location_exposure in ('exact','approx')),
  site_kind site_kind not null,
  area_id integer references public.areas(id),
  needed_count smallint not null check (needed_count between 1 and 100),
  backup_count smallint not null default 0 check (backup_count between 0 and 20),
  confirmed_count smallint not null default 0, backup_filled smallint not null default 0,
  photo_path text,
  status job_status not null default 'draft',
  moderation_status moderation_status not null default 'clear',
  moderation_reason text,                                       -- not readable by clients (L-02)
  cancel_reason_code text, cancel_reason text check (char_length(cancel_reason) <= 300),
  cancel_tier smallint,                                         -- D15 tier at cancellation (0..3)
  auto_closed boolean not null default false,
  repost_of uuid references public.jobs(id), content_hash text,
  version integer not null default 1,
  published_at timestamptz, filled_at timestamptz, completed_at timestamptz, cancelled_at timestamptz,
  search_matched_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  constraint jobs_pay_range check (pay_max_inr >= pay_min_inr),
  constraint jobs_time_order check (end_at > start_at and end_at <= start_at + interval '14 days'),
  constraint jobs_needed_count_ok check (confirmed_count between 0 and needed_count),
  constraint jobs_backup_ok check (backup_filled between 0 and backup_count),
  constraint jobs_photo_path_ok check (photo_path is null or photo_path ~ ('^' || employer_id::text || '/[0-9a-f-]{36}\.webp$')),
  unique (employer_id, client_request_id));
create trigger jobs_touch before update on public.jobs for each row execute function app_private.touch_updated_at();

create table app_private.job_private (                  -- exact point and address: released only by get_job_location / owner RPC
  job_id uuid primary key references public.jobs(id) on delete cascade,
  location extensions.geography(Point,4326) not null, address_hint text check (char_length(address_hint) <= 200));

-- E-01: a FILLED job stays discoverable while standby slots remain, so the feed predicate is status in ('open','filled').
create index jobs_feed_geo_gix on public.jobs using gist (public_location) where status in ('open','filled') and moderation_status = 'clear';
create index jobs_feed_time_ix on public.jobs (start_at) where status in ('open','filled') and moderation_status = 'clear';
create index jobs_feed_cat_ix  on public.jobs (category_slug, start_at) where status in ('open','filled') and moderation_status = 'clear';
create index jobs_employer_ix  on public.jobs (employer_id, created_at desc);
create index jobs_review_ix    on public.jobs (created_at) where moderation_status = 'held';
create index jobs_lifecycle_ix on public.jobs (end_at) where status in ('open','filled');
create index jobs_hash_ix      on public.jobs (content_hash) where content_hash is not null;

create table app_private.job_transitions (from_s job_status, to_s job_status, primary key (from_s, to_s));
insert into app_private.job_transitions values ('draft','open'),('draft','cancelled'),('open','filled'),('filled','open'),
  ('open','cancelled'),('filled','cancelled'),('open','completed'),('filled','completed');
create function app_private.enforce_job_transition() returns trigger language plpgsql as $$
begin
  if new.status is distinct from old.status and not exists (select 1 from app_private.job_transitions where from_s = old.status and to_s = new.status) then
    raise exception 'INVALID_JOB_TRANSITION % -> %', old.status, new.status using errcode = 'PT409'; end if;
  return new; end $$;
create trigger jobs_transition before update of status on public.jobs for each row execute function app_private.enforce_job_transition();

-- ---------- applications ----------
create table public.applications (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null references public.jobs(id),
  seeker_id uuid not null references public.profiles(id),
  status application_status not null default 'pending',
  message text check (char_length(message) <= 280),
  apply_count smallint not null default 1 check (apply_count <= 3),
  decision_reason text,        -- employer | job_closed | backup_promoted | unused_backup | swapped_unconfirmed (worker moved to Standby, no penalty) | employer_unaccepted | job_edited
  -- E-02: the booked window is kept for accepted, attended AND no_show (a no-show still occupied that window), so
  -- complete_job / correction never needs to clear it and the CHECK below cannot fail. Cleared on every other exit.
  accepted_period tstzrange,
  backup_at timestamptz, promoted_at timestamptz,
  cancel_kind text check (cancel_kind in ('early','late')),
  -- E-03: absolute due times computed at acceptance/promotion/edit by app_private.schedule_application_reminders()
  confirm_prompt_due_at timestamptz, unconfirmed_flag_due_at timestamptz, reminder_due_at timestamptz,
  confirmation_requested_at timestamptz, confirmed_at timestamptz, unconfirmed_flagged_at timestamptz, reminder_sent_at timestamptz,
  edit_reconfirm_due_at timestamptz, edit_reconfirmed_at timestamptz,         -- M-10
  disputed_at timestamptz, dispute_resolved_at timestamptz,                  -- M-09
  paid_confirmed_at timestamptz,                         -- worker tapped "I was paid" (recorded, NOT verified; trust signal only)
  applied_at timestamptz not null default now(), decided_at timestamptz, attendance_marked_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (job_id, seeker_id),
  constraint applications_no_double_booking exclude using gist (seeker_id with =, accepted_period with &&)
    where (status in ('accepted','attended','no_show')),
  constraint applications_period_when_booked check ((status in ('accepted','attended','no_show')) = (accepted_period is not null)),
  constraint applications_backup_has_seq check (status <> 'backup' or backup_at is not null),
  constraint applications_paid_only_attended check (paid_confirmed_at is null or status = 'attended'),
  constraint applications_cancel_kind_only_withdrawn check (cancel_kind is null or status = 'withdrawn'));
create trigger applications_touch before update on public.applications for each row execute function app_private.touch_updated_at();
create index applications_job_ix    on public.applications (job_id, status, applied_at);
create index applications_seeker_ix on public.applications (seeker_id, status, updated_at desc);
create index applications_backup_ix on public.applications (job_id, backup_at, id) where status = 'backup';
create index applications_prompt_ix on public.applications (confirm_prompt_due_at) where status = 'accepted' and confirmation_requested_at is null and confirmed_at is null;
create index applications_flag_ix   on public.applications (unconfirmed_flag_due_at) where status = 'accepted' and confirmed_at is null and unconfirmed_flagged_at is null;
create index applications_remind_ix on public.applications (reminder_due_at) where status = 'accepted' and reminder_sent_at is null;

create table app_private.application_transitions (from_s application_status, to_s application_status, primary key (from_s, to_s));
insert into app_private.application_transitions values
  ('pending','accepted'),('pending','backup'),('pending','rejected'),('pending','withdrawn'),('withdrawn','pending'),
  ('backup','accepted'),('backup','withdrawn'),('backup','released'),('backup','job_cancelled'),('accepted','backup'),   -- accepted->backup: unconfirmed swap (D17), no penalty
  ('accepted','attended'),('accepted','no_show'),('accepted','withdrawn'),('accepted','released'),('accepted','job_cancelled'),
  ('attended','no_show'),('no_show','attended');
create function app_private.enforce_application_transition() returns trigger language plpgsql as $$
begin
  if new.status is distinct from old.status and not exists (select 1 from app_private.application_transitions where from_s = old.status and to_s = new.status) then
    raise exception 'INVALID_APPLICATION_TRANSITION % -> %', old.status, new.status using errcode = 'PT409'; end if;
  return new; end $$;
create trigger applications_transition before update of status on public.applications for each row execute function app_private.enforce_application_transition();

-- ---------- employer late-cancel record and owed compensation (D15) ----------
create table app_private.employer_incidents (
  id uuid primary key default gen_random_uuid(),
  employer_id uuid not null, job_id uuid not null, application_id uuid,
  kind text not null check (kind in ('job_cancel','unaccept')),
  hours_before numeric(8,2) not null, tier smallint not null check (tier between 1 and 3),
  emergency_claimed boolean not null default false,
  review_status text not null default 'none' check (review_status in ('none','pending','upheld','waived')),   -- pending/waived do not count
  created_at timestamptz not null default now());
create index employer_incidents_ix on app_private.employer_incidents (employer_id, created_at desc);

create table public.compensation_records (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null references public.jobs(id), application_id uuid not null unique references public.applications(id),
  employer_id uuid not null references public.profiles(id), worker_id uuid not null references public.profiles(id),
  tier smallint not null check (tier in (2,3)),
  amount_inr integer not null check (amount_inr > 0),
  status comp_status not null default 'owed',
  employer_marked_paid_at timestamptz, worker_confirmed_at timestamptz,
  settled_at timestamptz, auto_settled boolean not null default false,   -- D17: 'employer_marked_paid' auto-settles after compensation.auto_settle_days (7)
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create index compensation_open_ix on public.compensation_records (employer_id) where status in ('owed','employer_marked_paid');
create index compensation_worker_ix on public.compensation_records (worker_id, status);

create table app_private.rescue_windows (user_id uuid not null, ist_day date not null, source_job_id uuid, expires_at timestamptz not null,
  primary key (user_id, ist_day));

-- ---------- ratings (no client SELECT at all: H-02) ----------
create table public.ratings (
  id uuid primary key default gen_random_uuid(),
  application_id uuid not null references public.applications(id), job_id uuid not null references public.jobs(id),
  rater_id uuid not null references public.profiles(id), ratee_id uuid not null references public.profiles(id),
  direction rating_direction not null, stars smallint not null check (stars between 1 and 5),
  tag_slug text references public.rating_tags(slug),
  created_at timestamptz not null default now(), visible_at timestamptz not null, reputation_applied_at timestamptz,
  unique (application_id, direction), check (rater_id <> ratee_id));
create index ratings_ratee_ix on public.ratings (ratee_id, visible_at);

-- ---------- safety ----------
create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id),
  target_type report_target not null, target_job_id uuid references public.jobs(id), target_user_id uuid references public.profiles(id),
  reason report_reason not null, details text check (char_length(details) <= 500),
  status report_status not null default 'open',
  counts_toward_hold boolean not null default false,    -- M-11: only aged, credible reporters count toward auto-hold
  reviewed_by uuid, resolution_note text, created_at timestamptz not null default now(), resolved_at timestamptz,
  check ((target_type = 'job' and target_job_id is not null and target_user_id is null)
      or (target_type = 'user' and target_user_id is not null and target_job_id is null)));
create unique index reports_dedupe_job  on public.reports (reporter_id, target_job_id)  where target_job_id  is not null;
create unique index reports_dedupe_user on public.reports (reporter_id, target_user_id) where target_user_id is not null;
create index reports_queue_ix on public.reports (created_at) where status in ('open','reviewing');
create table public.blocks (blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade, created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id), check (blocker_id <> blocked_id));
create index blocks_reverse_ix on public.blocks (blocked_id, blocker_id);

-- ---------- notifications, devices, saved searches ----------
create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  type notification_type not null, payload jsonb not null default '{}', dedupe_key text,
  created_at timestamptz not null default now(), read_at timestamptz,
  push push_state not null default 'pending', push_attempts smallint not null default 0,
  push_next_at timestamptz not null default now(), push_error text);
create unique index notifications_dedupe_ux on public.notifications (user_id, dedupe_key) where dedupe_key is not null;
create index notifications_inbox_ix on public.notifications (user_id, created_at desc);
create index notifications_outbox_ix on public.notifications (push_next_at) where push = 'pending';
create table app_private.device_tokens (token text primary key, user_id uuid not null references public.profiles(id) on delete cascade,
  platform text not null check (platform in ('android','ios')), app_version text, last_seen_at timestamptz not null default now());
create index device_tokens_user_ix on app_private.device_tokens (user_id);
create table public.saved_searches (                    -- S9 (feature flag off in pilot); RPC-only writes
  id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 40), category_slugs text[] not null default '{}',
  center extensions.geography(Point,4326) not null, radius_m integer not null check (radius_m between 1000 and 50000),
  within_days smallint not null default 7, pay_min_inr integer, notify boolean not null default true, created_at timestamptz not null default now());

-- ---------- private operational tables ----------
create table app_private.contact_reveals (id bigint generated always as identity primary key, viewer_id uuid not null, subject_id uuid not null,
  application_id uuid not null, via text not null default 'window' check (via in ('window','compensation')), created_at timestamptz not null default now());
create index contact_reveals_viewer_ix on app_private.contact_reveals (viewer_id, created_at desc);
create table app_private.rate_events (id bigint generated always as identity primary key, user_id uuid not null, action text not null,
  created_at timestamptz not null default now());
create index rate_events_ix on app_private.rate_events (user_id, action, created_at desc);
create table app_private.audit_log (id bigint generated always as identity primary key, actor_id uuid,
  actor_kind text not null check (actor_kind in ('admin','system','user')), action text not null, target_type text, target_id text,
  details jsonb not null default '{}', created_at timestamptz not null default now());   -- details: codes and ids only, never phones or prose (M-13, L-06)
create function app_private.audit_immutable() returns trigger language plpgsql as $$ begin raise exception 'audit_log is append-only'; end $$;
create trigger audit_no_update before update or delete on app_private.audit_log for each row execute function app_private.audit_immutable();
create trigger audit_no_truncate before truncate on app_private.audit_log for each statement execute function app_private.audit_immutable();  -- M-21.6
revoke truncate on app_private.audit_log from public;
create table app_private.screening_rules (id integer generated always as identity primary key, kind text not null check (kind in ('keyword','regex')),
  pattern text not null, lang text not null default 'any', severity smallint not null check (severity between 1 and 100),
  action text not null check (action in ('flag','hold','block')), note text, is_active boolean not null default true);
create table app_private.job_screening (job_id uuid primary key references public.jobs(id) on delete cascade, score smallint not null,
  decision text not null check (decision in ('clear','flag','hold','block')), matches jsonb not null default '[]', created_at timestamptz not null default now());
create table app_private.reserved_names (pattern text primary key);                     -- brands/government names (M-08)
create table app_private.deletion_ledger (user_id uuid primary key, requested_at timestamptz not null, purged_at timestamptz not null default now());
create table app_private.identity_flags (                -- H-07: keyed by HMAC(pepper, E.164). No raw phone is ever stored here.
  phone_hmac bytea not null, kind text not null check (kind in ('ban','minor_attempt','age_gate_fail','reliability_carry','comp_owed')),
  carry jsonb not null default '{}',                     -- aggregate counts only (e.g. no_shows, late_cancels, scored_events)
  created_at timestamptz not null default now(), expires_at timestamptz,
  primary key (phone_hmac, kind));                       -- one row per (phone, kind): a ban and an age-gate flag can coexist
create table app_private.sms_counters (phone_hmac bytea not null, window_start timestamptz not null, n integer not null default 0,   -- atomic hook counters (M-17.6)
  primary key (phone_hmac, window_start));
create table app_private.otp_challenges (                -- PLAN B for H-06 only (own the OTP). Unused unless the staging test fails.
  phone_hmac bytea primary key, code_hash bytea not null, attempts smallint not null default 0, expires_at timestamptz not null);
create table app_private.rpc_catalogue (                 -- the ONLY functions granted to `authenticated` in public
  name text primary key,
  status text not null check (status in ('written','spec_only')),   -- gate 9: 'written' must have a function, 'spec_only' must not
  slice text not null,                                              -- S0..S8 or 'Deferred'
  in_scope boolean not null default true);

-- ---------- RLS on every table, deny-all by default ----------
do $$
declare t record;
begin
  for t in select schemaname, tablename from pg_tables where schemaname in ('public','app_private') loop
    execute format('alter table %I.%I enable row level security', t.schemaname, t.tablename);
  end loop;
end $$;
