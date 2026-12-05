import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:find_my_work/app/feed_providers.dart';
import 'package:find_my_work/app/providers.dart';
import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/app/session.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/core/theme.dart';
import 'package:find_my_work/data/feed/feed_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/features/seeker/job_detail_screen.dart';
import 'package:find_my_work/l10n/app_localizations.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:find_my_work/widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers.dart';
import 'support/fakes.dart';
import 'support/feed_helpers.dart';

class _Tiles extends TileProvider {
  _Tiles(this.image);
  final ImageProvider image;

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) => image;
}

final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

/// Pumps only the detail screen (real providers, fake feed, fake tiles) so the
/// map can be tested without the network.
Future<ProviderContainer> pumpDetail(
  WidgetTester t, {
  required FakeFeedApi feed,
  required String jobId,
  FeedJob? card,
  double textScale = 1.0,
  ImageProvider? tiles,
  Size size = const Size(360, 800),
  bool settle = true,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
    t.platformDispatcher.clearTextScaleFactorTestValue();
  });
  final backend = FakeBackend(me: testMe());
  feed.backend = backend;
  final container = ProviderContainer(
    overrides: [
      nowProvider.overrideWithValue(feedNow),
      clockProvider.overrideWithValue(() => feedNow),
      authRepositoryProvider.overrideWithValue(backend),
      identityApiProvider.overrideWithValue(backend),
      feedApiProvider.overrideWithValue(feed),
    ],
  );
  addTearDown(container.dispose);
  await container.read(sessionProvider.notifier).refresh();
  final router = GoRouter(
    initialLocation: Routes.jobDetailPath(jobId),
    routes: [
      GoRoute(
        path: Routes.jobs,
        builder: (_, _) => const Scaffold(body: Text('JOBS LIST')),
      ),
      GoRoute(
        path: Routes.jobDetail,
        builder: (_, s) => JobDetailScreen(
          jobId: s.pathParameters['id']!,
          card: card,
          tileProvider: _Tiles(tiles ?? MemoryImage(_png)),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: router,
        theme: buildFmwTheme(AppMode.seeker),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  if (settle) await t.pumpAndSettle();
  return container;
}

void main() {
  setUpAll(loadAnekFont);

  final exact = testFeedJob(id: 'x1', title: 'Workshop helper', rating: 4.6, ratingCount: 23, startHours: 2);
  final approx = testFeedJob(
    id: 'a1',
    title: 'Wedding waiter',
    exposure: PlaceExposure.approx,
    bandLo: 4,
    bandHi: 6,
    area: 'Nagampadam',
    label: 'Home in Nagampadam',
    startHours: 27,
    lengthHours: 9,
  );

  FakeFeedApi feedWith(FeedJob job, {JobDetail? detail}) =>
      FakeFeedApi()..details[job.id] = detail ?? testDetail(job, businessType: job.isApproximate ? null : 'workshop');

  group('K05 job detail (UX 2.18.7)', () {
    testWidgets('loading from a card shows the card fields at once and skeleton lines for the rest', (t) async {
      final feed = feedWith(exact)..holdDetail = Completer();
      await pumpDetail(t, feed: feed, jobId: 'x1', card: exact, settle: false);
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Workshop helper'), findsOneWidget);
      expect(find.text('Raju Motors'), findsOneWidget);
      expect(find.byType(SkeletonBox), findsWidgets);
      expect(find.text('Applying opens soon.'), findsOneWidget);
      feed.holdDetail!.complete();
      await t.pumpAndSettle();
      expect(find.text('Help at the counter.'), findsOneWidget);
    });

    testWidgets('loading with no card shows a skeleton and nothing else', (t) async {
      final feed = feedWith(exact)..holdDetail = Completer();
      await pumpDetail(t, feed: feed, jobId: 'x1', settle: false);
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(SkeletonJobCard), findsOneWidget);
      expect(find.text('Workshop helper'), findsNothing);
      feed.holdDetail!.complete();
      await t.pumpAndSettle();
      expect(find.text('Workshop helper'), findsOneWidget);
    });

    testWidgets('exact business: one point, distance to 100 m, "Landmark and directions" lock, business type, rating', (
      t,
    ) async {
      await pumpDetail(t, feed: feedWith(exact), jobId: 'x1', card: exact);
      expect(find.byType(MarkerLayer), findsOneWidget);
      expect(find.byType(CircleLayer), findsNothing);
      expect(find.text('Near Thirunakkara'), findsOneWidget);
      expect(find.text('1.2 km from your area'), findsOneWidget);
      expect(find.text('Distance is from the middle of Kottayam.'), findsOneWidget, reason: 'the worker area');
      expect(find.text('Landmark and directions after you are confirmed'), findsOneWidget);
      expect(find.text('Workshop'), findsNWidgets(2)); // under the name and in the Employer block
      expect(find.text('Starting soon'), findsOneWidget);
      expect(find.text('6 hours'), findsOneWidget);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      expect(find.text('Under 1 km. You can walk it.'), findsNothing);
    });

    testWidgets('a business under 1 km adds the walking line', (t) async {
      final near = testFeedJob(id: 'n1', distanceM: 700, bandLo: 0, bandHi: 2);
      await pumpDetail(t, feed: feedWith(near), jobId: 'n1', card: near);
      expect(find.text('Under 1 km. You can walk it.'), findsOneWidget);
      expect(find.text('0.7 km from your area'), findsOneWidget);
    });

    testWidgets('approximate: a 750 m circle, no pin in the middle, the band, the lock lines and the privacy line', (
      t,
    ) async {
      await pumpDetail(t, feed: feedWith(approx), jobId: 'a1', card: approx);
      final layer = t.widget<CircleLayer>(find.byType(CircleLayer));
      expect(layer.circles.single.radius, 750);
      expect(layer.circles.single.useRadiusInMeter, isTrue);
      expect(find.byType(MarkerLayer), findsNothing);
      expect(find.text('Area near Nagampadam'), findsOneWidget);
      expect(find.text('The place is somewhere in this area.'), findsOneWidget);
      expect(find.text('about 4 to 6 km from your area'), findsOneWidget);
      expect(find.text('Distance is from the middle of Kottayam.'), findsOneWidget);
      expect(find.text('Exact address after you are confirmed'), findsOneWidget);
      expect(find.text("This keeps the employer's home private."), findsOneWidget);
      expect(find.text('Ends tomorrow at 9 PM'), findsNothing);
      expect(find.text('9 hours'), findsOneWidget);
    });

    testWidgets('the map is one screen-reader sentence and lock rows read "Locked."', (t) async {
      final h = t.ensureSemantics();
      await pumpDetail(t, feed: feedWith(approx), jobId: 'a1', card: approx);
      expect(find.bySemanticsLabel('Map. Area near Nagampadam. The place is somewhere in this area.'), findsOneWidget);
      expect(find.bySemanticsLabel('Locked. Exact address after you are confirmed'), findsOneWidget);
      expect(find.bySemanticsLabel('Locked. Phone numbers are shared after you are confirmed.'), findsOneWidget);
      h.dispose();
    });

    testWidgets('a job that ends after midnight says when', (t) async {
      final late = testFeedJob(id: 'l1', startHours: 12, lengthHours: 7);
      await pumpDetail(t, feed: feedWith(late), jobId: 'l1', card: late);
      expect(find.textContaining('Ends tomorrow at'), findsOneWidget);
    });

    testWidgets('S3-28 if the tiles fail the map becomes "Map not available." and the place text still shows', (
      t,
    ) async {
      await pumpDetail(
        t,
        feed: feedWith(approx),
        jobId: 'a1',
        card: approx,
        tiles: MemoryImage(Uint8List.fromList([1, 2, 3])),
      );
      await t.pumpAndSettle();
      expect(find.text('Map not available.'), findsOneWidget);
      expect(find.text('Area near Nagampadam'), findsOneWidget);
      expect(find.text('about 4 to 6 km from your area'), findsOneWidget);
      expect(find.text('Exact address after you are confirmed'), findsOneWidget);
    });

    testWidgets('S3-33 a standby-open job explains standby in one sentence', (t) async {
      final standby = testFeedJob(id: 's1', state: ListingState.standbyOpen, spots: 0, backups: 2);
      await pumpDetail(
        t,
        feed: feedWith(standby, detail: testDetail(standby, needed: 3, backupCount: 3)),
        jobId: 's1',
        card: standby,
      );
      expect(
        find.text('All places are taken. Backup spots are open. Backups are called if a place opens.'),
        findsOneWidget,
      );
      expect(find.text('3 workers needed. 0 spots left.'), findsOneWidget);
      expect(find.text('2 backup spots left.'), findsOneWidget);
    });

    testWidgets('places for an open job; Good to know chips; About the job', (t) async {
      await pumpDetail(t, feed: feedWith(exact), jobId: 'x1', card: exact);
      expect(find.text('3 workers needed. 2 spots left.'), findsOneWidget);
      expect(find.text('Neat clothes'), findsOneWidget);
      expect(find.text('Experience'), findsOneWidget);
      expect(find.text('Help at the counter.'), findsOneWidget);
      expect(find.text('Pay is settled directly with the employer, outside the app.'), findsOneWidget);
    });

    testWidgets('an empty description or no requirements leaves the section out', (t) async {
      await pumpDetail(
        t,
        feed: feedWith(
          exact,
          detail: testDetail(exact, description: '  ', requirements: ''),
        ),
        jobId: 'x1',
        card: exact,
      );
      expect(find.text('About the job'), findsNothing);
      expect(find.text('Good to know'), findsNothing);
      expect(find.text('Places'), findsOneWidget);
    });

    testWidgets('employer block: "New" with "No ratings yet" and no business type for a household', (t) async {
      await pumpDetail(t, feed: feedWith(approx), jobId: 'a1', card: approx);
      expect(find.text('New'), findsWidgets);
      expect(find.text('No ratings yet'), findsOneWidget);
      expect(find.text('Hotel or restaurant'), findsNothing);
      expect(find.text('Workshop'), findsNothing);
    });

    testWidgets('S3-29 Apply is shown but off, with its reason; a tap sends nothing', (t) async {
      final feed = feedWith(exact);
      await pumpDetail(t, feed: feed, jobId: 'x1', card: exact);
      final apply = find.widgetWithText(FmwButton, 'Apply');
      expect(t.widget<FmwButton>(apply).onPressed, isNull);
      expect(find.text('Applying opens soon.'), findsOneWidget);
      final h = t.ensureSemantics();
      final s = t.getSemantics(apply);
      expect(s.label, 'Apply');
      expect(s.hint, 'Applying opens soon.');
      h.dispose();
      final calls = [...feed.calls];
      await t.tap(apply, warnIfMissed: false);
      await t.pumpAndSettle();
      expect(feed.calls, calls, reason: 'no request, no write');
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('S3-31 a job that is not visible shows one plain screen, whatever the reason', (t) async {
      await pumpDetail(t, feed: FakeFeedApi(), jobId: 'gone');
      expect(find.text('This job is no longer available'), findsOneWidget);
      expect(find.text('It may be filled, cancelled or already started.'), findsOneWidget);
      expect(find.text('Apply'), findsNothing);
      await t.tap(find.text('Back to jobs'));
      await t.pumpAndSettle();
      expect(find.text('JOBS LIST'), findsOneWidget);
    });

    testWidgets('S3-32 offline: the card fields stay and the rest says "Connect to see the full details."', (t) async {
      final feed = feedWith(exact)..detailError = const ApiError(ApiErrorCode.network);
      await pumpDetail(t, feed: feed, jobId: 'x1', card: exact);
      expect(find.text('Workshop helper'), findsOneWidget);
      expect(find.text('Raju Motors'), findsOneWidget);
      expect(find.text('Connect to see the full details.'), findsOneWidget);
      feed.detailError = null;
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(find.text('Help at the counter.'), findsOneWidget);
      expect(find.text('Connect to see the full details.'), findsNothing);
    });

    testWidgets('a server error with the card on screen keeps the card and offers Retry', (t) async {
      final feed = feedWith(exact)..detailError = const ApiError(ApiErrorCode.server);
      await pumpDetail(t, feed: feed, jobId: 'x1', card: exact);
      expect(find.text('We could not load this job. Try again.'), findsOneWidget);
      expect(find.text('Workshop helper'), findsOneWidget);
    });

    testWidgets('a failure with no card is a plain error with Retry', (t) async {
      final feed = FakeFeedApi()..detailError = const ApiError(ApiErrorCode.server);
      await pumpDetail(t, feed: feed, jobId: 'x1');
      expect(find.text('We could not load this job. Try again.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('slow (8 s): "Taking longer than usual." with Retry', (t) async {
      final feed = feedWith(exact)..holdDetail = Completer();
      await pumpDetail(t, feed: feed, jobId: 'x1', card: exact, settle: false);
      await t.pump(const Duration(seconds: 9));
      expect(find.text('Taking longer than usual.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      feed.holdDetail!.complete();
      await t.pumpAndSettle();
    });

    testWidgets('S3-34/43/44 nothing private is on the screen: no phone, street, landmark, real name, id, "Verified"', (
      t,
    ) async {
      await pumpDetail(t, feed: feedWith(approx), jobId: 'a1', card: approx);
      final all = await everythingOnScreen(t);
      expect(RegExp(r'\d+\.\d{4,}').hasMatch(all), isFalse, reason: 'a coordinate');
      expect(RegExp(r'(\+91|\d{8,})').hasMatch(all), isFalse, reason: 'a phone');
      for (final bad in ['Verified', 'ZZ-SENTINEL', 'Sentinel House', 'a1', 'employer_id', 'applied', 'applicants']) {
        expect(all.contains(bad), isFalse, reason: bad);
      }
    });

    testWidgets('S3-95 at 200 percent the bar never covers content and nothing overflows', (t) async {
      await pumpDetail(t, feed: feedWith(exact), jobId: 'x1', card: exact, textScale: 2.0);
      expect(t.takeException(), isNull);
      final scrollBottom = t.getRect(find.byType(SingleChildScrollView).first).bottom;
      final barTop = t.getTopLeft(find.text('Applying opens soon.')).dy;
      expect(scrollBottom, lessThanOrEqualTo(barTop));
      // The last line of the page can be scrolled into view above the bar.
      await t.ensureVisible(find.text('Pay is settled directly with the employer, outside the app.'));
      await t.pumpAndSettle();
      expect(
        t.getRect(find.text('Pay is settled directly with the employer, outside the app.')).bottom,
        lessThanOrEqualTo(barTop),
      );
    });

    testWidgets('S3-95 at 200 percent an approximate job with a long title lays out', (t) async {
      final long = testFeedJob(
        id: 'z1',
        title: 'Wedding waiter and serving staff needed for a big family function in town',
        exposure: PlaceExposure.approx,
        bandLo: 24,
        bandHi: 26,
        area: 'Changanassery town centre',
        label: 'Home in Changanassery town centre',
        pay: 12500,
      );
      await pumpDetail(t, feed: feedWith(long), jobId: 'z1', card: long, textScale: 2.0, size: const Size(360, 640));
      expect(t.takeException(), isNull);
    });
  });

  group('from the feed', () {
    testWidgets('tapping a card opens the detail with the card fields; Back returns to the same feed', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6));
      feed.details['job-1'] = testDetail(testFeedJobs(1).first);
      await pumpFeed(t, feed: feed);
      await t.tap(find.text('Job 1'));
      await t.pumpAndSettle();
      expect(find.text('Applying opens soon.'), findsOneWidget);
      expect(find.text('Work near you. Today.'), findsNothing);
      await t.tap(find.bySemanticsLabel('Back').first);
      await t.pumpAndSettle();
      expect(find.text('Work near you. Today.'), findsOneWidget);
      expect(find.text('Job 1'), findsOneWidget);
      expect(feed.calls.where((c) => c == 'first').length, 1, reason: 'the feed was not reloaded');
    });
  });
}
