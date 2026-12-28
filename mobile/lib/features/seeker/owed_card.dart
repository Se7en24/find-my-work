import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/work_providers.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/status_banner.dart';
import '../../widgets/status_pill.dart';
import '../work/contact_buttons.dart';
import '../work/work_common.dart';

/// K15 "Owed to you": one card per record (UX 2.20.7). All words and dates come
/// from the server. The Call and WhatsApp buttons show only when the server
/// says contact is open for this record (exception B); no number is held here.
class OwedCard extends ConsumerStatefulWidget {
  const OwedCard({super.key, required this.item, this.settledAmount, this.removed = false});

  final WorkerOwedItem item;

  /// Set right after the worker tapped "I received it" on this phone.
  final int? settledAmount;

  /// The employer removed this worker (instead of cancelling the whole job).
  final bool removed;

  @override
  ConsumerState<OwedCard> createState() => _OwedCardState();
}

class _OwedCardState extends ConsumerState<OwedCard> {
  Future<void> _received() async {
    final item = widget.item;
    await showWorkSheet<bool>(
      context,
      builder: (_) => _ReceivedSheet(recordId: item.recordId, amount: item.amountInr ?? 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final item = widget.item;
    final employer = item.employerName.isEmpty ? l.feedEmployerFallback : item.employerName;
    final when = item.jobStartAt == null ? '' : whenShort(item.jobStartAt!);
    final amount = item.amountInr ?? 0;
    final settled = widget.settledAmount != null || item.state == CompState.received;
    final auto = item.state == CompState.closedAutomatically;
    final open = item.state.isOpen && widget.settledAmount == null;

    final heading = widget.removed
        ? l.compWorkerRemoved(employer, item.jobTitle, when)
        : l.compWorkerCancelled(employer, item.jobTitle, when);

    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: FmwColors.card,
          borderRadius: BorderRadius.circular(FmwRadii.md),
          border: Border.all(color: FmwColors.hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.all(FmwSpacing.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(heading, style: FmwType.body),
              const SizedBox(height: FmwSpacing.s2),
              Align(
                alignment: Alignment.centerLeft,
                child: settled || auto
                    ? StatusPill(status: PillStatus.received, label: l.statusReceived)
                    : StatusPill(status: PillStatus.owed, label: l.statusOwed(amount)),
              ),
              const SizedBox(height: FmwSpacing.s2),
              if (open) ...[
                Text(l.compOwedLine, style: FmwType.bodyStrong),
                if (item.state == CompState.employerSaysPaid)
                  Padding(
                    padding: const EdgeInsets.only(top: FmwSpacing.s1),
                    child: Text(l.compEmployerSaysPaid(employer), style: FmwType.body),
                  ),
                if (item.contactAllowed) ...[
                  const SizedBox(height: FmwSpacing.s3),
                  ContactButtons(
                    applicationId: item.applicationId,
                    name: employer,
                    until: item.contactUntil,
                    dated: true,
                    onDenied: () => ref.read(compensationProvider.notifier).refresh(own: true),
                  ),
                ] else if (item.contactUntil != null)
                  Padding(
                    padding: const EdgeInsets.only(top: FmwSpacing.s2),
                    child: Text(l.compContactClosed, style: FmwType.secondary),
                  ),
                if (item.autoSettlesAt != null)
                  Padding(
                    padding: const EdgeInsets.only(top: FmwSpacing.s2),
                    child: Text(l.compWorkerAuto(whenDated(item.autoSettlesAt!)), style: FmwType.secondary),
                  ),
                if (item.canSettle) ...[
                  const SizedBox(height: FmwSpacing.s3),
                  FmwButton(label: l.compReceivedButton, onPressed: _received),
                ],
              ] else if (settled) ...[
                NoteRow(
                  text: l.compReceivedDone(widget.settledAmount ?? amount),
                  icon: FmwIcons.check,
                  color: FmwColors.success,
                ),
              ] else if (auto) ...[
                NoteRow(
                  text: l.compWorkerAutoClosed(item.settledAt == null ? when : whenDated(item.settledAt!)),
                  icon: FmwIcons.check,
                  color: FmwColors.success,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "Did you get Rs 200?" The tap changes the record; no payment is checked.
class _ReceivedSheet extends ConsumerStatefulWidget {
  const _ReceivedSheet({required this.recordId, required this.amount});
  final String recordId;
  final int amount;

  @override
  ConsumerState<_ReceivedSheet> createState() => _ReceivedSheetState();
}

class _ReceivedSheetState extends ConsumerState<_ReceivedSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _yes() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    final e = await ref.read(compensationProvider.notifier).confirmReceived(widget.recordId, widget.amount);
    if (!mounted) return;
    if (e == null) {
      // The job card behind the sheet stops saying "Owed".
      unawaited(ref.read(myJobsProvider.notifier).refresh(own: true));
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = switch (e.code) {
        ApiErrorCode.network => l.compErrOffline,
        ApiErrorCode.invalidState || ApiErrorCode.notFound => l.compErrState,
        _ => l.commonServerError,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PopScope(
      canPop: !_busy,
      child: FmwSheetBody(
        title: l.compReceivedTitle(widget.amount),
        actions: [
          if (_error != null) StatusBanner(message: _error!),
          FmwButton(label: l.compReceivedYes, loading: _busy, onPressed: _yes),
          FmwButton(
            label: l.compReceivedNo,
            kind: FmwButtonKind.secondary,
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          ),
        ],
        child: Text(l.compReceivedBody, style: FmwType.body),
      ),
    );
  }
}

/// The pinned group of K15 cards above the My Jobs chips. Shows the records
/// still to settle, plus the ones just settled on this phone until the next
/// refresh. Offline, it falls back to the worker's own saved amount.
class OwedStrip extends ConsumerWidget {
  const OwedStrip({super.key, required this.saved});

  /// The saved list's own owed rows (own amounts and words only), for offline.
  final List<MyApplication> saved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(compensationProvider);
    final jobs = ref.watch(myJobsProvider);
    final live = s.phase == LoadPhase.ready;
    final items = [
      for (final i in s.worker.items)
        if (i.state.isOpen || s.settledNow.containsKey(i.recordId)) i,
    ];
    if (live && items.isEmpty) return const SizedBox.shrink();
    if (!live) {
      if (s.phase == LoadPhase.loading) return const SizedBox.shrink();
      // Failed or offline: own saved amounts, or the plain line.
      if (saved.isEmpty) {
        return s.offline
            ? Padding(
                padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, 0, FmwSizes.screenMargin, FmwSpacing.s3),
                child: Text(l.compWorkerOffline, style: FmwType.secondary),
              )
            : const SizedBox.shrink();
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, 0, FmwSizes.screenMargin, FmwSpacing.s2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(l.compWorkerHeader, style: FmwType.title3)),
          const SizedBox(height: FmwSpacing.s2),
          if (live)
            for (final i in items) ...[
              OwedCard(
                item: i,
                settledAmount: s.settledNow[i.recordId],
                removed: jobs.byId(i.applicationId)?.closedReason == ClosedReason.removed,
              ),
              const SizedBox(height: FmwSpacing.s3),
            ]
          else
            for (final a in saved) ...[_SavedOwed(app: a), const SizedBox(height: FmwSpacing.s3)],
        ],
      ),
    );
  }
}

class _SavedOwed extends StatelessWidget {
  const _SavedOwed({required this.app});
  final MyApplication app;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final employer = app.employerName.isEmpty ? l.feedEmployerFallback : app.employerName;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: FmwColors.card,
        borderRadius: BorderRadius.circular(FmwRadii.md),
        border: Border.all(color: FmwColors.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(FmwSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.compWorkerCancelled(employer, app.title, whenShort(app.startAt)), style: FmwType.body),
            const SizedBox(height: FmwSpacing.s2),
            StatusPill(status: PillStatus.owed, label: l.statusOwed(app.compensationInr ?? 0)),
            const SizedBox(height: FmwSpacing.s2),
            Text(l.compOwedLine, style: FmwType.bodyStrong),
            const SizedBox(height: FmwSpacing.s1),
            Text(l.compWorkerOffline, style: FmwType.secondary),
          ],
        ),
      ),
    );
  }
}
