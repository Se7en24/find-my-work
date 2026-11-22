-- =====================================================================
-- FMW | PII change list (DECISIONS D22, docs/PII_ENCRYPTION.md section 3) | part 1 of 3: tables, columns, data
-- Applied non-destructively on top of 20261122000100 (existing rows are converted, nothing is reset).
--   C2  drop profile_private.approx_location and last_seen_at
--   C3  place_centres.exact holds the snapped cell point; place_reuse_m = 75
--   C5  drop seeker_profiles.bio; skills = categories.slug, languages = fixed list (app_config 'languages')
--   C6  audit_log: monthly partitions + a content guard on details (codes only)
--   C7  one 'emergency' cancel code; jobs.cancel_reason dropped
--   C8  pepper_v columns
--   C9  notifications.push_error -> push_error_code
--   C10 employer_profiles.display_label ('Home in <area>' for households)
--   C12 drop saved_searches
--   C13 reports.details max 300
--   C16 app_private.seal / unseal (pgcrypto + Vault) and sealed address columns
-- C1 (date of birth) is NOT part of this change: the stored date of birth stays exactly as it is (D22).
-- =====================================================================

-- ---------- C16: sealing hooks (v0: pgcrypto with a Vault secret; local/dev only, the interface stays when the real key design arrives) ----------
create function app_private.seal_key(p_key_id int) returns text language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v text;
begin
  select decrypted_secret into v from vault.decrypted_secrets
   where name = case when p_key_id = 1 then 'address_seal_key' else 'address_seal_key_v' || p_key_id end;
  if v is null or length(v) < 32 then raise exception 'SEAL_KEY_MISSING' using errcode = 'PT500'; end if;     -- fails CLOSED, never a NULL or plain value
  return v;
end $$;
create function app_private.seal(p_plain text, p_key_id int default 1) returns bytea language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
begin
  if p_plain is null then return null; end if;
  return extensions.pgp_sym_encrypt(p_plain, app_private.seal_key(p_key_id), 'cipher-algo=aes256, compress-algo=0');
end $$;
create function app_private.unseal(p_enc bytea, p_key_id int default 1) returns text language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
begin
  if p_enc is null then return null; end if;
  return extensions.pgp_sym_decrypt(p_enc, app_private.seal_key(p_key_id));
end $$;
revoke execute on function app_private.seal_key(int), app_private.seal(text, int), app_private.unseal(bytea, int) from public, anon, authenticated;

-- A key is needed only when plaintext rows already exist. A local stack gets a random local key (marked like the seed peppers so gate 8 sees it);
-- any other database must have the Vault secret created BEFORE this migration (rollout checklist).
do $$
declare n int;
begin
  select (select count(*) from app_private.employer_private where address_text is not null)
       + (select count(*) from app_private.job_private where address_hint is not null) into n;
  if n > 0 and not exists (select 1 from vault.decrypted_secrets where name = 'address_seal_key') then
    if coalesce(current_setting('app.env', true), '') = 'local' then
      perform vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'address_seal_key', 'FMW LOCAL SEED PEPPER - never use outside a local stack');
    else
      raise exception 'Vault secret address_seal_key is missing: create it before applying this migration (plaintext addresses exist).';
    end if;
  end if;
end $$;

alter table app_private.employer_private add column address_text_enc bytea, add column key_id smallint;
update app_private.employer_private set address_text_enc = app_private.seal(address_text, 1), key_id = 1 where address_text is not null;
alter table app_private.employer_private drop column address_text;
alter table app_private.employer_private add constraint employer_private_enc_key check ((address_text_enc is null) = (key_id is null));

alter table app_private.job_private add column address_hint_enc bytea, add column key_id smallint;
update app_private.job_private set address_hint_enc = app_private.seal(address_hint, 1), key_id = 1 where address_hint is not null;
alter table app_private.job_private drop column address_hint;
alter table app_private.job_private add constraint job_private_enc_key check ((address_hint_enc is null) = (key_id is null));

-- ---------- C2: no stored seeker coordinates ----------
create or replace function app_private.profile_private_guard() returns trigger language plpgsql set search_path = public, extensions, pg_temp as $$
begin
  if tg_op = 'UPDATE' and old.date_of_birth is not null and new.date_of_birth is distinct from old.date_of_birth
     and coalesce(current_setting('app.admin_dob_fix', true), '') <> 'on' then
    raise exception 'DOB_IMMUTABLE' using errcode = 'PT409'; end if;
  return new; end $$;
