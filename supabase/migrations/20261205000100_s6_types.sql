-- Slice 6 round 1 part 1: the notification type for a dispute decision (own file: a new enum value cannot be used in the transaction that adds it).
--   dispute_resolved   payload kind = upheld | rejected; a row only (D32 #5 lists no push for it), never what the employer said
alter type notification_type add value if not exists 'dispute_resolved';
