import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/alerts_providers.dart';
import '../../app/employer_providers.dart';
import '../../app/hiring.dart';
import '../../app/session.dart';
import '../../app/work_providers.dart';
import '../../app/router.dart';
import '../../core/app_config.dart';
import '../../core/icons.dart';
import '../../core/mode.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../core/format.dart';
import '../../data/employer/job_models.dart';
import '../../data/identity/api_error.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_chip.dart';
import '../../widgets/fmw_ink_well.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_banner.dart';
import '../../widgets/visible_refresh.dart';
import '../../widgets/when_text.dart';
import '../auth/error_text.dart';
import 'approval/hiring_status_card.dart';
import 'post/post_logic.dart';
import 'post/post_widgets.dart';
import 'post_moment.dart';
import 'post_moment_widgets.dart';

enum PostsSegment { active, filled, past }

/// E02 My Posts on real data (UX 2.9.7): my own posts from the database, three
/// segments, pull to refresh, and every state (loading, empty, error, offline).
class MyPostsScreen extends ConsumerStatefulWidget {
  const MyPostsScreen({super.key});

  @override
  ConsumerState<MyPostsScreen> createState() => _MyPostsScreenState();
}

class _MyPostsScreenState extends ConsumerState<MyPostsScreen> {
  PostsSegment _segment = PostsSegment.active;

  /// The list and the waiting counts, on open, pull down and every minute.
  Future<void> _refresh() async {
    await ref.read(myPostsProvider.notifier).refresh();
    if (!mounted) return;
    await ref.read(waitingCountsProvider.notifier).refresh(ref.read(myPostsProvider).posts ?? const []);
    if (mounted) await ref.read(compensationProvider.notifier).refresh();
    // The call is the notice: read the approval status again (on open, return, pull down, every minute).
    if (mounted && ref.read(hiringApprovalProvider) != null) {
      // The team's number and hours can change too: "Call us" follows the config.
      if (ref.read(hiringGateProvider) != HiringGate.open) ref.invalidate(publicConfigProvider);
      await ref.read(sessionProvider.notifier).refresh().catchError((Object _) {});
    }
  }

