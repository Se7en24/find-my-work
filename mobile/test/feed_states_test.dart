import 'dart:async';

import 'package:find_my_work/app/feed_providers.dart';
import 'package:find_my_work/app/session.dart';
import 'package:find_my_work/data/employer/job_models.dart' show PayType;
import 'package:find_my_work/data/feed/feed_cache.dart';
import 'package:find_my_work/data/feed/feed_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/features/me/setup_screen.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:find_my_work/widgets/fmw_chip.dart';
import 'package:find_my_work/widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fakes.dart';
import 'support/feed_helpers.dart';

const _net = ApiError(ApiErrorCode.network);

/// The cache key the feed uses for the default area, distance and filters.
String keyFor({FeedFilters f = FeedFilters.none, int area = 1, int km = 10}) => '$area|$km|${f.key}';

FmwFilterChip chip(WidgetTester t, String label) => t.widget<FmwFilterChip>(find.widgetWithText(FmwFilterChip, label));

void main() {
  setUpAll(loadAnekFont);

  group('thin supply (S3-20 to S3-23, UX 2.18.4)', () {
    testWidgets('T1: no jobs anywhere is calm and honest, with Refresh and Change area, and no alert or save action', (
      t,
    ) async {
      final feed = FakeFeedApi();
      await pumpFeed(t, feed: feed);
      expect(find.text('No jobs open right now'), findsOneWidget);
      expect(find.text('Employers add jobs through the week.'), findsOneWidget);
      expect(find.text('Refresh'), findsOneWidget);
      expect(find.text('Change area'), findsWidgets);
      expect(feed.farCalls, 1);
      final all = await everythingOnScreen(t);
      for (final bad in ['Alert me', 'Save search', 'Saved', 'more jobs are coming', 'Sorry']) {
        expect(all.contains(bad), isFalse, reason: bad);
      }
      feed.jobs = testFeedJobs(5);
      await t.tap(find.text('Refresh'));
      await t.pumpAndSettle();
      expect(find.text('Job 1'), findsOneWidget);
    });

    testWidgets('T2: nothing in range, jobs farther away: the block, the section header and the cards', (t) async {
      final feed = FakeFeedApi(far: testFeedJobs(2, firstIndex: 40));
      await pumpFeed(t, feed: feed, size: const Size(360, 2400));
      expect(find.text('0 jobs'), findsOneWidget);
      expect(find.text('No jobs close to you right now'), findsOneWidget);
      expect(find.text('Farther away'), findsOneWidget);
      expect(find.text('Jobs within 50 km. Check the travel cost before you apply.'), findsOneWidget);
      expect(find.text('Job 40'), findsOneWidget);
      expect(find.text('No jobs open right now'), findsNothing);
      final far = feed.queries.last;
      expect(far.radiusM, 50000);
      expect(far.beyondM, 10000);
      expect(far.limit, 5);
    });

    for (final n in [1, 2, 3]) {
      testWidgets('T3: $n in range shows the exact count, then "Farther away"', (t) async {
        final feed = FakeFeedApi(jobs: testFeedJobs(n), far: testFeedJobs(2, firstIndex: 40));
        await pumpFeed(t, feed: feed, size: const Size(360, 2400));
        expect(find.text(n == 1 ? '1 job' : '$n jobs'), findsOneWidget);
        expect(find.text('Farther away'), findsOneWidget);
        expect(t.getTopLeft(find.text('Farther away')).dy, greaterThan(t.getTopLeft(find.text('Job 1')).dy));
        expect(find.text('You have seen all jobs.'), findsOneWidget);
        expect(feed.farCalls, 1);
      });
    }

    testWidgets('S3-20 four or more in range: no extra call and no "Farther away"', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(4), far: testFeedJobs(2, firstIndex: 40));
      await pumpFeed(t, feed: feed);
      expect(feed.farCalls, 0);
      expect(find.text('Farther away'), findsNothing);
    });

    testWidgets('a distance the worker chose is respected: no extra call', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(2), far: testFeedJobs(2, firstIndex: 40));
      final c = await pumpFeed(t, feed: feed, settle: false);
      await t.pumpAndSettle();
      c.read(feedFiltersProvider.notifier).set(const FeedFilters(distanceKm: 25));
      await t.pumpAndSettle();
      expect(feed.farCalls, 1, reason: 'only the first default-distance load made one');
      final last = feed.queries.last;
      expect(last.radiusM, 25000);
      expect(last.beyondM, isNull);
    });

    testWidgets('the extra call keeps the active filters', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(1), far: testFeedJobs(1, firstIndex: 40));
      final c = await pumpFeed(t, feed: feed);
      c
          .read(feedFiltersProvider.notifier)
          .set(const FeedFilters(categories: {'delivery'}, payType: PayType.perDay, payMin: 500));
      await t.pumpAndSettle();
      final far = feed.queries.lastWhere((q) => q.beyondM != null);
      expect(far.categories, ['delivery']);
      expect(far.payType, PayType.perDay);
      expect(far.payMin, 500);
    });

    testWidgets('a failed extra call leaves the section out, shows no error and is not cached', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(2))..farError = const ApiError(ApiErrorCode.server);
      final cache = MemoryFeedCache();
      await pumpFeed(t, feed: feed, cache: cache);
      expect(find.text('2 jobs'), findsOneWidget);
      expect(find.text('Farther away'), findsNothing);
      expect(find.textContaining('could not'), findsNothing);
      expect(cache.entries, isEmpty, reason: 'a partial answer is never saved');
    });

    testWidgets('T4: a chosen distance with nothing in range offers Show farther and shows nothing by itself', (
      t,
    ) async {
      final feed = FakeFeedApi(far: testFeedJobs(2, firstIndex: 40));
      final c = await pumpFeed(t, feed: feed);
      c.read(feedFiltersProvider.notifier).set(const FeedFilters(distanceKm: 5));
      await t.pumpAndSettle();
      expect(find.text('No jobs within 5 km'), findsOneWidget);
      expect(find.text('Jobs may be open farther away.'), findsOneWidget);
      expect(find.text('Job 40'), findsNothing);
      await t.tap(find.text('Show farther'));
      await t.pumpAndSettle();
      expect(c.read(feedFiltersProvider).distanceKm, 50);
      expect(feed.queries.last.radiusM, 50000);
    });

    testWidgets('T5: filters that hide everything say "No jobs match" and Clear all brings the list back', (t) async {
      final feed = FakeFeedApi();
      final c = await pumpFeed(t, feed: feed);
      c.read(feedFiltersProvider.notifier).set(const FeedFilters(categories: {'cleaning'}));
      await t.pumpAndSettle();
      expect(find.text('No jobs match'), findsOneWidget);
      expect(find.text('Try fewer filters.'), findsOneWidget);
      expect(find.text('See the next 7 days'), findsNothing);
      feed.jobs = testFeedJobs(5);
      await t.tap(find.text('Clear all').last);
      await t.pumpAndSettle();
      expect(c.read(feedFiltersProvider), FeedFilters.none);
      expect(find.text('Job 1'), findsOneWidget);
    });

    testWidgets('T5 with Today selected also offers "See the next 7 days"', (t) async {
      final c = await pumpFeed(t, feed: FakeFeedApi());
      c.read(feedFiltersProvider.notifier).set(const FeedFilters(day: DayChoice.today));
      await t.pumpAndSettle();
      await t.tap(find.text('See the next 7 days'));
      await t.pumpAndSettle();
      expect(c.read(feedFiltersProvider).day, DayChoice.next7);
    });
  });

  group('chips (UX 2.18.2)', () {
    testWidgets('S3-10 the day chips are one choice at a time and send IST days', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6));
      await pumpFeed(t, feed: feed);
      await t.tap(find.widgetWithText(FmwFilterChip, 'Today'));
      await t.pumpAndSettle();
      expect(feed.queries.last.dateFrom, '2026-11-22');
      expect(feed.queries.last.dateTo, '2026-11-22');
      expect(chip(t, 'Today').selected, isTrue);
      await t.tap(find.widgetWithText(FmwFilterChip, 'Tomorrow'));
      await t.pumpAndSettle();
      expect(chip(t, 'Today').selected, isFalse);
      expect(feed.queries.last.dateFrom, '2026-11-23');
      await t.tap(find.widgetWithText(FmwFilterChip, 'Next 7 days'));
      await t.pumpAndSettle();
      expect((feed.queries.last.dateFrom, feed.queries.last.dateTo), ('2026-11-22', '2026-11-28'));
      await t.tap(find.widgetWithText(FmwFilterChip, 'Next 7 days'));
      await t.pumpAndSettle();
      expect(feed.queries.last.dateFrom, isNull);
    });

    testWidgets('S3-10 at 23:50 IST and at 00:10 IST the chips still mean the Kottayam day', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6));
      final clock = TestClock(DateTime.utc(2026, 11, 22, 18, 20)); // 23:50 IST on the 22nd
      await pumpFeed(t, feed: feed, clock: clock);
      await t.tap(find.widgetWithText(FmwFilterChip, 'Today'));
      await t.pumpAndSettle();
      expect(feed.queries.last.dateFrom, '2026-11-22');
      clock.now = DateTime.utc(2026, 11, 22, 18, 40); // 00:10 IST on the 23rd
      await t.tap(find.widgetWithText(FmwFilterChip, 'Today'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FmwFilterChip, 'Today'));
      await t.pumpAndSettle();
      expect(feed.queries.last.dateFrom, '2026-11-23');
    });

    testWidgets('Work type and Within chips open the sheet at their group; Filters shows its count', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6));
      final c = await pumpFeed(t, feed: feed, size: const Size(360, 560));
      expect(find.text('Within 10 km'), findsOneWidget);
      await t.tap(find.widgetWithText(FmwFilterChip, 'Work type'));
      await t.pumpAndSettle();
      expect(find.text('Filter jobs'), findsOneWidget);
      expect(t.getRect(find.text('Type of work')).bottom, lessThan(560));
      expect(t.getRect(find.text('Type of work')).top, greaterThan(0));
      await t.tap(find.bySemanticsLabel('Close filters'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.widgetWithText(FmwFilterChip, 'Within 10 km'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FmwFilterChip, 'Within 10 km'));
      await t.pumpAndSettle();
      expect(t.getRect(find.text('Distance').first).bottom, lessThan(560));
      await t.tap(find.bySemanticsLabel('Close filters'));
      await t.pumpAndSettle();
      c
          .read(feedFiltersProvider.notifier)
          .set(const FeedFilters(day: DayChoice.today, categories: {'delivery', 'cleaning'}));
      await t.pumpAndSettle();
      expect(find.text('Filters 2'), findsOneWidget);
      expect(chip(t, 'Filters 2').selected, isTrue);
      expect(find.text('Cleaning helper +1'), findsOneWidget);
    });

    testWidgets('S3-15 filters survive refresh and paging, and log out clears them and the saved list', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(30));
      final cache = MemoryFeedCache();
      final c = await pumpFeed(t, feed: feed, cache: cache);
      c.read(feedFiltersProvider.notifier).set(const FeedFilters(day: DayChoice.next7, categories: {'delivery'}));
      await t.pumpAndSettle();
      await c.read(feedControllerProvider.notifier).refresh();
      await c.read(feedControllerProvider.notifier).loadMore();
      await t.pumpAndSettle();
      final after = feed.queries.skip(feed.queries.length - 3);
      expect(after.every((q) => q.dateFrom == '2026-11-22' && q.categories.contains('delivery')), isTrue);
      await c.read(sessionProvider.notifier).logout();
      await t.pumpAndSettle();
      expect(c.read(feedFiltersProvider), FeedFilters.none);
      expect(cache.clears, greaterThan(0));
    });

    testWidgets(
      'the distance chip returns to the profile distance on a new launch (a 15 km profile is one extra chip)',
      (t) async {
        await pumpFeed(
          t,
          feed: FakeFeedApi(jobs: testFeedJobs(6)),
          backend: FakeBackend(me: meWith(radiusKm: 15)),
        );
        expect(find.text('Within 15 km'), findsOneWidget);
      },
    );
  });

  group('saved list, offline and errors (S3-60, S3-61, UX 2.18.5)', () {
    CachedFeed saved({required Duration age, List<FeedJob>? rows}) =>
        CachedFeed(savedAt: feedNow.subtract(age), rows: rows ?? testFeedJobs(5, firstIndex: 70));

    testWidgets('S3-61 a list younger than 10 minutes paints at once and a quiet refresh replaces it', (t) async {
      final cache = MemoryFeedCache()
        ..user = 'u1'
        ..entries[keyFor()] = saved(age: const Duration(minutes: 2));
      final feed = FakeFeedApi(jobs: testFeedJobs(5))..hold = Completer();
      await pumpFeed(t, feed: feed, cache: cache, settle: false);
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Job 70'), findsOneWidget);
      expect(find.byType(SkeletonJobCard), findsNothing);
      expect(find.textContaining('offline'), findsNothing);
      feed.hold!.complete();
      await t.pumpAndSettle();
      expect(find.text('Job 70'), findsNothing);
      expect(find.text('Job 1'), findsOneWidget);
    });

    testWidgets('S3-61 an older list shows a skeleton, and is used only when the call fails', (t) async {
      final cache = MemoryFeedCache()
        ..user = 'u1'
        ..entries[keyFor()] = saved(age: const Duration(minutes: 30));
      final feed = FakeFeedApi(jobs: testFeedJobs(5))..hold = Completer();
      await pumpFeed(t, feed: feed, cache: cache, settle: false);
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(SkeletonJobCard), findsNWidgets(4));
      expect(find.text('Job 70'), findsNothing);
      feed.hold!.complete();
      await t.pumpAndSettle();
      expect(find.text('Job 1'), findsOneWidget);
    });

    testWidgets(
      'S3-60 offline with a saved list: the list, the banner with its age, and cards that already started are dropped',
      (t) async {
        final rows = [...testFeedJobs(5, firstIndex: 70), testFeedJob(id: 'old', title: 'Started job', startHours: -1)];
        final cache = MemoryFeedCache()
          ..user = 'u1'
          ..entries[keyFor()] = saved(age: const Duration(minutes: 30), rows: rows);
        final feed = FakeFeedApi()..script.add(_net);
        await pumpFeed(t, feed: feed, cache: cache);
        expect(find.text('Saved list from 30 minutes ago. You are offline.'), findsOneWidget);
        expect(find.text('Job 70'), findsOneWidget);
        expect(find.text('Started job'), findsNothing);
      },
    );

    testWidgets('S3-60 a list older than 24 hours is not shown: the offline state shows instead', (t) async {
      final cache = MemoryFeedCache()
        ..user = 'u1'
        ..entries[keyFor()] = saved(age: const Duration(hours: 25));
      await pumpFeed(t, feed: FakeFeedApi()..script.add(_net), cache: cache);
      expect(find.text('Job 70'), findsNothing);
      expect(find.text('No internet'), findsOneWidget);
    });

    testWidgets('S3-60 a good first page is saved, a failed one is not', (t) async {
      final cache = MemoryFeedCache();
      await pumpFeed(t, feed: FakeFeedApi()..script.add(const ApiError(ApiErrorCode.server)), cache: cache);
      expect(cache.entries, isEmpty);
      final cache2 = MemoryFeedCache();
      await pumpFeed(
        t,
        feed: FakeFeedApi(jobs: testFeedJobs(6)),
        cache: cache2,
      );
      expect(cache2.entries.keys.single, keyFor());
      expect(cache2.entries.values.single.rows.length, 6);
    });

    testWidgets('offline with nothing saved: "No internet"; Retry loads, then "Back online" shows for two seconds', (
      t,
    ) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6))..script.add(_net);
      await pumpFeed(t, feed: feed);
      expect(find.text('No internet'), findsOneWidget);
      expect(find.text('Connect to see jobs near you.'), findsOneWidget);
      await t.tap(find.text('Retry'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Back online'), findsOneWidget);
      expect(find.text('Job 1'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      expect(find.text('Back online'), findsNothing);
    });

    testWidgets('a server error with nothing saved: "We could not load jobs" and Retry', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6))..script.add(const ApiError(ApiErrorCode.server));
      await pumpFeed(t, feed: feed);
      expect(find.text('We could not load jobs'), findsOneWidget);
      expect(find.text('Your area and filters are saved. Try again.'), findsOneWidget);
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(find.text('Job 1'), findsOneWidget);
    });

    testWidgets('pull to refresh replaces the list in place; a failed refresh keeps it and offers Retry', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6));
      await pumpFeed(t, feed: feed);
      feed.jobs = testFeedJobs(6, firstIndex: 20);
      await t.fling(find.byType(CustomScrollView).first, const Offset(0, 400), 1200);
      await t.pumpAndSettle();
      expect(find.text('Job 20'), findsOneWidget);
      expect(find.text('Job 1'), findsNothing);

      feed.script.add(const ApiError(ApiErrorCode.server));
      await t.fling(find.byType(CustomScrollView).first, const Offset(0, 400), 1200);
      await t.pumpAndSettle();
      expect(find.text('We could not refresh. Your list is still here.'), findsOneWidget);
      expect(find.text('Job 20'), findsOneWidget);
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(find.text('We could not refresh. Your list is still here.'), findsNothing);
    });
  });

  group('area and setup (S3-24, S3-72)', () {
    testWidgets(
      'no saved area: "Choose your area" opens the picker; after a pick the area is saved and the feed loads',
      (t) async {
        final feed = FakeFeedApi(jobs: testFeedJobs(6));
        final backend = FakeBackend(me: meWith(areaId: null));
        await pumpFeed(t, feed: feed, backend: backend);
        expect(find.text('Choose your area'), findsOneWidget);
        expect(feed.queries, isEmpty, reason: 'no call without an area');
        await t.tap(find.text('Choose area'));
        await t.pumpAndSettle();
        await t.tap(find.text('Pala'));
        await t.pumpAndSettle();
        await t.tap(find.text('Save area'));
        await t.pumpAndSettle();
        expect(feed.lastArea, 3);
        expect(feed.queries.single.areaId, 3);
        expect(find.text('Job 1'), findsOneWidget);
        expect(find.text('Area changed to Pala.'), findsOneWidget);
      },
    );

    testWidgets('Change area: current area chosen, Save off until another is chosen, then the feed reloads for it', (
      t,
    ) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6));
      await pumpFeed(t, feed: feed);
      expect(find.text('Near Kottayam'), findsOneWidget);
      await t.tap(find.text('Change area').first);
      await t.pumpAndSettle();
      expect(find.text('Change your area'), findsOneWidget);
      expect(
        find.text('Jobs are measured from the middle of your area. We never use your exact location.'),
        findsOneWidget,
      );
      expect(find.text('Choose a different area to save.'), findsOneWidget);
      expect(t.widget<FmwButton>(find.widgetWithText(FmwButton, 'Save area')).onPressed, isNull);
      await t.tap(find.text('Pala'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save area'));
      await t.pumpAndSettle();
      expect(feed.lastArea, 3);
      expect(find.text('Near Pala'), findsOneWidget);
      expect(find.text('Area changed to Pala.'), findsOneWidget);
      final q = feed.queries.last;
      expect(q.areaId, 3);
      expect(q.toParams().keys, isNot(contains('p_lat')));
    });

    testWidgets('a failed save keeps the old area and shows the shared message', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6))..setAreaError = _net;
      await pumpFeed(t, feed: feed);
      await t.tap(find.text('Change area').first);
      await t.pumpAndSettle();
      await t.tap(find.text('Pala'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save area'));
      await t.pumpAndSettle();
      expect(find.text('Change your area'), findsOneWidget);
      expect(find.text('No internet. Your details are still here. Connect and try again.'), findsOneWidget);
      expect(feed.queries.every((q) => q.areaId == 1), isTrue);
    });

    testWidgets('S3-03 no worker profile (SEEKER_PROFILE_REQUIRED) opens the one-time setup', (t) async {
      final feed = FakeFeedApi()..script.add(const ApiError(ApiErrorCode.seekerProfileRequired));
      await pumpFeed(t, feed: feed);
      expect(find.text('Set up finding work'), findsOneWidget);
      await t.tap(find.text('Start setup'));
      await t.pumpAndSettle();
      expect(find.byType(SetupScreen), findsOneWidget);
    });
  });

  group('text at 200 percent and 360 dp (2.18.10 item 19)', () {
    testWidgets('loaded, thin supply, empty, filtered and error states lay out without overflow', (t) async {
      final rows = [
        testFeedJob(
          id: 'a',
          title: 'Wedding waiter and serving staff for a big family function',
          pay: 12500,
          rating: 4.6,
          ratingCount: 23,
          startHours: 2,
        ),
        testFeedJob(
          id: 'b',
          title: 'Night watch',
          exposure: PlaceExposure.approx,
          bandLo: 24,
          bandHi: 26,
          area: 'Changanassery town centre',
          label: 'Home in Changanassery town centre',
          state: ListingState.standbyOpen,
          spots: 0,
          backups: 3,
        ),
      ];
      final states = <Future<void> Function()>[];
      Future<void> run(FakeFeedApi feed, [FeedFilters? f]) async {
        final c = await pumpFeed(t, feed: feed, textScale: 2.0);
        if (f != null) {
          c.read(feedFiltersProvider.notifier).set(f);
          await t.pumpAndSettle();
        }
        expect(t.takeException(), isNull);
        // The area name keeps a readable width at 200 percent (it once broke letter by letter).
        if (find.text('Near Kottayam').evaluate().isNotEmpty) {
          expect(t.getSize(find.text('Near Kottayam')).width, greaterThan(170));
        }
        await t.pumpWidget(const SizedBox());
      }

      states
        ..add(() => run(FakeFeedApi(jobs: rows, far: rows)))
        ..add(() => run(FakeFeedApi(far: rows)))
        ..add(() => run(FakeFeedApi()))
        ..add(() => run(FakeFeedApi(), const FeedFilters(day: DayChoice.today)))
        ..add(() => run(FakeFeedApi(), const FeedFilters(distanceKm: 5)))
        ..add(() => run(FakeFeedApi()..script.add(_net)))
        ..add(() => run(FakeFeedApi()..script.add(const ApiError(ApiErrorCode.server))));
      for (final s in states) {
        await s();
      }
    });
  });
}
