import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/safety_providers.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/safety/safety_api.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/status_banner.dart';
import '../work/work_common.dart';

/// Who the Block offer after a report is for.
class BlockOffer {
  const BlockOffer({required this.userId, required this.name, required this.isEmployer});
  final String userId;
  final String name;
  final bool isEmployer;
}

String reasonLabel(AppLocalizations l, ReportReason r, {required bool job}) => switch (r) {
  ReportReason.scam => l.reportReasonScam,
  ReportReason.feeAsked => l.reportReasonFee,
  ReportReason.inappropriate => l.reportReasonInappropriate,
  ReportReason.underage => job ? l.reportReasonUnderageJob : l.reportReasonUnderagePerson,
  ReportReason.unpaid => l.reportReasonUnpaid,
  ReportReason.other => l.reportReasonOther,
};

/// A run of 8 or more digits, with single spaces or dashes between them: the sheet warns softly; the server scrubs.
final RegExp _phoneLike = RegExp(r'\d(?:[ -]?\d){7,}');

/// What [showReportSheet] ended with: Done, or the person chose to block as well.
enum ReportOutcome { sent, blockAsked }

/// S12 Report (UX 2): six reasons (Did not pay for workers only), an optional note of at most 300
/// characters, a confirmation that replaces the sheet. The answer never says whether the target exists,
/// is visible or was reported before. Nothing is queued offline.
class ReportSheet extends ConsumerStatefulWidget {
  const ReportSheet({
    super.key,
    required this.target,
    required this.targetId,
    required this.forWorker,
    this.preselect,
    this.blockOffer,
  });

  final ReportTarget target;
  final String targetId;

  /// The reporter is the worker: "Did not pay" is offered.
  final bool forWorker;
  final ReportReason? preselect;
  final BlockOffer? blockOffer;

  @override
  ConsumerState<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<ReportSheet> {
  ReportReason? _reason;
  final _note = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reason = widget.preselect;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _job => widget.target == ReportTarget.job;

  Future<void> _send() async {
    final reason = _reason;
    if (reason == null || _busy) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(safetyApiProvider).report(widget.target, widget.targetId, reason, note: _note.text);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _sent = true;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = switch (e.code) {
          ApiErrorCode.network => l.commonNoInternetKept,
          ApiErrorCode.rateLimited => l.reportErrLimit,
          _ => l.commonServerError,
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (_sent) {
      final offer = widget.blockOffer;
      return FmwSheetBody(
        title: l.reportDoneTitle,
        actions: [
          if (offer != null)
            FmwButton(
              label: l.reportBlockOfferYes,
              serious: true,
              onPressed: () => Navigator.of(context).pop(ReportOutcome.blockAsked),
            ),
          FmwButton(
            label: offer == null ? l.reportDone : l.reportBlockOfferNo,
            kind: offer == null ? FmwButtonKind.primary : FmwButtonKind.secondary,
            onPressed: () => Navigator.of(context).pop(ReportOutcome.sent),
          ),
        ],
        child: Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.reportDoneBody, style: FmwType.body),
              if (ref.watch(safetyHelpVisibleProvider))
                Align(
                  alignment: Alignment.centerLeft,
                  child: FmwButton(
                    label: l.reportNeedHelp,
                    kind: FmwButtonKind.text,
                    expand: false,
                    onPressed: () => context.push(Routes.safety),
                  ),
                ),
              if (offer != null) ...[
                const SizedBox(height: FmwSpacing.s3),
                Text(offer.isEmployer ? l.reportBlockOfferEmployer : l.reportBlockOfferPerson, style: FmwType.bodyStrong),
              ],
            ],
          ),
        ),
      );
    }

    final reasons = [
      for (final r in ReportReason.values)
        if (r != ReportReason.unpaid || widget.forWorker) r,
    ];
    final looksPhone = _phoneLike.hasMatch(_note.text);
    return FmwSheetBody(
      title: _job ? l.reportTitleJob : l.reportTitlePerson,
      actions: [
        if (_error != null) StatusBanner(message: _error!),
        FmwButton(
          label: l.reportSend,
          loading: _busy,
          onPressed: _reason == null ? null : _send,
        ),
        FmwButton(label: l.reportCancel, kind: FmwButtonKind.text, onPressed: _busy ? null : () => Navigator.of(context).pop()),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.reportHelp, style: FmwType.body),
          const SizedBox(height: FmwSpacing.s2),
          ReasonList<ReportReason>(
            groupLabel: l.reportHelp,
            options: reasons,
            labelOf: (r) => reasonLabel(l, r, job: _job),
            selected: _reason,
            onSelected: _busy ? null : (r) => setState(() => _reason = r),
          ),
          const SizedBox(height: FmwSpacing.s3),
          TextField(
            controller: _note,
            enabled: !_busy,
            maxLength: 300,
            maxLines: 4,
            minLines: 2,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(
              labelText: l.reportNoteLabel,
              helperText: l.reportNoteHint,
              helperMaxLines: 3,
              counterText: l.reportNoteCount(_note.text.characters.length),
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (looksPhone) ...[
            const SizedBox(height: FmwSpacing.s1),
            Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ExcludeSemantics(child: Icon(FmwIcons.info, size: 18, color: FmwColors.ink2)),
                  const SizedBox(width: FmwSpacing.s2),
                  Expanded(child: Text(l.reportNoteLooksPhone, style: FmwType.secondary)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Opens the sheet over the current screen (it closes by itself when the space is switched).
Future<ReportOutcome?> showReportSheet(
  BuildContext context, {
  required ReportTarget target,
  required String targetId,
  required bool forWorker,
  ReportReason? preselect,
  BlockOffer? blockOffer,
}) => showWorkSheet<ReportOutcome>(
  context,
  builder: (_) => ReportSheet(target: target, targetId: targetId, forWorker: forWorker, preselect: preselect, blockOffer: blockOffer),
);
