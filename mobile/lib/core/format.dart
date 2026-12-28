import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';

/// All number, money, date and time formatting lives here so a later locale
/// change (Malayalam is deferred, D5) touches one file. Design system 5.19, 5.20.
abstract final class FmwFormat {
  static const String nbsp = ' ';

  /// Indian digit grouping: 12,500 / 1,25,000.
  static String number(int value) => NumberFormat.decimalPattern('en_IN').format(value);

  /// "4 PM" or "9:30 AM" (12-hour, no leading zero, non-breaking space).
  static String time(DateTime t) {
    final raw = DateFormat('h:mm a').format(t);
    final cleaned = raw.replaceAll(RegExp(r'[   ]+(?=[AP]M)'), nbsp);
    return cleaned.replaceFirst(':00', '');
  }

  /// "Sat 23 Nov".
  static String date(DateTime t) => DateFormat('EEE d MMM').format(t);

  /// "Today", "Tomorrow" or "Sat 23 Nov" relative to [now].
  static String day(DateTime t, DateTime now, AppLocalizations l) {
    final d = DateTime(t.year, t.month, t.day);
    final n = DateTime(now.year, now.month, now.day);
    final diff = d.difference(n).inDays;
    if (diff == 0) return l.timeToday;
    if (diff == 1) return l.timeTomorrow;
    return date(t);
  }

  /// The wall clock of Kottayam (IST, UTC+5:30) for an instant, whatever the
  /// phone's time zone is. The result's fields are the IST fields (it is flagged
  /// UTC only so nothing shifts it again); use it with [time], [date], [day].
  static DateTime ist(DateTime t) => t.toUtc().add(const Duration(hours: 5, minutes: 30));

  /// `yyyy-MM-dd` of the fields of [t] (an IST calendar day when [t] came from [ist]).
  static String dayKey(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  /// "4 PM - 10 PM" (same AM/PM written on both ends).
  static String range(DateTime a, DateTime b) => '${time(a)} - ${time(b)}';
}
