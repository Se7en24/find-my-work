import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/employer_providers.dart';
import '../../app/router.dart';
import '../../app/work_providers.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_ink_well.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_banner.dart';
import '../../widgets/visible_refresh.dart';
import '../seeker/feed/feed_parts.dart' show StatusBlock;
import '../work/work_common.dart';

/// E12 Who came? (UX 2.20.8). Before completing: two unselected choices per
/// confirmed worker, an "All came" shortcut, and one pinned "Mark job completed"
/// that sends every mark in one `complete_job` call. After completing: each
/// mark with a Change button while the server says the 48 hours are open.
/// "Ready to mark" and "may change until" come from the server.
class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key, required this.jobId});
  final String jobId;

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  /// The choices on this screen only (application id to "came"). Never saved.
  final Map<String, bool> _marks = {};
  bool _busy = false;
  String? _error;
  DateTime? _justCompletedUntil;

  ApplicantsController get _controller => ref.read(applicantsProvider(widget.jobId).notifier);

  void _back() => context.canPop() ? context.pop() : context.go(Routes.posts);

  Future<void> _refresh() async {
    await _controller.refresh();
    if (mounted) await ref.read(myPostsProvider.notifier).refresh();
  }

  Future<void> _complete(List<ApplicantRow> rows, ApplicantJob job) async {
    if (_busy || rows.any((r) => !_marks.containsKey(r.applicationId))) return;
    final l = AppLocalizations.of(context);
    final noShows = [
      for (final r in rows)
        if (_marks[r.applicationId] == false) r,
    ];
    if (noShows.isNotEmpty) {
      final sure = await showWorkSheet<bool>(
        context,
        builder: (_) => _NoShowSheet(
          names: [for (final r in noShows) r.displayName],
          firsts: [for (final r in noShows) r.firstName],
        ),
      );
      if (sure != true || !mounted) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(workApiProvider).completeJob(widget.jobId, [
        for (final r in rows) AttendanceEntry(applicationId: r.applicationId, attended: _marks[r.applicationId]!),
      ]);
      if (!mounted) return;
      _marks.clear();
      await _controller.refresh(own: true);
      if (!mounted) return;
      await ref.read(myPostsProvider.notifier).refresh();
      if (!mounted) return;
      final until = _latestCorrection(ref.read(applicantsProvider(widget.jobId)).rows(ApplicantBucket.confirmed));
      setState(() {
        _busy = false;
        _justCompletedUntil = until;
      });
    } on ApiError catch (e, s) {
      if (!mounted) return;
      if (e.code != ApiErrorCode.invalidState &&
          e.code != ApiErrorCode.notEnded &&
          e.code != ApiErrorCode.attendanceIncomplete) {
        reportUiError(ref, e, s, 'complete_job');
      }
      setState(() {
        _busy = false;
        _error = switch (e.code) {
          ApiErrorCode.attendanceIncomplete => l.attErrIncomplete,
          ApiErrorCode.notEnded => l.attErrNotEnded(whenShort(job.endAt)),
          ApiErrorCode.invalidState => l.attErrDone,
          ApiErrorCode.network => l.attErrOffline,
          _ => l.commonServerError,
        };
      });
      if (e.code == ApiErrorCode.invalidState || e.code == ApiErrorCode.notEnded) {
        unawaited(_controller.refresh(own: true));
      }
    }
  }

  DateTime? _latestCorrection(List<ApplicantRow> rows) {
    DateTime? best;
    for (final r in rows) {
      final u = r.canCorrectUntil;
      if (u != null && (best == null || u.isAfter(best))) best = u;
    }
    return best;
  }

  Future<void> _change(ApplicantRow row, bool attended) async {
    final l = AppLocalizations.of(context);
    final mark = attended ? l.attCame : l.attNoShow;
    final yes = await showWorkSheet<bool>(
      context,
      builder: (ctx) => FmwSheetBody(
        title: l.attChangeTitle(row.displayName, mark),
        actions: [
          FmwButton(label: l.attChangeConfirm(mark), serious: !attended, onPressed: () => Navigator.of(ctx).pop(true)),
          FmwButton(
            label: l.attNoShowKeep,
            kind: FmwButtonKind.secondary,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
        ],
        child: const SizedBox.shrink(),
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _error = null);
    try {
      await ref.read(workApiProvider).markAttendance(row.applicationId, attended: attended);
      if (mounted) await _controller.refresh(own: true);
    } on ApiError catch (e, s) {
      if (!mounted) return;
      if (e.code != ApiErrorCode.invalidState && e.code != ApiErrorCode.correctionWindowClosed) {
        reportUiError(ref, e, s, 'mark_attendance');
      }
      setState(() {
        _error = switch (e.code) {
          ApiErrorCode.correctionWindowClosed || ApiErrorCode.invalidState => l.attErrClosed,
          ApiErrorCode.network => l.attErrOffline,
          _ => l.commonServerError,
        };
      });
      if (e.code == ApiErrorCode.correctionWindowClosed || e.code == ApiErrorCode.invalidState) {
        unawaited(_controller.refresh(own: true));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(applicantsProvider(widget.jobId));
    final job = s.job;
    return Scaffold(
      backgroundColor: FmwColors.paper,
      body: ScreenFrame(
        topBar: FmwTopBar.title(title: l.attTitle, onBack: _back),
        child: VisibleRefresh(
          onRefresh: _refresh,
          isOffline: () => ref.read(applicantsProvider(widget.jobId)).offline,
          child: _body(l, s, job),
        ),
      ),
    );
  }

  Widget _body(AppLocalizations l, ApplicantsState s, ApplicantJob? job) {
    if (s.phase == LoadPhase.failed) {
      return Center(
        child: SingleChildScrollView(
          child: StatusBlock(
            icon: s.offline ? FmwIcons.offline : FmwIcons.error,
            title: s.offline ? l.attOffline : l.attLoadError,
            body: '',
            actions: [
              FmwButton(
                label: l.commonRetry,
                kind: FmwButtonKind.secondary,
                expand: false,
                onPressed: () => _controller.refresh(),
              ),
            ],
          ),
        ),
      );
    }
    if (s.phase == LoadPhase.loading || job == null) {
      return const Padding(
        padding: EdgeInsets.all(FmwSizes.screenMargin),
        child: SkeletonScope(
          child: Column(
            children: [
              SkeletonJobCard(),
              SizedBox(height: FmwSpacing.s3),
              SkeletonJobCard(),
            ],
          ),
        ),
      );
    }
    final rows = s.rows(ApplicantBucket.confirmed);
    final completed = job.completedAt != null && !job.autoClosed;
    final heading = Padding(
      padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, 0, FmwSizes.screenMargin, FmwSpacing.s3),
      child: Semantics(header: true, child: Text(l.attJob(job.title, whenShort(job.startAt)), style: FmwType.title3)),
    );

    if (job.autoClosed) {
      return ListView(
        children: [
          heading,
          Padding(
            padding: const EdgeInsets.all(FmwSizes.screenMargin),
            child: Text(l.e07AutoClosed, style: FmwType.body),
          ),
        ],
      );
    }
    if (!completed && !job.canComplete) {
      final line = job.confirmedCount == 0 ? l.attNoWorkers : l.attErrNotEnded(whenShort(job.endAt));
      return ListView(
        children: [
          heading,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: FmwSizes.screenMargin),
            child: Text(line, style: FmwType.body),
          ),
        ],
      );
    }
    if (completed) return _completed(l, job, rows);
    return _marking(l, job, rows);
  }

  // ----- before completing -------------------------------------------------

  Widget _marking(AppLocalizations l, ApplicantJob job, List<ApplicantRow> rows) {
    final came = rows.where((r) => _marks[r.applicationId] == true).length;
    final no = rows.where((r) => _marks[r.applicationId] == false).length;
    final all = rows.isNotEmpty && rows.every((r) => _marks.containsKey(r.applicationId));
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, 0, FmwSizes.screenMargin, FmwSpacing.s4),
            children: [
              Semantics(header: true, child: Text(l.attJob(job.title, whenShort(job.startAt)), style: FmwType.title3)),
              const SizedBox(height: FmwSpacing.s3),
              FmwButton(
                label: l.attAllCame,
                kind: FmwButtonKind.secondary,
                onPressed: _busy
                    ? null
                    : () => setState(() => _marks.addAll({for (final r in rows) r.applicationId: true})),
              ),
              const SizedBox(height: FmwSpacing.s3),
              for (final r in rows) ...[
                _WorkerChoice(
                  name: r.displayName,
                  value: _marks[r.applicationId],
                  enabled: !_busy,
                  onChanged: (v) => setState(() => _marks[r.applicationId] = v),
                ),
                const SizedBox(height: FmwSpacing.s2),
              ],
              const SizedBox(height: FmwSpacing.s2),
              Text(l.attNote, style: FmwType.secondary),
              if (_error != null) ...[const SizedBox(height: FmwSpacing.s3), StatusBanner(message: _error!)],
            ],
          ),
        ),
        Material(
          color: FmwColors.paper,
          elevation: 4,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              FmwSizes.screenMargin,
              FmwSpacing.s3,
              FmwSizes.screenMargin,
              FmwSpacing.s3,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_marks.isNotEmpty)
                  Semantics(liveRegion: true, child: Text(l.attSummary(came, no), style: FmwType.bodyStrong)),
                if (!all) Text(l.attNeedAll, style: FmwType.secondary),
                const SizedBox(height: FmwSpacing.s2),
                FmwButton(
                  label: l.attComplete,
                  loading: _busy,
                  disabledReason: l.attNeedAll,
                  onPressed: all && !_busy ? () => _complete(rows, job) : null,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ----- after completing ---------------------------------------------------

  Widget _completed(AppLocalizations l, ApplicantJob job, List<ApplicantRow> rows) {
    final until = _latestCorrection(rows) ?? _justCompletedUntil;
    return ListView(
      padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, 0, FmwSizes.screenMargin, FmwSpacing.s6),
      children: [
        Semantics(header: true, child: Text(l.attJob(job.title, whenShort(job.startAt)), style: FmwType.title3)),
        const SizedBox(height: FmwSpacing.s3),
        if (_justCompletedUntil != null) ...[
          StatusBanner(message: l.attDone(whenShort(_justCompletedUntil!)), kind: StatusBannerKind.info),
          const SizedBox(height: FmwSpacing.s3),
        ],
        Text(until != null ? l.attCorrectUntil(whenShort(until)) : l.attClosed, style: FmwType.body),
        const SizedBox(height: FmwSpacing.s3),
        if (_error != null) ...[StatusBanner(message: _error!), const SizedBox(height: FmwSpacing.s3)],
        for (final r in rows) ...[_DoneRow(row: r, onChange: _change), const SizedBox(height: FmwSpacing.s2)],
      ],
    );
  }
}

