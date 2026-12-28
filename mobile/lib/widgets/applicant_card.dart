import 'package:flutter/material.dart';

import '../core/tokens.dart';
import '../core/typography.dart';
import '../data/work/work_models.dart';
import '../l10n/app_localizations.dart';
import 'status_pill.dart';
import 'when_text.dart';

/// Applicant card frame (design system 5.4). A different silhouette from the
/// job card: no notch, an avatar column and a 4 dp rule on the left edge.
///
/// The header shows only what an employer may see (D28): first name and
/// initial, one of two pills, a rating when there is one, jobs done when above
/// zero. No area, photo, id or number exists in [ApplicantRow].
class ApplicantCard extends StatelessWidget {
  const ApplicantCard({super.key, required this.row, this.statusPill, this.details = const [], this.actions = const [], this.trailing});

  /// The three dots of this person (Report, Block), at the end of the header.
  final Widget? trailing;

  final ApplicantRow row;

  /// Confirmed or backup pill, under the name.
  final Widget? statusPill;

  /// Extra lines under the header (notes, applied time, lock line).
  final List<Widget> details;

  /// Buttons and contact, each its own screen reader stop.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final reliability = switch (row.pill) {
      ReliabilityPill.fresh => StatusPill(status: PillStatus.fresh, label: l.statusNew),
      ReliabilityPill.low => StatusPill(status: PillStatus.lowReliability, label: l.statusLowReliability),
      null => null,
    };
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: FmwColors.card,
          borderRadius: BorderRadius.circular(FmwRadii.md),
          border: Border.all(color: FmwColors.hairline),
        ),
        child: Stack(
          children: [
            const Positioned(
              left: 0,
              top: FmwSpacing.s3,
              bottom: FmwSpacing.s3,
              width: 4,
              child: ColoredBox(color: FmwColors.edge),
            ),
            Padding(
              padding: const EdgeInsets.all(FmwSpacing.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: Container(
                          width: FmwSizes.avatar,
                          height: FmwSizes.avatar,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(color: FmwColors.sage, shape: BoxShape.circle),
                          child: Text(row.displayName.characters.first.toUpperCase(), style: FmwType.bodyStrong),
                        ),
                      ),
                      const SizedBox(width: FmwSpacing.s3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(row.displayName, style: FmwType.title3),
                            if (reliability != null || statusPill != null) ...[
                              const SizedBox(height: FmwSpacing.s1),
                              Wrap(
                                spacing: FmwSpacing.s2,
                                runSpacing: FmwSpacing.s1,
                                children: [?statusPill, ?reliability],
                              ),
                            ],
                            if (row.rating != null) RatingText(rating: row.rating!, count: row.ratingCount),
                            if (row.jobsDone > 0) Text(l.applicantJobsDone(row.jobsDone), style: FmwType.secondary),
                          ],
                        ),
                      ),
                      ?trailing,
                    ],
                  ),
                  if (details.isNotEmpty) ...[const SizedBox(height: FmwSpacing.s2), ...details],
                  if (actions.isNotEmpty) ...[const SizedBox(height: FmwSpacing.s3), ...actions],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
