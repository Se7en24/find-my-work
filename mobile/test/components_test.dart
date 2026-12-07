import 'package:find_my_work/core/format.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/core/tokens.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:find_my_work/widgets/fmw_chip.dart';
import 'package:find_my_work/widgets/fmw_stepper.dart';
import 'package:find_my_work/widgets/job_card.dart';
import 'package:find_my_work/widgets/otp_field.dart';
import 'package:find_my_work/widgets/status_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fakes.dart';

/// Painted fill of the FmwButton: the first coloured DecoratedBox below it
/// (FmwInkWell adds a colourless foreground one for the press overlay).
Color? _fill(WidgetTester tester) {
  final boxes = tester.widgetList<DecoratedBox>(
    find.descendant(of: find.byType(FmwButton), matching: find.byType(DecoratedBox)),
  );
  return boxes.map((b) => (b.decoration as BoxDecoration).color).firstWhere((c) => c != null, orElse: () => null);
}

void main() {
  setUpAll(loadAnekFont);

  group('formatting', () {
    test('rupees use Indian grouping', () {
      expect(FmwFormat.number(800), '800');
      expect(FmwFormat.number(12500), '12,500');
      expect(FmwFormat.number(125000), '1,25,000');
    });
    test('time is 12-hour, no leading zero, non-breaking space', () {
      expect(FmwFormat.time(DateTime(2026, 11, 22, 16)), '4${FmwFormat.nbsp}PM');
      expect(FmwFormat.time(DateTime(2026, 11, 22, 9, 30)), '9:30${FmwFormat.nbsp}AM');
      expect(
        FmwFormat.range(DateTime(2026, 11, 22, 16), DateTime(2026, 11, 22, 22)),
        '4${FmwFormat.nbsp}PM - 10${FmwFormat.nbsp}PM',
      );
    });
  });

  group('buttons', () {
    testWidgets('primary is at least 56 dp tall, secondary 48, and tappable', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        harness(
          Column(
            children: [
              FmwButton(label: 'One', onPressed: () => taps++),
              FmwButton(label: 'Two', kind: FmwButtonKind.secondary, onPressed: () {}),
              FmwButton(label: 'Three', kind: FmwButtonKind.text, onPressed: () {}),
            ],
          ),
        ),
      );
      expect(tester.getSize(find.widgetWithText(FmwButton, 'One')).height, greaterThanOrEqualTo(56));
      expect(tester.getSize(find.widgetWithText(FmwButton, 'Two')).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(find.widgetWithText(FmwButton, 'Three')).height, greaterThanOrEqualTo(48));
      await tester.tap(find.text('One'));
      expect(taps, 1);
    });

    testWidgets('loading keeps the size and blocks taps; disabled exposes its reason', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        harness(
          Column(
            children: [
              FmwButton(label: 'Same', onPressed: () => taps++),
              FmwButton(label: 'Same', onPressed: () => taps++, loading: true),
              const FmwButton(label: 'Off', onPressed: null, disabledReason: 'Spots full'),
            ],
          ),
        ),
      );
      final sizes = tester.widgetList<FmwButton>(find.byType(FmwButton)).map((b) => tester.getSize(find.byWidget(b)));
      expect(sizes.first, sizes.elementAt(1));
      await tester.tap(find.byType(FmwButton).at(1), warnIfMissed: false);
      expect(taps, 0);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final data = tester.getSemantics(find.byType(FmwButton).at(2));
      expect(data.hint, 'Spots full');
      expect(data.flagsCollection.isEnabled.toString(), isNot('Tristate.isTrue'));
    });

    testWidgets('colourways: seeker graphite + lime label, employer blue + white label', (tester) async {
      for (final (mode, bg, fg) in [
        (AppMode.seeker, FmwColors.ink, FmwColors.lime),
        (AppMode.employer, FmwColors.blue, FmwColors.card),
      ]) {
        await tester.pumpWidget(
          harness(
            FmwButton(label: 'Go', onPressed: () {}),
            mode: mode,
          ),
        );
        await tester.pumpAndSettle(); // MaterialApp animates theme changes
        expect(_fill(tester), bg, reason: mode.name);
        final text = tester.widget<Text>(find.text('Go'));
        expect(text.style!.color, fg, reason: mode.name);
      }
    });

    testWidgets('serious button is graphite in employer mode with a white label', (tester) async {
      await tester.pumpWidget(
        harness(
          FmwButton(label: 'Yes', serious: true, onPressed: () {}),
          mode: AppMode.employer,
        ),
      );
      expect(_fill(tester), FmwColors.ink);
      expect(tester.widget<Text>(find.text('Yes')).style!.color, FmwColors.card);
    });
  });

  group('chips', () {
    testWidgets('hit area is at least 48 dp; selected chip shows a check', (tester) async {
      bool? last;
      await tester.pumpWidget(
        harness(
          Row(
            children: [
              FmwFilterChip(label: 'A', selected: false, onSelected: (v) => last = v),
              FmwFilterChip(label: 'B', selected: true, onSelected: (_) {}),
            ],
          ),
        ),
      );
      expect(tester.getSize(find.byType(FmwFilterChip).first).height, greaterThanOrEqualTo(48));
      expect(find.descendant(of: find.byType(FmwFilterChip).last, matching: find.byType(Icon)), findsOneWidget);
      await tester.tap(find.text('A'));
      expect(last, isTrue);
    });
  });

  group('status pills', () {
    testWidgets('every status has an icon and a word (not colour only)', (tester) async {
      await tester.pumpWidget(
        harness(
          Wrap(
            children: [for (final s in PillStatus.values) StatusPill(status: s, label: s.name)],
          ),
        ),
      );
      for (final s in PillStatus.values) {
        final pill = find.widgetWithText(StatusPill, s.name);
        expect(
          find.descendant(of: pill, matching: find.byType(Icon)),
          findsWidgets,
          reason: s.name,
        );
        expect(tester.getSize(pill).height, greaterThanOrEqualTo(28), reason: s.name);
      }
    });
  });

  group('job card', () {
    testWidgets('reads as one semantic summary with pay and time', (tester) async {
      final job = testFeedJob();
      await tester.pumpWidget(harness(JobCard(job: job, now: feedNow, onTap: () {})));
      final label = tester.getSemantics(find.byType(JobCard)).label;
      expect(label, contains('Workshop helper'));
      expect(label, contains('800 rupees per day'));
      // Start first, then end (the placeholders were once declared the wrong way round).
      expect(label.indexOf('4:30'), lessThan(label.indexOf('10:30')));
      expect(label, contains('Today'));
      expect(label, contains('2 spots left'));
    });

    testWidgets('pay is the largest text on the card', (tester) async {
      final job = testFeedJob();
      await tester.pumpWidget(harness(JobCard(job: job, now: feedNow)));
      final sizes = <double>[];
      for (final t in tester.widgetList<RichText>(
        find.descendant(of: find.byType(JobCard), matching: find.byType(RichText)),
      )) {
        t.text.visitChildren((s) {
          if (s is TextSpan && s.text != null && s.style?.fontSize != null && s.style?.fontFamily == 'Anek Latin') {
            sizes.add(s.style!.fontSize!);
          }
          return true;
        });
      }
      expect(sizes.reduce((a, b) => a > b ? a : b), 24, reason: 'payCard 24 sp is the largest');
    });
  });

  group('stepper', () {
    testWidgets('steps, respects min and cap', (tester) async {
      var value = 1;
      await tester.pumpWidget(
        harness(
          StatefulBuilder(
            builder: (context, set) {
              return FmwStepper(
                label: 'People',
                value: value,
                min: 1,
                canIncrease: value < 3,
                onChanged: (v) => set(() => value = v),
              );
            },
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('Fewer People'));
      await tester.pump();
      expect(value, 1);
      await tester.tap(find.bySemanticsLabel('More People'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('More People'));
      await tester.pump();
      expect(value, 3);
      await tester.tap(find.bySemanticsLabel('More People'));
      await tester.pump();
      expect(value, 3);
      expect(tester.getSize(find.bySemanticsLabel('More People')).width, greaterThanOrEqualTo(48));
    });
  });

  group('otp', () {
    testWidgets('six boxes act as one field and report completion', (tester) async {
      final handle = tester.ensureSemantics();
      String? done;
      await tester.pumpWidget(harness(OtpField(onCompleted: (v) => done = v)));
      await tester.tap(find.byType(OtpField));
      await tester.pump();
      await tester.enterText(find.byType(TextField), '123456');
      await tester.pump();
      expect(done, '123456');
      expect(find.text('1'), findsOneWidget);
      expect(find.text('6'), findsOneWidget);
      expect(find.bySemanticsLabel('6 digit code, 6 entered'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('boxes shrink on a narrow width instead of overflowing', (tester) async {
      await tester.pumpWidget(harness(const SizedBox(width: 300, child: OtpField())));
      expect(tester.takeException(), isNull);
    });
  });
}
