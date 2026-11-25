-- =====================================================================
-- FMW | Admin backend 2 | part 2: category functions (admin role only, fresh second factor, one transaction, audit with codes only, no label text in the audit row).
-- admin_upsert_category (S2) keeps its signature and answers (the existing site uses it) but now needs a fresh second factor too.
-- New: admin_create_category (fails CATEGORY_EXISTS, never overwrites), admin_rename_category (label only), admin_set_category_active ('other' stays: CATEGORY_PROTECTED),
-- admin_reorder_categories (the list must be exactly the current set of slugs, inactive ones included). The slug never changes (trigger categories_slug_immutable).
-- Errors: 403 FORBIDDEN | REAUTH_REQUIRED, 404 NOT_FOUND, 409 CATEGORY_EXISTS | CATEGORY_PROTECTED | INVALID_STATE (upsert only),
-- 422 INVALID_SLUG | INVALID_LABEL | INVALID_SORT | INVALID_PAYLOAD | INVALID_ORDER.
-- =====================================================================
create or replace function public.admin_upsert_category(p_slug text, p_label_en text, p_sort_order integer default null, p_is_active boolean default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh('admin'); v_label text := trim(p_label_en); v_created boolean; v_active boolean;
begin
  if p_slug is null or p_slug !~ '^[a-z0-9_]{2,40}$' or p_slug ~ '[0-9]{8,}' then raise exception 'INVALID_SLUG' using errcode = 'PT422'; end if;
  if v_label is null or char_length(v_label) not between 2 and 40 or v_label ~ '[[:cntrl:]]' then raise exception 'INVALID_LABEL' using errcode = 'PT422'; end if;
  if p_sort_order is not null and p_sort_order not between 0 and 30000 then raise exception 'INVALID_SORT' using errcode = 'PT422'; end if;
  if p_slug = 'other' and p_is_active is false then raise exception 'INVALID_STATE' using errcode = 'PT409'; end if;      -- the catch-all stays
  insert into public.categories(slug, admin_label, label_en, sort_order, is_active)
    values (p_slug, v_label, v_label, coalesce(p_sort_order, 100), coalesce(p_is_active, true))
  on conflict (slug) do update set label_en = excluded.label_en, sort_order = coalesce(p_sort_order, public.categories.sort_order),
                                   is_active = coalesce(p_is_active, public.categories.is_active)
  returning (xmax = 0), is_active into v_created, v_active;
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'upsert_category', 'category', p_slug, jsonb_build_object('created', v_created, 'active', v_active));
  return jsonb_build_object('ok', true, 'slug', p_slug, 'created', v_created, 'is_active', v_active);
end $$;

-- shared input checks (no echo)
create function app_private.assert_category_slug(p_slug text) returns void language plpgsql immutable set search_path = pg_temp as $$
begin if p_slug is null or p_slug !~ '^[a-z0-9_]{2,40}$' or p_slug ~ '[0-9]{8,}' then raise exception 'INVALID_SLUG' using errcode = 'PT422'; end if; end $$;
create function app_private.clean_category_label(p_label text) returns text language plpgsql immutable set search_path = pg_temp as $$
declare v text := trim(p_label);
begin if v is null or char_length(v) not between 2 and 40 or v ~ '[[:cntrl:]]' then raise exception 'INVALID_LABEL' using errcode = 'PT422'; end if; return v; end $$;

create function public.admin_create_category(p_slug text, p_label_en text, p_sort_order integer default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh('admin'); v_label text; v_sort integer;
begin
  perform app_private.assert_category_slug(p_slug);
  v_label := app_private.clean_category_label(p_label_en);
  if p_sort_order is not null and p_sort_order not between 0 and 30000 then raise exception 'INVALID_SORT' using errcode = 'PT422'; end if;
  lock table public.categories in share row exclusive mode;                                  -- serialises with reorder and other creates
  if exists (select 1 from public.categories where slug = p_slug) then raise exception 'CATEGORY_EXISTS' using errcode = 'PT409'; end if;
  v_sort := coalesce(p_sort_order, least(30000, coalesce((select max(sort_order) from public.categories where slug <> 'other'), 0) + 10));
  insert into public.categories(slug, admin_label, label_en, sort_order, is_active) values (p_slug, v_label, v_label, v_sort, true);
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'create_category', 'category', p_slug, jsonb_build_object('sort_order', v_sort));
  return jsonb_build_object('ok', true, 'slug', p_slug, 'created', true, 'sort_order', v_sort, 'is_active', true);
