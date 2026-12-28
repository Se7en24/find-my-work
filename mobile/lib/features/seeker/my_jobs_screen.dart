import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/alerts_providers.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/session.dart';
import '../../app/work_providers.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_chip.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/visible_refresh.dart';
import '../work/work_common.dart';
import '../alerts/alert_target.dart' show AlertSheet;
import '../alerts/still_coming_card.dart';
import '../reliability/reliability_banner.dart';
import 'apply_sheet.dart';
import 'booking_card.dart';
import 'owed_card.dart';
import 'feed/feed_parts.dart' show FeedBanner, FeedBannerKind, StatusBlock;

/// K08 My Jobs (UX 2.19.4): Confirmed, Pending, Standby and Closed, each in the
/// server's order. Cancel, address and contact live on the booking screen.
class MyJobsScreen extends ConsumerStatefulWidget {
  const MyJobsScreen({super.key});

  @override
  ConsumerState<MyJobsScreen> createState() => _MyJobsScreenState();
}

class _MyJobsScreenState extends ConsumerState<MyJobsScreen> {
  MyBucket? _chosen;

  @override
  void initState() {
    super.initState();
    // A "Not selected" alert opens this tab on the Closed chip.
    final asked = ref.read(myJobsChipRequestProvider);
    if (asked != null) {
      _chosen = asked;
      Future.microtask(() {
        if (mounted) ref.read(myJobsChipRequestProvider.notifier).clear();
      });
    }
  }
  final Set<String> _confirming = {};
  final Map<String, String> _errors = {};

  MyJobsController get _controller => ref.read(myJobsProvider.notifier);

  String _chipName(AppLocalizations l, MyBucket b) => switch (b) {
    MyBucket.confirmed => l.statusConfirmed,
    MyBucket.pending => l.statusPending,
    MyBucket.standby => l.myJobsChipStandbyPlain,
    MyBucket.done => l.statusDone,
    MyBucket.closed => l.myJobsChipClosed,
  };

  String _chipLabel(AppLocalizations l, MyBucket b, int n) {
    if (n == 0 || b == MyBucket.closed) return _chipName(l, b);
    return switch (b) {
      MyBucket.confirmed => l.myJobsChipConfirmed(n),
      MyBucket.pending => l.myJobsChipPending(n),
      MyBucket.standby => l.myJobsChipStandby(n),
      MyBucket.done => l.myJobsChipDone(n),
      MyBucket.closed => l.myJobsChipClosed,
    };
  }

