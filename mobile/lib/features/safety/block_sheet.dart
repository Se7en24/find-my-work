import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/safety_providers.dart';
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

/// "Block {name}?" (UX 3.2). Silent: the other person is told nothing and never sees the word.
///
/// * A worker blocking an employer with a Confirmed booking leaves it with no penalty (D33 #9).
/// * An employer blocking a worker with a Confirmed booking pays the same cost as removing them (D33 #9):
///   [costApplicationId] is that booking, its tier and amount come from the removal preview and are shown
///   BEFORE the button works.
class BlockSheet extends ConsumerStatefulWidget {
  const BlockSheet({
    super.key,
    required this.userId,
    required this.name,
    this.workerHasBooking = false,
    this.costApplicationId,
  });

  final String userId;
  final String name;

  /// The worker has a Confirmed booking with this employer: the "leave without penalty" line.
  final bool workerHasBooking;

  /// The employer's Confirmed booking with this worker: the cost is read first.
  final String? costApplicationId;

  @override
  ConsumerState<BlockSheet> createState() => _BlockSheetState();
}

class _BlockSheetState extends ConsumerState<BlockSheet> {
  RemovePreview? _cost;
  bool _costLoading = false;
  bool _costFailed = false;
  bool _busy = false;
  String? _error;

  bool get _needsCost => widget.costApplicationId != null;

  @override
  void initState() {
    super.initState();
    if (_needsCost) _loadCost();
  }

  Future<void> _loadCost() async {
    setState(() {
      _costLoading = true;
      _costFailed = false;
    });
    try {
      final p = await ref.read(workApiProvider).removePreview(widget.costApplicationId!);
      if (!mounted) return;
      setState(() {
        _cost = p;
        _costLoading = false;
      });
    } on ApiError {
      if (!mounted) return;
      setState(() {
        _costLoading = false;
        _costFailed = true;
      });
    }
  }

  Future<void> _block() async {
    if (_busy) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(safetyApiProvider).block(widget.userId);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = switch (e.code) {
          ApiErrorCode.network => l.commonNoInternetKept,
          ApiErrorCode.blockLimit => l.blockErrLimit,
          ApiErrorCode.rateLimited => l.errRateLimited,
          _ => l.blockErr,
        };
      });
    }
  }

  String? _costLine(AppLocalizations l) {
    final p = _cost;
    if (p == null) return null;
    final tier = p.available ? p.tier : 3;
    return switch (tier) {
      0 => null,
      1 => l.removeTier1(widget.name).replaceAll('..', '.'),
      2 => l.removeTier2(widget.name, p.amountInr, p.capInr),
      _ => l.removeTier3(widget.name, p.amountInr, p.capInr),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cost = _costLine(l);
    final ready = !_needsCost || _cost != null;
    return FmwSheetBody(
      title: l.blockTitle(widget.name),
      actions: [
        if (_error != null) StatusBanner(message: _error!),
        if (_costFailed) FmwButton(label: l.commonRetry, kind: FmwButtonKind.secondary, onPressed: _loadCost),
        FmwButton(
          label: l.blockConfirm,
          serious: true,
          icon: FmwIcons.close,
          loading: _busy,
          onPressed: ready ? _block : null,
          disabledReason: ready ? null : l.blockCostLoading,
        ),
        FmwButton(label: l.blockCancel, kind: FmwButtonKind.text, onPressed: _busy ? null : () => Navigator.of(context).pop(false)),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.blockBody, style: FmwType.body),
          const SizedBox(height: FmwSpacing.s2),
          Text(l.blockBody2, style: FmwType.body),
          const SizedBox(height: FmwSpacing.s2),
          Text(l.blockBodySilent, style: FmwType.body),
          if (widget.workerHasBooking) ...[
            const SizedBox(height: FmwSpacing.s3),
            NoteRow(text: l.blockWorkerSafety, icon: FmwIcons.info, color: FmwColors.ink),
          ],
          if (_needsCost) ...[
            const SizedBox(height: FmwSpacing.s3),
            if (_costLoading) Semantics(liveRegion: true, child: Text(l.blockCostLoading, style: FmwType.secondary)),
            if (_costFailed) Semantics(liveRegion: true, child: Text(l.blockCostFailed, style: FmwType.body)),
            if (cost != null) ...[
              Text(l.blockOwesLine, style: FmwType.bodyStrong),
              const SizedBox(height: FmwSpacing.s1),
              NoteRow(text: cost, icon: FmwIcons.warning, color: FmwColors.ink),
            ],
          ],
        ],
      ),
    );
  }
}

/// Opens the block sheet; true when the person was blocked.
Future<bool> showBlockSheet(
  BuildContext context, {
  required String userId,
  required String name,
  bool workerHasBooking = false,
  String? costApplicationId,
}) async {
  final done = await showWorkSheet<bool>(
    context,
    dismissible: false,
    builder: (_) => BlockSheet(userId: userId, name: name, workerHasBooking: workerHasBooking, costApplicationId: costApplicationId),
  );
  return done == true;
}

/// After a block: the lists that showed the person are asked again, so nothing of them stays on screen.
void refreshAfterBlock(WidgetRef ref) {
  unawaited(ref.read(myJobsProvider.notifier).refresh(own: true));
  ref.invalidate(blockedProvider);
}
