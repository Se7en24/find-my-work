import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/hiring.dart';
import '../../app/router.dart';
import '../../app/session.dart';
import '../../app/work_providers.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/visible_refresh.dart';
import 'post/post_widgets.dart';
import 'post_screen.dart';

/// E16 You cannot post right now (UX 2.20.7). It names the amount and the
/// people owed; it carries no deadline and no threat. The amount comes from
/// `my_compensation`; [hintTotal] (the `COMPENSATION_OWED` hint) is shown
/// until that list has loaded.
class OwedBlockedBody extends ConsumerWidget {
  const OwedBlockedBody({super.key, this.hintTotal, this.showSeePosts = false});
  final int? hintTotal;
  final bool showSeePosts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(compensationProvider);
    final fromMe = ref.watch(sessionProvider.select((x) => x.me?.employer?.owedTotalInr));
    final open = s.employer?.open ?? const [];
    final listed = open.fold(0, (a, i) => a + (i.amountInr ?? 0));
    final total = open.isNotEmpty ? listed : (hintTotal ?? s.employer?.owedTotalInr ?? fromMe ?? 0);
    final count = open.isNotEmpty ? open.length : 1;
    final shown = open.take(3).toList();
    return PostScroll(
      padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s6, FmwSizes.screenMargin, FmwSpacing.s6),
      children: [
        Semantics(header: true, liveRegion: true, child: Text(l.owedTitle, style: FmwType.title1)),
        const SizedBox(height: FmwSpacing.s3),
        Text(l.owedBody(count, total), style: FmwType.body),
        if (shown.isNotEmpty) const SizedBox(height: FmwSpacing.s3),
        for (final i in shown)
          Semantics(
            container: true,
            label: '${i.workerName}, ${l.moneySemantics((i.amountInr ?? 0).toString())}',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: FmwSpacing.s1),
              child: Text(l.cancelPerWorker(i.workerName, i.amountInr ?? 0), style: FmwType.bodyStrong),
            ),
          ),
        if (open.length > 3) Text(l.owedMore(open.length - 3), style: FmwType.secondary),
        const SizedBox(height: FmwSpacing.s3),
        Text(l.owedExisting, style: FmwType.body),
        const SizedBox(height: FmwSpacing.s6),
        FmwButton(label: l.owedCta, onPressed: () => context.push(Routes.owed)),
        if (showSeePosts) ...[
          const SizedBox(height: FmwSpacing.s2),
          FmwButton(label: l.postedSeePosts, kind: FmwButtonKind.secondary, onPressed: () => context.go(Routes.posts)),
        ],
      ],
    );
  }
}

/// The full screen version, opened when `post_job` answers `COMPENSATION_OWED`
/// (the draft is kept).
class PostBlockedScreen extends ConsumerWidget {
  const PostBlockedScreen({super.key, this.hintTotal});
  final int? hintTotal;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: FmwColors.paper,
    body: ScreenFrame(
      child: VisibleRefresh(
        onRefresh: () => ref.read(compensationProvider.notifier).refresh(),
        child: OwedBlockedBody(hintTotal: hintTotal, showSeePosts: true),
      ),
    ),
  );
}

/// The Post tab: when the server says money is owed the form does not open
/// (S5a-Q19). If the check cannot be made the form opens, and the server's
/// `COMPENSATION_OWED` brings the screen above with the draft kept.
class PostGate extends ConsumerWidget {
  const PostGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    // Approval comes before money owed: while it is off the form opens for a draft.
    final gate = ref.watch(hiringGateProvider);
    final blocked = gate == HiringGate.open && ref.watch(compensationProvider.select((s) => s.postingBlocked));
    return VisibleRefresh(
      onRefresh: () async {
        await ref.read(compensationProvider.notifier).refresh(own: true);
        // The approval status can change while this tab is open.
        if (ref.read(hiringApprovalProvider) != null) {
          await ref.read(sessionProvider.notifier).refresh().catchError((Object _) {});
        }
      },
      child: blocked
          ? ScreenFrame(
              topBar: FmwTopBar.title(title: l.navPost),
              child: const OwedBlockedBody(),
            )
          : const PostScreen(),
    );
  }
}
