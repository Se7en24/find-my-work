import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/safety_providers.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/safety/safety_api.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_snackbar.dart';
import 'block_sheet.dart';

export 'block_sheet.dart' show WorkerBooking;
import 'report_sheet.dart';

/// One entry of the "More options" menu.
class SafetyEntry {
  const SafetyEntry(this.label, this.onSelected);
  final String label;
  final VoidCallback onSelected;
}

/// The three dots of a title bar (UX 3.1): the only way in to Report and Block, never a swipe, never a button
/// on a list. 48 dp, read as "More options for {title}". Nothing is drawn when there are no entries.
class SafetyMenuButton extends StatelessWidget {
  const SafetyMenuButton({super.key, required this.title, required this.entries});

  final String title;
  final List<SafetyEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    return Semantics(
      container: true,
      label: l.reportMoreOptions(title),
      child: PopupMenuButton<int>(
        tooltip: l.reportMoreOptions(title),
        icon: const Icon(FmwIcons.more, size: FmwSizes.icon, color: FmwColors.ink),
        iconSize: FmwSizes.icon,
        constraints: const BoxConstraints(minWidth: 220),
        onSelected: (i) => entries[i].onSelected(),
        itemBuilder: (_) => [
          for (var i = 0; i < entries.length; i++)
            PopupMenuItem<int>(
              value: i,
              height: FmwSizes.tapTarget,
              child: Text(entries[i].label, style: FmwType.body),
            ),
        ],
      ),
    );
  }
}

/// The server's switches (`features.reports`, `features.blocks`) as one pair.
({bool reports, bool blocks}) safetyFlags(WidgetRef ref) => (reports: ref.watch(reportsOnProvider), blocks: ref.watch(blocksOnProvider));

/// Report a job or a person; the confirmation may lead on to Block.
Future<void> runReportFlow(
  BuildContext context,
  WidgetRef ref, {
  required ReportTarget target,
  required String targetId,
  required bool forWorker,
  ReportReason? preselect,
  BlockOffer? blockOffer,
  Future<void> Function(String userId, String name)? onBlockAsked,
}) async {
  final outcome = await showReportSheet(
    context,
    target: target,
    targetId: targetId,
    forWorker: forWorker,
    preselect: preselect,
    blockOffer: blockOffer,
  );
  if (outcome == ReportOutcome.blockAsked && blockOffer != null && onBlockAsked != null) {
    await onBlockAsked(blockOffer.userId, blockOffer.name);
  }
}

/// Block flow with its snackbar and the refresh; true when blocked.
Future<bool> runBlockFlow(
  BuildContext context,
  WidgetRef ref, {
  required String userId,
  required String name,
  WorkerBooking? workerBooking,
  String? costApplicationId,
  bool bookingStarted = false,
}) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final done = await showBlockSheet(
    context,
    userId: userId,
    name: name,
    workerBooking: workerBooking,
    costApplicationId: costApplicationId,
    bookingStarted: bookingStarted,
  );
  if (!done) return false;
  refreshAfterBlock(ref);
  showFmwSnackOn(messenger, l.blockDone(name));
  return true;
}

/// The menu of a job screen (K05, K09): Report this job, Report this employer, Block this employer. The person
/// items need the employer's id; without it only the job can be reported.
class JobSafetyMenu extends ConsumerWidget {
  const JobSafetyMenu({
    super.key,
    required this.jobId,
    required this.title,
    required this.employerName,
    this.employerId,
    this.booking,
    this.onBlocked,
  });

  final String jobId;
  final String title;
  final String employerName;
  final String? employerId;
  /// The worker's own Confirmed booking with this employer (its effect is shown in the block sheet).
  final WorkerBooking? booking;

  /// Called after the employer was blocked (the screen leaves; the job is gone for this person).
  final VoidCallback? onBlocked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final f = safetyFlags(ref);
    final emp = employerId;
    final name = employerName.isEmpty ? l.feedEmployerFallback : employerName;
    final offer = emp != null && f.blocks ? BlockOffer(userId: emp, name: name, isEmployer: true) : null;

    Future<void> block() async {
      final ok = await runBlockFlow(context, ref, userId: emp!, name: name, workerBooking: booking);
      if (ok) onBlocked?.call();
    }

    Future<void> report(ReportTarget t, String id) => runReportFlow(
      context,
      ref,
      target: t,
      targetId: id,
      forWorker: true,
      blockOffer: offer,
      onBlockAsked: (_, _) async {
        final ok = await runBlockFlow(context, ref, userId: emp!, name: name, workerBooking: booking);
        if (ok) onBlocked?.call();
      },
    );

    return SafetyMenuButton(
      title: title,
      entries: [
        if (f.reports) SafetyEntry(l.reportMenuJob, () => report(ReportTarget.job, jobId)),
        if (f.reports && emp != null) SafetyEntry(l.reportMenuEmployer, () => report(ReportTarget.user, emp)),
        if (f.blocks && emp != null) SafetyEntry(l.blockMenuEmployer, block),
      ],
    );
  }
}

/// The menu on an applicant or confirmed worker (employer side): Report this person, Block this person. Needs
/// the worker's id. A Confirmed booking shows its cost in the block sheet before the button works.
class PersonSafetyMenu extends ConsumerWidget {
  const PersonSafetyMenu({super.key, required this.userId, required this.name, this.costApplicationId, this.bookingStarted = false, this.onBlocked});

  final String? userId;
  final String name;
  final String? costApplicationId;

  /// The Confirmed booking with this person is on a job that has started: nothing changes for it.
  final bool bookingStarted;
  final VoidCallback? onBlocked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final f = safetyFlags(ref);
    final id = userId;
    if (id == null) return const SizedBox.shrink();
    final offer = f.blocks ? BlockOffer(userId: id, name: name, isEmployer: false) : null;

    Future<void> block() async {
      final ok = await runBlockFlow(context, ref, userId: id, name: name, costApplicationId: costApplicationId, bookingStarted: bookingStarted);
      if (ok) onBlocked?.call();
    }

    return SafetyMenuButton(
      title: name,
      entries: [
        if (f.reports)
          SafetyEntry(
            l.reportMenuPerson,
            () => runReportFlow(
              context,
              ref,
              target: ReportTarget.user,
              targetId: id,
              forWorker: false,
              blockOffer: offer,
              onBlockAsked: (_, _) async {
                final ok = await runBlockFlow(context, ref, userId: id, name: name, costApplicationId: costApplicationId, bookingStarted: bookingStarted);
                if (ok) onBlocked?.call();
              },
            ),
          ),
        if (f.blocks) SafetyEntry(l.blockMenuPerson, block),
      ],
    );
  }
}