  Future<void> _confirm(MyApplication a) async {
    if (_confirming.contains(a.id)) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _confirming.add(a.id);
      _errors.remove(a.id);
    });
    final error = await _controller.confirmComing(a.id);
    if (!mounted) return;
    setState(() {
      _confirming.remove(a.id);
      if (error != null && error.code == ApiErrorCode.network) _errors[a.id] = l.bookingComingOffline;
    });
  }

  Future<void> _withdraw(MyApplication a, {required bool standby}) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final done = await showWorkSheet<bool>(
      context,
      builder: (_) => WithdrawSheet(applicationId: a.id, leaveStandby: standby),
    );
    if (done == true) showFmwSnackOn(messenger, standby ? l.stubLeftStandby : l.withdrawDone);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(myJobsProvider);
    final now = ref.watch(nowProvider);
    final clock = ref.watch(clockProvider);

    ref.listen<MyBucket?>(myJobsChipRequestProvider, (_, b) {
      if (b == null) return;
      setState(() => _chosen = b);
      ref.read(myJobsChipRequestProvider.notifier).clear();
    });
    final chosen = _chosen ?? MyBucket.values.firstWhere((b) => s.count(b) > 0, orElse: () => MyBucket.confirmed);

    return ScreenFrame(
      topBar: FmwTopBar.title(title: l.navMyJobs),
      child: VisibleRefresh(
        onRefresh: () async {
          await Future.wait([_controller.refresh(), ref.read(compensationProvider.notifier).refresh()]);
        },
        isOffline: () => ref.read(myJobsProvider).offline,
        child: _body(l, s, chosen, now, clock),
      ),
    );
  }

  Widget _body(AppLocalizations l, MyJobsState s, MyBucket chosen, DateTime now, DateTime Function() clock) {
    switch (s.phase) {
      case LoadPhase.loading:
        return SingleChildScrollView(
          padding: const EdgeInsets.all(FmwSizes.screenMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SkeletonScope(
                child: Column(
                  children: [
                    SkeletonJobCard(),
                    SizedBox(height: FmwSpacing.s3),
                    SkeletonJobCard(),
                    SizedBox(height: FmwSpacing.s3),
                    SkeletonJobCard(),
                  ],
                ),
              ),
              if (s.slow) ...[
                const SizedBox(height: FmwSpacing.s3),
                Semantics(liveRegion: true, child: Text(l.commonSlow, style: FmwType.secondary)),
                FmwButton(
                  label: l.commonRetry,
                  kind: FmwButtonKind.secondary,
                  expand: false,
                  onPressed: () => _controller.refresh(own: true),
                ),
              ],
            ],
          ),
        );
      case LoadPhase.failed:
        return Center(
          child: SingleChildScrollView(
            child: StatusBlock(
              icon: s.offline ? FmwIcons.offline : FmwIcons.error,
              title: s.offline ? l.myJobsOfflineTitle : l.myJobsLoadError,
              body: s.offline ? l.myJobsOfflineBody : l.myJobsLoadErrorBody,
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
      case LoadPhase.ready:
        break;
    }

    final banner = s.offline && s.loadedAt != null
        ? FeedBanner(message: l.myJobsSaved(agoText(l, clock(), s.loadedAt!)))
        : s.refreshFailed
        ? FeedBanner(
            message: l.myJobsRefreshFailed,
            kind: FeedBannerKind.warning,
            actionLabel: l.commonRetry,
            onAction: () => _controller.refresh(),
          )
        : null;

    if (s.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _controller.refresh(own: true),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (banner != null) SliverToBoxAdapter(child: banner),
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                title: l.myJobsEmptyTitle,
                body: l.myJobsEmptyBody,
                actionLabel: l.myJobsEmptyCta,
                onAction: () => context.go(Routes.jobs),
              ),
            ),
          ],
        ),
      );
    }

    final rows = s.inBucket(chosen);
    return RefreshIndicator(
      onRefresh: () => _controller.refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: FmwSpacing.s6),
        children: [
          const ReliabilityBanner(),
          for (final a in s.items)
            if (stillComingDue(a))
              StillComingCard(app: a, onAnswer: () => context.push(Routes.bookingPath(a.id), extra: AlertSheet.stillComing)),
          OwedStrip(
            saved: [
              for (final a in s.items)
                if (a.bucket == MyBucket.closed && a.isOwed) a,
            ],
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: FmwSizes.screenMargin),
            child: Row(
              children: [
                for (final b in MyBucket.values) ...[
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
          if (s.changeSerial > 0)
            Semantics(
              liveRegion: true,
              label: [
                l.myJobsUpdatedSpoken,
                if (s.nowConfirmed != null) l.myJobsNowConfirmed(s.nowConfirmed!),
              ].join(' '),
              child: const SizedBox(width: double.infinity, height: 1),
            ),
          ?banner,
          const SizedBox(height: FmwSpacing.s2),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(FmwSpacing.s6),
              child: Text(
                l.myJobsEmptyChip(_chipName(l, chosen)),
                textAlign: TextAlign.center,
                style: FmwType.body.copyWith(color: FmwColors.ink2),
              ),
            ),
          for (final a in rows)
            Padding(
              key: ValueKey(a.id),
              padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, 0, FmwSizes.screenMargin, FmwSpacing.s3),
              child: BookingCard(
                app: a,
                now: now,
                own: s.ownClose[a.id],
                updated: s.updated.contains(a.id),
                error: _errors[a.id],
                confirming: _confirming.contains(a.id),
                onOpen: () {
                  _controller.opened(a.id);
                  unawaited(context.push(Routes.bookingPath(a.id)));
                },
                onConfirm: a.bucket == MyBucket.confirmed && a.canConfirm ? () => _confirm(a) : null,
                onWithdraw: a.cancelAction == CancelAction.withdraw ? () => _withdraw(a, standby: false) : null,
                onLeaveStandby: a.cancelAction == CancelAction.leaveStandby ? () => _withdraw(a, standby: true) : null,
              ),
            ),
          if ((chosen == MyBucket.closed || chosen == MyBucket.done) && s.next[chosen] != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: FmwSizes.screenMargin),
              child: Column(
                children: [
                  if (s.moreFailed) Text(l.feedMoreError, style: FmwType.body),
                  FmwButton(
                    label: s.moreFailed ? l.commonRetry : l.myJobsMore,
                    kind: FmwButtonKind.secondary,
                    expand: false,
                    loading: s.loadingMore,
                    onPressed: () => _controller.loadMore(chosen),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