  List<MyPost> _inSegment(List<MyPost> all, Map<String, ApplicantJob> headers) {
    // An ended job that waits for attendance sits in Past, on top (UX 2.20.2).
    bool needs(MyPost p) => headers[p.id]?.canComplete ?? false;
    final list = all.where((p) {
      return switch (_segment) {
        PostsSegment.active => p.isActive && !needs(p),
        PostsSegment.filled => p.status == PostStatus.filled && !needs(p),
        PostsSegment.past => (!p.isActive && p.status != PostStatus.filled) || needs(p),
      };
    }).toList();
    if (_segment == PostsSegment.past) {
      list.sort((a, b) {
        final n = (needs(b) ? 1 : 0) - (needs(a) ? 1 : 0);
        return n != 0 ? n : b.startAt.compareTo(a.startAt);
      });
    } else {
      list.sort((a, b) => a.startAt.compareTo(b.startAt));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(myPostsProvider);
    final now = ref.watch(clockProvider)().toUtc();
    final posts = s.posts;

    Widget body;
    if (posts == null && s.error != null) {
      body = EmptyState(
        title: l.myPostsLoadError,
        body: errorMessage(l, s.error!, context: ErrorContext.load),
        actionLabel: l.commonRetry,
        onAction: () => ref.read(myPostsProvider.notifier).refresh(),
        showShape: false,
      );
    } else if (posts == null) {
      body = const _LoadingList();
    } else if (posts.isEmpty && s.error == null) {
      final closed = ref.watch(hiringGateProvider) != HiringGate.open;
      final empty = EmptyState(
        title: l.myPostsEmptyTitle,
        body: l.myPostsEmptyBody,
        actionLabel: closed ? l.approvalWriteJob : l.myPostsEmptyCta,
        onAction: () => context.go(Routes.post),
      );
      // The status card sits above the empty state and scrolls with it.
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, 0),
              sliver: SliverToBoxAdapter(child: HiringStatusCard()),
            ),
            SliverFillRemaining(hasScrollBody: false, child: empty),
          ],
        ),
      );
    } else {
      final headers = ref.watch(postHeadersProvider);
      final shown = _inSegment(posts, headers);
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            FmwSizes.screenMargin,
            FmwSpacing.s2,
            FmwSizes.screenMargin,
            FmwSpacing.s6,
          ),
          children: [
            const HiringStatusCard(),
            AttentionStrip(posts: posts, headers: headers),
            if (s.error != null) ...[
              StatusBanner(
                message: s.error!.code == ApiErrorCode.network ? l.commonNoInternetKept : l.myPostsLoadError,
              ),
              Row(
                children: [
                  if (s.updatedAt != null)
                    Expanded(child: Text(l.myPostsUpdated(_ago(l, now, s.updatedAt!)), style: FmwType.secondary)),
                  FmwButton(
                    label: l.commonRetry,
                    kind: FmwButtonKind.text,
                    expand: false,
                    onPressed: () => ref.read(myPostsProvider.notifier).refresh(),
                  ),
                ],
              ),
              const SizedBox(height: FmwSpacing.s2),
            ],
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: FmwSpacing.s8),
                child: Center(
                  child: Text(l.myPostsEmptySeg, style: FmwType.body.copyWith(color: FmwColors.ink2)),
                ),
              ),
            for (final p in shown) ...[_PostCard(post: p, now: now), const SizedBox(height: FmwSpacing.s3)],
          ],
        ),
      );
    }

    // The first load of the list brings its counts with it.
    ref.listen(myPostsProvider, (was, next) {
      if (next.posts != null && was?.posts == null) ref.read(waitingCountsProvider.notifier).refresh(next.posts!);
    });

    return ScreenFrame(
      topBar: FmwTopBar.home(
        mode: AppMode.employer,
        area: AppConfig.area,
        onBellTap: () => context.go(Routes.employerAlerts),
        bellCount: ref.watch(unreadProvider.select((u) => u.employer)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, 0),
            child: Semantics(header: true, child: Text(l.navMyPosts, style: FmwType.title1)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: FmwSizes.screenMargin),
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              label: l.myPostsSegSemantics,
              child: Wrap(
                spacing: FmwSpacing.s2,
                children: [
                  for (final seg in PostsSegment.values)
                    FmwFilterChip(
                      label: switch (seg) {
                        PostsSegment.active => l.myPostsSegActive,
                        PostsSegment.filled => l.myPostsSegFilled,
                        PostsSegment.past => l.myPostsSegPast,
                      },
                      selected: _segment == seg,
                      onSelected: (_) => setState(() => _segment = seg),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: VisibleRefresh(
              onRefresh: _refresh,
              isOffline: () => ref.read(myPostsProvider).error?.code == ApiErrorCode.network,
              child: body,
            ),
          ),
        ],
      ),
    );
  }

  String _ago(AppLocalizations l, DateTime now, DateTime then) {
    final m = now.difference(then).inMinutes;
    if (m < 1) return l.myPostsJustNow;
    return m < 120 ? l.timeMinutes(m) : l.timeHours((m / 60).ceil());
  }
}

class _LoadingList extends StatelessWidget {
  const _LoadingList();

  @override
  Widget build(BuildContext context) {
    return const SingleChildScrollView(
      physics: NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s3, FmwSizes.screenMargin, FmwSpacing.s6),
      child: SkeletonScope(
        child: Column(
          children: [
            SkeletonJobCard(),
            SizedBox(height: FmwSpacing.s3),
            SkeletonJobCard(),
            SizedBox(height: FmwSpacing.s3),
            SkeletonJobCard(),
            _SlowRetry(),
          ],
        ),
      ),
    );
  }
}

/// After 8 seconds of loading: "Taking longer than usual." and a Retry.
class _SlowRetry extends ConsumerStatefulWidget {
  const _SlowRetry();