end $$;

create function public.admin_rename_category(p_slug text, p_label_en text) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh('admin'); v_label text; v_old text;
begin
  perform app_private.assert_category_slug(p_slug);
  v_label := app_private.clean_category_label(p_label_en);
  select label_en into v_old from public.categories where slug = p_slug for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if v_old = v_label then return jsonb_build_object('ok', true, 'slug', p_slug, 'changed', false); end if;
  update public.categories set label_en = v_label, admin_label = v_label where slug = p_slug;
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'rename_category', 'category', p_slug, '{}');
  return jsonb_build_object('ok', true, 'slug', p_slug, 'changed', true);
end $$;

create function public.admin_set_category_active(p_slug text, p_is_active boolean) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh('admin'); v_cur boolean;
begin
  perform app_private.assert_category_slug(p_slug);
  if p_is_active is null then raise exception 'INVALID_PAYLOAD' using errcode = 'PT422'; end if;
  select is_active into v_cur from public.categories where slug = p_slug for update;
  if not found then raise exception 'NOT_FOUND' using errcode = 'PT404'; end if;
  if p_slug = 'other' and p_is_active is false then raise exception 'CATEGORY_PROTECTED' using errcode = 'PT409'; end if;
  if v_cur = p_is_active then return jsonb_build_object('ok', true, 'slug', p_slug, 'is_active', p_is_active, 'changed', false); end if;
  update public.categories set is_active = p_is_active where slug = p_slug;
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'set_category_active', 'category', p_slug, jsonb_build_object('active', p_is_active));
  return jsonb_build_object('ok', true, 'slug', p_slug, 'is_active', p_is_active, 'changed', true);
end $$;

-- the whole list or nothing: p_slugs must hold every current slug (active or not) exactly once; positions become 10, 20, 30 ...
create function public.admin_reorder_categories(p_slugs text[]) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_admin uuid := app_private.assert_admin_fresh('admin'); v_n integer; v_changed integer;
begin
  if p_slugs is null or array_ndims(p_slugs) is distinct from 1 or array_position(p_slugs, null) is not null then raise exception 'INVALID_ORDER' using errcode = 'PT422'; end if;
  lock table public.categories in share row exclusive mode;
  v_n := (select count(*) from public.categories);
  if v_n > 3000 or cardinality(p_slugs) <> v_n or (select count(distinct s) from unnest(p_slugs) s) <> v_n
     or exists (select 1 from unnest(p_slugs) s where not exists (select 1 from public.categories c where c.slug = s)) then
    raise exception 'INVALID_ORDER' using errcode = 'PT422'; end if;
  with n as (select s.slug, (s.ord * 10)::smallint as so from unnest(p_slugs) with ordinality s(slug, ord)),
       u as (update public.categories c set sort_order = n.so from n where c.slug = n.slug and c.sort_order is distinct from n.so returning 1)
  select count(*) into v_changed from u;
  if v_changed = 0 then return jsonb_build_object('ok', true, 'changed', false, 'count', v_n); end if;
  insert into app_private.audit_log(actor_id, actor_kind, action, target_type, target_id, details)
    values (v_admin, 'admin', 'reorder_categories', 'category', null, jsonb_build_object('count', v_n, 'moved', v_changed));
  return jsonb_build_object('ok', true, 'changed', true, 'count', v_n);
end $$;

insert into app_private.rpc_catalogue(name, status, slice, in_scope) values
  ('admin_create_category','written','SA',true), ('admin_rename_category','written','SA',true),
  ('admin_set_category_active','written','SA',true), ('admin_reorder_categories','written','SA',true)
on conflict (name) do update set status = 'written';
select app_private.grant_rpc_catalogue();
