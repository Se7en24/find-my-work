import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../core/icons.dart';
import '../../../core/labels.dart';
import '../../../core/tokens.dart';
import '../../../core/typography.dart';
import '../../../data/employer/job_models.dart';
import '../../../data/models.dart';
import '../../../l10n/app_localizations.dart';
import '../../../widgets/job_text.dart' show PayTypeL10n;
import '../../../widgets/money_text.dart';
import '../../../widgets/status_pill.dart';
import '../../../widgets/ticket_notch.dart';
import '../../../widgets/when_text.dart';

/// The icon family of a category slug (unknown slugs use the "other" icon).
JobCategory jobCategoryForSlug(String? slug) => switch (slug) {
  'catering_waiter' => JobCategory.catering,
  'kitchen_helper' => JobCategory.kitchen,
  'workshop_assistant' => JobCategory.workshop,
  'automotive_helper' => JobCategory.automotive,
  'shop_assistant' => JobCategory.shop,
  'delivery' => JobCategory.delivery,
  'event_staff' => JobCategory.event,
  'loading_unloading' => JobCategory.loading,
  'farm_field' => JobCategory.farm,
  'cleaning' => JobCategory.cleaning,
  _ => JobCategory.other,
};

/// The name of a category: `categories.label_en` from the server, the app's
/// own word only while that is missing.
String categoryName(AppLocalizations l, List<PostCategory>? categories, String slug) {
  for (final c in categories ?? const <PostCategory>[]) {
    if (c.slug == slug && c.labelEn.trim().isNotEmpty) return c.labelEn;
  }
  return skillLabel(l, slug) ?? slug;
}

String payTypeLabel(AppLocalizations l, PayType t) => switch (t) {
  PayType.perDay => l.postPayDay,
  PayType.perHour => l.postPayHour,
  PayType.fixed => l.postPayFixed,
};

String statusLabel(AppLocalizations l, PostStatus s) => switch (s) {
  PostStatus.live => l.postStatusLive,
  PostStatus.underReview => l.postStatusHeld,
  PostStatus.removed => l.postStatusRemoved,
  PostStatus.cancelled => l.postStatusCancelled,
  PostStatus.expired => l.postStatusExpired,
  PostStatus.filled => l.postStatusFilled,
  PostStatus.ended => l.postStatusEnded,
};

/// Status chip (icon + word + shape, never colour alone).
class PostStatusChip extends StatelessWidget {
  const PostStatusChip({super.key, required this.status});
  final PostStatus status;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final pill = switch (status) {
      PostStatus.live => PillStatus.confirmed,
      PostStatus.underReview => PillStatus.pending,
      PostStatus.filled => PillStatus.done,
      PostStatus.ended => PillStatus.done,
      PostStatus.removed => PillStatus.closed,
      PostStatus.cancelled => PillStatus.closed,
      PostStatus.expired => PillStatus.closed,
    };
    return StatusPill(status: pill, label: statusLabel(l, status));
  }
}

