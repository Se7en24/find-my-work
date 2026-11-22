import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:find_my_work/core/tokens.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// docs/design_tokens.json is the source of truth. These tests fail if the
/// hand-mapped Dart tokens drift from it, and if the main text and background
/// pairs stop meeting the contrast ratios stated in docs/DESIGN_SYSTEM.md 1.4.
void main() {
  final json = jsonDecode(File('../docs/design_tokens.json').readAsStringSync()) as Map<String, dynamic>;
  final colors = (json['colors'] as Map<String, dynamic>)['light'] as Map<String, dynamic>;

  Color hex(String name) {
    final v = (colors[name] as Map<String, dynamic>)['value'] as String;
    return Color(0xFF000000 | int.parse(v.substring(1), radix: 16));
  }

  double lin(double c) => c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  double lum(Color c) => 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
  double ratio(Color a, Color b) {
    final la = lum(a), lb = lum(b);
    final hi = math.max(la, lb), lo = math.min(la, lb);
    return (hi + 0.05) / (lo + 0.05);
  }

  group('Dart tokens match design_tokens.json', () {
    final dart = <String, Color>{
      'ink': FmwColors.ink,
      'ink2': FmwColors.ink2,
      'muted': FmwColors.muted,
      'paper': FmwColors.paper,
      'card': FmwColors.card,
      'sage': FmwColors.sage,
      'sagePressed': FmwColors.sagePressed,
      'hairline': FmwColors.hairline,
      'edge': FmwColors.edge,
      'lime': FmwColors.lime,
      'limePressed': FmwColors.limePressed,
      'limeTint': FmwColors.limeTint,
      'limeDeep': FmwColors.limeDeep,
      'blue': FmwColors.blue,
      'bluePressed': FmwColors.bluePressed,
      'blueTint': FmwColors.blueTint,
      'blueDeep': FmwColors.blueDeep,
      'inkPressed': FmwColors.inkPressed,
      'success': FmwColors.success,
      'successTint': FmwColors.successTint,
      'warning': FmwColors.warning,
      'warningTint': FmwColors.warningTint,
      'danger': FmwColors.danger,
      'dangerTint': FmwColors.dangerTint,
      'info': FmwColors.info,
      'infoTint': FmwColors.infoTint,
      'disabledBg': FmwColors.disabledBg,
      'disabledFg': FmwColors.disabledFg,
      'focusRing': FmwColors.focusRing,
      'focusGap': FmwColors.focusGap,
      'skeleton': FmwColors.skeleton,
      'starFilled': FmwColors.starFilled,
      'starEmpty': FmwColors.starEmpty,
    };
    for (final e in dart.entries) {
      test(e.key, () => expect(e.value, hex(e.key)));
    }

    test('alpha overlays match', () {
      Color withOpacity(String name) {
        final m = colors[name] as Map<String, dynamic>;
        final base = hex(name);
        return base.withValues(alpha: (m['opacity'] as num).toDouble());
      }

      expect(FmwColors.scrim.toARGB32(), withOpacity('scrim').toARGB32());
      expect(FmwColors.pressOverlayOnLight.toARGB32(), withOpacity('pressOverlayOnLight').toARGB32());
      expect(FmwColors.pressOverlayOnInk.toARGB32(), withOpacity('pressOverlayOnInk').toARGB32());
    });

    test('spacing, radii and key sizes match', () {
      final sp = json['spacing'] as Map<String, dynamic>;
      expect(FmwSpacing.s2, sp['2']);
      expect(FmwSpacing.s4, sp['4']);
      expect(FmwSpacing.s6, sp['6']);
      final r = json['radii'] as Map<String, dynamic>;
      expect(FmwRadii.md, r['md']);
      expect(FmwRadii.sheetTop, r['sheetTop']);
      expect(FmwRadii.ticketNotch, r['ticketNotch']);
      final s = json['sizes'] as Map<String, dynamic>;
      expect(FmwSizes.tapTarget, s['tapTarget']);
      expect(FmwSizes.buttonPrimary, s['buttonPrimary']);
      expect(FmwSizes.input, s['inputHeight']);
      expect(FmwSizes.postButton, s['postButton']);
    });
  });

  group('contrast of main text and background pairs (DESIGN_SYSTEM.md 1.4)', () {
    // fg, bg, minimum ratio. Mins are the documented value rounded down
    // (0.01) so rounding in the doc does not make the test flaky.
    final pairs = <(String, String, double)>[
      ('ink', 'paper', 15.37),
      ('ink', 'card', 16.55),
      ('ink', 'sage', 14.30),
      ('ink', 'lime', 12.81),
      ('ink', 'limePressed', 10.42),
      ('ink', 'limeTint', 14.53),
      ('ink', 'blueTint', 13.83),
      ('ink', 'warningTint', 14.06),
      ('ink', 'dangerTint', 13.62),
      ('ink2', 'paper', 9.02),
      ('ink2', 'card', 9.71),
      ('muted', 'paper', 5.91),
      ('muted', 'card', 6.37),
      ('muted', 'sage', 5.50),
      ('muted', 'limeTint', 5.59),
      ('lime', 'ink', 12.81),
      ('lime', 'inkPressed', 9.59),
      ('card', 'ink', 16.55),
      ('paper', 'ink', 15.37),
      ('limeDeep', 'limeTint', 7.44),
      ('limeDeep', 'paper', 7.88),
      ('limeDeep', 'card', 8.48),
      ('limeDeep', 'sage', 7.33),
      ('card', 'blue', 6.03),
      ('card', 'bluePressed', 7.97),
      ('blue', 'paper', 5.60),
      ('blue', 'card', 6.03),
      ('blueDeep', 'blueTint', 7.12),
      ('success', 'card', 6.53),
      ('success', 'successTint', 5.53),
      ('warning', 'card', 6.79),
      ('warning', 'warningTint', 5.77),
      ('danger', 'card', 6.53),
      ('danger', 'dangerTint', 5.37),
      ('card', 'danger', 6.53),
      ('info', 'card', 9.66),
      ('info', 'infoTint', 8.19),
    ];
    for (final (fg, bg, min) in pairs) {
      test('$fg on $bg >= $min', () {
        expect(ratio(hex(fg), hex(bg)), greaterThanOrEqualTo(min));
      });
    }

    test('every text pair meets at least AA (4.5)', () {
      for (final (fg, bg, _) in pairs) {
        expect(ratio(hex(fg), hex(bg)), greaterThanOrEqualTo(4.5), reason: '$fg on $bg');
      }
    });

    test('primary text (pay, time, button labels) meets 7:1 except the documented blue label', () {
      const aaa = [
        ('ink', 'paper'),
        ('ink', 'card'),
        ('lime', 'ink'),
        ('lime', 'inkPressed'),
        ('card', 'ink'),
        ('ink', 'lime'),
        ('ink2', 'paper'),
      ];
      for (final (fg, bg) in aaa) {
        expect(ratio(hex(fg), hex(bg)), greaterThanOrEqualTo(7.0), reason: '$fg on $bg');
      }
      // The documented exception (6.04, AA): white label on employer blue.
      expect(ratio(hex('card'), hex('blue')), inInclusiveRange(4.5, 7.0));
    });

    test('control boundaries meet 3:1', () {
      for (final bg in ['paper', 'card']) {
        expect(ratio(hex('edge'), hex(bg)), greaterThanOrEqualTo(3.0), reason: 'edge on $bg');
      }
      expect(ratio(hex('edge'), hex('sage')), greaterThanOrEqualTo(3.0));
      expect(ratio(hex('focusRing'), hex('paper')), greaterThanOrEqualTo(3.0));
      expect(ratio(hex('limeDeep'), hex('limeTint')), greaterThanOrEqualTo(3.0));
    });

    test('documented known fails still fail (so nobody uses them)', () {
      expect(ratio(hex('lime'), hex('paper')), lessThan(1.3));
      expect(ratio(hex('lime'), hex('card')), lessThan(1.4));
      expect(ratio(hex('hairline'), hex('paper')), lessThan(1.4));
      expect(ratio(hex('blue'), hex('ink')), lessThan(3.0));
    });
  });

  test('typography scale in JSON uses only weights 400, 600, 700 and sizes >= 12', () {
    final scale = ((json['typography'] as Map<String, dynamic>)['scale']) as Map<String, dynamic>;
    for (final e in scale.entries) {
      final m = e.value as Map<String, dynamic>;
      expect([400, 600, 700], contains(m['weight']), reason: e.key);
      expect(m['size'] as num, greaterThanOrEqualTo(12), reason: e.key);
    }
  });
}
