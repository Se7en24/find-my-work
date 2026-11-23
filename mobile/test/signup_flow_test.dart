import 'package:find_my_work/app/providers.dart';
import 'package:find_my_work/core/app_config.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fakes.dart';

/// Widget tests of the sign-up path (BACKLOG S1-01 to S1-17) on a fake backend.
FakeBackend newUser() => FakeBackend(me: null, signedIn: false);

Future<void> typePhone(WidgetTester t, String digits) async {
  await t.enterText(find.byType(TextField), digits);
  await t.pump();
}

Future<void> typeCode(WidgetTester t, String code) async {
  await t.enterText(find.byType(TextField), code);
  await t.pump();
}

/// Welcome -> phone -> code, ending after the code was accepted.
Future<void> signInWithCode(WidgetTester t, {String phone = testPhone10}) async {
  await t.tap(find.text('Continue with mobile number'));
  await t.pumpAndSettle();
  await typePhone(t, phone);
  await t.tap(find.text('Get code'));
  await t.pumpAndSettle();
  await typeCode(t, '123456');
  await t.pump(const Duration(milliseconds: 600));
  await t.pumpAndSettle();
}

Future<void> typeDob(WidgetTester t, String d, String m, String y) async {
  final fields = find.byType(TextField);
  await t.enterText(fields.at(0), d);
  await t.enterText(fields.at(1), m);
  await t.enterText(fields.at(2), y);
  await t.pump();
}

Future<void> agreeToTerms(WidgetTester t) async {
  await t.tap(find.text('I accept the Terms of use.'));
  await t.tap(find.text('I agree to the Privacy notice.'));
  await t.pump();
  await t.tap(find.text('Agree and continue'));
  await t.pumpAndSettle();
}