  @override
  ConsumerState<_SlowRetry> createState() => _SlowRetryState();
}

class _SlowRetryState extends ConsumerState<_SlowRetry> {
  Timer? _t;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _slow = true);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_slow) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: FmwSpacing.s3),
      child: Column(
        children: [
          Semantics(liveRegion: true, child: Text(l.commonSlow, style: FmwType.secondary)),
          FmwButton(
            label: l.commonRetry,
            kind: FmwButtonKind.text,
            expand: false,
            onPressed: () => ref.read(myPostsProvider.notifier).refresh(),
          ),
        ],
      ),
    );
  }
}

class _PostCard extends ConsumerWidget {
  const _PostCard({required this.post, required this.now});
  final MyPost post;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final wallNow = Ist.wall(now);
    final waiting = ref.watch(waitingCountsProvider.select((m) => m[post.id] ?? 0));
    final header = ref.watch(postHeadersProvider.select((m) => m[post.id]));
    final comp = ref.watch(compensationProvider);
    final moment = postMoment(post, header, now);
    final owedHere = [
      for (final i in comp.employer?.items ?? const <EmployerOwedItem>[])
        if (i.jobId == post.id) i,
    ];
    final owedTotal = owedHere.where((i) => i.state.isOpen).fold(0, (a, i) => a + (i.amountInr ?? 0));
    final review = owedHere.any((i) => i.state == CompState.underReview);
    final extra = switch (moment) {
      PostMoment.autoClosed => l.pillAutoClosed,
      PostMoment.cancelled when owedTotal > 0 => l.cardOwe(owedTotal),
      PostMoment.cancelled when review => l.cardCancelledReview,
      _ => null,
    };
    final counts = [
      l.postsConfirmedOf(post.confirmedCount, post.neededCount),
      if (waiting > 0) l.postsWaiting(waiting),
    ].join('  ');
    return Semantics(
      button: true,
      label: [
        l.postCardSemantics(post.title, momentLabel(l, post, moment), _spoken(l, wallNow), counts),
        ?extra,
      ].join(', '),
      excludeSemantics: true,
      onTap: () => context.push(Routes.postDetailPath(post.id)),
      child: FmwInkWell(
        onTap: () => context.push(Routes.postDetailPath(post.id)),
        radius: FmwRadii.md,
        overlay: FmwColors.pressOverlayOnLight,
        builder: (context, _) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: FmwSizes.tapTarget),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: FmwColors.card,
              borderRadius: BorderRadius.circular(FmwRadii.md),
              border: Border.all(color: FmwColors.hairline),
            ),
            child: Padding(
              padding: const EdgeInsets.all(FmwSpacing.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(FmwIcons.forCategory(jobCategoryForSlug(post.categorySlug)), size: FmwSizes.iconCard),
                      const SizedBox(width: FmwSpacing.s3),
                      Expanded(
                        child: Text(post.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: FmwType.title3),
                      ),
                    ],
                  ),
                  const SizedBox(height: FmwSpacing.s2),
                  PostMomentChip(post: post, moment: moment),
                  const SizedBox(height: FmwSpacing.s2),
                  WhenText(start: Ist.wall(post.startAt), end: Ist.wall(post.endAt), now: wallNow),
                  const SizedBox(height: FmwSpacing.s2),
                  Row(
                    children: [
                      const Icon(FmwIcons.users, size: 16, color: FmwColors.muted),
                      const SizedBox(width: FmwSpacing.s1),
                      Expanded(child: Text(counts, style: FmwType.secondaryStrong)),
                    ],
                  ),
                  if (extra != null) ...[const SizedBox(height: FmwSpacing.s2), Text(extra, style: FmwType.bodyStrong)],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _spoken(AppLocalizations l, DateTime wallNow) {
    final s = Ist.wall(post.startAt);
    final e = Ist.wall(post.endAt);
    return l.whenSemantics(FmwFormat.day(s, wallNow, l), FmwFormat.time(s), FmwFormat.time(e));
  }
}
