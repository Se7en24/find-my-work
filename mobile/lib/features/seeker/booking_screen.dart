import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/alerts_providers.dart';
import '../../app/safety_providers.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/work_providers.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/secure_window.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/job_text.dart';
import '../../widgets/money_text.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_pill.dart';
import '../../widgets/visible_refresh.dart';
import '../../widgets/when_text.dart';
import '../alerts/alert_sheets.dart';
import '../ratings/done_cards.dart';
import '../safety/safety_menu.dart';
import '../../data/safety/safety_api.dart';
import '../alerts/alert_target.dart';
import '../alerts/still_coming_card.dart';
import '../alerts/still_coming_sheet.dart';
import '../work/contact_buttons.dart';
import '../work/work_common.dart';
import 'apply_sheet.dart';
import 'booking_card.dart';
import 'cancel_booking_sheet.dart';
import 'owed_card.dart';
import 'feed/feed_parts.dart' show StatusBlock;

/// K09 Booking (UX 2.19.5): the full page of one application, and the only
/// place with the address, the employer's real name, the contact card and
/// "Cancel my booking". The window is secure while the booking is confirmed.
class BookingScreen extends ConsumerStatefulWidget {
  const BookingScreen({super.key, required this.applicationId, this.openSheet});
  final String applicationId;

  /// A sheet to open over the booking (the "Still coming?" alert).
  final AlertSheet? openSheet;

