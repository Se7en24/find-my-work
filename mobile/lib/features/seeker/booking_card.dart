import 'package:flutter/material.dart';

import '../../app/work_providers.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_ink_well.dart';
import '../../widgets/job_text.dart';
import '../../widgets/money_text.dart';
import '../../widgets/status_pill.dart';
import '../../widgets/ticket_notch.dart';
import '../../widgets/when_text.dart';
import '../work/work_common.dart';

/// The status pill of an application: an icon and a word, a shape per state.
({PillStatus status, String label}) statusOf(AppLocalizations l, MyApplication a) {
  // Money still owed shows as the Owed pill (rupee icon, warning shape, the word and the amount).
  if (a.bucket == MyBucket.closed && a.isOwed) {
    return (status: PillStatus.owed, label: l.statusOwed(a.compensationInr ?? 0));
  }
  return switch (a.bucket) {
    MyBucket.confirmed => (status: PillStatus.confirmed, label: l.statusConfirmed),
    MyBucket.pending => (status: PillStatus.pending, label: l.statusPending),
    MyBucket.standby => (status: PillStatus.standby, label: l.statusStandby(a.standbyPosition ?? 1)),
    MyBucket.done => (status: PillStatus.done, label: l.statusDone),
    MyBucket.closed => (status: PillStatus.closed, label: l.statusClosed),
  };
}

/// The one neutral line of a closed application (UX 2.19.4). [own] is what this
/// phone did, for the two cases the server row cannot tell apart.
String closedLine(AppLocalizations l, MyApplication a, OwnClose? own) {
  if (a.status == AppStatus.jobCancelled || a.closedReason == ClosedReason.jobCancelled) {
    // The server flags only a booked worker with an amount, a review or a rescue day.
    if (a.compensationStatus == CompState.underReview) return l.stubCancelledReview;
    if (a.isOwed) return l.stubCancelledOwed;
    if (a.wasBooked) return l.stubCancelledBooked;
    return l.stubJobCancelled;
  }
  if (a.closedReason == ClosedReason.notNeeded) return l.stubBackupReleased;
  if (a.status == AppStatus.released || a.closedReason == ClosedReason.removed) {
    return a.isOwed ? l.stubRemovedOwed : l.stubRemoved;
  }
  return switch (a.status) {
    AppStatus.rejected => l.stubNotSelected,
    AppStatus.withdrawn => switch (own) {
      OwnClose.leftStandby => l.stubLeftStandby,
      OwnClose.cancelled => l.stubICancelled,
      null => l.stubWithdrew,
    },
    _ => a.jobStatus == 'cancelled' ? l.stubJobCancelled : l.stubJobEnded,
  };
}

/// The one line of a finished job (Done chip).
String doneLine(AppLocalizations l, MyApplication a) => switch (a.outcome) {
  AttendanceOutcome.attended => l.stubDonePresent,
  AttendanceOutcome.noShow => l.stubDoneNoShow,
  _ => l.stubDoneAuto,
};

/// Slice 6: the small answer and rating lines on a Done card (a tap opens K09).
List<String> doneExtras(AppLocalizations l, MyApplication a) {
  if (a.outcome == AttendanceOutcome.noShow) {
    return [if (a.disputeState == DisputeState.open) l.disputeSent];
  }
  if (a.outcome != AttendanceOutcome.attended) return const [];
  return [
    switch (a.paidState) {
      PaidState.none => l.doneAskPaid,
      PaidState.yes => l.doneSaidPaid,
      PaidState.notYet => l.doneSaidNotYet,
      null => null,
    }?? '',
    if (a.canRate) l.doneNotRated else if (a.rated) l.doneRated,
  ].where((s) => s.isNotEmpty).toList();
}

/// The stub lines under the ticket notch.
List<String> stubLines(AppLocalizations l, MyApplication a, DateTime now, OwnClose? own) {
  switch (a.bucket) {
    case MyBucket.pending:
      return [
        if (a.appliedAt != null) l.stubPending(agoText(l, now, a.appliedAt!)),
        if (a.jobStatus == 'filled') l.stubPendingFull,
      ];
    case MyBucket.confirmed:
      if (a.awaitingCompletion) return [l.stubAwaitingMark];
      return [
        if (a.movedUp && a.confirmedAt == null) l.stubPromoted,
        if (a.confirmedAt != null) l.stubConfirmedDone else if (a.canConfirm) l.stubConfirmedAsk,
      ];
    case MyBucket.standby:
      final n = a.standbyPosition ?? 1;
      return [n <= 1 ? l.stubStandbyFirst : l.stubStandbyN(n)];
    case MyBucket.done:
      return [doneLine(l, a), ...doneExtras(l, a)];
    case MyBucket.closed:
      final rescue = rescueText(l, a, now);
      return [closedLine(l, a, own), ?rescue];
  }
}

