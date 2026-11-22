-- =====================================================================
-- FMW | PII change list (D22) | part 6: the audit_log details guard also catches a phone number written with spaces, dots or hyphens
-- ("98765 43210" is 10 digits). Separators are removed before the run-of-digits test; uuids stay exempt. Consequence: a date such as 2026-12-01 is also refused
-- (details are codes and ids, never prose or dates). Replaces app_private.audit_details_ok from part 1; the CHECK constraint on audit_log uses it by name.
-- =====================================================================
create or replace function app_private.audit_details_ok(p jsonb) returns boolean language plpgsql immutable as $$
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
      return char_length(p #>> '{}') <= 64 and regexp_replace(p #>> '{}', '[\s.()\-]', '', 'g') !~ '[0-9]{8,}';
    when 'number' then
      return (p #>> '{}') !~ '[0-9]{8,}';
    else null;
  end case;
  return true;
end $$;
