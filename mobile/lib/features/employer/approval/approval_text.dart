import 'package:intl/intl.dart';

import '../../../app/hiring.dart';
import '../../../core/format.dart';
import '../../../data/identity/models.dart';
import '../../../l10n/app_localizations.dart';

/// Words shared by the approval screens.

/// The status word on the Me row; null when posting is open.
String? hiringStatusWord(AppLocalizations l, HiringGate gate) => switch (gate) {
  HiringGate.open => null,
  HiringGate.waiting => l.approvalStatusWaiting,
  HiringGate.rejected => l.approvalStatusRejected,
  HiringGate.recheck => l.approvalStatusRecheck,
  HiringGate.recheckRejected => l.approvalStatusRecheckRejected,
  HiringGate.paused => l.approvalStatusPaused,
};

/// Why "Post job" is off.
String postOffReason(AppLocalizations l, HiringGate gate) =>
    gate == HiringGate.paused ? l.hiringPostReasonPaused : l.approvalPostReason;

/// "+91 98765 43210" for an Indian mobile number; anything else as it is.
String? ownPhoneText(String? e164) {
  if (e164 == null || e164.isEmpty) return null;
  final m = RegExp(r'^\+91(\d{5})(\d{5})$').firstMatch(e164);
  return m == null ? e164 : '+91 ${m[1]} ${m[2]}';
}

/// "Monday to Saturday, 9 AM to 6 PM" from the config, never from code.
String teamHoursText(AppLocalizations l, ApprovalConfig config) {
  // 1 January 2024 was a Monday.
  String day(int iso) => DateFormat('EEEE').format(DateTime(2024, 1, iso));
  String time(String hm) {
    final parts = hm.split(':');
    final h = int.tryParse(parts.first) ?? 0;
    final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return FmwFormat.time(DateTime(2000, 1, 1, h, m));
  }

  final days = [...config.days]..sort();
  final inARow = days.length > 2 && days.last - days.first == days.length - 1;
  final text = inARow
      ? l.approvalDaysRange(day(days.first), day(days.last))
      : days.map(day).reduce((a, b) => l.approvalListJoin(a, b));
  return l.approvalHoursValue(text, time(config.open), time(config.close));
}

/// The one fixed sentence per refusal code. The team's note is never shown.
String rejectionReason(AppLocalizations l, String? code, {required bool household, required bool canCall}) =>
    switch (code) {
      'wrong_details' => l.approvalReasonDetails,
      'wrong_place' => l.approvalReasonPlace,
      'cannot_confirm_business' || 'not_met' => household ? l.approvalReasonConfirmHome : l.approvalReasonConfirm,
      'unsuitable_business' => l.approvalReasonWork,
      'duplicate_account' => l.approvalReasonDuplicate,
      _ => canCall ? l.approvalReasonOtherCall : l.approvalReasonOther,
    };
