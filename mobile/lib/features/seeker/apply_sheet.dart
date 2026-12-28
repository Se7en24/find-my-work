import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/alerts_providers.dart';
import '../../app/feed_providers.dart';
import '../../app/router.dart';
import '../../app/session.dart';
import '../../app/work_providers.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/feed/feed_models.dart';
import '../../data/identity/api_error.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_chip.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/job_text.dart';
import '../../widgets/status_banner.dart';
import '../alerts/alert_sheets.dart';
import '../reliability/reliability_parts.dart';
import '../work/work_common.dart';

String noteLabel(AppLocalizations l, ApplyNote n) => switch (n) {
  ApplyNote.reachOnTime => l.applyNoteReach,
  ApplyNote.haveExperience => l.applyNoteExperience,
  ApplyNote.haveBike => l.applyNoteBike,
};

const String _payNoteFlag = 'apply_pay_note';

/// K06 (UX 2.19.3). Opening it makes no network call: the summary comes from
/// the job already on screen. One send at a time; the note is three fixed
/// phrases and there is no text field.
class ApplySheet extends ConsumerStatefulWidget {
  const ApplySheet({super.key, required this.job, required this.backup});

  final FeedJob job;

  /// All places are taken: this is a backup application.
  final bool backup;

  @override
  ConsumerState<ApplySheet> createState() => _ApplySheetState();
}

class _ApplySheetState extends ConsumerState<ApplySheet> {
  final Set<ApplyNote> _notes = {};
  bool _busy = false;
  bool _slow = false;
  bool _sent = false;
  bool _already = false;
  bool _payNote = false;
  String? _error;
  bool _full = false;
  Timer? _slowTimer;

