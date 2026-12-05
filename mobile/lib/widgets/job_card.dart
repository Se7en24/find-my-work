import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/icons.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import '../data/feed/feed_models.dart';
import '../l10n/app_localizations.dart';
import 'fmw_ink_well.dart';
import 'job_text.dart';
import 'money_text.dart';
import 'status_pill.dart';
import 'ticket_notch.dart';
import 'when_text.dart';

/// The hero component (design system 5.3) on real feed rows: pay first and
/// largest, then title, time, then place and meta, with the ticket notch at
/// the divider. Shows only what the feed contract returns (UX 2.18.1).
class JobCard extends StatelessWidget {
  const JobCard({
    super.key,
    required this.job,
    required this.now,
    this.onTap,
    this.notchColor = FmwColors.paper,
    this.greyedReason,
  });

  final FeedJob job;
  final DateTime now;
  final VoidCallback? onTap;

  /// Colour behind the card, used for the notch cut-outs.
  final Color notchColor;

  /// Restricted / paused variant: pay and title in muted plus a warning row.
  /// Set by a later slice; built and tested here (UX 2.18.8).
  final String? greyedReason;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final greyed = greyedReason != null;
    final titleColor = greyed ? FmwColors.muted : FmwColors.ink;
    final soon = job.startingSoon(now);
    final start = FmwFormat.ist(job.startAt);
    final end = FmwFormat.ist(job.endAt);
    final istNow = FmwFormat.ist(now);
    final place = job.placeLine(l);
    final standby = job.isStandby;
    final places = standby ? l.jobBackupSpotsLeft(job.backupSpotsLeft) : l.jobSpotsLeft(job.spotsLeft);
    final day = FmwFormat.day(start, istNow, l);

    final summary = [
      job.title,
      job.labelOrFallback(l),
      '${l.moneySemantics(FmwFormat.number(job.payInr))} ${job.payType.spoken(l)}',
      l.whenSemantics(day, FmwFormat.time(start), FmwFormat.time(end)),
      ?job.placeSpoken(l),
      if (job.rating != null) l.ratingSemantics(job.rating!.toStringAsFixed(1), job.ratingCount) else l.feedNewSpoken,
      if (standby) l.jobBackupPill,
      places,
      if (soon) l.jobStartingSoon,
      ?greyedReason,
    ].join(', ');

    return Semantics(
      button: onTap != null,
      label: summary,
      hint: onTap != null ? l.feedCardHint : null,
      excludeSemantics: true,
      onTap: onTap,
      child: FmwInkWell(
        onTap: onTap,
        radius: FmwRadii.md,
        overlay: FmwColors.pressOverlayOnLight,
        builder: (context, pressed) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 120),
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
                          Icon(FmwIcons.forSlug(job.categorySlug), size: FmwSizes.iconCard, color: titleColor),
                          const SizedBox(width: FmwSpacing.s3),
                          Expanded(
                            child: Text(
                              job.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: FmwType.title3.copyWith(color: titleColor),
                            ),
                          ),
                        ],
                      ),
                      if (soon) ...[const SizedBox(height: FmwSpacing.s2), StartingSoonChip(label: l.jobStartingSoon)],
                      const SizedBox(height: FmwSpacing.s2),
                      // Pay is the one place allowed to scale down at 200% text.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: MoneyText(
                          amount: job.payInr,
                          period: job.payType.word(l),
                          semanticPeriod: job.payType.spoken(l),
                          color: greyed ? FmwColors.muted : null,
                        ),
                      ),
                      const SizedBox(height: FmwSpacing.s1),
                      WhenText(start: start, end: end, now: istNow),
                    ],
                  ),
                ),
                TicketDivider(notchColor: notchColor),
                Padding(
                  padding: const EdgeInsets.fromLTRB(FmwSpacing.s4, FmwSpacing.s2, FmwSpacing.s4, FmwSpacing.s4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (place != null)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              job.isApproximate ? FmwIcons.lock : FmwIcons.mapPin,
                              size: job.isApproximate ? 16 : FmwSizes.icon,
                              color: FmwColors.muted,
                            ),
                            const SizedBox(width: FmwSpacing.s1),
                            Expanded(child: Text(place, style: FmwType.secondary)),
                          ],
                        ),
                      const SizedBox(height: FmwSpacing.s1),
                      Text(
                        job.labelOrFallback(l),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FmwType.secondaryStrong,
                      ),
                      const SizedBox(height: FmwSpacing.s1),
                      Wrap(
                        spacing: FmwSpacing.s3,
                        runSpacing: FmwSpacing.s1,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (job.rating != null)
                            RatingText(rating: job.rating!, count: job.ratingCount)
                          else
                            StatusPill(status: PillStatus.fresh, label: l.statusNew),
                          if (standby) StatusPill(status: PillStatus.standby, label: l.jobBackupPill),
                          Text(places, style: FmwType.secondaryStrong),
                        ],
                      ),
                      if (greyed) ...[
                        const SizedBox(height: FmwSpacing.s2),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(FmwIcons.warning, size: 16, color: FmwColors.warning),
                            const SizedBox(width: FmwSpacing.s2),
                            Expanded(
                              child: Text(
                                greyedReason!,
                                style: FmwType.secondaryStrong.copyWith(color: FmwColors.warning),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The "Starting soon" chip (card and detail).
class StartingSoonChip extends StatelessWidget {
  const StartingSoonChip({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: FmwColors.sage, borderRadius: BorderRadius.circular(FmwRadii.xs)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: FmwSpacing.s2, vertical: FmwSpacing.s1),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(FmwIcons.clock, size: 16, color: FmwColors.ink),
            const SizedBox(width: FmwSpacing.s1),
            Flexible(child: Text(label, style: FmwType.secondaryStrong)),
          ],
        ),
      ),
    );
  }
}