/// One worker's two choices. Equal weight, a word and an icon each, never
/// colour alone, 48 dp high; they stack under the name at large text.
class _WorkerChoice extends StatelessWidget {
  const _WorkerChoice({required this.name, required this.value, required this.onChanged, this.enabled = true});
  final String name;
  final bool? value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final chosen = value == null ? null : (value! ? l.attCame : l.attNoShow);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: chosen == null ? name : '$name, $chosen',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: FmwColors.card,
          borderRadius: BorderRadius.circular(FmwRadii.md),
          border: Border.all(color: FmwColors.hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.all(FmwSpacing.s3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExcludeSemantics(child: Text(name, style: FmwType.title3)),
              const SizedBox(height: FmwSpacing.s2),
              LayoutBuilder(
                builder: (context, c) {
                  final cameButton = _Choice(
                    label: l.attCame,
                    icon: FmwIcons.check,
                    selected: value == true,
                    spokenName: name,
                    onTap: enabled ? () => onChanged(true) : null,
                  );
                  final noShowButton = _Choice(
                    label: l.attNoShow,
                    icon: FmwIcons.minus,
                    selected: value == false,
                    spokenName: name,
                    onTap: enabled ? () => onChanged(false) : null,
                  );
                  final stack = MediaQuery.textScalerOf(context).scale(16) > 24 || c.maxWidth < 260;
                  return stack
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            cameButton,
                            const SizedBox(height: FmwSpacing.s2),
                            noShowButton,
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(child: cameButton),
                            const SizedBox(width: FmwSpacing.s2),
                            Expanded(child: noShowButton),
                          ],
                        );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    required this.spokenName,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;
  final String spokenName;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: selected ? l.attChoiceSelected(spokenName, label) : l.attChoiceSpoken(spokenName, label),
      excludeSemantics: true,
      onTap: onTap,
      child: FmwInkWell(
        onTap: onTap,
        radius: FmwRadii.md,
        overlay: FmwColors.pressOverlayOnLight,
        builder: (context, _) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: FmwSizes.tapTarget),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? FmwColors.sage : Colors.transparent,
              borderRadius: BorderRadius.circular(FmwRadii.md),
              border: Border.all(color: selected ? FmwColors.ink : FmwColors.edge, width: selected ? 2 : 1),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: FmwSpacing.s3, vertical: FmwSpacing.s2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: FmwSizes.icon, color: FmwColors.ink),
                  const SizedBox(width: FmwSpacing.s2),
                  Flexible(child: Text(label, style: selected ? FmwType.bodyStrong : FmwType.body)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A marked worker after completion, with Change while the server allows it.
class _DoneRow extends StatelessWidget {
  const _DoneRow({required this.row, required this.onChange});
  final ApplicantRow row;
  final Future<void> Function(ApplicantRow row, bool attended) onChange;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final came = row.attendance == AttendanceOutcome.attended;
    final open = row.canCorrectUntil != null;
    final mark = came ? l.attCame : l.attNoShow;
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
              Wrap(
                spacing: FmwSpacing.s3,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(row.displayName, style: FmwType.title3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(came ? FmwIcons.check : FmwIcons.minus, size: 16, color: FmwColors.ink),
                      const SizedBox(width: FmwSpacing.s1),
                      Text(mark, style: FmwType.bodyStrong),
                    ],
                  ),
                ],
              ),
              if (open) ...[
                const SizedBox(height: FmwSpacing.s2),
                Text(l.attCorrectUntil(whenShort(row.canCorrectUntil!)), style: FmwType.secondary),
                const SizedBox(height: FmwSpacing.s2),
                FmwButton(
                  label: l.attChange,
                  kind: FmwButtonKind.secondary,
                  expand: false,
                  onPressed: () => onChange(row, !came),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "Mark Arun K. as no-show?" with one name, or the count and the names.
class _NoShowSheet extends StatelessWidget {
  const _NoShowSheet({required this.names, required this.firsts});
  final List<String> names;
  final List<String> firsts;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final many = names.length > 1;
    // The server fixes the exact time only when the job is completed, so the sheet names the window.
    final when = l.attNoShowWindow;
    return FmwSheetBody(
      title: many ? l.attNoShowTitleMany(names.length) : l.attNoShowTitle(names.first),
      actions: [
        FmwButton(label: l.attNoShowConfirm, serious: true, onPressed: () => Navigator.of(context).pop(true)),
        FmwButton(
          label: l.attNoShowKeep,
          kind: FmwButtonKind.secondary,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (many)
            for (final n in names) Text(n, style: FmwType.bodyStrong),
          if (many) const SizedBox(height: FmwSpacing.s2),
          Text(many ? l.attNoShowBodyMany(when) : l.attNoShowBody(firsts.first, when), style: FmwType.body),
        ],
      ),
    );
  }
}
