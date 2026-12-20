-- Slice 7 round 1 part 1: the in-app row that tells a reporter their report was looked at (own file: a new enum value cannot be used in the transaction that adds it).
--   report_outcome   payload kind = reviewed; a row only, never a push; it never says what was decided (UX: "we may not be able to tell you")
alter type notification_type add value if not exists 'report_outcome';
