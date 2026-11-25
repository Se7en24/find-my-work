import 'dart:async';
import 'dart:ui';

import 'package:find_my_work/core/crash_reporter.dart';
import 'package:find_my_work/core/env.dart';
import 'package:find_my_work/core/secure_window.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/features/auth/config_error_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'helpers.dart';
import 'support/fakes.dart';

/// PII_SECURITY_NOTES F-03, F-04, F-05, F-11 (F-01 is checked on the built
/// manifest by scripts/ci/check_release_manifest.js).
const String phone = '+919999900041';
const String digits = '9999900041';
const String name = 'Anu Kumar';
const String dob = '1990-01-01';

Future<void> toEmployerForm(WidgetTester t) async {
  await pumpApp(t, backend: FakeBackend(me: testMe(next: NextStep.completeOnboarding, onboarded: false)));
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
}

void main() {
  setUpAll(loadAnekFont);

  group('F-03 crash handlers never carry the raw exception', () {
    late FlutterExceptionHandler? savedFlutter;
    late ErrorCallback? savedPlatform;
    late DebugPrintCallback savedPrint;
    late List<String> printed;
    late LogCrashReporter reporter;
    late VoidCallback restore;

    setUp(() {
      savedFlutter = FlutterError.onError;
      savedPlatform = PlatformDispatcher.instance.onError;
      savedPrint = debugPrint;
      printed = <String>[];
      debugPrint = (String? m, {int? wrapWidth}) => printed.add(m ?? '');
      reporter = LogCrashReporter();
      restore = installCrashHandlers(reporter);
    });

    tearDown(() {
      restore();
      FlutterError.onError = savedFlutter;
      PlatformDispatcher.instance.onError = savedPlatform;
      debugPrint = savedPrint;
    });

    void expectClean() {
      final everything = <String>[
        for (final CrashRecord r in reporter.records) ...<String>[r.error, r.source, r.stack ?? ''],
        ...printed,
      ].join('\n');
      for (final String secret in <String>[phone, digits, name, 'Kumar', dob]) {
        expect(everything, isNot(contains(secret)), reason: 'leaked "$secret"');
      }
    }

    test('flutter and platform errors with a phone, a name and a date are reduced to the type', () {
      final List<Object> errors = <Object>[
        const FormatException('bad number $phone for $name'),
        const PostgrestException(message: 'invalid input syntax for type date: "$dob"', details: '$name $phone'),
        StateError('user $name phone $phone'),
        FlutterError('Text "$phone" overflowed for $name'),
      ];
      for (final Object e in errors) {
        FlutterError.onError!(FlutterErrorDetails(exception: e, stack: StackTrace.current));
        expect(PlatformDispatcher.instance.onError!(e, StackTrace.current), isTrue);
      }
      expect(reporter.records, hasLength(errors.length * 2));
      expect(reporter.records.first.error, 'SanitizedError(FormatException)');
      expect(printed, isNotEmpty, reason: 'debug builds still print the sanitised line');
      expectClean();
    });

    test('an ApiError keeps its code and hint', () {
      PlatformDispatcher.instance.onError!(const ApiError(ApiErrorCode.needsSetup, hint: 'seeker'), StackTrace.current);
      expect(reporter.records.single.error, 'ApiError(needsSetup:seeker)');
    });

    test('nothing reaches the zone print either', () {
      final List<String> zonePrints = <String>[];
      runZoned(
        () => FlutterError.onError!(FlutterErrorDetails(exception: Exception('$name $phone'))),
        zoneSpecification: ZoneSpecification(print: (_, _, _, String l) => zonePrints.add(l)),
      );
      expect(zonePrints.join(), isNot(contains(digits)));
      expectClean();
    });
  });

  testWidgets('F-03 a widget that throws while building reports only its type', (t) async {
    // flutter_test installs its own handler before the body runs, so install
    // ours here and restore it before the test ends.
    final List<String> printed = <String>[];
    final DebugPrintCallback savedPrint = debugPrint;
    debugPrint = (String? m, {int? wrapWidth}) => printed.add(m ?? '');
    final LogCrashReporter reporter = LogCrashReporter();
    final VoidCallback restore = installCrashHandlers(reporter);
    await t.pumpWidget(Builder(builder: (_) => throw const FormatException('$name $phone')));
    restore();
    debugPrint = savedPrint;
    expect(reporter.records, isNotEmpty);
    expect(reporter.records.first.error, 'SanitizedError(FormatException)');
    final String all = <String>[for (final CrashRecord r in reporter.records) ...<String>[r.error, r.stack ?? ''], ...printed].join();
    expect(all, isNot(contains(digits)));
    expect(all, isNot(contains('Kumar')));
  });

  group('F-04 backend URL', () {
    test('release accepts only https', () {
      expect(Env.isSupabaseUrlAllowed('https://abc.supabase.co', release: true), isTrue);
      expect(Env.isSupabaseUrlAllowed('http://abc.supabase.co', release: true), isFalse);
      expect(Env.isSupabaseUrlAllowed('http://10.0.2.2:54321', release: true), isFalse);
      expect(Env.isSupabaseUrlAllowed('', release: true), isFalse);
      expect(Env.isSupabaseUrlAllowed('abc.supabase.co', release: true), isFalse);
      expect(Env.isSupabaseUrlAllowed('ftp://abc.supabase.co', release: true), isFalse);
    });

    test('debug may use http for the local stack', () {
      expect(Env.isSupabaseUrlAllowed('http://10.0.2.2:54321', release: false), isTrue);
      expect(Env.isSupabaseUrlAllowed('https://abc.supabase.co', release: false), isTrue);
      expect(Env.isSupabaseUrlAllowed('', release: false), isFalse);
    });

    test('the config check needs the key and an allowed url', () {
      expect(Env.isConfigValid(url: 'http://10.0.2.2:54321', hasKey: true, release: true), isFalse);
      expect(Env.isConfigValid(url: 'https://abc.supabase.co', hasKey: false, release: true), isFalse);
      expect(Env.isConfigValid(url: 'https://abc.supabase.co', hasKey: true, release: true), isTrue);
      expect(Env.isConfigValid(url: 'http://10.0.2.2:54321', hasKey: true, release: false), isTrue);
    });

    test('debug builds default to the local stack', () {
      expect(kDebugMode, isTrue);
      expect(Env.supabaseUrl, 'http://10.0.2.2:54321');
    });

    testWidgets('the config-error screen explains the https rule', (t) async {
      await t.pumpWidget(const ConfigErrorApp());
      await t.pumpAndSettle();
      expect(find.text('This build is missing its setup'), findsOneWidget);
      expect(find.textContaining('starts with https'), findsOneWidget);
    });
  });

  group('F-05 FLAG_SECURE', () {
    late List<bool> calls;

    setUp(() {
      calls = <bool>[];
      const MethodChannel ch = MethodChannel(SecureWindow.channelName);
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(ch, (MethodCall c) async {
        expect(c.method, 'setSecure');
        calls.add(c.arguments as bool);
        return null;
      });
      SecureWindow.useChannel(ch);
      addTearDown(() => messenger.setMockMethodCallHandler(ch, null));
    });

    testWidgets('on while a SecureScreen is mounted, off after', (t) async {
      await t.pumpWidget(const SecureScreen(child: SizedBox()));
      await t.pump();
      expect(calls, <bool>[true]);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      expect(calls, <bool>[true, false]);
    });

    test('ALLOW_SCREENSHOTS is honoured in debug only; a release build ignores it', () {
      expect(Env.screenshotsAllowed(debug: true, define: true), isTrue);
      expect(Env.screenshotsAllowed(debug: false, define: true), isFalse);
      expect(Env.screenshotsAllowed(debug: true, define: false), isFalse);
      expect(Env.screenshotsAllowed(debug: false, define: false), isFalse);
    });

    testWidgets('debug screenshot switch keeps the flag off; default keeps it on', (t) async {
      SecureWindow.useScreenshotPolicy(true);
      await t.pumpWidget(const SecureScreen(child: SizedBox()));
      await t.pump();
      expect(calls.where((c) => c), isEmpty);
      SecureWindow.useScreenshotPolicy(false);
    });

    testWidgets('swapping one secure screen for another never clears the flag', (t) async {
      await t.pumpWidget(const SecureScreen(key: ValueKey('a'), child: SizedBox()));
      await t.pumpWidget(const SecureScreen(key: ValueKey('b'), child: SizedBox()));
      await t.pump();
      expect(calls, <bool>[true]);
      expect(SecureWindow.holders, 1);
    });

    testWidgets('active false releases and active true acquires again', (t) async {
      await t.pumpWidget(const SecureScreen(active: false, child: SizedBox()));
      await t.pump();
      expect(calls, isEmpty);
      await t.pumpWidget(const SecureScreen(child: SizedBox()));
      await t.pump();
      await t.pumpWidget(const SecureScreen(active: false, child: SizedBox()));
      await t.pump();
      expect(calls, <bool>[true, false]);
    });

    testWidgets('a missing native side does not crash', (t) async {
      SecureWindow.useChannel(const MethodChannel('fmw/not_there'));
      await t.pumpWidget(const SecureScreen(child: SizedBox()));
      await t.pump();
      expect(t.takeException(), isNull);
    });

    testWidgets('app: the welcome screen is open, the phone screen is secure', (t) async {
      await pumpApp(t, backend: FakeBackend(me: null, signedIn: false));
      expect(calls.where((bool b) => b), isEmpty, reason: 'welcome is not secure');
      await t.tap(find.text('Continue with mobile number'));
      await t.pumpAndSettle();
      expect(calls.last, isTrue, reason: 'phone screen');
    });

    testWidgets('app: only the Me tab is secure', (t) async {
      await pumpApp(t, backend: FakeBackend(me: testMe()));
      expect(SecureWindow.holders, 0);
      expect(calls.where((bool b) => b), isEmpty);
      await t.tap(find.text('Me'));
      await t.pumpAndSettle();
      expect(calls.last, isTrue);
      await t.tap(find.text('Jobs'));
      await t.pumpAndSettle();
      expect(calls.last, isFalse);
      expect(SecureWindow.holders, 0);
    });

    testWidgets('app: date of birth, profile form and pin picker are secure', (t) async {
      await pumpApp(t, backend: FakeBackend(me: testMe(next: NextStep.completeOnboarding, onboarded: false)));
      expect(calls.last, isTrue, reason: 'dob screen');
      await toEmployerFormFrom(t);
      expect(find.text('Your hiring details'), findsOneWidget);
      expect(calls.last, isTrue, reason: 'profile form');
      await t.ensureVisible(find.text('Set the pin'));
      await t.tap(find.text('Set the pin'));
      await t.pumpAndSettle();
      expect(calls.last, isTrue, reason: 'pin picker');
      expect(SecureWindow.holders, greaterThan(0));
    });
  });

  group('F-11 keyboard learning is off on personal-data fields', () {
    void expectNoLearning(TextField f, String why) {
      expect(f.autocorrect, isFalse, reason: why);
      expect(f.enableSuggestions, isFalse, reason: why);
      expect(f.enableIMEPersonalizedLearning, isFalse, reason: why);
    }

    testWidgets('phone field', (t) async {
      await pumpApp(t, backend: FakeBackend(me: null, signedIn: false));
      await t.tap(find.text('Continue with mobile number'));
      await t.pumpAndSettle();
      final f = t.widget<TextField>(find.byType(TextField));
      expectNoLearning(f, 'phone');
      expect(f.keyboardType, TextInputType.number);
      expect(f.textInputAction, TextInputAction.done);
    });

    testWidgets('code field (hidden driver)', (t) async {
      await pumpApp(t, backend: FakeBackend(me: null, signedIn: false));
      await t.tap(find.text('Continue with mobile number'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '9876543210');
      await t.pump();
      await t.tap(find.text('Get code'));
      await t.pumpAndSettle();
      expectNoLearning(t.widget<TextField>(find.byType(TextField)), 'code');
    });

    testWidgets('date of birth boxes', (t) async {
      await pumpApp(t, backend: FakeBackend(me: testMe(next: NextStep.completeOnboarding, onboarded: false)));
      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(3));
      for (int i = 0; i < 3; i++) {
        expectNoLearning(t.widget<TextField>(fields.at(i)), 'dob box $i');
      }
    });

    testWidgets('business name and address fields', (t) async {
      await toEmployerForm(t);
      final fields = find.byType(TextField);
      expectNoLearning(t.widget<TextField>(fields.first), 'name');
      expectNoLearning(t.widget<TextField>(fields.last), 'address');
    });
  });
}

/// From the DOB screen to the employer form (the app is already pumped).
Future<void> toEmployerFormFrom(WidgetTester t) async {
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
}
