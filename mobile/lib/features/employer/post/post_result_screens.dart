import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/session.dart';
import '../../../app/router.dart';
import '../../../core/icons.dart';
import '../../../core/tokens.dart';
import '../../../core/typography.dart';
import '../../../data/employer/job_models.dart';
import '../../../l10n/app_localizations.dart';
import '../../../widgets/fmw_button.dart';
import '../../../widgets/fmw_snackbar.dart';
import '../../../widgets/screen_frame.dart';
import 'post_logic.dart';
import 'post_widgets.dart';

/// What the result screens need to show the job that was just posted.
class PostedArgs {
  const PostedArgs({
    required this.title,
    required this.categorySlug,
    required this.amountInr,
    required this.payType,
    required this.startAt,
    required this.endAt,
    required this.neededCount,
    required this.backupCount,
    required this.employerLabel,
    required this.placeLine,
    required this.delight,
  });

  final String title;
  final String categorySlug;
  final int amountInr;
  final PayType payType;
  final DateTime startAt;
  final DateTime endAt;
  final int neededCount;
  final int backupCount;
  final String employerLabel;
  final String placeLine;

  /// False for a replayed answer: the user already saw this success.
  final bool delight;
}

/// W08: the one moment of delight, only for a real published success.
class PostedScreen extends ConsumerStatefulWidget {
  const PostedScreen({super.key, required this.args});
  final PostedArgs args;

  @override
  ConsumerState<PostedScreen> createState() => _PostedScreenState();
}

class _PostedScreenState extends ConsumerState<PostedScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.args.delight) HapticFeedback.lightImpact();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final a = widget.args;
    final now = ref.watch(clockProvider)().toUtc();
    final reduce = MediaQuery.disableAnimationsOf(context) || !a.delight;
    final card = PostPreviewCard(
      categorySlug: a.categorySlug,
      title: a.title,
      amountInr: a.amountInr,
      payType: a.payType,
      start: Ist.wall(a.startAt),
      end: Ist.wall(a.endAt),
      now: Ist.wall(now),
      neededCount: a.neededCount,
      backupCount: a.backupCount,
      employerLabel: a.employerLabel,
      placeLine: a.placeLine,
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(Routes.posts);
      },
      child: Scaffold(
        backgroundColor: FmwColors.paper,
        body: ScreenFrame(
          child: PostScroll(
            padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s6, FmwSizes.screenMargin, FmwSpacing.s6),
            children: [
              Semantics(
                liveRegion: true,
                header: true,
                label: '${l.postedSpoken} ${l.postedTitle}',
                child: ExcludeSemantics(child: Text(l.postedTitle, style: FmwType.title1)),
              ),
              const SizedBox(height: FmwSpacing.s2),
              Text(l.postedBody, style: FmwType.body),
              const SizedBox(height: FmwSpacing.s5),
              reduce
                  ? Column(children: [card, const _StubDot(scale: 1)])
                  : TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 300),
                      curve: FmwMotion.decelerate,
                      builder: (context, t, _) {
                        final dot = ((t - 0.4) / 0.53).clamp(0.0, 1.0);
                        return Column(
                          children: [
                            Transform.translate(offset: Offset(0, -12 * (1 - (t / 0.67).clamp(0.0, 1.0))), child: card),
                            _StubDot(scale: dot),
                          ],
                        );
                      },
                    ),
              const SizedBox(height: FmwSpacing.s6),
              FmwButton(label: l.postedSeePosts, onPressed: () => context.go(Routes.posts)),
              const SizedBox(height: FmwSpacing.s2),
              FmwButton(label: l.postedAnother, kind: FmwButtonKind.text, onPressed: () => context.go(Routes.post)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The blue stub dot of the notice board.
class _StubDot extends StatelessWidget {
  const _StubDot({required this.scale});
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: FmwSpacing.s3),
      child: ExcludeSemantics(
        child: Transform.scale(
          scale: scale,
          child: const SizedBox(
            width: 14,
            height: 14,
            child: DecoratedBox(decoration: BoxDecoration(color: FmwColors.blue, shape: BoxShape.circle)),
          ),
        ),
      ),
    );
  }
}

/// E06: the first job of a new employer is being checked. Plain on purpose:
/// no animation, no haptic, no illustration.
class PostHeldScreen extends ConsumerWidget {
  const PostHeldScreen({super.key, required this.args});
  final PostedArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final now = ref.watch(clockProvider)().toUtc();
    final soon = args.startAt.difference(now) < const Duration(hours: 24);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(Routes.posts);
      },
      child: Scaffold(
        backgroundColor: FmwColors.paper,
        body: ScreenFrame(
          child: PostScroll(
            padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s10, FmwSizes.screenMargin, FmwSpacing.s6),
            children: [
              const ExcludeSemantics(child: Icon(FmwIcons.clock, size: 48, color: FmwColors.ink)),
              const SizedBox(height: FmwSpacing.s4),
              Semantics(
                liveRegion: true,
                header: true,
                child: Text(l.heldTitle, style: FmwType.title1),
              ),
              const SizedBox(height: FmwSpacing.s3),
              Text(l.heldBody, style: FmwType.body),
              const SizedBox(height: FmwSpacing.s2),
              Text(l.heldUsually, style: FmwType.body),
              const SizedBox(height: FmwSpacing.s2),
              Text(l.heldNoRepost, style: FmwType.body),
              if (soon) ...[const SizedBox(height: FmwSpacing.s2), Text(l.heldStartPasses, style: FmwType.body)],
              const SizedBox(height: FmwSpacing.s6),
              FmwButton(label: l.heldSeePosts, onPressed: () => context.go(Routes.posts)),
            ],
          ),
        ),
      ),
    );
  }
}

/// E16 (minimal): posting is blocked because compensation is owed.
class PostBlockedScreen extends StatelessWidget {
  const PostBlockedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: FmwColors.paper,
      body: ScreenFrame(
        child: PostScroll(
          padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s10, FmwSizes.screenMargin, FmwSpacing.s6),
          children: [
            Semantics(header: true, liveRegion: true, child: Text(l.owedTitle, style: FmwType.title1)),
            const SizedBox(height: FmwSpacing.s3),
            Text(l.owedBody, style: FmwType.body),
            const SizedBox(height: FmwSpacing.s6),
            FmwButton(label: l.owedCta, serious: true, onPressed: () => showFmwSnack(context, l.snackLater)),
            const SizedBox(height: FmwSpacing.s2),
            FmwButton(label: l.postedSeePosts, kind: FmwButtonKind.secondary, onPressed: () => context.go(Routes.posts)),
          ],
        ),
      ),
    );
  }
}
