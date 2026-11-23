import 'package:find_my_work/app/session.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fakes.dart';

/// S04 code entry: countdown, resend, wrong, expired, lockout, offline.
Future<(FakeBackend, TestClock)> toCode(WidgetTester t, {double scale = 1.0}) async {
  final fake = FakeBackend(me: null, signedIn: false);
  final clock = TestClock();
  await pumpApp(t, backend: fake, clock: clock, textScale: scale);
  await t.tap(find.text('Continue with mobile number'));
  await t.pumpAndSettle();
  await t.enterText(find.byType(TextField), testPhone10);
  await t.pump();
  await t.tap(find.text('Get code'));
  await t.pumpAndSettle();
  return (fake, clock);
}

Future<void> tick(WidgetTester t, TestClock clock, Duration d) async {
  clock.advance(d);
  await t.pump(d);
}

void main() {
  setUpAll(loadAnekFont);

  testWidgets('shows where the code was sent and the 60 second countdown', (t) async {
    await toCode(t);
    expect(find.text('Enter the 6-digit code'), findsOneWidget);
    expect(find.text('Sent to +91 98765 43210'), findsOneWidget);
    expect(find.text('Resend code in 1:00'), findsOneWidget);
    expect(find.text('Wrong number?'), findsOneWidget);
  });

  testWidgets('S1-04: Resend is off with a countdown, turns on at 0 and a new code restarts it', (t) async {
    final (fake, clock) = await toCode(t);
    await tick(t, clock, const Duration(seconds: 30));
    expect(find.text('Resend code in 0:30'), findsOneWidget);
    expect(find.text('Get a new code'), findsNothing);
    await tick(t, clock, const Duration(seconds: 30));
    expect(find.text('Get a new code'), findsOneWidget);
    await t.tap(find.text('Get a new code'));
    await t.pumpAndSettle();
    expect(fake.calls.where((c) => c == 'requestCode').length, 2);
    expect(find.text('New code sent. Use the newest code.'), findsOneWidget);
    expect(find.text('Resend code in 1:00'), findsOneWidget);
  });

  testWidgets('S1-05: a wrong code says so, shows tries left and stays signed out', (t) async {
    final (fake, clock) = await toCode(t);
    fake.verifyScript.add(const ApiError(ApiErrorCode.otpInvalid));
    await t.enterText(find.byType(TextField), '111111');
    await t.pump();
    await t.pumpAndSettle();
    expect(find.textContaining('That code is not right. Try again.'), findsOneWidget);
    expect(find.textContaining('4 tries left'), findsOneWidget);
    expect(find.text('Before you start'), findsNothing);
    // typing clears the error
    await t.enterText(find.byType(TextField), '2');
    await t.pump();
    expect(find.textContaining('That code is not right.'), findsNothing);
    expect(clock.now, isNotNull);
  });

  testWidgets('S1-05: a code refused after 300 seconds is shown as expired', (t) async {
    final (fake, clock) = await toCode(t);
    await tick(t, clock, const Duration(seconds: 301));
    expect(find.text('This code ran out. Get a new one.'), findsOneWidget);
    expect(find.text('Get a new code'), findsOneWidget);
    expect(fake.calls.where((c) => c == 'verifyCode'), isEmpty);
  });

  testWidgets('the fifth wrong code locks the screen with the time left', (t) async {
    final (fake, _) = await toCode(t);
    for (var i = 0; i < 5; i++) {
      fake.verifyScript.add(const ApiError(ApiErrorCode.otpInvalid));
      await t.enterText(find.byType(TextField), '11111$i');
      await t.pumpAndSettle();
      if (i < 4) {
        await t.enterText(find.byType(TextField), '');
        await t.pump();
      }
    }
    expect(find.text('Too many wrong codes. Try again in 15 minutes.'), findsOneWidget);
    expect(find.text('Get a new code'), findsNothing);
    expect(find.text('Wrong number?'), findsOneWidget);
  });

  testWidgets('no internet while checking keeps the code and offers Verify again', (t) async {
    final (fake, _) = await toCode(t);
    fake.verifyScript.add(const ApiError(ApiErrorCode.network));
    await t.enterText(find.byType(TextField), '123456');
    await t.pumpAndSettle();
    expect(find.text('No internet. Your code is still here. Connect and try again.'), findsOneWidget);
    expect(find.text('Before you start'), findsNothing);
    await t.tap(find.text('Verify'));
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    expect(find.text('Before you start'), findsOneWidget);
  });

  testWidgets('a server failure says it is on our side and keeps the code', (t) async {
    final (fake, _) = await toCode(t);
    fake.verifyScript.add(const ApiError(ApiErrorCode.server));
    await t.enterText(find.byType(TextField), '123456');
    await t.pumpAndSettle();
    expect(find.text('Something went wrong on our side. Your code is still here. Try again.'), findsOneWidget);
  });

  testWidgets('pasted text fills the boxes from the digits (the field takes digits only, length 6)', (t) async {
    final (fake, _) = await toCode(t);
    await t.enterText(find.byType(TextField), 'Your code is 481923');
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    expect(fake.calls, contains('verifyCode'));
  });

  testWidgets('Did not get the code? appears after 30 seconds and opens a help sheet', (t) async {
    final (_, clock) = await toCode(t);
    expect(find.text('Did not get the code?'), findsNothing);
    await tick(t, clock, const Duration(seconds: 31));
    await t.tap(find.text('Did not get the code?'));
    await t.pumpAndSettle();
    expect(find.text('Check that +91 98765 43210 is your number.'), findsOneWidget);
  });

  testWidgets('Wrong number? goes back to the phone screen with the number kept', (t) async {
    await toCode(t);
    await t.tap(find.text('Wrong number?'));
    await t.pumpAndSettle();
    expect(find.text('Your mobile number'), findsOneWidget);
    expect(find.text(testPhone10), findsOneWidget);
  });

  group('phone screen server states', () {
    Future<FakeBackend> toPhone(WidgetTester t) async {
      final fake = FakeBackend(me: null, signedIn: false);
      await pumpApp(t, backend: fake);
      await t.tap(find.text('Continue with mobile number'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), testPhone10);
      await t.pump();
      return fake;
    }

    testWidgets('code asked again within a minute', (t) async {
      final fake = await toPhone(t);
      fake.requestCodeError = const ApiError(ApiErrorCode.otpRateLimited, retryAfter: Duration(seconds: 42));
      await t.tap(find.text('Get code'));
      await t.pumpAndSettle();
      expect(find.text('A code was sent a moment ago. Try again in 0:42.'), findsOneWidget);
      expect(find.text(testPhone10), findsOneWidget);
    });

    testWidgets('rate limit shows a real time', (t) async {
      final fake = await toPhone(t);
      fake.requestCodeError = const ApiError(ApiErrorCode.otpRateLimited, retryAfter: Duration(minutes: 45));
      await t.tap(find.text('Get code'));
      await t.pumpAndSettle();
      expect(find.text('Too many codes for this number. Try again in 45 minutes.'), findsOneWidget);
    });

    testWidgets('SMS failure and no internet', (t) async {
      final fake = await toPhone(t);
      fake.requestCodeError = const ApiError(ApiErrorCode.otpSmsFailed);
      await t.tap(find.text('Get code'));
      await t.pumpAndSettle();
      expect(find.text('We could not send the code. Try again in a minute.'), findsOneWidget);
      fake.requestCodeError = const ApiError(ApiErrorCode.network);
      await t.tap(find.text('Get code'));
      await t.pumpAndSettle();
      expect(find.text('No internet. Your details are still here. Connect and try again.'), findsOneWidget);
    });
  });

  testWidgets('the code screen lays out at 2.0x text without overflow', (t) async {
    await toCode(t, scale: 2.0);
    expect(t.takeException(), isNull);
    expect(find.text('Enter the 6-digit code'), findsOneWidget);
  });

  test('wrong-code limits come from the session constants', () {
    expect(maxWrongCodes, 5);
    expect(resendWait, const Duration(seconds: 60));
    expect(codeLifetime, const Duration(seconds: 300));
  });
}
