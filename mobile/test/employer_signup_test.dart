import 'package:find_my_work/app/providers.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fakes.dart';

/// S1-13: the employer sign-up path, including the pin (BACKLOG step 6).
Future<FakeBackend> toEmployerForm(WidgetTester t) async {
  final fake = FakeBackend(me: testMe(next: NextStep.completeOnboarding, onboarded: false));
  await pumpApp(t, backend: fake);
  final f = find.byType(TextField);
  await t.enterText(f.at(0), '14');
  await t.enterText(f.at(1), '03');
  await t.enterText(f.at(2), '1990');
  await t.pump();
  await t.tap(find.text('Continue'));
  await t.pumpAndSettle();
  await t.tap(find.text('Yes, save it'));
  await t.pumpAndSettle();
  await t.tap(find.text("I'm hiring"));
  await t.pump();
  await t.tap(find.text('Continue'));
  await t.pumpAndSettle();
  return fake;
}

Future<void> fillEmployer(WidgetTester t, {String type = 'Hotel or restaurant'}) async {
  await t.enterText(find.byType(TextField).first, 'Hotel Anand');
  await t.enterText(find.byType(TextField).last, 'Main Road, Thirunakkara');
  await t.ensureVisible(find.text(type));
  await t.tap(find.text(type));
  await t.pump();
}

Future<void> setPin(WidgetTester t) async {
  await t.ensureVisible(find.text('Set the pin'));
  await t.tap(find.text('Set the pin'));
  await t.pumpAndSettle();
  await t.tap(find.text('Confirm location'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAnekFont);

  testWidgets('the form shows its fields, the review note and the reason while it is incomplete', (t) async {
    await toEmployerForm(t);
    expect(find.text('Your hiring details'), findsOneWidget);
    expect(find.text('Business or your name'), findsOneWidget);
    expect(find.text('What kind of employer are you?'), findsOneWidget);
    expect(find.text('Hotel or restaurant'), findsOneWidget);
    expect(find.text('Set the pin'), findsOneWidget);
    expect(find.text('Your first job is checked before workers see it. This usually takes a short while.'), findsOneWidget);
    expect(find.text('Fill in the name, kind, address and pin to continue.'), findsOneWidget);
  });

  testWidgets('the premises note and the household note follow the type', (t) async {
    await toEmployerForm(t);
    await t.ensureVisible(find.text('Shop'));
    await t.tap(find.text('Shop'));
    await t.pump();
    expect(find.text('Workers will see this address before they apply.'), findsOneWidget);
    expect(find.text('Each job can use its own place when you post.'), findsNothing);
    await t.ensureVisible(find.text('Caterer'));
    await t.tap(find.text('Caterer'));
    await t.pump();
    expect(find.text('Each job can use its own place when you post.'), findsOneWidget);
    await t.ensureVisible(find.text('Household'));
    await t.tap(find.text('Household'));
    await t.pump();
    expect(find.textContaining('Workers see only an approximate area'), findsOneWidget);
    expect(find.text('Workers see your first name and one letter of your last name.'), findsOneWidget);
  });

  testWidgets('S1-13 / S1-60: saving sends name, type, address and the pin and lands in Hiring', (t) async {
    final fake = await toEmployerForm(t);
    await fillEmployer(t);
    await setPin(t);
    expect(find.text('Pin set near Kottayam'), findsOneWidget);
    await t.ensureVisible(find.text('Continue'));
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    final sent = fake.lastOnboarding!;
    expect(sent.mode, AppMode.employer);
    expect(sent.businessName, 'Hotel Anand');
    expect(sent.displayName, 'Hotel Anand');
    expect(sent.businessType, EmployerType.restaurant);
    expect(sent.addressText, 'Main Road, Thirunakkara');
    expect(sent.point!.lat, closeTo(9.5916, 0.002));
    expect(sent.dateOfBirth, DateTime(1990, 3, 14));
    expect(find.text('Hiring'), findsOneWidget);
  });

  testWidgets('S1-61: a pin the server refuses shows the outside-Kottayam message on the pin row', (t) async {
    final fake = await toEmployerForm(t);
    fake.onboardingError = const ApiError(ApiErrorCode.outsidePilotArea);
    await fillEmployer(t);
    await setPin(t);
    await t.ensureVisible(find.text('Continue'));
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(find.text('This is outside Kottayam. Find My Work works in Kottayam for now.'), findsOneWidget);
    expect(find.text('Your hiring details'), findsOneWidget);
  });

  testWidgets('S1-14: a rejected business name shows a message that does not reveal the rule', (t) async {
    final fake = await toEmployerForm(t);
    fake.onboardingResult = WriteResult.textRejected;
    await fillEmployer(t);
    await setPin(t);
    await t.ensureVisible(find.text('Continue'));
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(find.text('This name cannot be used. Enter your own name.'), findsOneWidget);
  });

  testWidgets('S1-16: the profile screen keeps what was typed after a failed save', (t) async {
    final fake = await toEmployerForm(t);
    fake.onboardingError = const ApiError(ApiErrorCode.server);
    await fillEmployer(t);
    await setPin(t);
    await t.ensureVisible(find.text('Continue'));
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(find.text('Something went wrong on our side. Your details are still here. Try again.'), findsOneWidget);
    expect(find.text('Hotel Anand'), findsOneWidget);
    expect(find.text('Pin set near Kottayam'), findsOneWidget);
  });

  testWidgets('S1-16: starting over after a quit resumes at the date of birth with nothing half saved', (t) async {
    final fake = FakeBackend(me: testMe(next: NextStep.completeOnboarding, onboarded: false));
    final c = await pumpApp(t, backend: fake);
    expect(c.read(modeProvider), AppMode.seeker); // the default accent before a space exists
    expect(find.text('Your date of birth'), findsOneWidget);
    expect(fake.calls, isNot(contains('completeOnboarding')));
  });
}
