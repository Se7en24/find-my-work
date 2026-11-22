import 'package:flutter/painting.dart';

import 'tokens.dart';

/// Type scale from docs/design_tokens.json. Anek Latin is a variable font
/// (wght 100..800, default 500), so every style sets BOTH `fontWeight` and the
/// `wght` axis explicitly; otherwise Regular would render at the default 500.
abstract final class FmwType {
  static const String family = 'Anek Latin';
  static const List<String> fallback = ['Mukta', 'Roboto', 'sans-serif'];
  static const List<FontFeature> _tnum = [FontFeature.tabularFigures()];

  static TextStyle _s(
    double size,
    int weight,
    double line,
    double tracking, {
    bool tabular = false,
    Color color = FmwColors.ink,
  }) {
    return TextStyle(
      fontFamily: family,
      fontFamilyFallback: fallback,
      fontSize: size,
      fontWeight: FontWeight.values[(weight ~/ 100) - 1],
      fontVariations: [FontVariation('wght', weight.toDouble())],
      height: line / size,
      letterSpacing: tracking,
      fontFeatures: tabular ? _tnum : null,
      color: color,
      leadingDistribution: TextLeadingDistribution.even,
    );
  }

  static final TextStyle displayPay = _s(32, 700, 36, -0.2, tabular: true);
  static final TextStyle title1 = _s(24, 700, 30, -0.1);
  static final TextStyle title2 = _s(20, 600, 26, 0);
  static final TextStyle title3 = _s(18, 600, 24, 0);
  static final TextStyle payCard = _s(24, 700, 28, -0.1, tabular: true);
  static final TextStyle body = _s(16, 400, 24, 0.1);
  static final TextStyle bodyStrong = _s(16, 600, 24, 0.1);
  static final TextStyle timeValue = _s(16, 600, 24, 0.1, tabular: true);
  static final TextStyle secondary = _s(14, 400, 20, 0.15, color: FmwColors.muted);
  static final TextStyle secondaryStrong = _s(14, 600, 20, 0.15);
  static final TextStyle label = _s(16, 600, 20, 0.1);
  static final TextStyle labelSmall = _s(14, 600, 18, 0.1);
  static final TextStyle caption = _s(12, 600, 16, 0.3, color: FmwColors.muted);
  static final TextStyle overline = _s(12, 700, 16, 0.8);
  static final TextStyle otp = _s(24, 700, 28, 0, tabular: true);
}