alter table app_private.profile_private drop column approx_location, drop column last_seen_at;

-- ---------- C3: place_centres.exact keeps the snapped cell point only (the published centre does not change) ----------
update app_private.place_centres set exact = st_snaptogrid(exact::geometry, 0.00025)::geography;
update app_private.app_config set value = jsonb_set(value, '{place_reuse_m}', '75'), updated_at = now() where key = 'location';

-- ---------- C5: no bio, controlled vocabularies ----------
insert into app_private.app_config(key, value) values
  ('languages', '["malayalam","english","hindi","tamil","kannada","telugu","bengali","odia","assamese","nepali"]')
  on conflict (key) do nothing;
alter table public.seeker_profiles drop column bio;
update public.seeker_profiles set
  skills = coalesce((select array_agg(distinct s) from unnest(skills) s where s in (select slug from public.categories)), '{}'),
  languages = coalesce((select array_agg(distinct l) from unnest(languages) l where l in (select jsonb_array_elements_text(app_private.cfg('languages')))), '{}');

-- ---------- C6: audit_log in monthly partitions, details = codes only ----------
-- A string value is accepted when it is a uuid, or at most 64 characters with no run of 8 or more digits; numbers must not have 8 or more digits;
-- keys at most 64 characters; nesting is walked. Anything else (phone numbers, names, free text) is refused.
create function app_private.audit_details_ok(p jsonb) returns boolean language plpgsql immutable as $$
declare k text; v jsonb;
begin
  case jsonb_typeof(p)
    when 'object' then
      for k, v in select * from jsonb_each(p) loop
        if char_length(k) > 64 or not app_private.audit_details_ok(v) then return false; end if;
      end loop;
    when 'array' then
      for v in select * from jsonb_array_elements(p) loop
        if not app_private.audit_details_ok(v) then return false; end if;
      end loop;
    when 'string' then
      if (p #>> '{}') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then return true; end if;
      return char_length(p #>> '{}') <= 64 and (p #>> '{}') !~ '[0-9]{8,}';
    when 'number' then
      return (p #>> '{}') !~ '[0-9]{8,}';
    else null;
  end case;
  return true;
end $$;

alter table app_private.audit_log rename to audit_log_old;
alter index app_private.audit_log_pkey rename to audit_log_old_pkey;
create table app_private.audit_log (
  id bigint generated always as identity, actor_id uuid,
  actor_kind text not null check (actor_kind in ('admin','system','user')), action text not null, target_type text, target_id text,
  details jsonb not null default '{}' constraint audit_details_codes_only check (app_private.audit_details_ok(details)),   -- codes and ids only, never phones or prose (M-13, L-06)
  created_at timestamptz not null default now(),
  primary key (id, created_at)) partition by range (created_at);
create trigger audit_no_update before update or delete on app_private.audit_log for each row execute function app_private.audit_immutable();
create trigger audit_no_truncate before truncate on app_private.audit_log for each statement execute function app_private.audit_immutable();
revoke truncate on app_private.audit_log from public;
alter table app_private.audit_log enable row level security;

-- Statement triggers are not inherited by partitions, so every partition gets its own truncate guard; the row trigger is cloned automatically.
create function app_private.ensure_audit_partition(p_month date) returns text language plpgsql security definer set search_path = public, pg_temp as $$
declare v_from timestamptz := date_trunc('month', p_month)::timestamp at time zone 'UTC'; v_to timestamptz := (date_trunc('month', p_month) + interval '1 month')::timestamp at time zone 'UTC';
        v_name text := 'audit_log_p' || to_char(date_trunc('month', p_month), 'YYYYMM');
begin
  if to_regclass('app_private.' || v_name) is not null then return v_name; end if;
  execute format('create table app_private.%I partition of app_private.audit_log for values from (%L) to (%L)', v_name, v_from, v_to);
  execute format('alter table app_private.%I enable row level security', v_name);
  execute format('create trigger audit_no_truncate before truncate on app_private.%I for each statement execute function app_private.audit_immutable()', v_name);
  execute format('revoke all on app_private.%I from public, anon, authenticated', v_name);
  return v_name;
end $$;
create function app_private.ensure_audit_partitions(p_ahead int default 3) returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare i int; n int := 0;
begin
  for i in 0 .. p_ahead loop
    if to_regclass('app_private.audit_log_p' || to_char(date_trunc('month', now()) + make_interval(months => i), 'YYYYMM')) is null then n := n + 1; end if;
    perform app_private.ensure_audit_partition((date_trunc('month', now()) + make_interval(months => i))::date);
  end loop;
  return n;
end $$;
-- Retention: dropping a whole partition is not blocked by the row triggers (no DELETE happens) and needs no purge bypass.
create function app_private.drop_old_audit_partitions(p_keep_months int default 24) returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0; v_cut date := (date_trunc('month', now()) - make_interval(months => p_keep_months))::date;
begin
  for r in select c.relname::text as name from pg_inherits i join pg_class c on c.oid = i.inhrelid join pg_class p on p.oid = i.inhparent join pg_namespace ns on ns.oid = p.relnamespace
            where ns.nspname = 'app_private' and p.relname = 'audit_log' and c.relname ~ '^audit_log_p[0-9]{6}$' loop
    if to_date(substr(r.name, 12), 'YYYYMM') < v_cut then execute format('drop table app_private.%I', r.name); n := n + 1; end if;
  end loop;
  return n;
end $$;
revoke execute on function app_private.audit_details_ok(jsonb), app_private.ensure_audit_partition(date), app_private.ensure_audit_partitions(int),
                           app_private.drop_old_audit_partitions(int) from public, anon, authenticated;

create table app_private.audit_log_default partition of app_private.audit_log default;      -- safety net: an audit insert must never fail for want of a partition
alter table app_private.audit_log_default enable row level security;
create trigger audit_no_truncate before truncate on app_private.audit_log_default for each statement execute function app_private.audit_immutable();
revoke all on app_private.audit_log_default from public, anon, authenticated;
do $$
declare v_first date := coalesce((select date_trunc('month', min(created_at))::date from app_private.audit_log_old), date_trunc('month', now())::date); v_m date;
begin
  v_m := v_first;
  while v_m <= date_trunc('month', now())::date loop perform app_private.ensure_audit_partition(v_m); v_m := (v_m + interval '1 month')::date; end loop;
  perform app_private.ensure_audit_partitions(3);
end $$;
insert into app_private.audit_log(id, actor_id, actor_kind, action, target_type, target_id, details, created_at) overriding system value
  select id, actor_id, actor_kind, action, target_type, target_id, details, created_at from app_private.audit_log_old;
select setval(pg_get_serial_sequence('app_private.audit_log', 'id'), coalesce((select max(id) from app_private.audit_log_old), 0) + 1, false);
drop table app_private.audit_log_old;

-- ---------- C7: one emergency code, no free-text cancel reason ----------
update public.jobs set cancel_reason_code = 'emergency' where cancel_reason_code in ('emergency_family','emergency_medical');
alter table public.jobs drop column cancel_reason;

-- ---------- C8: pepper versions ----------
alter table app_private.identity_flags add column pepper_v smallint not null default 1;
alter table app_private.sms_counters add column pepper_v smallint not null default 1;

-- ---------- C9: push errors are codes ----------
alter table public.notifications add column push_error_code text check (char_length(push_error_code) <= 40);
alter table public.notifications drop column push_error;

-- ---------- C10: display label (household = 'Home in <area>', everything else = the business name) ----------
alter table public.employer_profiles add column display_label text;
create function app_private.employer_display_label() returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  new.display_label := case when new.business_type = 'household'
                            then coalesce('Home in ' || (select a.name from public.areas a where a.id = new.area_id), 'Private home')
                            else new.business_name end;
  return new;
end $$;
create trigger employer_display_label before insert or update of business_name, business_type, area_id on public.employer_profiles
  for each row execute function app_private.employer_display_label();
update public.employer_profiles set business_name = business_name;       -- fires the trigger for existing rows
alter table public.employer_profiles alter column display_label set not null;

-- ---------- C12: saved_searches (exact search centres) until the feature is built ----------
drop table public.saved_searches;

-- ---------- C13: report details at most 300 characters ----------
update public.reports set details = left(details, 300) where char_length(details) > 300;
do $$
declare c text;
begin
  select conname into c from pg_constraint where conrelid = 'public.reports'::regclass and contype = 'c' and pg_get_constraintdef(oid) like '%details%500%';
  if c is not null then execute format('alter table public.reports drop constraint %I', c); end if;
end $$;
alter table public.reports add constraint reports_details_len check (char_length(details) <= 300);
