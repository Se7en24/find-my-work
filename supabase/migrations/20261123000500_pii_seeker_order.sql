-- =====================================================================
-- FMW | PII change list (D22) | part 5: skills and languages keep the order the user chose (duplicates removed), instead of being sorted.
-- Replaces app_private.write_seeker_profile from part 2 (same signature).
-- =====================================================================
create or replace function app_private.write_seeker_profile(p_uid uuid, p_skills text[], p_languages text[], p_bio text, p_area_id int, p_radius_km int) returns jsonb
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare v_sk text[]; v_lg text[]; v_r int := coalesce(p_radius_km, 10);
begin
  if cardinality(coalesce(p_skills, '{}')) > 12 or exists (select 1 from unnest(coalesce(p_skills, '{}')) s where s is null) then raise exception 'INVALID_SKILLS' using errcode = 'PT422'; end if;
  select coalesce(array_agg(s order by o), '{}') into v_sk from (select s, min(o) o from unnest(coalesce(p_skills, '{}')) with ordinality t(s, o) group by s) d;
  if exists (select 1 from unnest(v_sk) s where s not in (select slug from public.categories where is_active)) then raise exception 'INVALID_SKILLS' using errcode = 'PT422'; end if;
  if cardinality(coalesce(p_languages, '{}')) > 6 or exists (select 1 from unnest(coalesce(p_languages, '{}')) s where s is null) then raise exception 'INVALID_LANGUAGES' using errcode = 'PT422'; end if;
  select coalesce(array_agg(l order by o), '{}') into v_lg from (select l, min(o) o from unnest(coalesce(p_languages, '{}')) with ordinality t(l, o) group by l) d;
  if exists (select 1 from unnest(v_lg) l where l not in (select jsonb_array_elements_text(app_private.cfg('languages')))) then raise exception 'INVALID_LANGUAGES' using errcode = 'PT422'; end if;
  if p_bio is not null and char_length(p_bio) > 280 then raise exception 'INVALID_BIO' using errcode = 'PT422'; end if;      -- accepted for old callers, never stored (C5)
  if v_r not between 1 and 50 then raise exception 'INVALID_RADIUS' using errcode = 'PT422'; end if;
  if p_area_id is not null and not exists (select 1 from public.areas where id = p_area_id and is_active) then raise exception 'INVALID_AREA' using errcode = 'PT422'; end if;
  insert into public.seeker_profiles(user_id, skills, languages, home_area_id, radius_km)
  values (p_uid, v_sk, v_lg, p_area_id, v_r)
  on conflict (user_id) do update set skills = excluded.skills, languages = excluded.languages,
    home_area_id = excluded.home_area_id, radius_km = excluded.radius_km, updated_at = now();
  return jsonb_build_object('ok', true);
end $$;
