-- =====================================================================
-- FMW | Slice 5b-1 | part 1: notification types for the employer approval events (D30 results, D31 #7).
-- Own file on purpose: a new enum value cannot be used in the transaction that adds it (same reason as 20261124000100).
--   employer_approved      first approval or a re-check approved   payload kind = new | recheck
--   employer_refused       refused or a change refused             payload kind = new | recheck   (never the reason)
--   employer_call_missed   the team logged a call nobody answered  payload n = attempt number, kind = new | recheck
--   hiring_paused          the team paused new hiring              (never the reason)
--   hiring_resumed         hiring is open again                    row only, no push
-- =====================================================================
alter type notification_type add value if not exists 'employer_approved';
alter type notification_type add value if not exists 'employer_refused';
alter type notification_type add value if not exists 'employer_call_missed';
alter type notification_type add value if not exists 'hiring_paused';
alter type notification_type add value if not exists 'hiring_resumed';
