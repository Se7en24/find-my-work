import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// S3-90: no mock job data or mock feed repository is left in lib/ (so the
/// release build holds none). A fake feed belongs in test/support only.
void main() {
  final files = [
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
      if (f.path.endsWith('.dart') && !f.path.contains('app_localizations')) f,
  ];

  String body(File f) => f.readAsStringSync();
  String name(File f) => f.path.split(Platform.pathSeparator).join('/');

  test('the old mock job identifiers are gone from lib/', () {
    final banned = <String, RegExp>{
      'MockData.jobs': RegExp(r'MockData\.jobs\b'),
      'MockData.myJobs': RegExp(r'MockData\.myJobs\b'),
      'class Job (the mock model)': RegExp(r'class Job\b'),
      'PayPeriod': RegExp(r'\bPayPeriod\b'),
      'the mock FeedFilter enum': RegExp(r'\bFeedFilter\b'),
      'feedProvider (the mock feed)': RegExp(r'\bfeedProvider\b'),
      'myJobsProvider': RegExp(r'\bmyJobsProvider\b'),
      'MyJob / MyJobState': RegExp(r'\bMyJob(State)?\b'),
    };
    final hits = <String>[];
    for (final f in files) {
      final text = body(f);
      banned.forEach((label, re) {
        if (re.hasMatch(text)) hits.add('${name(f)}: $label');
      });
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });

  test('none of the five old mock job titles is in lib/', () {
    const titles = [
      'Workshop helper',
      'Wedding waiter',
      'Evening delivery rider',
      'House cleaning after function',
      'Shop assistant, festival sale',
    ];
    final hits = <String>[];
    for (final f in files) {
      final text = body(f);
      for (final t in titles) {
        if (text.contains(t)) hits.add('${name(f)}: $t');
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });

  test('there is no mock or fake feed repository file in lib/', () {
    final bad = [
      for (final f in files)
        if (RegExp(
          r'(mock|fake)[_a-z]*(feed|job)|(feed|job)[_a-z]*(mock|fake)',
          caseSensitive: false,
        ).hasMatch(name(f).split('/').last))
          name(f),
    ];
    expect(bad, isEmpty);
    // The one placeholder-data file holds applicants and alerts only.
    final mock = File('lib/data/mock_data.dart').readAsStringSync();
    expect(mock.contains('Job('), isFalse);
    expect(mock.contains('FeedJob'), isFalse);
  });

  test('the feed screen and the detail screen do not import the placeholder data', () {
    for (final p in [
      'lib/features/seeker/jobs_screen.dart',
      'lib/features/seeker/job_detail_screen.dart',
      'lib/app/feed_providers.dart',
      'lib/features/seeker/my_jobs_screen.dart',
    ]) {
      expect(File(p).readAsStringSync().contains('mock_data'), isFalse, reason: p);
    }
  });

  test('no OS location permission is asked for by any slice 3 file, and the manifests have none (S3-71)', () {
    for (final f in files) {
      final t = body(f);
      expect(t.contains('Geolocator'), isFalse, reason: name(f));
      expect(t.contains('requestPermission'), isFalse, reason: name(f));
    }
    for (final m in [
      'android/app/src/main/AndroidManifest.xml',
      'android/app/src/debug/AndroidManifest.xml',
      'android/app/src/profile/AndroidManifest.xml',
    ]) {
      final f = File(m);
      if (f.existsSync()) {
        final t = f.readAsStringSync();
        expect(t.contains('ACCESS_FINE_LOCATION'), isFalse, reason: m);
        expect(t.contains('ACCESS_COARSE_LOCATION'), isFalse, reason: m);
      }
    }
  });

  test('S3-50 the feed code never sends the job text, a label or a coordinate to the log or the crash reporter', () {
    // reportCaught takes the error only; the feed files must not print.
    for (final p in [
      'lib/app/feed_providers.dart',
      'lib/data/feed/supabase_feed.dart',
      'lib/data/feed/feed_cache.dart',
      'lib/features/seeker/jobs_screen.dart',
      'lib/features/seeker/job_detail_screen.dart',
    ]) {
      final t = File(p).readAsStringSync();
      expect(RegExp(r'\b(print|debugPrint|log)\(').hasMatch(t), isFalse, reason: p);
    }
  });
}
