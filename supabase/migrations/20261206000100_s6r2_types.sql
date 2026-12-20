-- Slice 6 round 2 part 1: the in-app reliability step rows (own file: a new enum value cannot be used in the transaction that adds it).
--   reliability_step   payload kind = low | limited | good | back ("you can apply again"); a row only, never a push (D32 #5); no numbers, no reasons
alter type notification_type add value if not exists 'reliability_step';
