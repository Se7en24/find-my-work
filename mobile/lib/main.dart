import 'dart:io';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/alerts_providers.dart';
import 'app/app.dart';
import 'app/employer_providers.dart';
import 'app/feed_providers.dart';
import 'app/account_providers.dart';
import 'app/safety_providers.dart';
import 'app/session.dart';
import 'app/work_providers.dart';
import 'core/crash_reporter.dart';
import 'core/env.dart';
import 'core/push_gateway.dart';
import 'data/alerts/alerts_store.dart';
import 'data/alerts/supabase_alerts.dart';
import 'data/employer/draft_store.dart';
import 'data/employer/supabase_employer_jobs.dart';
import 'data/feed/feed_cache.dart';
import 'data/feed/supabase_feed.dart';
import 'data/identity/supabase_backend.dart';
import 'data/account/supabase_account.dart';
import 'data/safety/supabase_safety.dart';
import 'data/work/local_stores.dart';
import 'data/work/supabase_work.dart';
import 'features/auth/config_error_screen.dart';

/// The phone side of push. No Firebase in this build (5b-2). A debug or profile
/// build can pretend with `--dart-define=FMW_FAKE_PUSH=ask|granted|denied` so the
/// permission, banner and settings screens can be walked on an emulator; a
/// release build ignores the flag.
PushGateway _pushGateway() {
  const mode = String.fromEnvironment('FMW_FAKE_PUSH');
  if (kReleaseMode || mode.isEmpty) return const UnavailablePushGateway();
  return switch (mode) {
    'granted' => FakePushGateway(battery: true),
    'denied' => FakePushGateway(state: PushPermission.denied, answerOnRequest: PushPermission.denied, battery: true),
    _ => FakePushGateway(state: PushPermission.notAsked, answerOnRequest: PushPermission.granted, battery: true),
  };
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Slice 1: errors stay on the device (LogCrashReporter). D20 picks Firebase
  // Crashlytics later; it is a one-file swap here.
  final reporter = LogCrashReporter();
  installCrashHandlers(reporter);

  // F-04: no key, or (release only) a backend URL that is not https.
  if (!Env.isConfigValid(url: Env.supabaseUrl, hasKey: Env.hasPublishableKey, release: kReleaseMode)) {
    runApp(const ConfigErrorApp());
    return;
  }
  try {
    await Supabase.initialize(url: Env.supabaseUrl, publishableKey: Env.supabasePublishableKey);
  } catch (_) {
    runApp(const ConfigErrorApp());
    return;
  }
  final backend = SupabaseBackend(Supabase.instance.client);
  runApp(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(backend),
        identityApiProvider.overrideWithValue(backend),
        employerJobsApiProvider.overrideWithValue(SupabaseEmployerJobs(Supabase.instance.client)),
        feedApiProvider.overrideWithValue(SupabaseFeed(Supabase.instance.client)),
        // The app's private cache folder: only the allow-listed feed fields, no coordinates, cleared at log out.
        feedCacheProvider.overrideWithValue(FileFeedCache(File('${Directory.systemTemp.path}/fmw_feed_cache.json'))),
        workApiProvider.overrideWithValue(SupabaseWork(Supabase.instance.client)),
        // Job fields and status words only, 24 hours at most, cleared at log out.
        myJobsCacheProvider.overrideWithValue(FileMyJobsCache(File('${Directory.systemTemp.path}/fmw_my_jobs.json'))),
        // The one post draft (7 days, cleared at log out; phone numbers are never written).
        postDraftStoreProvider.overrideWithValue(FilePostDraftStore(File('${Directory.systemTemp.path}/fmw_post_draft.json'))),
        seenFlagsProvider.overrideWithValue(FileSeenFlags(File('${Directory.systemTemp.path}/fmw_seen.txt'))),
        alertsApiProvider.overrideWithValue(SupabaseAlerts(Supabase.instance.client)),
        safetyApiProvider.overrideWithValue(SupabaseSafety(Supabase.instance.client)),
        accountApiProvider.overrideWithValue(SupabaseAccount(Supabase.instance.client)),
        // The last page of Alerts: ids, type words and times only; cleared at log out.
        alertsCacheProvider.overrideWithValue(FileAlertsCache(File('${Directory.systemTemp.path}/fmw_alerts_cache.json'))),
        alertPrefsProvider.overrideWithValue(FileAlertPrefs(File('${Directory.systemTemp.path}/fmw_alert_prefs.json'))),
        // Slice 5b-2 puts the Firebase gateway here. Until then alerts read as off and no token is sent.
        pushGatewayProvider.overrideWithValue(_pushGateway()),
        crashReporterProvider.overrideWithValue(reporter),
      ],
      child: const FmwApp(),
    ),
  );
}
