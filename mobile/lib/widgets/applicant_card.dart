import 'package:flutter/material.dart';

import '../core/icons.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import 'fmw_button.dart';
import 'status_pill.dart';
import 'when_text.dart';

/// Applicant card (design system 5.4). Deliberately a different silhouette
/// from the job card: no notch, avatar column, 4 dp rule on the left edge.
/// Masked identity: first name and initial, area, rating, label, no number.
class ApplicantCard extends StatelessWidget {
  const ApplicantCard({super.key, required this.applicant, this.onAccept, this.onReject, this.acceptDisabledReason});

  final Applicant applicant;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;

  /// When set, Accept is disabled and the reason is shown under the buttons.
  final String? acceptDisabledReason;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final initial = applicant.name.characters.first;
    final a = applicant;
    return Semantics(
      container: true,
      label: [
        a.name,
        a.area,
        if (a.rating != null) l.ratingSemantics(a.rating!.toStringAsFixed(1), a.ratingCount),
        if (a.isNew) l.statusNew,
        if (a.lowReliability) l.statusLowReliability,
        a.note,
        l.applicantLocked,
      ].join(', '),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: FmwColors.card,
          borderRadius: BorderRadius.circular(FmwRadii.md),
          border: Border.all(color: FmwColors.hairline),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(FmwRadii.md - 1),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(width: 4, child: ColoredBox(color: FmwColors.edge)),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(FmwSpacing.s4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                                child: Text(initial, style: FmwType.bodyStrong),
                              ),
                            ),
                            const SizedBox(width: FmwSpacing.s3),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(a.name, style: FmwType.title3),
                                  Wrap(
                                    spacing: FmwSpacing.s3,
                                    runSpacing: FmwSpacing.s1,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Text(a.area, style: FmwType.secondary),
                                      if (a.rating != null) RatingText(rating: a.rating!, count: a.ratingCount),
                                    ],
                                  ),
                                  if (a.isNew || a.lowReliability) ...[
                                    const SizedBox(height: FmwSpacing.s2),
                                    if (a.isNew) StatusPill(status: PillStatus.fresh, label: l.statusNew),
                                    if (a.lowReliability)
                                      StatusPill(status: PillStatus.lowReliability, label: l.statusLowReliability),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: FmwSpacing.s3),
                        Text(a.note, style: FmwType.body),
                        const SizedBox(height: FmwSpacing.s2),
                        Row(
                          children: [
                            const Icon(FmwIcons.lock, size: 16, color: FmwColors.info),
                            const SizedBox(width: FmwSpacing.s2),
                            Expanded(
                              child: Text(l.applicantLocked, style: FmwType.secondary.copyWith(color: FmwColors.info)),
                            ),
                          ],
                        ),
                        const SizedBox(height: FmwSpacing.s3),
                        FmwButton(
                          label: l.applicantAccept,
                          onPressed: acceptDisabledReason == null ? onAccept : null,
                          disabledReason: acceptDisabledReason,
                        ),
                        const SizedBox(height: FmwSpacing.s2),
                        FmwButton(label: l.applicantReject, kind: FmwButtonKind.secondary, onPressed: onReject),
                        if (acceptDisabledReason != null) ...[
                          const SizedBox(height: FmwSpacing.s2),
                          Text(acceptDisabledReason!, style: FmwType.secondary),
                        ],
                      ],
                    ),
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
