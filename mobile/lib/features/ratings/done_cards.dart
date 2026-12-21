import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/work_providers.dart';
import '../../core/icons.dart';
import '../../core/mode.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/status_banner.dart';
import '../../app/safety_providers.dart';
import '../../data/safety/safety_api.dart';
import '../safety/safety_menu.dart';
import '../work/contact_buttons.dart';
import '../work/work_common.dart';
import 'dispute_sheet.dart';
import 'rating_sheet.dart';

BoxDecoration _cardDecoration(BuildContext context) =>
    BoxDecoration(color: context.fmw.accentTint, borderRadius: BorderRadius.circular(FmwRadii.md));

/// K14 "Did {place} pay you?" (UX 2). A note, not a check: the honesty line sits
/// right above the buttons. Yes is final; Not yet can become Yes; no reminder text here.
class PaidCard extends ConsumerStatefulWidget {
  const PaidCard({super.key, required this.app});
  final MyApplication app;

  @override
  ConsumerState<PaidCard> createState() => _PaidCardState();
}

class _PaidCardState extends ConsumerState<PaidCard> {
  bool _busy = false;
  String? _error;

  Future<void> _answer(bool yes) async {
    if (_busy) return;
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final api = ref.read(workApiProvider);
      if (yes) {
        await api.confirmPaid(widget.app.id);
      } else {
        await api.paidNotYet(widget.app.id);
      }
      await ref.read(myJobsProvider.notifier).refresh(own: true);
      if (!mounted) return;
      setState(() => _busy = false);
      showFmwSnackOn(messenger, l.paidSaved);
      if (!yes) {
        final fresh = ref.read(myJobsProvider).byId(widget.app.id) ?? widget.app;
        await showWorkSheet<void>(context, builder: (_) => PaidNotYetSheet(app: fresh));
      }
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.code == ApiErrorCode.network ? l.noInternetSend : l.paidError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final a = widget.app;
    final state = a.paidState ?? PaidState.none;
    final place = a.employerName.isEmpty ? l.feedEmployerFallback : a.employerName;
    final asking = state == PaidState.none;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: _cardDecoration(context),
        child: Padding(
          padding: const EdgeInsets.all(FmwSpacing.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state == PaidState.yes) ...[
                Row(
                  children: [
                    const ExcludeSemantics(child: Icon(FmwIcons.check, size: FmwSizes.icon, color: FmwColors.success)),
                    const SizedBox(width: FmwSpacing.s2),
                    Expanded(child: Semantics(liveRegion: true, child: Text(l.paidAnsweredYes, style: FmwType.bodyStrong))),
                  ],
                ),
              ] else ...[
                Semantics(header: true, child: Text(l.paidTitle(place), style: FmwType.title3)),
                const SizedBox(height: FmwSpacing.s1),
                Text(l.paidJobLine(a.title, whenShort(a.startAt)), style: FmwType.body),
                const SizedBox(height: FmwSpacing.s2),
                if (!asking) Text(l.paidAnsweredNotYet, style: FmwType.bodyStrong),
                Text(l.paidNote, style: FmwType.body),
                const SizedBox(height: FmwSpacing.s3),
                if (_error != null) ...[StatusBanner(message: _error!), const SizedBox(height: FmwSpacing.s2)],
                FmwButton(label: asking ? l.paidYes : l.paidYesNow, loading: _busy, onPressed: () => _answer(true)),
                if (asking) ...[
                  const SizedBox(height: FmwSpacing.s2),
                  FmwButton(label: l.paidNotYet, kind: FmwButtonKind.secondary, onPressed: _busy ? null : () => _answer(false)),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "Not paid yet?": call while the window is open, else the line that a way to report is coming.
class PaidNotYetSheet extends ConsumerWidget {
  const PaidNotYetSheet({super.key, required this.app});
  final MyApplication app;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reports = ref.watch(reportsOnProvider);
    final l = AppLocalizations.of(context);
    final place = app.employerName.isEmpty ? l.feedEmployerFallback : app.employerName;
    final until = app.contactExpiresAt;
    return FmwSheetBody(
      title: l.paidNotYetTitle,
      actions: [FmwButton(label: l.paidNotYetClose, kind: FmwButtonKind.secondary, onPressed: () => Navigator.of(context).pop())],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (app.contactAllowed) ...[
            Text(l.paidNotYetOpen(place, until == null ? '' : whenDated(until)), style: FmwType.body),
            const SizedBox(height: FmwSpacing.s3),
            ContactButtons(applicationId: app.id, name: place, until: until, dated: true),
          ] else if (reports) ...[
            // The Report button is on (slice 7): Did not pay is preselected, the person can still change it.
            Text(l.paidNotYetClosedReport, style: FmwType.body),
            const SizedBox(height: FmwSpacing.s3),
            FmwButton(
              label: l.paidReport,
              kind: FmwButtonKind.secondary,
              onPressed: () => runReportFlow(
                context,
                ref,
                target: ReportTarget.job,
                targetId: app.jobId,
                forWorker: true,
                preselect: ReportReason.unpaid,
              ),
            ),
          ] else
            Text(l.paidNotYetClosedSoon, style: FmwType.body),
          const SizedBox(height: FmwSpacing.s3),
          Text(l.paidNote, style: FmwType.body),
        ],
      ),
    );
  }
}

/// K10 "Rate {place}" and its answered and closed states.
class RateCard extends ConsumerWidget {
  const RateCard({super.key, required this.app});
  final MyApplication app;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final until = app.rateUntil;
    if (until == null) return;
    final place = app.employerName.isEmpty ? l.feedEmployerFallback : app.employerName;
    final result = await showRatingSheet(
      context,
      applicationId: app.id,
      subject: place,
      jobLine: l.paidJobLine(app.title, whenShort(app.startAt)),
      until: until,
      forWorker: true,
      reportJobId: app.jobId,
    );
    if (result == null) return;
    await ref.read(myJobsProvider.notifier).refresh(own: true);
    if (result == RatingResult.sent) showFmwSnackOn(messenger, l.rateSent(whenDated(until)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final place = app.employerName.isEmpty ? l.feedEmployerFallback : app.employerName;
    final until = app.rateUntil;
    final Widget body;
    if (app.rated) {
      body = Text(until == null ? l.rateCardDoneNoDate(place) : l.rateCardDone(place, whenDated(until)), style: FmwType.body);
    } else if (app.canRate && until != null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.rateCardCloses(whenDated(until)), style: FmwType.body),
          const SizedBox(height: FmwSpacing.s3),
          FmwButton(label: l.rateOpen, onPressed: () => _open(context, ref)),
        ],
      );
    } else {
      body = Text(l.rateCardClosed, style: FmwType.body);
    }
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: _cardDecoration(context),
        child: Padding(
          padding: const EdgeInsets.all(FmwSpacing.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(header: true, child: Text(l.rateCardTitle(place), style: FmwType.title3)),
              const SizedBox(height: FmwSpacing.s1),
              body,
            ],
          ),
        ),
      ),
    );
  }
}

/// The No-show part of K09: the dispute button, or what became of it.
class DisputeBlock extends ConsumerWidget {
  const DisputeBlock({super.key, required this.app});
  final MyApplication app;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    switch (app.disputeState) {
      case DisputeState.open:
        return NoteRow(text: l.disputeSent, icon: FmwIcons.hourglass, color: FmwColors.ink);
      case DisputeState.rejected:
        return NoteRow(text: l.disputeRejected, icon: FmwIcons.info, color: FmwColors.ink);
      case DisputeState.upheld || DisputeState.corrected:
        return const SizedBox.shrink();
      case null:
        if (!app.canDispute) return const SizedBox.shrink();
        return FmwButton(
          label: l.disputeOpen,
          kind: FmwButtonKind.secondary,
          onPressed: () async {
            final sent = await showDisputeSheet(context, app.id);
            if (sent == true) await ref.read(myJobsProvider.notifier).refresh(own: true);
          },
        );
    }
  }
}
