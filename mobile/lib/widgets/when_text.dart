import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/icons.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import '../l10n/app_localizations.dart';

/// Day plus time range, "Today 4 PM - 10 PM" (design system 5.20), tabular
/// semi-bold. [now] is injected so tests and previews are deterministic.
class WhenText extends StatelessWidget {
  const WhenText({
    super.key,
    required this.start,
    required this.end,
    required this.now,
    this.showIcon = true,
    this.style,
  });

  final DateTime start;
  final DateTime end;
  final DateTime now;
  final bool showIcon;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final day = FmwFormat.day(start, now, l);
    final text = '$day ${FmwFormat.range(start, end)}';
    return Semantics(
      label: l.whenSemantics(day, FmwFormat.time(start), FmwFormat.time(end)),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showIcon) ...[
            const Icon(FmwIcons.clock, size: FmwSizes.icon, color: FmwColors.muted),
            const SizedBox(width: FmwSpacing.s2),
          ],
          Flexible(child: Text(text, style: style ?? FmwType.timeValue)),
        ],
      ),
    );
  }
}

/// Rating display (design system 5.16): star icon, number, count. "New" is
/// handled by the caller with a status pill when there are no ratings.
class RatingText extends StatelessWidget {
  const RatingText({super.key, required this.rating, required this.count});

  final double rating;
  final int count;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Semantics(
      label: l.ratingSemantics(rating.toStringAsFixed(1), count),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(FmwIcons.star, size: 16, color: FmwColors.starFilled),
          const SizedBox(width: FmwSpacing.s1),
          Text(rating.toStringAsFixed(1), style: FmwType.bodyStrong.copyWith(fontSize: 14, height: 20 / 14)),
          const SizedBox(width: FmwSpacing.s1),
          Text('($count)', style: FmwType.secondary),
        ],
      ),
    );
  }
}
