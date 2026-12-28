import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/employer_providers.dart';
import '../../app/router.dart';
import '../../app/session.dart';
import '../../app/work_providers.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/employer/job_models.dart';
import '../../data/identity/api_error.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_banner.dart';
import '../../widgets/visible_refresh.dart';
import '../work/work_common.dart';
import '../ratings/employer_section.dart';
import 'cancel_job_sheet.dart';
import 'post/post_logic.dart';
import 'post/post_widgets.dart';
import 'post_moment.dart';
import 'post_moment_widgets.dart';

/// E07 own post detail (UX 2.9.7 and 2.20.2). The moment of the job decides the
/// banner and the buttons: before the start there are "See applicants" and
/// "Cancel job" (the server states the cost); after the end, "Mark who came".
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
    final header = ref.watch(postHeadersProvider.select((m) => m[jobId]));
    final comp = ref.watch(compensationProvider);
    void back() => context.canPop() ? context.pop() : context.go(Routes.posts);

    Future<void> refresh() async {
      final counts = ref.read(waitingCountsProvider.notifier);
      final posts = ref.read(myPostsProvider.notifier);
      final applicants = ref.read(applicantsProvider(jobId).notifier);
      final money = ref.read(compensationProvider.notifier);
      await posts.refresh();
      if (!context.mounted) return;
      final mine = ref.read(myPostsProvider).posts ?? const <MyPost>[];
      final me = [
        for (final p in mine)
          if (p.id == jobId) p,
      ];
      await counts.refresh(me);
      if (me.any((p) => p.status == PostStatus.ended && !p.autoClosed)) await applicants.refresh(own: true);
      await money.refresh();
    }

    Widget body;
    if (post == null && s.posts == null && s.error == null) {
      body = const Padding(
        padding: EdgeInsets.all(FmwSizes.screenMargin),
        child: SkeletonScope(child: SkeletonJobCard()),
      );
    } else if (post == null) {
      body = Padding(
        padding: const EdgeInsets.all(FmwSizes.screenMargin),
        child: Text(l.jobDetailNotFound, style: FmwType.body),
      );
    } else {
      final p = post;
      final wallNow = Ist.wall(now);
      final moment = postMoment(p, header, now);
      final banner = switch (p.status) {
        PostStatus.underReview => l.heldBanner,
        PostStatus.removed => l.jobDetailRemoved,
        PostStatus.expired => p.held ? l.jobDetailExpiredReview : l.jobDetailExpired,
        _ => null,
      };
      final canCancel = p.canCancel(now);
      final mine = [
        for (final i in comp.employer?.items ?? const <EmployerOwedItem>[])
          if (i.jobId == p.id) i,
      ];
      final openOwed = mine.where((i) => i.state.isOpen).fold(0, (a, i) => a + (i.amountInr ?? 0));
      final underReview = mine.any((i) => i.state == CompState.underReview);
      body = PostScroll(
        padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s6),
        children: [
          if (banner != null) ...[
            StatusBanner(
              message: banner,
              kind: p.status == PostStatus.underReview ? StatusBannerKind.info : StatusBannerKind.error,
            ),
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
            chip: PostMomentChip(post: p, moment: moment),
            chipLabel: momentLabel(l, p, moment),
          ),
          const SizedBox(height: FmwSpacing.s4),
          Text(
            '${l.postsConfirmedOf(p.confirmedCount, p.neededCount)}   ${l.jobDetailBackupsOf(p.backupFilled, p.backupCount)}',
            style: FmwType.bodyStrong,
          ),
          if (waiting > 0) Text(l.postsWaiting(waiting), style: FmwType.bodyStrong),
          ..._moment(context, ref, l, p, moment, header, openOwed, underReview),
          if (p.status == PostStatus.live || p.status == PostStatus.filled || p.status == PostStatus.ended) ...[
            const SizedBox(height: FmwSpacing.s3),
            FmwButton(
              label: waiting > 0 ? l.postsSeeApplicantsWaiting(waiting) : l.postsSeeApplicants,
              kind: moment == PostMoment.needsAttendance ? FmwButtonKind.secondary : FmwButtonKind.primary,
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
          if (p.isPrivatePlace) ...[
            const SizedBox(height: FmwSpacing.s1),
            Text(l.jobDetailAddressSaved, style: FmwType.secondary),
          ],
          const SizedBox(height: FmwSpacing.s3),
          Text(l.jobDetailPosted(FmwFormat.date(Ist.wall(p.createdAt))), style: FmwType.secondary),
          const SizedBox(height: FmwSpacing.s5),
          if (canCancel) ...[
            if (!p.hasConfirmed) ...[
              Text(l.jobDetailNoEdit, style: FmwType.body),
              const SizedBox(height: FmwSpacing.s3),
            ],
            Semantics(
              container: true,
              label: l.cancelJobSpoken,
              excludeSemantics: true,
              button: true,
              onTap: () => _cancel(context, ref, p),
              child: FmwButton(
                label: l.cancelButton,
                kind: FmwButtonKind.secondary,
                serious: true,
                onPressed: () => _cancel(context, ref, p),
              ),
            ),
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

  /// The banner and button of the job's moment (UX 2.20.2 table). One group.
  List<Widget> _moment(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l,
    MyPost p,
    PostMoment moment,
    ApplicantJob? header,
    int openOwed,
    bool underReview,
  ) {
    Widget line(String text, {bool bold = false}) => Padding(
      padding: const EdgeInsets.only(top: FmwSpacing.s3),
      child: Text(text, style: bold ? FmwType.bodyStrong : FmwType.body),
    );
    switch (moment) {
      case PostMoment.started:
        return [line(l.e07Started)];
      case PostMoment.needsAttendance:
        final by = header?.autoCompleteAt;
        final byText = by == null ? '' : whenShort(by);
        return [
          Padding(
            padding: const EdgeInsets.only(top: FmwSpacing.s3),
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StatusBanner(
                    message: '${l.e07NeedsAttendanceTitle} ${l.e07NeedsAttendanceBody(byText)}',
                    kind: StatusBannerKind.info,
                  ),
                  const SizedBox(height: FmwSpacing.s3),
                  FmwButton(label: l.e07MarkAttendance, onPressed: () => context.push(Routes.attendancePath(p.id))),
                ],
              ),
            ),
          ),
        ];
      case PostMoment.completed:
        final rows = ref.watch(applicantsProvider(p.id)).rows(ApplicantBucket.confirmed);
        DateTime? until;
        for (final r in rows) {
          final u = r.canCorrectUntil;
          if (u != null && (until == null || u.isAfter(until))) until = u;
        }
        return [
          if (until != null) line(l.e07Completed(whenShort(until))) else line(l.attClosed),
          const SizedBox(height: FmwSpacing.s3),
          FmwButton(
            label: l.e07SeeAttendance,
            kind: FmwButtonKind.secondary,
            onPressed: () => context.push(Routes.attendancePath(p.id)),
          ),
          EmployerCompletedSection(jobId: p.id, jobTitle: p.title, startAt: p.startAt, header: header),
        ];
      case PostMoment.autoClosed:
        return [line(l.e07AutoClosed)];
      case PostMoment.cancelled:
        if (underReview && openOwed == 0) return [line(l.e07CancelledReview)];
        if (openOwed > 0) {
          return [
            line(l.e07CancelledOwe(openOwed), bold: true),
            const SizedBox(height: FmwSpacing.s3),
            FmwButton(label: l.e07SeeOwed, onPressed: () => context.push(Routes.owed)),
          ];
        }
        return [line(l.e07CancelledFree)];
      case PostMoment.held:
      case PostMoment.openNobody:
      case PostMoment.openConfirmed:
      case PostMoment.expired:
      case PostMoment.removed:
        return const [];
    }
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref, MyPost p) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final istNow = Ist.wall(ref.read(clockProvider)().toUtc());
    final start = Ist.wall(p.startAt);
    final when = '${FmwFormat.day(start, istNow, l)} ${FmwFormat.time(start)}';
    final outcome = await showWorkSheet<CancelJobOutcome>(
      context,
      dismissible: false,
      builder: (_) => CancelJobSheet(jobId: p.id, title: p.title, when: when, startAt: p.startAt),
    );
    if (outcome == null) return;
    await ref.read(myPostsProvider.notifier).refresh();
    switch (outcome.kind) {
      case CancelKind.free:
        showFmwSnackOn(messenger, l.cancelDone);
        router.go(Routes.posts);
      case CancelKind.late:
        showFmwSnackOn(messenger, l.cancelDoneLate);
        router.go(Routes.posts);
      case CancelKind.review:
        showFmwSnackOn(messenger, l.cancelDoneReview);
      case CancelKind.owe:
        unawaited(router.push(Routes.owed, extra: l.cancelDoneOwe(outcome.totalInr)));
    }
  }
}
