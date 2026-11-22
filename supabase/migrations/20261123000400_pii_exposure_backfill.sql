-- =====================================================================
-- FMW | PII change list (D22) | part 4: C10 applied to rows that already exist
-- An exact business pin is published only for a verified employer or after a moderator released the first job (app_private.may_expose_exact).
-- Rows written before that rule (local test data) are re-published as the per-place approximate centre; the exact point stays in the private tables.
-- =====================================================================
do $$
declare r record; v_rad int := (app_private.cfg('location') ->> 'approx_radius_m')::int;
begin
  for r in select ep.user_id, p.location from public.employer_profiles ep join app_private.employer_private p on p.user_id = ep.user_id
            where ep.location_exposure = 'exact' and not app_private.may_expose_exact(ep.user_id) loop
    update public.employer_profiles set public_location = app_private.place_centre(r.location, v_rad, r.user_id), location_exposure = 'approx', public_radius_m = v_rad, updated_at = now()
     where user_id = r.user_id;
  end loop;
  for r in select j.id, j.employer_id, jp.location from public.jobs j join app_private.job_private jp on jp.job_id = j.id
            where j.location_exposure = 'exact' and not app_private.may_expose_exact(j.employer_id) loop
    update public.jobs set public_location = app_private.place_centre(r.location, v_rad, r.employer_id), location_exposure = 'approx', public_radius_m = v_rad where id = r.id;
  end loop;
end $$;