  @override
  void initState() {
    super.initState();
    final user = ref.read(sessionProvider).me?.userId ?? '';
    ref.read(seenFlagsProvider).seen(user, _payNoteFlag).then((seen) {
      if (mounted && !seen) setState(() => _payNote = true);
    });
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  bool get _clash => ref
      .read(myJobsProvider)
      .inBucket(MyBucket.confirmed)
      .any((a) => a.jobId != widget.job.id && a.startAt.isBefore(widget.job.endAt) && a.endAt.isAfter(widget.job.startAt));

  void _done({bool already = false}) {
    final user = ref.read(sessionProvider).me?.userId ?? '';
    unawaited(ref.read(seenFlagsProvider).mark(user, _payNoteFlag));
    ref.invalidate(jobDetailProvider(widget.job.id));
    unawaited(ref.read(myJobsProvider.notifier).refresh(own: true));
    setState(() {
      _sent = true;
      _already = already;
      _busy = false;
    });
    // The answer arrives later, so this is the moment to ask about alerts (once, never at launch).
    if (!already) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(askForAlerts(context, ref, AlertAsk.afterApply));
      });
    }
  }

  Future<void> _send() async {
    if (_busy) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
      _full = false;
      _slow = false;
    });
    _slowTimer?.cancel();
    _slowTimer = Timer(workSlowAfter, () {
      if (mounted && _busy) setState(() => _slow = true);
    });
    try {
      final result = await ref
          .read(workApiProvider)
          .apply(widget.job.id, [for (final n in ApplyNote.values) if (_notes.contains(n)) n]);
      if (!mounted) return;
      if (result.messageRejected) {
        setState(() {
          _busy = false;
          _error = l.applyErrServer;
        });
      } else {
        _done();
      }
    } on ApiError catch (e, s) {
      if (!mounted) return;
      switch (e.code) {
        case ApiErrorCode.alreadyApplied:
          _done(already: true);
        case ApiErrorCode.jobNotFound || ApiErrorCode.ownJob:
          // Reloading the detail gives the one "no longer available" screen.
          ref.invalidate(jobDetailProvider(widget.job.id));
          Navigator.of(context).pop();
        case ApiErrorCode.restrictedOneBooking || ApiErrorCode.restrictedShortNotice || ApiErrorCode.applicationsPaused:
          // The standing changed under the worker (or the cards were stale): the plain explanation, never a raw error.
          final reason = switch (e.code) {
            ApiErrorCode.restrictedOneBooking => BlockedReason.oneBooking,
            ApiErrorCode.restrictedShortNotice => BlockedReason.shortNotice,
            _ => BlockedReason.paused,
          };
          final until = pauseFromHint(e.hint);
          final root = Navigator.of(context, rootNavigator: true);
          ref.invalidate(jobDetailProvider(widget.job.id));
          ref.invalidate(standingProvider);
          Navigator.of(context).pop();
          // ignore: use_build_context_synchronously
          unawaited(showBlockedSheet(root.context, reason, until: until));
        case ApiErrorCode.seekerProfileRequired:
          final router = GoRouter.of(context);
          Navigator.of(context).pop();
          unawaited(router.push(Routes.setupSeeker));
        default:
          reportUiError(ref, e, s, 'apply');
          setState(() {
            _busy = false;
            _full = e.code == ApiErrorCode.jobFull;
            _error = switch (e.code) {
              ApiErrorCode.network => l.applyErrOffline,
              ApiErrorCode.jobFull => l.applyErrFull,
              ApiErrorCode.applicationsClosed || ApiErrorCode.jobStarted || ApiErrorCode.jobNotOpen => l.applyErrClosed,
              ApiErrorCode.alreadyWithdrawn || ApiErrorCode.applyLimit => l.applyErrAgain,
              ApiErrorCode.tooManyPending => l.applyErrTooMany,
              ApiErrorCode.rateLimited => l.errRateLimited,
              _ => l.applyErrServer,
            };
          });
          // The detail catches up (for example it just filled).
          if (e.code != ApiErrorCode.network) ref.invalidate(jobDetailProvider(widget.job.id));
      }
    }
  }

  void _leave(String route) {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.go(route);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final job = widget.job;
    final now = ref.read(clockProvider)();

    if (_sent) {
      return FmwSheetBody(
        title: l.applySentTitle,
        actions: [
          FmwButton(label: l.applySeeJobs, onPressed: () => _leave(Routes.myJobs)),
          FmwButton(label: l.applyBackToJobs, kind: FmwButtonKind.text, onPressed: () => _leave(Routes.jobs)),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(FmwIcons.check, size: 40, color: FmwColors.success),
            const SizedBox(height: FmwSpacing.s2),
            if (_already) ...[Text(l.applyAlready, style: FmwType.bodyStrong), const SizedBox(height: FmwSpacing.s2)],
            Semantics(liveRegion: true, child: Text(l.applySentBody, style: FmwType.body)),
          ],
        ),
      );
    }

    final start = FmwFormat.ist(job.startAt);
    final end = FmwFormat.ist(job.endAt);
    final place = job.placeLine(l);
    return PopScope(
      // With a phrase ticked a stray tap outside does not throw the choice away.
      canPop: _notes.isEmpty && !_busy,
      child: FmwSheetBody(
        title: l.applyTitle(job.title),
        onClose: _busy ? () {} : () => Navigator.of(context).pop(),
        closeLabel: l.commonClose,
        actions: [
          if (_error != null) StatusBanner(message: _error!),
          if (_full)
            FmwButton(label: l.applyBackToJobs, kind: FmwButtonKind.secondary, onPressed: () => _leave(Routes.jobs)),
          if (_slow) Semantics(liveRegion: true, child: Text(l.commonSlow, style: FmwType.secondary)),
          FmwButton(label: l.applySend, loading: _busy, onPressed: _send),
          FmwButton(
            label: l.applyNotNow,
            kind: FmwButtonKind.text,
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${FmwFormat.day(start, FmwFormat.ist(now), l)} ${FmwFormat.range(start, end)}', style: FmwType.body),
            Text('${l.moneyRs} ${FmwFormat.number(job.payInr)} ${job.payType.spoken(l)}', style: FmwType.bodyStrong),
            if (place != null) Text(place, style: FmwType.secondary),
            if (widget.backup) ...[const SizedBox(height: FmwSpacing.s2), Text(l.applyBackupNote, style: FmwType.body)],
            const SizedBox(height: FmwSpacing.s4),
            Text(l.applyNoteTitle, style: FmwType.secondaryStrong),
            Wrap(
              spacing: FmwSpacing.s2,
              children: [
                for (final n in ApplyNote.values)
                  FmwFilterChip(
                    label: noteLabel(l, n),
                    selected: _notes.contains(n),
                    onSelected: _busy ? null : (_) => setState(() => _notes.contains(n) ? _notes.remove(n) : _notes.add(n)),
                  ),
              ],
            ),
            NoteRow(text: l.applyNumberNote),
            if (_payNote) NoteRow(text: l.applyPayNote),
            if (_clash)
              Semantics(
                liveRegion: true,
                child: NoteRow(text: l.applyClash, icon: FmwIcons.warning, color: FmwColors.warning),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Withdraw your application?" and "Leave standby?" (UX 2.19.3, 2.19.6).
/// Pops true when it was done.
class WithdrawSheet extends ConsumerStatefulWidget {
  const WithdrawSheet({super.key, required this.applicationId, this.leaveStandby = false});

  final String applicationId;
  final bool leaveStandby;

  @override
  ConsumerState<WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends ConsumerState<WithdrawSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _go() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(workApiProvider).withdraw(widget.applicationId);
      final jobs = ref.read(myJobsProvider.notifier);
      widget.leaveStandby
          ? jobs.rememberClose(widget.applicationId, OwnClose.leftStandby)
          : jobs.forgetClose(widget.applicationId);
      unawaited(ref.read(myJobsProvider.notifier).refresh(own: true));
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e, s) {
      if (!mounted) return;
      final changed = e.code == ApiErrorCode.invalidState || e.code == ApiErrorCode.notFound;
      if (changed) unawaited(ref.read(myJobsProvider.notifier).refresh(own: true));
      if (!changed) reportUiError(ref, e, s, 'withdraw');
      setState(() {
        _busy = false;
        _error = changed
            ? l.applicationChanged
            : (e.code == ApiErrorCode.network ? l.commonNoInternetKept : l.commonServerError);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final standby = widget.leaveStandby;
    return FmwSheetBody(
      title: standby ? l.leaveStandbyTitle : l.withdrawTitle,
      actions: [
        if (_error != null) StatusBanner(message: _error!),
        FmwButton(
          label: standby ? l.leaveStandbyConfirm : l.withdrawConfirm,
          serious: true,
          loading: _busy,
          onPressed: _go,
        ),
        FmwButton(
          label: standby ? l.leaveStandbyStay : l.withdrawKeep,
          kind: FmwButtonKind.secondary,
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        ),
      ],
      child: Text(standby ? l.leaveStandbyBody : l.withdrawBody, style: FmwType.body),
    );
  }
}
