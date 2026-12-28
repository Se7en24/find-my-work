import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/core/crash_reporter.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/core/push_gateway.dart';
import 'package:find_my_work/data/feed/feed_models.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';
import 'fake_alerts.dart';
import 'fake_safety.dart';
import 'fake_work.dart';
import 'fakes.dart';

/// The whole app on fakes, optionally opened at [path].
Future<ProviderContainer> pumpWork(
  WidgetTester t, {
  FakeWorkApi? work,
  FakeFeedApi? feed,
  FakeLauncher? launcher,
  MemoryMyJobsCache? cache,
  TestClock? clock,
  AppMode mode = AppMode.seeker,
  double textScale = 1.0,
  Size size = const Size(360, 1800),
  FakeBackend? backend,
  FakeEmployerJobs? posts,
  String? path,
  Object? extra,
  CrashReporter? reporter,
  bool settle = true,
  FakeAlertsApi? alerts,
  FakePushGateway? push,
  FakeSafetyApi? safety,
}) async {
  final c = await pumpApp(
    t,
    work: work,
    feed: feed,
    launcher: launcher,
    myJobsCache: cache,
    clock: clock ?? TestClock(feedNow),
    now: feedNow,
    mode: mode,
    textScale: textScale,
    size: size,
    backend: backend,
    jobs: posts,
    reporter: reporter,
    alerts: alerts,
    push: push,
    safety: safety,
  );
  if (path != null) {
    c.read(routerProvider).push(path, extra: extra);
    if (settle) {
      await t.pumpAndSettle();
    } else {
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
    }
  }
  return c;
}

/// A detail with the caller's own state.
JobDetail detailWith({
  OwnApplication? mine,
  bool open = true,
  ListingState listing = ListingState.open,
  String jobStatus = 'open',
  double startHours = 27,
  String id = 'job-1',
}) {
  final job = testFeedJob(id: id, title: 'Wedding waiter', startHours: startHours, state: listing, spots: listing == ListingState.open ? 2 : 0, backups: 1);
  return JobDetail(
    job: job,
    description: 'Help serve guests.',
    requirements: '',
    neededCount: 2,
    backupCount: 1,
    jobStatus: jobStatus,
    applicationsOpen: open,
    mine: mine,
  );
}

/// Opens K05 for [detail].
Future<(ProviderContainer, FakeFeedApi)> openJob(
  WidgetTester t,
  JobDetail? detail, {
  FakeWorkApi? work,
  double textScale = 1.0,
  Size size = const Size(360, 800),
  FakeBackend? backend,
}) async {
  final feed = FakeFeedApi(jobs: testFeedJobs(6));
  if (detail != null) feed.details[detail.job.id] = detail;
  final c = await pumpWork(
    t,
    feed: feed,
    work: work,
    textScale: textScale,
    size: size,
    backend: backend,
    path: Routes.jobDetailPath(detail?.job.id ?? 'gone'),
    extra: detail?.job,
  );
  return (c, feed);
}

/// Every visible text and every screen reader label and hint on the page.
Future<String> screenWords(WidgetTester t) async {
  final out = StringBuffer();
  for (final w in t.widgetList<RichText>(find.byType(RichText))) {
    out.writeln(w.text.toPlainText());
  }
  final handle = t.ensureSemantics();
  await t.pump();
  for (final node in find.semantics.byPredicate((_) => true).evaluate()) {
    final d = node.getSemanticsData();
    out
      ..writeln(d.label)
      ..writeln(d.hint)
      ..writeln(d.value);
  }
  handle.dispose();
  return out.toString();
}

/// Fails when the page holds anything that looks like a phone number, a
/// coordinate, an internal id or a word the employer must never see.
Future<void> expectNothingPrivate(WidgetTester t, {List<String> also = const []}) async {
  final all = await screenWords(t);
  expect(RegExp(r'(\+91|\d{8,}|wa\.me|tel:)').hasMatch(all), isFalse, reason: 'a phone number: $all');
  expect(RegExp(r'\d+\.\d{4,}').hasMatch(all), isFalse, reason: 'a coordinate');
  for (final bad in ['Verified', 'new employer', 'trusted', 'seeker_id', 'app-1', 'cancel_kind', ...also]) {
    expect(all.contains(bad), isFalse, reason: bad);
  }
}
