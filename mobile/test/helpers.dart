import 'dart:io';

import 'package:find_my_work/app/account_providers.dart';
import 'package:find_my_work/app/alerts_providers.dart';
import 'package:find_my_work/app/app.dart';
import 'package:find_my_work/app/safety_providers.dart';
import 'package:find_my_work/app/employer_providers.dart';
import 'package:find_my_work/app/feed_providers.dart';
import 'package:find_my_work/app/providers.dart';
import 'package:find_my_work/app/session.dart';
import 'package:find_my_work/app/work_providers.dart';
import 'package:find_my_work/core/crash_reporter.dart';
import 'package:find_my_work/core/push_gateway.dart';
import 'package:find_my_work/data/alerts/alerts_store.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/core/theme.dart';
import 'package:find_my_work/data/employer/draft_store.dart';
import 'package:find_my_work/data/work/local_stores.dart';
import 'package:find_my_work/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_account.dart';
import 'support/fake_alerts.dart';
import 'support/fake_safety.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';

/// Fixed clock so mock times ("Today 4 PM") are deterministic.
final DateTime testNow = DateTime(2026, 11, 22, 11, 30);

/// flutter_test renders everything in the Ahem test font unless a font is
/// loaded. Load the real Anek Latin variable font so layout tests use real
/// metrics. Icons stay as boxes (their size is unchanged).
Future<void> loadAnekFont() async {
  final bytes = File('assets/fonts/AnekLatin-Variable.ttf').readAsBytesSync();
  final loader = FontLoader('Anek Latin')..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
}

/// A clock tests can move (countdowns use end timestamps, not tick counts).
class TestClock {
  TestClock([DateTime? start]) : now = start ?? testNow;
  DateTime now;
  DateTime call() => now;
  void advance(Duration d) => now = now.add(d);
}

/// Boots the whole app on a fake backend (no network). By default the user is
/// signed in with both spaces set up and [mode] active.
Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  double textScale = 1.0,
  Size size = const Size(360, 800),
  AppMode mode = AppMode.seeker,
  FakeBackend? backend,
  FakeEmployerJobs? jobs,
  FakeFeedApi? feed,
  MemoryFeedCache? feedCache,
  FakeWorkApi? work,
  FakeLauncher? launcher,
  MemoryMyJobsCache? myJobsCache,
  DateTime? now,
  TestClock? clock,
  CrashReporter? reporter,
  bool settle = true,
  PostDraftStore? drafts,
  SeenFlags? seen,
  FakeAlertsApi? alerts,
  FakePushGateway? push,
  AlertsCache? alertsCache,
  AlertPrefs? alertPrefs,
  FakeSafetyApi? safety,
  FakeAccountApi? account,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
  final fake = backend ?? FakeBackend(me: testMe(mode: mode));
  final container = ProviderContainer(
    overrides: [
      nowProvider.overrideWithValue(now ?? testNow),
      feedApiProvider.overrideWithValue((feed ?? FakeFeedApi())..backend = fake),
      feedCacheProvider.overrideWithValue(feedCache ?? MemoryFeedCache()),
      workApiProvider.overrideWithValue(work ?? FakeWorkApi()),
      contactLauncherProvider.overrideWithValue(launcher ?? FakeLauncher()),
      myJobsCacheProvider.overrideWithValue(myJobsCache ?? MemoryMyJobsCache()),
      authRepositoryProvider.overrideWithValue(fake),
      if (drafts != null) postDraftStoreProvider.overrideWithValue(drafts),
      if (seen != null) seenFlagsProvider.overrideWithValue(seen),
      identityApiProvider.overrideWithValue(fake),
      alertsApiProvider.overrideWithValue(alerts ?? FakeAlertsApi()),
      safetyApiProvider.overrideWithValue(safety ?? FakeSafetyApi()),
      accountApiProvider.overrideWithValue(account ?? FakeAccountApi()),
      // Alerts are on by default so no existing screen meets the permission sheet.
      pushGatewayProvider.overrideWithValue(push ?? FakePushGateway()),
      alertsCacheProvider.overrideWithValue(alertsCache ?? MemoryAlertsCache()),
      alertPrefsProvider.overrideWithValue(alertPrefs ?? MemoryAlertPrefs()),
      employerJobsApiProvider.overrideWithValue(jobs ?? FakeEmployerJobs()),
      if (clock != null) clockProvider.overrideWithValue(clock.call),
      if (reporter != null) crashReporterProvider.overrideWithValue(reporter),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const FmwApp()));
  if (settle) await tester.pumpAndSettle();
  return container;
}

/// Wraps a single widget in the themed, localised app chrome.
Widget harness(Widget child, {AppMode mode = AppMode.seeker}) {
  return MaterialApp(
    theme: buildFmwTheme(mode),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}
