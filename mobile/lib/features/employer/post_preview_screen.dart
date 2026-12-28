import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/employer_providers.dart';
import '../../app/hiring.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../app/router.dart';
import '../../app/session.dart';
import '../../core/app_config.dart';
import '../../core/safe_report.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/employer/job_models.dart';
import '../../data/identity/api_error.dart';
import '../../data/identity/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/status_banner.dart';
import '../profile/profile_rules.dart';
import 'approval/approval_text.dart';
import 'post/post_errors.dart';
import 'post/post_logic.dart';
import 'post/post_result_screens.dart';
import 'post/post_widgets.dart';

/// E05 Preview (UX 2.9.3): what a worker will see, then "Post job". The same
/// request id is sent on every tap for this job, so a retry never posts twice.
class PostPreviewScreen extends ConsumerStatefulWidget {
  const PostPreviewScreen({super.key});

  @override
  ConsumerState<PostPreviewScreen> createState() => _PostPreviewScreenState();
}

class _PostPreviewScreenState extends ConsumerState<PostPreviewScreen> {
  bool _posting = false;
  String? _banner;
  bool _bannerSeePosts = false;
  bool _needsProfile = false;

  Future<void> _post() async {
    final l = AppLocalizations.of(context);
    final d = ref.read(postDraftProvider);
    final employer = ref.read(sessionProvider).me?.employer;
    final rules = ref.read(postRulesProvider);
    final now = ref.read(clockProvider)().toUtc();
    final areas = ref.read(areasProvider).value ?? const <Area>[];
    final issues = d.validate(rules, now, household: employer?.isHousehold ?? false);
    if (issues.isNotEmpty) {
      context.pop();
      return;
    }
    final request = d.toRequest(
      now,
      household: employer?.isHousehold ?? false,
      savedAreaId: employer?.areaId,
      otherAreaId: d.otherPin == null ? null : nearestArea(areas, d.otherPin!)?.id,
    );
    setState(() {
      _posting = true;
      _banner = null;
      _bannerSeePosts = false;
    });
    try {
      final result = await ref
          .read(employerJobsApiProvider)
          .postJob(request, clientRequestId: d.requestId)
          .timeout(const Duration(seconds: 15), onTimeout: () => throw const ApiError(ApiErrorCode.timeout));
      if (!mounted) return;
      await _handleResult(result, request, employer, areas);
    } on ApiError catch (e, s) {
      if (!mounted) return;
      await _handleError(l, e, s);
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  Future<void> _handleResult(PostResult r, PostRequest request, EmployerSummary? employer, List<Area> areas) async {
    final l = AppLocalizations.of(context);
    final notifier = ref.read(postDraftProvider.notifier);
    switch (r.kind) {
      case PostResultKind.blocked:
        notifier.edit((d) {
          d.banner = l.postErrPolicy;
          d.serverErrors = {PostField.title: l.postErrMarked, PostField.description: l.postErrMarked};
          d.openDetails = true;
          d.submitted = true;
        });
        context.pop();
      case PostResultKind.textRejected:
        notifier.edit((d) {
          d.banner = l.postErrPolicy;
          d.serverErrors = {PostField.landmark: l.postErrMarked};
          d.submitted = true;
        });
        context.pop();
      case PostResultKind.posted:
        final args = PostedArgs(
          title: request.title,
          categorySlug: request.categorySlug,
          amountInr: request.amountInr,
          payType: request.payType,
          startAt: request.startAt,
          endAt: request.endAt,
          neededCount: request.neededCount,
          backupCount: r.backupCount,
          employerLabel: _label(employer),
          placeLine: _placeLine(l, ref.read(postDraftProvider), employer, areas, r.locationExposure),
          delight: !r.replayed,
        );
        notifier.reset();
        unawaited(ref.read(myPostsProvider.notifier).refresh());
        if (r.moderation == Moderation.held) {
          context.pushReplacement(Routes.postHeld, extra: args);
        } else {
          context.pushReplacement(Routes.postPosted, extra: args);
        }
    }
  }

  Future<void> _handleError(AppLocalizations l, ApiError e, StackTrace s) async {
    final rules = ref.read(postRulesProvider);
    final now = ref.read(clockProvider)().toUtc();
    final plan = planPostFailure(l, e, rules: rules, nowUtc: now, activeCount: ref.read(activePostCountProvider));
    if (e.code == ApiErrorCode.invalidPayload ||
        e.code == ApiErrorCode.unknownField ||
        e.code == ApiErrorCode.server ||
        e.code == ApiErrorCode.unknown) {
      reportCaught(ref.read(crashReporterProvider), e, s, source: 'post_job');
    }
    switch (plan.kind) {
      case PostFailureKind.banner:
        setState(() {
          _banner = plan.message;
          _bannerSeePosts = plan.seePosts;
        });
      case PostFailureKind.field:
        ref.read(postDraftProvider.notifier).edit((d) {
          d.serverErrors = {plan.field!: plan.message};
          d.openDetails = plan.openDetails;
          d.submitted = true;
        });
        context.pop();
      case PostFailureKind.gate:
        final router = GoRouter.of(context);
        await ref.read(sessionProvider.notifier).refresh().catchError((Object _) {});
        router.go(Routes.posts);
      case PostFailureKind.owed:
        // The server names the amount (hint "owed_inr:600"); the screen asks for the list as well.
        context.pushReplacement(Routes.postBlocked, extra: _owedHint(e));
      case PostFailureKind.profile:
        setState(() => _needsProfile = true);
      case PostFailureKind.session:
        unawaited(ref.read(sessionProvider.notifier).refresh().catchError((Object _) {}));
        setState(() => _banner = plan.message);
    }
  }

  int? _owedHint(ApiError e) {
    final hint = e.hint;
    if (hint == null || !hint.startsWith('owed_inr:')) return null;
    return int.tryParse(hint.substring('owed_inr:'.length));
  }

  String _label(EmployerSummary? e) {
    if (e == null) return '';
    return e.displayLabel.isNotEmpty ? e.displayLabel : e.businessName;
  }

  String _areaName(List<Area> areas, int? id) {
    for (final a in areas) {
      if (a.id == id) return a.name;
    }
    return AppConfig.area;
  }

  String _placeLine(AppLocalizations l, PostDraft d, EmployerSummary? e, List<Area> areas, [String? serverExposure]) {
    final area = d.place == PlaceChoice.saved
        ? _areaName(areas, e?.areaId)
        : (d.otherPin == null ? AppConfig.area : nearestArea(areas, d.otherPin!)?.name ?? AppConfig.area);
    final exact = serverExposure != null ? serverExposure == 'exact' : (e != null && d.publishesExact(e));
    return exact ? l.previewNearLine(area) : l.previewAreaLine(area);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = ref.watch(postDraftProvider);
    final rules = ref.watch(postRulesProvider);
    final employer = ref.watch(sessionProvider.select((s) => s.me?.employer));
    final areas = ref.watch(areasProvider).value ?? const <Area>[];
    final categories = ref.watch(postCategoriesProvider).value;
    final posts = ref.watch(myPostsProvider).posts;
    final now = ref.watch(clockProvider)().toUtc();
    final household = employer?.isHousehold ?? false;
    final gate = ref.watch(hiringGateProvider);

    final ready = d.validate(rules, now, household: household).isEmpty;
    final stale = d.validate(rules, now, household: household).containsKey(PostField.start);
    final firstPost = posts != null && posts.isEmpty;
    final stillChecked = !firstPost && (employer?.nextPostReviewed ?? true) && (employer?.isNewEmployer ?? true);
    final warn = d.payWarning(rules.pay);

    Widget body;
    if (!ready && !stale) {
      body = const SizedBox.shrink();
    } else if (_needsProfile) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(FmwSpacing.s6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.postErrProfile, textAlign: TextAlign.center, style: FmwType.title2),
              const SizedBox(height: FmwSpacing.s4),
              FmwButton(label: l.postErrProfileCta, expand: false, onPressed: () => context.go(Routes.setupEmployer)),
            ],
          ),
        ),
      );
    } else {
      final start = Ist.wall(d.startInstant(now));
      final endI = d.endInstant(now);
      final end = Ist.wall(endI ?? d.startInstant(now));
      body = PostScroll(
        padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s6),
        children: [
          Text(l.previewIntro, style: FmwType.body),
          const SizedBox(height: FmwSpacing.s3),
          PostPreviewCard(
            categorySlug: d.categorySlug ?? 'other',
            title: d.title.trim(),
            employerLabel: _label(employer),
            amountInr: d.amountValue ?? 0,
            payType: d.payType,
            start: start,
            end: end,
            now: Ist.wall(now),
            neededCount: d.needed,
            backupCount: d.backups,
            placeLine: _placeLine(l, d, employer, areas),
          ),
          const SizedBox(height: FmwSpacing.s4),
          if (d.categorySlug != null)
            PostFactRow(label: l.postWhatWork, value: categoryName(l, categories, d.categorySlug!)),
          if (d.description.trim().isNotEmpty) ...[
            const SizedBox(height: FmwSpacing.s3),
            PostFactRow(label: l.postDescLabel, value: d.description.trim()),
          ],
          if (d.reqs.isNotEmpty) ...[
            const SizedBox(height: FmwSpacing.s3),
            PostFactRow(label: l.postReqLabel, value: d.requirementsText),
          ],
          if (d.landmarkApplies && d.landmark.trim().isNotEmpty) ...[
            const SizedBox(height: FmwSpacing.s3),
            PostFactRow(label: l.postHintLabelRequired, value: d.landmark.trim(), note: l.previewLandmarkNote),
          ],
          const SizedBox(height: FmwSpacing.s4),
          if (warn != PayWarning.none) ...[
            PostNote(
              warning: true,
              text: switch (warn) {
                PayWarning.lowDay => l.postPayWarnDay(rules.pay.perDayLow),
                PayWarning.lowHour => l.postPayWarnHour(rules.pay.perHourLow),
                PayWarning.lowFixed => l.postPayWarnFixed(rules.pay.perHourLow),
                _ => l.postPayWarnHigh,
              },
            ),
            const SizedBox(height: FmwSpacing.s2),
          ],
          if (firstPost) ...[
            if (employer?.nextPostReviewed ?? true) ...[
              PostNote(text: l.previewNoteFirst),
              const SizedBox(height: FmwSpacing.s2),
            ],
            PostNote(text: l.previewNoteComp),
            const SizedBox(height: FmwSpacing.s2),
          ] else if (stillChecked) ...[
            PostNote(text: l.previewNoteStillChecked),
            const SizedBox(height: FmwSpacing.s2),
          ],
          PostNote(text: (employer?.isNewEmployer ?? true) ? l.previewNoteNumberNew : l.previewNoteNumberTrusted),
          const SizedBox(height: FmwSpacing.s5),
          if (_banner != null) ...[
            StatusBanner(message: _banner!),
            if (_bannerSeePosts)
              Align(
                alignment: Alignment.centerLeft,
                child: FmwButton(
                  label: l.postErrSeeMyPosts,
                  kind: FmwButtonKind.text,
                  expand: false,
                  onPressed: () => context.go(Routes.posts),
                ),
              ),
            const SizedBox(height: FmwSpacing.s3),
          ],
          if (stale) ...[
            StatusBanner(message: l.previewStale),
            const SizedBox(height: FmwSpacing.s3),
            FmwButton(
              label: l.previewChangeTime,
              onPressed: () {
                ref.read(postDraftProvider.notifier).edit((d) => d.submitted = true);
                context.pop();
              },
            ),
          ] else if (gate != HiringGate.open) ...[
            // Posting is off: say why, keep the draft.
            Text(postOffReason(l, gate), style: FmwType.bodyStrong),
            const SizedBox(height: FmwSpacing.s2),
            FmwButton(label: l.previewPost, disabledReason: postOffReason(l, gate), onPressed: null),
            const SizedBox(height: FmwSpacing.s2),
            FmwButton(
              label: l.approvalDraftDone,
              kind: FmwButtonKind.secondary,
              onPressed: () {
                showFmwSnack(context, l.approvalDraftSaved);
                context.go(Routes.posts);
              },
            ),
          ] else
            FmwButton(
              label: _posting ? l.previewPosting : l.previewPost,
              loading: _posting,
              onPressed: _posting ? null : _post,
            ),
          const SizedBox(height: FmwSpacing.s2),
          FmwButton(
            label: l.previewEdit,
            kind: FmwButtonKind.secondary,
            onPressed: _posting ? null : () => context.pop(),
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: FmwColors.paper,
      body: ScreenFrame(
        topBar: FmwTopBar.title(title: l.previewTitle, onBack: _posting ? null : () => context.pop()),
        child: body,
      ),
    );
  }
}
