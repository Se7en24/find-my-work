import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/work_providers.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/status_banner.dart';
import '../work/work_common.dart';

String disputeReasonLabel(AppLocalizations l, DisputeReason r) => switch (r) {
  DisputeReason.there => l.disputeReasonThere,
  DisputeReason.sentAway => l.disputeReasonSent,
  DisputeReason.wrongPerson => l.disputeReasonWrong,
  DisputeReason.other => l.disputeReasonOther,
};

/// Pops true when the dispute was sent.
Future<bool?> showDisputeSheet(BuildContext context, String applicationId) =>
    showWorkSheet<bool>(context, dismissible: false, builder: (_) => DisputeSheet(applicationId: applicationId));

/// Dispute a No-show (UX 6.2): a fixed reason (optional, pick one), once per slot,
/// "You can only dispute once" before the button. No free text, never queued.
class DisputeSheet extends ConsumerStatefulWidget {
  const DisputeSheet({super.key, required this.applicationId});
  final String applicationId;

  @override
  ConsumerState<DisputeSheet> createState() => _DisputeSheetState();
}

class _DisputeSheetState extends ConsumerState<DisputeSheet> {
  DisputeReason? _reason;
  bool _busy = false;
  bool _done = false;
  String? _error;

  Future<void> _send() async {
    if (_busy) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(workApiProvider).disputeAttendance(widget.applicationId, _reason);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        switch (e.code) {
          case ApiErrorCode.tooManyDisputes:
            _error = l.disputeTooMany;
          case ApiErrorCode.notFound || ApiErrorCode.invalidState:
            _error = l.disputeClosed;
            _done = true;
          case ApiErrorCode.network:
            _error = l.noInternetSend;
          default:
            _error = l.disputeError;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FmwSheetBody(
      title: l.disputeTitle,
      actions: [
        if (_error != null) StatusBanner(message: _error!),
        if (_done)
          FmwButton(label: l.sheetClose, onPressed: () => Navigator.of(context).pop(false))
        else ...[
          FmwButton(label: l.disputeSend, serious: true, loading: _busy, onPressed: _send),
          FmwButton(label: l.disputeCancel, kind: FmwButtonKind.text, onPressed: _busy ? null : () => Navigator.of(context).pop(false)),
        ],
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.disputeBody, style: FmwType.body),
          const SizedBox(height: FmwSpacing.s3),
          ReasonList<DisputeReason>(
            groupLabel: l.disputeTitle,
            options: DisputeReason.values,
            labelOf: (r) => disputeReasonLabel(l, r),
            selected: _reason,
            onSelected: _busy || _done ? null : (r) => setState(() => _reason = _reason == r ? null : r),
          ),
          const SizedBox(height: FmwSpacing.s3),
          Text(l.disputeOnce, style: FmwType.bodyStrong),
        ],
      ),
    );
  }
}