  @override
  ConsumerState<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends ConsumerState<BookingScreen> {
  bool _confirming = false;
  bool _opening = false;
  String? _comingError;
  bool _sheetPending = false;
  bool _firstAcceptChecked = false;

  @override
  void initState() {
    super.initState();
    _sheetPending = widget.openSheet == AlertSheet.stillComing;
    // One thing at a time: a booking opened for its question shows the question only.
    _firstAcceptChecked = _sheetPending;
  }

  /// K16 over K09. A tap always shows the current state: when the question was
  /// answered already (or cannot be answered) the page shows the answer, no sheet.
  void _afterBuild(MyApplication? app) {
    if (app == null) return;
    if (_sheetPending) {
      _sheetPending = false;
      if (app.canConfirm && app.confirmedAt == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _stillComing(app));
      }
      return;
    }
    if (!_firstAcceptChecked && app.bucket == MyBucket.confirmed && app.isAccepted && !app.awaitingCompletion) {
      _firstAcceptChecked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _firstConfirmed());
    }
  }

  /// The first confirmed booking: the second permission chance, or else the battery guide, once.
  Future<void> _firstConfirmed() async {
    if (!mounted) return;
    final push = ref.read(pushProvider.notifier);
    if (await push.batterySeen() || !mounted) return;
    if (ref.read(pushProvider).loaded && !ref.read(pushProvider).on && await push.maySecondChance()) {
      if (mounted) await askForAlerts(context, ref, AlertAsk.firstAcceptance);
      return;
    }
    if (!push.supportsBatteryGuide || !mounted) return;
    await showBatteryGuide(context, ref);
  }

  Future<void> _stillComing(MyApplication app) async {
    if (!mounted) return;
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final result = await showWorkSheet<StillComingResult>(context, builder: (_) => StillComingSheet(app: app));
    if (!mounted) return;
    if (result == StillComingResult.yes) {
      showFmwSnackOn(messenger, l.stillComingThanks);
    } else if (result == StillComingResult.cannot) {
      await _cancel(app);
    }
  }

  MyJobsController get _controller => ref.read(myJobsProvider.notifier);

  Future<void> _refresh() async {
    ref.invalidate(rescueProvider);
    await _controller.refresh();
    if (mounted) ref.invalidate(jobPlaceProvider(widget.applicationId));
  }

  Future<void> _confirm() async {
    if (_confirming) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _confirming = true;
      _comingError = null;
    });
    final error = await _controller.confirmComing(widget.applicationId);
    if (!mounted) return;
    setState(() {
      _confirming = false;
      if (error != null && error.code == ApiErrorCode.network) _comingError = l.bookingComingOffline;
    });
  }

  Future<void> _cancel(MyApplication app) async {
    if (_opening) return;
    setState(() => _opening = true);
    CancelPreview? preview;
    try {
      preview = await ref.read(workApiProvider).cancelPreview(app.id);
    } on ApiError catch (e, s) {
      // The sheet still works with the plain warning (S4-Q15).
      if (mounted) reportUiError(ref, e, s, 'cancel_preview');
    }
    if (!mounted) return;
    setState(() => _opening = false);
    final messenger = ScaffoldMessenger.of(context);
    final message = await showWorkSheet<String>(
      context,
      dismissible: false,
      builder: (_) => CancelBookingSheet(app: app, preview: preview),
    );
    if (message != null) showFmwSnackOn(messenger, message, duration: const Duration(seconds: 6));
  }

  Future<void> _withdraw(MyApplication app, {required bool standby}) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final done = await showWorkSheet<bool>(
      context,
      builder: (_) => WithdrawSheet(applicationId: app.id, leaveStandby: standby),
    );
    if (done == true) showFmwSnackOn(messenger, standby ? l.stubLeftStandby : l.withdrawDone);
  }

  /// The note under a cancelled or removed booking (UX 5.4): how many jobs are open that day, or that none are yet.
  /// Without the live window it keeps the plain "if jobs are open" line.
  String? _rescueLine(AppLocalizations l, MyApplication app, DateTime now) {
    final day = app.rescueDay;
    if (day == null || app.bucket != MyBucket.closed) return null;
    final r = ref.watch(rescueProvider).value;
    final word = rescueDayWord(l, now, day);
    if (r != null && r.day == day) return r.jobs.isEmpty ? l.rescueNone(word) : l.rescueLineOpen(r.jobs.length, word);
    return rescueText(l, app, now);
  }

  void _back() => context.canPop() ? context.pop() : context.go(Routes.myJobs);

  /// The page title: the plain "My booking", or what happened to the job.
  String _title(AppLocalizations l, MyApplication app) {
    if (app.bucket == MyBucket.done) return l.bookingDoneTitle;
    if (app.bucket == MyBucket.closed) {
      if (app.status == AppStatus.jobCancelled || app.closedReason == ClosedReason.jobCancelled) {
        return app.wasBooked ? l.bookingCancelledTitle : l.bookingTitle;
      }
      if (app.closedReason == ClosedReason.removed ||
          (app.status == AppStatus.released && app.closedReason != ClosedReason.notNeeded)) {
        return l.bookingRemovedTitle;
      }
    }
    return l.bookingTitle;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(myJobsProvider);
    final app = s.byId(widget.applicationId);
    _afterBuild(app);

    final Widget body;
    if (app != null) {
      body = _content(l, s, app);
    } else if (s.phase == LoadPhase.loading) {
      body = const Padding(
        padding: EdgeInsets.all(FmwSizes.screenMargin),
        child: SkeletonScope(child: SkeletonJobCard()),
      );
    } else if (s.phase == LoadPhase.failed) {
      body = StatusBlock(
        icon: s.offline ? FmwIcons.offline : FmwIcons.error,
        title: l.bookingLoadError,
        body: '',
        actions: [FmwButton(label: l.commonRetry, kind: FmwButtonKind.secondary, expand: false, onPressed: _refresh)],
      );
    } else {
      body = StatusBlock(
        icon: FmwIcons.info,
        title: l.workerJobUnavailableTitle,
        body: l.workerJobUnavailableBody,
        actions: [FmwButton(label: l.workerJobBack, expand: false, onPressed: () => context.go(Routes.jobs))],
      );
    }

    // The window is secure while the address or a contact button is on screen (a booked job, or an owed pair).
    return SecureScreen(
      active: (app?.isAccepted ?? false) || (app?.isOwed ?? false),
      child: Scaffold(
        backgroundColor: FmwColors.paper,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: FmwSizes.maxContentWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FmwTopBar.title(
                    title: app == null ? l.bookingTitle : _title(l, app),
                    onBack: _back,
                    trailing: [
                      if (app != null)
                        JobSafetyMenu(
                          jobId: app.jobId,
                          title: app.title,
                          employerName: app.employerName,
                          employerId: app.employerId,
                          booking: app.bucket == MyBucket.confirmed ? WorkerBooking(applicationId: app.id, startAt: app.startAt) : null,
                          onBlocked: _back,
                        ),
                    ],
                  ),
                  Expanded(
                    child: VisibleRefresh(
                      onRefresh: _refresh,
                      isOffline: () => ref.read(myJobsProvider).offline,
                      child: body,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(top: FmwSpacing.s6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(title, style: FmwType.title3)),
        const SizedBox(height: FmwSpacing.s2),
        ...children,
      ],
    ),
  );

  Widget _content(AppLocalizations l, MyJobsState s, MyApplication app) {
    final now = ref.watch(nowProvider);
    final start = FmwFormat.ist(app.startAt);
    final end = FmwFormat.ist(app.endAt);
    final pill = statusOf(l, app);
    final accepted = app.isAccepted;
    final confirmed = app.bucket == MyBucket.confirmed;
    final waitingMark = confirmed && app.awaitingCompletion;
    final offline = s.offline;
    final comp = ref.watch(compensationProvider);
    WorkerOwedItem? owed;
    for (final i in comp.worker.items) {
      if (i.applicationId == app.id && i.state != CompState.underReview) owed = i;
    }
    // The exact place is asked for only on this screen, only when accepted.
    final place = accepted && !offline && !app.underReview ? ref.watch(jobPlaceProvider(app.id)) : null;
    final employer =
        place?.value?.employerName ?? (app.employerName.isEmpty ? l.feedEmployerFallback : app.employerName);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s8),
        children: [
          if (stillComingDue(app))
            StillComingCard(
              app: app,
              margin: const EdgeInsets.only(bottom: FmwSpacing.s3),
              onAnswer: () => _stillComing(app),
            ),
          if (confirmed && !waitingMark) ...[
            const SizedBox(height: 8, child: ColoredBox(color: FmwColors.lime)),
            const SizedBox(height: FmwSpacing.s3),
            Semantics(header: true, child: Text(l.bookingConfirmedTitle, style: FmwType.title1)),
            const SizedBox(height: FmwSpacing.s2),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: FmwSpacing.s2,
              runSpacing: FmwSpacing.s1,
              children: [
                StatusPill(status: pill.status, label: pill.label),
                if (app.bucket == MyBucket.done && app.disputeState == DisputeState.open)
                  StatusPill(status: PillStatus.waiting, label: l.underReviewShort),
              ],
            ),
          ),
          const SizedBox(height: FmwSpacing.s3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(FmwIcons.forSlug(app.categorySlug), size: FmwSizes.iconCard),
              const SizedBox(width: FmwSpacing.s3),
              Expanded(child: Text(app.title, style: FmwType.title2)),
            ],
          ),
          const SizedBox(height: FmwSpacing.s2),
          Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: MoneyText(amount: app.payInr, period: app.payType.word(l), semanticPeriod: app.payType.spoken(l)),
            ),
          ),
          const SizedBox(height: FmwSpacing.s1),
          WhenText(start: start, end: end, now: FmwFormat.ist(now)),
          if (app.areaName != null) Text(app.areaName!, style: FmwType.secondary),

          if (app.bucket == MyBucket.pending) ...[
            const SizedBox(height: FmwSpacing.s3),
            if (app.appliedAt != null) Text(l.bookingPendingLine(agoText(l, now, app.appliedAt!)), style: FmwType.body),
          ] else if (app.bucket == MyBucket.standby) ...[
            const SizedBox(height: FmwSpacing.s3),
            for (final line in stubLines(l, app, now, null)) Text(line, style: FmwType.body),
            Text(l.bookingStandbyContact, style: FmwType.body),
          ] else if (app.bucket == MyBucket.closed) ...[
            const SizedBox(height: FmwSpacing.s3),
            Text(closedLine(l, app, s.ownClose[app.id]), style: FmwType.body),
            if (app.compensationStatus == CompState.underReview) ...[
              const SizedBox(height: FmwSpacing.s2),
              NoteRow(text: l.compWorkerReview, icon: FmwIcons.info, color: FmwColors.ink),
            ],
            if (_rescueLine(l, app, now) case final rescue?) ...[
              const SizedBox(height: FmwSpacing.s2),
              NoteRow(text: rescue, icon: FmwIcons.info, color: FmwColors.ink),
              const SizedBox(height: FmwSpacing.s3),
              FmwButton(
                label: l.myJobsEmptyCta,
                kind: FmwButtonKind.secondary,
                expand: false,
                onPressed: () => context.go(Routes.jobs),
              ),
            ],
          ] else if (app.bucket == MyBucket.done) ...[
            const SizedBox(height: FmwSpacing.s3),
            Text(doneLine(l, app), style: FmwType.body),
            if (app.outcome == AttendanceOutcome.attended) ...[
              if (app.paidState != null) ...[const SizedBox(height: FmwSpacing.s4), PaidCard(app: app)],
              if (app.canRate || app.rated || app.rateUntil != null) ...[const SizedBox(height: FmwSpacing.s3), RateCard(app: app)],
            ],
            if (app.outcome == AttendanceOutcome.noShow) ...[const SizedBox(height: FmwSpacing.s3), DisputeBlock(app: app)],
          ] else if (waitingMark) ...[
            const SizedBox(height: FmwSpacing.s3),
            Text(l.stubAwaitingMark, style: FmwType.body),
          ] else if (app.movedUp && app.confirmedAt == null) ...[
            const SizedBox(height: FmwSpacing.s3),
            Text(l.stubPromoted, style: FmwType.body),
          ],

          if (app.bucket == MyBucket.pending || app.bucket == MyBucket.standby) ...[
            NoteRow(text: l.workerJobLockExact, icon: FmwIcons.lock, spoken: l.bookingAddressLocked),
          ],

          if (owed != null) ...[
            const SizedBox(height: FmwSpacing.s6),
            OwedCard(
              item: owed,
              settledAmount: comp.settledNow[owed.recordId],
              removed: app.closedReason == ClosedReason.removed,
            ),
          ],

          _section(l.bookingEmployer, [Text(employer, style: FmwType.bodyStrong)]),

          if (accepted && !app.underReview) _section(l.bookingAddress, _address(l, app, offline, place)),

          if (app.canConfirm) ...[
            const SizedBox(height: FmwSpacing.s6),
            if (_comingError != null) ...[
              Semantics(
                liveRegion: true,
                child: Text(_comingError!, style: FmwType.body.copyWith(color: FmwColors.danger)),
              ),
              const SizedBox(height: FmwSpacing.s2),
            ],
            FmwButton(
              label: l.bookingComingButton,
              hint: l.bookingComingHint,
              loading: _confirming,
              onPressed: _confirm,
            ),
            const SizedBox(height: FmwSpacing.s2),
            Text(l.bookingComingHelp, style: FmwType.secondary),
          ] else if (confirmed && app.confirmedAt != null) ...[
            const SizedBox(height: FmwSpacing.s4),
            // W05: the line replaces the button once.
            NoteRow(
              text: l.bookingComingDoneAt(whenShort(app.confirmedAt!)),
              icon: FmwIcons.check,
              color: FmwColors.success,
            ),
          ],

          if (accepted) _section(l.bookingContact, _contact(l, app, offline, employer, now)),

          if (app.cancelAction == CancelAction.withdraw) ...[
            const SizedBox(height: FmwSpacing.s6),
            FmwButton(
              label: l.workerJobWithdraw,
              kind: FmwButtonKind.secondary,
              onPressed: () => _withdraw(app, standby: false),
            ),
          ],
          if (app.cancelAction == CancelAction.leaveStandby) ...[
            const SizedBox(height: FmwSpacing.s6),
            FmwButton(
              label: l.leaveStandby,
              kind: FmwButtonKind.secondary,
              onPressed: () => _withdraw(app, standby: true),
            ),
          ],
          if (app.cancelAction == CancelAction.cancelBooking) ...[
            const SizedBox(height: FmwSpacing.s6),
            FmwButton(
              label: l.cancelBookingButton,
              kind: FmwButtonKind.secondary,
              loading: _opening,
              onPressed: () => _cancel(app),
            ),
          ],
          if (accepted) ...[const SizedBox(height: FmwSpacing.s4), Text(l.bookingPayNote, style: FmwType.secondary)],
        ],
      ),
    );
  }

  List<Widget> _connect(AppLocalizations l, String message) => [
    Text(message, style: FmwType.body),
    Align(
      alignment: Alignment.centerLeft,
      child: FmwButton(label: l.commonRetry, kind: FmwButtonKind.secondary, expand: false, onPressed: _refresh),
    ),
  ];

  List<Widget> _address(AppLocalizations l, MyApplication app, bool offline, AsyncValue<JobPlace>? place) {
    if (offline || place == null) return _connect(l, l.bookingOffline);
    final error = place.hasError ? place.error : null;
    if (error is ApiError) {
      // The server refuses after the window (job end plus 6 hours).
      if (error.code == ApiErrorCode.notAccepted) return [Text(l.bookingAddressHidden, style: FmwType.body)];
      return _connect(l, error.code == ApiErrorCode.network ? l.bookingOffline : l.bookingLoadError);
    }
    final p = place.value;
    if (p == null) {
      return const [SkeletonScope(child: SkeletonBox(height: 40))];
    }
    return [
      if (p.address != null) Text(p.address!, style: FmwType.body),
      if (p.lat != null && p.lng != null) ...[
        const SizedBox(height: FmwSpacing.s2),
        FmwButton(
          label: l.bookingDirections,
          icon: FmwIcons.directions,
          kind: FmwButtonKind.secondary,
          onPressed: () => unawaited(ref.read(contactLauncherProvider).directions(p.lat!, p.lng!)),
        ),
      ],
    ];
  }

  List<Widget> _contact(AppLocalizations l, MyApplication app, bool offline, String employer, DateTime now) {
    if (app.underReview) return [Text(l.contactHeld, style: FmwType.body)];
    if (offline) return _connect(l, l.bookingOffline);
    if (app.contactAllowed) {
      return [
        ContactButtons(applicationId: app.id, name: employer, until: app.contactExpiresAt, onDenied: _refresh),
        // Report a problem, from the contact section (UX_FLOWS section 9).
        if (ref.watch(reportsOnProvider))
          Align(
            alignment: Alignment.centerLeft,
            child: FmwButton(
              label: l.reportContactLink,
              kind: FmwButtonKind.text,
              expand: false,
              onPressed: () => runReportFlow(context, ref, target: ReportTarget.job, targetId: app.jobId, forWorker: true),
            ),
          ),
      ];
    }
    final ended = app.contactExpiresAt != null && now.isAfter(app.contactExpiresAt!);
    return [Text(ended ? l.contactClosed : l.contactDenied, style: FmwType.body)];
  }
}
