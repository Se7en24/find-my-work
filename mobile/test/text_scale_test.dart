import 'package:find_my_work/core/mode.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Layouts must survive the 2.0 text scale (design system 2.2): no RenderFlex
/// overflow, no exception, on a 360 dp wide phone.
void main() {
  setUpAll(loadAnekFont);

  for (final scale in [1.3, 2.0]) {
    for (final mode in AppMode.values) {
      testWidgets('every tab of ${mode.name} mode lays out at ${scale}x text without overflow', (tester) async {
        await pumpApp(tester, textScale: scale, mode: mode);
        final tabs = mode == AppMode.seeker
            ? ['Jobs', 'My Jobs', 'Alerts', 'Me']
            : ['My Posts', 'Post', 'Alerts', 'Me'];
        for (final tab in tabs) {
          // Navigate by semantics label (bar labels can wrap at 2.0).
          await tester.tap(find.bySemanticsLabel(RegExp('^$tab')).last, warnIfMissed: false);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$tab at ${scale}x');
          // Scroll the main list to the end to lay out lazily built rows.
          final list = find.byType(Scrollable);
          if (list.evaluate().isNotEmpty) {
            await tester.drag(list.first, const Offset(0, -3000));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: '$tab scrolled at ${scale}x');
          }
        }
      });
    }
  }

  testWidgets('component gallery lays out at 2.0x text without overflow', (tester) async {
    await pumpApp(tester, textScale: 2.0);
    await tester.tap(find.bySemanticsLabel(RegExp('^Me')).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Component gallery (debug)'));
    // Looping skeleton pulse: pumpAndSettle would never settle here.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    final list = find.byType(Scrollable).first;
    for (var i = 0; i < 40; i++) {
      await tester.drag(list, const Offset(0, -700));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'gallery scroll step $i');
    }
  });

  testWidgets('system scale above 2.0 is clamped to 2.0', (tester) async {
    await pumpApp(tester, textScale: 3.0);
    final ctx = tester.element(find.byType(Scaffold).first);
    expect(MediaQuery.textScalerOf(ctx).scale(10), 20);
  });
}
