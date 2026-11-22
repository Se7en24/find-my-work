import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/icons.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import 'fmw_ink_well.dart';
import 'money_text.dart';
import 'status_pill.dart';
import 'ticket_notch.dart';
import 'when_text.dart';

extension PayPeriodL10n on PayPeriod {
  String word(AppLocalizations l) => switch (this) {
    PayPeriod.day => l.payPerDay,
    PayPeriod.hour => l.payPerHour,
    PayPeriod.fixed => l.payFixed,
  };

  String spoken(AppLocalizations l) => switch (this) {
    PayPeriod.day => l.payPerDaySpoken,
    PayPeriod.hour => l.payPerHourSpoken,
    PayPeriod.fixed => l.payFixedSpoken,
  };
}

/// The hero component (design system 5.3): pay first and largest, then title,
/// time, then place and meta, with the ticket notch at the divider.
class JobCard extends StatelessWidget {
  const JobCard({
    super.key,
    required this.job,
    required this.now,
    this.onTap,
    this.notchColor = FmwColors.paper,
    this.greyedReason,
  });

  final Job job;
  final DateTime now;
  final VoidCallback? onTap;

  /// Colour behind the card, used for the notch cut-outs.
  final Color notchColor;

  /// Restricted / paused variant: pay and title in muted plus a warning row.
  final String? greyedReason;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final greyed = greyedReason != null;
    final titleColor = greyed ? FmwColors.muted : FmwColors.ink;

    final distance = job.isApproximate
        ? l.jobDistanceBand(job.bandLow ?? 0, job.bandHigh ?? 0)
        : l.jobDistanceKm(job.distanceKm!.toStringAsFixed(1));
    final spots = l.jobSpotsLeft(job.spotsLeft);
    final day = FmwFormat.day(job.start, now, l);
    final summary = [
      job.title,
      '${l.moneySemantics(FmwFormat.number(job.pay))} ${job.period.spoken(l)}',
      l.whenSemantics(day, FmwFormat.time(job.start), FmwFormat.time(job.end)),
      job.isApproximate
          ? l.jobDistanceBandSpoken(job.bandLow ?? 0, job.bandHigh ?? 0)
          : l.jobDistanceKmSpoken(job.distanceKm!.toStringAsFixed(1)),
      if (job.rating != null) l.ratingSemantics(job.rating!.toStringAsFixed(1), job.ratingCount) else l.statusNew,
      spots,
      if (job.startingSoon) l.jobStartingSoon,
      if (greyed) greyedReason!,
    ].join(', ');

    return Semantics(
      button: onTap != null,
      label: summary,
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
                          Icon(FmwIcons.forCategory(job.category), size: FmwSizes.iconCard, color: titleColor),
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
                      if (job.startingSoon) ...[
                        const SizedBox(height: FmwSpacing.s2),
                        _StartingSoon(label: l.jobStartingSoon),
                      ],
                      const SizedBox(height: FmwSpacing.s2),
                      // Pay is the one place allowed to scale down at 200% text.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: MoneyText(
                          amount: job.pay,
                          period: job.period.word(l),
                          semanticPeriod: job.period.spoken(l),
                          color: greyed ? FmwColors.muted : null,
                        ),
                      ),
                      const SizedBox(height: FmwSpacing.s1),
                      WhenText(start: job.start, end: job.end, now: now),
                    ],
                  ),
                ),
                TicketDivider(notchColor: notchColor),
                Padding(
                  padding: const EdgeInsets.fromLTRB(FmwSpacing.s4, FmwSpacing.s2, FmwSpacing.s4, FmwSpacing.s4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            job.isApproximate ? FmwIcons.lock : FmwIcons.mapPin,
                            size: job.isApproximate ? 16 : FmwSizes.icon,
                            color: FmwColors.muted,
                          ),
                          const SizedBox(width: FmwSpacing.s1),
                          Expanded(
                            child: Text(
                              job.isApproximate ? distance : '$distance  ${job.area}',
                              style: FmwType.secondary,
                            ),
                          ),
                        ],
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
                          Text(spots, style: FmwType.secondaryStrong),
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

class _StartingSoon extends StatelessWidget {
  const _StartingSoon({required this.label});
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
