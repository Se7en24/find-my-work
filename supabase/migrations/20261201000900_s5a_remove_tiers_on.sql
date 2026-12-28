-- =====================================================================
-- FMW | Slice 5a round 1 backend | the switch (D29), kept in its OWN file so it can be reverted on its own.
-- Removing a confirmed worker less than 8 hours before the start (tiers 2 and 3) goes live: unaccept_worker records the compensation (or, for an emergency, the founder review),
-- get_remove_preview answers available = true, and the app no longer shows "Contact support" for these tiers. Everything it needs exists in the earlier 5a migrations:
-- my_compensation, the posting block with its amount, "I paid" and "I received it", exception B in the lists, the 7-day auto-settle, the founder review and its resolve function.
-- To go back: update app_private.app_config set value = value || '{"remove_tiers_2_3_enabled": false}' where key = 'cancel_tiers';
-- (new tier 2 and 3 removals answer REMOVAL_UNAVAILABLE again; records that already exist keep blocking until they are settled, auto-settled or decided).
-- =====================================================================
update app_private.app_config set value = value || '{"remove_tiers_2_3_enabled": true}', updated_at = now() where key = 'cancel_tiers';
