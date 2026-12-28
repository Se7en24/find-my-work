import 'dart:io';

import 'package:find_my_work/app/alerts_providers.dart';
import 'package:find_my_work/app/providers.dart';
import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/alerts/alert_models.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'alerts_screen_test.dart' show openAlerts, row;
import 'helpers.dart';
import 'support/fake_alerts.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

/// Slice 5b-1, cross-cutting: the minute refresh, the space switch, the code
/// rules (no print, no Firebase, no new package) and large text.

void main() {
  setUpAll(loadAnekFont);

  group('refresh every minute while in view (UX 1.1)', () {
    testWidgets('the Alerts tab asks again after 60 seconds and the bell count follows', (t) async {
      final api = FakeAlertsApi(items: [row('a', AlertType.applicationBackup, read: true)]);
      await openAlerts(t, api);
      final before = api.listCalls;
      expect(find.text('New'), findsNothing);
      api.items = [row('n', AlertType.applicationAccepted, hoursAgo: 0.2), ...api.items];
      await t.pump(const Duration(seconds: 61));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(api.listCalls, greaterThan(before));
      expect(find.text('You are confirmed'), findsOneWidget);
      expect(find.text('New'), findsOneWidget);
      final h = t.ensureSemantics();
      expect(find.bySemanticsLabel(RegExp(r'Alerts, 1 new alert$')), findsOneWidget);
      h.dispose();
    });

    testWidgets('on another tab the list is not asked for again, but the bell count still follows', (t) async {
      final api = FakeAlertsApi(items: [row('a', AlertType.applicationBackup, read: true)]);
      final c = await pumpWork(t, alerts: api);
      c.read(routerProvider).go(Routes.myJobs);
      await t.pumpAndSettle();
      final lists = api.calls.where((x) => x.startsWith('list:')).length;
      api.items = [row('n', AlertType.applicationAccepted, hoursAgo: 0.2), ...api.items];
      await t.pump(const Duration(seconds: 61));
      await t.pump();
      expect(api.calls.where((x) => x.startsWith('list:')).length, lists);
      expect(c.read(unreadProvider).seeker, 1);
    });
  });

  group('two spaces stay separate (D19)', () {
    testWidgets('switching space shows that space\'s alerts only and asks for them', (t) async {
      final api = FakeAlertsApi(items: [
        row('w', AlertType.applicationAccepted),
        row('e', AlertType.applicationReceived, space: AlertSpace.employer, hoursAgo: 3, payload: {'job_id': 'p1'}),
      ]);
      final c = await openAlerts(t, api);
      expect(find.text('You are confirmed'), findsOneWidget);
      expect(find.text('New applicant'), findsNothing);
      c.read(routerProvider).go(Routes.me);
      await t.pumpAndSettle();
      await t.tap(find.text('Switch to hiring'));
      await t.pumpAndSettle();
      c.read(routerProvider).go(Routes.employerAlerts);
      await t.pumpAndSettle();
      expect(c.read(modeProvider), AppMode.employer);
      expect(find.text('New applicant'), findsOneWidget);
      expect(find.text('You are confirmed'), findsNothing);
      expect(api.calls.contains('list:employer'), isTrue);
    });

    testWidgets('the employer bell badge counts employer alerts only', (t) async {
      final api = FakeAlertsApi(items: [
        row('w', AlertType.applicationAccepted),
        row('e', AlertType.applicationReceived, space: AlertSpace.employer, hoursAgo: 3, payload: {'job_id': 'p1'}),
        row('e2', AlertType.applicationReceived, space: AlertSpace.employer, hoursAgo: 4, payload: {'job_id': 'p2'}),
      ]);
      await openAlerts(t, api, mode: AppMode.employer);
      final h = t.ensureSemantics();
      expect(find.bySemanticsLabel(RegExp(r'Alerts, 2 new alerts$')), findsOneWidget);
      h.dispose();
    });
  });

  group('no Verified badge, no worker name or number in an alert', () {
    testWidgets('rows of every employer type carry no name, number or badge on screen', (t) async {
      final api = FakeAlertsApi(items: [
        for (final (i, type) in [
          AlertType.applicationReceived,
          AlertType.applicationWithdrawn,
          AlertType.workerUnconfirmed,
          AlertType.markAttendanceReminder,
          AlertType.jobAutoCompleted,
          AlertType.jobHeld,
          AlertType.jobRemoved,
          AlertType.compensationReceived,
          AlertType.employerApproved,
          AlertType.employerRefused,
          AlertType.employerCallMissed,
          AlertType.hiringPaused,
        ].indexed)
          row('e$i', type, space: AlertSpace.employer, hoursAgo: 1 + i / 10, payload: {'job_id': 'job-1', 'application_id': 'app-1', 'record_id': 'r', 'kind': 'new', 'n': 1}),
      ]);
      await openAlerts(t, api, mode: AppMode.employer, posts: FakeEmployerJobs(posts: [testPost(id: 'job-1')]));
      await expectNothingPrivate(t, also: ['Arun', 'Verified']);
    });

    testWidgets('rows of every worker type carry no number or address on screen', (t) async {
      final api = FakeAlertsApi(items: [
        for (final (i, type) in AlertType.values.indexed)
          row('w$i', type, hoursAgo: 1 + i / 10, payload: {'job_id': 'job-1', 'application_id': 'app-1', 'record_id': 'r', 'count': 2, 'day': '2026-11-22', 'compensation_inr': 200}),
      ]);
      final work = FakeWorkApi(apps: [testApp(bucket: MyBucket.confirmed)]);
      await openAlerts(t, api, work: work, size: const Size(360, 6000));
      await expectNothingPrivate(t, also: ['Main Road', 'bus stand']);
    });
  });

  group('the code rules', () {
    final files = [
      'lib/app/alerts_providers.dart',
      'lib/data/alerts/alert_models.dart',
      'lib/data/alerts/alerts_api.dart',
      'lib/data/alerts/supabase_alerts.dart',
      'lib/data/alerts/alerts_store.dart',
      'lib/core/push_gateway.dart',
      for (final f in Directory('lib/features/alerts').listSync().whereType<File>()) f.path.replaceAll('\\', '/'),
    ];

    test('nothing prints or logs, so a device token or a title can never reach a log', () {
      for (final p in files) {
        expect(RegExp(r'\b(print|debugPrint|log)\(').hasMatch(File(p).readAsStringSync()), isFalse, reason: p);
      }
    });

    test('no Firebase and no new package in this slice (5b-2)', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final bad in ['firebase_core', 'firebase_messaging', 'flutter_local_notifications', 'permission_handler', 'app_settings', 'package_info_plus', 'postgres']) {
        expect(pubspec.contains(bad), isFalse, reason: bad);
      }
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        expect(f.readAsStringSync().contains('package:firebase'), isFalse, reason: f.path);
      }
    });

    test('the list is the truth: no screen file writes a promise that a message will come', () {
      for (final f in Directory('lib/features/alerts').listSync().whereType<File>()) {
        final s = f.readAsStringSync();
        expect(RegExp(r'will (send|message|call) you', caseSensitive: false).hasMatch(s), isFalse, reason: f.path);
      }
    });

    test('the push gateway is the only door to the phone: no other file talks to the system about alerts', () {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart') || f.path.contains('secure_window')) continue;
        final s = f.readAsStringSync();
        expect(s.contains('MethodChannel'), isFalse, reason: f.path);
      }
    });
  });

  group('large text and the alert screens', () {
    testWidgets('the Alerts tab at 200 percent with two spaces of rows and the other-space line', (t) async {
      final api = FakeAlertsApi(items: [
        row('a', AlertType.applicationAccepted),
        row('b', AlertType.jobCancelled, hoursAgo: 3, payload: {'job_id': 'job-1', 'application_id': 'app-1', 'compensation_inr': 300}),
        row('e', AlertType.applicationReceived, space: AlertSpace.employer, payload: {'job_id': 'p1'}),
      ]);
      await openAlerts(t, api, textScale: 2.0, size: const Size(360, 800));
      expect(find.text('1 new in Hiring'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });
}
