import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/hiring.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/session.dart';
import '../../app/work_providers.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/applicant_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_chip.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_banner.dart';
import '../../widgets/status_pill.dart';
import '../../widgets/visible_refresh.dart';
import '../seeker/apply_sheet.dart' show noteLabel;
import '../seeker/feed/feed_parts.dart' show StatusBlock;
import '../work/contact_buttons.dart';
import '../ratings/rating_sheet.dart';
import '../safety/safety_menu.dart';
import '../work/work_common.dart';
import 'remove_sheet.dart';

const String _backupsSeenFlag = 'backups_how';

/// The contact window shown on "You can call until" (job end plus 48 hours).
const Duration contactWindowAfterEnd = Duration(hours: 48);

/// E08 Applicants (UX 2.19.7): Pending, Confirmed, Backups and Closed. The
/// route wraps it in a secure window; nothing here is saved on the phone.
class ApplicantsScreen extends ConsumerStatefulWidget {
  const ApplicantsScreen({super.key, required this.jobId});
  final String jobId;

  @override
  ConsumerState<ApplicantsScreen> createState() => _ApplicantsScreenState();
}

class _ApplicantsScreenState extends ConsumerState<ApplicantsScreen> {
  ApplicantBucket? _chosen;
  String? _banner;
  bool _howSeen = true;
  String? _opening;
  late final DecisionQueue _queue = ref.read(decisionQueueProvider.notifier);
  StreamSubscription<DecisionResult>? _results;

  ApplicantsController get _controller => ref.read(applicantsProvider(widget.jobId).notifier);

  @override
  void initState() {
    super.initState();
    _results = _queue.results.listen(_onResult);
    final user = ref.read(sessionProvider).me?.userId ?? '';
    ref.read(seenFlagsProvider).seen(user, _backupsSeenFlag).then((seen) {
      if (mounted) setState(() => _howSeen = seen);
    });
  }

  @override
  void dispose() {
    _results?.cancel();
    // Leaving the screen sends what was still inside its 5 seconds.
    final queue = _queue;
    Future.microtask(queue.flush);
    super.dispose();
  }

  bool get _trusted => ref.read(sessionProvider).me?.employer?.isNewEmployer == false;

  void _onResult(DecisionResult r) {
    if (!mounted || r.decision.jobId != widget.jobId) return;
    final l = AppLocalizations.of(context);
    final name = r.decision.name;
    final error = r.error;
    if (error != null) {
      // The pause is news: read the status again.
      if (error.code == ApiErrorCode.hiringPaused) {
        unawaited(ref.read(sessionProvider.notifier).refresh().catchError((Object _) {}));
      }
      setState(() {
        _banner = switch (error.code) {
          ApiErrorCode.hiringPaused => l.hiringAcceptPaused,
          ApiErrorCode.jobFull => l.applicantErrFull,
          ApiErrorCode.seekerUnavailable => l.applicantErrUnavailable(name),
          ApiErrorCode.jobUnderReview ||
          ApiErrorCode.jobNotOpen ||
          ApiErrorCode.jobStarted ||
          ApiErrorCode.applicationsClosed => l.applicantErrJob,
          ApiErrorCode.invalidState || ApiErrorCode.notFound => l.applicantErrGone,
          ApiErrorCode.network => l.applicantErrOffline,
          _ => l.commonServerError,
        };
      });
      return;
    }
    setState(() => _banner = null);
    showFmwSnack(context, switch (r.outcome!) {
      DecideOutcome.confirmed => _trusted ? l.applicantAcceptedTrusted(name) : l.applicantAcceptedNew(name),
      DecideOutcome.backup => l.applicantAcceptedBackup(name),
      DecideOutcome.rejected => l.applicantRejected(name),
    });
  }

  void _decide(ApplicantRow row, {required bool accept}) {
    final l = AppLocalizations.of(context);
    setState(() => _banner = null);
    _queue.schedule(
      PendingDecision(jobId: widget.jobId, applicationId: row.applicationId, name: row.displayName, accept: accept),
    );
    showFmwSnack(
      context,
      l.applicantSending,
      actionLabel: l.applicantUndo,
      onAction: () => _queue.undo(row.applicationId),
      duration: undoWindow,
    );
  }

