-- =====================================================================
-- FMW | Slice 2 backend | part 1: a notification type for a held job that was released (UX_FLOWS open question 39).
-- Own file on purpose: a new enum value cannot be used in the transaction that adds it. 'job_removed' already exists.
-- =====================================================================
alter type notification_type add value if not exists 'job_published';
