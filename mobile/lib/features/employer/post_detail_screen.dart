import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/employer_providers.dart';
import '../../app/router.dart';
import '../../app/session.dart';
import '../../app/work_providers.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/safe_report.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/employer/job_models.dart';
import '../../data/identity/api_error.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_ink_well.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_banner.dart';
import '../../widgets/visible_refresh.dart';
import '../auth/error_text.dart';
import 'post/post_logic.dart';
import 'post/post_widgets.dart';

/// E07 own post detail (UX 2.9.7): read only, with "Cancel job" while nobody is
/// confirmed. Shows nothing seekers could act on and no screening detail.
class PostDetailScreen extends ConsumerWidget {
  const PostDetailScreen({super.key, required this.jobId});
  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(myPostsProvider);
    final now = ref.watch(clockProvider)().toUtc();
    final categories = ref.watch(postCategoriesProvider).value;
    MyPost? post;
    for (final p in s.posts ?? const <MyPost>[]) {
      if (p.id == jobId) post = p;
    }

    final waiting = ref.watch(waitingCountsProvider.select((m) => m[jobId] ?? 0));
    void back() => context.canPop() ? context.pop() : context.go(Routes.posts);

    Future<void> refresh() async {
      final counts = ref.read(waitingCountsProvider.notifier);
      final posts = ref.read(myPostsProvider.notifier);
      await posts.refresh();
      if (!context.mounted) return;
      final mine = ref.read(myPostsProvider).posts ?? const <MyPost>[];
      await counts.refresh([for (final p in mine) if (p.id == jobId) p]);
    }

    Widget body;
    if (post == null && s.posts == null && s.error == null) {
      body = const Padding(padding: EdgeInsets.all(FmwSizes.screenMargin), child: SkeletonScope(child: SkeletonJobCard()));
    } else if (post == null) {
      body = Padding(
        padding: const EdgeInsets.all(FmwSizes.screenMargin),
        child: Text(l.jobDetailNotFound, style: FmwType.body),
      );
    } else {
      final p = post;
      final wallNow = Ist.wall(now);
      final banner = switch (p.status) {
        PostStatus.underReview => l.heldBanner,
        PostStatus.removed => l.jobDetailRemoved,
        PostStatus.expired => p.held ? l.jobDetailExpiredReview : l.jobDetailExpired,
        _ => null,
      };
      final canCancel = p.canCancel(now);
      body = PostScroll(
        padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s6),
        children: [
          if (banner != null) ...[
            StatusBanner(message: banner, kind: p.status == PostStatus.underReview ? StatusBannerKind.info : StatusBannerKind.error),
            const SizedBox(height: FmwSpacing.s3),
          ],
          PostPreviewCard(
            categorySlug: p.categorySlug,
            title: p.title,
            amountInr: p.amountInr,
            payType: p.payType,
            start: Ist.wall(p.startAt),
            end: Ist.wall(p.endAt),
            now: wallNow,
            neededCount: p.neededCount,
            backupCount: p.backupCount,
            status: p.status,
          ),
          const SizedBox(height: FmwSpacing.s4),
          Text('${l.postsConfirmedOf(p.confirmedCount, p.neededCount)}   ${l.jobDetailBackupsOf(p.backupFilled, p.backupCount)}', style: FmwType.bodyStrong),
          if (waiting > 0) Text(l.postsWaiting(waiting), style: FmwType.bodyStrong),
          if (p.status == PostStatus.live || p.status == PostStatus.filled || p.status == PostStatus.ended) ...[
            const SizedBox(height: FmwSpacing.s3),
            FmwButton(
              label: waiting > 0 ? l.postsSeeApplicantsWaiting(waiting) : l.postsSeeApplicants,
              onPressed: () => context.push(Routes.applicantsPath(p.id)),
            ),
          ],
          const SizedBox(height: FmwSpacing.s3),
          PostFactRow(label: l.postWhatWork, value: categoryName(l, categories, p.categorySlug)),
          if (p.description.trim().isNotEmpty) ...[
            const SizedBox(height: FmwSpacing.s3),
            PostFactRow(label: l.postDescLabel, value: p.description.trim()),
          ],
          if (p.requirements.trim().isNotEmpty) ...[
            const SizedBox(height: FmwSpacing.s3),
            PostFactRow(label: l.postReqLabel, value: p.requirements.trim()),
          ],
          const SizedBox(height: FmwSpacing.s3),
          Text(
            p.isPrivatePlace || p.locationExposure == 'approx' ? l.postExpoApprox : l.postExpoExact,
            style: FmwType.secondary,
          ),
          if (p.isPrivatePlace) ...[const SizedBox(height: FmwSpacing.s1), Text(l.jobDetailAddressSaved, style: FmwType.secondary)],
          const SizedBox(height: FmwSpacing.s3),
          Text(l.jobDetailPosted(FmwFormat.date(Ist.wall(p.createdAt))), style: FmwType.secondary),
          const SizedBox(height: FmwSpacing.s5),
          if (canCancel) ...[
            Text(l.jobDetailNoEdit, style: FmwType.body),
            const SizedBox(height: FmwSpacing.s3),
            FmwButton(label: l.cancelButton, kind: FmwButtonKind.secondary, onPressed: () => _cancel(context, ref, p)),
          ] else if (p.hasConfirmed && (p.status == PostStatus.live || p.status == PostStatus.filled)) ...[
            Text(l.jobDetailCancelSupport, style: FmwType.body),
          ],
        ],
      );
    }

    return Scaffold(
      backgroundColor: FmwColors.paper,
      body: ScreenFrame(
        topBar: FmwTopBar.title(title: l.jobDetailTitle, onBack: back),
        child: VisibleRefresh(
          onRefresh: refresh,
          isOffline: () => ref.read(myPostsProvider).error?.code == ApiErrorCode.network,
          child: body,
        ),
      ),
    );
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref, MyPost p) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: FmwSizes.maxContentWidth),
      builder: (_) => CancelSheet(jobId: p.id, waiting: ref.read(waitingCountsProvider)[p.id] ?? 0),
    );
    if (done == true) {
      showFmwSnackOn(messenger, l.cancelDone);
      await ref.read(myPostsProvider.notifier).refresh();
      if (context.mounted) context.go(Routes.posts);
    }
  }
}

