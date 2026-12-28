import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/work_providers.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/employer/job_models.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_ink_well.dart';
import '../../widgets/status_pill.dart';
import 'post/post_widgets.dart';
import 'post_moment.dart';

/// The word on a post card's chip: the job's moment, or its plain status.
String momentLabel(AppLocalizations l, MyPost p, PostMoment m) => switch (m) {
  PostMoment.needsAttendance => l.pillNeedsAttendance,
  PostMoment.completed => l.statusDone,
  PostMoment.autoClosed => l.statusClosed,
  _ => statusLabel(l, p.status),
};

/// The status chip of an own post (icon, word and shape; never colour alone).
class PostMomentChip extends StatelessWidget {
  const PostMomentChip({super.key, required this.post, required this.moment});
  final MyPost post;
  final PostMoment moment;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return switch (moment) {
      PostMoment.needsAttendance => StatusPill(status: PillStatus.pending, label: l.pillNeedsAttendance),
      PostMoment.completed => StatusPill(status: PillStatus.done, label: l.statusDone),
      PostMoment.autoClosed => StatusPill(status: PillStatus.closed, label: l.statusClosed),
      _ => PostStatusChip(status: post.status),
    };
  }
}

/// What needs the employer now, above the chips of My Posts: money owed and
/// jobs waiting for attendance. At most two rows, then "{count} more" (a tap
/// opens the first of the rest). Absent when nothing applies.
class AttentionStrip extends ConsumerWidget {
  const AttentionStrip({super.key, required this.posts, required this.headers});
  final List<MyPost> posts;
  final Map<String, ApplicantJob> headers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final comp = ref.watch(compensationProvider);
    final owed = comp.employer?.open.fold<int>(0, (a, i) => a + (i.amountInr ?? 0)) ?? 0;
    final rows = <({String text, VoidCallback onTap})>[
      if (owed > 0) (text: l.attnOwe(owed), onTap: () => context.push(Routes.owed)),
      for (final p in posts)
        if (headers[p.id]?.canComplete ?? false)
          (text: l.attnMark(p.title), onTap: () => context.push(Routes.attendancePath(p.id))),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    final shown = rows.take(2).toList();
    final more = rows.length - shown.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: FmwSpacing.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final r in shown) _StripRow(text: r.text, onTap: r.onTap),
          if (more > 0) _StripRow(text: l.attnMore(more), onTap: rows[2].onTap, plain: true),
        ],
      ),
    );
  }
}

class _StripRow extends StatelessWidget {
  const _StripRow({required this.text, required this.onTap, this.plain = false});
  final String text;
  final VoidCallback onTap;
  final bool plain;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: FmwSpacing.s2),
      child: Semantics(
        button: true,
        label: text,
        excludeSemantics: true,
        onTap: onTap,
        child: FmwInkWell(
          onTap: onTap,
          radius: FmwRadii.md,
          overlay: FmwColors.pressOverlayOnLight,
          builder: (context, _) => ConstrainedBox(
            constraints: const BoxConstraints(minHeight: FmwSizes.tapTarget),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: plain ? FmwColors.card : FmwColors.warningTint,
                borderRadius: BorderRadius.circular(FmwRadii.md),
                border: Border.all(color: plain ? FmwColors.hairline : FmwColors.warning),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: FmwSpacing.s3, vertical: FmwSpacing.s2),
                child: Row(
                  children: [
                    Icon(
                      plain ? FmwIcons.info : FmwIcons.warning,
                      size: FmwSizes.icon,
                      color: plain ? FmwColors.ink2 : FmwColors.warning,
                    ),
                    const SizedBox(width: FmwSpacing.s2),
                    Expanded(child: Text(text, style: FmwType.bodyStrong)),
                    const Icon(FmwIcons.chevronRight, size: FmwSizes.icon, color: FmwColors.ink2),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
