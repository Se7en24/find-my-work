import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/session.dart';
import '../../app/work_providers.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/employer/job_models.dart' show CancelReason;
import '../../data/identity/api_error.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_banner.dart';
import '../work/work_common.dart';

/// What happened when the employer cancelled, for the screen that opened the
/// sheet (a snackbar, or E15 when money is owed).
enum CancelKind { free, late, owe, review }

class CancelJobOutcome {
  const CancelJobOutcome(this.kind, {this.totalInr = 0});
  final CancelKind kind;
  final int totalInr;
}

String cancelReasonName(AppLocalizations l, CancelReason r) => switch (r) {
  CancelReason.noLongerNeeded => l.cancelReasonNone,
  CancelReason.weather => l.cancelReasonWeather,
  CancelReason.venueUnavailable => l.cancelReasonVenue,
  CancelReason.foundElsewhere => l.cancelReasonElsewhere,
  CancelReason.emergency => l.cancelReasonEmergency,
  CancelReason.other => l.cancelReasonOther,
};

/// E11 Cancel job (UX 2.20.5). The cost, the tier text and the amounts come from
/// `get_job_cancel_preview`; the button stays off until that read has loaded,
/// and the app never works out a tier or an amount itself. The reason is sent
/// once with the cancel and kept nowhere else.
class CancelJobSheet extends ConsumerStatefulWidget {
  const CancelJobSheet({
    super.key,
    required this.jobId,
    required this.title,
    required this.when,
    required this.startAt,
  });

  final String jobId;
  final String title;

  /// "Today 4 PM", already formatted for the "Starts ..." line.
  final String when;
  final DateTime startAt;

  @override
  ConsumerState<CancelJobSheet> createState() => _CancelJobSheetState();
}