/// E11 (light): ask one reason, then call `cancel_job`. Only reached for a post
/// nobody is confirmed on, so it costs nothing.
class CancelSheet extends ConsumerStatefulWidget {
  const CancelSheet({super.key, required this.jobId, this.waiting = 0});
  final String jobId;

  /// Pending applicants, who will see that the job was cancelled.
  final int waiting;

  @override
  ConsumerState<CancelSheet> createState() => _CancelSheetState();
}

class _CancelSheetState extends ConsumerState<CancelSheet> {
  CancelReason? _reason;
  bool _busy = false;
  String? _error;

  String _label(AppLocalizations l, CancelReason r) => switch (r) {
    CancelReason.noLongerNeeded => l.cancelReasonNone,
    CancelReason.weather => l.cancelReasonWeather,
    CancelReason.venueUnavailable => l.cancelReasonVenue,
    CancelReason.foundElsewhere => l.cancelReasonElsewhere,
    CancelReason.emergency => l.cancelReasonEmergency,
    CancelReason.other => l.cancelReasonOther,
  };

  Future<void> _submit() async {
    final reason = _reason;
    if (reason == null) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(employerJobsApiProvider).cancelJob(widget.jobId, reason);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e, st) {
      if (!mounted) return;
      if (e.code == ApiErrorCode.unauthorized) {
        ref.read(sessionProvider.notifier).refresh().catchError((Object _) {});
      } else if (e.code != ApiErrorCode.network) {
        reportCaught(ref.read(crashReporterProvider), e, st, source: 'cancel_job');
      }
      setState(() {
        _busy = false;
        _error = switch (e.code) {
          ApiErrorCode.invalidState => l.cancelErrState,
          ApiErrorCode.notFound => l.cancelErrNotFound,
          _ => errorMessage(l, e),
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FmwSheetBody(
      title: l.cancelTitle,
      actions: [
        if (_reason == null) Text(l.cancelNeedReason, style: FmwType.secondary),
        FmwButton(
          label: l.cancelButton,
          serious: true,
          loading: _busy,
          disabledReason: l.cancelNeedReason,
          onPressed: _reason == null || _busy ? null : _submit,
        ),
        FmwButton(label: l.cancelKeep, kind: FmwButtonKind.text, onPressed: _busy ? null : () => Navigator.of(context).pop(false)),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.cancelBody, style: FmwType.body),
          if (widget.waiting > 0) ...[
            const SizedBox(height: FmwSpacing.s2),
            Text(l.postsCancelApplied(widget.waiting), style: FmwType.body),
          ],
          const SizedBox(height: FmwSpacing.s4),
          Text(l.cancelReasonLabel, style: FmwType.secondaryStrong.copyWith(color: FmwColors.ink2)),
          Semantics(
            container: true,
            explicitChildNodes: true,
            label: l.cancelReasonLabel,
            child: Column(
              children: [
                for (final r in CancelReason.values)
                  Semantics(
                    inMutuallyExclusiveGroup: true,
                    checked: _reason == r,
                    label: _label(l, r),
                    excludeSemantics: true,
                    onTap: _busy ? null : () => setState(() => _reason = r),
                    child: FmwInkWell(
                      onTap: _busy ? null : () => setState(() => _reason = r),
                      radius: FmwRadii.sm,
                      overlay: FmwColors.pressOverlayOnLight,
                      builder: (context, _) => ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: FmwSizes.tapTarget),
                        child: Row(
                          children: [
                            SizedBox(
                              width: FmwSizes.icon + FmwSpacing.s2,
                              child: _reason == r ? const Icon(FmwIcons.check, size: FmwSizes.icon, color: FmwColors.ink) : null,
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: FmwSpacing.s2),
                                child: Text(_label(l, r), style: _reason == r ? FmwType.bodyStrong : FmwType.body),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_error != null) ...[const SizedBox(height: FmwSpacing.s3), StatusBanner(message: _error!)],
        ],
      ),
    );
  }
}