  Future<void> _remove(ApplicantRow row, ApplicantJob job) async {
    if (_opening != null) return;
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() {
      _opening = row.applicationId;
      _banner = null;
    });
    RemovePreview preview;
    try {
      preview = await ref.read(workApiProvider).removePreview(row.applicationId);
    } on ApiError catch (e, s) {
      if (!mounted) return;
      reportUiError(ref, e, s, 'remove_preview');
      final started = !job.startAt.isAfter(ref.read(clockProvider)());
      setState(() {
        _opening = null;
        _banner = switch (e.code) {
          ApiErrorCode.invalidState => started ? l.removeErrStarted : l.removeErrCancelled(row.displayName),
          ApiErrorCode.notFound => l.applicantErrGone,
          ApiErrorCode.network => l.commonNoInternetKept,
          _ => l.commonServerError,
        };
      });
      unawaited(_controller.refresh(own: true));
      return;
    }
    if (!mounted) return;
    setState(() => _opening = null);
    final outcome = await showWorkSheet<RemoveOutcome>(
      context,
      builder: (_) => RemoveSheet(applicationId: row.applicationId, preview: preview, jobStart: job.startAt),
    );
    if (outcome != null) {
      showFmwSnackOn(
        messenger,
        outcome.message,
        actionLabel: outcome.seeOwed ? l.removeSeeOwed : null,
        onAction: outcome.seeOwed ? () => unawaited(router.push(Routes.owed)) : null,
        duration: outcome.seeOwed ? const Duration(seconds: 8) : const Duration(seconds: 4),
      );
    }
    if (mounted) unawaited(_controller.refresh(own: true));
  }

  /// When the next Remind is allowed, per worker (the server says; once per 2 hours).
  final Map<String, DateTime> _remindNext = {};
  final Set<String> _reminding = {};

  Widget _remindButton(AppLocalizations l, ApplicantRow r) {
    final now = ref.read(clockProvider)();
    final next = _remindNext[r.applicationId];
    final waiting = next != null && next.isAfter(now);
    return FmwButton(
      label: waiting ? l.remindedAgo(agoText(l, now, next.subtract(const Duration(hours: 2)))) : l.remindButton,
      kind: FmwButtonKind.secondary,
      loading: _reminding.contains(r.applicationId),
      onPressed: waiting ? null : () => _remind(r),
    );
  }

  Future<void> _remind(ApplicantRow r) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _reminding.add(r.applicationId));
    String message;
    try {
      final next = await ref.read(workApiProvider).remind(r.applicationId);
      if (next != null) _remindNext[r.applicationId] = next;
      message = l.remindSent;
    } on ApiError catch (e) {
      switch (e.code) {
        case ApiErrorCode.remindTooSoon:
          final secs = int.tryParse(e.hint ?? '');
          if (secs != null) _remindNext[r.applicationId] = DateTime.fromMillisecondsSinceEpoch(secs * 1000, isUtc: true);
          message = l.remindTooSoon;
        case ApiErrorCode.invalidState:
          unawaited(_controller.refresh(own: true));
          message = l.remindInvalid;
        case ApiErrorCode.notFound:
          unawaited(_controller.refresh(own: true));
          message = l.remindGone;
        case ApiErrorCode.rateLimited:
          message = l.remindRateLimited;
        default:
          message = l.remindFailed;
      }
    }
    if (!mounted) return;
    setState(() => _reminding.remove(r.applicationId));
    showFmwSnackOn(messenger, message);
  }

  /// The three dots of one person (D33 #1): Report and Block, never a swipe. A Confirmed worker shows the
  /// cost of blocking (same as removing) in the sheet before the button works (D33 #9).
  /// D34 #1: on a job that has started a block changes nothing for the booking.
  bool get _started {
    final start = ref.read(applicantsProvider(widget.jobId)).job?.startAt;
    return start != null && !start.isAfter(ref.read(clockProvider)());
  }

  Widget _menu(ApplicantRow r, {bool booked = false}) => PersonSafetyMenu(
    userId: r.workerId,
    name: r.displayName,
    costApplicationId: booked && !_started && r.status == AppStatus.accepted ? r.applicationId : null,
    bookingStarted: booked && _started && r.status == AppStatus.accepted,
    onBlocked: () => unawaited(_controller.refresh(own: true)),
  );

  Future<void> _rate(ApplicantRow r, ApplicantJob job) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final result = await showRatingSheet(
      context,
      applicationId: r.applicationId,
      subject: r.displayName,
      jobLine: l.paidJobLine(job.title, whenShort(job.startAt)),
      until: r.rateUntil!,
      forWorker: false,
    );
    if (result == null) return;
    unawaited(_controller.refresh(own: true));
    if (result == RatingResult.sent) showFmwSnackOn(messenger, l.rateSent(whenDated(r.rateUntil!)));
  }

  Future<void> _swap(ApplicantRow worker, ApplicantRow backup) async {
    await showWorkSheet<bool>(
      context,
      builder: (_) => SwapSheet(worker: worker, backup: backup),
    );
    if (mounted) unawaited(_controller.refresh(own: true));
  }

  Future<void> _howBackupsWork() async {
    final l = AppLocalizations.of(context);
    await showWorkSheet<void>(
      context,
      builder: (ctx) => FmwSheetBody(
        title: l.backupsHow,
        actions: [FmwButton(label: l.backupsGotIt, onPressed: () => Navigator.of(ctx).pop())],
        child: Text(l.backupsHeader, style: FmwType.body),
      ),
    );
    final user = ref.read(sessionProvider).me?.userId ?? '';
    await ref.read(seenFlagsProvider).mark(user, _backupsSeenFlag);
    if (mounted) setState(() => _howSeen = true);
  }

  String _chipName(AppLocalizations l, ApplicantBucket b) => switch (b) {
    ApplicantBucket.pending => l.statusPending,
    ApplicantBucket.confirmed => l.statusConfirmed,
    ApplicantBucket.backup => l.applicantsChipBackupsPlain,
    ApplicantBucket.closed => l.applicantsChipClosed,
  };

  String _chipLabel(AppLocalizations l, ApplicantBucket b, int n) => switch (b) {
    ApplicantBucket.pending => l.applicantsChipPending(n),
    ApplicantBucket.confirmed => l.applicantsChipConfirmed(n),
    ApplicantBucket.backup => l.applicantsChipBackups(n),
    ApplicantBucket.closed => l.applicantsChipClosed,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(applicantsProvider(widget.jobId));
    void back() => context.canPop() ? context.pop() : context.go(Routes.posts);

    return Scaffold(
      backgroundColor: FmwColors.paper,
      body: ScreenFrame(
        topBar: FmwTopBar.title(title: s.job?.title ?? l.applicantsTitle, onBack: back),
        child: VisibleRefresh(
          onRefresh: () => _controller.refresh(),
          isOffline: () => ref.read(applicantsProvider(widget.jobId)).offline,
          onBackground: () => _queue.flush(),
          child: _body(l, s),
        ),
      ),
    );
  }

  Widget _body(AppLocalizations l, ApplicantsState s) {
    final job = s.job;
    if (s.phase == LoadPhase.failed) {
      return Center(
        child: SingleChildScrollView(
          child: StatusBlock(
            icon: s.offline ? FmwIcons.offline : FmwIcons.error,
            title: s.offline ? l.applicantsOffline : l.applicantsLoadError,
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
      return SingleChildScrollView(
        padding: const EdgeInsets.all(FmwSizes.screenMargin),
        child: Column(
          children: [
            const SkeletonScope(
              child: Column(
                children: [
                  SkeletonJobCard(),
                  SizedBox(height: FmwSpacing.s3),
                  SkeletonJobCard(),
                ],
              ),
            ),
            if (s.slow) ...[
              Semantics(liveRegion: true, child: Text(l.commonSlow, style: FmwType.secondary)),
              FmwButton(
                label: l.commonRetry,
                kind: FmwButtonKind.text,
                expand: false,
                onPressed: () => _controller.refresh(),
              ),
            ],
          ],
        ),
      );
    }

    final queued = ref.watch(decisionQueueProvider);
    final now = ref.watch(nowProvider);
    final total = ApplicantBucket.values.fold(0, (a, b) => a + s.count(b));
    final chosen =
        _chosen ?? (s.count(ApplicantBucket.pending) > 0 ? ApplicantBucket.pending : ApplicantBucket.confirmed);
    final start = FmwFormat.ist(job.startAt);
    final end = FmwFormat.ist(job.endAt);

    // A decision waiting out its 5 seconds already counts against the places.
    final queuedAccepts = queued.values.where((d) => d.jobId == widget.jobId && d.accept).length;
    final free = math.max(0, job.neededCount - job.confirmedCount);
    final confirmedLeft = math.max(0, free - queuedAccepts);
    final int overflow = math.max(0, queuedAccepts - free);
    final int backupLeft = math.max(0, job.backupCount - job.backupFilled - overflow);

    final rows = s.rows(chosen);
    return RefreshIndicator(
      onRefresh: () => _controller.refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(0, 0, 0, FmwSpacing.s8),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: FmwSizes.screenMargin),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${FmwFormat.day(start, FmwFormat.ist(now), l)} ${FmwFormat.range(start, end)}',
                  style: FmwType.secondaryStrong,
                ),
                Text(
                  l.applicantsCounts(job.confirmedCount, job.neededCount, job.backupFilled, job.backupCount),
                  style: FmwType.bodyStrong,
                ),
                if (job.confirmedCount >= job.neededCount && job.backupFilled < job.backupCount)
                  Text(l.applicantsFullBackupsOpen, style: FmwType.body),
                if (job.underReview) StatusBanner(message: l.heldBanner, kind: StatusBannerKind.info),
                if (job.backupCount > 0 && !_howSeen)
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(l.backupsOn, style: FmwType.secondary),
                      FmwButton(
                        label: l.backupsHow,
                        kind: FmwButtonKind.text,
                        expand: false,
                        onPressed: _howBackupsWork,
                      ),
                    ],
                  ),
              ],
            ),
          ),
          if (s.changeSerial > 0)
            Semantics(
              liveRegion: true,
              label: l.applicantsUpdatedSpoken,
              child: const SizedBox(width: double.infinity, height: 1),
            ),
          if (s.offline || _banner != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, 0),
              child: StatusBanner(message: _banner ?? l.applicantsOffline),
            ),
          if (total == 0)
            SizedBox(
              height: 420,
              child: EmptyState(title: l.applicantsEmptyTitle, body: l.applicantsEmptyBody),
            )
          else ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: FmwSizes.screenMargin),
              child: Row(
                children: [
                  for (final b in ApplicantBucket.values) ...[
                    FmwFilterChip(
                      label: _chipLabel(l, b, s.count(b)),
                      semanticLabel: l.myJobsChipSpoken(_chipName(l, b), s.count(b)),
                      selected: b == chosen,
                      onSelected: (_) => setState(() => _chosen = b),
                    ),
                    const SizedBox(width: FmwSpacing.s2),
                  ],
                ],
              ),
            ),
            const SizedBox(height: FmwSpacing.s2),
            if (chosen == ApplicantBucket.backup) _note(l.backupsHeader),
            if (chosen == ApplicantBucket.confirmed && s.movedUp != null)
              _note(l.backupMovedUp(s.movedUp!), updated: true),
            if (chosen == ApplicantBucket.closed && s.cancelled != null)
              _note(l.workerCancelledNote(s.cancelled!), updated: true),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.all(FmwSpacing.s6),
                child: Text(
                  l.applicantsEmptyChip(_chipName(l, chosen)),
                  textAlign: TextAlign.center,
                  style: FmwType.body.copyWith(color: FmwColors.ink2),
                ),
              ),
            for (final r in rows)
              Padding(
                key: ValueKey(r.applicationId),
                padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, 0, FmwSizes.screenMargin, FmwSpacing.s3),
                child: switch (chosen) {
                  ApplicantBucket.pending => _pending(l, r, queued[r.applicationId], confirmedLeft, backupLeft, now),
                  ApplicantBucket.confirmed => _confirmed(l, r, job, s),
                  ApplicantBucket.backup => _backup(l, r),
                  ApplicantBucket.closed => _closed(l, r),
                },
              ),
            if (s.next[chosen] != null)
              Center(
                child: FmwButton(
                  label: l.myJobsMore,
                  kind: FmwButtonKind.secondary,
                  expand: false,
                  onPressed: () => _controller.loadMore(chosen),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _note(String text, {bool updated = false}) => Padding(
    padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, 0, FmwSizes.screenMargin, FmwSpacing.s3),
    child: NoteRow(text: text, color: updated ? FmwColors.info : FmwColors.ink2),
  );

  List<Widget> _notes(AppLocalizations l, ApplicantRow r) => [
    for (final n in r.notes) Text(noteLabel(l, n), style: FmwType.body),
  ];

  Widget _pending(
    AppLocalizations l,
    ApplicantRow r,
    PendingDecision? queued,
    int confirmedLeft,
    int backupLeft,
    DateTime now,
  ) {
    final details = [
      ..._notes(l, r),
      if (r.appliedAt != null) Text(l.applicantApplied(agoText(l, now, r.appliedAt!)), style: FmwType.secondary),
      NoteRow(text: _trusted ? l.applicantLockTrusted : l.applicantLockNew, icon: FmwIcons.lock, color: FmwColors.info),
    ];
    if (queued != null) {
      final text = queued.accept ? l.applicantAccepting(r.displayName) : l.applicantRejecting(r.displayName);
      return ApplicantCard(
        row: r,
        trailing: _menu(r),
        details: details,
        actions: [
          Semantics(liveRegion: true, child: Text(text, style: FmwType.bodyStrong)),
          const SizedBox(height: FmwSpacing.s2),
          if (!queued.sending) ...[
            const _DrainLine(),
            const SizedBox(height: FmwSpacing.s2),
            FmwButton(
              label: l.applicantUndo,
              kind: FmwButtonKind.secondary,
              onPressed: () {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                _queue.undo(r.applicationId);
              },
            ),
          ],
        ],
      );
    }
    final asBackup = confirmedLeft == 0 && backupLeft > 0;
    final full = confirmedLeft == 0 && backupLeft == 0;
    // A hiring pause stops accepting (Reject still works).
    final paused = ref.watch(hiringGateProvider) == HiringGate.paused;
    return ApplicantCard(
      row: r,
      trailing: _menu(r),
      details: details,
      actions: [
        FmwButton(
          label: asBackup ? l.applicantAcceptBackup : l.applicantAccept,
          disabledReason: paused ? l.hiringAcceptPaused : (full ? l.applicantFull : null),
          onPressed: full || paused ? null : () => _decide(r, accept: true),
        ),
        if (asBackup)
          Padding(
            padding: const EdgeInsets.only(top: FmwSpacing.s1),
            child: Text(l.applicantAcceptBackupNote, style: FmwType.secondary),
          ),
        const SizedBox(height: FmwSpacing.s2),
        FmwButton(label: l.applicantReject, kind: FmwButtonKind.secondary, onPressed: () => _decide(r, accept: false)),
        if (paused)
          Padding(
            padding: const EdgeInsets.only(top: FmwSpacing.s1),
            child: Text(l.hiringAcceptPaused, style: FmwType.secondary),
          ),
        if (full)
          Padding(
            padding: const EdgeInsets.only(top: FmwSpacing.s1),
            child: Text(l.applicantFull, style: FmwType.secondary),
          ),
      ],
    );
  }

  Widget _confirmed(AppLocalizations l, ApplicantRow r, ApplicantJob job, ApplicantsState s) {
    final backups = s.rows(ApplicantBucket.backup);
    final waiting = r.contactState == ContactState.waitingWorker;
    return ApplicantCard(
      row: r,
      trailing: _menu(r, booked: true),
      statusPill: StatusPill(status: PillStatus.confirmed, label: l.statusConfirmed),
      details: [
        // W05: "Said yes" appears when the worker has tapped.
        if (r.saidYes) NoteRow(text: l.applicantSaidYes, icon: FmwIcons.check, color: FmwColors.success),
        // After completion: the employer's own mark (E12 changes it inside the 48 hours).
        if (r.attendance != null)
          NoteRow(
            text: r.attendance == AttendanceOutcome.attended ? l.attCame : l.attNoShow,
            icon: r.attendance == AttendanceOutcome.attended ? FmwIcons.check : FmwIcons.minus,
            color: FmwColors.ink,
          ),
        if (waiting) ...[
          const SizedBox(height: FmwSpacing.s1),
          Align(
            alignment: Alignment.centerLeft,
            child: StatusPill(status: PillStatus.waiting, label: l.statusWaiting),
          ),
          const SizedBox(height: FmwSpacing.s1),
          Text(l.applicantWaiting(r.firstName), style: FmwType.bodyStrong),
          NoteRow(text: l.applicantWaitingHelp, icon: FmwIcons.lock, color: FmwColors.info),
        ],
        if (r.contactState == ContactState.expired) Text(l.contactClosed, style: FmwType.body),
        if (r.contactState == ContactState.none && job.underReview) Text(l.underReviewShort, style: FmwType.body),
      ],
      actions: [
        if (r.contactState == ContactState.available) ...[
          ContactButtons(
            applicationId: r.applicationId,
            name: r.firstName,
            until: job.endAt.add(contactWindowAfterEnd),
            onDenied: () => _controller.refresh(own: true),
          ),
          const SizedBox(height: FmwSpacing.s3),
        ],
        if (r.canSwap && backups.isNotEmpty) ...[
          FmwButton(
            label: l.swapButton(backups.first.displayName),
            kind: FmwButtonKind.secondary,
            onPressed: () => _swap(r, backups.first),
          ),
          const SizedBox(height: FmwSpacing.s2),
        ],
        if (r.status == AppStatus.attended && r.canRate && r.rateUntil != null) ...[
          FmwButton(label: l.rateRowRate, kind: FmwButtonKind.secondary, onPressed: () => _rate(r, job)),
          const SizedBox(height: FmwSpacing.s2),
        ] else if (r.status == AppStatus.attended && r.rated)
          Text(l.rateRowDone, style: FmwType.body),
        // Any booked worker who has not said yes; the server refuses (INVALID_STATE) while the question is not sent yet.
        if (!r.saidYes && r.status == AppStatus.accepted) ...[
          _remindButton(l, r),
          const SizedBox(height: FmwSpacing.s2),
        ],
        if (r.canUnaccept)
          FmwButton(
            label: l.removeButton,
            kind: FmwButtonKind.secondary,
            loading: _opening == r.applicationId,
            onPressed: () => _remove(r, job),
          ),
      ],
    );
  }

  Widget _backup(AppLocalizations l, ApplicantRow r) => ApplicantCard(
    row: r,
    trailing: _menu(r),
    statusPill: StatusPill(status: PillStatus.standby, label: l.applicantBackupNumber(r.backupPosition ?? 1)),
    details: [
      ..._notes(l, r),
      NoteRow(text: l.applicantBackupContact, icon: FmwIcons.lock, color: FmwColors.info),
    ],
  );

  /// Neutral rows with no actions. A worker's cancel shows no kind and no reason.
  Widget _closed(AppLocalizations l, ApplicantRow r) {
    final text = switch (r.status) {
      AppStatus.withdrawn => l.closedCancelled(r.displayName),
      AppStatus.released => l.closedRemoved(r.displayName),
      AppStatus.rejected => l.closedNotSelected(r.displayName),
      _ => '${r.displayName}, ${l.statusClosed}',
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: FmwColors.card,
        borderRadius: BorderRadius.circular(FmwRadii.md),
        border: Border.all(color: FmwColors.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(FmwSpacing.s4),
        child: Row(
          children: [
            const Icon(FmwIcons.minus, size: 16, color: FmwColors.muted),
            const SizedBox(width: FmwSpacing.s2),
            Expanded(child: Text(text, style: FmwType.body)),
          ],
        ),
      ),
    );
  }
}

/// The 5 second line. Visual only; it stands still under reduce motion.
class _DrainLine extends StatelessWidget {
  const _DrainLine();

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: reduce ? 1 : 0),
        duration: reduce ? Duration.zero : undoWindow,
        builder: (context, v, _) =>
            LinearProgressIndicator(value: v, color: FmwColors.lime, backgroundColor: FmwColors.hairline),
      ),
    );
  }
}