/// A My Jobs card: the job on top, the ticket notch, then the stub with the
/// status, one line and at most one button. The card reads as one stop; its
/// button is a separate action.
class BookingCard extends StatelessWidget {
  const BookingCard({
    super.key,
    required this.app,
    required this.now,
    required this.onOpen,
    this.own,
    this.updated = false,
    this.onConfirm,
    this.confirming = false,
    this.onWithdraw,
    this.onLeaveStandby,
    this.error,
  });

  final MyApplication app;
  final DateTime now;
  final VoidCallback onOpen;
  final OwnClose? own;
  final bool updated;
  final VoidCallback? onConfirm;
  final bool confirming;
  final VoidCallback? onWithdraw;
  final VoidCallback? onLeaveStandby;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final start = FmwFormat.ist(app.startAt);
    final end = FmwFormat.ist(app.endAt);
    final istNow = FmwFormat.ist(now);
    final pill = statusOf(l, app);
    final lines = stubLines(l, app, now, own);
    final employer = app.employerName.isEmpty ? l.feedEmployerFallback : app.employerName;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final summary = [
      app.title,
      employer,
      '${l.moneySemantics(FmwFormat.number(app.payInr))} ${app.payType.spoken(l)}',
      l.whenSemantics(FmwFormat.day(start, istNow, l), FmwFormat.time(start), FmwFormat.time(end)),
      ?app.areaName,
      pill.label,
      ...lines,
      if (updated) l.myJobsUpdated,
    ].join(', ');

    return DecoratedBox(
      decoration: BoxDecoration(
        color: FmwColors.card,
        borderRadius: BorderRadius.circular(FmwRadii.md),
        border: Border.all(color: FmwColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            label: summary,
            excludeSemantics: true,
            onTap: onOpen,
            child: FmwInkWell(
              onTap: onOpen,
              radius: FmwRadii.md,
              overlay: FmwColors.pressOverlayOnLight,
              builder: (context, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(FmwSpacing.s4, FmwSpacing.s4, FmwSpacing.s4, FmwSpacing.s2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(FmwIcons.forSlug(app.categorySlug), size: FmwSizes.iconCard),
                            const SizedBox(width: FmwSpacing.s3),
                            Expanded(
                              child: Text(
                                app.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: FmwType.title3,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: FmwSpacing.s2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: MoneyText(
                            amount: app.payInr,
                            period: app.payType.word(l),
                            semanticPeriod: app.payType.spoken(l),
                          ),
                        ),
                        const SizedBox(height: FmwSpacing.s1),
                        WhenText(start: start, end: end, now: istNow),
                        const SizedBox(height: FmwSpacing.s1),
                        // A household label already names its area ("Home in Kottayam").
                        Text(
                          app.areaName == null || employer.endsWith(app.areaName!)
                              ? employer
                              : '$employer, ${app.areaName}',
                          style: FmwType.secondary,
                        ),
                      ],
                    ),
                  ),
                  const TicketDivider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(FmwSpacing.s4, FmwSpacing.s2, FmwSpacing.s4, FmwSpacing.s3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: FmwSpacing.s3,
                          runSpacing: FmwSpacing.s1,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            // W07: the pill changes once when a standby place becomes confirmed.
                            AnimatedSwitcher(
                              duration: reduce ? Duration.zero : FmwMotion.sheet,
                              child: StatusPill(key: ValueKey(pill.status), status: pill.status, label: pill.label),
                            ),
                            if (app.bucket == MyBucket.done && app.disputeState == DisputeState.open)
                              StatusPill(status: PillStatus.waiting, label: l.underReviewShort),
                            if (updated)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const SizedBox(
                                    width: 8,
                                    height: 8,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(color: FmwColors.info, shape: BoxShape.circle),
                                    ),
                                  ),
                                  const SizedBox(width: FmwSpacing.s1),
                                  Text(l.myJobsUpdated, style: FmwType.secondaryStrong.copyWith(color: FmwColors.info)),
                                ],
                              ),
                          ],
                        ),
                        for (final line in lines) ...[
                          const SizedBox(height: FmwSpacing.s1),
                          Text(line, style: FmwType.body),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (onConfirm != null || onWithdraw != null || onLeaveStandby != null || error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(FmwSpacing.s4, 0, FmwSpacing.s4, FmwSpacing.s3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (error != null) ...[
                    Semantics(
                      liveRegion: true,
                      child: Text(error!, style: FmwType.body.copyWith(color: FmwColors.danger)),
                    ),
                    const SizedBox(height: FmwSpacing.s2),
                  ],
                  if (onConfirm != null)
                    FmwButton(
                      label: l.bookingComingButton,
                      hint: l.bookingComingHint,
                      loading: confirming,
                      onPressed: onConfirm,
                    ),
                  if (onWithdraw != null)
                    FmwButton(label: l.withdrawConfirm, kind: FmwButtonKind.secondary, onPressed: onWithdraw),
                  if (onLeaveStandby != null)
                    FmwButton(label: l.leaveStandby, kind: FmwButtonKind.text, onPressed: onLeaveStandby),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
