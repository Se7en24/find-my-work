import 'dart:io';

import 'package:find_my_work/core/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Verifies the bundled Anek Latin VARIABLE font is usable as the design
/// system expects: the wght axis changes the rendering (so 400/600/700 are
/// real weights, not the default 500), and tabular figures (tnum) give every
/// digit the same advance.
void main() {
  setUpAll(() async {
    final bytes = File('assets/fonts/AnekLatin-Variable.ttf').readAsBytesSync();
    final loader = FontLoader('Anek Latin')..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  });

  double width(String text, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    return tp.width;
  }

  test('wght axis changes glyph widths (400 < 600 < 700)', () {
    const sample = 'Work near you today';
    final w400 = width(sample, FmwType.body);
    final w600 = width(
      sample,
      FmwType.body.copyWith(fontWeight: FontWeight.w600, fontVariations: [const FontVariation('wght', 600)]),
    );
    final w700 = width(
      sample,
      FmwType.body.copyWith(fontWeight: FontWeight.w700, fontVariations: [const FontVariation('wght', 700)]),
    );
    expect(w600, greaterThan(w400));
    expect(w700, greaterThan(w600));
  });

  test('tabular figures give all digits the same width; proportional do not', () {
    final base = FmwType.body.copyWith(fontSize: 32);
    final tab = base.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final tabWidths = [for (final d in '0123456789'.split('')) width(d, tab)];
    expect(tabWidths.toSet().length, 1, reason: 'tnum digits: $tabWidths');
    final propWidths = [for (final d in '0123456789'.split('')) width(d, base)];
    expect(propWidths.toSet().length, greaterThan(1), reason: 'without tnum digits should differ');
  });

  test('pay, time and OTP styles carry tabular figures', () {
    for (final s in [FmwType.displayPay, FmwType.payCard, FmwType.timeValue, FmwType.otp]) {
      expect(s.fontFeatures, contains(const FontFeature.tabularFigures()));
    }
  });
}