class _CancelJobSheetState extends ConsumerState<CancelJobSheet> {
  JobCancelPreview? _preview;
  bool _loadFailed = false;
  CancelReason? _reason;
  bool _busy = false;
  bool _changed = false;
  bool _showAll = false;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    // The sheet may stay open past a line: ask again while it is open.
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_preview != null && !_busy) unawaited(_load(quiet: true));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// True when the new answer reads differently from the one on screen.
  Future<bool> _load({bool quiet = false}) async {
    if (!quiet) setState(() => _loadFailed = false);
    try {
      final next = await ref.read(workApiProvider).jobCancelPreview(widget.jobId);
      if (!mounted) return true;
      final before = _preview;
      final differs =
          before != null &&
          (before.tier != next.tier ||
              before.totalInr != next.totalInr ||
              before.emergencyAvailable != next.emergencyAvailable);
      setState(() {
        _preview = next;
        if (differs) _changed = true;
      });
      return differs;
    } on ApiError catch (e, s) {
      if (!mounted) return false;
      if (!quiet) {
        reportUiError(ref, e, s, 'cancel_job_preview');
        final l = AppLocalizations.of(context);
        setState(() {
          _loadFailed = true;
          _error = switch (e.code) {
            ApiErrorCode.invalidState || ApiErrorCode.jobStarted => _startedOrState(l),
            _ => null,
          };
        });
      }
      return false;
    }
  }

  String _startedOrState(AppLocalizations l) =>
      widget.startAt.isAfter(ref.read(clockProvider)()) ? l.cancelErrState : l.cancelErrStarted;

  /// The emergency reason replaces the money lines at tiers 2 and 3.
  bool _emergencyApplies(JobCancelPreview p) =>
      _reason == CancelReason.emergency && p.tier >= 2 && p.confirmedCount > 0 && p.emergencyAvailable;

  Future<void> _submit() async {
    final reason = _reason;
    final p = _preview;
    if (reason == null || p == null || _busy) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    // If time passed a line, show the new words first and send nothing.
    if (await _load(quiet: true)) {
      if (mounted) setState(() => _busy = false);
      return;
    }
    if (!mounted) return;
    final now = _preview ?? p;
    try {
      final result = await ref.read(workApiProvider).cancelJob(widget.jobId, reason.wire);
      if (!mounted) return;
      final kind = result.underReview
          ? CancelKind.review
          : (now.owes && result.tier >= 2)
          ? CancelKind.owe
          : (result.tier == 1 || now.tier == 1 && now.confirmedCount > 0)
          ? CancelKind.late
          : CancelKind.free;
      unawaited(ref.read(compensationProvider.notifier).refresh(own: true));
      Navigator.of(context).pop(CancelJobOutcome(kind, totalInr: now.totalInr));
    } on ApiError catch (e, s) {
      if (!mounted) return;
      if (e.code != ApiErrorCode.invalidState && e.code != ApiErrorCode.notFound) {
        reportUiError(ref, e, s, 'cancel_job');
      }
      setState(() {
        _busy = false;
        _error = switch (e.code) {
          ApiErrorCode.invalidState || ApiErrorCode.jobStarted => _startedOrState(l),
          ApiErrorCode.notFound => l.cancelErrNotFound,
          ApiErrorCode.network => l.cancelErrOffline,
          _ => l.commonServerError,
        };
      });
      if (e.code == ApiErrorCode.invalidState || e.code == ApiErrorCode.jobStarted) unawaited(_load(quiet: true));
    }
  }

  Widget _text(String t, {TextStyle? style}) => Padding(
    padding: const EdgeInsets.only(top: FmwSpacing.s2),
    child: Text(t, style: style ?? FmwType.body),
  );

  String _tierText(AppLocalizations l, JobCancelPreview p) => switch (p.tier) {
    0 => l.cancelTier0,
    1 => l.cancelTier1,
    2 => l.cancelTier2(p.perWorkerInr, p.capInr),
    _ => l.cancelTier3(p.perWorkerInr, p.capInr),
  };

  List<Widget> _costBlock(AppLocalizations l, JobCancelPreview p) {
    if (p.confirmedCount == 0) {
      // Nobody confirmed: free, and the S2 words.
      return [_text(l.cancelBody), if (p.pendingCount > 0) _text(l.postsCancelApplied(p.pendingCount))];
    }
    final emergency = _emergencyApplies(p);
    final money = p.tier >= 2;
    return [
      _text(l.cancelJobTold(p.confirmedCount)),
      if (p.backupCount > 0) _text(l.cancelJobBackups(p.backupCount)),
      if (p.pendingCount > 0) _text(l.postsCancelApplied(p.pendingCount)),
      const SizedBox(height: FmwSpacing.s3),
      if (emergency) ...[
        NoteRow(text: l.cancelEmergencyNote, icon: FmwIcons.info, color: FmwColors.ink),
        NoteRow(text: l.cancelEmergencyIf(p.perWorkerInr, p.totalInr), icon: FmwIcons.rupee, color: FmwColors.ink),
      ] else ...[
        NoteRow(text: _tierText(l, p), icon: p.tier == 0 ? FmwIcons.info : FmwIcons.warning, color: FmwColors.ink),
        if (p.tier >= 1) NoteRow(text: l.cancelRecord, icon: FmwIcons.info),
        if (money && p.isHourly) NoteRow(text: l.cancelBaseHourly, icon: FmwIcons.info),
        if (money) ..._workerRows(l, p),
      ],
      if (_reason == CancelReason.emergency && money && !p.emergencyAvailable)
        NoteRow(text: l.cancelEmergencyUsed, icon: FmwIcons.info, color: FmwColors.ink),
    ];
  }

  List<Widget> _workerRows(AppLocalizations l, JobCancelPreview p) {
    final shown = _showAll || p.workers.length <= 3 ? p.workers : p.workers.take(3).toList();
    return [
      const SizedBox(height: FmwSpacing.s3),
      for (final w in shown)
        Semantics(
          container: true,
          label: '${w.name}, ${l.moneySemantics(w.amountInr.toString())}',
          excludeSemantics: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: FmwSpacing.s1),
            child: Text(l.cancelPerWorker(w.name, w.amountInr), style: FmwType.bodyStrong),
          ),
        ),
      if (!_showAll && p.workers.length > 3)
        FmwButton(
          label: l.cancelShowAll(p.workers.length),
          kind: FmwButtonKind.text,
          expand: false,
          onPressed: () => setState(() => _showAll = true),
        ),
      const SizedBox(height: FmwSpacing.s2),
      Text(l.cancelTotal(p.workers.isEmpty ? p.confirmedCount : p.workers.length, p.totalInr), style: FmwType.title3),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = _preview;
    final owes = p != null && p.owes && !_emergencyApplies(p) && p.confirmedCount > 0;
    final label = owes ? l.cancelConfirmOwe(p.totalInr) : l.cancelButton;
    final canSend = p != null && _reason != null && !_busy;
    return PopScope(
      canPop: !_busy,
      child: FmwSheetBody(
        title: l.cancelJobTitle(widget.title),
        onClose: () {
          if (!_busy) Navigator.of(context).pop();
        },
        closeLabel: l.commonClose,
        actions: [
          if (p != null && _reason == null) Text(l.cancelNeedReason, style: FmwType.secondary),
          FmwButton(
            label: l.cancelKeep,
            kind: FmwButtonKind.secondary,
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
          ),
          FmwButton(
            label: label,
            serious: true,
            loading: _busy,
            disabledReason: p == null ? l.cancelErrLoad : l.cancelNeedReason,
            onPressed: canSend ? _submit : null,
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.cancelJobStarts(widget.when), style: FmwType.secondaryStrong),
            if (_changed) Semantics(liveRegion: true, child: _text(l.cancelChanged, style: FmwType.bodyStrong)),
            if (p == null && !_loadFailed)
              const Padding(
                padding: EdgeInsets.only(top: FmwSpacing.s3),
                child: SkeletonScope(child: SkeletonBox(height: 96)),
              ),
            if (p == null && _loadFailed) ...[
              const SizedBox(height: FmwSpacing.s3),
              StatusBanner(message: _error ?? l.cancelErrLoad),
              FmwButton(label: l.commonRetry, kind: FmwButtonKind.secondary, expand: false, onPressed: _load),
            ],
            if (p != null) ..._costBlock(l, p),
            if (p != null) ...[
              const SizedBox(height: FmwSpacing.s4),
              Text(l.cancelReasonLabel, style: FmwType.secondaryStrong.copyWith(color: FmwColors.ink2)),
              ReasonList<CancelReason>(
                groupLabel: l.cancelReasonLabel,
                options: CancelReason.values,
                labelOf: (r) => cancelReasonName(l, r),
                selected: _reason,
                onSelected: _busy ? null : (r) => setState(() => _reason = r),
              ),
            ],
            if (p != null && _error != null) ...[const SizedBox(height: FmwSpacing.s3), StatusBanner(message: _error!)],
          ],
        ),
      ),
    );
  }
}
