import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/session.dart';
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
import '../work/work_common.dart';

/// What a removal came to: the snackbar sentence, and whether it offers "See who is owed".
class RemoveOutcome {
  const RemoveOutcome(this.message, {this.seeOwed = false});
  final String message;
  final bool seeOwed;
}

/// E14 Remove a confirmed worker (UX 2.19.7 and 2.20.6). The tier, the amount and whether
/// removal is open at all come from `get_remove_preview`; the app never works
/// out a tier. Pops the snackbar sentence when the worker was removed.
class RemoveSheet extends ConsumerStatefulWidget {
  const RemoveSheet({super.key, required this.applicationId, required this.preview, required this.jobStart});

  final String applicationId;
  final RemovePreview preview;
  final DateTime jobStart;

  @override
  ConsumerState<RemoveSheet> createState() => _RemoveSheetState();
}

class _RemoveSheetState extends ConsumerState<RemoveSheet> {
  late RemovePreview _preview = widget.preview;
  String? _reason;
  bool _busy = false;
  bool _changed = false;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // The sheet may stay open past a line: ask again while it is open.
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _reload());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Returns true when the server's answer changed what the sheet says.
  Future<bool> _reload() async {
    try {
      final next = await ref.read(workApiProvider).removePreview(widget.applicationId);
      if (!mounted) return true;
      final changed = next.tier != _preview.tier || next.available != _preview.available;
      setState(() {
        _preview = next;
        if (changed) _changed = true;
      });
      return changed;
    } on ApiError {
      return false;
    }
  }

  String _reasonLabel(AppLocalizations l, String code) => switch (code) {
    'not_responding' => l.removeReasonNotResponding,
    'found_other_worker' => l.removeReasonElsewhere,
    'worker_asked' => l.removeReasonAsked,
    'schedule_change' => l.removeReasonChanged,
    'emergency' => l.removeReasonEmergency,
    _ => l.removeReasonOther,
  };

  String _tierText(AppLocalizations l) {
    final p = _preview;
    if (!p.available) return l.removeTierOff(p.workerName);
    // A name ends with its initial's dot ("Arun K."): never write two dots.
    return switch (p.tier) {
      0 => l.removeTier0(p.workerName),
      1 => l.removeTier1(p.workerName).replaceAll('..', '.'),
      2 => l.removeTier2(p.workerName, p.amountInr, p.capInr),
      _ => l.removeTier3(p.workerName, p.amountInr, p.capInr),
    };
  }

  Future<void> _remove() async {
    final reason = _reason;
    if (reason == null || _busy) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    // If time passed a line, show the new words first and send nothing.
    if (await _reload()) {
      if (mounted) setState(() => _busy = false);
      return;
    }
    if (!mounted) return;
    final p = _preview;
    try {
      final result = await ref.read(workApiProvider).unaccept(widget.applicationId, reason);
      if (!mounted) return;
      unawaited(ref.read(compensationProvider.notifier).refresh(own: true));
      Navigator.of(context).pop(
        result.underReview
            ? RemoveOutcome(l.removeDoneReview(p.workerName))
            : result.compensationInr > 0
            ? RemoveOutcome(l.removeDoneOwe(p.workerName, result.compensationInr), seeOwed: true)
            : RemoveOutcome(
                p.backupMovesUp && p.backupName != null
                    ? l.removeDoneBackup(p.workerName, p.backupName!)
                    : l.removeDoneOpen(p.workerName),
              ),
      );
    } on ApiError catch (e, s) {
      if (!mounted) return;
      if (e.code == ApiErrorCode.removalUnavailable) {
        setState(() {
          _busy = false;
          _preview = RemovePreview(tier: p.tier, workerName: p.workerName, available: false);
        });
        return;
      }
      final started = !widget.jobStart.isAfter(ref.read(clockProvider)());
      if (e.code != ApiErrorCode.invalidState && e.code != ApiErrorCode.notFound) reportUiError(ref, e, s, 'unaccept');
      setState(() {
        _busy = false;
        _error = switch (e.code) {
          ApiErrorCode.invalidState => started ? l.removeErrStarted : l.removeErrCancelled(p.workerName),
          ApiErrorCode.notFound => l.applicantErrGone,
          ApiErrorCode.network => l.commonNoInternetKept,
          _ => l.commonServerError,
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = _preview;
    final first = p.workerName.split(' ').first;
    // The emergency reason is reviewed first, so the button does not name an amount.
    final owes = p.available && p.tier >= 2 && _reason != 'emergency';
    return PopScope(
      canPop: !_busy,
      child: FmwSheetBody(
        title: l.removeTitle(p.workerName),
        onClose: () {
          if (!_busy) Navigator.of(context).pop();
        },
        closeLabel: l.commonClose,
        actions: [
          if (_error != null) StatusBanner(message: _error!),
          if (!p.available)
            FmwButton(label: l.commonClose, kind: FmwButtonKind.secondary, onPressed: () => Navigator.of(context).pop())
          else ...[
            if (_reason == null) Text(l.cancelBkNeedReason, style: FmwType.secondary),
            FmwButton(
              label: l.swapKeep(p.workerName),
              kind: FmwButtonKind.secondary,
              onPressed: _busy ? null : () => Navigator.of(context).pop(),
            ),
            FmwButton(
              label: owes ? l.removeConfirmOwe(p.amountInr) : l.removeConfirm(p.workerName),
              serious: true,
              loading: _busy,
              disabledReason: l.cancelBkNeedReason,
              onPressed: _reason == null ? null : _remove,
            ),
          ],
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_changed) Semantics(liveRegion: true, child: Text(l.removeTierChanged, style: FmwType.bodyStrong)),
            NoteRow(text: _tierText(l), icon: p.tier == 0 ? FmwIcons.info : FmwIcons.warning, color: FmwColors.ink),
            if (p.available) ...[
              const SizedBox(height: FmwSpacing.s4),
              Text(l.removeWhy, style: FmwType.secondaryStrong),
              ReasonList<String>(
                groupLabel: l.removeWhySpoken,
                options: p.reasons,
                labelOf: (c) => _reasonLabel(l, c),
                selected: _reason,
                onSelected: _busy ? null : (c) => setState(() => _reason = c),
              ),
              if (_reason == 'emergency' && p.tier >= 2) Text(l.removeEmergencyNote, style: FmwType.body),
              const SizedBox(height: FmwSpacing.s3),
              Text(l.removeToldNote(first), style: FmwType.body),
              const SizedBox(height: FmwSpacing.s2),
              Text(
                p.backupMovesUp && p.backupName != null ? l.removeBackupNote(p.backupName!) : l.removeNoBackup,
                style: FmwType.body,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Swap in {backup}?" for a worker the server marked unconfirmed (the mark
/// arrives with slice 5b; the flag works on fixtures only today).
class SwapSheet extends ConsumerStatefulWidget {
  const SwapSheet({super.key, required this.worker, required this.backup});

  final ApplicantRow worker;
  final ApplicantRow backup;

  @override
  ConsumerState<SwapSheet> createState() => _SwapSheetState();
}

class _SwapSheetState extends ConsumerState<SwapSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _swap() async {
    final l = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(workApiProvider)
          .unaccept(widget.worker.applicationId, 'unconfirmed', preferredBackup: widget.backup.applicationId);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e, s) {
      if (!mounted) return;
      reportUiError(ref, e, s, 'swap');
      setState(() {
        _busy = false;
        _error = e.code == ApiErrorCode.network ? l.commonNoInternetKept : l.applicationChanged;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FmwSheetBody(
      title: l.swapTitle(widget.backup.displayName),
      actions: [
        if (_error != null) StatusBanner(message: _error!),
        FmwButton(label: l.swapConfirm, serious: true, loading: _busy, onPressed: _swap),
        FmwButton(
          label: l.swapKeep(widget.worker.displayName),
          kind: FmwButtonKind.secondary,
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        ),
      ],
      child: Text(l.swapBody(widget.worker.displayName, widget.backup.displayName), style: FmwType.body),
    );
  }
}
