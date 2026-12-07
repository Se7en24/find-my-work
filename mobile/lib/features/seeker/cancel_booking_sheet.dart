import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/work_providers.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/status_banner.dart';
import '../work/work_common.dart';

/// The reasons of K13. `withdraw_application` takes no reason, so the choice
/// stays on the phone (reported as a backend gap in the slice 4 handoff).
enum CancelReasonChoice { emergency, unsafe, transport, otherJob, other }

/// K13 Cancel my booking (UX 2.19.6). The words about early, late and excused
/// come from `get_cancel_preview`; without it the plain warning shows. Pops the
/// snackbar sentence when the booking was cancelled.
class CancelBookingSheet extends ConsumerStatefulWidget {
  const CancelBookingSheet({super.key, required this.app, this.preview});

  final MyApplication app;
  final CancelPreview? preview;

  @override
  ConsumerState<CancelBookingSheet> createState() => _CancelBookingSheetState();
}

class _CancelBookingSheetState extends ConsumerState<CancelBookingSheet> {
  CancelReasonChoice? _reason;
  bool _busy = false;
  String? _error;

  bool get _flagged => _reason == CancelReasonChoice.emergency || _reason == CancelReasonChoice.unsafe;

  String _label(AppLocalizations l, CancelReasonChoice r) => switch (r) {
    CancelReasonChoice.emergency => l.cancelBkReasonEmergency,
    CancelReasonChoice.unsafe => l.cancelBkReasonUnsafe,
    CancelReasonChoice.transport => l.cancelBkReasonTransport,
    CancelReasonChoice.otherJob => l.cancelBkReasonJob,
    CancelReasonChoice.other => l.cancelBkReasonOther,
  };

  Future<void> _cancel() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref.read(workApiProvider).withdraw(widget.app.id);
      final jobs = ref.read(myJobsProvider.notifier)..rememberClose(widget.app.id, OwnClose.cancelled);
      unawaited(jobs.refresh(own: true));
      if (!mounted) return;
      final message = _flagged
          ? l.cancelBkDoneReview
          : (result.free || result.excused)
          ? l.cancelBkDoneExcused
          : result.cancelKind == 'late'
          ? l.cancelBkDoneLate
          : l.cancelBkDoneEarly;
      Navigator.of(context).pop(message);
    } on ApiError catch (e, s) {
      if (!mounted) return;
      final closed = e.code == ApiErrorCode.invalidState || e.code == ApiErrorCode.notFound;
      if (closed) {
        unawaited(ref.read(myJobsProvider.notifier).refresh(own: true));
      } else {
        reportUiError(ref, e, s, 'cancel_booking');
      }
      setState(() {
        _busy = false;
        _error = closed ? l.cancelBkClosed : (e.code == ApiErrorCode.network ? l.cancelBkOffline : l.commonServerError);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = widget.preview;
    final start = FmwFormat.ist(widget.app.startAt);
    final now = FmwFormat.ist(ref.read(nowProvider));
    final warning = switch (p?.kind) {
      'late' => l.cancelBkLate,
      'early' => l.cancelBkEarly,
      'free' => l.cancelBkFree,
      _ => l.cancelBkPlain,
    };
    return PopScope(
      canPop: !_busy,
      child: FmwSheetBody(
        title: l.cancelBkTitle,
        onClose: () {
          if (!_busy) Navigator.of(context).pop();
        },
        closeLabel: l.commonClose,
        actions: [
          if (_error != null) StatusBanner(message: _error!),
          if (_reason == null) Text(l.cancelBkNeedReason, style: FmwType.secondary),
          FmwButton(
            label: l.cancelBkKeep,
            kind: FmwButtonKind.secondary,
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
          ),
          FmwButton(
            label: l.cancelBkConfirm,
            serious: true,
            loading: _busy,
            disabledReason: l.cancelBkNeedReason,
            onPressed: _reason == null ? null : _cancel,
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.app.title, style: FmwType.bodyStrong),
            Text('${FmwFormat.day(start, now, l)} ${FmwFormat.time(start)}', style: FmwType.secondary),
            NoteRow(text: warning, icon: FmwIcons.warning, color: FmwColors.warning),
            if (p != null && (p.kind == 'early' || p.kind == 'free') && p.lateFrom != null)
              Padding(
                padding: const EdgeInsets.only(top: FmwSpacing.s2),
                child: Text(l.cancelBkDeadline(whenShort(p.lateFrom!)), style: FmwType.body),
              ),
            if (p != null && p.kind != 'free') NoteRow(text: p.wouldBeExcused ? l.cancelBkExcusedThis : l.cancelBkExcusedGeneral),
            const SizedBox(height: FmwSpacing.s4),
            Text(l.cancelBkReason, style: FmwType.secondaryStrong),
            ReasonList<CancelReasonChoice>(
              groupLabel: l.cancelBkReason,
              options: CancelReasonChoice.values,
              labelOf: (r) => _label(l, r),
              selected: _reason,
              onSelected: _busy ? null : (r) => setState(() => _reason = r),
            ),
            if (_flagged) Semantics(liveRegion: true, child: Text(l.cancelBkReview, style: FmwType.body)),
          ],
        ),
      ),
    );
  }
}
