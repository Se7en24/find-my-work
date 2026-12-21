import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/feed/feed_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_sheet.dart';
import '../work/work_common.dart';
import 'package:go_router/go_router.dart';

/// "Sat 30 Dec" (IST): day and date, no time (UX 5.2).
String pauseDate(DateTime t) => FmwFormat.date(FmwFormat.ist(t));

/// The pause end the server puts in the error hint (epoch seconds).
DateTime? pauseFromHint(String? hint) {
  final s = int.tryParse(hint ?? '');
  return s == null ? null : DateTime.fromMillisecondsSinceEpoch(s * 1000, isUtc: true);
}

/// The line inside a greyed card or at the top of the Apply sheet, per server reason.
String blockedLine(AppLocalizations l, String reason, {DateTime? until}) => switch (reason) {
  BlockedReason.oneBooking => l.reliabCardLimit1,
  BlockedReason.shortNotice => l.reliabCardLimit24,
  _ => until == null ? l.reliabCardPaused : l.reliabPausedButton(pauseDate(until)),
};

/// "Not open to you right now" (one booking, start within 24 hours) or "Applications are paused":
/// the plain explanation and a way to My reliability. Never a score or a count.
Future<void> showBlockedSheet(BuildContext context, String reason, {DateTime? until}) {
  final l = AppLocalizations.of(context);
  final paused = reason == BlockedReason.paused;
  return showWorkSheet<void>(
    context,
    builder: (ctx) => FmwSheetBody(
      title: paused ? l.reliabApplyPausedTitle : l.reliabApplySheetTitle,
      actions: [
        FmwButton(
          label: l.reliabSeeMine,
          onPressed: () {
            final router = GoRouter.of(ctx);
            Navigator.of(ctx).pop();
            router.push(Routes.myReliability);
          },
        ),
        FmwButton(label: l.sheetClose, kind: FmwButtonKind.text, onPressed: () => Navigator.of(ctx).pop()),
      ],
      child: Text(
        paused
            ? (until == null ? l.reliabPausedSheetBodyNoDate : l.reliabPausedSheetBody(pauseDate(until)))
            : blockedLine(l, reason),
        style: FmwType.body,
      ),
    ),
  );
}

/// The "Cancels late" explanation (UX 4.3): what it means for the worker, never a count, a date or a job.
Future<void> showCancelsLateSheet(BuildContext context, LateReason? reason) {
  final l = AppLocalizations.of(context);
  return showWorkSheet<void>(
    context,
    builder: (ctx) => FmwSheetBody(
      title: l.cancelsLateTitle,
      actions: [FmwButton(label: l.sheetClose, onPressed: () => Navigator.of(ctx).pop())],
      child: Text(
        switch (reason) {
          LateReason.unsettledPay => l.cancelsLateBodyPay,
          LateReason.both => l.cancelsLateBodyBoth,
          _ => l.cancelsLateBody,
        },
        style: FmwType.body,
      ),
    ),
  );
}

const double reliabilityBigScale = 1.3;

bool bigText(BuildContext context) => MediaQuery.textScalerOf(context).scale(14) > 14 * reliabilityBigScale;

EdgeInsets get bannerMargin => const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s2);
