/// Date of birth rules of UX 2.1.5 (the server repeats the age rule).
enum DobCheck { incomplete, notADate, future, tooOld, ok }

DobCheck checkDob(String day, String month, String year, DateTime today) {
  if (day.isEmpty || month.isEmpty || year.length != 4) return DobCheck.incomplete;
  final d = int.parse(day);
  final m = int.parse(month);
  final y = int.parse(year);
  final dt = DateTime(y, m, d);
  if (d < 1 || m < 1 || m > 12 || dt.year != y || dt.month != m || dt.day != d) return DobCheck.notADate;
  final t = DateTime(today.year, today.month, today.day);
  if (dt.isAfter(t)) return DobCheck.future;
  if (y < today.year - 100) return DobCheck.tooOld;
  return DobCheck.ok;
}

/// The server's rule: under 18 when the date of birth is after (today minus 18
/// years). It works on the UTC date, so the caller passes `now.toUtc()`.
/// Feb 29 minus 18 years is Feb 28 when the target year has no Feb 29.
bool isAdult(DateTime dob, DateTime todayUtc) {
  final y = todayUtc.year - 18;
  final leap = (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;
  final day = todayUtc.month == 2 && todayUtc.day == 29 && !leap ? 28 : todayUtc.day;
  final cutoff = DateTime(y, todayUtc.month, day);
  return !DateTime(dob.year, dob.month, dob.day).isAfter(cutoff);
}