/// Types a valid adult date and confirms it.
Future<void> giveAdultDob(WidgetTester t) async {
  await typeDob(t, '14', '03', '1990');
  await t.tap(find.text('Continue'));
  await t.pumpAndSettle();
  await t.tap(find.text('Yes, save it'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAnekFont);

  testWidgets('S1-01: signed out opens the welcome screen with the app name and one primary button', (t) async {
    await pumpApp(t, backend: newUser());
    expect(find.text(AppConfig.appName), findsWidgets);
    expect(find.text('Continue with mobile number'), findsOneWidget);
    expect(find.text('For people 18 and older.'), findsOneWidget);
  });

  group('S1-02 phone validation', () {
    testWidgets('fewer than 10 digits keeps Get code off and shows the helper', (t) async {
      await pumpApp(t, backend: newUser());
      await t.tap(find.text('Continue with mobile number'));
      await t.pumpAndSettle();
      await typePhone(t, '98765');
      expect(find.text('10 digits'), findsOneWidget);
      await t.tap(find.text('Get code'), warnIfMissed: false);
      await t.pump();
      expect(find.text('Enter the 6-digit code'), findsNothing);
    });

    testWidgets('first digit 0 to 5 shows the error at once', (t) async {
      await pumpApp(t, backend: newUser());
      await t.tap(find.text('Continue with mobile number'));
      await t.pumpAndSettle();
      await typePhone(t, '5');
      expect(find.text('Mobile numbers start with 6, 7, 8 or 9.'), findsOneWidget);
    });

    testWidgets('letters are not accepted and a pasted +91 number is normalised', (t) async {
      await pumpApp(t, backend: newUser());
      await t.tap(find.text('Continue with mobile number'));
      await t.pumpAndSettle();
      await typePhone(t, 'abc');
      expect(find.text('abc'), findsNothing);
      await typePhone(t, '+91 98765 43210');
      expect(find.text('9876543210'), findsOneWidget);
    });

    testWidgets('more than 10 digits is not cut silently', (t) async {
      await pumpApp(t, backend: newUser());
      await t.tap(find.text('Continue with mobile number'));
      await t.pumpAndSettle();
      await typePhone(t, '98765432101');
      expect(find.text('That is more than 10 digits. Check the number.'), findsOneWidget);
    });
  });

  testWidgets('S1-03 / S1-16: code accepted signs in and the next screen is consent, then date of birth', (t) async {
    final fake = newUser();
    await pumpApp(t, backend: fake);
    await signInWithCode(t);
    expect(fake.lastPhone, '+919876543210');
    expect(find.text('Before you start'), findsOneWidget);
    await agreeToTerms(t);
    expect(fake.calls, contains('acceptTerms'));
    expect(find.text('Your date of birth'), findsOneWidget);
  });

  group('S1-09 / S1-10 consent', () {
    testWidgets('Continue stays off until both boxes are ticked; the reason is on screen', (t) async {
      await pumpApp(t, backend: newUser());
      await signInWithCode(t);
      expect(find.text('Tick both boxes to continue.'), findsOneWidget);
      await t.tap(find.text('I accept the Terms of use.'));
      await t.pump();
      await t.tap(find.text('Agree and continue'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(find.text('Before you start'), findsOneWidget);
    });

    testWidgets('the version is shown and the text opens in the app', (t) async {
      await pumpApp(t, backend: newUser());
      await signInWithCode(t);
      expect(find.text('Version 0.1'), findsNWidgets(2));
      await t.tap(find.text('Read the Terms of use'));
      await t.pumpAndSettle();
      expect(find.text('Terms of use'), findsOneWidget);
      expect(find.textContaining('We are not the employer.'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Back'));
      await t.pumpAndSettle();
      expect(find.text('Before you start'), findsOneWidget);
    });

    testWidgets('Not now shows the declined state with a way back', (t) async {
      await pumpApp(t, backend: newUser());
      await signInWithCode(t);
      await t.tap(find.text('Not now'));
      await t.pumpAndSettle();
      expect(find.text('You need to agree to use the app'), findsOneWidget);
      await t.tap(find.text('Go back and read'));
      await t.pumpAndSettle();
      expect(find.text('Before you start'), findsOneWidget);
    });
  });

  group('S1-07 / S1-08 date of birth', () {
    Future<FakeBackend> toDob(WidgetTester t) async {
      final fake = newUser();
      await pumpApp(t, backend: fake);
      await signInWithCode(t);
      await agreeToTerms(t);
      return fake;
    }

    testWidgets('validation messages', (t) async {
      await toDob(t);
      await typeDob(t, '31', '02', '1990');
      await t.tap(find.text('Continue'));
      await t.pump();
      expect(find.text('That date does not exist. Check the day and month.'), findsOneWidget);
      await typeDob(t, '14', '03', '2090');
      await t.tap(find.text('Continue'));
      await t.pump();
      expect(find.text('That date has not happened yet. Check the year.'), findsOneWidget);
      await typeDob(t, '14', '03', '1800');
      await t.tap(find.text('Continue'));
      await t.pump();
      expect(find.text('Check the year.'), findsOneWidget);
    });

    testWidgets('digits typed or pasted too fast flow on into the next boxes', (t) async {
      await toDob(t);
      await t.enterText(find.byType(TextField).at(0), '14031990');
      await t.pump();
      expect(find.text('14'), findsOneWidget);
      expect(find.text('03'), findsOneWidget);
      expect(find.text('1990'), findsOneWidget);
    });

    testWidgets('the why-we-ask note is always on screen', (t) async {
      await toDob(t);
      expect(find.text('Why we ask'), findsOneWidget);
      expect(find.textContaining('You cannot change it later.'), findsOneWidget);
    });

    testWidgets('an adult date is confirmed with the month spelled out, then role cards open', (t) async {
      await toDob(t);
      await typeDob(t, '14', '03', '1990');
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      expect(find.text('Is this right?'), findsOneWidget);
      expect(find.text('14 March 1990'), findsOneWidget);
      // "Change it" closes the sheet and keeps the boxes
      await t.tap(find.text('Change it'));
      await t.pumpAndSettle();
      expect(find.text('Is this right?'), findsNothing);
      expect(find.text('1990'), findsOneWidget);
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      await t.tap(find.text('Yes, save it'));
      await t.pumpAndSettle();
      expect(find.text('What do you want to do first?'), findsOneWidget);
    });

    testWidgets('an under 18 date records the refusal on the server and shows the under 18 screen', (t) async {
      final fake = await toDob(t);
      fake.onboardingResult = WriteResult.ageNotEligible;
      final year = (testNow.year - 15).toString();
      await typeDob(t, '01', '01', year);
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      await t.tap(find.text('Yes, save it'));
      await t.pumpAndSettle();
      expect(find.text('You must be 18 or older'), findsOneWidget);
      expect(fake.calls, contains('completeOnboarding'));
      expect(fake.lastOnboarding?.displayName, '');
      expect(find.text('Log out'), findsOneWidget);
    });
  });

  group('S1-11 role cards', () {
    Future<void> toRole(WidgetTester t, FakeBackend fake) async {
      await pumpApp(t, backend: fake);
      await signInWithCode(t);
      await agreeToTerms(t);
      await giveAdultDob(t);
    }

    testWidgets('neither card is selected, Continue is off, and the reason is shown', (t) async {
      await toRole(t, newUser());
      expect(find.text('I want work'), findsOneWidget);
      expect(find.text("I'm hiring"), findsOneWidget);
      expect(find.text('Pick one to continue.'), findsOneWidget);
      await t.tap(find.text('Continue'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(find.text('What do you want to do first?'), findsOneWidget);
    });

    testWidgets('the cards are a single choice group with selected state', (t) async {
      await toRole(t, newUser());
      await t.tap(find.text('I want work'));
      await t.pump();
      final handle = t.ensureSemantics();
      expect(t.getSemantics(find.bySemanticsLabel('I want work, Find jobs near me')),
          isSemantics(isSelected: true, hasSelectedState: true, isInMutuallyExclusiveGroup: true, isButton: true));
      expect(t.getSemantics(find.bySemanticsLabel("I'm hiring, Post a job, free")),
          isSemantics(isSelected: false, hasSelectedState: true, isInMutuallyExclusiveGroup: true));
      handle.dispose();
      expect(find.text('Pick one to continue.'), findsNothing);
    });
  });

  group('S1-12 seeker profile and S1-17 home', () {
    Future<FakeBackend> toSeekerProfile(WidgetTester t) async {
      final fake = newUser();
      await pumpApp(t, backend: fake);
      await signInWithCode(t);
      await agreeToTerms(t);
      await giveAdultDob(t);
      await t.tap(find.text('I want work'));
      await t.pump();
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      return fake;
    }

    testWidgets('save sends name, area, skills and radius from the app, lands in Finding work', (t) async {
      final fake = await toSeekerProfile(t);
      expect(find.text('Your details'), findsOneWidget);
      expect(find.text('Enter your name and choose your area to continue.'), findsOneWidget);
      await t.enterText(find.byType(TextField).first, 'Arun Kumar');
      await t.pump();
      expect(find.text('Employers see "Arun K." until they confirm you.'), findsOneWidget);
      await t.tap(find.text('Choose your area'));
      await t.pumpAndSettle();
      expect(find.text('Choose an area to continue.'), findsOneWidget);
      await t.tap(find.text('Pala'));
      await t.pump();
      await t.tap(find.text('Save area'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Delivery'));
      await t.tap(find.text('Delivery'));
      await t.pump();
      await t.ensureVisible(find.text('15 km'));
      await t.tap(find.text('15 km'));
      await t.pump();
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();

      final sent = fake.lastOnboarding!;
      expect(sent.mode, AppMode.seeker);
      expect(sent.displayName, 'Arun Kumar');
      expect(sent.areaId, 3);
      expect(sent.skills, ['delivery']);
      expect(sent.radiusKm, 15);
      expect(sent.dateOfBirth, DateTime(1990, 3, 14));
      // S1-17: home of the Finding work space with the plain label
      expect(find.text('Work near you. Today.'), findsOneWidget);
      expect(find.text('Finding work'), findsOneWidget);
    });

    testWidgets('S1-14: a rejected name shows a field message that does not reveal the rule', (t) async {
      final fake = await toSeekerProfile(t);
      fake.onboardingResult = WriteResult.textRejected;
      await t.enterText(find.byType(TextField).first, 'Govt Office');
      await t.tap(find.text('Choose your area'));
      await t.pumpAndSettle();
      await t.tap(find.text('Kottayam'));
      await t.pump();
      await t.tap(find.text('Save area'));
      await t.pumpAndSettle();
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      expect(find.text('This name cannot be used. Enter your own name.'), findsOneWidget);
      expect(find.text('Your details'), findsOneWidget);
    });

    testWidgets('name rules show their messages after the field is left', (t) async {
      await toSeekerProfile(t);
      await t.enterText(find.byType(TextField).first, 'Arun 5');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.tap(find.text('Your area'));
      await t.pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pump();
      expect(find.text('Use letters only.'), findsOneWidget);
    });

    testWidgets('a network failure keeps the details and says so', (t) async {
      final fake = await toSeekerProfile(t);
      fake.onboardingError = const ApiError(ApiErrorCode.network);
      await t.enterText(find.byType(TextField).first, 'Arun Kumar');
      await t.tap(find.text('Choose your area'));
      await t.pumpAndSettle();
      await t.tap(find.text('Kottayam'));
      await t.pump();
      await t.tap(find.text('Save area'));
      await t.pumpAndSettle();
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      expect(find.text('No internet. Your details are still here. Connect and try again.'), findsOneWidget);
      expect(find.text('Arun Kumar'), findsOneWidget);
    });
  });

  testWidgets('S1-17: an employer home shows the Hiring label', (t) async {
    final fake = FakeBackend(me: testMe(mode: AppMode.employer, both: false));
    final c = await pumpApp(t, backend: fake);
    expect(c.read(modeProvider), AppMode.employer);
    expect(find.text('Hiring'), findsOneWidget);
  });
}
