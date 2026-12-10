import 'dart:io';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/employer_providers.dart';
import 'app/feed_providers.dart';
import 'app/session.dart';
import 'app/work_providers.dart';
import 'core/crash_reporter.dart';
import 'core/env.dart';
import 'data/employer/draft_store.dart';
import 'data/employer/supabase_employer_jobs.dart';
import 'data/feed/feed_cache.dart';
import 'data/feed/supabase_feed.dart';
import 'data/identity/supabase_backend.dart';
import 'data/work/local_stores.dart';
import 'data/work/supabase_work.dart';
import 'features/auth/config_error_screen.dart';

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
        crashReporterProvider.overrideWithValue(reporter),
      ],
      child: const FmwApp(),
    ),
  );
}
