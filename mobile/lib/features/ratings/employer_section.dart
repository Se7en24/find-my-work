import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/work_providers.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_ink_well.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/fmw_snackbar.dart';
import '../work/work_common.dart';
import 'rating_sheet.dart';

/// E07 after the job was marked complete (slice 6): "Paid confirmed x of y" with its
/// info sheet (no per-worker answers), the in-app note while a worker's dispute is
/// open in the 48 hour window, and "Rate your workers" for the Came workers.
class EmployerCompletedSection extends ConsumerWidget {
  const EmployerCompletedSection({super.key, required this.jobId, required this.jobTitle, required this.startAt, this.header});

  final String jobId;
  final String jobTitle;
  final DateTime startAt;
  final ApplicantJob? header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final state = ref.watch(applicantsProvider(jobId));
    final job = state.job ?? header;
    final paid = job?.paidConfirmed;
    final came = [
      for (final r in state.rows(ApplicantBucket.confirmed))
        if (r.status == AppStatus.attended || r.attendance == AttendanceOutcome.attended) r,
    ];
    DateTime? windowEnd;
    var disputed = false;
    for (final r in state.rows(ApplicantBucket.confirmed)) {
      if (r.disputed) {
        disputed = true;
        final u = r.canCorrectUntil;
        if (u != null && (windowEnd == null || u.isAfter(windowEnd))) windowEnd = u;
      }
    }
    final todo = [for (final r in came) if (r.canRate && r.rateUntil != null) r];

    Future<void> rateAll(ApplicantRow first) async {
      final messenger = ScaffoldMessenger.of(context);
      final queue = [first, ...todo.where((r) => r.applicationId != first.applicationId)];
      var sent = 0;
      DateTime? lastUntil;
      for (var i = 0; i < queue.length; i++) {
        final r = queue[i];
        if (!context.mounted) return;
        final result = await showRatingSheet(
          context,
          applicationId: r.applicationId,
          subject: r.displayName,
          jobLine: l.paidJobLine(jobTitle, whenShort(startAt)),
          until: r.rateUntil!,
          forWorker: false,
          progress: queue.length > 1 ? (n: i + 1, total: queue.length) : null,
        );
        if (result == RatingResult.sent) {
          sent++;
          lastUntil = r.rateUntil;
        }
        // Not now (null) ends the run; a closed or already-rated slot just moves on.
        if (result == null) break;
      }
      await ref.read(applicantsProvider(jobId).notifier).refresh(own: true);
      if (sent > 0 && lastUntil != null) showFmwSnackOn(messenger, l.rateSent(whenDated(lastUntil)));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (paid != null) ...[
          const SizedBox(height: FmwSpacing.s3),
          Row(
            children: [
              Expanded(child: Text(l.paidConfirmedLine(paid.confirmed, paid.total), style: FmwType.bodyStrong)),
              Semantics(
                button: true,
                label: l.paidConfirmedInfoOpen,
                excludeSemantics: true,
                onTap: () => _info(context),
                child: FmwInkWell(
                  onTap: () => _info(context),
                  overlay: FmwColors.pressOverlayOnLight,
                  builder: (context, _) => const SizedBox(
                    width: FmwSizes.tapTarget,
                    height: FmwSizes.tapTarget,
                    child: Icon(FmwIcons.info, size: FmwSizes.icon, color: FmwColors.ink2),
                  ),
                ),
              ),
            ],
          ),
          Text(l.paidEmployerHint, style: FmwType.secondary),
        ],
        if (disputed) ...[
          const SizedBox(height: FmwSpacing.s3),
          NoteRow(text: l.disputeEmployerNote(windowEnd == null ? '' : whenShort(windowEnd)), icon: FmwIcons.info, color: FmwColors.ink),
        ],
        if (came.isNotEmpty) ...[
          const SizedBox(height: FmwSpacing.s4),
          Semantics(header: true, child: Text(l.rateWorkersTitle, style: FmwType.title3)),
          const SizedBox(height: FmwSpacing.s2),
          for (final r in came) _WorkerRow(row: r, onRate: () => rateAll(r)),
        ],
      ],
    );
  }

  void _info(BuildContext context) {
    final l = AppLocalizations.of(context);
    showWorkSheet<void>(
      context,
      builder: (ctx) => FmwSheetBody(
        title: l.paidConfirmedInfoTitle,
        actions: [FmwButton(label: l.sheetClose, onPressed: () => Navigator.of(ctx).pop())],
        child: Text(l.paidConfirmedInfo, style: FmwType.body),
      ),
    );
  }
}

class _WorkerRow extends StatelessWidget {
  const _WorkerRow({required this.row, required this.onRate});
  final ApplicantRow row;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = row.canRate ? null : (row.rated ? l.rateRowDone : l.rateRowClosed);
    return Padding(
      padding: const EdgeInsets.only(bottom: FmwSpacing.s2),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: FmwSpacing.s3,
          runSpacing: FmwSpacing.s1,
          children: [
            Text(row.displayName, style: FmwType.bodyStrong),
            if (state != null) Text(state, style: FmwType.body) else FmwButton(label: l.rateRowRate, kind: FmwButtonKind.secondary, expand: false, onPressed: onRate),
          ],
        ),
      ),
    );
  }
}
