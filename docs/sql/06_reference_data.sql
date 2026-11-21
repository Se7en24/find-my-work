-- =====================================================================
-- FMW | ARCHITECTURE v0.3 | UNEXECUTED DESIGN DDL (never run)
-- Becomes supabase/migrations/20261121000600_reference_data.sql  (idempotent; safe in every environment)
-- Coordinates are APPROXIMATE town centroids for design purposes: founder/area owner must verify before pilot (REALITY_CHECK B-11).
-- Every tunable below is listed with its meaning in ARCHITECTURE.md "Canonical parameters". `on conflict do nothing`: a hosted admin's later edit is never overwritten.
-- =====================================================================
insert into app_private.app_config(key, value) values
 ('versions',    '{"terms_version":"0.1","privacy_version":"0.1","min_app_version":"0.1.0"}'),
 ('features',    '{"seeker_photos":false,"saved_searches":false,"household_type":true}'),
 ('limits',      '{"apply_per_day":30,"apply_pending_max":20,"apply_max_reapply":3,"accept_terms_per_day":5,"report_per_day":10,"block_per_day":50,"export_per_day":3}'),
 ('lifecycle',   '{"auto_complete_hours":72,"attendance_reminder_hours":[24,48],"correction_hours":48,"rating_window_days":7,"dispute_window_days":7,"max_open_disputes":2,"paid_reminder_days":3}'),
 ('jobs',        '{"min_lead_minutes_new":120,"min_lead_minutes_trusted":60,"max_horizon_days":60,"new_employer_max_hours":24,"new_employer_max_slots":5,"max_slots":100,
                   "backup_default":1,"backup_default_min_needed":3,"first_job_review":true,"new_employer_posts_per_day":2,"posts_per_day":5,"new_employer_active_jobs":3}'),
 ('contact',     '{"window_hours_after_end":48,"daily_distinct_cap_new":15,"daily_distinct_cap_established":60,"new_employer_gate":true}'),
 ('location',    '{"approx_radius_m":750,"offset_max_fraction":0.6,"band_km":2,"exact_after_end_hours":6,"place_reuse_m":50,"pilot_bbox":[9.30,76.30,9.95,76.95]}'),
 ('reminders',   '{"confirm_prompt_hours_before":28,"flag_grace_max_hours":6,"flag_min_before_start_minutes":30,"reminder_hours_before":3}'),
 ('reliability', '{"prior_good":4,"prior_total":5,"w_no_show":3.0,"w_late":2.0,"w_early":0.75,"credit_backup":0.25,
                   "decay_days":90,"decay_factor":0.5,"min_scored":3,"warn":0.60,"restrict":0.45,"pause":0.30,"pause_days":7,"excuse_window_days":30,
                   "late_cancel_hours":24,"free_withdraw_hours":2}'),
 ('cancel_tiers','{"tier1_hours":24,"tier2_hours":8,"tier3_hours":2,"pct2":25,"pct3":50,"cap_inr":300,"emergency_claims_per_90d":2,"unaccept_compensation":true}'),
 ('compensation','{"base":"pay_min_inr","hourly_max_hours":8,"contact_days":7,"auto_settle_days":7}'),
 ('rescue',      '{"trigger_hours":24,"min_lead_minutes":45,"radius_m":15000,"max_jobs":20}'),
 ('age_gate',    '{"min_age":18,"cooldown_days":30,"max_failures":3}')
on conflict (key) do nothing;

-- One list, aligned to PRODUCT_SPEC section 7 (REALITY_CHECK 3.14).
insert into public.categories(slug, admin_label, sort_order) values
 ('catering_waiter','Catering and waiter',10),('kitchen_helper','Kitchen helper',20),('workshop_assistant','Workshop assistant',30),('automotive_helper','Automotive helper',40),
 ('shop_assistant','Shop assistant',50),('delivery','Delivery',60),('event_staff','Event staff',70),('loading_unloading','Loading and unloading',80),
 ('farm_field','Farm and field work',90),('cleaning','Cleaning',100),('other','Other',200) on conflict do nothing;

insert into public.areas(name, centroid) values
 ('Kottayam',        st_setsrid(st_makepoint(76.5222, 9.5916), 4326)::geography), ('Changanassery', st_setsrid(st_makepoint(76.5410, 9.4442), 4326)::geography),
 ('Pala',            st_setsrid(st_makepoint(76.6850, 9.7140), 4326)::geography), ('Ettumanoor',    st_setsrid(st_makepoint(76.5600, 9.6700), 4326)::geography),
 ('Vaikom',          st_setsrid(st_makepoint(76.3960, 9.7498), 4326)::geography), ('Kanjirappally', st_setsrid(st_makepoint(76.7897, 9.5585), 4326)::geography)
on conflict (district, name) do nothing;

insert into public.rating_tags(slug, direction, admin_label) values
 ('punctual','employer_to_seeker','Punctual'),('hard_working','employer_to_seeker','Hard working'),('skilled','employer_to_seeker','Skilled'),('respectful','employer_to_seeker','Respectful'),
 ('paid_on_time','seeker_to_employer','Paid on time'),('clear_instructions','seeker_to_employer','Clear instructions'),('safe_workplace','seeker_to_employer','Safe workplace'),('respectful_emp','seeker_to_employer','Respectful')
on conflict do nothing;

-- Screening seeds (English + Manglish + Malayalam script). The founder/native speaker extends these; they are data, no deploy needed.
-- Phone-number rule (REALITY_CHECK_v0.2 section 6 item 9, fixed): the rule no longer matches dates or short digit groups. It needs an Indian mobile shape: optional +91, a first digit 6-9, then
-- exactly nine more digits with at most ONE separator between digits, and no digit directly before or after. "23-11-2026" (8 digits) and "Rs 9000 8000 7000" do not match;
-- "98765 43210", "+91 98765-43210" and "9876543210" do. Malayalam digits are mapped to ASCII before rules run (screen_text). A second rule holds any bare run of 10+ digits.
-- pgTAP fixtures: held = '98765 43210', '+91-98765-43210', 'call 9 8 7 6 5 4 3 2 1 0'; clear = 'Starts 23-11-2026, Rs 800 per day', '9 to 5, 2 helpers, 1500 rupees'.
insert into app_private.screening_rules(kind, pattern, severity, action, note) values
 ('regex','(?<!\d)(?:\+?91[\s.\-]?)?[6-9](?:[\s.\-]?\d){9}(?!\d)', 80, 'hold', 'Indian mobile number shape (dates and short groups do not match)'),
 ('regex','(?<!\d)\d{10,}(?!\d)', 80, 'hold', 'bare run of 10 or more digits'),
 ('regex','(wa\.me|t\.me|https?://|www\.)', 80, 'hold', 'link'),
 ('keyword','registration fee', 90, 'block', 'upfront money'), ('keyword','security deposit', 90, 'block', 'upfront money'),
 ('keyword','pay to join', 90, 'block', 'upfront money'), ('keyword','work from home earn', 70, 'hold', 'typical scam'),
 ('keyword','guaranteed income', 70, 'hold', 'typical scam'), ('keyword','whatsapp me', 70, 'hold', 'off-platform contact'),
 ('keyword','റജിസ്ട്രേഷൻ ഫീസ്', 90, 'block', 'Malayalam: registration fee'), ('keyword','paisa adakkanam', 60, 'flag', 'Manglish: must pay money')
on conflict do nothing;
insert into app_private.reserved_names(pattern) values ('govt'),('government'),('amazon'),('flipkart'),('kerala psc'),('police') on conflict do nothing;