/// A calm information or warning row: icon plus the word "Note", never red.
class PostNote extends StatelessWidget {
  const PostNote({super.key, required this.text, this.warning = false, this.live = false});
  final String text;
  final bool warning;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final color = warning ? FmwColors.warning : FmwColors.info;
    return Semantics(
      liveRegion: live,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: warning ? FmwColors.warningTint : FmwColors.infoTint,
          borderRadius: BorderRadius.circular(FmwRadii.sm),
        ),
        child: Padding(
          padding: const EdgeInsets.all(FmwSpacing.s3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(warning ? FmwIcons.warning : FmwIcons.info, size: FmwSizes.icon, color: color),
              const SizedBox(width: FmwSpacing.s2),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${l.noteWord}  ',
                        style: FmwType.bodyStrong.copyWith(color: color),
                      ),
                      TextSpan(
                        text: text,
                        style: FmwType.body.copyWith(color: color),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The ticket-style card for one post: used by the preview, the success
/// screen and the detail screen. Pay first, then the time, then the place and counts.
class PostPreviewCard extends StatelessWidget {
  const PostPreviewCard({
    super.key,
    required this.categorySlug,
    required this.title,
    required this.amountInr,
    required this.payType,
    required this.start,
    required this.end,
    required this.now,
    required this.neededCount,
    required this.backupCount,
    this.employerLabel,
    this.placeLine,
    this.status,
    this.chip,
    this.chipLabel,
    this.notchColor = FmwColors.paper,
  });

  final String categorySlug;
  final String title;
  final int amountInr;
  final PayType payType;

  /// India wall clocks (see Ist.wall).
  final DateTime start;
  final DateTime end;
  final DateTime now;
  final int neededCount;
  final int backupCount;
  final String? employerLabel;
  final String? placeLine;
  final PostStatus? status;

  /// Replaces the plain status chip (a job's moment, such as "Done"), with its spoken word.
  final Widget? chip;
  final String? chipLabel;
  final Color notchColor;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final period = payType;
    final day = FmwFormat.day(start, now, l);
    final summary = [
      title,
      ?employerLabel,
      if (chipLabel != null) chipLabel! else if (status != null) statusLabel(l, status!),
      l.whenSemantics(day, FmwFormat.time(start), FmwFormat.time(end)),
      '${l.moneySemantics(FmwFormat.number(amountInr))} ${period.spoken(l)}',
      ?placeLine,
      l.previewNeeded(neededCount),
      l.previewBackups(backupCount),
    ].join(', ');
    return Semantics(
      container: true,
      label: summary,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: FmwColors.card,
          borderRadius: BorderRadius.circular(FmwRadii.md),
          border: Border.all(color: FmwColors.hairline, width: FmwBorders.hairline),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(FmwSpacing.s4, FmwSpacing.s4, FmwSpacing.s4, FmwSpacing.s2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(FmwIcons.forCategory(jobCategoryForSlug(categorySlug)), size: FmwSizes.iconCard),
                      const SizedBox(width: FmwSpacing.s3),
                      Expanded(
                        child: Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: FmwType.title3),
                      ),
                    ],
                  ),
                  if (employerLabel != null) ...[
                    const SizedBox(height: FmwSpacing.s1),
                    Text(employerLabel!, style: FmwType.secondaryStrong),
                  ],
                  if (chip != null || status != null) ...[
                    const SizedBox(height: FmwSpacing.s2),
                    chip ?? PostStatusChip(status: status!),
                  ],
                  const SizedBox(height: FmwSpacing.s2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: MoneyText(amount: amountInr, period: period.word(l), semanticPeriod: period.spoken(l)),
                  ),
                  const SizedBox(height: FmwSpacing.s1),
                  WhenText(start: start, end: end, now: now),
                ],
              ),
            ),
            TicketDivider(notchColor: notchColor),
            Padding(
              padding: const EdgeInsets.fromLTRB(FmwSpacing.s4, FmwSpacing.s2, FmwSpacing.s4, FmwSpacing.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (placeLine != null)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(FmwIcons.mapPin, size: 16, color: FmwColors.muted),
                        const SizedBox(width: FmwSpacing.s1),
                        Expanded(child: Text(placeLine!, style: FmwType.secondary)),
                      ],
                    ),
                  const SizedBox(height: FmwSpacing.s1),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(FmwIcons.users, size: 16, color: FmwColors.muted),
                      const SizedBox(width: FmwSpacing.s1),
                      Expanded(
                        child: Text(
                          '${l.previewNeeded(neededCount)}, ${l.previewBackups(backupCount).toLowerCase()}',
                          style: FmwType.secondaryStrong,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A labelled read-only row under the card (details, good to know, landmark).
class PostFactRow extends StatelessWidget {
  const PostFactRow({super.key, required this.label, required this.value, this.note});
  final String label;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final spoken = ['$label: $value', ?note].join('. ');
    return Semantics(
      container: true,
      label: spoken,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: FmwType.secondaryStrong.copyWith(color: FmwColors.ink2)),
          const SizedBox(height: FmwSpacing.s1),
          Text(value, style: FmwType.body),
          if (note != null) ...[const SizedBox(height: FmwSpacing.s1), Text(note!, style: FmwType.secondary)],
        ],
      ),
    );
  }
}

/// A scrolling column that builds every child (so every button is reachable
/// at large text sizes and in tests).
class PostScroll extends StatelessWidget {
  const PostScroll({super.key, required this.padding, required this.children});
  final EdgeInsets padding;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: padding,
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}
