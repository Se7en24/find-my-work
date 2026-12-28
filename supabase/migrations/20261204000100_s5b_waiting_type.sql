-- Slice 5b-1 follow-up part 1: the row-only "we got your details" / "checking your new details" alert. Own file: a new enum value cannot be used in the transaction that adds it.
--   employer_waiting   payload kind = new | recheck, never a reason; a row only, no push (D31 #7)
alter type notification_type add value if not exists 'employer_waiting';
