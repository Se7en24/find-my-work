import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/feed_providers.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/work_providers.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/feed/feed_models.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/status_pill.dart';
import '../work/work_common.dart';
import '../reliability/reliability_parts.dart';
import 'apply_sheet.dart';

/// The K05 sticky bar (UX 2.19.2): the line above the button and one button.
/// Whether Apply is open is the server's `applications_open`; the app never
/// works out capacity or the cut-off itself.
class ApplyBar extends ConsumerWidget {
  const ApplyBar({super.key, this.detail});

  /// Null while the detail is loading: the button is there, dimmed, so nothing shifts.
  final JobDetail? detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final d = detail;
    String? line;
    Widget? pill;
    Widget? button;

    if (d == null) {
      button = FmwButton(label: l.workerJobApply, onPressed: null);
    } else {
      final mine = d.mine;
      final now = ref.watch(nowProvider);
      final job = d.job;
      final cancelled = d.jobStatus == 'cancelled';
      final ended = !job.endAt.isAfter(now);
      final started = !job.startAt.isAfter(now);
      final status = mine?.status;
      final open = d.applicationsOpen;

      void openBooking() => context.push(Routes.bookingPath(mine!.id));

      Future<void> apply() => showWorkSheet<void>(
        context,
        builder: (_) => ApplySheet(job: job, backup: job.isStandby),
      );

      // The server's word for a worker whose standing blocks this job (one booking, under 24 hours, paused).
      final blocked = job.blockedReason;
      final until = ref.watch(standingProvider).value?.pausedUntil;
      Widget applyButton({String? offReason}) {
        if (blocked != null && offReason == null) {
          return FmwButton(
            label: blocked == BlockedReason.paused
                ? (until == null ? l.reliabPausedButtonNoDate : l.reliabPausedButton(pauseDate(until)))
                : (job.isStandby ? l.workerJobApplyBackup : l.workerJobApply),
            kind: blocked == BlockedReason.paused ? FmwButtonKind.secondary : FmwButtonKind.primary,
            onPressed: () => showBlockedSheet(context, blocked, until: until),
          );
        }
        return FmwButton(
          label: job.isStandby && offReason == null ? l.workerJobApplyBackup : l.workerJobApply,
          disabledReason: offReason,
          onPressed: offReason == null ? apply : null,
        );
      }

      // A job that is over comes first: there is nothing left to do.
      if (mine != null && status != AppStatus.withdrawn && (cancelled || started)) {
        line = cancelled ? l.workerJobCancelledLine : (ended ? l.workerJobEndedLine : l.workerJobStartedLine);
        if (status == AppStatus.accepted || status == AppStatus.attended) {
          button = FmwButton(label: l.workerJobOpenBooking, onPressed: openBooking);
        }
      } else {
        switch (status) {
          case AppStatus.pending:
            line = l.workerJobAppliedLine;
            pill = StatusPill(status: PillStatus.pending, label: l.statusPending);
            button = FmwButton(
              label: l.workerJobWithdraw,
              kind: FmwButtonKind.secondary,
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                final done = await showWorkSheet<bool>(context, builder: (_) => WithdrawSheet(applicationId: mine!.id));
                if (done == true) {
                  ref.invalidate(jobDetailProvider(job.id));
                  showFmwSnackOn(messenger, l.withdrawDone);
                }
              },
            );
          case AppStatus.accepted || AppStatus.attended:
            line = l.workerJobConfirmedLine;
            button = FmwButton(label: l.workerJobOpenBooking, onPressed: openBooking);
          case AppStatus.backup:
            line = l.workerJobStandbyLine(mine!.standbyPosition ?? 1);
            button = FmwButton(label: l.workerJobOpenBooking, onPressed: openBooking);
          case AppStatus.rejected:
            line = l.workerJobNotSelected;
          case AppStatus.released:
            line = l.stubRemoved;
          case AppStatus.jobCancelled:
            line = l.workerJobCancelledLine;
          case AppStatus.noShow || AppStatus.unknown:
            line = l.workerJobClosedLine;
          case AppStatus.withdrawn || null:
            if (cancelled) {
              line = l.workerJobCancelledLine;
            } else if (!open) {
              line = l.workerJobClosedLine;
              button = applyButton(offReason: l.workerJobClosedLine);
            } else {
              if (job.isStandby) line = l.workerJobBackupLine;
              button = applyButton();
            }
        }
      }
    }

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: FmwColors.paper,
        border: Border(top: BorderSide(color: FmwColors.hairline)),
      ),
      child: ConstrainedBox(
        // At large text the bar scrolls its own content instead of covering the page.
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.45),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s3),
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (pill != null) ...[Align(alignment: Alignment.centerLeft, child: pill), const SizedBox(height: FmwSpacing.s1)],
                if (line != null) ...[Text(line, style: FmwType.secondary), const SizedBox(height: FmwSpacing.s2)],
                ?button,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
