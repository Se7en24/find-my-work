import 'package:find_my_work/app/providers.dart';
import 'package:find_my_work/core/icons.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fakes.dart';

Future<void> openMe(WidgetTester t) async {
  await t.tap(find.text('Me'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAnekFont);

  group('S1-30 the Me tab', () {
    testWidgets('shows the profile summary on real data and the one switch button', (t) async {
      await pumpApp(t, backend: FakeBackend(me: testMe()));
      await openMe(t);
      expect(find.text(testName), findsOneWidget);
      expect(find.text('You are finding work'), findsOneWidget);
      expect(find.text('Area: Kottayam'), findsOneWidget);
      expect(find.text('Skills: Delivery'), findsOneWidget);
      expect(find.text('Up to 10 km'), findsOneWidget);
      expect(find.text('Switch to hiring'), findsOneWidget);
      expect(find.text('Hiring side'), findsOneWidget);
      expect(find.text('Set up and ready.'), findsOneWidget);
    });

    testWidgets('an employer sees the business and the switch back', (t) async {
      await pumpApp(t, backend: FakeBackend(me: testMe(mode: AppMode.employer)));
      await openMe(t);
      expect(find.text('You are hiring'), findsOneWidget);
      expect(find.text('Hotel Anand, Hotel or restaurant'), findsOneWidget);
      expect(find.text('Switch to finding work'), findsOneWidget);
    });

    testWidgets('there is no other switch control: only the Me tab has a switch label', (t) async {
      await pumpApp(t, backend: FakeBackend(me: testMe()));
      expect(find.textContaining('Switch to'), findsNothing);
      expect(find.byIcon(FmwIcons.swap), findsNothing);
      expect(find.byIcon(FmwIcons.chevronDown), findsNothing);
    });
  });

  group('S1-31 instant switch', () {
    testWidgets('changes the space at once, stores the last space, and switches back the same way', (t) async {
      final fake = FakeBackend(me: testMe());
      final c = await pumpApp(t, backend: fake);
      await openMe(t);
      await t.tap(find.text('Switch to hiring'));
      await t.pump();
      // no setup screen, no waiting: the space is already Hiring
      expect(c.read(modeProvider), AppMode.employer);
      await t.pumpAndSettle();
      expect(find.text('Hiring'), findsWidgets);
      expect(find.text('You are now hiring.'), findsOneWidget);
      expect(fake.calls, contains('setActiveMode:employer'));

      await openMe(t);
      await t.tap(find.text('Switch to finding work'));
      await t.pumpAndSettle();
      expect(c.read(modeProvider), AppMode.seeker);
      expect(fake.calls, contains('setActiveMode:seeker'));
      expect(find.text('Work near you. Today.'), findsOneWidget);
    });

    testWidgets('the switch works even when the server cannot be reached', (t) async {
      final fake = FakeBackend(me: testMe())..setModeError = const ApiError(ApiErrorCode.network);
      final c = await pumpApp(t, backend: fake);
      await openMe(t);
      await t.tap(find.text('Switch to hiring'));
      await t.pumpAndSettle();
      expect(c.read(modeProvider), AppMode.employer);
      // the quiet retries use timers; let them run out
      await t.pump(const Duration(seconds: 30));
    });
  });

  group('S1-32 / S1-33 / S1-39 first switch needs the one-time setup', () {
    FakeBackend seekerOnly() => FakeBackend(me: testMe(both: false));

    testWidgets('S1-39: a seeker who never switches sees nothing of Hiring except the setup button', (t) async {
      await pumpApp(t, backend: seekerOnly());
      expect(find.text('Hiring'), findsNothing);
      await openMe(t);
      expect(find.text('Set up hiring'), findsOneWidget);
      expect(find.text('Not set up yet. Set up takes about a minute.'), findsOneWidget);
      expect(find.text('Switch to hiring'), findsNothing);
    });

    testWidgets('S1-32: the setup asks for the business details only, never date of birth, phone or code', (t) async {
      await pumpApp(t, backend: seekerOnly());
      await openMe(t);
      await t.tap(find.text('Set up hiring'));
      await t.pumpAndSettle();
      expect(find.text('This takes about a minute. Your number and age are already saved.'), findsOneWidget);
      await t.tap(find.text('Start setup'));
      await t.pumpAndSettle();
      expect(find.text('Set up hiring'), findsOneWidget);
      expect(find.text('Your number and age are already saved.'), findsOneWidget);
      expect(find.text('Business or your name'), findsOneWidget);
      expect(find.text('Address'), findsOneWidget);
      expect(find.text('Your date of birth'), findsNothing);
      expect(find.text('Mobile number'), findsNothing);
      expect(find.text('Save and switch'), findsOneWidget);
    });

    testWidgets('S1-33: "Not now" changes nothing', (t) async {
      final fake = seekerOnly();
      await pumpApp(t, backend: fake);
      await openMe(t);
      await t.tap(find.text('Set up hiring'));
      await t.pumpAndSettle();
      await t.tap(find.text('Not now'));
      await t.pumpAndSettle();
      expect(find.text('Set up hiring'), findsOneWidget);
      expect(fake.calls, isNot(contains('setupSpace')));
    });

    testWidgets('S1-33: backing out of the setup asks first and leaves no profile', (t) async {
      final fake = seekerOnly();
      final c = await pumpApp(t, backend: fake);
      await openMe(t);
      await t.tap(find.text('Set up hiring'));
      await t.pumpAndSettle();
      await t.tap(find.text('Start setup'));
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel('Back'));
      await t.pumpAndSettle();
      expect(find.text('Leave setup?'), findsOneWidget);
      expect(find.text('What you typed will not be saved.'), findsOneWidget);
      await t.tap(find.text('Leave'));
      await t.pumpAndSettle();
      expect(c.read(modeProvider), AppMode.seeker);
      expect(find.text('Set up hiring'), findsOneWidget); // the button still triggers the setup next time
      expect(fake.calls, isNot(contains('setupSpace')));
    });

    testWidgets('S1-32 / S1-33 / S1-38: saving creates the profile and lands in Hiring', (t) async {
      final fake = seekerOnly();
      final c = await pumpApp(t, backend: fake);
      await openMe(t);
      await t.tap(find.text('Set up hiring'));
      await t.pumpAndSettle();
      await t.tap(find.text('Start setup'));
      await t.pumpAndSettle();

      await t.enterText(find.byType(TextField).first, 'Hotel Anand');
      await t.enterText(find.byType(TextField).last, 'Main Road, Thirunakkara');
      await t.ensureVisible(find.text('Hotel or restaurant'));
      await t.tap(find.text('Hotel or restaurant'));
      await t.pump();
      expect(find.text('Fill in the name, kind, address and pin to continue.'), findsOneWidget);
      await t.ensureVisible(find.text('Set the pin'));
      await t.tap(find.text('Set the pin'));
      await t.pumpAndSettle();
      await t.tap(find.text('Confirm location'));
      await t.pumpAndSettle();
      expect(find.text('Pin set near Kottayam'), findsOneWidget);
      await t.ensureVisible(find.text('Save and switch'));
      await t.tap(find.text('Save and switch'));
      await t.pumpAndSettle();

      final sent = fake.lastSetup!;
      expect(sent.mode, AppMode.employer);
      expect(sent.businessName, 'Hotel Anand');
      expect(sent.businessType, EmployerType.restaurant);
      expect(sent.addressText, 'Main Road, Thirunakkara');
      expect(sent.point, isNotNull);
      expect(c.read(modeProvider), AppMode.employer);
      expect(find.text('Saved. You are now hiring.'), findsOneWidget);
      // the other space is unchanged
      await openMe(t);
      expect(find.text('Switch to finding work'), findsOneWidget);
    });

    testWidgets('a hiring user can set up finding work: skills are required there', (t) async {
      final fake = FakeBackend(me: testMe(mode: AppMode.employer, both: false));
      final c = await pumpApp(t, backend: fake);
      await openMe(t);
      await t.tap(find.text('Set up finding work'));
      await t.pumpAndSettle();
      await t.tap(find.text('Start setup'));
      await t.pumpAndSettle();
      expect(find.text('Your name'), findsNothing); // the name is on the account already
      await t.tap(find.text('Choose your area'));
      await t.pumpAndSettle();
      await t.tap(find.text('Changanassery'));
      await t.pump();
      await t.tap(find.text('Save area'));
      await t.pumpAndSettle();
      expect(find.text('Choose your area and pick a skill to continue.'), findsOneWidget);
      await t.ensureVisible(find.text('Cleaning'));
      await t.tap(find.text('Cleaning'));
      await t.pump();
      await t.ensureVisible(find.text('Save and switch'));
      await t.tap(find.text('Save and switch'));
      await t.pumpAndSettle();
      expect(fake.lastSetup!.skills, ['cleaning']);
      expect(fake.lastSetup!.radiusKm, 10);
      expect(fake.lastSetup!.areaId, 2);
      expect(c.read(modeProvider), AppMode.seeker);
      expect(find.text('Saved. You are now finding work.'), findsOneWidget);
    });

    testWidgets('a failed save keeps the user on the form and in the old space', (t) async {
      final fake = seekerOnly()..setupError = const ApiError(ApiErrorCode.server);
      final c = await pumpApp(t, backend: fake);
      await openMe(t);
      await t.tap(find.text('Set up hiring'));
      await t.pumpAndSettle();
      await t.tap(find.text('Start setup'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).first, 'Hotel Anand');
      await t.enterText(find.byType(TextField).last, 'Main Road, Thirunakkara');
      await t.ensureVisible(find.text('Shop'));
      await t.tap(find.text('Shop'));
      await t.ensureVisible(find.text('Set the pin'));
      await t.tap(find.text('Set the pin'));
      await t.pumpAndSettle();
      await t.tap(find.text('Confirm location'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Save and switch'));
      await t.tap(find.text('Save and switch'));
      await t.pumpAndSettle();
      expect(find.text('Something went wrong on our side. Your details are still here. Try again.'), findsOneWidget);
      expect(c.read(modeProvider), AppMode.seeker);
      expect(find.text('Hotel Anand'), findsOneWidget);
    });
  });

  group('S1-40 / S1-41 the top bar label', () {
    testWidgets('it is plain text: no tap action, no button role, no chevron', (t) async {
      final c = await pumpApp(t, backend: FakeBackend(me: testMe()));
      final handle = t.ensureSemantics();
      final label = find.text('Finding work');
      expect(label, findsOneWidget);
      // not inside anything tappable
      expect(find.ancestor(of: label, matching: find.byType(InkWell)), findsNothing);
      expect(find.ancestor(of: label, matching: find.byType(GestureDetector)), findsNothing);
      // read as text: "Current side: Finding work", not as a button
      final node = t.getSemantics(find.bySemanticsLabel('Current side: Finding work'));
      expect(node, isNot(isSemantics(isButton: true)));
      expect(node, isNot(isSemantics(hasTapAction: true)));
      await t.tap(label);
      await t.pumpAndSettle();
      expect(c.read(modeProvider), AppMode.seeker);
      expect(find.byIcon(FmwIcons.chevronDown), findsNothing);
      handle.dispose();
    });

    testWidgets('the Hiring label is plain too', (t) async {
      final c = await pumpApp(t, backend: FakeBackend(me: testMe(mode: AppMode.employer)));
      final label = find.text('Hiring');
      expect(find.ancestor(of: label, matching: find.byType(InkWell)), findsNothing);
      await t.tap(label);
      await t.pumpAndSettle();
      expect(c.read(modeProvider), AppMode.employer);
    });

    for (final scale in [1.3, 2.0]) {
      testWidgets('the label does not truncate or overlap at ${scale}x', (t) async {
        await pumpApp(t, backend: FakeBackend(me: testMe()), textScale: scale);
        expect(t.takeException(), isNull);
        final label = find.text('Finding work');
        expect(label, findsOneWidget);
        final text = t.widget<Text>(label);
        expect(text.overflow, isNull);
        expect(text.maxLines, isNull);
      });
    }
  });
}
