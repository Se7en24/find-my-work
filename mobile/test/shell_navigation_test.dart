import 'package:find_my_work/app/providers.dart';
import 'package:find_my_work/core/app_config.dart';
import 'package:find_my_work/core/icons.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadAnekFont);

  testWidgets('seeker shell shows 4 tabs and the feed header', (tester) async {
    await pumpApp(tester);
    expect(find.text('Work near you. Today.'), findsOneWidget);
    for (final label in ['Jobs', 'My Jobs', 'Alerts', 'Me']) {
      expect(find.bySemanticsLabel(RegExp('^$label')), findsWidgets, reason: label);
    }
    // 5 mock cards exist in the list (some below the fold are lazily built).
    expect(find.text('Workshop helper'), findsOneWidget);
    expect(find.text('Post'), findsNothing);
  });

  testWidgets('seeker tabs navigate: My Jobs, Alerts, Me, Jobs', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('My Jobs'));
    await tester.pumpAndSettle();
    expect(find.text('Confirmed'), findsOneWidget);

    await tester.tap(find.text('Alerts').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('You are confirmed for Workshop helper'), findsOneWidget);

    await tester.tap(find.text('Me'));
    await tester.pumpAndSettle();
    expect(find.text(AppConfig.appName), findsOneWidget);
    expect(find.text('Switch to hiring'), findsOneWidget);

    await tester.tap(find.text('Jobs'));
    await tester.pumpAndSettle();
    expect(find.text('Work near you. Today.'), findsOneWidget);
  });

  testWidgets('filter chip narrows the feed', (tester) async {
    await pumpApp(tester);
    expect(find.text('Evening delivery rider'), findsOneWidget);
    await tester.tap(find.text('Catering'));
    await tester.pumpAndSettle();
    expect(find.text('Wedding waiter'), findsOneWidget);
    expect(find.text('Evening delivery rider'), findsNothing);
  });

  testWidgets('mode switch from Me flips to employer shell with raised Post', (tester) async {
    final container = await pumpApp(tester);
    await tester.tap(find.text('Me'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Switch to hiring'));
    await tester.pumpAndSettle();

    expect(container.read(modeProvider), AppMode.employer);
    // Employer home is My Posts.
    expect(find.text('Wedding waiter'), findsWidgets);
    for (final label in ['My Posts', 'Post', 'Alerts', 'Me']) {
      expect(find.bySemanticsLabel(RegExp('^$label')), findsWidgets, reason: label);
    }
    expect(find.text('Hiring'), findsOneWidget); // mode pill

    // Tapping the raised Post button opens the Post form.
    await tester.tap(find.text('Post').last);
    await tester.pumpAndSettle();
    expect(find.text('Post a job'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Preview and post'),
      300,
      scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first,
    );
    expect(find.text('Preview and post'), findsOneWidget);
  });

  testWidgets('D19: top bar shows a plain mode label, tapping it does nothing', (tester) async {
    final container = await pumpApp(tester, mode: AppMode.employer);
    await tester.pumpAndSettle();

    expect(find.text('Hiring'), findsOneWidget);
    // No chevron and no switch sheet: the label is not a control.
    expect(find.byIcon(FmwIcons.chevronDown), findsNothing);
    await tester.tap(find.text('Hiring'));
    await tester.pumpAndSettle();
    expect(find.text('How do you want to use Find My Work?'), findsNothing);
    expect(container.read(modeProvider), AppMode.employer);
  });

  testWidgets('D19: the Me tab is the one place to switch back to seeker', (tester) async {
    final container = await pumpApp(tester, mode: AppMode.employer);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Me'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Switch to finding work'));
    await tester.pumpAndSettle();

    expect(container.read(modeProvider), AppMode.seeker);
    expect(find.text('Work near you. Today.'), findsOneWidget);
    expect(find.text('Finding work'), findsOneWidget);
  });

  testWidgets('accent follows mode only: theme extension swaps', (tester) async {
    final container = await pumpApp(tester);
    BuildContext ctx() => tester.element(find.byType(Scaffold).first);
    expect(Theme.of(ctx()).extension<FmwMode>()!.mode, AppMode.seeker);
    container.read(modeProvider.notifier).set(AppMode.employer);
    await tester.pumpAndSettle();
    expect(Theme.of(ctx()).extension<FmwMode>()!.mode, AppMode.employer);
  });

  testWidgets('employer Post form: stepper cap shows its reason on screen', (tester) async {
    await pumpApp(tester, mode: AppMode.employer);
    await tester.tap(find.text('Post').last);
    await tester.pumpAndSettle();
    final more = find.bySemanticsLabel('More Workers needed');
    await tester.ensureVisible(more);
    await tester.tap(more);
    await tester.pumpAndSettle();
    await tester.tap(more);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('More Workers needed'));
    await tester.pumpAndSettle();
    expect(find.textContaining('You have reached the limit of 5 people'), findsOneWidget);
  });

  testWidgets('debug gallery is reachable from Me', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Me'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Component gallery (debug)'));
    // The gallery has a looping skeleton pulse, so pumpAndSettle never settles.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Component gallery'), findsOneWidget);
    expect(find.text('Buttons'), findsOneWidget);
  });
}
