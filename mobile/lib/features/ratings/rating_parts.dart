import 'package:flutter/material.dart';

import '../../core/tokens.dart';
import '../../l10n/app_localizations.dart';

/// "Poor" to "Great" for 1 to 5 stars.
String starWord(AppLocalizations l, int stars) => switch (stars) {
  1 => l.rateWord1,
  2 => l.rateWord2,
  3 => l.rateWord3,
  4 => l.rateWord4,
  _ => l.rateWord5,
};

/// The positive tags (slugs from the server's `rating_tags`). Four a side.
class RatingTag {
  const RatingTag(this.slug, this.label);
  final String slug;
  final String Function(AppLocalizations l) label;
}

/// A worker rating the employer.
const List<RatingTag> workerSideTags = [
  RatingTag('paid_on_time', _tagPay),
  RatingTag('respectful_emp', _tagRespect),
  RatingTag('clear_instructions', _tagClear),
  RatingTag('safe_workplace', _tagSafe),
];

/// An employer rating the worker.
const List<RatingTag> employerSideTags = [
  RatingTag('punctual', _tagOnTime),
  RatingTag('hard_working', _tagHard),
  RatingTag('respectful', _tagPolite),
  RatingTag('skilled', _tagSkilled),
];

String _tagPay(AppLocalizations l) => l.tagPay;
String _tagRespect(AppLocalizations l) => l.tagRespect;
String _tagClear(AppLocalizations l) => l.tagClear;
String _tagSafe(AppLocalizations l) => l.tagSafe;
String _tagOnTime(AppLocalizations l) => l.tagOnTime;
String _tagHard(AppLocalizations l) => l.tagHardWorking;
String _tagPolite(AppLocalizations l) => l.tagPolite;
String _tagSkilled(AppLocalizations l) => l.tagSkilled;

/// The word of a tag slug, or null for one this build does not know.
String? tagLabel(AppLocalizations l, String? slug) {
  if (slug == null) return null;
  for (final t in [...workerSideTags, ...employerSideTags]) {
    if (t.slug == slug) return t.label(l);
  }
  return null;
}

/// Five stars, one slider for a screen reader ("4 of 5, Good", increase and decrease),
/// each star a 48 dp target. Nothing is chosen at first; no half stars.
class StarPicker extends StatelessWidget {
  const StarPicker({super.key, required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final spoken = value == 0 ? l.rateChoose : l.rateValue(value, starWord(l, value));
    return Semantics(
      container: true,
      slider: true,
      label: l.rateStarsLabel,
      value: spoken,
      increasedValue: value >= 5 ? spoken : l.rateValue(value + 1, starWord(l, value + 1)),
      decreasedValue: value <= 1 ? spoken : l.rateValue(value - 1, starWord(l, value - 1)),
      onIncrease: onChanged == null || value >= 5 ? null : () => onChanged!(value + 1),
      onDecrease: onChanged == null || value <= 1 ? null : () => onChanged!(value - 1),
      child: ExcludeSemantics(
        child: Row(
          children: [
            for (var i = 1; i <= 5; i++)
              Expanded(
                child: InkResponse(
                  key: ValueKey('star$i'),
                  onTap: onChanged == null ? null : () => onChanged!(i),
                  radius: 28,
                  child: SizedBox(
                    height: FmwSizes.tapTarget,
                    child: Icon(i <= value ? Icons.star_rounded : Icons.star_outline_rounded, size: 34, color: FmwColors.ink),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
