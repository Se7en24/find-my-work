import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/app_config.dart';
import '../../core/icons.dart';
import '../../core/mode.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/applicant_card.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/when_text.dart';
import '../shell/mode_sheet.dart';

/// E07 My Posts (employer home): own posts with confirmed and pending counts,
/// then the masked applicant list (E08) for the first post. Mock data.
class MyPostsScreen extends ConsumerWidget {
  const MyPostsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final posts = ref.watch(postsProvider);
    final applicants = ref.watch(applicantsProvider);

    return ScreenFrame(
      topBar: FmwTopBar.home(
        mode: AppMode.employer,
        onModeTap: () => showModeSheet(context, ref),
        area: AppConfig.area,
        onBellTap: () => context.go(Routes.employerAlerts),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s6),
        children: [
          Semantics(header: true, child: Text(l.navMyPosts, style: FmwType.title1)),
          const SizedBox(height: FmwSpacing.s4),
          for (final p in posts) ...[_PostTile(post: p, now: now), const SizedBox(height: FmwSpacing.s3)],
          const SizedBox(height: FmwSpacing.s3),
          Semantics(header: true, child: Text(l.postsWaitingHeader(posts.first.title), style: FmwType.title2)),
          const SizedBox(height: FmwSpacing.s3),
          for (final a in applicants) ...[
            ApplicantCard(
              applicant: a,
              onAccept: () => showFmwSnack(context, l.snackAccepted(a.name), actionLabel: l.snackUndo, onAction: () {}),
              onReject: () => showFmwSnack(context, l.snackRejected(a.name), actionLabel: l.snackUndo, onAction: () {}),
            ),
            const SizedBox(height: FmwSpacing.s3),
          ],
        ],
      ),
    );
  }
}

class _PostTile extends StatelessWidget {
  const _PostTile({required this.post, required this.now});
  final EmployerPost post;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Semantics(
      container: true,
      label: '${post.title}, ${l.postsConfirmedOf(post.confirmed, post.needed)}, ${l.postsPendingCount(post.pending)}',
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
                children: [
                  Icon(FmwIcons.forCategory(post.category), size: FmwSizes.iconCard),
                  const SizedBox(width: FmwSpacing.s3),
                  Expanded(child: Text(post.title, style: FmwType.title3)),
                ],
              ),
              const SizedBox(height: FmwSpacing.s2),
              WhenText(start: post.start, end: post.end, now: now),
              const SizedBox(height: FmwSpacing.s2),
              Row(
                children: [
                  const Icon(FmwIcons.users, size: 16, color: FmwColors.muted),
                  const SizedBox(width: FmwSpacing.s1),
                  Expanded(
                    child: Text(
                      '${l.postsConfirmedOf(post.confirmed, post.needed)}  ${l.postsPendingCount(post.pending)}',
                      style: FmwType.secondaryStrong,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
