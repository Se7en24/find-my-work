import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/app/providers.dart';
import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/features/seeker/apply_sheet.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fake_work.dart';
import 'support/work_helpers.dart';

void main() {
  setUpAll(loadAnekFont);

  group('refresh without push (item 30)', () {
    testWidgets('on open, then once every 60 seconds while visible and in front', (t) async {
      final work = FakeWorkApi(apps: [testApp()]);
      final c = await pumpWork(t, work: work);
      expect(work.count('my:confirmed'), 0, reason: 'the Jobs tab does not poll My Jobs');
      c.read(routerProvider).go(Routes.myJobs);
      await t.pumpAndSettle();
      expect(work.count('my:confirmed'), 1);
      await t.pump(const Duration(seconds: 59));
      expect(work.count('my:confirmed'), 1);
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(work.count('my:confirmed'), 2);
    });

    testWidgets('nothing on another tab or in the background; at once on return', (t) async {
      final work = FakeWorkApi(apps: [testApp()]);
      final c = await pumpWork(t, work: work);
      c.read(routerProvider).go(Routes.myJobs);
      await t.pumpAndSettle();
      c.read(routerProvider).go(Routes.me);
      await t.pumpAndSettle();
      await t.pump(const Duration(minutes: 5));
      expect(work.count('my:confirmed'), 1, reason: 'another tab');
      c.read(routerProvider).go(Routes.myJobs);
      await t.pumpAndSettle();
      expect(work.count('my:confirmed'), 2, reason: 'coming back refreshes');
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump(const Duration(minutes: 5));
      expect(work.count('my:confirmed'), 2, reason: 'background');
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(work.count('my:confirmed'), 3, reason: 'return to the app');
    });

    testWidgets('it stops while offline', (t) async {
      final work = FakeWorkApi(apps: [testApp()]);
      final c = await pumpWork(t, work: work);
      c.read(routerProvider).go(Routes.myJobs);
      await t.pumpAndSettle();
      work.listError = const ApiError(ApiErrorCode.network);
      await t.pump(const Duration(seconds: 61));
      await t.pumpAndSettle();
      final after = work.count('my:confirmed');
      await t.pump(const Duration(minutes: 5));
      expect(work.count('my:confirmed'), after);
    });

    testWidgets('the booking screen on top stops the list behind it from polling twice', (t) async {
      final work = FakeWorkApi(apps: [testApp(bucket: MyBucket.confirmed)]);
      final c = await pumpWork(t, work: work);
      c.read(routerProvider).go(Routes.myJobs);
      await t.pumpAndSettle();
      c.read(routerProvider).push(Routes.bookingPath('app-1'));
      await t.pumpAndSettle();
      final before = work.count('my:confirmed');
      await t.pump(const Duration(seconds: 61));
      await t.pumpAndSettle();
      expect(work.count('my:confirmed') - before, 1);
    });
  });

  group('spaces and mocks (item 31)', () {
    testWidgets('switching space closes an open slice 4 sheet', (t) async {
      final d = detailWith();
      final (c, _) = await openJob(t, d);
      await t.tap(find.widgetWithText(FmwButton, 'Apply'));
      await t.pumpAndSettle();
      expect(find.byType(ApplySheet), findsOneWidget);
      c.read(modeProvider.notifier).set(AppMode.employer);
      await t.pumpAndSettle();
      expect(find.byType(ApplySheet), findsNothing);
    });

    testWidgets('both Alerts tabs are empty and carry no badge', (t) async {
      final c = await pumpWork(t);
      c.read(routerProvider).go(Routes.alerts);
      await t.pumpAndSettle();
      expect(find.text('No alerts yet'), findsOneWidget);
      expect(find.text('2'), findsNothing);
    });

    test('no screen refers to placeholder applicants or alerts', () {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final s = f.readAsStringSync();
        expect(RegExp(r'\b(MockData|AlertItem|AlertRow)\b|data/mock_data').hasMatch(s), isFalse, reason: f.path);
      }
    });
  });

  group('privacy rules in the code', () {
    final files = [
      'lib/app/work_providers.dart',
      'lib/data/work/supabase_work.dart',
      'lib/data/work/local_stores.dart',
      'lib/features/work/contact_buttons.dart',
      'lib/features/seeker/booking_screen.dart',
      'lib/features/employer/applicants_screen.dart',
      'lib/core/launcher.dart',
    ];

    test('nothing in the slice 4 files prints or logs', () {
      for (final p in files) {
        expect(RegExp(r'\b(print|debugPrint|log)\(').hasMatch(File(p).readAsStringSync()), isFalse, reason: p);
      }
    });

    test('get_contact is called from the contact buttons only', () {
      final callers = [
        for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
          if (f.path.endsWith('.dart') && RegExp(r'\)\.contact\(').hasMatch(f.readAsStringSync()))
            f.path.split(Platform.pathSeparator).join('/'),
      ];
      expect(callers, ['lib/features/work/contact_buttons.dart']);
    });

    test('the manifest opens the dialler and asks for no call or location permission', () {
      final m = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(m.contains('android.intent.action.DIAL'), isTrue);
      expect(m.contains('CALL_PHONE'), isFalse);
      expect(m.contains('ACCESS_'), isFalse);
      expect(File('ios/Runner/Info.plist').readAsStringSync().contains('LSApplicationQueriesSchemes'), isTrue);
    });
  });

  group('copy rules (item 33)', () {
    test('no "please" and no exclamation mark in any string except "You are confirmed!"', () {
      final arb = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map<String, dynamic>;
      final slice4 = RegExp(
        r'^(apply|withdraw|myJobs|stub|booking|contact|cancelBk|leaveStandby|posts|applicant|applicants|backups|closed|swap|remove|workerJob|alerts)',
      );
      for (final e in arb.entries) {
        if (e.key.startsWith('@') || !slice4.hasMatch(e.key)) continue;
        final v = e.value as String;
        expect(v.toLowerCase().contains('please'), isFalse, reason: e.key);
        expect(v.toLowerCase().contains('sorry'), isFalse, reason: e.key);
        if (e.key != 'bookingConfirmedTitle') expect(v.contains('!'), isFalse, reason: e.key);
      }
    });
  });
}
