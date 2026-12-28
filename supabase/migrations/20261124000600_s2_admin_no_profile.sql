-- =====================================================================
-- FMW | Slice 2 backend | part 6: an admin signs in to the admin website with email + password + TOTP and has no app profile (a profile row only exists for
-- a confirmed phone), so assert_admin must not require an active app profile. The allow-list row (not revoked) at aal2 is the whole check.
-- =====================================================================
create or replace function app_private.assert_admin(p_min admin_role default 'moderator') returns uuid
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v uuid := app_private.uid();
begin
  if v is null or not app_private.is_admin(p_min) then raise exception 'FORBIDDEN' using errcode = 'PT403'; end if;
  return v;
end $$;
