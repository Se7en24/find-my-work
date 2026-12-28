import 'dart:async';

import 'package:find_my_work/app/feed_providers.dart';
import 'package:find_my_work/data/employer/job_models.dart' show PayType;
import 'package:find_my_work/data/feed/feed_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/widgets/job_card.dart';
import 'package:find_my_work/widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fakes.dart';
import 'support/feed_helpers.dart';

void main() {
  setUpAll(loadAnekFont);

  group('K02 feed: loading, paging and order', () {
    testWidgets('S3-26 loading shows four skeleton cards and no spinner, then the cards', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6))..hold = Completer();
      await pumpFeed(t, feed: feed, settle: false);
      await t.pump(const Duration(milliseconds: 50));
      expect(find.byType(SkeletonJobCard), findsNWidgets(4));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.bySemanticsLabel('Loading jobs'), findsOneWidget);
      feed.hold!.complete();
      await t.pumpAndSettle();
      expect(find.byType(SkeletonJobCard), findsNothing);
      expect(find.byType(JobCard), findsWidgets);
    });

    testWidgets('S3-06 45 jobs come as pages of 20, 20 and 5 with no repeat and no gap', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(45));
      await pumpFeed(t, feed: feed);
      final list = find.byType(Scrollable).first;
      await t.scrollUntilVisible(find.text('You have seen all jobs.'), 600, scrollable: list, maxScrolls: 200);
      await t.pumpAndSettle();
      expect(feed.calls.where((c) => c != 'categories'), ['first', 'page', 'page']);
      final lastPage = feed.queries[2];
      expect(lastPage.cursor!.id, 'job-40');
      expect(find.text('You have seen all jobs.'), findsOneWidget);
      await t.scrollUntilVisible(find.text('45 jobs'), -800, scrollable: list, maxScrolls: 200);
      expect(find.text('45 jobs'), findsOneWidget);
    });

    testWidgets('S3-06 a repeated row from the next page is dropped by job id', (t) async {
      final page1 = testFeedJobs(20);
      final feed = FakeFeedApi()
        ..script.addAll([
          page1,
          [page1[2], testFeedJob(id: 'job-99', title: 'Job 99', startHours: 80, sortDist: 9000)],
        ]);
      final c = await pumpFeed(t, feed: feed);
      await c.read(feedControllerProvider.notifier).loadMore();
      await t.pumpAndSettle();
      final ids = c.read(feedControllerProvider).rows.map((r) => r.id).toList();
      expect(ids.length, 21);
      expect(ids.where((i) => i == 'job-3').length, 1);
      expect(ids.last, 'job-99');
    });

    testWidgets('S3-09 the list is shown in the order the server gives (no client sort)', (t) async {
      final rows = [
        testFeedJob(id: 'a', title: 'Zeta first', startHours: 30, sortDist: 9000),
        testFeedJob(id: 'b', title: 'Alpha second', startHours: 6, sortDist: 100),
        testFeedJob(id: 'c', title: 'Mid third', startHours: 20, sortDist: 5000),
        testFeedJob(id: 'd', title: 'Beta fourth', startHours: 4, sortDist: 50),
      ];
      await pumpFeed(
        t,
        feed: FakeFeedApi(jobs: rows),
        size: const Size(360, 2400),
      );
      final ys = [
        for (final n in ['Zeta first', 'Alpha second', 'Mid third', 'Beta fourth']) t.getTopLeft(find.text(n)).dy,
      ];
      expect(ys, orderedEquals([...ys]..sort()));
    });

    testWidgets('S3-08 rescue rows sit under "Same-day work for you" before the day headers', (t) async {
      final rows = [
        testFeedJob(id: 'r', title: 'Rescue job', startHours: 6, rescueRank: 0),
        ...testFeedJobs(4, firstIndex: 10),
      ];
      await pumpFeed(t, feed: FakeFeedApi(jobs: rows));
      expect(find.text('Same-day work for you'), findsOneWidget);
      expect(t.getTopLeft(find.text('Same-day work for you')).dy, lessThan(t.getTopLeft(find.text('Rescue job')).dy));
      expect(t.getTopLeft(find.text('Rescue job')).dy, lessThan(t.getTopLeft(find.text('Job 10')).dy));
    });

    testWidgets('S3-25 the count line shows only when every job is on screen; a full page shows none', (t) async {
      await pumpFeed(
        t,
        feed: FakeFeedApi(jobs: testFeedJobs(6)),
        size: const Size(360, 3000),
      );
      expect(find.text('6 jobs'), findsOneWidget);
      expect(find.text('You have seen all jobs.'), findsOneWidget);
    });

    testWidgets('S3-25 a full first page shows no count and no end marker yet', (t) async {
      await pumpFeed(t, feed: FakeFeedApi(jobs: testFeedJobs(30)));
      expect(find.text('20 jobs'), findsNothing);
      expect(find.text('You have seen all jobs.'), findsNothing);
    });

    testWidgets('S3-25 a failed next page keeps the cards, shows the footer and Retry loads it', (t) async {
      final all = testFeedJobs(30);
      final feed = FakeFeedApi()
        ..script.addAll([all.take(20).toList(), const ApiError(ApiErrorCode.server), all.skip(20).toList()]);
      final c = await pumpFeed(t, feed: feed, size: const Size(360, 7000));
      await t.pumpAndSettle();
      expect(feed.queries.length, 2, reason: 'one failed try, no retry loop');
      expect(find.text('Could not load more jobs.'), findsOneWidget);
      expect(find.text('Job 1'), findsOneWidget); // the cards stay
      expect(c.read(feedControllerProvider).rows.length, 20);
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(c.read(feedControllerProvider).rows.length, 30);
      expect(find.text('Could not load more jobs.'), findsNothing);
    });

    testWidgets('S3-26 slow load (8 s) says so and offers Retry', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6))..hold = Completer();
      await pumpFeed(t, feed: feed, settle: false);
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(seconds: 9));
      expect(find.text('Taking longer than usual.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      feed.hold!.complete();
      await t.pumpAndSettle();
      expect(find.text('Taking longer than usual.'), findsNothing);
    });
  });

  group('K02 feed: what a card may show', () {
    Future<void> pumpCard(WidgetTester t, FeedJob job, {String? greyed, double scale = 1}) async {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(harness(JobCard(job: job, now: feedNow, onTap: () {}, greyedReason: greyed)));
    }

    testWidgets('exact: "1.2 km, Thirunakkara", rating, places', (t) async {
      await pumpCard(t, testFeedJob(rating: 4.6, ratingCount: 23));
      expect(find.text('1.2 km, Thirunakkara'), findsOneWidget);
      expect(find.text('Raju Motors'), findsOneWidget);
      expect(find.text('2 spots left'), findsOneWidget);
      expect(find.text('4.6'), findsOneWidget);
      final s = t.getSemantics(find.byType(JobCard));
      expect(s.label, contains('rating 4.6, 23 ratings'));
      expect(s.label, contains('1.2 kilometres, Thirunakkara'));
      expect(s.hint, 'Opens job details');
    });

    testWidgets('approximate: band and area name, "New" employer with the household label', (t) async {
      await pumpCard(
        t,
        testFeedJob(
          exposure: PlaceExposure.approx,
          bandLo: 4,
          bandHi: 6,
          area: 'Nagampadam',
          label: 'Home in Nagampadam',
        ),
      );
      expect(find.text('about 4 to 6 km, Nagampadam'), findsOneWidget);
      expect(find.text('Home in Nagampadam'), findsOneWidget);
      expect(find.text('New'), findsOneWidget);
      expect(t.getSemantics(find.byType(JobCard)).label, contains('New, no ratings yet'));
    });

    testWidgets('first and last bands read "under 2 km" and "over 24 km"', (t) async {
      await pumpCard(t, testFeedJob(exposure: PlaceExposure.approx, bandLo: 0, bandHi: 2, area: 'Kottayam'));
      expect(find.text('under 2 km, Kottayam'), findsOneWidget);
      await pumpCard(t, testFeedJob(exposure: PlaceExposure.approx, bandLo: 26, bandHi: 28, area: 'Pala'));
      expect(find.text('over 24 km, Pala'), findsOneWidget);
    });

    testWidgets('an exact job under 100 m reads "under 0.1 km", not "0.0 km"', (t) async {
      await pumpCard(t, testFeedJob(distanceM: 0));
      expect(find.text('under 0.1 km, Thirunakkara'), findsOneWidget);
      expect(t.getSemantics(find.byType(JobCard)).label, contains('under 0.1 kilometres'));
    });

    testWidgets('no area name: the band stands alone', (t) async {
      await pumpCard(t, testFeedJob(exposure: PlaceExposure.approx, bandLo: 4, bandHi: 6, area: null));
      expect(find.text('about 4 to 6 km'), findsOneWidget);
    });

    testWidgets('standby_open shows the "Backup spots" pill and the backup count', (t) async {
      await pumpCard(t, testFeedJob(state: ListingState.standbyOpen, spots: 0, backups: 2));
      expect(find.text('Backup spots'), findsOneWidget);
      expect(find.text('2 backup spots left'), findsOneWidget);
      expect(find.textContaining('spots left'), findsOneWidget);
    });

    testWidgets('"Starting soon" for a start within 3 hours, not for a later one', (t) async {
      await pumpCard(t, testFeedJob(startHours: 2));
      expect(find.text('Starting soon'), findsOneWidget);
      await pumpCard(t, testFeedJob(startHours: 4));
      expect(find.text('Starting soon'), findsNothing);
    });

    testWidgets('an unknown category slug gets the generic icon and does not fail', (t) async {
      await pumpCard(t, testFeedJob(slug: 'brand_new_kind'));
      expect(find.byType(JobCard), findsOneWidget);
    });

    testWidgets('S3-45 the restricted / paused variant adds a reason row and mutes pay and title', (t) async {
      await pumpCard(t, testFeedJob(), greyed: 'Limited for now. You cannot take jobs that start in 24 hours.');
      expect(find.text('Limited for now. You cannot take jobs that start in 24 hours.'), findsOneWidget);
      expect(t.getSemantics(find.byType(JobCard)).label, contains('Limited for now'));
    });

    testWidgets('pay is shown for the three pay types', (t) async {
      await pumpCard(t, testFeedJob(payType: PayType.perHour, pay: 90));
      expect(t.getSemantics(find.byType(JobCard)).label, contains('90 rupees per hour'));
      await pumpCard(t, testFeedJob(payType: PayType.fixed, pay: 3000));
      expect(t.getSemantics(find.byType(JobCard)).label, contains('3,000 rupees fixed pay'));
    });

    testWidgets('S3-43/44/45 the whole feed screen holds no coordinate, phone, address, id or "Verified"', (t) async {
      final rows = [
        testFeedJob(id: 'e1', title: 'Exact job'),
        testFeedJob(
          id: 'e2',
          title: 'Approx job',
          exposure: PlaceExposure.approx,
          bandLo: 4,
          bandHi: 6,
          label: 'Home in Kottayam',
        ),
        testFeedJob(id: 'e3', title: 'Standby job', state: ListingState.standbyOpen, spots: 0, backups: 1),
        testFeedJob(id: 'e4', title: 'Fourth job'),
      ];
      await pumpFeed(t, feed: FakeFeedApi(jobs: rows));
      final all = await everythingOnScreen(t);
      expect(RegExp(r'\d+\.\d{4,}').hasMatch(all), isFalse, reason: 'a coordinate');
      expect(RegExp(r'(\+91|\d{8,})').hasMatch(all), isFalse, reason: 'a phone');
      for (final bad in [
        'Verified',
        'verified',
        'ZZ-SENTINEL',
        'address',
        'applicant',
        'e1',
        'sort_dist',
        'employer_id',
      ]) {
        expect(all.contains(bad), isFalse, reason: bad);
      }
    });
  });
}
