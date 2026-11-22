import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import '../l10n/app_localizations.dart';

/// Rupee amount (design system 5.19): "Rs" at 60% size and weight 600 in ink2,
/// a 2 dp gap, then the number in tabular bold with Indian grouping.
/// [period] is the optional "/ day" word in secondary muted.
/// TalkBack reads "800 rupees" plus the period.
class MoneyText extends StatelessWidget {
  const MoneyText({super.key, required this.amount, this.style, this.period, this.color, this.semanticPeriod});

  final int amount;

  /// Number style; defaults to the card pay style (24 / 700, tabular).
  final TextStyle? style;
  final String? period;
  final String? semanticPeriod;

  /// Overrides the number colour (e.g. warning for owed amounts).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final base = style ?? FmwType.payCard;
    final size = base.fontSize ?? 24;
    final numberStyle = color == null ? base : base.copyWith(color: color);
    final rsStyle = FmwType.bodyStrong.copyWith(fontSize: size * 0.6, height: 1, color: color ?? FmwColors.ink2);
    final label =
        '${l.moneySemantics(FmwFormat.number(amount))}'
        '${semanticPeriod == null ? '' : ' $semanticPeriod'}';
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: l.moneyRs, style: rsStyle),
            const WidgetSpan(child: SizedBox(width: 2)),
            TextSpan(text: FmwFormat.number(amount), style: numberStyle),
            if (period != null) TextSpan(text: ' $period', style: FmwType.secondary),
          ],
        ),
      ),
    );
  }
}
